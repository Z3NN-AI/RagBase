import Foundation

/// Agent memory local (agentmemory, http://127.0.0.1:3111): las fichas de finanzas y lo que guarden los agentes.
enum Memoria {
    static let api = URL(string: "http://127.0.0.1:3111/agentmemory")!
    static let cabecera = "Ficha de finanzas ("

    struct Mem: Decodable, Hashable {
        let id: String
        let content: String
        /// Nombre de la ficha ("EBITDA", "Benjamin Graham"…) o la primera línea de la memoria.
        var nombre: String {
            let primera = content.split(separator: "\n", maxSplits: 1).first.map(String.init) ?? content
            guard primera.hasPrefix(cabecera), let r = primera.range(of: "): ") else { return Texto.corta(primera, 80) }
            return String(primera[r.upperBound...])
        }
        /// Tipo de ficha ("concepto", "autor", "libro") o "memoria".
        var tipo: String {
            guard content.hasPrefix(cabecera), let fin = content.firstIndex(of: ")") else { return "memoria" }
            return String(content[content.index(content.startIndex, offsetBy: cabecera.count)..<fin])
        }
        /// El texto sin la línea de cabecera.
        var cuerpo: String {
            guard content.hasPrefix(cabecera), let r = content.range(of: "\n") else { return content }
            return String(content[r.upperBound...])
        }
        /// "Margen de seguridad (margin of safety)" -> "margen de seguridad"
        var base: String { (nombre.components(separatedBy: " (").first ?? nombre).lowercased() }
    }

    private struct Lista: Decodable { let memories: [Mem] }
    private struct Hits: Decodable { struct Hit: Decodable { let obsId: String; let score: Double }; let results: [Hit] }

    static func todas() async throws -> [Mem] {
        let lista: Lista = try await Red.json(api.appending(path: "memories"), timeout: 10)
        return lista.memories
    }

    /// 1) fichas cuyo nombre aparece tal cual en la pregunta (el más largo primero: "margen ebitda" antes que "ebitda");
    /// 2) el buscador de agentmemory con la pregunta sin palabras vacías, subiendo las que tienen las palabras en el nombre.
    static func buscar(_ q: String, n: Int = 3) async -> Respuesta {
        let lista: [Mem]
        do { lista = try await todas() } catch {
            return Respuesta(aviso: String(localized: "agentmemory no responde en \(api.absoluteString)."),
                             paraSiri: String(localized: "La memoria de agentes (agentmemory) no responde en este Mac. Hay que arrancarla."))
        }
        let porId = Dictionary(lista.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        let exactas = lista.filter { Texto.contiene(q, $0.base) }.sorted { $0.base.count > $1.base.count }

        let palabras = Texto.palabras(q)
        var buscadas: [Mem] = []
        let consulta = palabras.isEmpty ? q : palabras.joined(separator: " ")
        if let hits: Hits = try? await Red.json(api.appending(path: "search"),
                                                body: ["query": consulta, "limit": 10, "format": "compact"]) {
            func extra(_ m: Mem) -> Int {
                let nombre = Set(Texto.palabras(m.nombre))
                return !palabras.isEmpty && palabras.allSatisfy(nombre.contains) ? 1 : 0
            }
            // Solo cuenta si el texto contiene alguna palabra de la pregunta (si no, mejor decir «no lo tengo»).
            func trata(_ m: Mem) -> Bool { let t = m.content.lowercased(); return palabras.contains { t.contains($0) } }
            let orden = hits.results.compactMap { h in porId[h.obsId].map { ($0, h.score) } }.filter { trata($0.0) }
            buscadas = orden.sorted { (extra($0.0), $0.1) > (extra($1.0), $1.1) }.map(\.0)
        }

        var vistos = Set<String>(), elegidas: [Mem] = []
        for m in exactas + buscadas where !vistos.contains(m.id) && elegidas.count < n {
            vistos.insert(m.id); elegidas.append(m)
        }
        guard let primera = elegidas.first else {
            return Respuesta(aviso: String(localized: "Sin resultados."), paraSiri: String(localized: "No tengo nada sobre «\(q)» en la memoria de agentes."))
        }
        let resultados = elegidas.map {
            Resultado(id: $0.id, titulo: $0.nombre, fuente: "agentmemory · \($0.tipo)", texto: Texto.limpio($0.cuerpo))
        }
        var siri = String(localized: "De la memoria de agentes, ficha «\(primera.nombre)»: \(Texto.corta(Texto.limpio(primera.cuerpo), 1100))")
        if elegidas.count > 1 {
            let otras = elegidas.dropFirst().map(\.nombre).joined(separator: ", ")
            siri += " " + String(localized: "También hay fichas de: \(otras).")
        }
        return Respuesta(resultados: resultados, paraSiri: siri)
    }
}
