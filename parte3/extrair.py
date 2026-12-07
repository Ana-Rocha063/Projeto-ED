import argparse
import csv
import hashlib
import json
import os
import re
import statistics
import unicodedata
from collections import Counter, defaultdict
from contextlib import closing
from pathlib import Path
from urllib.request import urlopen
from uuid import uuid4

import psycopg2
from dotenv import load_dotenv
from psycopg2.extras import Json, RealDictCursor
from pymongo import MongoClient


ROOT = Path(__file__).resolve().parent
ANOS = range(2020, 2027)
ARQUIVOS = {
    "unidades_academicas": "uni-csv-unidades-academicas-da-ufs",
    "componentes_curriculares": "com-csv-componentes-curriculares-da-ufs",
    "docentes": "doc-csv-docentes-da-ufs",
    **{f"turmas-{ano}": f"tur-csv-turmas-de-{ano}" for ano in ANOS},
}


def baixar(pasta):
    pasta.mkdir(parents=True, exist_ok=True)
    for nome, recurso in ARQUIVOS.items():
        destino = pasta / f"{nome}.csv"
        if destino.exists():
            continue
        conjunto = "turmas" if nome.startswith("turmas-") else nome
        url = f"https://dados.ufs.br/dataset/{conjunto}/resource/{recurso}/download/{recurso}.csv"
        with urlopen(url, timeout=60) as resposta:
            dados = resposta.read()
        temporario = destino.with_suffix(".tmp")
        temporario.write_bytes(dados)
        temporario.replace(destino)


def texto(valor):
    if valor is None:
        return None
    return str(valor).strip() or None


def normalizar(valor):
    sem_acentos = unicodedata.normalize("NFKD", valor or "")
    return " ".join("".join(c for c in sem_acentos if not unicodedata.combining(c)).upper().split())


def inteiro(valor):
    return int(valor) if texto(valor) else None


def registro(origem, chave, **atributos):
    return {"origem": origem, "chave": texto(chave), **atributos}


def csv_ufs(pasta, nome, campos):
    caminho = pasta / f"{nome}.csv"
    with caminho.open(encoding="utf-8-sig", newline="") as arquivo:
        leitor = csv.DictReader(arquivo)
        faltando = set(campos.split()) - set(leitor.fieldnames or ())
        if faltando:
            raise ValueError(f"{caminho.name}: faltam colunas {', '.join(sorted(faltando))}")
        yield from leitor


def extrair_ufs(pasta):
    origem = "ufs"
    departamentos = {}
    aliases = defaultdict(set)
    for d in csv_ufs(pasta, "unidades_academicas", "id_unidade nome sigla sigla_academica"):
        chave = d["id_unidade"].strip()
        departamentos[chave] = registro(origem, chave, codigo=texto(d["sigla"]) or chave, nome=texto(d["nome"]))
        for campo in ("sigla", "sigla_academica", "nome"):
            if texto(d[campo]):
                aliases[normalizar(d[campo])].add(chave)

    def departamento(valor):
        alias = normalizar(valor)
        if not alias:
            return None
        chaves = aliases[alias]
        if len(chaves) == 1:
            return next(iter(chaves))
        chave = f"texto:{alias}"
        departamentos[chave] = registro(origem, chave, codigo=texto(valor), nome=None)
        return chave

    componentes = {}
    disciplinas = {}
    for d in csv_ufs(pasta, "componentes_curriculares", "id_componente nivel codigo nome departamento cr_total ativo"):
        if normalizar(d["nivel"]) not in {"G", "GRADUACAO"}:
            continue
        codigo = normalizar(d["codigo"])
        chave = d["id_componente"].strip()
        disciplinas[chave] = registro(origem, chave, codigo=codigo, nome=texto(d["nome"]),
                                      departamento=departamento(d["departamento"]), cr_total=inteiro(d["cr_total"]))
        componentes.setdefault(codigo, []).append((normalizar(d["nome"]), d["ativo"] == "t", chave))

    professores = {}
    nomes = defaultdict(set)
    for p in csv_ufs(pasta, "docentes", "siape nome tipo_jornada_trabalho formacao lotacao"):
        nome = texto(p["nome"])
        chave = f"catalogo:{normalizar(nome)}:{texto(p['siape'])}:{normalizar(p['lotacao'])}"
        professores[chave] = registro(origem, chave, nome=nome, jornada=texto(p["tipo_jornada_trabalho"]),
                                      formacao=texto(p["formacao"]), departamento=departamento(p["lotacao"]))
        nomes[normalizar(nome)].add(chave)

    turmas = []
    semestres = set()
    ocorrencias = Counter()
    for ano_arquivo in ANOS:
        campos = "ano periodo codigo_componente componente_curricular codigo_turma campus_turma tipo docentes matriculados"
        for t in csv_ufs(pasta, f"turmas-{ano_arquivo}", campos):
            codigo_disciplina = normalizar(t["codigo_componente"])
            candidatos = componentes.get(codigo_disciplina)
            if not candidatos:
                continue
            nome_componente = normalizar(t["componente_curricular"])
            _, _, disciplina = max(candidatos, key=lambda c: (c[0] == nome_componente, c[1], c[2]))
            ano, periodo = inteiro(t["ano"]), inteiro(t["periodo"])
            if ano not in ANOS or periodo is None:
                raise ValueError(f"Ano ou período inválido no arquivo de turmas de {ano_arquivo}")
            semestres.add((ano, periodo))
            docentes = set()
            for nome in re.split(r"[,;]", t["docentes"] or ""):
                nome = texto(nome)
                if nome:
                    chaves = nomes[normalizar(nome)]
                    chave = next(iter(chaves)) if len(chaves) == 1 else f"turmas:{normalizar(nome)}"
                    professores.setdefault(chave, registro(origem, chave, nome=nome))
                    docentes.add(chave)
            # Os CSVs não têm ID de turma. O sufixo preserva ocorrências distintas com a mesma chave.
            identificador = [ano, periodo, codigo_disciplina, t["codigo_turma"], t["campus_turma"], t["tipo"]]
            base = hashlib.sha256(json.dumps(identificador, ensure_ascii=False).encode()).hexdigest()
            ocorrencias[base] += 1
            chave = f"{base}:{ocorrencias[base]}"
            turmas.append(registro(origem, chave, codigo=texto(t["codigo_turma"]), disciplina=disciplina,
                                   ano=ano, periodo=periodo, matriculados=inteiro(t["matriculados"]),
                                   professores=sorted(docentes)))
    return departamentos, professores, disciplinas, semestres, turmas


