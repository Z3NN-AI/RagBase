"""Example: load verified knowledge cards from SQLite into agentmemory (http://127.0.0.1:3111).
Ejemplo: carga fichas verificadas desde SQLite en agentmemory.

Expected files in ./datos (not in git):
  fichas_idiomas.sqlite, fichas_idiomas_v03.sqlite  table t(nombre, idioma, larga, larga_ok, ...)  -> concepts
  fijas.sqlite                                      table ficha(nombre, tipo, respuesta, estado)    -> authors, books
Adapt fichas() to your own data. Each card is stored as "Ficha de finanzas (<tipo>): <nombre>\n\n<texto>",
which is the header the MemBase app uses to show the card name. Safe to re-run: skips unchanged cards and
replaces the ones whose text changed in the source (e.g. after fixing an error).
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
    # Las fichas que ya hay, por su cabecera ("Ficha de finanzas (concepto): EBITDA")
    ya = {}
    for m in call("/memories")["memories"]:
        ya.setdefault(m["content"].split("\n", 1)[0], []).append(m)
    nuevas = saltadas = cambiadas = 0
    for nombre, tipo, texto in fichas():
        content = f"Ficha de finanzas ({tipo}): {nombre}\n\n{texto.strip()}"
        viejas = ya.get(content.split("\n", 1)[0], [])
        if any(m["content"] == content for m in viejas):
            saltadas += 1
            continue
        if viejas:  # el texto cambió en el origen: se borra la versión vieja
            cambiadas += 1
            print(f"cambia: {nombre}")
            if not dry:
                for m in viejas:
                    call("/forget", {"memoryId": m["id"]})
        else:
            nuevas += 1
        if not dry:
            r = call("/remember", {"content": content, "type": "fact", "concepts": ["finanzas", tipo, nombre]})
            if not r.get("success", True) or "memory" not in r:
                sys.exit(f"Error con {nombre}: {r}")
    print(f"{'(simulado) ' if dry else ''}nuevas: {nuevas}, actualizadas: {cambiadas}, sin cambios: {saltadas}")


if __name__ == "__main__":
    main()
