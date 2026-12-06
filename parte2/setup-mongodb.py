import os
from dotenv import load_dotenv
from pymongo import MongoClient, ASCENDING

load_dotenv()

client = MongoClient(os.getenv("MONGO_URI"))
db = client["universidade"]

def criar_colecao(nome, validator):
    if nome in db.list_collection_names():
        db.command("collMod", nome, validator={"$jsonSchema": validator}, validationLevel="strict")
        print(f"Validador atualizado: {nome}")
    else:
        db.create_collection(nome, validator={"$jsonSchema": validator}, validationLevel="strict")
        print(f"Coleção criada: {nome}")

# 1. usuarios
criar_colecao("usuarios", {
    "bsonType": "object",
    "required": ["cpf", "nome"],
    "properties": {
        "cpf": {"bsonType": ["int", "long"]},
        "nome": {"bsonType": "string", "maxLength": 100},
        "data_nascimento": {"bsonType": ["string", "date", "null"]},
        "email": {"bsonType": ["array", "null"], "items": {"bsonType": "string"}},
        "telefone": {"bsonType": ["array", "null"], "items": {"bsonType": "string"}},
        "login": {"bsonType": ["string", "null"], "maxLength": 45},
        "senha": {"bsonType": ["string", "null"], "maxLength": 32}
    }
})
db.usuarios.create_index([("cpf", ASCENDING)], unique=True)
db.usuarios.create_index(
    [("login", ASCENDING)],
    unique=True,
    partialFilterExpression={"login": {"$type": "string"}}
)

# 2. professores
criar_colecao("professores", {
    "bsonType": "object",
    "required": ["mat_professor"],
    "properties": {
        "mat_professor": {"bsonType": "string", "maxLength": 7},
        "cpf": {"bsonType": ["int", "long", "null"]},
        "departamento": {"bsonType": ["string", "null"], "maxLength": 5},
        "formacao": {"enum": ["Graduação", "Especialização", "Mestrado", "Doutorado", None]},
        "data_admissao": {"bsonType": ["string", "date", "null"]},
        "tipo_jornada_trabalho": {"enum": ["20h", "40h", "DE", None]},
        "salario": {"bsonType": ["double", "int", "null"]}
    }
})
db.professores.create_index([("mat_professor", ASCENDING)], unique=True)
db.professores.create_index(
    [("cpf", ASCENDING)],
    unique=True,
    partialFilterExpression={"cpf": {"$type": ["int", "long"]}}
)

# 3. departamentos
criar_colecao("departamentos", {
    "bsonType": "object",
    "required": ["cod_depto", "nome"],
    "properties": {
        "cod_depto": {"bsonType": "string", "maxLength": 5},
        "nome": {"bsonType": "string", "maxLength": 50},
        "chefe": {"bsonType": ["string", "null"], "maxLength": 7},
        "orcamento": {"bsonType": ["double", "int", "null"], "minimum": 0, "exclusiveMinimum": True},
        "comissal": {"bsonType": ["double", "int", "null"]}
    }
})
db.departamentos.create_index([("cod_depto", ASCENDING)], unique=True)

# 4. cursos
criar_colecao("cursos", {
    "bsonType": "object",
    "required": ["idCurso", "nome", "turno"],
    "properties": {
        "idCurso": {"bsonType": "int"},
        "nome": {"bsonType": "string", "maxLength": 100},
        "grau": {"enum": ["Bacharelado", "Licenciatura Plena", None]},
        "turno": {"enum": ["Matutino", "Vespertino", "Noturno", "Turno Indefinido"]},
        "campus": {"bsonType": ["string", "null"], "maxLength": 100},
        "nivel": {"enum": ["Graduação", "Mestrado", "Doutorado", "Lato", None]}
    }
})
db.cursos.create_index([("idCurso", ASCENDING)], unique=True)
db.cursos.create_index(
    [("nome", ASCENDING), ("turno", ASCENDING), ("campus", ASCENDING), ("nivel", ASCENDING)],
    unique=True
)

# 5. estudantes
criar_colecao("estudantes", {
    "bsonType": "object",
    "required": ["mat_estudante"],
    "properties": {
        "mat_estudante": {"bsonType": "string", "maxLength": 7},
        "cpf": {"bsonType": ["int", "long", "null"]},
        "MC": {"bsonType": ["double", "int", "null"]},
        "ano_ingresso": {"bsonType": ["int", "null"]}
    }
})
db.estudantes.create_index([("mat_estudante", ASCENDING)], unique=True)
db.estudantes.create_index(
    [("cpf", ASCENDING)],
    unique=True,
    partialFilterExpression={"cpf": {"$type": ["int", "long"]}}
)

