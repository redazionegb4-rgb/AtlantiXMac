import SwiftUI
import AVKit

struct LoginView: View {
    @EnvironmentObject private var session: MacSession
    var body: some View {
        ZStack {
            LinearGradient(colors: [.black, .purple.opacity(0.55), .black], startPoint: .topLeading, endPoint: .bottomTrailing).ignoresSafeArea()
            VStack(spacing: 22) {
                Image(systemName: "play.square.stack.fill").font(.system(size: 74)).foregroundStyle(.white, .purple)
                Text("AtlantiX").font(.system(size: 38, weight: .bold))
                Text("Accedi al tuo servizio IPTV").foregroundStyle(.secondary)
                VStack(spacing: 14) {
                    TextField("Username", text: $session.username)
                        .textContentType(.username)
                    SecureField("Password", text: $session.password)
                        .textContentType(.password)
                        .onSubmit { Task { await session.login() } }
                }
                .textFieldStyle(.roundedBorder)
                .frame(width: 420)
                Button { Task { await session.login() } } label: {
                    if session.isLoading { ProgressView().controlSize(.small) } else { Text("Accedi").frame(width: 180) }
                }.buttonStyle(.borderedProminent).controlSize(.large)
            }.padding(44).background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 28)).shadow(radius: 30)
        }
    }
}

struct HomeView: View {
    @EnvironmentObject private var session: MacSession
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                HStack {
                    VStack(alignment: .leading) {
                        Text("Bentornato").font(.largeTitle.bold())
                        Text("La tua libreria AtlantiX sul Mac").foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button { Task { await session.reloadAll() } } label: { Label("Aggiorna", systemImage: "arrow.clockwise") }
                }
                HStack(spacing: 16) {
                    StatCard(title: "Canali", value: session.liveStreams.count, icon: "dot.radiowaves.left.and.right")
                    StatCard(title: "Film", value: session.movies.count, icon: "film")
                    StatCard(title: "Serie", value: session.series.count, icon: "rectangle.stack")
                }
                ContentSection(title: "Film recenti", items: Array(session.movies.prefix(12)))
                SeriesSection(title: "Serie in evidenza", items: Array(session.series.prefix(12)))
            }.padding(30)
        }.overlay { if session.isLoading { ProgressView().controlSize(.large) } }
    }
}

struct StatCard: View {
    let title: String; let value: Int; let icon: String
    var body: some View {
        HStack { Image(systemName: icon).font(.title).foregroundStyle(.purple); VStack(alignment: .leading) { Text(value.formatted()).font(.title.bold()); Text(title).foregroundStyle(.secondary) }; Spacer() }
            .padding(22).frame(maxWidth: .infinity).background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18))
    }
}

struct LiveView: View {
    @EnvironmentObject private var session: MacSession
    @State private var search = ""
    @State private var selected: LiveStream?
    var filtered: [LiveStream] { search.isEmpty ? session.liveStreams : session.liveStreams.filter { $0.name.localizedCaseInsensitiveContains(search) } }
    var body: some View {
        NavigationSplitView {
            List(filtered, selection: $selected) { item in Label(item.name, systemImage: "tv").tag(item) }
                .searchable(text: $search, prompt: "Cerca canale")
                .navigationTitle("Diretta")
        } detail: {
            if let selected, let url = session.liveURL(for: selected) {
                PlayerView(title: selected.name, url: url)
            } else {
                EmptyStateView(
                    title: "Seleziona un canale",
                    systemImage: "tv",
                    message: "Scegli un canale dall’elenco per iniziare la riproduzione."
                )
            }
        }
    }
}

struct MoviesView: View {
    @EnvironmentObject private var session: MacSession
    @State private var search = ""
    var filtered: [VODStream] { search.isEmpty ? session.movies : session.movies.filter { $0.name.localizedCaseInsensitiveContains(search) } }
    var body: some View {
        ScrollView { LazyVGrid(columns: [GridItem(.adaptive(minimum: 170), spacing: 18)], spacing: 22) { ForEach(filtered) { movie in NavigationLink { if let url = session.movieURL(for: movie) { PlayerView(title: movie.name, url: url) } } label: { PosterCard(title: movie.name, image: movie.streamIcon) }.buttonStyle(.plain) } }.padding(28) }
            .searchable(text: $search, prompt: "Cerca film").navigationTitle("Film")
    }
}

