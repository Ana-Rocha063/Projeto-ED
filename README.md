# Projeto-ED — Engenharia de Dados (`universidade`)

Repositório desenvolvido para a disciplina de Engenharia de Dados, contemplando a implementação e manipulação do banco de dados acadêmico **`universidade`** em dois paradigmas: **Relacional (PostgreSQL)** na Parte 1 e **NoSQL Orientado a Documentos (MongoDB)** na Parte 2, ambos hospedados na **AWS**.

---

## Estrutura do Repositório

```text
Projeto-ED/
├── .env                         # Variáveis de ambiente (não versionado)
├── parte1/                      # Parte 1 — Banco Relacional (PostgreSQL)
│   ├── universidade.sql         # Script DDL/DML do esquema relacional
│   └── main.py                  # API FastAPI (CRUD PostgreSQL)
└── parte2/                      # Parte 2 — Banco NoSQL (MongoDB)
    ├── setup-mongodb.py         # Criação das 12 coleções, $jsonSchema e índices únicos
    ├── popular-mongodb.py       # Carga inicial dos dados no MongoDB
    └── main-mongo.py            # API FastAPI (CRUD MongoDB + integridade referencial)
```

---

## Tecnologias Utilizadas

* **Linguagem e API:** Python 3, FastAPI, Uvicorn, Pydantic
* **Banco Relacional (Parte 1):** PostgreSQL (AWS RDS)
* **Banco NoSQL (Parte 2):** MongoDB 7 em container Docker (AWS EC2 `t3.micro`)
* **Drivers e Utilitários:** `pymongo`, `python-dotenv`
* **Visualização e Modelagem:** pgAdmin 4, MongoDB Compass, draw.io

---

## Configuração do Ambiente

### 1. Instalar dependências

```bash
pip install fastapi uvicorn pymongo python-dotenv
```

*(Para a Parte 1, instale também o driver PostgreSQL utilizado, como `psycopg2-binary` ou `sqlalchemy`.)*

### 2. Configurar o arquivo `.env`

Crie um arquivo `.env` na raiz do repositório com as credenciais dos bancos na AWS:

```env
# Parte 1 - PostgreSQL (AWS RDS)
DATABASE_URL=postgresql://USUARIO:SENHA@ENDPOINT_RDS:5432/universidade

# Parte 2 - MongoDB (AWS EC2)
MONGO_URI=mongodb://comp:SUA_SENHA@IP_PUBLICO_EC2:27017/?authSource=admin
```

> **Atenção:** Adicione `.env` e arquivos `.pem` ao `.gitignore` para não expor credenciais no GitHub.

---

## Parte 1 — Banco de Dados Relacional (PostgreSQL)

A Parte 1 implementa o esquema relacional `universidade` no PostgreSQL hospedado no AWS RDS e disponibiliza uma API FastAPI para operações CRUD.

### Como executar

```bash
uvicorn parte1.parte1-relacional:app --reload --port 8001
```

Acesse a documentação interativa (Swagger) em: `http://127.0.0.1:8001/docs`

---

## Parte 2 — Mapeamento e CRUD NoSQL (MongoDB)

### Modelagem e Garantia de Restrições

Todas as **16 tabelas** do modelo relacional foram representadas em **12 coleções** no MongoDB, combinando **Referência** (para entidades independentes) e **Aninhamento (*Embedding*)** (para tabelas associativas e atributos multivalorados):

* **Coleções independentes:** `usuarios`, `professores`, `departamentos`, `cursos`, `estudantes`, `vinculos`, `disciplinas`, `semestres`, `salas`, `horarios`.
* **Coleções com documentos embutidos:**
  * `projetos` (embute `planos[]`)
  * `turmas` (embute `professores[]`, `alocacoes[]` e `matriculas[]`)

As restrições do modelo relacional foram garantidas em duas camadas:

| Restrição | Como foi garantida no MongoDB |
| :--- | :--- |
| **Chave (`PK` / `UNIQUE`)** | Índices únicos (`unique=True`) e filtros parciais (`partialFilterExpression`) em campos anuláveis. |
| **Domínio (`ENUM`, `CHECK`, tipos)** | Validação nativa com `$jsonSchema` (`enum`, `maxLength`, `minimum`, `maximum`, `exclusiveMinimum`). |
| **Obrigatoriedade (`NOT NULL`)** | Array `required` no `$jsonSchema` com `bsonType` sem `"null"`. |
| **Integridade Referencial (`FK`)** | Validação na camada da aplicação (`main_mongo.py`) antes de inserções/atualizações e tratamento de `ON DELETE SET NULL` / `CASCADE` nas remoções. |

### Como executar a Parte 2

1. **Criar as coleções, validadores e índices:**
   ```bash
   python3 parte2/setup-mongodb.py
   ```
2. **Popular o banco com os dados iniciais:**
   ```bash
   python3 parte2/popular-mongodb.py
   ```
3. **Subir a API FastAPI (CRUD):**
   ```bash
   python3 -m uvicorn main-mongodb:app --app-dir parte2 --reload --port 8002
   ```

Acesse o Swagger em: `http://127.0.0.1:8002/docs`

### Endpoints do CRUD (Parte 2)

| Entidade | Rotas disponíveis |
| :--- | :--- |
| **Usuários** | `POST /usuarios`, `GET /usuarios`, `GET /usuarios/{cpf}`, `PUT /usuarios/{cpf}`, `DELETE /usuarios/{cpf}` |
| **Cursos** | `POST /cursos`, `GET /cursos`, `GET /cursos/{id_curso}`, `PUT /cursos/{id_curso}`, `DELETE /cursos/{id_curso}` |
| **Estudantes** | `POST /estudantes`, `GET /estudantes`, `GET /estudantes/{mat_estudante}`, `PUT /estudantes/{mat_estudante}`, `DELETE /estudantes/{mat_estudante}` |
| **Vínculos** | `POST /vinculos`, `GET /vinculos`, `GET /vinculos/{id_vinculo}`, `PUT /vinculos/{id_vinculo}`, `DELETE /vinculos/{id_vinculo}` |
## Versao final da Parte 3 - Integracao de dados

A implementacao final validada encontra-se em [parte-3-integracao](./parte-3-integracao/README.md).

- 15 pipelines Apache Hop.
- Workflow de integracao automatizado.
- Integracao PostgreSQL, MongoDB e CSVs da UFS.
- Scripts SQL e esquema estrela.
- Teste bem-sucedido de reconstrucao do DW vazio.
- 104.343 registros na tabela fato.

A pasta parte3 corresponde a uma implementacao anterior.
Para a avaliacao, utilizar parte-3-integracao.
