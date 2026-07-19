import SwiftUI

struct RootView: View {
    @EnvironmentObject private var session: MacSession

    var body: some View {
        Group {
            if session.isLoggedIn {
                NavigationSplitView {
                    SidebarView()
                } detail: {
                    DetailHostView()
                }
                .navigationSplitViewStyle(.balanced)
            } else {
                LoginView()
            }
        }
        .alert("AtlantiX", isPresented: Binding(get: { session.errorMessage != nil }, set: { if !$0 { session.errorMessage = nil } })) {
            Button("OK", role: .cancel) { session.errorMessage = nil }
        } message: { Text(session.errorMessage ?? "") }
    }
}

struct SidebarView: View {
    @EnvironmentObject private var session: MacSession
    var body: some View {
        List(SidebarSection.allCases, selection: $session.selectedSection) { section in
            Label(section.rawValue, systemImage: section.icon).tag(section)
        }
        .safeAreaInset(edge: .top) {
            VStack(spacing: 8) {
                Image(systemName: "play.square.stack.fill").font(.system(size: 42)).foregroundStyle(.purple)
                Text("AtlantiX").font(.title2.bold())
                Text("Player per macOS").font(.caption).foregroundStyle(.secondary)
            }.padding(.vertical, 18).frame(maxWidth: .infinity)
        }
        .safeAreaInset(edge: .bottom) {
            Button("Impostazioni") { NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil) }
                .buttonStyle(.plain).padding()
        }
        .navigationTitle("AtlantiX")
    }
}

struct DetailHostView: View {
    @EnvironmentObject private var session: MacSession
    var body: some View {
        switch session.selectedSection ?? .home {
        case .home: HomeView()
        case .live: LiveView()
        case .movies: MoviesView()
        case .series: SeriesView()
        case .downloads: DownloadsView()
        }
    }
}
