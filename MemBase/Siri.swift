import AppIntents
import CoreSpotlight
import Foundation

// Igual que IberTren: el nuevo Siri lee la app a través de un intent de búsqueda (.system.search)
// y de fichas indexadas en Spotlight. La app recupera; Siri redacta la respuesta.

@AppIntent(schema: .system.search)
struct BuscarEnMcpIntent: ShowInAppSearchResultsIntent {
    static let searchScopes: [StringSearchScope] = [.general]
    var criteria: StringSearchCriteria

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        SearchRouter.shared.term = criteria.term
        let r = await Memoria.buscar(criteria.term)
        return .result(dialog: "\(r.paraSiri)")
    }
}

struct ConsultarMcpIntent: AppIntent {
    static let title: LocalizedStringResource = "Consultar la memoria de agentes"
    static let description = IntentDescription("Busca en la agent memory: fichas de finanzas y lo que guarden los agentes.")
    @Parameter(title: "Concepto, autor, libro o pregunta") var consulta: String
    static var parameterSummary: some ParameterSummary { Summary("Consultar \(\.$consulta)") }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog & ReturnsValue<String> {
        let r = await Memoria.buscar(consulta)
        return .result(value: r.paraSiri, dialog: "\(r.paraSiri)")
    }
}

struct FichaCompletaMcpIntent: AppIntent {
    static let title: LocalizedStringResource = "Ficha completa de la memoria de agentes"
    static let description = IntentDescription("La ficha entera, con fórmulas y ejemplos.")
    @Parameter(title: "Concepto, autor, libro o pregunta") var consulta: String
    static var parameterSummary: some ParameterSummary { Summary("Ficha completa de \(\.$consulta)") }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog & ReturnsValue<String> {
        let r = await Memoria.buscar(consulta, completa: true)
        return .result(value: r.paraSiri, dialog: "\(r.paraSiri)")
    }
}

struct McpShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: ConsultarMcpIntent(), phrases: [
            "Consulta \(.applicationName)",
            "Pregunta a \(.applicationName)",
        ], shortTitle: "Consultar", systemImageName: "brain")
        AppShortcut(intent: FichaCompletaMcpIntent(), phrases: [
            "Ficha completa en \(.applicationName)",
        ], shortTitle: "Ficha completa", systemImageName: "doc.text")
    }
}

// MARK: - Fichas en Spotlight

struct FichaMcp: IndexedEntity {
    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Ficha de memoria")
    static let defaultQuery = FichaMcpQuery()
    var id: String
    var title: String
    var detail: String
    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(title)", subtitle: "\(detail)") }
    var attributeSet: CSSearchableItemAttributeSet {
        let a = CSSearchableItemAttributeSet()
        a.title = title; a.displayName = title; a.contentDescription = detail; a.textContent = detail
        a.keywords = [title, NombreApp.actual, "memoria"]
        return a
    }
}

struct FichaMcpQuery: EntityQuery {
    @MainActor func entities(for identifiers: [String]) async throws -> [FichaMcp] {
        FichasSpotlight.current.filter { identifiers.contains($0.id) }
    }
    @MainActor func suggestedEntities() async throws -> [FichaMcp] { Array(FichasSpotlight.current.prefix(20)) }
}

@MainActor
enum FichasSpotlight {
    static private(set) var current: [FichaMcp] = []

    /// Una ficha de Spotlight por memoria, para que Siri también las encuentre sin nombrar la app.
    static func update() async {
        guard let todas = try? await Memoria.todas() else { return }
        current = todas.map { FichaMcp(id: $0.id, title: $0.nombre, detail: Texto.corta(Texto.limpio($0.cuerpo), 600)) }
        try? await CSSearchableIndex.default().deleteAllSearchableItems()
        try? await CSSearchableIndex.default().indexAppEntities(current)
    }
}
