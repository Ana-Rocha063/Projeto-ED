# Parte 3 — Integração de dados

O banco de destino é `universidade_dw`, no PostgreSQL RDS. O usuário de integração é `universidade_etl`. O esquema `etl` recebe o lote preparado pelo extrator Python e o pipeline Apache Hop chama a transformação SQL que preenche o esquema `dw`. A carga é transacional e registra no log a contagem das dimensões, turmas e associações com docentes.

## Executar

Na raiz do repositório, use Python 3.10 ou superior e Apache Hop 2.20 com Java 21.

```bash
python3 -m venv .venv
. .venv/bin/activate
pip install -r parte3/requirements.txt
python parte3/executar.py --hop /caminho/para/hop --baixar
```

O comando lê as conexões do `.env` da raiz. Para o PostgreSQL fonte, use `DB_HOST`, `DB_PORT`, `DB_NAME`, `DB_USER` e `DB_PASSWORD`. Para o MongoDB fonte, use `MONGO_URI` e, se necessário, `MONGO_DB` (padrão `universidade`). Para o destino, use `DW_HOST`, `DW_PORT`, `DW_NAME`, `DW_USER` e `DW_PASSWORD`. A conexão PostgreSQL exige SSL por padrão, configurável com `DB_SSLMODE` e `DW_SSLMODE`.

A opção `--baixar` obtém os CSVs ausentes do portal [Dados UFS](https://dados.ufs.br/group/ensino). Os arquivos ficam em `parte3/dados`, que está no gitignore. Para usar arquivos já baixados, omita `--baixar` e, caso estejam em outra pasta, use `--csv /caminho/para/csvs`. Os nomes esperados são `unidades_academicas.csv`, `componentes_curriculares.csv`, `docentes.csv` e `turmas-AAAA.csv` para 2020 a 2026.

Para executar pelo Hop GUI, cadastre `parte3/hop` como diretório do projeto. Configure as variáveis `DW_*` no ambiente do Hop ou exporte-as junto de `HOP_IMPORT_ENVIRONMENT_VARIABLES=Y` antes de abrir o GUI. Execute `python parte3/extrair.py --baixar` no terminal. O comando imprime o UUID do lote. Abra `carregar-estrela.hpl`, escolha a configuração `local` e informe o UUID no parâmetro `LOTE_ID`. Se o pipeline falhar após a extração, o mesmo UUID pode ser usado em uma nova tentativa pelo GUI ou com `python parte3/executar.py --hop /caminho/para/hop --lote UUID`. Após a carga bem-sucedida, o lote é consumido.

Em outro RDS, o administrador deve criar o database `universidade_dw` e a role de login `universidade_etl` com uma senha própria. Depois, deve executar `esquema.sql` e `permissoes.sql` conectado a esse database.

## Modelo e regras de integração

- **Fato e dimensões.** Cada linha de `fato_turma` representa uma turma. As dimensões são departamento, disciplina, professor e semestre. A relação `turma_professor` associa vários docentes sem duplicar as métricas. A lotação do professor e o departamento responsável pela disciplina são referências distintas.
- **Fontes acadêmicas.** A extração consulta as tabelas e coleções em execução, incluindo os registros do script original e alterações via CRUD que alimentam o modelo. Os cadastros presentes em ambas as fontes são conciliados pela chave acadêmica, com prioridade para os atributos do PostgreSQL. As turmas com disciplina, número, ano e período iguais são conciliadas. Os docentes são reunidos e as métricas vêm juntas da fonte com notas, com prioridade para o PostgreSQL quando as duas têm notas. Registros de turma sem a chave completa ficam separados por origem e ID.
- **Dados abertos.** Turmas de 2020 a 2026 entram se o código do componente estiver no catálogo de graduação (`G`). O CSV não fornece ID de turma, então a chave combina ano, período, componente, código, campus e tipo, com um sufixo para ocorrências repetidas. Docentes do CSV de turmas são vinculados por nome normalizado quando a correspondência é única. Se o nome estiver ausente no catálogo ou for ambíguo, o docente fica identificado apenas pelo nome informado na turma. Os dados abertos têm chaves próprias para evitar associar registros acadêmicos de origens diferentes por coincidência de nome ou código.
- **Métricas.** O total de matriculados conta todas as matrículas conhecidas. Média, aprovados (nota maior ou igual a 5) e reprovados (nota menor que 5) consideram apenas matrículas com nota e ficam nulos quando nenhuma nota foi informada. Os CSVs da UFS fornecem a quantidade de matriculados e não fornecem notas.
- **Reexecução.** Cada lote representa uma fotografia das fontes. O pipeline reconstrói as tabelas de destino em uma única transação, sem acumular duplicatas nem manter turmas removidas de todas as fontes. Os identificadores técnicos das dimensões e fatos são gerados novamente a cada carga.

## Demonstração

1. Execute `consultas.sql` no destino para mostrar as tabelas vazias.
2. Execute a integração e mostre os totais registrados no Apache Hop.
3. Execute `consultas.sql` novamente para conferir as quantidades por origem, ano e período e exibir exemplos de turmas com notas.
