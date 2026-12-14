-- Executar como administrador, conectado ao database dw_universidade.
-- Criar o database e o login etl_user previamente (ver README).
-- Não remove dados. IF NOT EXISTS não corrige tabelas com estrutura divergente.
-- Para migrar um DW pré-existente com estrutura anterior, executar 07_migracao_codigos_negocio.sql.
BEGIN;
CREATE SCHEMA IF NOT EXISTS dw;

CREATE TABLE IF NOT EXISTS dw.dim_departamento (
 id_departamento SERIAL PRIMARY KEY,
 codigo_tecnico VARCHAR(50) NOT NULL UNIQUE,
 codigo VARCHAR(50) GENERATED ALWAYS AS (
  CASE
   WHEN codigo_tecnico LIKE 'UFS-%' THEN NULLIF(TRIM(SUBSTRING(codigo_tecnico FROM 5)), '')
   ELSE codigo_tecnico
  END
 ) STORED,
 nome VARCHAR(255) NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_dim_departamento_codigo
 ON dw.dim_departamento (codigo);

CREATE TABLE IF NOT EXISTS dw.dim_professor (
 id_professor SERIAL PRIMARY KEY,
 identificador VARCHAR(100) NOT NULL UNIQUE,
 codigo VARCHAR(100) GENERATED ALWAYS AS (
  CASE
   WHEN identificador LIKE 'UFS-%' THEN NULL
   ELSE identificador
  END
 ) STORED,
 nome VARCHAR(255) NOT NULL,
 jornada_trabalho_original VARCHAR(100),
 jornada_trabalho VARCHAR(100) GENERATED ALWAYS AS (
  CASE TRIM(jornada_trabalho_original)
   WHEN 'DEDICAÇÃO EXCLUSIVA' THEN 'DE'
   WHEN '40 HORAS SEMANAIS' THEN '40h'
   WHEN '20 HORAS SEMANAIS' THEN '20h'
   ELSE NULLIF(TRIM(jornada_trabalho_original), '')
  END
 ) STORED,
 formacao_original VARCHAR(100),
 formacao VARCHAR(100) GENERATED ALWAYS AS (
  CASE TRIM(formacao_original)
   WHEN 'DOUTORADO' THEN 'Doutorado'
   WHEN 'MESTRADO' THEN 'Mestrado'
   WHEN 'ESPECIALIZAÇÃO' THEN 'Especialização'
   WHEN 'GRADUAÇÃO' THEN 'Graduação'
   WHEN 'PÓS-DOUTORADO' THEN 'Pós-Doutorado'
   WHEN 'SEM TITULAÇÃO' THEN 'Sem Titulação'
   ELSE NULLIF(TRIM(formacao_original), '')
  END
 ) STORED,
 departamento_lotacao VARCHAR(255)
);
CREATE INDEX IF NOT EXISTS idx_dim_professor_codigo
 ON dw.dim_professor (codigo) WHERE codigo IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_dim_professor_jornada
 ON dw.dim_professor (jornada_trabalho) WHERE jornada_trabalho IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_dim_professor_formacao
 ON dw.dim_professor (formacao) WHERE formacao IS NOT NULL;

CREATE TABLE IF NOT EXISTS dw.dim_disciplina (
 id_disciplina SERIAL PRIMARY KEY,
 codigo_tecnico VARCHAR(50) NOT NULL UNIQUE,
 codigo VARCHAR(50) GENERATED ALWAYS AS (
  COALESCE(
   NULLIF(TRIM(codigo_original), ''),
   CASE
    WHEN codigo_tecnico LIKE 'UFS-%' THEN NULL
    ELSE codigo_tecnico
   END
  )
 ) STORED,
 nome VARCHAR(255) NOT NULL,
 departamento_responsavel VARCHAR(255),
 creditos INTEGER,
 codigo_original VARCHAR(50),
 nivel VARCHAR(10)
);
CREATE INDEX IF NOT EXISTS idx_dim_disciplina_codigo
 ON dw.dim_disciplina (codigo);

CREATE TABLE IF NOT EXISTS dw.dim_semestre (
 id_semestre SERIAL PRIMARY KEY,
 ano INTEGER NOT NULL,
 periodo INTEGER NOT NULL,
 UNIQUE (ano, periodo)
);

-- UNIQUE NULLS NOT DISTINCT exige PostgreSQL >= 15.
CREATE TABLE IF NOT EXISTS dw.fato_turma (
 id_fato SERIAL PRIMARY KEY,
 identificacao_turma VARCHAR(100) NOT NULL,
 id_professor INTEGER REFERENCES dw.dim_professor(id_professor),
 id_disciplina INTEGER NOT NULL REFERENCES dw.dim_disciplina(id_disciplina),
 id_departamento INTEGER REFERENCES dw.dim_departamento(id_departamento),
 id_semestre INTEGER NOT NULL REFERENCES dw.dim_semestre(id_semestre),
 qtd_matriculados INTEGER,
 media_notas NUMERIC(5,2),
 qtd_aprovados INTEGER,
 qtd_reprovados INTEGER,
 UNIQUE NULLS NOT DISTINCT (identificacao_turma,id_professor,id_disciplina,id_semestre)
);

CREATE TABLE IF NOT EXISTS dw.stg_disciplina (
 codigo VARCHAR(50) PRIMARY KEY,
 codigo_original VARCHAR(50),
 nome VARCHAR(255) NOT NULL,
 departamento_responsavel VARCHAR(255),
 creditos INTEGER,
 nivel VARCHAR(10)
);
ALTER TABLE dw.stg_disciplina ADD COLUMN IF NOT EXISTS nivel VARCHAR(10);

CREATE TABLE IF NOT EXISTS dw.stg_professor (
 siape VARCHAR(100),
 nome TEXT,
 jornada_trabalho TEXT,
 formacao TEXT,
 departamento_lotacao TEXT
);

CREATE TABLE IF NOT EXISTS dw.stg_turma (
 componente_curricular TEXT,
 codigo_componente TEXT,
 codigo_turma TEXT,
 campus_turma TEXT,
 local TEXT,
 ano INTEGER,
 periodo INTEGER,
 data_inicio TEXT,
 data_fim TEXT,
 docentes TEXT,
 descricao_horario TEXT,
 total_solicitacoes INTEGER,
 capacidade_aluno INTEGER,
 matriculados INTEGER,
 tipo TEXT,
 data_consolidacao TEXT,
 situacao_turma TEXT,
 modalidade_educacao TEXT
);

GRANT CONNECT, TEMPORARY ON DATABASE dw_universidade TO etl_user;
GRANT USAGE ON SCHEMA dw TO etl_user;
GRANT SELECT, INSERT, UPDATE, DELETE ON dw.dim_departamento, dw.dim_professor,
 dw.dim_disciplina, dw.dim_semestre, dw.fato_turma TO etl_user;
GRANT SELECT, INSERT, UPDATE, DELETE, TRUNCATE ON dw.stg_disciplina,
 dw.stg_professor, dw.stg_turma TO etl_user;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA dw TO etl_user;
COMMIT;