def extrair_postgres():
    consultas = {
        "departamentos": "SELECT cod_depto, nome FROM universidade.departamento",
        "professores": """SELECT p.mat_professor, u.nome, p.tipo_jornada_trabalho, p.formacao, p.departamento
                          FROM universidade.professor p LEFT JOIN universidade.usuario u USING (cpf)""",
        "disciplinas": "SELECT cod_disc, nome, creditos, depto_responsavel FROM universidade.disciplina",
        "semestres": "SELECT ano, semestre FROM universidade.semestre",
        "turmas": """SELECT t.id_turma, t.cod_disc, t.numero, t.ano, t.semestre,
                     ARRAY(SELECT l.mat_professor FROM universidade.leciona l WHERE l.id_turma = t.id_turma) professores,
                     ARRAY(SELECT c.nota::double precision FROM universidade.cursa c WHERE c.id_turma = t.id_turma) notas
                     FROM universidade.turma t""",
    }
    with closing(psycopg2.connect(
        host=os.environ["DB_HOST"], port=os.getenv("DB_PORT", "5432"),
        dbname=os.environ["DB_NAME"], user=os.environ["DB_USER"], password=os.environ["DB_PASSWORD"],
        sslmode=os.getenv("DB_SSLMODE", "require"), connect_timeout=10,
    )) as conn:
        conn.set_session(readonly=True, isolation_level="REPEATABLE READ")
        with conn.cursor(cursor_factory=RealDictCursor) as cursor:
            resultado = {}
            for entidade, consulta in consultas.items():
                cursor.execute(consulta)
                resultado[entidade] = cursor.fetchall()
            return resultado


def extrair_mongo():
    with MongoClient(os.environ["MONGO_URI"], serverSelectionTimeoutMS=10000) as cliente:
        banco = cliente[os.getenv("MONGO_DB", "universidade")]
        usuarios = {u["cpf"]: u.get("nome") for u in banco.usuarios.find({}, {"cpf": 1, "nome": 1})}
        professores = list(banco.professores.find({}, {"cpf": 1, "mat_professor": 1, "departamento": 1,
                                                       "formacao": 1, "tipo_jornada_trabalho": 1}))
        for professor in professores:
            professor["nome"] = usuarios.get(professor.get("cpf"))
        turmas = list(banco.turmas.find({}, {"id_turma": 1, "cod_disc": 1, "numero": 1, "ano": 1,
                                            "semestre": 1, "professores": 1, "matriculas.nota": 1}))
        for turma in turmas:
            matriculas = turma.pop("matriculas", None)
            turma["notas"] = [m.get("nota") for m in matriculas] if matriculas is not None else None
        return {
            "professores": professores, "turmas": turmas,
            "departamentos": list(banco.departamentos.find({}, {"cod_depto": 1, "nome": 1})),
            "disciplinas": list(banco.disciplinas.find({}, {"cod_disc": 1, "nome": 1, "creditos": 1, "depto_responsavel": 1})),
            "semestres": list(banco.semestres.find({}, {"ano": 1, "semestre": 1})),
        }


