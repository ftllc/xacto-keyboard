import SwiftUI
import XactoKit
import XactoUI

@main
struct XactoKeyboardApp: App {
    @StateObject private var model = KeyboardModel()

    var body: some Scene {
        MenuBarExtra {
            MenuView()
                .environmentObject(model)
        } label: {
            Image(systemName: model.level > 0.01 ? "light.max" : "light.min")
                .accessibilityLabel("Keyboard light \(Int((model.level * 100).rounded())) percent")
                .onAppear { model.start() }
        }
        .menuBarExtraStyle(.window)

        // ⌘, from the app menu still opens the same window (see SettingsWindow); the menu's "Settings…" uses it directly
        Settings {
            SettingsView().environmentObject(model)
        }
    }
}
