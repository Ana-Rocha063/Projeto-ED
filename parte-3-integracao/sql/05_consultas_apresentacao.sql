-- Exemplos analíticos: executar no DW.
-- Matrículas por ano sem contar novamente turmas com vários docentes.
WITH turma AS (
 SELECT f.identificacao_turma,s.ano,s.periodo,MAX(f.qtd_matriculados) AS matriculados
 FROM dw.fato_turma f JOIN dw.dim_semestre s USING(id_semestre)
 WHERE f.identificacao_turma LIKE 'UFS-%'
 GROUP BY 1,2,3
)
SELECT ano,COUNT(*) AS turmas,SUM(matriculados) AS matriculas
FROM turma GROUP BY ano ORDER BY ano;

-- Graduação confirmada pelo nível G do cadastro UFS.
SELECT s.ano,s.periodo,COUNT(DISTINCT f.identificacao_turma) AS turmas
FROM dw.v_fato_graduacao f JOIN dw.dim_semestre s USING(id_semestre)
GROUP BY 1,2 ORDER BY 1,2;

-- Professores e turmas associadas (não somar essas métricas entre professores).
SELECT p.nome,COUNT(DISTINCT f.identificacao_turma) AS turmas,
 SUM(f.qtd_matriculados) AS matriculas_associadas
FROM dw.fato_turma f JOIN dw.dim_professor p USING(id_professor)
GROUP BY p.id_professor,p.nome ORDER BY turmas DESC LIMIT 10;

-- Disciplinas e médias disponíveis nas turmas UNIV.
SELECT f.identificacao_turma,d.nome,f.qtd_matriculados,f.media_notas,
 f.qtd_aprovados,f.qtd_reprovados
FROM dw.fato_turma f JOIN dw.dim_disciplina d USING(id_disciplina)
WHERE f.identificacao_turma LIKE 'UNIV-%' ORDER BY f.identificacao_turma;
