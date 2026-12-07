import os
from typing import List, Literal, Optional
from dotenv import load_dotenv
from fastapi import FastAPI, HTTPException
from pydantic import BaseModel
from pymongo import MongoClient
from pymongo.errors import DuplicateKeyError, WriteError

load_dotenv()

client = MongoClient(os.getenv("MONGO_URI"))
db = client["universidade"]

app = FastAPI(
    title="API Universidade - Parte 2 (MongoDB)",
    description="CRUD de usuários, cursos, estudantes e vínculos com validação de integridade referencial.",
)

# Funções auxiliares

def proximo_id(colecao, campo: str) -> int:
    ultimo = colecao.find_one(sort=[(campo, -1)], projection={campo: 1, "_id": 0})
    return (ultimo[campo] + 1) if ultimo and campo in ultimo else 1


def tratar_erro_mongo(e: Exception):
    if isinstance(e, DuplicateKeyError):
        raise HTTPException(
            status_code=409,
            detail=f"Violação de restrição de chave/unicidade: {e.details.get('keyValue')}",
        )
    if isinstance(e, WriteError):
        raise HTTPException(
            status_code=400,
            detail=f"Violação de restrição de domínio ou NOT NULL ($jsonSchema): {e.details.get('errmsg')}",
        )
    raise HTTPException(status_code=500, detail=str(e))

def filtrar_campos_update(dados: BaseModel) -> dict:
    placeholders = ("string", "", 0, 0.0, ["string"], [])
    return {
        campo: valor
        for campo, valor in dados.model_dump().items()
        if valor is not None and valor not in placeholders
    }


# Modelos Pydantic (Schemas de entrada)

class UsuarioCreate(BaseModel):
    cpf: int
    nome: str
    data_nascimento: Optional[str] = None
    email: Optional[List[str]] = None
    telefone: Optional[List[str]] = None
    login: Optional[str] = None
    senha: Optional[str] = None


class UsuarioUpdate(BaseModel):
    nome: Optional[str] = None
    data_nascimento: Optional[str] = None
    email: Optional[List[str]] = None
    telefone: Optional[List[str]] = None
    login: Optional[str] = None
    senha: Optional[str] = None


class CursoCreate(BaseModel):
    nome: str
    grau: Optional[Literal["Bacharelado", "Licenciatura Plena"]] = None
    turno: Literal["Matutino", "Vespertino", "Noturno", "Turno Indefinido"]
    campus: Optional[str] = None
    nivel: Optional[Literal["Graduação", "Mestrado", "Doutorado", "Lato"]] = None


class CursoUpdate(BaseModel):
    nome: Optional[str] = None
    grau: Optional[Literal["Bacharelado", "Licenciatura Plena"]] = None
    turno: Optional[Literal["Matutino", "Vespertino", "Noturno", "Turno Indefinido"]] = None
    campus: Optional[str] = None
    nivel: Optional[Literal["Graduação", "Mestrado", "Doutorado", "Lato"]] = None


class EstudanteCreate(BaseModel):
    mat_estudante: str
    cpf: Optional[int] = None
    MC: Optional[float] = None
    ano_ingresso: Optional[int] = None


class EstudanteUpdate(BaseModel):
    cpf: Optional[int] = None
    MC: Optional[float] = None
    ano_ingresso: Optional[int] = None


class VinculoCreate(BaseModel):
    mat_estudante: Optional[str] = None
    curso: Optional[int] = None
    data_entrada: Optional[str] = None
    status: Optional[Literal["Ativo", "Cancelada", "Formando", "Graduado"]] = None
    data_saida: Optional[str] = None


class VinculoUpdate(BaseModel):
    mat_estudante: Optional[str] = None
    curso: Optional[int] = None
    data_entrada: Optional[str] = None
    status: Optional[Literal["Ativo", "Cancelada", "Formando", "Graduado"]] = None
    data_saida: Optional[str] = None


# CRUD : usuario

@app.post("/usuarios", status_code=201, tags=["Usuários"])
def criar_usuario(usuario: UsuarioCreate):
    doc = usuario.model_dump()
    try:
        db.usuarios.insert_one(doc)
    except (DuplicateKeyError, WriteError) as e:
        tratar_erro_mongo(e)
    doc.pop("_id", None)
    return doc


@app.get("/usuarios", tags=["Usuários"])
def listar_usuarios():
    return list(db.usuarios.find({}, {"_id": 0}))


@app.get("/usuarios/{cpf}", tags=["Usuários"])
def buscar_usuario(cpf: int):
    doc = db.usuarios.find_one({"cpf": cpf}, {"_id": 0})
    if not doc:
        raise HTTPException(status_code=404, detail="Usuário não encontrado.")
    return doc


