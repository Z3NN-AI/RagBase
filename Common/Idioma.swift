import AppKit
import SwiftUI

/// Selector de idioma de la app. Ofrece los idiomas que trae la app (sus String Catalogs):
/// si alguien añade polaco o alemán a los .xcstrings, aparece aquí solo.
/// macOS aplica el idioma al abrir la app, por eso hay un botón para reabrirla.
struct IdiomaPicker: View {
    @State private var elegido = IdiomaPicker.guardado ?? ""
    private let inicial = IdiomaPicker.guardado ?? ""

    /// Idioma elegido para esta app (dominio propio de la app, no el del sistema).
    static var guardado: String? {
        guard let id = Bundle.main.bundleIdentifier else { return nil }
        return (UserDefaults.standard.persistentDomain(forName: id)?["AppleLanguages"] as? [String])?.first
    }

    static var disponibles: [String] {
        Bundle.main.localizations.filter { $0 != "Base" }.sorted { nombre($0) < nombre($1) }
    }

    /// Cada idioma escrito en su propia lengua: "Español", "English", "Polski"…
    static func nombre(_ codigo: String) -> String {
        Locale(identifier: codigo).localizedString(forIdentifier: codigo)?.localizedCapitalized ?? codigo
    }

    var body: some View {
        HStack {
            Picker("Idioma", selection: $elegido) {
                Text("El del sistema").tag("")
                ForEach(Self.disponibles, id: \.self) { Text(verbatim: Self.nombre($0)).tag($0) }
            }
            .fixedSize()
            .onChange(of: elegido) { _, nuevo in
                if nuevo.isEmpty { UserDefaults.standard.removeObject(forKey: "AppleLanguages") }
                else { UserDefaults.standard.set([nuevo], forKey: "AppleLanguages") }
            }
            if elegido != inicial {
                Button("Reabrir para aplicar", action: Self.reabrir)
            }
        }
    }

    static func reabrir() {
        let conf = NSWorkspace.OpenConfiguration()
        conf.createsNewApplicationInstance = true
        NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: conf) { _, _ in
            DispatchQueue.main.async { NSApp.terminate(nil) }
        }
    }
}
