import SwiftUI

/// Pestaña «Preguntar»: chat con el LLM del servidor RAG, con los mismos controles que su web.
struct ChatView: View {
    @State private var chat = Chat()
    @State private var pregunta = ""
    @State private var ajustes = true

    // Mismos valores por defecto que la web (index.html).
    @AppStorage("chat.model") private var model = ""
    @AppStorage("chat.motor") private var motor = "omlx"
    @AppStorage("chat.think") private var think = true
    @AppStorage("chat.effort") private var effort = ""
    @AppStorage("chat.metodo") private var metodo = "cagtop"
    @AppStorage("chat.mode") private var mode = "hybrid"
    @AppStorage("chat.colls") private var colls = ""
    @AppStorage("chat.cats") private var cats = ""
    @AppStorage("chat.minSim") private var minSim = 0.60
    @AppStorage("chat.w") private var w = 0.5
    @AppStorage("chat.k") private var k = 6
    @AppStorage("chat.cand") private var cand = 20
    @AppStorage("chat.maxc") private var maxc = 120
    @AppStorage("chat.pf") private var pf = 3

    private var opciones: Opciones {
        Opciones(model: model.isEmpty ? (chat.cargado ?? "") : model, motor: motor, metodo: metodo, mode: mode,
                 think: think, effort: effort, colls: lista(colls), cats: lista(cats), k: k, cand: cand, maxc: maxc, pf: pf,
                 minSim: minSim, w: w)
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollViewReader { scroll in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 18) {
                        if chat.turnos.isEmpty {
                            Text("Pregunta sobre tus documentos. El modelo responde con las fuentes del RAG y las cita con [n].")
                                .foregroundStyle(.secondary).padding(.top, 40)
                        }
                        ForEach(chat.turnos) { TurnoView(turno: $0).id($0.id) }
                    }.padding()
                }
                .onChange(of: chat.turnos.last?.respuesta) { _, _ in scroll.scrollTo(chat.turnos.last?.id, anchor: .bottom) }
            }
            Divider()
            HStack {
                TextField("Pregunta (Intro para enviar)", text: $pregunta, axis: .vertical)
                    .textFieldStyle(.roundedBorder).lineLimit(1...5).onSubmit(enviar)
                if chat.ocupado {
                    Button("Parar", action: chat.parar)
                } else {
                    Button("Enviar", action: enviar).keyboardShortcut(.return, modifiers: .command)
                        .disabled(pregunta.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                Button("Nueva conversación", action: chat.nueva).disabled(chat.turnos.isEmpty)
            }.padding()
        }
        .inspector(isPresented: $ajustes) { panel.inspectorColumnWidth(min: 260, ideal: 300) }
        .toolbar { Button { ajustes.toggle() } label: { Label("Ajustes", systemImage: "slider.horizontal.3") } }
        .task { await chat.cargarMeta() }
    }

    private func enviar() {
        let q = pregunta.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty, !chat.ocupado else { return }
        pregunta = ""
        chat.preguntar(q, opciones)
    }

    // MARK: - Ajustes (como la barra de controles de la web)

    private var panel: some View {
        Form {
            if let aviso = chat.avisoMeta {
                Text(aviso).foregroundStyle(.red)
                Button("Reintentar") { Task { await chat.cargarMeta() } }
            }
            Section("Modelo") {
                Picker("LLM", selection: $model) {
                    if let c = chat.cargado { Text("El cargado (\(c))").tag("") } else { Text("El cargado").tag("") }
                    ForEach(chat.modelos, id: \.self) { Text($0).tag($0) }
                }
                Picker("Servidor", selection: $motor) { Text("Nativ").tag("nativ"); Text("oMLX").tag("omlx") }
                    .pickerStyle(.segmented)
                Toggle("Pensar (razonamiento)", isOn: $think)
                if think {
                    Picker("Esfuerzo", selection: $effort) {
                        Text("Automático").tag(""); Text("Bajo").tag("low"); Text("Medio").tag("medium"); Text("Alto").tag("high")
                    }.pickerStyle(.segmented)
                }
                Text("Elegir otro modelo hace que el servidor lo cargue en memoria.").font(.caption).foregroundStyle(.secondary)
            }
            Section("Método") {
                Picker("Método", selection: $metodo) {
                    Text("RAG").tag("rag")
                    Text("RAG + reranker").tag("rerank")
                    Text("CAG (top N)").tag("cagtop")
                    Text("CAG (todo)").tag("cag")
                    Text("KAG (grafo + RAG)").tag("kag")
                }.labelsHidden()
                if metodo == "rerank" || metodo == "cagtop" {
                    Stepper("Candidatos: \(cand)", value: $cand, in: 5...60, step: 5)
                }
                if metodo == "cag" {
                    Stepper("Máx. contexto: \(maxc)k car.", value: $maxc, in: 20...600, step: 10)
                }
                if metodo != "cag" { Stepper("Fuentes (top): \(k)", value: $k, in: 2...12) }
            }
            Section("Colecciones") {
                ForEach(chat.colecciones, id: \.self) { c in
                    Toggle(c, isOn: marcado($colls, c))
                    if lista(colls).contains(c), let cs = chat.categorias[c] {
                        ForEach(cs, id: \.self) { cat in Toggle(cat, isOn: marcado($cats, cat)).padding(.leading, 16) }
                    }
                }
                Text("Sin ninguna marcada = todas.").font(.caption).foregroundStyle(.secondary)
            }
            Section("Búsqueda") {
                Picker("Tipo", selection: $mode) {
                    Text("Híbrida").tag("hybrid"); Text("Vectores").tag("vector"); Text("BM25").tag("bm25")
                }.pickerStyle(.segmented)
                LabeledContent("Similitud mín.: \(minSim, specifier: "%.2f")") { Slider(value: $minSim, in: 0.40...0.85, step: 0.01) }
                if mode == "hybrid" {
                    LabeledContent("BM25 ↔ Vectores: \(w, specifier: "%.2f")") { Slider(value: $w, in: 0...1, step: 0.05) }
                }
                Stepper("Por libro (máx.): \(pf)", value: $pf, in: 1...12)
            }
        }
        .formStyle(.grouped)
    }

    private func lista(_ s: String) -> [String] { s.split(separator: "|").map(String.init) }

    private func marcado(_ guardado: Binding<String>, _ valor: String) -> Binding<Bool> {
        Binding(get: { lista(guardado.wrappedValue).contains(valor) }, set: { on in
            var l = lista(guardado.wrappedValue).filter { $0 != valor }
            if on { l.append(valor) }
            guardado.wrappedValue = l.joined(separator: "|")
        })
    }
}

