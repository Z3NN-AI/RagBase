import AppIntents
import Foundation

// Igual que IberTren: el nuevo Siri lee la app a través de un intent de búsqueda (.system.search).
// La app recupera trozos del servidor RAG; Siri redacta la respuesta con ellos.

@AppIntent(schema: .system.search)
struct BuscarEnArchivoIntent: ShowInAppSearchResultsIntent {
    static let searchScopes: [StringSearchScope] = [.general]
    var criteria: StringSearchCriteria

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        SearchRouter.shared.term = criteria.term
        let r = await Archivo.buscar(criteria.term)
        return .result(dialog: "\(r.paraSiri)")
    }
}

struct ConsultarArchivoIntent: AppIntent {
    static let title: LocalizedStringResource = "Consultar el archivo RAG"
    static let description = IntentDescription("Busca en tu servidor RAG y devuelve los trozos más útiles con su fuente.")
    @Parameter(title: "Pregunta o tema") var consulta: String
    static var parameterSummary: some ParameterSummary { Summary("Consultar \(\.$consulta)") }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog & ReturnsValue<String> {
        let r = await Archivo.buscar(consulta)
        return .result(value: r.paraSiri, dialog: "\(r.paraSiri)")
    }
}

struct ArchivoShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: ConsultarArchivoIntent(), phrases: [
            "Consulta \(.applicationName)",
            "Pregunta a \(.applicationName)",
        ], shortTitle: "Consultar", systemImageName: "books.vertical")
    }
}
