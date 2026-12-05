import Observation
import SwiftUI

/// Lo que Siri buscó por última vez, para enseñarlo si abre la app.
@MainActor @Observable
final class SearchRouter {
    static let shared = SearchRouter()
    var term = ""
}

/// Ventana común: un cuadro de búsqueda y los trozos encontrados, con su fuente.
struct BuscadorView: View {
    let titulo: LocalizedStringKey
    let ayuda: LocalizedStringKey
    let buscar: (String) async -> Respuesta
    @State private var router = SearchRouter.shared
    @State private var consulta = ""
    @State private var respuesta = Respuesta()
    @State private var buscando = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                TextField(ayuda, text: $consulta).textFieldStyle(.roundedBorder).onSubmit { lanzar(consulta) }
                Button("Buscar") { lanzar(consulta) }.disabled(consulta.trimmingCharacters(in: .whitespaces).isEmpty)
                if buscando { ProgressView().controlSize(.small) }
            }
            if let aviso = respuesta.aviso { Text(aviso).foregroundStyle(.secondary) }
            List(respuesta.resultados) { r in
                VStack(alignment: .leading, spacing: 4) {
                    Text(r.titulo).font(.headline)
                    Text(r.fuente).font(.caption).foregroundStyle(.secondary)
                    Text(r.texto).textSelection(.enabled)
                }.padding(.vertical, 4)
            }
        }
        .padding()
        .navigationTitle(titulo)
        .frame(minWidth: 560, minHeight: 420)
        .onAppear { if !router.term.isEmpty { consulta = router.term; lanzar(router.term) } }
        .onChange(of: router.term) { _, t in consulta = t; lanzar(t) }
    }

    private func lanzar(_ q: String) {
        let q = q.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return }
        buscando = true
        Task { respuesta = await buscar(q); buscando = false }
    }
}
