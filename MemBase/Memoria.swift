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
        /// Cómo pedirla de palabra: la sigla si la hay ("Coste medio ponderado del capital (WACC)" -> "WACC").
        var corto: String {
            if let a = nombre.range(of: " ("), nombre.hasSuffix(")") {
                let sigla = nombre[a.upperBound..<nombre.index(before: nombre.endIndex)]
                if sigla.count <= 6, sigla == sigla.uppercased() { return String(sigla) }
            }
            return nombre.components(separatedBy: " (").first ?? nombre
        }
        /// La idea, sin fórmulas ni ejemplos: la definición y la primera frase de «Qué indica» (o «Cómo se usa», «Qué hizo»).
        var resumen: String {
            let partes = cuerpo.components(separatedBy: "\n\n").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
            let definicion = Texto.limpio(partes.first ?? cuerpo)
            for seccion in ["**Qué indica:**", "**Cómo se usa:**", "**Qué hizo:**"] {
                guard let p = partes.first(where: { $0.hasPrefix(seccion) }) else { continue }
                let frase = Texto.limpio(Memoria.primeraFrase(String(p.dropFirst(seccion.count))))
                let r = definicion + " " + frase.prefix(1).uppercased() + frase.dropFirst()
                if r.count <= 500 { return r }  // si no cabe entera, mejor sin ella que cortada
                break
            }
            // Definición muy larga: las frases enteras que quepan.
            var r = "", resto = Substring(definicion)
            while !resto.isEmpty {
                let f = Memoria.primeraFrase(String(resto))
                if r.count + f.count + 1 > 500 { break }
                r += (r.isEmpty ? "" : " ") + f
                resto = resto.dropFirst(f.count).drop(while: \.isWhitespace)
            }
            return r.isEmpty ? Texto.corta(definicion, 500) : r
        }
    }

    /// Palabras con las que se pide la ficha entera en vez del resumen.
    static let pideCompleta: Set<String> = Set("""
    completa completo entera entero detalle detalles detallada detallado fórmula formula fórmulas formulas calcula
    calcular cálculo ejemplo ejemplos full complete detail detailed example examples calculate
    """.split(whereSeparator: \.isWhitespace).map(String.init))

    static func primeraFrase(_ s: String) -> String {
        let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let r = t.range(of: "[.!?](?=\\s+[\\p{Lu}¿¡«]|$)", options: .regularExpression) else { return t }
        return String(t[..<r.upperBound])
    }

    private struct Lista: Decodable { let memories: [Mem] }
    private struct Hits: Decodable { struct Hit: Decodable { let obsId: String; let score: Double }; let results: [Hit] }

    static func todas() async throws -> [Mem] {
        let lista: Lista = try await Red.json(api.appending(path: "memories"), timeout: 10)
        return lista.memories
    }

    /// 1) fichas cuyo nombre aparece tal cual en la pregunta (el más largo primero: "margen ebitda" antes que "ebitda");
    /// 2) el buscador de agentmemory con la pregunta sin palabras vacías, subiendo las que tienen las palabras en el nombre.
    /// Para Siri, el resumen; la ficha entera si `completa` o si la pregunta lo pide («fórmula», «ejemplo», «completa»…).
    static func buscar(_ q: String, n: Int = 3, completa: Bool = false) async -> Respuesta {
        let lista: [Mem]
        do { lista = try await todas() } catch {
            return Respuesta(aviso: String(localized: "agentmemory no responde en \(api.absoluteString)."),
                             paraSiri: String(localized: "La memoria de agentes (agentmemory) no responde en este Mac. Hay que arrancarla."))
        }
        let porId = Dictionary(lista.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        let exactas = lista.filter { Texto.contiene(q, $0.base) }.sorted { $0.base.count > $1.base.count }

        // «fórmula» pide la ficha entera… salvo que sea parte del nombre buscado («Fórmula mágica»).
        let delNombre = Set(exactas.first.map { Texto.palabras($0.base) } ?? [])
        let pide = { (w: String) in pideCompleta.contains(w) && !delNombre.contains(w) }
        let completa = completa || q.lowercased().split { !($0.isLetter || $0.isNumber) }.contains { pide(String($0)) }
        let palabras = Texto.palabras(q).filter { !pide($0) }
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
        let entera = Texto.limpio(primera.cuerpo)
        var siri: String
        if completa {
            siri = Texto.corta(entera, 1100)
            if elegidas.count > 1 {
                let otras = elegidas.dropFirst().map(\.nombre).joined(separator: ", ")
                siri += " " + String(localized: "También hay fichas de: \(otras).")
            }
        } else {
            siri = primera.resumen
            if siri != entera {
                siri += " " + String(localized: "Para la ficha completa, di: «busca ficha completa de \(primera.corto) en \(NombreApp.actual)».")
            }
        }
        return Respuesta(resultados: resultados, paraSiri: siri)
    }
}
