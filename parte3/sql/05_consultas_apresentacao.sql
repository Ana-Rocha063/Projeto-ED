-- Exemplos de consultas diretas nas dimensões e consultas analíticas no DW.

-- 1. Consultas diretas nas dimensões por códigos e atributos de negócio (sem prefixos técnicos)
SELECT id_disciplina, codigo, codigo_tecnico, nome, departamento_responsavel, creditos, nivel
FROM dw.dim_disciplina
WHERE codigo ILIKE 'RMU%'
ORDER BY codigo
LIMIT 20;

-- Turmas de graduação ARQUI0090 (UFS-30784, recuperadas após normalização de aspas duplas no CSV)
SELECT f.identificacao_turma, d.codigo, d.codigo_tecnico, d.nome, d.nivel, d.departamento_responsavel, s.ano, s.periodo, f.qtd_matriculados
FROM dw.fato_turma f
JOIN dw.dim_disciplina d ON f.id_disciplina = d.id_disciplina
JOIN dw.dim_semestre s ON f.id_semestre = s.id_semestre
WHERE d.codigo = 'ARQUI0090'
ORDER BY f.identificacao_turma;

SELECT id_disciplina, codigo, codigo_tecnico, nome, departamento_responsavel, creditos, nivel
FROM dw.dim_disciplina
WHERE codigo IN ('COMP0196', 'COMP0222')
ORDER BY codigo, id_disciplina;

SELECT id_departamento, codigo, codigo_tecnico, nome
FROM dw.dim_departamento
WHERE codigo IN ('DCOMP', 'DECAT', 'DMA', 'CAA', 'UFS')
ORDER BY codigo, id_departamento;

SELECT id_professor, codigo, identificador, nome, jornada_trabalho, jornada_trabalho_original,
       formacao, formacao_original, departamento_lotacao
FROM dw.dim_professor
WHERE nome = 'Prof A'
ORDER BY id_professor;

SELECT jornada_trabalho, COUNT(*) AS professores
FROM dw.dim_professor
WHERE jornada_trabalho IN ('DE', '40h', '20h')
GROUP BY jornada_trabalho
ORDER BY professores DESC;

SELECT formacao, COUNT(*) AS professores
FROM dw.dim_professor
WHERE formacao IN ('Doutorado', 'Mestrado')
GROUP BY formacao
ORDER BY professores DESC;

-- Consulta textual de lotação preservando grafia original (uso recomendado de ILIKE)
SELECT id_professor, nome, jornada_trabalho, formacao, departamento_lotacao
FROM dw.dim_professor
WHERE departamento_lotacao ILIKE '%computação%'
ORDER BY nome
LIMIT 15;

SELECT *
FROM dw.dim_semestre
WHERE ano = 2025
ORDER BY periodo;

-- 2. JOIN da tabela fato com dimensão filtrando pelo código original de negócio
-- Na Versão B padrão (apenas graduação na fato UFS), RMU% retorna 333 linhas em dim_disciplina e 0 turmas na fato (todas são nível R).
-- Na Versão A completa (APENAS_GRADUACAO=false), retorna 890 associações (609 turmas).
SELECT f.identificacao_turma, d.codigo, d.nome, s.ano, s.periodo, f.qtd_matriculados
FROM dw.fato_turma f
JOIN dw.dim_disciplina d ON f.id_disciplina = d.id_disciplina
JOIN dw.dim_semestre s ON f.id_semestre = s.id_semestre
WHERE d.codigo ILIKE 'RMU%'
ORDER BY s.ano, s.periodo, d.codigo
LIMIT 20;

-- 3. Totalização correta no grão turma (sem somar repetidamente turmas com múltiplos docentes)
WITH turma AS (
 SELECT f.identificacao_turma, s.ano, s.periodo, MAX(f.qtd_matriculados) AS matriculados
 FROM dw.fato_turma f JOIN dw.dim_semestre s USING(id_semestre)
 WHERE f.identificacao_turma LIKE 'UFS-%'
 GROUP BY 1, 2, 3
)
SELECT ano, COUNT(*) AS turmas, SUM(matriculados) AS matriculas
FROM turma GROUP BY ano ORDER BY ano;

-- 4. Graduação confirmada pelo nível G do cadastro UFS (via view dedicada)
SELECT s.ano, s.periodo, COUNT(DISTINCT f.identificacao_turma) AS turmas
FROM dw.v_fato_graduacao f JOIN dw.dim_semestre s USING(id_semestre)
GROUP BY 1, 2 ORDER BY 1, 2;

-- 5. Professores e turmas associadas (não somar essas métricas entre professores)
SELECT p.nome, COUNT(DISTINCT f.identificacao_turma) AS turmas,
 SUM(f.qtd_matriculados) AS matriculas_associadas
FROM dw.fato_turma f JOIN dw.dim_professor p USING(id_professor)
GROUP BY p.id_professor, p.nome ORDER BY turmas DESC LIMIT 10;

-- 6. Disciplinas e métricas de notas disponíveis nas turmas UNIV (aprovados >= 5, reprovados < 5)
SELECT f.identificacao_turma, d.codigo, d.nome, f.qtd_matriculados, f.media_notas,
 f.qtd_aprovados, f.qtd_reprovados
FROM dw.fato_turma f JOIN dw.dim_disciplina d USING(id_disciplina)
WHERE f.identificacao_turma LIKE 'UNIV-%' ORDER BY f.identificacao_turma;
