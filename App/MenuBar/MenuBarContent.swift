import AppKit
import SleeperKit
import SwiftUI

/// Contenido del menú de la barra: refrescar ahora, cambiar de liga, avisos de puntos, abrir al iniciar sesión y salir.
/// Las acciones que dependen del poller o de las ventanas las inyecta quien monta el menú (FN-011).
struct MenuBarContent: View {
    let onRefresh: @MainActor () -> Void
    let onChangeLeague: @MainActor () -> Void
    let onQuit: @MainActor () -> Void
    @Bindable var launchAtLogin: LaunchAtLoginModel
    /// Los interruptores viven en `UserDefaults` y se leen en cada evento, así que un cambio no pide reiniciar.
    @AppStorage(AlertSettings.enabledKey) private var alertsEnabled = AlertSettings.defaultValue
    @AppStorage(AlertSettings.includeRivalKey) private var alertsIncludeRival = AlertSettings.defaultValue
    /// Un valor guardado que no se reconoce lo lee `@AppStorage` como `AlertForm.default`, igual que `AlertSettings.form`.
    @AppStorage(AlertSettings.formKey) private var alertForm = AlertForm.default

    init(
        onRefresh: @escaping @MainActor () -> Void,
        onChangeLeague: @escaping @MainActor () -> Void,
        launchAtLogin: LaunchAtLoginModel,
        onQuit: @escaping @MainActor () -> Void = { NSApplication.shared.terminate(nil) }
    ) {
        self.onRefresh = onRefresh
        self.onChangeLeague = onChangeLeague
        self.launchAtLogin = launchAtLogin
        self.onQuit = onQuit
    }

    var body: some View {
        Button("Refrescar ahora", action: onRefresh)
            .keyboardShortcut("r")

        Button("Cambiar de liga…", action: onChangeLeague)

        Divider()

        Toggle("Avisos de puntos", isOn: $alertsEnabled)
        // «Incluir al rival» solo tiene efecto con los avisos activados.
        Toggle("Incluir al rival", isOn: $alertsIncludeRival)
            .disabled(!alertsEnabled)
        Picker("Forma del aviso", selection: $alertForm) {
            Text("Zonas").tag(AlertForm.zones)
            Text("Píldora").tag(AlertForm.pill)
        }
        .disabled(!alertsEnabled)

        Toggle(
            "Abrir al iniciar sesión",
            isOn: Binding(get: { launchAtLogin.isEnabled }, set: { launchAtLogin.setEnabled($0) })
        )

        if launchAtLogin.needsApproval {
            Text("Apruébalo en Ajustes del Sistema → Elementos de inicio")
        }
        if let error = launchAtLogin.errorMessage {
            Text("No se pudo cambiar: \(error)")
        }

        Divider()

        Button("Salir", action: onQuit)
            .keyboardShortcut("q")
    }
}