# 6. vinculos
criar_colecao("vinculos", {
    "bsonType": "object",
    "required": ["idVinculo"],
    "properties": {
        "idVinculo": {"bsonType": "int"},
        "mat_estudante": {"bsonType": ["string", "null"], "maxLength": 7},
        "curso": {"bsonType": ["int", "null"]},
        "data_entrada": {"bsonType": ["string", "date", "null"]},
        "status": {"enum": ["Ativo", "Cancelada", "Formando", "Graduado", None]},
        "data_saida": {"bsonType": ["string", "date", "null"]}
    }
})
db.vinculos.create_index([("idVinculo", ASCENDING)], unique=True)

# 7. projetos (embute planos)
criar_colecao("projetos", {
    "bsonType": "object",
    "required": ["id_projeto"],
    "properties": {
        "id_projeto": {"bsonType": "int"},
        "descricao": {"bsonType": ["string", "null"]},
        "planos": {
            "bsonType": "array",
            "items": {
                "bsonType": "object",
                "required": ["mat_estudante", "ano"],
                "properties": {
                    "mat_professor": {"bsonType": ["string", "null"], "maxLength": 7},
                    "mat_estudante": {"bsonType": "string", "maxLength": 7},
                    "ano": {"bsonType": "int"}
                }
            }
        }
    }
})
db.projetos.create_index([("id_projeto", ASCENDING)], unique=True)

# 8. disciplinas
criar_colecao("disciplinas", {
    "bsonType": "object",
    "required": ["cod_disc", "nome"],
    "properties": {
        "cod_disc": {"bsonType": "string", "maxLength": 8},
        "nome": {"bsonType": "string", "maxLength": 40},
        "pre_req": {"bsonType": ["string", "null"], "maxLength": 8},
        "creditos": {"bsonType": ["int", "null"], "minimum": 1, "maximum": 11},
        "depto_responsavel": {"bsonType": ["string", "null"], "maxLength": 5}
    }
})
db.disciplinas.create_index([("cod_disc", ASCENDING)], unique=True)

# 9. semestres
criar_colecao("semestres", {
    "bsonType": "object",
    "required": ["ano", "semestre"],
    "properties": {
        "ano": {"bsonType": "int"},
        "semestre": {"bsonType": "int"},
        "data_inicio": {"bsonType": ["string", "date", "null"]},
        "data_fom": {"bsonType": ["string", "date", "null"]}
    }
})
db.semestres.create_index([("ano", ASCENDING), ("semestre", ASCENDING)], unique=True)

# 10. salas
criar_colecao("salas", {
    "bsonType": "object",
    "required": ["id_sala"],
    "properties": {
        "id_sala": {"bsonType": "int"},
        "descricao": {"bsonType": ["string", "null"]}
    }
})
db.salas.create_index([("id_sala", ASCENDING)], unique=True)

# 11. horarios
criar_colecao("horarios", {
    "bsonType": "object",
    "required": ["id_horario", "dia", "slot"],
    "properties": {
        "id_horario": {"bsonType": "int"},
        "dia": {"bsonType": "string", "maxLength": 15},
        "slot": {"bsonType": "int"}
    }
})
db.horarios.create_index([("id_horario", ASCENDING)], unique=True)

# 12. turmas (embute leciona, alocacao e cursa)
criar_colecao("turmas", {
    "bsonType": "object",
    "required": ["id_turma", "cod_disc"],
    "properties": {
        "id_turma": {"bsonType": "int"},
        "cod_disc": {"bsonType": "string", "maxLength": 8},
        "numero": {"bsonType": ["int", "null"]},
        "ano": {"bsonType": ["int", "null"]},
        "semestre": {"bsonType": ["int", "null"]},
        "professores": {"bsonType": "array", "items": {"bsonType": "string", "maxLength": 7}},
        "alocacoes": {
            "bsonType": "array",
            "items": {
                "bsonType": "object",
                "required": ["id_horario", "id_sala"],
                "properties": {
                    "id_horario": {"bsonType": "int"},
                    "id_sala": {"bsonType": "int"}
                }
            }
        },
        "matriculas": {
            "bsonType": "array",
            "items": {
                "bsonType": "object",
                "required": ["mat_estudante"],
                "properties": {
                    "mat_estudante": {"bsonType": "string", "maxLength": 7},
                    "nota": {"bsonType": ["double", "int", "null"]}
                }
            }
        }
    }
})
db.turmas.create_index([("id_turma", ASCENDING)], unique=True)
db.turmas.create_index(
    [("cod_disc", ASCENDING), ("numero", ASCENDING), ("semestre", ASCENDING), ("ano", ASCENDING)],
    unique=True
)

print("Setup do MongoDB concluído com sucesso!")