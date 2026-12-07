-- Quantidades por origem. O esquema vazio retorna zero para as quatro dimensões e a fato.
SELECT 'departamentos' AS tabela, count(*) AS registros FROM dw.dim_departamento
UNION ALL SELECT 'professores', count(*) FROM dw.dim_professor
UNION ALL SELECT 'disciplinas', count(*) FROM dw.dim_disciplina
UNION ALL SELECT 'semestres', count(*) FROM dw.dim_semestre
UNION ALL SELECT 'turmas', count(*) FROM dw.fato_turma
UNION ALL SELECT 'turma_professor', count(*) FROM dw.turma_professor;

SELECT f.origem, s.ano, s.periodo, count(*) AS turmas, sum(f.matriculados) AS matriculados,
       count(f.media_notas) AS turmas_com_notas,
       sum(f.aprovados) AS aprovados, sum(f.reprovados) AS reprovados
FROM dw.fato_turma f
LEFT JOIN dw.dim_semestre s ON s.id = f.semestre_id
GROUP BY f.origem, s.ano, s.periodo
ORDER BY f.origem, s.ano, s.periodo;

-- Agregar os docentes antes de exibir as métricas mantém uma linha por turma.
SELECT f.origem, f.codigo, s.ano, s.periodo, d.codigo AS disciplina,
       dep.codigo AS departamento_responsavel, docentes.nomes,
       f.matriculados, f.media_notas, f.aprovados, f.reprovados
FROM dw.fato_turma f
JOIN dw.dim_disciplina d ON d.id = f.disciplina_id
LEFT JOIN dw.dim_departamento dep ON dep.id = f.departamento_id
LEFT JOIN dw.dim_semestre s ON s.id = f.semestre_id
LEFT JOIN LATERAL (
    SELECT string_agg(p.nome, ', ' ORDER BY p.nome) AS nomes
    FROM dw.turma_professor tp
    JOIN dw.dim_professor p ON p.id = tp.professor_id
    WHERE tp.turma_id = f.id
) docentes ON true
WHERE f.media_notas IS NOT NULL
ORDER BY s.ano, s.periodo, f.codigo
LIMIT 20;
