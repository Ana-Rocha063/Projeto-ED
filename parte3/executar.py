import argparse
import os
import subprocess
import sys
from pathlib import Path
from uuid import UUID

from dotenv import load_dotenv

from extrair import ROOT


def main():
    parser = argparse.ArgumentParser(description="Executa a extração e o pipeline Apache Hop")
    parser.add_argument("--hop", required=True, type=Path, help="Diretório da instalação do Apache Hop")
    parser.add_argument("--csv", type=Path, default=ROOT / "dados")
    parser.add_argument("--baixar", action="store_true", help="Baixa CSVs ausentes")
    parser.add_argument("--lote", type=UUID, help="Reexecuta o pipeline com um lote já preparado")
    args = parser.parse_args()

    launcher = args.hop.resolve() / ("hop-run.bat" if os.name == "nt" else "hop-run.sh")
    if not launcher.is_file():
        parser.error(f"Executável do Apache Hop ausente: {launcher}")

    load_dotenv(ROOT.parent / ".env")
    os.environ.setdefault("DW_PORT", "5432")
    os.environ.setdefault("DW_SSLMODE", "require")
    lote = args.lote
    if lote is None:
        comando = [sys.executable, str(ROOT / "extrair.py"), "--csv", str(args.csv.resolve())]
        if args.baixar:
            comando.append("--baixar")
        lote = UUID(subprocess.check_output(comando, text=True).strip())

    ambiente_hop = {
        chave: valor for chave, valor in os.environ.items()
        if not chave.startswith(("DB_", "MONGO_"))
    }
    ambiente_hop["HOP_IMPORT_ENVIRONMENT_VARIABLES"] = "Y"
    projeto = ROOT / "hop"
    print(f"Lote preparado: {lote}", flush=True)
    subprocess.run(
        [str(launcher), f"--project-locations=universidade-ed={projeto}", "--project=universidade-ed",
         "--runconfig=local", f"--file={projeto / 'carregar-estrela.hpl'}", f"--parameters=LOTE_ID={lote}"],
        cwd=launcher.parent,
        env=ambiente_hop,
        check=True,
    )


if __name__ == "__main__":
    main()