@app.put("/usuarios/{cpf}", tags=["Usuários"])
def atualizar_usuario(cpf: int, dados: UsuarioUpdate):
    campos = filtrar_campos_update(dados)
    if not campos:
        raise HTTPException(status_code=400, detail="Nenhum campo válido informado para atualização.")
    try:
        res = db.usuarios.update_one({"cpf": cpf}, {"$set": campos})
    except (DuplicateKeyError, WriteError) as e:
        tratar_erro_mongo(e)
    if res.matched_count == 0:
        raise HTTPException(status_code=404, detail="Usuário não encontrado.")
    return db.usuarios.find_one({"cpf": cpf}, {"_id": 0})


@app.delete("/usuarios/{cpf}", tags=["Usuários"])
def deletar_usuario(cpf: int):
    res = db.usuarios.delete_one({"cpf": cpf})
    if res.deleted_count == 0:
        raise HTTPException(status_code=404, detail="Usuário não encontrado.")
    # Integridade referencial: ON DELETE SET NULL em estudantes e professores
    db.estudantes.update_many({"cpf": cpf}, {"$set": {"cpf": None}})
    db.professores.update_many({"cpf": cpf}, {"$set": {"cpf": None}})
    return {"mensagem": f"Usuário {cpf} removido com sucesso (referências definidas como null)."}


# CRUD : cursos

@app.post("/cursos", status_code=201, tags=["Cursos"])
def criar_curso(curso: CursoCreate):
    doc = {
        "idCurso": proximo_id(db.cursos, "idCurso"),
        **curso.model_dump(),
    }
    try:
        db.cursos.insert_one(doc)
    except (DuplicateKeyError, WriteError) as e:
        tratar_erro_mongo(e)
    doc.pop("_id", None)
    return doc


@app.get("/cursos", tags=["Cursos"])
def listar_cursos():
    return list(db.cursos.find({}, {"_id": 0}))


@app.get("/cursos/{id_curso}", tags=["Cursos"])
def buscar_curso(id_curso: int):
    doc = db.cursos.find_one({"idCurso": id_curso}, {"_id": 0})
    if not doc:
        raise HTTPException(status_code=404, detail="Curso não encontrado.")
    return doc


@app.put("/cursos/{id_curso}", tags=["Cursos"])
def atualizar_curso(id_curso: int, dados: CursoUpdate):
    campos = filtrar_campos_update(dados)
    if not campos:
        raise HTTPException(status_code=400, detail="Nenhum campo válido informado para atualização.")
    try:
        res = db.cursos.update_one({"idCurso": id_curso}, {"$set": campos})
    except (DuplicateKeyError, WriteError) as e:
        tratar_erro_mongo(e)
    if res.matched_count == 0:
        raise HTTPException(status_code=404, detail="Curso não encontrado.")
    return db.cursos.find_one({"idCurso": id_curso}, {"_id": 0})


@app.delete("/cursos/{id_curso}", tags=["Cursos"])
def deletar_curso(id_curso: int):
    res = db.cursos.delete_one({"idCurso": id_curso})
    if res.deleted_count == 0:
        raise HTTPException(status_code=404, detail="Curso não encontrado.")
    # Integridade referencial: ON DELETE SET NULL em vinculos
    db.vinculos.update_many({"curso": id_curso}, {"$set": {"curso": None}})
    return {"mensagem": f"Curso {id_curso} removido com sucesso (vínculos atualizados para null)."}


# CRUD : estudantes

@app.post("/estudantes", status_code=201, tags=["Estudantes"])
def criar_estudante(estudante: EstudanteCreate):
    # Validação de FK: cpf deve existir em usuarios
    if estudante.cpf is not None and not db.usuarios.find_one({"cpf": estudante.cpf}):
        raise HTTPException(
            status_code=400,
            detail=f"Integridade referencial violada: CPF {estudante.cpf} não existe em usuarios.",
        )
    doc = estudante.model_dump()
    try:
        db.estudantes.insert_one(doc)
    except (DuplicateKeyError, WriteError) as e:
        tratar_erro_mongo(e)
    doc.pop("_id", None)
    return doc


@app.get("/estudantes", tags=["Estudantes"])
def listar_estudantes():
    return list(db.estudantes.find({}, {"_id": 0}))


@app.get("/estudantes/{mat_estudante}", tags=["Estudantes"])
def buscar_estudante(mat_estudante: str):
    doc = db.estudantes.find_one({"mat_estudante": mat_estudante}, {"_id": 0})
    if not doc:
        raise HTTPException(status_code=404, detail="Estudante não encontrado.")
    return doc


