# Siri + your own RAG and agent memory (macOS)

**Ask Siri about your own documents — and get answers built from them.**

[Español](README.es.md)

Two small SwiftUI apps for the Mac that plug a local **RAG server** and an **agent memory** into the new Siri:

| App | Searches | Ask Siri |
|---|---|---|
| **archivoSiri** | your RAG server (books, notes, PDFs… whatever you indexed) | *"Search free cash flow in archivoSiri"* |
| **Mcp** | [agentmemory](https://github.com/rohitg00/agentmemory) (the memory your agents share) | *"Search EBITDA in Mcp"* |

> *"Search free cash flow in archivoSiri"*
> → *"Free cash flow (FCF) is the cash a company generates after covering operating expenses, taxes and the investments it needs, available to pay shareholders and creditors. A high value means more financial flexibility, although growing companies can have it negative…"*

## Why this exists

If you ask Siri whether it can use your own RAG, it says no. It can — through **App Intents**. Siri has no setting to plug in a knowledge base, but it does use an app's in-app search. So the app does the **retrieval** and Siri does the **generation**:

1. **An in-app search intent** (`@AppIntent(schema: .system.search)` + `ShowInAppSearchResultsIntent`). Siri passes your words, the app returns a short text with the best passages and their sources, and Siri answers from it. See [`ArchivoSiri/Siri.swift`](ArchivoSiri/Siri.swift).
2. **Keep it short.** Siri's context is small: 3 passages of ~450 characters, each with its source, work well. Even small models answer well with that much.
3. **Spotlight-indexed entities** (`IndexedEntity`), so Siri can also find the cards without naming the app ([`Mcp/Siri.swift`](Mcp/Siri.swift)).
4. **A name Siri can hear.** Dictation struggles with acronyms ("RAG" came out as "raj", "rajsiri" as "Rack City"). Use the pattern *"Search … in &lt;app name&gt;"* and rename the app if Siri doesn't get it.

The same approach was found while building [siri-portfolio](https://github.com/Z3NN-AI/siri-portfolio).

## archivoSiri — bridge to your RAG server

- **Siri / Shortcuts**: in-app search and an *"Ask the RAG archive"* action. Hybrid search first (vectors + keywords); if the embedding model doesn't answer in time, keywords only (BM25), so Siri always gets something.
- **Search tab**: the same passages Siri receives.
- **Ask tab**: a chat with your server's LLM, citing sources as [n], with the same controls as the server's web page:
  model · LLM server (Nativ / oMLX) · think on/off and **reasoning effort** (low / medium / high) · method (**RAG**, **RAG + reranker**, **CAG top N**, **CAG all**, **KAG** graph + RAG) · collections and categories · hybrid / vectors / BM25 · min. similarity · BM25 ↔ vectors weight · candidates · max. context · max. passages per book · top sources.
  The conversation history is re-sent with a stable prefix, so servers with prefix caching (oMLX) reuse it.

### The API your RAG server needs

The companion server **[buscador-rag-local](https://github.com/Z3NN-AI/buscador-rag-local)** (100 % local, Apple Silicon: multimodal, hybrid BM25 + vectors, reranker, CAG and KAG in one SQLite file) implements them. Any other HTTP server that implements these endpoints works too (the server address is set in `Config/Local.xcconfig` and can be changed in the app):

| Endpoint | Used for | Returns |
|---|---|---|
| `GET /api/search?q=&k=&kinds=texto&mode=hybrid\|vector\|bm25` | Siri and the Search tab | `[{name, collection, title, text, sim, bm25, ...}]` |
| `POST /api/ask_stream` `{q, history, model, motor, think, effort, metodo, colls, cats, k, cand, max_chars, mode, min_sim, w, per_file}` | Ask tab | NDJSON lines: `{"type":"sources","sources":[...]}`, `{"type":"r","t":…}` (reasoning), `{"type":"c","t":…}` (answer), `{"type":"graph","facts":[...]}`, `{"type":"done","secs":…,"model":…}`, `{"type":"error","t":…}` |
| `GET /api/models` | model list | `{"models":[...], "loaded": "..."}` |
| `GET /api/stats` | collections and categories | `{"collections":[[name, files, units]], "categories":[[collection, category, n]]}` |

`effort` is forwarded to the LLM as the standard `reasoning_effort` field, which both oMLX and Nativ understand.

### Organizing knowledge by topic (keep RAG / KAG separate)

Mixing unrelated topics in one index makes retrieval worse and makes the model mix answers. Separate them:

- **Collections** — one per topic (e.g. *Finance books*, *Aquarium notes*). In the Ask tab you choose which collections the model reads; with none selected it reads all.
- **Categories** inside a collection (e.g. *Glossary*, *Manual*, *Diseases*), also selectable in the Ask tab.
- **KAG** (knowledge graph + RAG) only makes sense for collections with structured facts (ranges, tables). Build the graph per domain and use the KAG method only there; use RAG or CAG for books.
- **Separate indexes** — for fully separate knowledge, run one server (or one database) per topic on a different port and point an app at each. Siri chooses the app by its name, so a copy of the `archivoSiri` target in `project.yml` with another `PRODUCT_NAME`, bundle ID and `RAG_SERVER` gives you one Siri "archive" per topic.
- Let the system say **"I don't have that"**: a minimum similarity in the Ask tab, and a relevance check in Mcp, beat a confident wrong answer.

## Mcp — agent memory

Reads [agentmemory](https://github.com/rohitg00/agentmemory)'s REST API (`GET /agentmemory/memories`, `POST /agentmemory/search` on `127.0.0.1:3111`), the same memory your agents use through MCP.

- agentmemory's keyword search is tuned for English. Mcp compensates: it first matches the card name exactly (so *"how is the P/E calculated"* finds *P/E*, not *performance*), then searches without stopwords (Spanish and English), and says *"I have nothing about that"* when nothing matches.
- [`scripts/cargar_fichas.py`](scripts/cargar_fichas.py) is an example of loading your own verified cards from SQLite.

> **⚠️ agentmemory gotcha:** if you start it with a launchd `.plist`, add a `WorkingDirectory` (e.g. `~/.agentmemory`). Without it the engine runs in `/`, can't write `./data`, and **keeps everything in RAM only** — every memory is lost at the next reboot, silently.

## Install (free Apple ID is enough)

Requirements: a Mac with Xcode and [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).

```sh
cp Config/Local.xcconfig.example Config/Local.xcconfig   # Team ID, bundle IDs and your RAG server address
xcodegen generate
open SiriRAGMCP.xcodeproj                                # build Mcp and archivoSiri for My Mac
```

Copy both apps to `/Applications` so Siri finds them. The first time archivoSiri talks to a server on your network, macOS asks for **Local Network** permission: allow it.

Icons: `python3 scripts/hacer_iconos.py` crops `icono_MCP.tiff` / `icono_RAG.tiff`.

## Languages

Spanish and English included. Both apps have a **Language** picker at the bottom of the window (*System default* or any language the app ships); press *Reopen to apply*.

**Add your language** (Polish, German…): open the project in Xcode, select `Mcp/Localizable.xcstrings` (and `AppShortcuts.xcstrings`, plus `ArchivoSiri/Localizable.xcstrings`, `AppShortcuts.xcstrings` and `InfoPlist.xcstrings`), press **+** at the bottom of the language list, choose the language and translate. It appears in the picker automatically. Translate every string: a missing one falls back to Spanish.

If you add UI text: build both apps, add the English text to `EN` in `scripts/traducciones.py` and run `python3 scripts/traducciones.py`. It updates the catalogs, **keeps the other languages** and shows how much each one has translated.

## Limitations

- **Siri behaviour** is a moving target: what works was found by trial and error on macOS 27. `.system.search` is marked deprecated in macOS 27 (in favour of `.system.searchInApp`) but is what works today.
- Plain HTTP and no authentication: meant for your own machine or home network.
- What `reasoning_effort` does depends on each model's chat template.

## License

MIT
