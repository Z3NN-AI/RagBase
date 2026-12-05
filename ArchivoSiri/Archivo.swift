import Foundation

/// Puente al servidor RAG (/api/search). Solo recupera trozos de texto; Siri redacta.
enum Archivo {
    /// Viene de RAG_SERVER en Config/*.xcconfig (Info.plist → RAGServer); se puede cambiar en la app.
    static let servidorPorDefecto = Bundle.main.object(forInfoDictionaryKey: "RAGServer") as? String ?? "http://localhost:8765"
    static var servidor: String { UserDefaults.standard.string(forKey: "servidor") ?? servidorPorDefecto }

    struct Hit: Decodable {
        let name: String
        let collection: String?
        let text: String?
        let title: String?
    }

    static func pedir(_ q: String, modo: String, timeout: TimeInterval, k: Int) async throws -> [Hit] {
        var c = URLComponents(string: servidor + "/api/search")!
        c.queryItems = [.init(name: "q", value: q), .init(name: "k", value: "\(k)"),
                        .init(name: "kinds", value: "texto"), .init(name: "mode", value: modo)]
        return try await Red.json(c.url!, timeout: timeout)
    }

    /// Primero híbrido (vectores + palabras). Si el modelo de embeddings no responde, solo palabras (bm25).
    static func buscar(_ q: String, k: Int = 4) async -> Respuesta {
        var modo = "hybrid"
        var hits: [Hit]
        do {
            hits = try await pedir(q, modo: modo, timeout: 20, k: k)   // la primera vez carga EmbeddingGemma (~8 s)
        } catch {
            modo = "bm25"
            do { hits = try await pedir(q, modo: modo, timeout: 8, k: k) } catch {
                return Respuesta(aviso: String(localized: "El servidor RAG no responde (\(servidor))."),
                                 paraSiri: String(localized: "El servidor RAG no responde. Hay que arrancarlo."))
            }
        }
        hits = hits.filter { !($0.text ?? "").isEmpty }
        guard !hits.isEmpty else {
            return Respuesta(aviso: String(localized: "Sin resultados."), paraSiri: String(localized: "No encuentro nada sobre «\(q)» en el archivo RAG."))
        }
        let resultados = hits.enumerated().map { i, h in
            Resultado(id: "\(i)-\(h.name)", titulo: h.title ?? h.name,
                      fuente: "\(h.collection ?? "?") · \(h.name)" + (modo == "bm25" ? " · " + String(localized: "solo palabras") : ""),
                      texto: Texto.limpio(h.text ?? ""))
        }
        // Siri tiene poco contexto: 3 trozos cortos, cada uno con su fuente.
        let trozos = resultados.prefix(3).enumerated().map { i, r in
            "\(i + 1)) \(r.titulo) [\(r.fuente.components(separatedBy: " · ").first ?? "")]: \(Texto.corta(r.texto, 450))"
        }
        return Respuesta(resultados: resultados,
                         paraSiri: String(localized: "Del archivo RAG sobre «\(q)»:") + " " + trozos.joined(separator: " "))
    }
}
