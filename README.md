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
|-- parte-3-integracao/
|   |-- hop/
|   |   |-- 00_workflow_principal.hwf
|   |   |-- 15 pipelines ETL (.hpl)
|   |   |-- project-config.json
|   |-- csv/
|   |-- sql/
|   |-- docs/
|   |-- README.md
|
|-- parte3/ (implementacao anterior)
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

## Parte 3 — Integração de Dados e Data Warehouse

Construção de um Data Warehouse em PostgreSQL, hospedado no Amazon RDS, utilizando modelagem dimensional no esquema estrela e processos de ETL implementados no Apache Hop.

### Fontes de Dados

- Banco relacional PostgreSQL da Parte 1.
- Banco MongoDB da Parte 2.
- Portal de Dados Abertos da UFS.
- Unidades acadêmicas.
- Componentes curriculares.
- Docentes.
- Turmas de 2020 a 2026.

### Esquema Estrela

![Esquema estrela](./parte-3-integracao/docs/esquema_estrela.png)

O modelo dimensional é composto por quatro dimensões:

- dim_departamento
- dim_disciplina
- dim_professor
- dim_semestre

A tabela fato_turma armazena as associações entre turmas, professores, disciplinas, departamentos e semestres.

As métricas incluem número de matriculados, média de notas, aprovados e reprovados, quando disponíveis.

### Pipelines ETL

| Pipelines | Responsabilidade |
|---|---|
| 01 a 05 | Extração e integração PostgreSQL |
| 06 a 10 | Extração e integração MongoDB |
| 11 a 14 | Extração dos arquivos CSV da UFS |
| 15 | Integração final dos dados da UFS |

Os 15 pipelines são coordenados pelo workflow 00_workflow_principal.hwf.

### Resultados da Integração

| Indicador | Quantidade |
|---|---:|
| Departamentos | 240 |
| Disciplinas | 20.174 |
| Professores (chaves técnicas) | 3.580 |
| Semestres | 37 |
| Registros na tabela fato | 104.343 |
| Turmas distintas | 80.889 |
| Turmas provenientes da UFS | 80.862 |
| Matrículas provenientes da UFS | 1.524.714 |
| Turmas com nível de graduação confirmado | 72.932 |

A tabela fato preserva os diferentes níveis acadêmicos encontrados nas fontes. A visão dw.v_fato_graduacao permite consultar especificamente as turmas com nível de graduação confirmado.

### Validação

Em 07/12/2026, foi realizado com sucesso o teste de reconstrução do Data Warehouse a partir das tabelas de dimensão e fato vazias.

O workflow restabeleceu as quantidades esperadas nas cinco tabelas. Dois backups de segurança foram realizados antes do teste.

### Como executar

1. Instalar e abrir o Apache Hop.
2. Importar o projeto localizado em parte-3-integracao/hop/.
3. Configurar as conexões bd_fonte, bd_destino e mongo_fonte.
4. Configurar a execução local.
5. Verificar os caminhos dos arquivos CSV.
6. Executar 00_workflow_principal.hwf.
7. Executar os scripts SQL de validação.

Os modelos de conexão sem credenciais estão disponíveis na documentação da Parte 3. Devem ser configurados e testados no ambiente de avaliação.

- [Implementação final da Parte 3](./parte-3-integracao/)
- [Documentação técnica detalhada](./parte-3-integracao/README.md)
- [Pipelines e workflow](./parte-3-integracao/hop/)
- [Scripts SQL](./parte-3-integracao/sql/)
- [Arquivos CSV](./parte-3-integracao/csv/)
- [Portal de Dados Abertos UFS](https://dados.ufs.br/group/ensino)

Para a avaliação, utilizar a pasta parte-3-integracao, correspondente à versão final testada.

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
- [Documentacao da integracao](./parte-3-integracao/README.md)

## Videos de demonstracao

- Parte 1 - PostgreSQL: https://youtu.be/WDwfIfH8A-E
- Parte 2 - MongoDB: https://youtu.be/ntSQz6sjSsA
- Parte 3 - Apresentacao presencial.

