import SwiftUI

/// Pantalla de bienvenida: qué hace la app, cómo pedírselo a Siri con SU nombre y cómo cambiar ese nombre.
/// Sale la primera vez; luego, con el botón de ayuda de la barra.
struct Bienvenida: View {
    let queHace: LocalizedStringKey
    let frase: LocalizedStringKey
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Bienvenido a \(NombreApp.actual)").font(.title.bold())
            Text(queHace)
            GroupBox {
                VStack(alignment: .leading, spacing: 8) {
                    Text(frase).font(.title3).italic()
                    Text("Siri busca dentro de la app, lee lo que encuentra y te responde con ello.")
                        .foregroundStyle(.secondary)
                }.frame(maxWidth: .infinity, alignment: .leading).padding(4)
            } label: { Label("Cómo pedírselo a Siri", systemImage: "waveform") }
            GroupBox {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Siri reconoce la app por su nombre: «\(NombreApp.actual)». Cada idioma suena distinto y no hay una palabra que se pronuncie igual en todos, así que cada persona elige la suya.")
                    Text("Para cambiarla, vuelve a ejecutar scripts/configurar.sh: te pregunta el nombre, compila e instala. Antes, pruébala dictando en Notas: si la escribe bien a la primera, Siri también la entenderá.")
                        .foregroundStyle(.secondary)
                }.frame(maxWidth: .infinity, alignment: .leading).padding(4)
            } label: { Label("Tu palabra para Siri", systemImage: "character.bubble") }
            HStack {
                Spacer()
                Button("Empezar") { dismiss() }.keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 540)
    }
}

/// La bienvenida la primera vez que se abre la app, y un botón de ayuda para volver a verla.
struct ConBienvenida: ViewModifier {
    let queHace: LocalizedStringKey
    let frase: LocalizedStringKey
    @AppStorage("bienvenidaVista") private var vista = false
    @State private var mostrar = false

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $mostrar) { Bienvenida(queHace: queHace, frase: frase) }
            .toolbar {
                Button { mostrar = true } label: { Label("Cómo usar con Siri", systemImage: "questionmark.circle") }
            }
            .onAppear { if !vista { vista = true; mostrar = true } }
    }
}

extension View {
    func bienvenida(_ queHace: LocalizedStringKey, frase: LocalizedStringKey) -> some View {
        modifier(ConBienvenida(queHace: queHace, frase: frase))
    }
}
