-- Somente leitura. Executar no dw_universidade após a carga (Versão B padrão ou Versão A opcional).
-- Em dw.dim_disciplina, espera-se 20174 em DW migrado (preserva o registro auxiliar legado não referenciado
-- UFS-PEND-7d931edb10e7b4558033cc8e49443cf4 sem exclusão na dimensão) e 20173 em reconstrução do zero (29 UFS-PEND).
-- Fato turma após correção ARQUI0090: Versão B = 93208 (93181 UFS G + 27 UNIV); Versão A = 104343 (104316 UFS + 27 UNIV).
SELECT 'Departamento' AS tabela, COUNT(*) AS obtido, 240 AS ref_versao_a, 240 AS ref_versao_b FROM dw.dim_departamento
UNION ALL SELECT 'Disciplina', COUNT(*), 20174, 20174 FROM dw.dim_disciplina
UNION ALL SELECT 'Professor', COUNT(*), 3580, 3580 FROM dw.dim_professor
UNION ALL SELECT 'Semestre', COUNT(*), 37, 37 FROM dw.dim_semestre
UNION ALL SELECT 'Fato turma', COUNT(*), 104343, 93208 FROM dw.fato_turma;

SELECT SPLIT_PART(identificacao_turma,'-',1) AS fonte, COUNT(*) AS registros,
 COUNT(DISTINCT identificacao_turma) AS turmas FROM dw.fato_turma GROUP BY 1 ORDER BY 1;

SELECT s.ano, COUNT(*) AS registros, COUNT(DISTINCT f.identificacao_turma) AS turmas
FROM dw.fato_turma f JOIN dw.dim_semestre s USING(id_semestre)
WHERE f.identificacao_turma LIKE 'UFS-%' GROUP BY s.ano ORDER BY s.ano;

SELECT COALESCE(d.nivel,'Desconhecido') AS nivel, COUNT(*) AS registros,
 COUNT(DISTINCT f.identificacao_turma) AS turmas
FROM dw.fato_turma f JOIN dw.dim_disciplina d USING(id_disciplina)
GROUP BY d.nivel ORDER BY d.nivel;

SELECT COUNT(*) AS duplicidades FROM (
 SELECT identificacao_turma,id_professor,id_disciplina,id_semestre FROM dw.fato_turma
 GROUP BY 1,2,3,4 HAVING COUNT(*)>1
) q;

SELECT COUNT(*) FILTER (WHERE d.id_disciplina IS NULL) AS erro_disciplina,
 COUNT(*) FILTER (WHERE s.id_semestre IS NULL) AS erro_semestre,
 COUNT(*) FILTER (WHERE f.id_professor IS NOT NULL AND p.id_professor IS NULL) AS erro_professor,
 COUNT(*) FILTER (WHERE f.id_departamento IS NOT NULL AND dep.id_departamento IS NULL) AS erro_departamento,
 COUNT(*) FILTER (WHERE f.qtd_matriculados<0 OR f.media_notas NOT BETWEEN 0 AND 10
 OR f.qtd_aprovados<0 OR f.qtd_reprovados<0 OR f.qtd_aprovados+f.qtd_reprovados>f.qtd_matriculados) AS erro_metricas,
 COUNT(*) FILTER (WHERE f.identificacao_turma LIKE 'UFS-%' AND
 (f.media_notas IS NOT NULL OR f.qtd_aprovados IS NOT NULL OR f.qtd_reprovados IS NOT NULL)) AS notas_ufs_indevidas
FROM dw.fato_turma f LEFT JOIN dw.dim_disciplina d USING(id_disciplina)
LEFT JOIN dw.dim_semestre s USING(id_semestre)
LEFT JOIN dw.dim_professor p USING(id_professor)
LEFT JOIN dw.dim_departamento dep USING(id_departamento);

SELECT COUNT(*) AS disciplinas_divergentes
FROM dw.stg_disciplina s LEFT JOIN dw.dim_disciplina d ON d.codigo_tecnico=s.codigo
WHERE d.id_disciplina IS NULL
 OR ROW(
  s.codigo_original,
  s.nome,
  CASE
   WHEN s.departamento_responsavel LIKE 'UFS-%' THEN SUBSTRING(s.departamento_responsavel FROM 5)
   ELSE s.departamento_responsavel
  END,
  s.creditos,
  s.nivel
 ) IS DISTINCT FROM ROW(d.codigo_original,d.nome,d.departamento_responsavel,d.creditos,d.nivel);

SELECT COUNT(*) AS professores_divergentes
FROM dw.stg_professor s LEFT JOIN dw.dim_professor p ON p.identificador='UFS-'||MD5(UPPER(TRIM(s.nome)))
WHERE p.id_professor IS NULL
 OR ROW(TRIM(s.nome),TRIM(s.jornada_trabalho),TRIM(s.formacao),TRIM(s.departamento_lotacao))
  IS DISTINCT FROM ROW(p.nome,p.jornada_trabalho_original,p.formacao_original,p.departamento_lotacao);

-- Conferência da separação de códigos de negócio e normalização conservadora.
SELECT
 (SELECT COUNT(*) FROM dw.dim_disciplina WHERE codigo LIKE 'UFS-%') AS disc_codigo_tecnico_vazado,
 (SELECT COUNT(*) FROM dw.dim_disciplina WHERE departamento_responsavel LIKE 'UFS-%') AS disc_depto_prefixo_vazado,
 (SELECT COUNT(*) FROM dw.dim_departamento WHERE codigo LIKE 'UFS-%') AS depto_codigo_tecnico_vazado,
 (SELECT COUNT(*) FROM dw.dim_departamento WHERE nome LIKE '%UFS-%') AS depto_nome_prefixo_vazado,
 (SELECT COUNT(*) FROM dw.dim_professor WHERE codigo LIKE 'UFS-%') AS prof_codigo_tecnico_vazado;

SELECT COALESCE(jornada_trabalho, '<NULL>') AS jornada_trabalho, COUNT(*) FROM dw.dim_professor GROUP BY 1 ORDER BY 2 DESC;
SELECT COALESCE(formacao, '<NULL>') AS formacao, COUNT(*) FROM dw.dim_professor GROUP BY 1 ORDER BY 2 DESC;

SELECT (SELECT SUM(matriculados) FROM dw.stg_turma) AS matriculas_stg_total_ufs,
 (SELECT SUM(matriculados) FROM (SELECT identificacao_turma,MAX(qtd_matriculados) AS matriculados
 FROM dw.fato_turma WHERE identificacao_turma LIKE 'UFS-%' GROUP BY identificacao_turma) q) AS matriculas_dw_ufs;

-- Conferência das duas turmas de graduação ARQUI0090 (UFS-30784, recuperadas pela normalização de aspas no pipeline 14).
SELECT f.identificacao_turma, d.codigo_tecnico, d.codigo, d.nivel, d.departamento_responsavel, f.qtd_matriculados
FROM dw.fato_turma f
JOIN dw.dim_disciplina d ON d.id_disciplina = f.id_disciplina
WHERE d.codigo = 'ARQUI0090'
ORDER BY f.identificacao_turma;

-- Conferência das turmas UNIV: comparar também com as fontes, em separado.
SELECT identificacao_turma,qtd_matriculados,media_notas,qtd_aprovados,qtd_reprovados
FROM dw.fato_turma WHERE identificacao_turma LIKE 'UNIV-%' ORDER BY identificacao_turma;
