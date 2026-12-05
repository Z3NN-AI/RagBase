import SwiftUI

@main
struct ArchivoSiriApp: App {
    @AppStorage("servidor") private var servidor = Archivo.servidorPorDefecto

    var body: some Scene {
        WindowGroup {
            VStack(spacing: 0) {
                TabView {
                    BuscadorView(titulo: "archivoSiri — RAG", ayuda: "Pregunta o tema (ej. flujo de caja libre)") {
                        await Archivo.buscar($0)
                    }
                    .tabItem { Label("Buscar", systemImage: "magnifyingglass") }
                    ChatView()
                        .tabItem { Label("Preguntar", systemImage: "bubble.left.and.text.bubble.right") }
                }
                HStack {
                    Text("Servidor RAG:").foregroundStyle(.secondary)
                    TextField(Archivo.servidorPorDefecto, text: $servidor).textFieldStyle(.roundedBorder)
                    IdiomaPicker().padding(.leading)
                }.padding([.horizontal, .bottom])
            }
        }
        .defaultSize(width: 1100, height: 760)
    }
}
