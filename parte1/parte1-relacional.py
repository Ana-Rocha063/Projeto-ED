import os
from datetime import date
from enum import Enum
from typing import List, Optional

import psycopg2
from dotenv import load_dotenv
from fastapi import FastAPI, HTTPException
from psycopg2.extras import RealDictCursor
from pydantic import BaseModel

load_dotenv()

app = FastAPI(title="CRUD Relacional - Universidade (Parte 1)")

# estabelecer a conexão com o banco de dados
def get_connection():
    return psycopg2.connect(
        host=os.getenv("DB_HOST"),
        port=os.getenv("DB_PORT", "5432"),
        database=os.getenv("DB_NAME"),
        user=os.getenv("DB_USER"),
        password=os.getenv("DB_PASSWORD"),
        cursor_factory=RealDictCursor,
    )

def limpar(valor):
    if valor in ("string", "", 0, 0.0, ["string"], []):
        return None
    return valor


# ENUM: classes para restringir e validar os dados recebidos pela API para garantir que apenas os valores exatos aceitos pelos tipos ENUM do PostgreSQL cheguem ao banco de dados

class TipoJornada(str, Enum):
    h20 = "20h"
    h40 = "40h"
    de = "DE"


class TipoFormacao(str, Enum):
    graduacao = "Graduação"
    especializacao = "Especialização"
    mestrado = "Mestrado"
    doutorado = "Doutorado"


# modelo pydantic : modelos/classes criadas para cada tabela que vai ser editada : professor, turma, leciona e usuario

class UsuarioCreate(BaseModel):
    cpf: int
    nome: str
    data_nascimento: Optional[date] = None
    email: Optional[List[str]] = None
    telefone: Optional[List[str]] = None
    login: Optional[str] = None
    senha: Optional[str] = None


class UsuarioUpdate(BaseModel):
    nome: str
    data_nascimento: Optional[date] = None
    email: Optional[List[str]] = None
    telefone: Optional[List[str]] = None
    login: Optional[str] = None
    senha: Optional[str] = None


class ProfessorCreate(BaseModel):
    mat_professor: str
    cpf: Optional[int] = None
    departamento: Optional[str] = None
    formacao: Optional[TipoFormacao] = None
    data_admissao: Optional[date] = None
    tipo_jornada_trabalho: Optional[TipoJornada] = None
    salario: Optional[float] = None


class ProfessorUpdate(BaseModel):
    cpf: Optional[int] = None
    departamento: Optional[str] = None
    formacao: Optional[TipoFormacao] = None
    data_admissao: Optional[date] = None
    tipo_jornada_trabalho: Optional[TipoJornada] = None
    salario: Optional[float] = None


class TurmaCreate(BaseModel):
    cod_disc: str
    numero: Optional[int] = None
    ano: Optional[int] = None
    semestre: Optional[int] = None

class TurmaUpdate(BaseModel) :
    cod_disc: Optional[str] = None
    numero: Optional[int] = None
    ano: Optional[int] = None
    semestre: Optional[int] = None


class LecionaModel(BaseModel):
    id_turma: int
    mat_professor: str

class LecionaUpdate(BaseModel):
    id_turma: Optional[int] = None
    mat_professor: Optional[str] = None



# CRUD : usuario

@app.post("/usuarios", tags=["Usuário"])
def criar_usuario(usuario: UsuarioCreate):
    conn = get_connection()
    try:
        with conn.cursor() as cur:
            cur.execute(
                """
                INSERT INTO universidade.usuario
                    (cpf, nome, data_nascimento, email, telefone, login, senha)
                VALUES (%s, %s, %s, %s, %s, %s, %s)
                RETURNING *;
                """,
                (
                    usuario.cpf,
                    usuario.nome,
                    usuario.data_nascimento,
                    usuario.email,
                    usuario.telefone,
                    usuario.login,
                    usuario.senha,
                ),
            )
            novo = cur.fetchone()
            conn.commit()
            return novo
    except psycopg2.Error as e:
        conn.rollback()
        raise HTTPException(status_code=400, detail=str(e).strip())
    finally:
        conn.close()


