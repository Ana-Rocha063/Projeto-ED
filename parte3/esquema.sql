BEGIN;

CREATE SCHEMA IF NOT EXISTS etl;
CREATE SCHEMA IF NOT EXISTS dw;

CREATE TABLE IF NOT EXISTS etl.lote (
    id uuid PRIMARY KEY,
    dados jsonb NOT NULL
);

CREATE TABLE IF NOT EXISTS dw.dim_departamento (
    id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    origem text NOT NULL,
    chave text NOT NULL,
    codigo text NOT NULL,
    nome text,
    UNIQUE (origem, chave)
);

CREATE TABLE IF NOT EXISTS dw.dim_professor (
    id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    origem text NOT NULL,
    chave text NOT NULL,
    nome text,
    jornada text,
    formacao text,
    departamento_id bigint REFERENCES dw.dim_departamento,
    UNIQUE (origem, chave)
);

CREATE TABLE IF NOT EXISTS dw.dim_disciplina (
    id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    origem text NOT NULL,
    chave text NOT NULL,
    codigo text NOT NULL,
    nome text,
    departamento_id bigint REFERENCES dw.dim_departamento,
    cr_total integer CHECK (cr_total >= 0),
    UNIQUE (origem, chave)
);

CREATE TABLE IF NOT EXISTS dw.dim_semestre (
    id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    ano integer NOT NULL,
    periodo integer NOT NULL,
    UNIQUE (ano, periodo)
);

CREATE TABLE IF NOT EXISTS dw.fato_turma (
    id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    origem text NOT NULL,
    chave text NOT NULL,
    codigo text,
    disciplina_id bigint NOT NULL REFERENCES dw.dim_disciplina,
    departamento_id bigint REFERENCES dw.dim_departamento,
    semestre_id bigint REFERENCES dw.dim_semestre,
    matriculados integer CHECK (matriculados >= 0),
    media_notas numeric,
    aprovados integer CHECK (aprovados >= 0),
    reprovados integer CHECK (reprovados >= 0),
    UNIQUE (origem, chave)
);

CREATE TABLE IF NOT EXISTS dw.turma_professor (
    turma_id bigint NOT NULL REFERENCES dw.fato_turma ON DELETE CASCADE,
    professor_id bigint NOT NULL REFERENCES dw.dim_professor,
    PRIMARY KEY (turma_id, professor_id)
);

CREATE OR REPLACE FUNCTION etl.carregar(lote_id uuid)
RETURNS TABLE (departamentos bigint, professores bigint, disciplinas bigint,
               semestres bigint, turmas bigint, alocacoes_docentes bigint)
LANGUAGE plpgsql
SET search_path = pg_catalog
AS $$
DECLARE
    dados_lote jsonb;
BEGIN
    PERFORM pg_advisory_xact_lock(248301);
    SELECT dados INTO STRICT dados_lote FROM etl.lote WHERE id = lote_id FOR UPDATE;

    -- Cada lote é uma fotografia completa. A transação preserva o DW anterior se a carga falhar.
    TRUNCATE dw.turma_professor, dw.fato_turma, dw.dim_professor,
             dw.dim_disciplina, dw.dim_departamento, dw.dim_semestre;

    INSERT INTO dw.dim_departamento (origem, chave, codigo, nome)
    SELECT origem, chave, codigo, nome
    FROM jsonb_to_recordset(dados_lote->'departamentos') AS x(
        origem text, chave text, codigo text, nome text);

    INSERT INTO dw.dim_professor (origem, chave, nome, jornada, formacao, departamento_id)
    SELECT x.origem, x.chave, x.nome, x.jornada, x.formacao, d.id
    FROM jsonb_to_recordset(dados_lote->'professores') AS x(
        origem text, chave text, nome text, jornada text, formacao text, departamento text)
    LEFT JOIN dw.dim_departamento d ON (d.origem, d.chave) = (x.origem, x.departamento);

    INSERT INTO dw.dim_disciplina (origem, chave, codigo, nome, departamento_id, cr_total)
    SELECT x.origem, x.chave, x.codigo, x.nome, d.id, x.cr_total
    FROM jsonb_to_recordset(dados_lote->'disciplinas') AS x(
        origem text, chave text, codigo text, nome text, departamento text, cr_total int)
    LEFT JOIN dw.dim_departamento d ON (d.origem, d.chave) = (x.origem, x.departamento);

    INSERT INTO dw.dim_semestre (ano, periodo)
    SELECT DISTINCT ano, periodo
    FROM jsonb_to_recordset(dados_lote->'semestres') AS x(ano int, periodo int);

    INSERT INTO dw.fato_turma
        (origem, chave, codigo, disciplina_id, departamento_id, semestre_id,
         matriculados, media_notas, aprovados, reprovados)
    SELECT x.origem, x.chave, x.codigo, d.id, d.departamento_id, s.id,
           x.matriculados, x.media_notas, x.aprovados, x.reprovados
    FROM jsonb_to_recordset(dados_lote->'turmas') AS x(
        origem text, chave text, codigo text, disciplina text, ano int, periodo int,
        matriculados int, media_notas numeric, aprovados int, reprovados int)
    LEFT JOIN dw.dim_disciplina d ON (d.origem, d.chave) = (x.origem, x.disciplina)
    LEFT JOIN dw.dim_semestre s ON (s.ano, s.periodo) = (x.ano, x.periodo);

    INSERT INTO dw.turma_professor (turma_id, professor_id)
    SELECT DISTINCT f.id, p.id
    FROM jsonb_to_recordset(dados_lote->'turmas') AS x(origem text, chave text, professores jsonb)
    CROSS JOIN LATERAL jsonb_array_elements_text(x.professores) AS docente(chave)
    JOIN dw.fato_turma f ON (f.origem, f.chave) = (x.origem, x.chave)
    LEFT JOIN dw.dim_professor p ON (p.origem, p.chave) = (x.origem, docente.chave);

    DELETE FROM etl.lote WHERE id = lote_id;
    RETURN QUERY SELECT
        (SELECT count(*) FROM dw.dim_departamento),
        (SELECT count(*) FROM dw.dim_professor),
        (SELECT count(*) FROM dw.dim_disciplina),
        (SELECT count(*) FROM dw.dim_semestre),
        (SELECT count(*) FROM dw.fato_turma),
        (SELECT count(*) FROM dw.turma_professor);
END;
$$;

REVOKE ALL ON FUNCTION etl.carregar(uuid) FROM PUBLIC;
COMMIT;
