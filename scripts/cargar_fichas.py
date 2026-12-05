"""Example: load verified knowledge cards from SQLite into agentmemory (http://127.0.0.1:3111).
Ejemplo: carga fichas verificadas desde SQLite en agentmemory.

Expected files in ./datos (not in git):
  fichas_idiomas.sqlite, fichas_idiomas_v03.sqlite  table t(nombre, idioma, larga, larga_ok, ...)  -> concepts
  fijas.sqlite                                      table ficha(nombre, tipo, respuesta, estado)    -> authors, books
Adapt fichas() to your own data. Each card is stored as "Ficha de finanzas (<tipo>): <nombre>\n\n<texto>",
which is the header the MEMbase app uses to show the card name. Safe to re-run: skips titles that already exist.
Usage: python3 scripts/cargar_fichas.py [--dry-run]
"""
import json, sqlite3, sys, urllib.request
from pathlib import Path

API = "http://127.0.0.1:3111/agentmemory"
DATOS = Path(__file__).resolve().parent.parent / "datos"


def call(path, body=None):
    req = urllib.request.Request(API + path, json.dumps(body).encode() if body else None,
                                 {"Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=30) as r:
        return json.load(r)


def fichas():
    for db in ("fichas_idiomas.sqlite", "fichas_idiomas_v03.sqlite"):
        con = sqlite3.connect(f"file:{DATOS / db}?mode=ro", uri=True)
        for nombre, larga in con.execute("SELECT nombre, larga FROM t WHERE idioma='es' AND larga_ok=1 ORDER BY nombre"):
            yield nombre, "concepto", larga
    con = sqlite3.connect(f"file:{DATOS / 'fijas.sqlite'}?mode=ro", uri=True)
    yield from con.execute("SELECT nombre, tipo, respuesta FROM ficha "
                           "WHERE tipo IN ('autor','libro') AND estado='verificada' ORDER BY tipo, nombre")


def main():
    dry = "--dry-run" in sys.argv
    ya = {m["title"] for m in call("/memories")["memories"]}
    nuevas = saltadas = 0
    for nombre, tipo, texto in fichas():
        content = f"Ficha de finanzas ({tipo}): {nombre}\n\n{texto.strip()}"
        if content[:80] in ya:
            saltadas += 1
            continue
        if not dry:
            r = call("/remember", {"content": content, "type": "fact", "concepts": ["finanzas", tipo, nombre]})
            if not r.get("success", True) or "memory" not in r:
                sys.exit(f"Error con {nombre}: {r}")
        nuevas += 1
    print(f"{'(simulado) ' if dry else ''}nuevas: {nuevas}, ya estaban: {saltadas}")


if __name__ == "__main__":
    main()