@app.put("/estudantes/{mat_estudante}", tags=["Estudantes"])
def atualizar_estudante(mat_estudante: str, dados: EstudanteUpdate):
    campos = filtrar_campos_update(dados)
    if not campos:
        raise HTTPException(status_code=400, detail="Nenhum campo válido informado para atualização.")
    if "cpf" in campos and not db.usuarios.find_one({"cpf": campos["cpf"]}):
        raise HTTPException(
            status_code=400,
            detail=f"Integridade referencial violada: CPF {campos['cpf']} não existe em usuarios.",
        )
    try:
        res = db.estudantes.update_one({"mat_estudante": mat_estudante}, {"$set": campos})
    except (DuplicateKeyError, WriteError) as e:
        tratar_erro_mongo(e)
    if res.matched_count == 0:
        raise HTTPException(status_code=404, detail="Estudante não encontrado.")
    return db.estudantes.find_one({"mat_estudante": mat_estudante}, {"_id": 0})


@app.delete("/estudantes/{mat_estudante}", tags=["Estudantes"])
def deletar_estudante(mat_estudante: str):
    if db.projetos.find_one({"planos.mat_estudante": mat_estudante}):
        raise HTTPException(
            status_code=409,
            detail="Estudante possui planos de pesquisa vinculados."
        )
    res = db.estudantes.delete_one({"mat_estudante": mat_estudante})
    if res.deleted_count == 0:
        raise HTTPException(status_code=404, detail="Estudante não encontrado.")
    # Integridade referencial: ON DELETE SET NULL em vinculos e ON DELETE CASCADE em turmas.matriculas
    db.vinculos.update_many({"mat_estudante": mat_estudante}, {"$set": {"mat_estudante": None}})
    db.turmas.update_many({}, {"$pull": {"matriculas": {"mat_estudante": mat_estudante}}})
    return {"mensagem": f"Estudante {mat_estudante} removido com sucesso."}


# CRUD : vinculos

@app.post("/vinculos", status_code=201, tags=["Vínculos"])
def criar_vinculo(vinculo: VinculoCreate):
    # Validação de FKs: mat_estudante em estudantes e curso em cursos
    if vinculo.mat_estudante is not None and not db.estudantes.find_one({"mat_estudante": vinculo.mat_estudante}):
        raise HTTPException(
            status_code=400,
            detail=f"Integridade referencial violada: estudante {vinculo.mat_estudante} não existe.",
        )
    if vinculo.curso is not None and not db.cursos.find_one({"idCurso": vinculo.curso}):
        raise HTTPException(
            status_code=400,
            detail=f"Integridade referencial violada: curso {vinculo.curso} não existe.",
        )
    doc = {
        "idVinculo": proximo_id(db.vinculos, "idVinculo"),
        **vinculo.model_dump(),
    }
    try:
        db.vinculos.insert_one(doc)
    except (DuplicateKeyError, WriteError) as e:
        tratar_erro_mongo(e)
    doc.pop("_id", None)
    return doc


@app.get("/vinculos", tags=["Vínculos"])
def listar_vinculos():
    return list(db.vinculos.find({}, {"_id": 0}))


@app.get("/vinculos/{id_vinculo}", tags=["Vínculos"])
def buscar_vinculo(id_vinculo: int):
    doc = db.vinculos.find_one({"idVinculo": id_vinculo}, {"_id": 0})
    if not doc:
        raise HTTPException(status_code=404, detail="Vínculo não encontrado.")
    return doc


@app.put("/vinculos/{id_vinculo}", tags=["Vínculos"])
def atualizar_vinculo(id_vinculo: int, dados: VinculoUpdate):
    campos = filtrar_campos_update(dados)
    if not campos:
        raise HTTPException(status_code=400, detail="Nenhum campo válido informado para atualização.")
    if "mat_estudante" in campos and not db.estudantes.find_one({"mat_estudante": campos["mat_estudante"]}):
        raise HTTPException(
            status_code=400,
            detail=f"Integridade referencial violada: estudante {campos['mat_estudante']} não existe.",
        )
    if "curso" in campos and not db.cursos.find_one({"idCurso": campos["curso"]}):
        raise HTTPException(
            status_code=400,
            detail=f"Integridade referencial violada: curso {campos['curso']} não existe.",
        )
    try:
        res = db.vinculos.update_one({"idVinculo": id_vinculo}, {"$set": campos})
    except (DuplicateKeyError, WriteError) as e:
        tratar_erro_mongo(e)
    if res.matched_count == 0:
        raise HTTPException(status_code=404, detail="Vínculo não encontrado.")
    return db.vinculos.find_one({"idVinculo": id_vinculo}, {"_id": 0})


@app.delete("/vinculos/{id_vinculo}", tags=["Vínculos"])
def deletar_vinculo(id_vinculo: int):
    res = db.vinculos.delete_one({"idVinculo": id_vinculo})
    if res.deleted_count == 0:
        raise HTTPException(status_code=404, detail="Vínculo não encontrado.")
    return {"mensagem": f"Vínculo {id_vinculo} removido com sucesso."}