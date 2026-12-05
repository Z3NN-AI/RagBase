"""Actualiza los String Catalogs (.xcstrings) con las claves que extrae Xcode al compilar y el inglés de EN.

Uso: compila las dos apps (xcodebuild ... -derivedDataPath build) y luego: python3 scripts/traducciones.py
- Si aparece una clave sin inglés, el script la lista y termina con error: añádela a EN.
- Los demás idiomas (polaco, alemán… añadidos con Xcode) se conservan; al final dice cuánto tiene traducido cada uno.
"""
import glob, json, sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
EN = {
    # Mcp
    "Busca en la agent memory: fichas de finanzas y lo que guarden los agentes.": "Searches the agent memory: knowledge cards and whatever your agents saved.",
    "Buscar": "Search",
    "Concepto, autor o libro (ej. margen de seguridad)": "Concept, author or book (e.g. margin of safety)",
    "Concepto, autor, libro o pregunta": "Concept, author, book or question",
    "Consultar": "Ask",
    "Consultar ${consulta}": "Ask ${consulta}",
    "Consultar la memoria de Mcp": "Ask Mcp's memory",
    "De la memoria de Mcp, ficha «%@»: %@": "From Mcp's memory, card “%1$@”: %2$@",
    "Ficha de Mcp": "Mcp card",
    "La memoria de agentes (agentmemory) no responde en este Mac. Hay que arrancarla.": "The agent memory (agentmemory) is not responding on this Mac. It needs to be started.",
    "Mcp — memoria de agentes": "Mcp — agent memory",
    "No tengo nada sobre «%@» en la memoria de Mcp.": "I have nothing about “%@” in Mcp's memory.",
    "Sin resultados.": "No results.",
    "También hay fichas de: %@.": "There are also cards on: %@.",
    "agentmemory no responde en %@.": "agentmemory is not responding at %@.",
    # archivoSiri
    "Ajustes": "Settings",
    # selector de idioma (las dos apps)
    "Idioma": "Language",
    "El del sistema": "System default",
    "Reabrir para aplicar": "Reopen to apply",
    "Alto": "High",
    "Automático": "Auto",
    "BM25": "BM25",
    "BM25 ↔ Vectores: %.2f": "BM25 ↔ Vectors: %.2f",
    "Bajo": "Low",
    "Busca en tu servidor RAG y devuelve los trozos más útiles con su fuente.": "Searches your RAG server and returns the most useful passages with their source.",
    "Búsqueda": "Search",
    "CAG (todo)": "CAG (all)",
    "CAG (top N)": "CAG (top N)",
    "Candidatos: %lld": "Candidates: %lld",
    "Colecciones": "Collections",
    "Consultar el archivo RAG": "Ask the RAG archive",
    "Del archivo RAG sobre «%@»:": "From the RAG archive about “%@”:",
    "El cargado": "The loaded one",
    "El cargado (%@)": "The loaded one (%@)",
    "El servidor RAG no responde (%@).": "The RAG server is not responding (%@).",
    "El servidor RAG no responde. Hay que arrancarlo.": "The RAG server is not responding. It needs to be started.",
    "Elegir otro modelo hace que el servidor lo cargue en memoria.": "Choosing another model makes the server load it into memory.",
    "Enviar": "Send",
    "Esfuerzo": "Effort",
    "Fuentes (top): %lld": "Sources (top): %lld",
    "Fuentes nuevas: %lld": "New sources: %lld",
    "Fuentes nuevas: %lld (y %lld ya leídas)": "New sources: %1$lld (and %2$lld already read)",
    "Hechos del grafo: %lld": "Graph facts: %lld",
    "Híbrida": "Hybrid",
    "KAG (grafo + RAG)": "KAG (graph + RAG)",
    "LLM": "LLM",
    "Medio": "Medium",
    "Modelo": "Model",
    "Máx. contexto: %lldk car.": "Max. context: %lldk chars",
    "Método": "Method",
    "Nativ": "Nativ",
    "No encuentro nada sobre «%@» en el archivo RAG.": "I can't find anything about “%@” in the RAG archive.",
    "Nueva conversación": "New conversation",
    "Parado.": "Stopped.",
    "Parar": "Stop",
    "Pensar (razonamiento)": "Think (reasoning)",
    "Por libro (máx.): %lld": "Per book (max.): %lld",
    "Pregunta (Intro para enviar)": "Question (Return to send)",
    "Pregunta o tema": "Question or topic",
    "Pregunta o tema (ej. flujo de caja libre)": "Question or topic (e.g. free cash flow)",
    "Pregunta sobre tus documentos. El modelo responde con las fuentes del RAG y las cita con [n].": "Ask about your documents. The model answers using the RAG sources and cites them as [n].",
    "Preguntar": "Ask",
    "RAG": "RAG",
    "RAG + reranker": "RAG + reranker",
    "Razonamiento (%lld car.)": "Reasoning (%lld chars)",
    "Reintentar": "Retry",
    "Servidor": "Server",
    "Servidor RAG:": "RAG server:",
    "Similitud mín.: %.2f": "Min. similarity: %.2f",
    "Sin ninguna marcada = todas.": "None selected = all.",
    "Tipo": "Type",
    "Vectores": "Vectors",
    "archivoSiri — RAG": "archivoSiri — RAG",
    "oMLX": "oMLX",
    "solo palabras": "keywords only",
}
FRASES = {"Consulta ${applicationName}": "Ask ${applicationName}", "Pregunta a ${applicationName}": "Query ${applicationName}"}
INFOPLIST = {"NSLocalNetworkUsageDescription": ("Para buscar en tu servidor RAG de la red local.",
                                                "To search your RAG server on the local network.")}
