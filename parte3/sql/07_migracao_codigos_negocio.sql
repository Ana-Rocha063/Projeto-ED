-- Script de migração segura e idempotente para um DW pré-existente (dw_universidade).
-- Compatível tanto com a estrutura originalmente entregue quanto com a estrutura intermediária
-- que já possuía a separação de codigo_tecnico / codigo.
-- Executar como administrador (proprietário do esquema dw, ex.: comp), após backup.
BEGIN;

DO $$
BEGIN
 IF NOT EXISTS (
  SELECT 1 FROM information_schema.schemata WHERE schema_name = 'dw'
 ) THEN
  RAISE EXCEPTION 'Esquema dw não encontrado no database %.', current_database();
 END IF;

 -- 1. dim_departamento: codigo_tecnico (UNIQUE) + codigo gerado sem prefixo UFS-
 IF NOT EXISTS (
  SELECT 1 FROM information_schema.columns
  WHERE table_schema = 'dw' AND table_name = 'dim_departamento' AND column_name = 'codigo_tecnico'
 ) THEN
  ALTER TABLE dw.dim_departamento RENAME COLUMN codigo TO codigo_tecnico;

  IF EXISTS (
   SELECT 1 FROM pg_constraint
   WHERE conrelid = 'dw.dim_departamento'::regclass
     AND conname = 'dim_departamento_codigo_key'
  ) THEN
   ALTER TABLE dw.dim_departamento
    RENAME CONSTRAINT dim_departamento_codigo_key TO dim_departamento_codigo_tecnico_key;
  END IF;
 END IF;

 -- Recriar coluna gerada codigo de dim_departamento com expressão segura (sem vazar string vazia)
 DROP INDEX IF EXISTS dw.idx_dim_departamento_codigo;
 ALTER TABLE dw.dim_departamento DROP COLUMN IF EXISTS codigo;
 ALTER TABLE dw.dim_departamento
  ADD COLUMN codigo VARCHAR(50) GENERATED ALWAYS AS (
   CASE
    WHEN codigo_tecnico LIKE 'UFS-%' THEN NULLIF(TRIM(SUBSTRING(codigo_tecnico FROM 5)), '')
    ELSE codigo_tecnico
   END
  ) STORED;

 -- Limpeza textual exclusiva dos dois departamentos complementares
 UPDATE dw.dim_departamento
 SET nome = 'Não informado (CAA)'
 WHERE codigo_tecnico = 'UFS-CAA' AND nome = 'Não informado (UFS-CAA)';

 UPDATE dw.dim_departamento
 SET nome = 'Não informado (UFS)'
 WHERE codigo_tecnico = 'UFS-UFS' AND nome = 'Não informado (UFS-UFS)';

 -- 2. dim_disciplina: codigo_tecnico (UNIQUE) + codigo gerado seguro (nunca vaza UFS- se codigo_original for NULL)
 IF NOT EXISTS (
  SELECT 1 FROM information_schema.columns
  WHERE table_schema = 'dw' AND table_name = 'dim_disciplina' AND column_name = 'codigo_tecnico'
 ) THEN
  ALTER TABLE dw.dim_disciplina RENAME COLUMN codigo TO codigo_tecnico;

  IF EXISTS (
   SELECT 1 FROM pg_constraint
   WHERE conrelid = 'dw.dim_disciplina'::regclass
     AND conname = 'dim_disciplina_codigo_key'
  ) THEN
   ALTER TABLE dw.dim_disciplina
    RENAME CONSTRAINT dim_disciplina_codigo_key TO dim_disciplina_codigo_tecnico_key;
  END IF;
 END IF;

 DROP INDEX IF EXISTS dw.idx_dim_disciplina_codigo;
 ALTER TABLE dw.dim_disciplina DROP COLUMN IF EXISTS codigo;
 ALTER TABLE dw.dim_disciplina
  ADD COLUMN codigo VARCHAR(50) GENERATED ALWAYS AS (
   COALESCE(
    NULLIF(TRIM(codigo_original), ''),
    CASE
     WHEN codigo_tecnico LIKE 'UFS-%' THEN NULL
     ELSE codigo_tecnico
    END
   )
  ) STORED;

 -- Remover prefixo técnico UFS- de departamento_responsavel na dimensão disciplina
 UPDATE dw.dim_disciplina
 SET departamento_responsavel = SUBSTRING(departamento_responsavel FROM 5)
 WHERE codigo_tecnico LIKE 'UFS-%'
   AND departamento_responsavel LIKE 'UFS-%';

 -- 3. dim_professor: preservar valores originais e expor codigo, jornada_trabalho e formacao padronizados
 DROP INDEX IF EXISTS dw.idx_dim_professor_codigo;
 ALTER TABLE dw.dim_professor DROP COLUMN IF EXISTS codigo;
 ALTER TABLE dw.dim_professor
  ADD COLUMN codigo VARCHAR(100) GENERATED ALWAYS AS (
   CASE
    WHEN identificador LIKE 'UFS-%' THEN NULL
    ELSE identificador
   END
  ) STORED;

 IF NOT EXISTS (
  SELECT 1 FROM information_schema.columns
  WHERE table_schema = 'dw' AND table_name = 'dim_professor' AND column_name = 'jornada_trabalho_original'
 ) THEN
  ALTER TABLE dw.dim_professor RENAME COLUMN jornada_trabalho TO jornada_trabalho_original;
  ALTER TABLE dw.dim_professor
   ADD COLUMN jornada_trabalho VARCHAR(100) GENERATED ALWAYS AS (
    CASE TRIM(jornada_trabalho_original)
     WHEN 'DEDICAÇÃO EXCLUSIVA' THEN 'DE'
     WHEN '40 HORAS SEMANAIS' THEN '40h'
     WHEN '20 HORAS SEMANAIS' THEN '20h'
     ELSE NULLIF(TRIM(jornada_trabalho_original), '')
    END
   ) STORED;
 END IF;

 IF NOT EXISTS (
  SELECT 1 FROM information_schema.columns
  WHERE table_schema = 'dw' AND table_name = 'dim_professor' AND column_name = 'formacao_original'
 ) THEN
  ALTER TABLE dw.dim_professor RENAME COLUMN formacao TO formacao_original;
  ALTER TABLE dw.dim_professor
   ADD COLUMN formacao VARCHAR(100) GENERATED ALWAYS AS (
    CASE TRIM(formacao_original)
     WHEN 'DOUTORADO' THEN 'Doutorado'
     WHEN 'MESTRADO' THEN 'Mestrado'
     WHEN 'ESPECIALIZAÇÃO' THEN 'Especialização'
     WHEN 'GRADUAÇÃO' THEN 'Graduação'
     WHEN 'PÓS-DOUTORADO' THEN 'Pós-Doutorado'
     WHEN 'SEM TITULAÇÃO' THEN 'Sem Titulação'
     ELSE NULLIF(TRIM(formacao_original), '')
    END
   ) STORED;
 END IF;
