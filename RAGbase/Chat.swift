import Foundation
import Observation

/// Una fuente que el RAG le pasó al modelo. Se guarda para reenviarla tal cual en el historial
/// (mismo prefijo en cada turno → oMLX reutiliza su caché).
struct Fuente: Identifiable, Hashable {
    let id = UUID()
    let n: Int?
    let name: String
    let part: Double?
    let collection: String
    let title: String?
    let text: String

    init(_ d: [String: Any]) {
        n = d["n"] as? Int
        name = d["name"] as? String ?? "?"
        part = d["part"] as? Double
        collection = d["collection"] as? String ?? "?"
        title = d["title"] as? String
        text = d["text"] as? String ?? ""
    }

    var dict: [String: Any] {
        ["name": name, "part": part.map { $0 as Any } ?? NSNull(), "collection": collection,
         "title": title.map { $0 as Any } ?? NSNull(), "text": text]
    }
}

struct Turno: Identifiable {
    let id = UUID()
    let q: String
    var fuentes: [Fuente] = []
    var yaLeidas = 0          // fuentes que el modelo ya tenía de turnos anteriores
    var hechos: [String] = [] // KAG: hechos del grafo
    var razonamiento = ""
    var respuesta = ""
    var info = ""
    var error: String?
    var terminado = false
}

/// Los mismos controles que la web (index.html), con sus mismos valores por defecto.
struct Opciones {
    var model = "", motor = "omlx", metodo = "cagtop", mode = "hybrid"
    var think = true
    var effort = ""           // "" = el del modelo; low | medium | high
    var colls: [String] = [], cats: [String] = []
    var k = 6, cand = 20, maxc = 120, pf = 3
    var minSim = 0.60, w = 0.5

    func body(q: String, history: [[String: Any]]) -> [String: Any] {
        ["q": q, "history": history, "model": model, "colls": colls, "cats": cats, "k": k, "min_sim": minSim,
         "mode": mode, "w": w, "rerank": metodo == "rerank", "cand": cand,
         "metodo": ["cag", "cagtop", "kag"].contains(metodo) ? metodo : "rag",
         "max_chars": maxc * 1000, "motor": motor, "think": think, "effort": effort, "per_file": pf]
    }
}

@MainActor @Observable
final class Chat {
    var turnos: [Turno] = []
    var modelos: [String] = []
    var cargado: String?                  // el que tiene Nativ en memoria ahora
    var colecciones: [String] = []
    var categorias: [String: [String]] = [:]
    var ocupado = false
    var avisoMeta: String?
    private var tarea: Task<Void, Never>?

    func cargarMeta() async {
        do {
            let m = try await get("/api/models")
            modelos = m["models"] as? [String] ?? []
            cargado = m["loaded"] as? String
            let s = try await get("/api/stats")
            colecciones = (s["collections"] as? [[Any]] ?? []).compactMap { $0.first as? String }
            var cats: [String: [String]] = [:]
            for c in s["categories"] as? [[Any]] ?? [] where c.count >= 2 {
                if let coll = c[0] as? String, let cat = c[1] as? String { cats[coll, default: []].append(cat) }
            }
            categorias = cats
            avisoMeta = nil
        } catch {
            avisoMeta = String(localized: "El servidor RAG no responde (\(Archivo.servidor)).")
        }
    }

    func preguntar(_ q: String, _ o: Opciones) {
        let history = turnos.filter { $0.terminado && $0.error == nil && !$0.respuesta.isEmpty }
            .map { ["q": $0.q, "a": $0.respuesta, "sources": $0.fuentes.map(\.dict)] as [String: Any] }
        turnos.append(Turno(q: q))
        let i = turnos.count - 1
        ocupado = true
        tarea = Task {
            await stream(i, o.body(q: q, history: history))
            turnos[i].terminado = true
            ocupado = false
        }
    }

    func parar() { tarea?.cancel() }
    func nueva() { parar(); turnos = [] }

    private func stream(_ i: Int, _ body: [String: Any]) async {
        do {
            var req = URLRequest(url: URL(string: Archivo.servidor + "/api/ask_stream")!, timeoutInterval: 900)
            req.httpMethod = "POST"
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.httpBody = try JSONSerialization.data(withJSONObject: body)
            let (bytes, _) = try await URLSession.shared.bytes(for: req)
            for try await line in bytes.lines {
                guard let d = try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any] else { continue }
                let t = d["t"] as? String ?? ""
                switch d["type"] as? String {
                case "sources":
                    turnos[i].fuentes = (d["sources"] as? [[String: Any]] ?? []).map(Fuente.init)
                    turnos[i].yaLeidas = d["already"] as? Int ?? 0
                case "graph": turnos[i].hechos = (d["facts"] as? [Any] ?? []).map(Self.texto)
                case "r": turnos[i].razonamiento += t
                case "c": turnos[i].respuesta += t
                case "error": turnos[i].error = t
                case "done":
                    let secs = (d["secs"] as? Double).map { String(format: "%.1f s", $0) } ?? ""
                    turnos[i].info = [secs, d["model"] as? String ?? ""].filter { !$0.isEmpty }.joined(separator: " · ")
                default: break
                }
            }
        } catch {
            if Task.isCancelled { turnos[i].info = String(localized: "Parado.") } else { turnos[i].error = error.localizedDescription }
        }
    }

    private func get(_ path: String) async throws -> [String: Any] {
        let (data, _) = try await URLSession.shared.data(from: URL(string: Archivo.servidor + path)!)
        return try JSONSerialization.jsonObject(with: data) as? [String: Any] ?? [:]
    }

    private static func texto(_ x: Any) -> String {
        if let s = x as? String { return s }
        guard let data = try? JSONSerialization.data(withJSONObject: x, options: [.sortedKeys]) else { return "\(x)" }
        return String(decoding: data, as: UTF8.self)
    }
}
