# Projeto Prático de Engenharia de Dados

Repositório desenvolvido para a disciplina de Engenharia de Dados, ministrada pelo professor André Britto de Carvalho, na Universidade Federal de Sergipe (UFS).

O projeto contempla três etapas: implementação de um banco de dados relacional PostgreSQL, modelagem e implementação de um banco NoSQL MongoDB e integração de dados em um Data Warehouse utilizando Apache Hop.

Os bancos de dados estão hospedados na Amazon Web Services (AWS).

---

## Estrutura do Repositório

```text
Projeto-ED/
|-- parte1/
|   |-- parte1-relacional.py
|
|-- parte2/
|   |-- setup-mongodb.py
|   |-- popular-mongodb.py
|   |-- main-mongodb.py
|
|-- parte3/
|   |-- hop/
|   |   |-- 00_workflow_principal.hwf
|   |   |-- 00_workflow_versao_A_completo.hwf
|   |   |-- 00_workflow_versao_B_graduacao.hwf
|   |   |-- 15 pipelines ETL (.hpl)
|   |   |-- project-config.json
|   |-- csv/
|   |-- sql/
|   |-- docs/
|
|-- .gitignore
|-- README.md
```

---

## Tecnologias Utilizadas

- Python 3, FastAPI, Uvicorn e Pydantic.
- PostgreSQL hospedado no AWS RDS.
- MongoDB 7 em container Docker no AWS EC2.
- Apache Hop 2.20.0.
- SQL e MongoDB Aggregation Pipeline.
- Data Warehouse e modelagem dimensional.
- PyMongo e python-dotenv.
- pgAdmin 4, MongoDB Compass e draw.io.
- Git e GitHub.

---

## Configuração do Ambiente

### 1. Instalar dependências

```bash
python -m pip install -r requirements.txt
```

O arquivo requirements.txt inclui as dependências das duas APIs.

### 2. Configurar as conexões

Criar um arquivo `.env` com as configurações fornecidas pelos responsáveis:

```env
DB_HOST=ENDPOINT_RDS
DB_PORT=5432
DB_NAME=universidade
DB_USER=USUARIO
DB_PASSWORD=SUA_SENHA
MONGO_URI=mongodb://USUARIO:SENHA@IP_PUBLICO_EC2:27017/?authSource=admin
```

As credenciais reais não devem ser publicadas no GitHub.

---

## Parte 1 — Banco de Dados Relacional (PostgreSQL)

Implementação do esquema relacional universidade em PostgreSQL, hospedado no Amazon RDS, com uma API FastAPI para operações CRUD.

### Entidades contempladas

- Usuário.
- Professor.
- Leciona.
- Turma.

### Como executar

```bash
python -m uvicorn parte1-relacional:app --app-dir parte1 --reload --port 8001
```

Swagger: http://127.0.0.1:8001/docs

[Código-fonte da Parte 1](./parte1/)

---

## Parte 2 — Modelagem e CRUD NoSQL (MongoDB)

Mapeamento das 16 tabelas relacionais em 12 coleções MongoDB, combinando referências e documentos embutidos.

### Modelagem

Coleções independentes:

- usuarios
- professores
- departamentos
- cursos
- estudantes
- vinculos
- disciplinas
- semestres
- salas
- horarios

Coleções com documentos embutidos:

- projetos: planos[]
- turmas: professores[], alocacoes[] e matriculas[]

### Restrições de Integridade

| Restrição | Mecanismo utilizado |
|---|---|
| Chaves e unicidade | Índices únicos e filtros parciais |
| Domínio | Validadores $jsonSchema |
| NOT NULL | Campos required e bsonType |
| Integridade referencial | Validação na camada da aplicação FastAPI |

### Como executar

Para uma instalação inicial, em ambiente autorizado:

```bash
python parte2/setup-mongodb.py
python parte2/popular-mongodb.py
```

Para iniciar a API:

```bash
python -m uvicorn main-mongodb:app --app-dir parte2 --reload --port 8002
```

Swagger: http://127.0.0.1:8002/docs

### Endpoints do CRUD

