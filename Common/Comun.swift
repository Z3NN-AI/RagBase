import Foundation

/// Un trozo encontrado: lo que se enseña en la app y lo que se le pasa a Siri.
struct Resultado: Identifiable, Hashable {
    let id: String
    let titulo: String
    let fuente: String
    let texto: String
}

struct Respuesta {
    var resultados: [Resultado] = []
    var aviso: String?          // "no responde", "sin resultados"…
    /// Texto para Siri (su contexto es pequeño: lo justo y con la fuente).
    var paraSiri = ""
}

enum Texto {
    /// Palabras que no ayudan a buscar (español). Los buscadores pensados para inglés se lían con ellas.
    static let vacias: Set<String> = Set("""
    a al algo como cómo con cual cuál cuales cuáles de del donde dónde el ella ellos en entre es esa ese eso esta este
    esto estos fue ha hay la las le les lo los mas más me mi mis muy no o para pero por porque que qué quien quién se si
    sí sin sobre son su sus tal te tiene tienen un una unas uno unos y ya yo dime dame explica explícame calcula calcular
    significa sirve hacer hago hace busca buscar ficha fichas sale salen archivo
    the of and or to in on is are was what how why who which an does do did explain tell me about search find for with
    """.split(whereSeparator: \.isWhitespace).map(String.init))

    static func palabras(_ q: String) -> [String] {
        q.lowercased().split { !($0.isLetter || $0.isNumber) }.map(String.init)
            .filter { $0.count > 1 && !vacias.contains($0) }
    }

    /// Quita el markdown sencillo y junta los espacios, para que Siri lo lea limpio.
    static func limpio(_ s: String) -> String {
        s.replacingOccurrences(of: "**", with: "").replacingOccurrences(of: "##", with: "")
            .split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    /// Corta a `n` caracteres sin partir palabras.
    static func corta(_ s: String, _ n: Int) -> String {
        guard s.count > n else { return s }
        let trozo = s.prefix(n)
        return (trozo.lastIndex(of: " ").map { String(trozo[..<$0]) } ?? String(trozo)) + "…"
    }

    /// ¿Aparece `nombre` como palabras completas dentro de `texto`? ("per" sí en "el per", no en "superávit")
    static func contiene(_ texto: String, _ nombre: String) -> Bool {
        guard !nombre.isEmpty else { return false }
        let patron = "(?<![\\p{L}\\p{N}])" + NSRegularExpression.escapedPattern(for: nombre) + "(?![\\p{L}\\p{N}])"
        return texto.range(of: patron, options: [.regularExpression, .caseInsensitive]) != nil
    }
}

/// El nombre que tiene esta app (y con el que Siri la reconoce): cada uno elige el suyo en Config/Local.xcconfig.
enum NombreApp {
    static let actual = Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
        ?? Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String ?? ""
}

/// Hace una petición HTTP y decodifica el JSON.
enum Red {
    static func json<T: Decodable>(_ url: URL, body: [String: Any]? = nil, timeout: TimeInterval = 15) async throws -> T {
        var req = URLRequest(url: url, timeoutInterval: timeout)
        if let body {
            req.httpMethod = "POST"
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.httpBody = try JSONSerialization.data(withJSONObject: body)
        }
        let (data, resp) = try await URLSession.shared.data(for: req)
        if let http = resp as? HTTPURLResponse, http.statusCode != 200 { throw URLError(.badServerResponse) }
        return try JSONDecoder().decode(T.self, from: data)
    }
}