@app.get("/usuarios", tags=["Usuário"])
def listar_usuarios():
    conn = get_connection()
    try:
        with conn.cursor() as cur:
            cur.execute("SELECT * FROM universidade.usuario ORDER BY cpf;")
            return cur.fetchall()
    finally:
        conn.close()


@app.get("/usuarios/{cpf}", tags=["Usuário"])
def buscar_usuario(cpf: int):
    conn = get_connection()
    try:
        with conn.cursor() as cur:
            cur.execute("SELECT * FROM universidade.usuario WHERE cpf = %s;", (cpf,))
            row = cur.fetchone()
            if not row:
                raise HTTPException(status_code=404, detail="Usuário não encontrado.")
            return row
    finally:
        conn.close()


@app.put("/usuarios/{cpf}", tags=["Usuário"])
def atualizar_usuario(cpf: int, usuario: UsuarioUpdate):
    conn = get_connection()
    try:
        with conn.cursor() as cur:
            cur.execute(
                """
                UPDATE universidade.usuario
                SET nome = COALESCE(%s, nome),
                    data_nascimento = COALESCE(%s, data_nascimento),
                    email = COALESCE(%s, email),
                    telefone = COALESCE(%s, telefone),
                    login = COALESCE(%s, login),
                    senha = COALESCE(%s, senha)
                WHERE cpf = %s
                RETURNING *;
                """,
                (
                    limpar(usuario.nome),
                    usuario.data_nascimento,
                    limpar(usuario.email),
                    limpar(usuario.telefone),
                    limpar(usuario.login),
                    limpar(usuario.senha),
                    cpf,
                ),
            )
            atualizado = cur.fetchone()
            if not atualizado:
                raise HTTPException(status_code=404, detail="Usuário não encontrado.")
            conn.commit()
            return atualizado
    except psycopg2.Error as e:
        conn.rollback()
        raise HTTPException(status_code=400, detail=str(e).strip())
    finally:
        conn.close()


@app.delete("/usuarios/{cpf}", tags=["Usuário"])
def deletar_usuario(cpf: int):
    conn = get_connection()
    try:
        with conn.cursor() as cur:
            cur.execute(
                "DELETE FROM universidade.usuario WHERE cpf = %s RETURNING cpf;",
                (cpf,),
            )
            deletado = cur.fetchone()
            if not deletado:
                raise HTTPException(status_code=404, detail="Usuário não encontrado.")
            conn.commit()
            return {"mensagem": "Usuário removido com sucesso.", "cpf": cpf}
    except psycopg2.Error as e:
        conn.rollback()
        raise HTTPException(status_code=400, detail=str(e).strip())
    finally:
        conn.close()


# CRUD: professor

@app.post("/professores", tags=["Professor"])
def criar_professor(prof: ProfessorCreate):
    conn = get_connection()
    try:
        with conn.cursor() as cur:
            cur.execute(
                """
                INSERT INTO universidade.professor
                    (mat_professor, cpf, departamento, formacao, data_admissao, tipo_jornada_trabalho, salario)
                VALUES (%s, %s, %s, %s, %s, %s, %s)
                RETURNING *;
                """,
                (
                    prof.mat_professor,
                    prof.cpf,
                    prof.departamento,
                    prof.formacao.value if prof.formacao else None,
                    prof.data_admissao,
                    prof.tipo_jornada_trabalho.value if prof.tipo_jornada_trabalho else None,
                    prof.salario,
                ),
            )
            novo = cur.fetchone()
            conn.commit()
            return novo
    except psycopg2.Error as e:
        conn.rollback()
        raise HTTPException(status_code=400, detail=str(e).strip())
    finally:
        conn.close()


@app.get("/professores", tags=["Professor"])
def listar_professores():
    conn = get_connection()
    try:
        with conn.cursor() as cur:
            cur.execute("SELECT * FROM universidade.professor ORDER BY mat_professor;")
            return cur.fetchall()
    finally:
        conn.close()


@app.get("/professores/{mat_professor}", tags=["Professor"])
def buscar_professor(mat_professor: str):
    conn = get_connection()
    try:
        with conn.cursor() as cur:
            cur.execute(
                "SELECT * FROM universidade.professor WHERE mat_professor = %s;",
                (mat_professor,),
            )
            row = cur.fetchone()
            if not row:
                raise HTTPException(status_code=404, detail="Professor não encontrado.")
            return row
    finally:
        conn.close()


