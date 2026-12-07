-- ATENÇÃO: NÃO executar enquanto MongoDB estiver inacessível.
-- Fazer backup, confirmar as três fontes e usar somente o database de DW.
-- Por segurança, este script desfaz as exclusões por padrão (ROLLBACK).
-- Para efetivamente limpar, trocar a última instrução ROLLBACK por COMMIT
-- apenas após autorização e backup. Nunca executar no banco fonte.
BEGIN;
DO $$ BEGIN
 IF current_database() <> 'dw_universidade' THEN
  RAISE EXCEPTION 'Banco incorreto: %',current_database();
 END IF;
END $$;
DELETE FROM dw.fato_turma;
DELETE FROM dw.dim_professor;
DELETE FROM dw.dim_disciplina;
DELETE FROM dw.dim_departamento;
DELETE FROM dw.dim_semestre;
SELECT 'fato' AS tabela,COUNT(*) FROM dw.fato_turma
UNION ALL SELECT 'professor',COUNT(*) FROM dw.dim_professor
UNION ALL SELECT 'disciplina',COUNT(*) FROM dw.dim_disciplina
UNION ALL SELECT 'departamento',COUNT(*) FROM dw.dim_departamento
UNION ALL SELECT 'semestre',COUNT(*) FROM dw.dim_semestre;
-- Staging será recarregada pelos pipelines; sequências não são reiniciadas.
ROLLBACK;