def integrar_universidade(postgres, mongo):
    origem = "universidade"
    departamentos, professores, disciplinas, turmas = {}, {}, {}, {}
    semestres = set()
    # MongoDB replica o script acadêmico. Processar PostgreSQL por último para priorizar seus cadastros.
    for fonte, dados in (("mongodb", mongo), ("postgresql", postgres)):
        for d in dados["departamentos"]:
            chave = texto(d["cod_depto"])
            departamentos[chave] = registro(origem, chave, codigo=chave, nome=texto(d.get("nome")))
        for p in dados["professores"]:
            chave = texto(p["mat_professor"])
            professores[chave] = registro(origem, chave, nome=texto(p.get("nome")),
                                          jornada=texto(p.get("tipo_jornada_trabalho")),
                                          formacao=texto(p.get("formacao")),
                                          departamento=texto(p.get("departamento")))
        for d in dados["disciplinas"]:
            chave = texto(d["cod_disc"])
            disciplinas[chave] = registro(origem, chave, codigo=chave, nome=texto(d.get("nome")),
                                          departamento=texto(d.get("depto_responsavel")), cr_total=d.get("creditos"))
        semestres.update((s["ano"], s["semestre"]) for s in dados["semestres"])
        for t in dados["turmas"]:
            disciplina = texto(t["cod_disc"])
            numero, ano, periodo = t.get("numero"), t.get("ano"), t.get("semestre")
            if ano is not None and periodo is not None:
                semestres.add((ano, periodo))
            natural = [disciplina, numero, ano, periodo]
            chave = "|".join(map(str, natural)) if None not in natural else f"{fonte}:{t['id_turma']}"
            docentes = sorted({texto(p) for p in (t.get("professores") or []) if texto(p)})
            anterior = turmas.get(chave)
            notas = t["notas"]
            avaliadas = [n for n in (notas or []) if n is not None]
            metricas = {
                "matriculados": len(notas) if notas is not None else None,
                "media_notas": statistics.mean(avaliadas) if avaliadas else None,
                "aprovados": sum(n >= 5 for n in avaliadas) if avaliadas else None,
                "reprovados": sum(n < 5 for n in avaliadas) if avaliadas else None,
            }
            if anterior:
                docentes = sorted(set(docentes) | set(anterior["professores"]))
                if not avaliadas and (anterior["media_notas"] is not None or not notas):
                    metricas = {campo: anterior[campo] for campo in metricas}
            turmas[chave] = registro(origem, chave, codigo=texto(numero), disciplina=disciplina,
                                     ano=ano, periodo=periodo, professores=docentes, **metricas)
    # Preserva fatos se uma referência for preenchida em apenas uma fonte ou estiver órfã.
    for turma in turmas.values():
        codigo = turma["disciplina"]
        disciplinas.setdefault(codigo, registro(origem, codigo, codigo=codigo))
        for chave in turma["professores"]:
            professores.setdefault(chave, registro(origem, chave))
    return departamentos, professores, disciplinas, semestres, list(turmas.values())


def preparar(pasta):
    ufs = extrair_ufs(pasta)
    universidade = integrar_universidade(extrair_postgres(), extrair_mongo())
    return {
        "departamentos": [*universidade[0].values(), *ufs[0].values()],
        "professores": [*universidade[1].values(), *ufs[1].values()],
        "disciplinas": [*universidade[2].values(), *ufs[2].values()],
        "semestres": [{"ano": ano, "periodo": periodo} for ano, periodo in sorted(universidade[3] | ufs[3])],
        "turmas": universidade[4] + ufs[4],
    }


def conectar_dw():
    return psycopg2.connect(
        host=os.environ["DW_HOST"], port=os.getenv("DW_PORT", "5432"), dbname=os.environ["DW_NAME"],
        user=os.environ["DW_USER"], password=os.environ["DW_PASSWORD"],
        sslmode=os.getenv("DW_SSLMODE", "require"), connect_timeout=10,
    )


def main():
    parser = argparse.ArgumentParser(description="Extrai as fontes para a área de preparação do DW")
    parser.add_argument("--csv", type=Path, default=ROOT / "dados")
    parser.add_argument("--baixar", action="store_true")
    args = parser.parse_args()
    load_dotenv(ROOT.parent / ".env")
    if args.baixar:
        baixar(args.csv)
    lote = preparar(args.csv)
    lote_id = str(uuid4())
    with closing(conectar_dw()) as conn, conn, conn.cursor() as cursor:
        cursor.execute("INSERT INTO etl.lote (id, dados) VALUES (%s, %s)", (lote_id, Json(lote)))
    print(lote_id)


if __name__ == "__main__":
    main()