@app.put("/professores/{mat_professor}", tags=["Professor"])
def atualizar_professor(mat_professor: str, prof: ProfessorUpdate):
    conn = get_connection()
    try:
        with conn.cursor() as cur:
            cur.execute(
                """
                UPDATE universidade.professor
                SET cpf = COALESCE(%s, cpf),
                    departamento = COALESCE(%s, departamento),
                    formacao = COALESCE(%s, formacao),
                    data_admissao = COALESCE(%s, data_admissao),
                    tipo_jornada_trabalho = COALESCE(%s, tipo_jornada_trabalho),
                    salario = COALESCE(%s, salario)
                WHERE mat_professor = %s
                RETURNING *;
                """,
                (
                    limpar(prof.cpf),
                    limpar(prof.departamento),
                    prof.formacao.value if prof.formacao else None,
                    prof.data_admissao,
                    prof.tipo_jornada_trabalho.value if prof.tipo_jornada_trabalho else None,
                    limpar(prof.salario),
                    mat_professor,
                ),
            )
            atualizado = cur.fetchone()
            if not atualizado:
                raise HTTPException(status_code=404, detail="Professor não encontrado.")
            conn.commit()
            return atualizado
    except psycopg2.Error as e:
        conn.rollback()
        raise HTTPException(status_code=400, detail=str(e).strip())
    finally:
        conn.close()


@app.delete("/professores/{mat_professor}", tags=["Professor"])
def deletar_professor(mat_professor: str):
    conn = get_connection()
    try:
        with conn.cursor() as cur:
            cur.execute(
                "DELETE FROM universidade.professor WHERE mat_professor = %s RETURNING mat_professor;",
                (mat_professor,),
            )
            deletado = cur.fetchone()
            if not deletado:
                raise HTTPException(status_code=404, detail="Professor não encontrado.")
            conn.commit()
            return {"mensagem": "Professor removido com sucesso.", "mat_professor": mat_professor}
    except psycopg2.Error as e:
        conn.rollback()
        raise HTTPException(status_code=400, detail=str(e).strip())
    finally:
        conn.close()


# CRUD: turma

@app.post("/turmas", tags=["Turma"])
def criar_turma(turma: TurmaCreate):
    conn = get_connection()
    try:
        with conn.cursor() as cur:
            # 1. Busca o próximo ID sequencial (ex.: 27 + 1 = 28)
            cur.execute("SELECT COALESCE(MAX(id_turma), 0) + 1 AS novo_id FROM universidade.turma;")
            res = cur.fetchone()
            novo_id = res["novo_id"] if isinstance(res, dict) else res[0]
            cur.execute(
                """
                INSERT INTO universidade.turma (id_turma, cod_disc, numero, ano, semestre)
                VALUES (%s, %s, %s, %s, %s)
                RETURNING *;
                """,
                (novo_id, turma.cod_disc, turma.numero, turma.ano, turma.semestre),
            )
            nova = cur.fetchone()
            conn.commit()
            return nova
    except psycopg2.Error as e:
        conn.rollback()
        raise HTTPException(status_code=400, detail=str(e).strip())
    finally:
        conn.close()


@app.get("/turmas", tags=["Turma"])
def listar_turmas():
    conn = get_connection()
    try:
        with conn.cursor() as cur:
            cur.execute("SELECT * FROM universidade.turma ORDER BY id_turma;")
            return cur.fetchall()
    finally:
        conn.close()


@app.get("/turmas/{id_turma}", tags=["Turma"])
def buscar_turma(id_turma: int):
    conn = get_connection()
    try:
        with conn.cursor() as cur:
            cur.execute("SELECT * FROM universidade.turma WHERE id_turma = %s;", (id_turma,))
            row = cur.fetchone()
            if not row:
                raise HTTPException(status_code=404, detail="Turma não encontrada.")
            return row
    finally:
        conn.close()


