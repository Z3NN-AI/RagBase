import SwiftUI

@main
struct MemBaseApp: App {
    var body: some Scene {
        WindowGroup {
            VStack(spacing: 0) {
                BuscadorView(titulo: "\(NombreApp.actual) — memoria de agentes", ayuda: "Concepto, autor o libro (ej. margen de seguridad)") {
                    await Memoria.buscar($0)
                }
                HStack { Spacer(); IdiomaPicker() }.padding([.horizontal, .bottom])
            }
            .task { await FichasSpotlight.update() }
            .bienvenida("Busca en la memoria que comparten tus agentes (agentmemory): fichas, notas y lo que hayan guardado. Primero busca el nombre exacto de la ficha y, si no hay nada, te dice que no lo tiene.",
                        frase: "«Oye Siri, busca EBITDA en \(NombreApp.actual)»")
        }
    }
}
