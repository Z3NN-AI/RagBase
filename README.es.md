# Siri + tu propio RAG y memoria de agentes (macOS)

**Pregúntale a Siri por tus documentos y que responda con lo que dicen.**

[English](README.md)

Dos apps pequeñas de SwiftUI para Mac que conectan un **servidor RAG** local y una **memoria de agentes** con el nuevo Siri:

| App | Busca en | Pídeselo a Siri |
|---|---|---|
| **archivoSiri** | tu servidor RAG (libros, notas, PDF… lo que hayas indexado) | *«Busca flujo de caja libre en archivoSiri»* |
| **Mcp** | [agentmemory](https://github.com/rohitg00/agentmemory) (la memoria que comparten tus agentes) | *«Busca EBITDA en Mcp»* |

> *«Busca flujo de caja libre en archivoSiri»*
> → *«El flujo de caja libre (FCF) es el efectivo que genera una empresa tras cubrir gastos operativos, impuestos e inversiones necesarias, disponible para repartir entre accionistas y acreedores. Un valor alto refleja mayor flexibilidad financiera, aunque empresas en crecimiento pueden tenerlo negativo…»*

## Por qué existe

Si le preguntas a Siri si puede usar tu propio RAG, dice que no. Sí puede, a través de **App Intents**. Siri no tiene un ajuste para conectarle una base de conocimiento, pero usa el buscador de una app. Así que la app **recupera** y Siri **redacta**:

1. **Un intent de búsqueda en la app** (`@AppIntent(schema: .system.search)` + `ShowInAppSearchResultsIntent`). Siri le pasa tus palabras, la app devuelve un texto corto con los mejores trozos y su fuente, y Siri responde con eso. Ver [`ArchivoSiri/Siri.swift`](ArchivoSiri/Siri.swift).
2. **Que sea corto.** El contexto de Siri es pequeño: 3 trozos de unos 450 caracteres, cada uno con su fuente, funcionan bien. Con eso hasta un modelo pequeño responde bien.
3. **Fichas indexadas en Spotlight** (`IndexedEntity`), para que Siri también las encuentre sin nombrar la app ([`Mcp/Siri.swift`](Mcp/Siri.swift)).
4. **Un nombre que Siri entienda.** El dictado falla con las siglas («RAG» salió como «raj», «rajsiri» como «Rack City»). Usa la forma *«Busca … en &lt;nombre de la app&gt;»* y cambia el nombre si Siri no lo pilla.

Es lo mismo que se descubrió haciendo [siri-portfolio](https://github.com/Z3NN-AI/siri-portfolio).

## archivoSiri — puente a tu servidor RAG

- **Siri / Atajos**: búsqueda dentro de la app y la acción *«Consultar el archivo RAG»*. Primero búsqueda híbrida (vectores + palabras); si el modelo de embeddings no responde a tiempo, solo palabras (BM25), para que Siri siempre reciba algo.
- **Pestaña Buscar**: los mismos trozos que recibe Siri.
- **Pestaña Preguntar**: chat con el LLM de tu servidor, que cita las fuentes con [n], con los mismos controles que la web del servidor:
  modelo · servidor del LLM (Nativ / oMLX) · pensar sí/no y **esfuerzo de razonamiento** (bajo / medio / alto) · método (**RAG**, **RAG + reranker**, **CAG top N**, **CAG todo**, **KAG** grafo + RAG) · colecciones y categorías · híbrida / vectores / BM25 · similitud mínima · peso BM25 ↔ vectores · candidatos · contexto máximo · trozos por libro · fuentes (top).
  El historial se reenvía con el mismo prefijo, así que los servidores con caché de prefijos (oMLX) lo reutilizan.

### La API que necesita tu servidor RAG

El servidor compañero **[buscador-rag-local](https://github.com/Z3NN-AI/buscador-rag-local)** (100 % local, Apple Silicon: multimodal, híbrido BM25 + vectores, reranker, CAG y KAG en un solo SQLite) las tiene. También vale cualquier otro servidor HTTP que tenga estas rutas (la dirección va en `Config/Local.xcconfig` y se puede cambiar en la app):

| Ruta | Para qué | Devuelve |
|---|---|---|
| `GET /api/search?q=&k=&kinds=texto&mode=hybrid\|vector\|bm25` | Siri y la pestaña Buscar | `[{name, collection, title, text, sim, bm25, ...}]` |
| `POST /api/ask_stream` `{q, history, model, motor, think, effort, metodo, colls, cats, k, cand, max_chars, mode, min_sim, w, per_file}` | Pestaña Preguntar | Líneas NDJSON: `{"type":"sources","sources":[...]}`, `{"type":"r","t":…}` (razonamiento), `{"type":"c","t":…}` (respuesta), `{"type":"graph","facts":[...]}`, `{"type":"done","secs":…,"model":…}`, `{"type":"error","t":…}` |
| `GET /api/models` | lista de modelos | `{"models":[...], "loaded": "..."}` |
| `GET /api/stats` | colecciones y categorías | `{"collections":[[nombre, archivos, unidades]], "categories":[[colección, categoría, n]]}` |

`effort` se pasa al LLM como el campo estándar `reasoning_effort`, que entienden tanto oMLX como Nativ.

### Separar el conocimiento por temas (RAG / KAG por separado)

Mezclar temas que no tienen nada que ver en un mismo índice empeora la recuperación y hace que el modelo mezcle respuestas. Sepáralos:

- **Colecciones**: una por tema (p. ej. *Libros de finanzas*, *Notas del acuario*). En la pestaña Preguntar eliges qué colecciones lee el modelo; sin ninguna marcada, lee todas.
- **Categorías** dentro de una colección (p. ej. *Glosario*, *Manual*, *Enfermedades*), que también se eligen en Preguntar.
- **KAG** (grafo de conocimiento + RAG) solo tiene sentido en colecciones con hechos estructurados (rangos, tablas). Construye el grafo por dominio y usa KAG solo ahí; para libros, RAG o CAG.
- **Índices separados**: si quieres conocimiento totalmente aparte, lanza un servidor (o una base de datos) por tema en otro puerto y apunta una app a cada uno. Siri elige la app por su nombre, así que una copia del target `archivoSiri` en `project.yml` con otro `PRODUCT_NAME`, otro bundle ID y otro `RAG_SERVER` te da un «archivo» de Siri por tema.
- Deja que el sistema diga **«no lo tengo»**: una similitud mínima en Preguntar, y la comprobación de relevancia de Mcp, son mejores que una respuesta equivocada dicha con seguridad.

## Mcp — memoria de agentes

Lee la API REST de [agentmemory](https://github.com/rohitg00/agentmemory) (`GET /agentmemory/memories`, `POST /agentmemory/search` en `127.0.0.1:3111`), la misma memoria que usan tus agentes por MCP.

- El buscador por palabras de agentmemory está pensado para inglés. Mcp lo compensa: primero busca el nombre exacto de la ficha (así *«cómo se calcula el PER»* encuentra *PER* y no *performance*), luego busca sin palabras vacías (español e inglés), y dice *«no tengo nada sobre eso»* si nada encaja.
- [`scripts/cargar_fichas.py`](scripts/cargar_fichas.py) es un ejemplo de cómo cargar tus propias fichas verificadas desde SQLite.

> **⚠️ Ojo con agentmemory:** si lo arrancas con un `.plist` de launchd, ponle `WorkingDirectory` (p. ej. `~/.agentmemory`). Sin él, el motor trabaja en `/`, no puede escribir `./data` y **lo guarda todo solo en RAM**: en el siguiente reinicio se pierden todas las memorias, sin avisar.

## Instalar (basta con un Apple ID gratuito)

Necesitas un Mac con Xcode y [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).

```sh
cp Config/Local.xcconfig.example Config/Local.xcconfig   # Team ID, bundle IDs y la dirección de tu servidor RAG
xcodegen generate
open SiriRAGMCP.xcodeproj                                # compila Mcp y archivoSiri para «My Mac»
```

Copia las dos apps a `/Applications` para que Siri las encuentre. La primera vez que archivoSiri hable con un servidor de tu red, macOS pide permiso de **Red local**: acéptalo.

Iconos: `python3 scripts/hacer_iconos.py` recorta `icono_MCP.tiff` / `icono_RAG.tiff`.

## Idiomas

Incluye español e inglés. Las dos apps tienen un selector de **Idioma** abajo en la ventana (*El del sistema* o cualquier idioma que traiga la app); pulsa *Reabrir para aplicar*.

**Añadir tu idioma** (polaco, alemán…): abre el proyecto en Xcode, selecciona `Mcp/Localizable.xcstrings` (y `AppShortcuts.xcstrings`, además de `ArchivoSiri/Localizable.xcstrings`, `AppShortcuts.xcstrings` e `InfoPlist.xcstrings`), pulsa **+** abajo en la lista de idiomas, elige el idioma y traduce. Aparece solo en el selector. Tradúcelo todo: lo que falte sale en español.

Si añades textos a la interfaz: compila las dos apps, añade el inglés a `EN` en `scripts/traducciones.py` y ejecuta `python3 scripts/traducciones.py`. Actualiza los catálogos, **conserva los demás idiomas** y dice cuánto lleva traducido cada uno.

## Limitaciones

- **Lo que hace Siri** cambia con cada versión: lo que funciona se encontró a base de pruebas en macOS 27. `.system.search` sale como obsoleto en macOS 27 (en favor de `.system.searchInApp`), pero es lo que funciona hoy.
- HTTP sin cifrar y sin autenticación: pensado para tu propio Mac o la red de casa.
- Lo que hace `reasoning_effort` depende de la plantilla de chat de cada modelo.

## Licencia

MIT
