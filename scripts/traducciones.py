"""Actualiza los String Catalogs (.xcstrings) con las claves que extrae Xcode al compilar y el inglés de EN.

Uso: compila las dos apps (xcodebuild ... -derivedDataPath build) y luego: python3 scripts/traducciones.py
- Si aparece una clave sin inglés, el script la lista y termina con error: añádela a EN.
- Los demás idiomas (polaco, alemán… añadidos con Xcode) se conservan; al final dice cuánto tiene traducido cada uno.
"""
import glob, json, sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
EN = {
    # MemBase
    "Busca en la agent memory: fichas de finanzas y lo que guarden los agentes.": "Searches the agent memory: knowledge cards and whatever your agents saved.",
    "Buscar": "Search",
    "Concepto, autor o libro (ej. margen de seguridad)": "Concept, author or book (e.g. margin of safety)",
    "Concepto, autor, libro o pregunta": "Concept, author, book or question",
    "Consultar": "Ask",
    "Consultar ${consulta}": "Ask ${consulta}",
    "Consultar la memoria de agentes": "Ask the agent memory",
    "Ficha completa": "Full card",
    "Ficha completa de ${consulta}": "Full card for ${consulta}",
    "Ficha completa de la memoria de agentes": "Full card from the agent memory",
    "La ficha entera, con fórmulas y ejemplos.": "The whole card, with formulas and examples.",
    "Para la ficha completa, di: «busca ficha completa de %@ en %@».": "For the full card, say: “search full card of %1$@ in %2$@”.",
    "Ficha de memoria": "Memory card",
    "La memoria de agentes (agentmemory) no responde en este Mac. Hay que arrancarla.": "The agent memory (agentmemory) is not responding on this Mac. It needs to be started.",
    "%@ — memoria de agentes": "%@ — agent memory",
    "No tengo nada sobre «%@» en la memoria de agentes.": "I have nothing about “%@” in the agent memory.",
    "Sin resultados.": "No results.",
    "También hay fichas de: %@.": "There are also cards on: %@.",
    "agentmemory no responde en %@.": "agentmemory is not responding at %@.",
    # RagBase
    "Ajustes": "Settings",
    # bienvenida (las dos apps)
    "Bienvenido a %@": "Welcome to %@",
    "Busca en la memoria que comparten tus agentes (agentmemory): fichas, notas y lo que hayan guardado. Primero busca el nombre exacto de la ficha y, si no hay nada, te dice que no lo tiene.": "Searches the memory your agents share (agentmemory): cards, notes and whatever they saved. It first looks for the exact card name and, if nothing matches, tells you it doesn't have it.",
    "Busca en tu servidor RAG (tus libros, notas, PDF…). Con Siri, la app recupera los trozos y Siri redacta la respuesta. En la pestaña Preguntar eliges tú el modelo, servido por oMLX o Nativ, y el método: RAG, reranker, CAG o KAG.": "Searches your RAG server (your books, notes, PDFs…). With Siri, the app retrieves the passages and Siri writes the answer. In the Ask tab you choose the model, served by oMLX or Nativ, and the method: RAG, reranker, CAG or KAG.",
    "Cómo pedírselo a Siri": "How to ask Siri",
    "Cómo usar con Siri": "How to use with Siri",
    "Empezar": "Start",
    "Para cambiarla, vuelve a ejecutar scripts/configurar.sh: te pregunta el nombre, compila e instala. Antes, pruébala dictando en Notas: si la escribe bien a la primera, Siri también la entenderá.": "To change it, run scripts/configurar.sh again: it asks for the name, builds and installs. Test it first by dictating in Notes: if it comes out right the first time, Siri will understand it too.",
    "Siri busca dentro de la app, lee lo que encuentra y te responde con ello.": "Siri searches inside the app, reads what it finds and answers you with it.",
    "Siri reconoce la app por su nombre: «%@». Cada idioma suena distinto y no hay una palabra que se pronuncie igual en todos, así que cada persona elige la suya.": "Siri finds the app by its name: “%@”. Every language sounds different and no word is pronounced the same in all of them, so each person picks their own.",
    "Tu palabra para Siri": "Your word for Siri",
    "«Oye Siri, busca EBITDA en %@»": "“Hey Siri, search EBITDA in %@”",
    "«Oye Siri, busca flujo de caja libre en %@»": "“Hey Siri, search free cash flow in %@”",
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
    "%@ — RAG": "%@ — RAG",
    "oMLX": "oMLX",
    "solo palabras": "keywords only",
}
FRASES = {"Consulta ${applicationName}": "Ask ${applicationName}", "Pregunta a ${applicationName}": "Query ${applicationName}",
          "Ficha completa en ${applicationName}": "Full card in ${applicationName}"}
# Frases de una sola app (Xcode no extrae todas las frases, por eso van a mano)
FRASES_DE = {"Ficha completa en ${applicationName}": "MemBase"}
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
    for f in glob.glob(str(RAIZ / "build/Build/Intermediates.noindex/*/Release/*/Objects-normal/*/*.stringsdata")):
        target = Path(f).parts[-4].removesuffix(".build")
        for tabla, items in json.load(open(f))["tables"].items():
            claves.setdefault((target, tabla), set()).update(i["key"] for i in items)
    if not claves:
        sys.exit("No hay .stringsdata: compila antes las dos apps en ./build")
    faltan = sorted({k for (_, t), ks in claves.items() if t == "Localizable" for k in ks if k not in EN and k not in NO_TRADUCIR})
    if faltan:
        sys.exit("Faltan traducciones:\n" + "\n".join(faltan))
    for target, carpeta in (("MemBase", "MemBase"), ("RagBase", "RagBase")):
        loc = claves.get((target, "Localizable"), set())
        ruta = RAIZ / carpeta / "Localizable.xcstrings"
        cat = catalogo(ruta, loc, EN)
        ruta.write_text(json.dumps(cat, ensure_ascii=False, indent=2))
        frases = claves.get((target, "AppShortcuts"), set()) | {f for f in FRASES if FRASES_DE.get(f, target) == target}
        ruta = RAIZ / carpeta / "AppShortcuts.xcstrings"
        ruta.write_text(json.dumps(catalogo(ruta, frases, FRASES), ensure_ascii=False, indent=2))
        if target == "RagBase":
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
