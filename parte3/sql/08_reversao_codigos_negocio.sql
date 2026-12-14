-- Script de reversão completa da migração 07_migracao_codigos_negocio.sql.
-- Restaura integralmente a estrutura e os valores originais entregues (sem perder dados).
-- Executar como administrador (ex.: comp) em dw_universidade.
BEGIN;

DROP INDEX IF EXISTS dw.idx_dim_departamento_codigo;
DROP INDEX IF EXISTS dw.idx_dim_disciplina_codigo;
DROP INDEX IF EXISTS dw.idx_dim_professor_codigo;
DROP INDEX IF EXISTS dw.idx_dim_professor_jornada;
DROP INDEX IF EXISTS dw.idx_dim_professor_formacao;

DO $$
BEGIN
 -- 1. Reverter dim_disciplina
 IF EXISTS (
  SELECT 1 FROM information_schema.columns
  WHERE table_schema = 'dw' AND table_name = 'dim_disciplina' AND column_name = 'codigo_tecnico'
 ) THEN
  UPDATE dw.dim_disciplina
  SET departamento_responsavel = 'UFS-' || departamento_responsavel
  WHERE codigo_tecnico LIKE 'UFS-%'
    AND departamento_responsavel IS NOT NULL
    AND departamento_responsavel NOT LIKE 'UFS-%';

  ALTER TABLE dw.dim_disciplina DROP COLUMN IF EXISTS codigo;
  ALTER TABLE dw.dim_disciplina RENAME COLUMN codigo_tecnico TO codigo;

  IF EXISTS (
   SELECT 1 FROM pg_constraint
   WHERE conrelid = 'dw.dim_disciplina'::regclass
     AND conname = 'dim_disciplina_codigo_tecnico_key'
  ) THEN
   ALTER TABLE dw.dim_disciplina
    RENAME CONSTRAINT dim_disciplina_codigo_tecnico_key TO dim_disciplina_codigo_key;
  END IF;
 END IF;

 -- 2. Reverter dim_departamento
 IF EXISTS (
  SELECT 1 FROM information_schema.columns
  WHERE table_schema = 'dw' AND table_name = 'dim_departamento' AND column_name = 'codigo_tecnico'
 ) THEN
  UPDATE dw.dim_departamento
  SET nome = 'Não informado (UFS-CAA)'
  WHERE codigo_tecnico = 'UFS-CAA' AND nome = 'Não informado (CAA)';

  UPDATE dw.dim_departamento
  SET nome = 'Não informado (UFS-UFS)'
  WHERE codigo_tecnico = 'UFS-UFS' AND nome = 'Não informado (UFS)';

  ALTER TABLE dw.dim_departamento DROP COLUMN IF EXISTS codigo;
  ALTER TABLE dw.dim_departamento RENAME COLUMN codigo_tecnico TO codigo;

  IF EXISTS (
   SELECT 1 FROM pg_constraint
   WHERE conrelid = 'dw.dim_departamento'::regclass
     AND conname = 'dim_departamento_codigo_tecnico_key'
  ) THEN
   ALTER TABLE dw.dim_departamento
    RENAME CONSTRAINT dim_departamento_codigo_tecnico_key TO dim_departamento_codigo_key;
  END IF;
 END IF;

 -- 3. Reverter dim_professor (restaurando valores originais de jornada_trabalho e formacao)
 ALTER TABLE dw.dim_professor DROP COLUMN IF EXISTS codigo;

 IF EXISTS (
  SELECT 1 FROM information_schema.columns
  WHERE table_schema = 'dw' AND table_name = 'dim_professor' AND column_name = 'jornada_trabalho_original'
 ) THEN
  ALTER TABLE dw.dim_professor DROP COLUMN IF EXISTS jornada_trabalho;
  ALTER TABLE dw.dim_professor RENAME COLUMN jornada_trabalho_original TO jornada_trabalho;
 END IF;

 IF EXISTS (
  SELECT 1 FROM information_schema.columns
  WHERE table_schema = 'dw' AND table_name = 'dim_professor' AND column_name = 'formacao_original'
 ) THEN
  ALTER TABLE dw.dim_professor DROP COLUMN IF EXISTS formacao;
  ALTER TABLE dw.dim_professor RENAME COLUMN formacao_original TO formacao;
 END IF;
END $$;

-- 4. Restaurar views originais
CREATE OR REPLACE VIEW dw.v_ufs_mapa_disciplina AS
WITH cadastro AS (
 SELECT UPPER(TRIM(codigo_original)) AS cod, UPPER(TRIM(nome)) AS nome,
 COUNT(*) AS quantidade, MIN(codigo) AS codigo_dw
 FROM dw.dim_disciplina WHERE codigo ~ '^UFS-[0-9]+$' GROUP BY 1,2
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
LEFT JOIN dw.dim_disciplina d ON d.codigo=m.codigo_dw
LEFT JOIN dw.dim_departamento dep ON dep.codigo=d.departamento_responsavel
LEFT JOIN dw.dim_semestre s ON s.ano=t.ano AND s.periodo=t.periodo;

GRANT SELECT ON dw.v_ufs_mapa_disciplina, dw.v_ufs_turma_origem,
 dw.v_ufs_fato_preparada, dw.v_fato_graduacao TO etl_user;

COMMIT;