NO_TRADUCIR = {"%@"}


def catalogo(ruta, claves, tabla):
    """Mezcla con el catálogo que ya hay: conserva los otros idiomas y quita las claves que el código ya no usa."""
    viejo = json.loads(ruta.read_text()).get("strings", {}) if ruta.exists() else {}
    strings = {}
    for k in sorted(claves):
        if k in NO_TRADUCIR:
            strings[k] = {"shouldTranslate": False}
            continue
        entrada = viejo.get(k, {})
        entrada.pop("shouldTranslate", None)
        entrada.setdefault("localizations", {})["en"] = {"stringUnit": {"state": "translated", "value": tabla[k]}}
        strings[k] = entrada
    return {"sourceLanguage": "es", "strings": strings, "version": "1.0"}


def cobertura(cat):
    """{idioma: (traducidas, total)} sin contar el español (es el idioma de origen)."""
    claves = [e for e in cat["strings"].values() if e.get("shouldTranslate", True)]
    idiomas = {l for e in claves for l in e.get("localizations", {})} - {"es"}
    return {l: (sum(l in e.get("localizations", {}) for e in claves), len(claves)) for l in sorted(idiomas)}


def main():
    claves = {}
    for f in glob.glob(str(RAIZ / "build/Build/Intermediates.noindex/*/Release/*/Objects-normal/arm64/*.stringsdata")):
        target = Path(f).parts[-4].removesuffix(".build")
        for tabla, items in json.load(open(f))["tables"].items():
            claves.setdefault((target, tabla), set()).update(i["key"] for i in items)
    if not claves:
        sys.exit("No hay .stringsdata: compila antes las dos apps en ./build")
    faltan = sorted({k for (_, t), ks in claves.items() if t == "Localizable" for k in ks if k not in EN and k not in NO_TRADUCIR})
    if faltan:
        sys.exit("Faltan traducciones:\n" + "\n".join(faltan))
    for target, carpeta in (("Mcp", "Mcp"), ("archivoSiri", "ArchivoSiri")):
        loc = claves.get((target, "Localizable"), set())
        ruta = RAIZ / carpeta / "Localizable.xcstrings"
        cat = catalogo(ruta, loc, EN)
        ruta.write_text(json.dumps(cat, ensure_ascii=False, indent=2))
        frases = claves.get((target, "AppShortcuts"), set()) | set(FRASES)
        ruta = RAIZ / carpeta / "AppShortcuts.xcstrings"
        ruta.write_text(json.dumps(catalogo(ruta, frases, FRASES), ensure_ascii=False, indent=2))
        if target == "archivoSiri":
            ruta = RAIZ / carpeta / "InfoPlist.xcstrings"
            viejo = json.loads(ruta.read_text())["strings"] if ruta.exists() else {}
            for k, (es, en) in INFOPLIST.items():
                locs = viejo.setdefault(k, {}).setdefault("localizations", {})
                locs["es"] = {"stringUnit": {"state": "translated", "value": es}}
                locs["en"] = {"stringUnit": {"state": "translated", "value": en}}
            ruta.write_text(json.dumps({"sourceLanguage": "es", "strings": viejo, "version": "1.0"}, ensure_ascii=False, indent=2))
        idiomas = ", ".join(f"{l} {n}/{t}" for l, (n, t) in cobertura(cat).items())
        print(f"{target}: {len(loc)} textos, {len(frases)} frases de Siri · traducido: {idiomas}")


if __name__ == "__main__":
    main()
