import SwiftUI

@main
struct McpApp: App {
    var body: some Scene {
        WindowGroup {
            VStack(spacing: 0) {
                BuscadorView(titulo: "Mcp — memoria de agentes", ayuda: "Concepto, autor o libro (ej. margen de seguridad)") {
                    await Memoria.buscar($0)
                }
                HStack { Spacer(); IdiomaPicker() }.padding([.horizontal, .bottom])
            }
            .task { await FichasSpotlight.update() }
        }
    }
}
