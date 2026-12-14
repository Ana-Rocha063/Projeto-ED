-- Executar como administrador no DW. Views requeridas pelo pipeline 15.
BEGIN;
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

CREATE OR REPLACE VIEW dw.v_ufs_turma_origem AS
SELECT t.*, 'UFS-' || MD5(TO_JSONB(t)::TEXT) AS identificacao_turma
FROM (SELECT DISTINCT * FROM dw.stg_turma) t;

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

CREATE OR REPLACE VIEW dw.v_fato_graduacao AS
SELECT f.* FROM dw.fato_turma f JOIN dw.dim_disciplina d
 ON d.id_disciplina=f.id_disciplina WHERE d.nivel='G';

GRANT SELECT ON dw.v_ufs_mapa_disciplina,dw.v_ufs_turma_origem,
 dw.v_ufs_fato_preparada,dw.v_fato_graduacao TO etl_user;
COMMIT;