struct SeriesView: View {
    @EnvironmentObject private var session: MacSession
    @State private var search = ""
    var filtered: [SeriesItem] { search.isEmpty ? session.series : session.series.filter { $0.name.localizedCaseInsensitiveContains(search) } }
    var body: some View {
        ScrollView { LazyVGrid(columns: [GridItem(.adaptive(minimum: 170), spacing: 18)], spacing: 22) { ForEach(filtered) { item in PosterCard(title: item.name, image: item.cover) } }.padding(28) }
            .searchable(text: $search, prompt: "Cerca serie").navigationTitle("Serie")
    }
}

struct DownloadsView: View {
    var body: some View {
        EmptyStateView(
            title: "Download",
            systemImage: "arrow.down.circle",
            message: "La gestione dei download offline sarà disponibile nel prossimo aggiornamento Mac."
        )
        .navigationTitle("Download")
    }
}

struct EmptyStateView: View {
    let title: String
    let systemImage: String
    let message: String

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: systemImage)
                .font(.system(size: 44, weight: .semibold))
                .foregroundStyle(.secondary)

            Text(title)
                .font(.title2.bold())

            Text(message)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 420)
        }
        .padding(40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct SettingsView: View {
    @EnvironmentObject private var session: MacSession
    @AppStorage("mac.autoplay") private var autoplay = true
    @AppStorage("mac.appearance") private var appearance = "Sistema"
    var body: some View {
        Form {
            Section("Riproduzione") { Toggle("Riproduzione automatica", isOn: $autoplay) }
            Section("Aspetto") { Picker("Tema", selection: $appearance) { Text("Sistema").tag("Sistema"); Text("Chiaro").tag("Chiaro"); Text("Scuro").tag("Scuro") } }
            Section("Account") { LabeledContent("Utente", value: session.username); Button("Esci dall’account", role: .destructive) { session.logout() } }
        }.formStyle(.grouped).padding().navigationTitle("Impostazioni")
    }
}

struct PlayerView: View {
    let title: String; let url: URL
    @State private var player: AVPlayer
    init(title: String, url: URL) { self.title = title; self.url = url; _player = State(initialValue: AVPlayer(url: url)) }
    var body: some View { VStack(spacing: 0) { VideoPlayer(player: player).onAppear { player.play() }.onDisappear { player.pause() }; HStack { Text(title).font(.headline); Spacer(); Button("Riproduci") { player.play() }; Button("Pausa") { player.pause() } }.padding() }.navigationTitle(title) }
}

struct PosterCard: View {
    let title: String; let image: String?
    var body: some View { VStack(alignment: .leading, spacing: 9) { AsyncImage(url: URL(string: image ?? "")) { phase in if let img = phase.image { img.resizable().scaledToFill() } else { ZStack { Rectangle().fill(.purple.opacity(0.18)); Image(systemName: "play.rectangle.fill").font(.largeTitle).foregroundStyle(.purple) } } }.frame(height: 240).clipped().clipShape(RoundedRectangle(cornerRadius: 14)); Text(title).font(.headline).lineLimit(2) }.contentShape(Rectangle()) }
}

struct ContentSection: View {
    let title: String; let items: [VODStream]
    var body: some View { VStack(alignment: .leading, spacing: 14) { Text(title).font(.title2.bold()); ScrollView(.horizontal) { HStack(spacing: 16) { ForEach(items) { PosterCard(title: $0.name, image: $0.streamIcon).frame(width: 170) } } } } }
}
struct SeriesSection: View {
    let title: String; let items: [SeriesItem]
    var body: some View { VStack(alignment: .leading, spacing: 14) { Text(title).font(.title2.bold()); ScrollView(.horizontal) { HStack(spacing: 16) { ForEach(items) { PosterCard(title: $0.name, image: $0.cover).frame(width: 170) } } } } }
}
