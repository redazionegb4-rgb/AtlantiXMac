import SwiftUI

@main
struct AtlantiXMacApp: App {
    @StateObject private var session = MacSession()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(session)
                .frame(minWidth: 1050, minHeight: 700)
        }
        .windowStyle(.titleBar)
        .commands {
            CommandGroup(replacing: .newItem) { }
            CommandMenu("AtlantiX") {
                Button("Aggiorna contenuti") { Task { await session.reloadAll() } }
                    .keyboardShortcut("r", modifiers: [.command])
                Divider()
                Button("Esci dall’account") { session.logout() }
            }
        }
        Settings {
            SettingsView()
                .environmentObject(session)
                .frame(width: 560, height: 420)
        }
    }
}