/// Un turno: pregunta, fuentes, hechos del grafo, razonamiento y respuesta.
struct TurnoView: View {
    let turno: Turno

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(turno.q).font(.headline).padding(10)
                .background(.tint.opacity(0.15), in: RoundedRectangle(cornerRadius: 10))
            if !turno.fuentes.isEmpty || turno.yaLeidas > 0 {
                DisclosureGroup(turno.yaLeidas > 0 ? "Fuentes nuevas: \(turno.fuentes.count) (y \(turno.yaLeidas) ya leídas)"
                                                   : "Fuentes nuevas: \(turno.fuentes.count)") {
                    ForEach(turno.fuentes) { f in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(verbatim: "[\(f.n ?? 0)] \(f.title ?? f.name)").bold()
                            Text(verbatim: "\(f.collection) · \(f.name)").font(.caption).foregroundStyle(.secondary)
                            Text(Texto.corta(Texto.limpio(f.text), 500)).font(.callout).textSelection(.enabled)
                        }.padding(.vertical, 2)
                    }
                }.font(.callout)
            }
            if !turno.hechos.isEmpty {
                DisclosureGroup("Hechos del grafo: \(turno.hechos.count)") {
                    ForEach(turno.hechos, id: \.self) { Text($0).font(.caption.monospaced()).textSelection(.enabled) }
                }.font(.callout)
            }
            if !turno.razonamiento.isEmpty {
                DisclosureGroup("Razonamiento (\(turno.razonamiento.count) car.)") {
                    Text(turno.razonamiento).font(.callout).foregroundStyle(.secondary).textSelection(.enabled)
                }.font(.callout)
            }
            if turno.respuesta.isEmpty && !turno.terminado && turno.error == nil {
                ProgressView().controlSize(.small)
            }
            Text(markdown(turno.respuesta)).textSelection(.enabled)
            if let e = turno.error { Text(verbatim: "Error: \(e)").foregroundStyle(.red) }
            if !turno.info.isEmpty { Text(turno.info).font(.caption).foregroundStyle(.secondary) }
        }
    }

    private func markdown(_ s: String) -> AttributedString {
        (try? AttributedString(markdown: s, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))) ?? AttributedString(s)
    }
}
