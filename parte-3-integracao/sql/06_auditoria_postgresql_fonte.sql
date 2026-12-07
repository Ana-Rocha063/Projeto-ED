-- Executar no database universidade (fonte PostgreSQL), não no DW.
SELECT 'UNIV-'||t.id_turma AS turma,COUNT(c.mat_estudante) AS matriculados,
 ROUND(AVG(c.nota)::NUMERIC,2) AS media_notas,
 CASE WHEN COUNT(c.nota)>0 THEN COUNT(*) FILTER (WHERE c.nota>=5) END AS aprovados,
 CASE WHEN COUNT(c.nota)>0 THEN COUNT(*) FILTER (WHERE c.nota<5) END AS reprovados
FROM universidade.turma t LEFT JOIN universidade.cursa c ON c.id_turma=t.id_turma
GROUP BY t.id_turma ORDER BY turma;
-- Chaves e relacionamentos: comparar com as dimensões e a fato do DW.
SELECT t.id_turma,t.cod_disc,t.ano,t.semestre,l.mat_professor
FROM universidade.turma t LEFT JOIN universidade.leciona l ON l.id_turma=t.id_turma
ORDER BY t.id_turma,l.mat_professor;
SELECT * FROM universidade.departamento ORDER BY cod_depto;
SELECT * FROM universidade.disciplina ORDER BY cod_disc;
SELECT p.mat_professor,u.nome,p.tipo_jornada_trabalho,p.formacao,p.departamento
FROM universidade.professor p JOIN universidade.usuario u ON u.cpf=p.cpf
ORDER BY p.mat_professor;
