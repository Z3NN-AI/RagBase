import SwiftUI

@main
struct RAGbaseApp: App {
    @AppStorage("servidor") private var servidor = Archivo.servidorPorDefecto

    var body: some Scene {
        WindowGroup {
            VStack(spacing: 0) {
                TabView {
                    BuscadorView(titulo: "\(NombreApp.actual) — RAG", ayuda: "Pregunta o tema (ej. flujo de caja libre)") {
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
            .bienvenida("Busca en tu servidor RAG (tus libros, notas, PDF…). Con Siri, la app recupera los trozos y Siri redacta la respuesta. En la pestaña Preguntar eliges tú el modelo, servido por oMLX o Nativ, y el método: RAG, reranker, CAG o KAG.",
                        frase: "«Oye Siri, busca flujo de caja libre en \(NombreApp.actual)»")
        }
        .defaultSize(width: 1100, height: 760)
    }
}
