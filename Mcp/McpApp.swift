import SwiftUI

@main
struct McpApp: App {
    var body: some Scene {
        WindowGroup {
            BuscadorView(titulo: "Mcp — memoria de agentes", ayuda: "Concepto, autor o libro (ej. margen de seguridad)") {
                await Memoria.buscar($0)
            }
            .task { await FichasSpotlight.update() }
        }
    }
}