@app.put("/turmas/{id_turma}", tags=["Turma"])
def atualizar_turma(id_turma: int, turma: TurmaUpdate):
    conn = get_connection()
    try:
        with conn.cursor() as cur:
            cur.execute(
                """
                UPDATE universidade.turma
                SET cod_disc = COALESCE(%s, cod_disc),
                    numero = COALESCE(%s, numero),
                    ano = COALESCE(%s, ano),
                    semestre = COALESCE(%s, semestre)
                WHERE id_turma = %s
                RETURNING *;
                """,
                (
                    limpar(turma.cod_disc), 
                    limpar(turma.numero), 
                    limpar(turma.ano), 
                    limpar(turma.semestre), 
                    id_turma,
                ),
            )
            atualizada = cur.fetchone()
            if not atualizada:
                raise HTTPException(status_code=404, detail="Turma não encontrada.")
            conn.commit()
            return atualizada
    except psycopg2.Error as e:
        conn.rollback()
        raise HTTPException(status_code=400, detail=str(e).strip())
    finally:
        conn.close()


@app.delete("/turmas/{id_turma}", tags=["Turma"])
def deletar_turma(id_turma: int):
    conn = get_connection()
    try:
        with conn.cursor() as cur:
            cur.execute(
                "DELETE FROM universidade.turma WHERE id_turma = %s RETURNING id_turma;",
                (id_turma,),
            )
            deletada = cur.fetchone()
            if not deletada:
                raise HTTPException(status_code=404, detail="Turma não encontrada.")
            conn.commit()
            return {"mensagem": "Turma removida com sucesso.", "id_turma": id_turma}
    except psycopg2.Error as e:
        conn.rollback()
        raise HTTPException(status_code=400, detail=str(e).strip())
    finally:
        conn.close()


# CRUD: leciona

@app.post("/leciona", tags=["Leciona"])
def criar_leciona(item: LecionaModel):
    conn = get_connection()
    try:
        with conn.cursor() as cur:
            cur.execute(
                """
                INSERT INTO universidade.leciona (id_turma, mat_professor)
                VALUES (%s, %s)
                RETURNING *;
                """,
                (item.id_turma, item.mat_professor),
            )
            novo = cur.fetchone()
            conn.commit()
            return novo
    except psycopg2.Error as e:
        conn.rollback()
        raise HTTPException(status_code=400, detail=str(e).strip())
    finally:
        conn.close()


@app.get("/leciona", tags=["Leciona"])
def listar_leciona():
    conn = get_connection()
    try:
        with conn.cursor() as cur:
            cur.execute("SELECT * FROM universidade.leciona ORDER BY id_turma, mat_professor;")
            return cur.fetchall()
    finally:
        conn.close()


@app.put("/leciona/{id_turma}/{mat_professor}", tags=["Leciona"])
def atualizar_leciona(id_turma: int, mat_professor: str, novo: LecionaUpdate):
    conn = get_connection()
    try:
        with conn.cursor() as cur:
            cur.execute(
                """
                UPDATE universidade.leciona
                SET id_turma = COALESCE(%s, id_turma),
                    mat_professor = COALESCE(%s, mat_professor)
                WHERE id_turma = %s AND mat_professor = %s
                RETURNING *;
                """,
                (
                    limpar(novo.id_turma), 
                    limpar(novo.mat_professor), 
                    id_turma, 
                    mat_professor),
            )
            atualizado = cur.fetchone()
            if not atualizado:
                raise HTTPException(status_code=404, detail="Registro em leciona não encontrado.")
            conn.commit()
            return atualizado
    except psycopg2.Error as e:
        conn.rollback()
        raise HTTPException(status_code=400, detail=str(e).strip())
    finally:
        conn.close()


@app.delete("/leciona/{id_turma}/{mat_professor}", tags=["Leciona"])
def deletar_leciona(id_turma: int, mat_professor: str):
    conn = get_connection()
    try:
        with conn.cursor() as cur:
            cur.execute(
                """
                DELETE FROM universidade.leciona
                WHERE id_turma = %s AND mat_professor = %s
                RETURNING *;
                """,
                (id_turma, mat_professor),
            )
            deletado = cur.fetchone()
            if not deletado:
                raise HTTPException(status_code=404, detail="Registro em leciona não encontrado.")
            conn.commit()
            return {"mensagem": "Associação removida com sucesso.", "registro": deletado}
    except psycopg2.Error as e:
        conn.rollback()
        raise HTTPException(status_code=400, detail=str(e).strip())
    finally:
        conn.close()