END $$;

-- Índices não únicos sobre os campos de negócio consultáveis
CREATE INDEX IF NOT EXISTS idx_dim_departamento_codigo
 ON dw.dim_departamento (codigo);
CREATE INDEX IF NOT EXISTS idx_dim_disciplina_codigo
 ON dw.dim_disciplina (codigo);
CREATE INDEX IF NOT EXISTS idx_dim_professor_codigo
 ON dw.dim_professor (codigo) WHERE codigo IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_dim_professor_jornada
 ON dw.dim_professor (jornada_trabalho) WHERE jornada_trabalho IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_dim_professor_formacao
 ON dw.dim_professor (formacao) WHERE formacao IS NOT NULL;

-- 4. Atualizar views dependentes para referenciar codigo_tecnico
CREATE OR REPLACE VIEW dw.v_ufs_mapa_disciplina AS
WITH cadastro AS (
 SELECT UPPER(TRIM(codigo_original)) AS cod, UPPER(TRIM(nome)) AS nome,
 COUNT(*) AS quantidade, MIN(codigo_tecnico) AS codigo_dw
 FROM dw.dim_disciplina WHERE codigo_tecnico ~ '^UFS-[0-9]+$' GROUP BY 1,2
), origem AS (
 SELECT DISTINCT COALESCE(UPPER(TRIM(codigo_componente)), '') AS cod,
 COALESCE(UPPER(TRIM(componente_curricular)), '') AS nome FROM dw.stg_turma
)
SELECT o.cod AS codigo_original, o.nome AS nome_original,
 CASE WHEN c.quantidade = 1 THEN c.codigo_dw
 ELSE 'UFS-PEND-' || MD5(JSONB_BUILD_ARRAY(o.cod,o.nome)::TEXT) END AS codigo_dw,
 CASE WHEN c.quantidade = 1 THEN 'EXATA' WHEN c.quantidade > 1 THEN 'AMBIGUA'
 ELSE 'SEM_CORRESPONDENCIA' END AS situacao
FROM origem o LEFT JOIN cadastro c ON c.cod=o.cod AND c.nome=o.nome;

CREATE OR REPLACE VIEW dw.v_ufs_fato_preparada AS
WITH turmas_docentes AS MATERIALIZED (
 SELECT t.identificacao_turma,t.codigo_componente,t.componente_curricular,
 t.ano,t.periodo,t.matriculados,docente.nome
 FROM dw.v_ufs_turma_origem t
 LEFT JOIN LATERAL (
  SELECT DISTINCT UPPER(TRIM(x.nome)) AS nome
  FROM REGEXP_SPLIT_TO_TABLE(COALESCE(t.docentes,''), ',') AS x(nome)
  WHERE TRIM(x.nome) <> ''
 ) docente ON TRUE
)
SELECT t.identificacao_turma,p.id_professor,d.id_disciplina,dep.id_departamento,
 s.id_semestre,t.matriculados AS qtd_matriculados,
 NULL::NUMERIC(5,2) AS media_notas,NULL::INTEGER AS qtd_aprovados,
 NULL::INTEGER AS qtd_reprovados,t.nome AS nome_docente,
 d.departamento_responsavel AS codigo_departamento
FROM turmas_docentes t
LEFT JOIN dw.dim_professor p ON p.identificador='UFS-' || MD5(t.nome)
LEFT JOIN dw.v_ufs_mapa_disciplina m
 ON m.codigo_original=COALESCE(UPPER(TRIM(t.codigo_componente)),'')
 AND m.nome_original=COALESCE(UPPER(TRIM(t.componente_curricular)),'')
LEFT JOIN dw.dim_disciplina d ON d.codigo_tecnico=m.codigo_dw
LEFT JOIN dw.dim_departamento dep
 ON dep.codigo_tecnico = CASE
  WHEN d.departamento_responsavel LIKE 'UFS-%' THEN d.departamento_responsavel
  ELSE 'UFS-' || d.departamento_responsavel
 END
LEFT JOIN dw.dim_semestre s ON s.ano=t.ano AND s.periodo=t.periodo;

GRANT SELECT ON dw.v_ufs_mapa_disciplina, dw.v_ufs_turma_origem,
 dw.v_ufs_fato_preparada, dw.v_fato_graduacao TO etl_user;

COMMIT;