| Entidade | Rotas |
|---|---|
| Usuários | POST /usuarios, GET /usuarios, GET /usuarios/{cpf}, PUT /usuarios/{cpf}, DELETE /usuarios/{cpf} |
| Cursos | POST /cursos, GET /cursos, GET /cursos/{id_curso}, PUT /cursos/{id_curso}, DELETE /cursos/{id_curso} |
| Estudantes | POST /estudantes, GET /estudantes, GET /estudantes/{mat_estudante}, PUT /estudantes/{mat_estudante}, DELETE /estudantes/{mat_estudante} |
| Vínculos | POST /vinculos, GET /vinculos, GET /vinculos/{id_vinculo}, PUT /vinculos/{id_vinculo}, DELETE /vinculos/{id_vinculo} |

[Código-fonte da Parte 2](./parte2/)

---

## Parte 3 - Integracao de Dados e Data Warehouse

Projeto prático de Engenharia de Dados. O Data Warehouse usa PostgreSQL no Amazon RDS, esquema `dw`, e rotinas Apache Hop 2.20.0. Integra a base relacional `universidade`, sua representação MongoDB e os arquivos do portal [Dados Abertos UFS — Ensino](https://dados.ufs.br/group/ensino).

### Estrutura prevista

```text
parte3/
  hop/     # projeto Hop, metadados, 15 pipelines .hpl e workflow .hwf
  csv/     # unidades_academicas.csv, componentes_curriculares.csv, docentes.csv
           # turmas_2020.csv a turmas_2026.csv
  sql/     # scripts auxiliares fornecidos neste pacote
  docs/    # esquema estrela (PNG, SVG e fonte DOT)
```

Este diretorio contem os 15 pipelines Apache Hop, o workflow principal, os 10 arquivos CSV, os scripts SQL auxiliares, a documentacao e o diagrama do esquema estrela. As credenciais reais nao sao disponibilizadas no repositorio por motivos de seguranca.

### Instalação e execução

1. Disponibilizar PostgreSQL 15 ou superior (a restrição `UNIQUE NULLS NOT DISTINCT` requer essa versão) e MongoDB acessível na AWS. Verificar a versão com `SHOW server_version;`.
2. No RDS, criar o database `dw_universidade` e o login `etl_user` se ainda não existirem. Definir a senha em ambiente privado, nunca no Git. Para uma instalação nova, executar `sql/01_criar_dw.sql` e `sql/02_views.sql` como administrador conectado a esse database. Para atualizar uma instalação pré-existente sem perder dados, fazer backup e executar `sql/07_migracao_codigos_negocio.sql` (com script de reversão em `sql/08_reversao_codigos_negocio.sql`).
3. No Hop, abrir/importar o projeto cuja pasta inicial é `hop/`. Configurar `bd_fonte` (PostgreSQL `universidade`), `bd_destino` (PostgreSQL `dw_universidade`, login `etl_user`) e `mongo_fonte` (MongoDB `universidade`). Obter host, usuário e senha pelos responsáveis. Configurar a execução local. Não publicar senhas nem arquivos de conexão que as contenham.
4. Conferir os quatro caminhos CSV com `${PROJECT_HOME}/../csv/`, sendo `PROJECT_HOME` a pasta `hop/`. No pipeline `14_csv_turmas_staging.hpl`, manter a expressão `turmas_202[0-6]\.csv`, UTF-8, cabeçalho, separador vírgula, aspas duplas, quebras de linha dentro de campos delimitados e a transformação `Normalizar aspas duplas` (`""` → `"` em `componente_curricular`), evitando que as duas turmas de graduação `ARQUI0090` fiquem sem correspondência. Verificar que todos os sete arquivos foram encontrados.
5. Abrir `00_workflow_principal.hwf` (**Versão B — padrão de entrega**, `APENAS_GRADUACAO = true`, filtrando exclusivamente `nivel = 'G'` na tabela fato UFS enquanto preserva todas as disciplinas em `dim_disciplina`, inclusive os 333 componentes `RMU%`) ou explicitamente `00_workflow_versao_B_graduacao.hwf` (`APENAS_GRADUACAO = true`). Caso deseje executar todos os níveis acadêmicos na tabela fato, usar `00_workflow_versao_A_completo.hwf` (**Versão A**, `APENAS_GRADUACAO = false`) ou passar `-p APENAS_GRADUACAO=false` via CLI. A ordem é 01–05 (PostgreSQL), 06–10 (MongoDB), 11–14 (CSV), 15 (integração SQL em lote), Success. Ao alternar entre Versão A e Versão B em qualquer direção, o pipeline 15 reconcilia automaticamente as linhas UFS na `fato_turma` (removendo apenas associações UFS fora do conjunto esperado, sem perda das linhas `UNIV-` e sem duplicidades). Em DW migrado a partir do snapshot original, espera-se `20.174` registros em `dim_disciplina` (preservando sem exclusões destrutivas o registro auxiliar legado não referenciado `UFS-PEND-7d931edb10e7b4558033cc8e49443cf4`), enquanto em uma reconstrução completa a partir de tabelas vazias espera-se `20.173` disciplinas (`29` registros `UFS-PEND-*` em vez de `30`). Para demonstração a partir de DW vazio, usar `sql/04_limpeza_CONTROLADA.sql` (com backup prévio).
6. Executar `sql/03_validacao_dw.sql` e comparar as fontes. `sql/06_auditoria_postgresql_fonte.sql` é executado no banco fonte, não no DW. Conferir também a extração MongoDB e os registros CRUD relevantes, inclusive chaves e valores que divergem entre as fontes.
7. Para a demonstração com DW vazio, fazer backup antes. Somente com todas as fontes disponíveis e autorização, usar `sql/04_limpeza_CONTROLADA.sql` (por padrão desfaz a limpeza; ler instruções internas), executar o workflow e repetir a validação. Executar novamente o workflow sem limpar para testar ausência de duplicidades. Não limpar o banco de origem.

### Modelo e tratamento dos dados

![Esquema estrela](./parte3/docs/esquema_estrela.png)

As dimensões representam departamento, disciplina, professor e semestre. A granularidade da fato é uma associação de turma, disciplina, semestre e professor. Uma turma com vários professores possui múltiplas linhas, com as métricas da turma repetidas. Para calcular matrículas globais da UFS, agrupar por identificação de turma antes de somar. Matrículas não representam alunos únicos.

- **Separação entre identificadores técnicos e códigos de negócio:** para evitar colisões entre fontes sem dificultar consultas SQL simples, as dimensões separam a chave técnica (com restrição `UNIQUE`) dos campos de negócio (expostos via colunas geradas `STORED` no PostgreSQL, indexadas sem unicidade artificial):
  - `dw.dim_disciplina`: preserva a identidade técnica em `codigo_tecnico` (`UFS-<id_componente>`, `UFS-PEND-<md5>` ou código original UNIV), mantém `codigo_original` para compatibilidade e disponibiliza o código de negócio em `codigo` (`COALESCE(NULLIF(TRIM(codigo_original), ''), CASE WHEN codigo_tecnico LIKE 'UFS-%' THEN NULL ELSE codigo_tecnico END)`), evitando vazar prefixos técnicos mesmo em eventuais registros futuros sem `codigo_original`. O atributo `departamento_responsavel` também é armazenado sem prefixo técnico `UFS-`. O relacionamento com turmas compara código e nome normalizados; para correspondência ausente ou ambígua, cria-se registro auxiliar sem inventar créditos ou departamento.
  - `dw.dim_departamento`: preserva a identidade técnica em `codigo_tecnico` (`UFS-<SIGLA>` para UFS e sigla direta para UNIV) e disponibiliza a sigla original sem prefixo técnico em `codigo`. Registros de fontes distintas com a mesma sigla (`DCOMP`, `DMA`, `DFI`, `DECAT` e `DEL`) não são fundidos artificialmente. Os dois códigos ausentes no cadastro recebem descrição limpa (`Não informado (CAA)` e `Não informado (UFS)`).
  - `dw.dim_professor`: preserva a chave técnica `identificador` (`mat_professor` para UNIV e `'UFS-' || MD5(nome)` para UFS, já que o SIAPE dos CSVs é mascarado) e disponibiliza o identificador original em `codigo` apenas quando real (matrícula UNIV), permanecendo `NULL` para docentes da UFS sem inventar SIAPEs. Os valores originais de jornada e formação são preservados em `jornada_trabalho_original` e `formacao_original`, enquanto as colunas geradas `jornada_trabalho` (`DEDICAÇÃO EXCLUSIVA` → `DE`, `40 HORAS SEMANAIS` → `40h`, `20 HORAS SEMANAIS` → `20h`) e `formacao` (`DOUTORADO` → `Doutorado`, `MESTRADO` → `Mestrado`, `ESPECIALIZAÇÃO` → `Especialização`, `GRADUAÇÃO` → `Graduação`, `PÓS-DOUTORADO` → `Pós-Doutorado`, `SEM TITULAÇÃO` → `Sem Titulação`) padronizam apenas equivalências comprovadas entre fontes, mantendo `NULL` para os 1.755 docentes históricos e preservando `nome` e `departamento_lotacao` sem alteração de grafia ou remoção de acentos.
  - `dw.dim_semestre`: mantém `ano` e `periodo` diretamente consultáveis (`UNIQUE (ano, periodo)`).
- **Versão B (padrão de entrega, `APENAS_GRADUACAO = true`) vs. Versão A (`APENAS_GRADUACAO = false`):**
  - Na **Versão B (padrão)**, todas as disciplinas da UFS e UNIV (inclusive os `333` componentes `RMU%` de nível `R`) são preservadas em `dw.dim_disciplina` (`20.174` em DW migrado ou `20.173` em carga do zero), todas as `27` turmas UNIV permanecem na fato e apenas as turmas UFS com nível `G` confirmado por `(codigo, nome)` entram em `dw.fato_turma` (`72.934` turmas UFS / `93.181` associações / `1.405.168` matrículas deduplicadas; total na fato: `93.208` linhas; `0` turmas RMU na fato), incluindo as duas turmas `ARQUI0090` (`26` matrículas) recuperadas pela normalização de aspas duplas em `14_csv_turmas_staging.hpl`. Turmas UFS de nível desconhecido (`UFS-PEND`, `63` turmas / `93` associações) ficam fora da fato na Versão B por não terem nível `G` confirmado.
  - Na **Versão A (`00_workflow_versao_A_completo.hwf` ou `-p APENAS_GRADUACAO=false`)**, todas as `80.862` turmas UFS (`104.316` associações, `1.524.714` matrículas, incluindo os `333` componentes `RMU%` de nível `R` com `609` turmas / `890` associações) e as `27` turmas UNIV são integradas em `dw.fato_turma` (`104.343` linhas no total), com o recorte de graduação também disponível em `dw.v_fato_graduacao` (`d.nivel = 'G'`).
  - **Diferença esperada em `dim_disciplina` entre DW migrado e reconstrução do zero:** após a correção de aspas duplas do componente `ARQUI0090` (`UFS-30784`), as duas turmas de `2020/1` passam a casar exatamente com `UFS-30784`. Em um banco pré-existente migrado, o antigo registro auxiliar não referenciado `UFS-PEND-7d931edb10e7b4558033cc8e49443cf4` é preservado em `dim_disciplina` (`20.174` disciplinas, sem exclusão destrutiva em dimensões), enquanto numa reconstrução limpa a partir das tabelas vazias esse registro auxiliar não é gerado (`20.173` disciplinas, com `29` `UFS-PEND-*` em vez de `30`).
- A identidade técnica das turmas UFS usa MD5 da representação JSONB dos 18 campos da staging. Duplicatas integralmente idênticas são tratadas como uma linha de origem. Alterações no conteúdo podem mudar a chave, portanto a carga foi projetada para o snapshot utilizado; não é uma estratégia completa de atualização incremental de dados mutáveis.
- As turmas sem docentes mantêm a FK de professor nula. A média, aprovados (nota >= 5) e reprovados (nota < 5) são nulos quando indisponíveis. Os CSVs da UFS não contêm notas.
- Os bancos PostgreSQL e MongoDB utilizam a chave `UNIV-` na identificação de turmas na tabela fato (`identificacao_turma`). Alterações em registros presentes apenas no PostgreSQL ou apenas no MongoDB são integradas sem conflito; em registros espelhados existentes em ambas as fontes, a etapa MongoDB (`06–10`) executa após a etapa PostgreSQL (`01–05`), sobrescrevendo valores divergentes conforme a ordem do workflow.

#### Exemplos de consultas simples e analíticas

As dimensões podem ser consultadas diretamente por códigos e atributos de negócio, sem prefixos técnicos nem tabelas de staging:

```sql
-- Disciplinas pelo código original de negócio (333 RMU nas versões A e B)
SELECT id_disciplina, codigo, codigo_tecnico, nome, departamento_responsavel, creditos, nivel
FROM dw.dim_disciplina
WHERE codigo ILIKE 'RMU%';

-- Departamentos pela sigla original (retorna registros de todas as fontes)
SELECT * FROM dw.dim_departamento WHERE codigo = 'DCOMP';

-- Professores por nome, jornada padronizada, formação padronizada ou lotação (com ILIKE)
SELECT * FROM dw.dim_professor WHERE nome = 'Prof A';
SELECT * FROM dw.dim_professor WHERE jornada_trabalho = 'DE';
SELECT * FROM dw.dim_professor WHERE formacao = 'Doutorado';
SELECT * FROM dw.dim_professor WHERE departamento_lotacao ILIKE '%computação%';

-- Semestres por ano
SELECT * FROM dw.dim_semestre WHERE ano = 2025;

-- Consulta analítica partindo da tabela fato com JOIN na dimensão (Versão B: 0 turmas pois RMU é nível R; Versão A: 890 associações / 609 turmas)
SELECT f.identificacao_turma, d.codigo, d.nome, s.ano, s.periodo, f.qtd_matriculados
FROM dw.fato_turma f
JOIN dw.dim_disciplina d ON f.id_disciplina = d.id_disciplina
JOIN dw.dim_semestre s ON f.id_semestre = s.id_semestre
WHERE d.codigo ILIKE 'RMU%';

-- Consulta analítica das turmas de graduação (ex.: ARQUI0090 recuperada na Versão B)
SELECT f.identificacao_turma, d.codigo, d.nome, d.nivel, s.ano, s.periodo, f.qtd_matriculados
FROM dw.fato_turma f
JOIN dw.dim_disciplina d ON f.id_disciplina = d.id_disciplina
JOIN dw.dim_semestre s ON f.id_semestre = s.id_semestre
WHERE d.codigo = 'ARQUI0090';

-- Totalização correta no grão turma (evita somar matrículas repetidas quando há múltiplos docentes)
WITH turma AS (
  SELECT f.identificacao_turma, s.ano, MAX(f.qtd_matriculados) AS matriculados
  FROM dw.fato_turma f
  JOIN dw.dim_semestre s USING (id_semestre)
  WHERE f.identificacao_turma LIKE 'UFS-%'
  GROUP BY 1, 2
)
SELECT ano, COUNT(*) AS turmas, SUM(matriculados) AS matriculas
FROM turma
GROUP BY ano
ORDER BY ano;
```

### Resultados de referência

| Indicador | Versão A (opcional) | Versão B (padrão) |
|---|---:|---:|
| Departamentos | 240 | 240 |
| Disciplinas *(migrado / carga do zero)* | 20.174 / 20.173 | 20.174 / 20.173 |
| Professores (chaves técnicas) | 3.580 | 3.580 |
| Semestres | 37 | 37 |
| Fato (associações) | 104.343 | 93.208 |
| Turmas distintas | 80.889 | 72.961 |
| Turmas UFS | 80.862 | 72.934 |
| Associações UFS | 104.316 | 93.181 |
| Matrículas UFS, origem e DW | 1.524.714 | 1.405.168 |
| Turmas UNIV | 27 | 27 |
| Turmas nível G confirmado | 72.934 | 72.934 |
| Turmas UFS de nível desconhecido (`UFS-PEND`) | 63 | 0 *(excluídas da fato)* |

#### Versão B — Graduação (padrão)

| Ano | Turmas UFS | Matrículas |
|---|---:|---:|
| 2020 | 10.136 | 199.826 |
| 2021 | 10.386 | 199.134 |
| 2022 | 9.589 | 188.371 |
| 2023 | 9.687 | 198.156 |
| 2024 | 10.704 | 205.399 |
| 2025 | 11.100 | 209.330 |
| 2026 | 11.332 | 204.952 |
| Total | 72.934 | 1.405.168 |

#### Versão A — Todos os níveis

| Ano | Turmas UFS | Associações |
|---|---:|---:|
| 2020 | 11.217 | 14.553 |
| 2021 | 11.406 | 14.538 |
| 2022 | 10.673 | 13.975 |
| 2023 | 10.829 | 14.134 |
| 2024 | 11.955 | 15.458 |
| 2025 | 12.277 | 15.567 |
| 2026 | 12.505 | 16.091 |

Os resultados correspondem aos arquivos utilizados na entrega. A execução dos 15 pipelines foi validada na AWS em 14/12/2026, com conferência das contagens, métricas, integridade referencial e ausência de duplicidades. A reconstrução do DW a partir de tabelas vazias e a reexecução do workflow foram testadas em ambiente local controlado. A portabilidade em outro computador e todos os possíveis cenários de CRUD não foram integralmente verificados. Caso os CSVs sejam atualizados, as verificações de quantidade do pipeline 15 deverão ser revisadas.

### Segurança e entrega

- Não enviar credenciais, arquivos `.env` reais ou metadados com senha ao repositório. Senhas ofuscadas pelo Hop também devem ser protegidas. Se já expostas, solicitar rotação aos responsáveis.
- Versionar modelos de configuração sem segredos e documentar como preencher as conexões. Verificar `git status` e revisar o conteúdo antes de publicar.
- Incluir os CSVs ou um meio confiável de obter exatamente o snapshot utilizado; conferir limites de tamanho do repositório.
- Consolidar os códigos das Partes 1 e 2 e o relatório da Parte 2 com evidências dos métodos CRUD, além dos vídeos já gravados e links conforme orientações de entrega.
- Usar `sql/05_consultas_apresentacao.sql` para demonstrar o efeito da carga e explicar o tratamento das turmas com múltiplos professores.


### Modelos de conexao

Os modelos sem credenciais estao em docs/conexoes-exemplo/.

Copiar bd_fonte.json e bd_destino.json para hop/metadata/rdbms/.
Copiar mongo_fonte.json para hop/metadata/mongodb-connection/.
Preencher as conexoes pelo Apache Hop com os dados fornecidos
privadamente pelos responsaveis e testar as tres conexoes.

Importar hop/ como projeto, com projeto pai default,
e utilizar a configuracao de execucao local.

Nao versionar os metadados preenchidos com credenciais.
A versao original dos pipelines foi testada no ambiente do grupo.
Os modelos de conexao precisam ser configurados no novo ambiente.


---

## Segurança

As credenciais reais devem ser obtidas privadamente com os responsáveis pelos bancos de dados. Não publicar senhas, arquivos .env preenchidos, chaves privadas ou backups.

---

Universidade Federal de Sergipe — UFS

Disciplina: Engenharia de Dados — 2026


## Integrantes

- Ana Laylla Medeiros Rocha
- Raíssa Cavalcante de Albuquerque Bitencurte
- Natalia da Silva dos Santos


## Documentacao complementar

- [Script SQL original](./parte1/universidade-dump-engdados.sql)
- [Relatorio da Parte 2](./parte2/docs/Relatorio_Parte_2_Grupo.docx)
- [Diagrama MongoDB](./parte2/docs/diagrama_mongodb_universidade.xml)
- [Documentacao da integracao](./parte3/)

## Videos de demonstracao

- Parte 1 - PostgreSQL: https://youtu.be/WDwfIfH8A-E
- Parte 2 - MongoDB: https://youtu.be/ntSQz6sjSsA
- Parte 3 - Apresentacao presencial.

