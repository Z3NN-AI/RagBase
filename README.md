# RagBase — your own RAG and agent memory, for Siri (macOS)

**Ask Siri about your own documents — and get answers built from them.**

[Español](README.es.md)

Two small SwiftUI apps for the Mac, made for **Siri**, **oMLX** and **Nativ**:

| App (default name) | Searches | Ask Siri |
|---|---|---|
| **RagBase** | your RAG server (books, notes, PDFs… whatever you indexed) | *"Search free cash flow in RagBase"* |
| **MemBase** | [agentmemory](https://github.com/rohitg00/agentmemory) (the memory your agents share) | *"Search EBITDA in MemBase"* |

- **With Siri**, the app retrieves and **Siri reads** the passages and writes the answer.
- **With oMLX or Nativ** (RagBase's *Ask* tab), **you choose the model** and the method.

> *"Search free cash flow in RagBase"*
> → *"Free cash flow (FCF) is the cash a company generates after covering operating expenses, taxes and the investments it needs, available to pay shareholders and creditors. A high value means more financial flexibility, although growing companies can have it negative…"*

## Your word for Siri

Siri finds each app **by its name**, so the name is the word you say: *"Search … in &lt;name&gt;"*. Given how differently each person's language sounds, the author decided that **everyone picks their own name** for Siri to recognize, since the author doesn't know an international word that sounds the same in every language. *RagBase* and *MemBase* are just the defaults.

`scripts/configurar.sh` asks for your words, then builds and installs both apps. Before choosing, open **Notes** and dictate *"search free cash flow in &lt;your word&gt;"*: if it comes out right the first time, Siri will understand it too. One word, no spaces, accents allowed. Avoid acronyms (dictation struggles with them: "RAG" came out as "raj") and two words glued together ("BrainBase" came out as "Brain, Bass"). To change it later, run the script again. The first time you open each app, a welcome screen reminds you of its name and how to ask Siri (the **?** button shows it again).

## Why this exists

If you ask Siri whether it can use your own RAG, it says no. It can — through **App Intents**. Siri has no setting to plug in a knowledge base, but it does use an app's in-app search. So the app does the **retrieval** and Siri does the **generation**:

1. **An in-app search intent** (`@AppIntent(schema: .system.search)` + `ShowInAppSearchResultsIntent`). Siri passes your words, the app returns a short text with the best passages and their sources, and Siri answers from it. See [`RagBase/Siri.swift`](RagBase/Siri.swift).
2. **Keep it short.** Siri's context is small: 3 passages of ~450 characters, each with its source, work well. Even small models answer well with that much.
3. **Spotlight-indexed entities** (`IndexedEntity`), so Siri can also find the cards without naming the app ([`MemBase/Siri.swift`](MemBase/Siri.swift)).
4. **A name Siri can hear** — see above.

The same approach was found while building [siri-portfolio](https://github.com/Z3NN-AI/siri-portfolio).

## RagBase — bridge to your RAG server

- **Siri / Shortcuts**: in-app search and an *"Ask the RAG archive"* action. Hybrid search first (vectors + keywords); if the embedding model doesn't answer in time, keywords only (BM25), so Siri always gets something.
- **Search tab**: the same passages Siri receives.
- **Ask tab**: a chat with your server's LLM, citing sources as [n], with the same controls as the server's web page:
  model · LLM server (Nativ / oMLX) · think on/off and **reasoning effort** (low / medium / high) · method (**RAG**, **RAG + reranker**, **CAG top N**, **CAG all**, **KAG** graph + RAG) · collections and categories · hybrid / vectors / BM25 · min. similarity · BM25 ↔ vectors weight · candidates · max. context · max. passages per book · top sources.
  The conversation history is re-sent with a stable prefix, so servers with prefix caching (oMLX) reuse it.

### The API your RAG server needs

The companion server **[buscador-rag-local](https://github.com/Z3NN-AI/buscador-rag-local)** (100 % local, Apple Silicon: multimodal, hybrid BM25 + vectors, reranker, CAG and KAG in one SQLite file) implements it. Any other HTTP server with these endpoints works too (the address is asked by `configurar.sh` and can be changed in the app):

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
- **Separate indexes** — for fully separate knowledge, run one server (or one database) per topic on a different port and point an app at each. Siri chooses the app by its name, so a copy of the `RagBase` target in `project.yml` with its own name, bundle ID and server gives you one Siri "archive" per topic.
- Let the system say **"I don't have that"**: a minimum similarity in the Ask tab, and a relevance check in MemBase, beat a confident wrong answer.

## MemBase — agent memory

Reads [agentmemory](https://github.com/rohitg00/agentmemory)'s REST API (`GET /agentmemory/memories`, `POST /agentmemory/search` on `127.0.0.1:3111`), the same memory your agents use through MCP.

- agentmemory's keyword search is tuned for English. MemBase compensates: it first matches the card name exactly (so a question about *P/E* finds *P/E*, not *performance*), then searches without stopwords (Spanish and English), and says *"I have nothing about that"* when nothing matches.
- **Short answer first.** Siri gets the idea (the definition plus one sentence on what it means, ≤ 500 characters), no formulas or examples, and a hint on how to ask for more. Say *full*, *formula*, *example* or *detail* (in Spanish: *completa*, *fórmula*, *ejemplo*…) — *"search the WACC formula in MemBase"* — or use the *"Full card in MemBase"* shortcut to get the whole card. The app window always shows the whole card.
- [`scripts/cargar_fichas.py`](scripts/cargar_fichas.py) is an example of loading your own verified cards from SQLite.

> **⚠️ agentmemory gotcha:** if you start it with a launchd `.plist`, add a `WorkingDirectory` (e.g. `~/.agentmemory`). Without it the engine runs in `/`, can't write `./data`, and **keeps everything in RAM only** — every memory is lost at the next reboot, silently.

## Install (free Apple ID is enough)

Requirements: a Mac with Xcode and [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`). Your Team ID is in Xcode → Settings → Accounts.

```sh
./scripts/configurar.sh     # your words for Siri, Team ID, RAG server → builds and installs both apps
```

It writes `Config/Local.xcconfig` (not in git; see `Config/Local.xcconfig.example`), so you can also edit that file and build from Xcode (`xcodegen generate && open RagBase.xcodeproj`). Apps must be in `/Applications` for Siri to find them. The first time RagBase talks to a server on your network, macOS asks for **Local Network** permission: allow it.

Icons: `python3 scripts/hacer_iconos.py` crops `icono_MCP.tiff` / `icono_RAG.tiff`.

## Languages

Spanish and English included. Both apps have a **Language** picker at the bottom of the window (*System default* or any language the app ships); press *Reopen to apply*.

**Add your language** (Polish, German…): open the project in Xcode, select `MemBase/Localizable.xcstrings` (and `AppShortcuts.xcstrings`, plus `RagBase/Localizable.xcstrings`, `AppShortcuts.xcstrings` and `InfoPlist.xcstrings`), press **+** at the bottom of the language list, choose the language and translate. It appears in the picker automatically. Translate every string: a missing one falls back to Spanish.

If you add UI text: build both apps, add the English text to `EN` in `scripts/traducciones.py` and run `python3 scripts/traducciones.py`. It updates the catalogs, **keeps the other languages** and shows how much each one has translated.

## Limitations

- **Siri behaviour** is a moving target: what works was found by trial and error on macOS 27. `.system.search` is marked deprecated in macOS 27 (in favour of `.system.searchInApp`) but is what works today.
- Plain HTTP and no authentication: meant for your own machine or home network.
- What `reasoning_effort` does depends on each model's chat template.
- Siri is a trademark of Apple Inc. This project is not affiliated with or endorsed by Apple.

## License

MIT
