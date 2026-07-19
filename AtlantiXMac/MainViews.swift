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
                    TextField("Username", text: $session.username).textContentType(.username)
                    SecureField("Password", text: $session.password).textContentType(.password).onSubmit { Task { await session.login() } }
                }.textFieldStyle(.roundedBorder).frame(width: 420)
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
            VStack(alignment: .leading, spacing: 28) {
                HStack {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("Bentornato, \(session.username)").font(.largeTitle.bold())
                        Text("Tutti i tuoi contenuti AtlantiX sul Mac").foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button { Task { await session.reloadAll() } } label: { Label("Aggiorna", systemImage: "arrow.clockwise") }
                }
                HStack(spacing: 16) {
                    StatCard(title: "Canali", value: session.liveStreams.count, icon: "dot.radiowaves.left.and.right")
                    StatCard(title: "Film", value: session.movies.count, icon: "film")
                    StatCard(title: "Serie", value: session.series.count, icon: "rectangle.stack")
                }
                MovieRail(title: "Film recenti", items: Array(session.movies.prefix(18)))
                SeriesRail(title: "Serie in evidenza", items: Array(session.series.prefix(18)))
                CategoryRail(title: "Categorie film", categories: session.movieCategories, icon: "film.stack")
                CategoryRail(title: "Categorie serie", categories: session.seriesCategories, icon: "rectangle.stack.fill")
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
    @State private var selectedCategory: String? = nil
    @State private var selected: LiveStream?
    private var filtered: [LiveStream] {
        session.liveStreams.filter { item in
            (selectedCategory == nil || item.categoryID == selectedCategory) &&
            (search.isEmpty || item.name.localizedCaseInsensitiveContains(search))
        }
    }
    var body: some View {
        NavigationSplitView {
            List(selection: $selectedCategory) {
                Label("Tutti i canali", systemImage: "square.grid.2x2").tag(String?.none)
                Section("Categorie") { ForEach(session.liveCategories) { category in Text(category.categoryName).tag(Optional(category.categoryID)) } }
            }.navigationTitle("Diretta")
        } content: {
            List(filtered, selection: $selected) { item in
                HStack(spacing: 10) {
                    AsyncImage(url: URL(string: item.streamIcon ?? "")) { image in image.resizable().scaledToFit() } placeholder: { Image(systemName: "tv") }
                        .frame(width: 34, height: 28)
                    Text(item.name).lineLimit(2)
                }.tag(item)
            }.searchable(text: $search, prompt: "Cerca canale").navigationTitle(selectedCategoryName(session.liveCategories, selectedCategory) ?? "Tutti i canali")
        } detail: {
            if let selected, let url = session.liveURL(for: selected) { PlayerView(title: selected.name, url: url) }
            else { EmptyStateView(title: "Seleziona un canale", systemImage: "tv", message: "Scegli un canale per iniziare la riproduzione.") }
        }
    }
}

struct MoviesView: View {
    @EnvironmentObject private var session: MacSession
    @State private var search = ""
    @State private var selectedCategory: String? = nil
    private var filtered: [VODStream] {
        session.movies.filter { item in
            (selectedCategory == nil || item.categoryID == selectedCategory) &&
            (search.isEmpty || item.name.localizedCaseInsensitiveContains(search))
        }
    }
    var body: some View {
        NavigationSplitView {
            List(selection: $selectedCategory) {
                Label("Tutti i film", systemImage: "film").tag(String?.none)
                Section("Categorie") { ForEach(session.movieCategories) { category in Text(category.categoryName).tag(Optional(category.categoryID)) } }
            }.navigationTitle("Film")
        } detail: {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 175), spacing: 18)], spacing: 24) {
                    ForEach(filtered) { movie in NavigationLink { MovieDetailView(movie: movie) } label: { PosterCard(title: movie.name, subtitle: movie.genre, image: movie.streamIcon) }.buttonStyle(.plain) }
                }.padding(28)
            }.searchable(text: $search, prompt: "Cerca film").navigationTitle(selectedCategoryName(session.movieCategories, selectedCategory) ?? "Tutti i film")
        }
    }
}

struct MovieDetailView: View {
    @EnvironmentObject private var session: MacSession
    let movie: VODStream
    @State private var info: VODInfoResponse?
    @State private var loading = true
    var body: some View {
        ScrollView {
            HStack(alignment: .top, spacing: 30) {
                AsyncImage(url: URL(string: info?.info?.movieImage ?? movie.streamIcon ?? "")) { image in image.resizable().scaledToFill() } placeholder: { Rectangle().fill(.purple.opacity(0.18)) }
                    .frame(width: 300, height: 440).clipped().clipShape(RoundedRectangle(cornerRadius: 20))
                VStack(alignment: .leading, spacing: 18) {
                    Text(info?.info?.name ?? movie.name).font(.system(size: 36, weight: .bold))
                    HStack(spacing: 12) {
                        if let rating = info?.info?.rating ?? movie.rating { Label(rating, systemImage: "star.fill") }
                        if let genre = info?.info?.genre ?? movie.genre { Text(genre) }
                        if let duration = info?.info?.duration ?? movie.duration { Text(duration) }
                    }.foregroundStyle(.secondary)
                    if let plot = info?.info?.plot ?? movie.plot { Text(plot).font(.title3).lineSpacing(4) }
                    if let cast = info?.info?.cast ?? movie.cast { DetailLine(label: "Cast", value: cast) }
                    if let director = info?.info?.director ?? movie.director { DetailLine(label: "Regia", value: director) }
                    if let url = session.movieURL(for: movie) {
                        HStack(spacing: 12) {
                            NavigationLink { PlayerView(title: movie.name, url: url) } label: {
                                Label("Guarda ora", systemImage: "play.fill").frame(minWidth: 150)
                            }.buttonStyle(.borderedProminent).controlSize(.large)
                            Button {
                                session.downloads.start(title: movie.name, kind: .movie, remoteURL: url, artwork: info?.info?.movieImage ?? movie.streamIcon)
                            } label: {
                                Label(session.downloads.contains(remoteURL: url) ? "In download" : "Scarica", systemImage: "arrow.down.circle.fill")
                            }.buttonStyle(.bordered).controlSize(.large)
                              .disabled(session.downloads.contains(remoteURL: url))
                        }
                    } else {
                        Label("Film non disponibile", systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                    }
                    Spacer()
                }.frame(maxWidth: .infinity, alignment: .leading)
            }.padding(32)
        }.overlay { if loading { ProgressView() } }
        .task { defer { loading = false }; info = try? await session.loadMovieInfo(movie) }
        .navigationTitle(movie.name)
    }
}

struct SeriesView: View {
    @EnvironmentObject private var session: MacSession
    @State private var search = ""
    @State private var selectedCategory: String? = nil
    private var filtered: [SeriesItem] {
        session.series.filter { item in
            (selectedCategory == nil || item.categoryID == selectedCategory) &&
            (search.isEmpty || item.name.localizedCaseInsensitiveContains(search))
        }
    }
    var body: some View {
        NavigationSplitView {
            List(selection: $selectedCategory) {
                Label("Tutte le serie", systemImage: "rectangle.stack").tag(String?.none)
                Section("Categorie") { ForEach(session.seriesCategories) { category in Text(category.categoryName).tag(Optional(category.categoryID)) } }
            }.navigationTitle("Serie")
        } detail: {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 175), spacing: 18)], spacing: 24) {
                    ForEach(filtered) { item in NavigationLink { SeriesDetailView(item: item) } label: { PosterCard(title: item.name, subtitle: item.genre, image: item.cover) }.buttonStyle(.plain) }
                }.padding(28)
            }.searchable(text: $search, prompt: "Cerca serie").navigationTitle(selectedCategoryName(session.seriesCategories, selectedCategory) ?? "Tutte le serie")
        }
    }
}

struct SeriesDetailView: View {
    @EnvironmentObject private var session: MacSession
    let item: SeriesItem
    @State private var info: SeriesInfoResponse?
    @State private var selectedSeason: String?
    @State private var loading = true
    private var seasons: [String] { (info?.episodes.keys.map { $0 } ?? []).sorted { (Int($0) ?? 0) < (Int($1) ?? 0) } }
    private var episodes: [Episode] { guard let key = selectedSeason ?? seasons.first else { return [] }; return info?.episodes[key] ?? [] }
    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .top, spacing: 26) {
                AsyncImage(url: URL(string: info?.info?.cover ?? item.cover ?? "")) { image in image.resizable().scaledToFill() } placeholder: { Rectangle().fill(.purple.opacity(0.18)) }
                    .frame(width: 220, height: 320).clipped().clipShape(RoundedRectangle(cornerRadius: 18))
                VStack(alignment: .leading, spacing: 14) {
                    Text(info?.info?.name ?? item.name).font(.system(size: 34, weight: .bold))
                    if let genre = info?.info?.genre ?? item.genre { Text(genre).foregroundStyle(.secondary) }
                    if let plot = info?.info?.plot ?? item.plot { Text(plot).font(.title3).lineSpacing(3).lineLimit(8) }
                    if !seasons.isEmpty { Picker("Stagione", selection: Binding(get: { selectedSeason ?? seasons.first ?? "" }, set: { selectedSeason = $0 })) { ForEach(seasons, id: \.self) { Text("Stagione \($0)").tag($0) } }.frame(width: 220) }
                }.frame(maxWidth: .infinity, alignment: .leading)
            }.padding(28)
            Divider()
            List(episodes) { episode in
                NavigationLink {
                    if let url = session.episodeURL(for: episode) { PlayerView(title: episode.title, url: url) }
                    else { EmptyStateView(title: "Episodio non disponibile", systemImage: "exclamationmark.triangle", message: "Non è stato possibile creare il collegamento video.") }
                } label: {
                    HStack(spacing: 14) {
                        AsyncImage(url: URL(string: episode.info?.movieImage ?? "")) { image in image.resizable().scaledToFill() } placeholder: { Rectangle().fill(.secondary.opacity(0.15)) }
                            .frame(width: 120, height: 68).clipped().clipShape(RoundedRectangle(cornerRadius: 8))
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Episodio \(episode.episodeNum) · \(episode.title)").font(.headline)
                            if let plot = episode.info?.plot { Text(plot).foregroundStyle(.secondary).lineLimit(2) }
                        }
                        Spacer()
                        if let url = session.episodeURL(for: episode) {
                            Button {
                                session.downloads.start(title: "\(item.name) · S\(selectedSeason ?? "-") E\(episode.episodeNum) · \(episode.title)", kind: .episode, remoteURL: url, artwork: episode.info?.movieImage ?? item.cover)
                            } label: {
                                Image(systemName: session.downloads.contains(remoteURL: url) ? "checkmark.circle.fill" : "arrow.down.circle")
                                    .font(.title2)
                            }.buttonStyle(.plain).disabled(session.downloads.contains(remoteURL: url))
                            Image(systemName: "play.circle.fill").font(.title2).foregroundStyle(.purple)
                        }
                    }.padding(.vertical, 6)
                }
            }
        }.overlay { if loading { ProgressView() } }
        .task { defer { loading = false }; info = try? await session.loadSeriesInfo(item); selectedSeason = seasons.first }
        .navigationTitle(item.name)
    }
}

struct DownloadsView: View {
    @EnvironmentObject private var session: MacSession
    @State private var filter: DownloadKind? = nil
    private var items: [OfflineDownload] {
        guard let filter else { return session.downloads.items }
        return session.downloads.items.filter { $0.kind == filter }
    }
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Download").font(.largeTitle.bold())
                    Text("Guarda film ed episodi anche senza connessione").foregroundStyle(.secondary)
                }
                Spacer()
                Picker("Filtro", selection: $filter) {
                    Text("Tutti").tag(DownloadKind?.none)
                    Text("Film").tag(Optional(DownloadKind.movie))
                    Text("Episodi").tag(Optional(DownloadKind.episode))
                }.pickerStyle(.segmented).frame(width: 280)
            }.padding(28)
            Divider()
            if items.isEmpty {
                EmptyStateView(title: "Nessun download", systemImage: "arrow.down.circle", message: "Apri la scheda di un film o una serie e premi Scarica.")
            } else {
                List(items) { item in
                    HStack(spacing: 16) {
                        AsyncImage(url: URL(string: item.artwork ?? "")) { image in image.resizable().scaledToFill() } placeholder: { RoundedRectangle(cornerRadius: 10).fill(.purple.opacity(0.16)) }
                            .frame(width: 92, height: 58).clipped().clipShape(RoundedRectangle(cornerRadius: 10))
                        VStack(alignment: .leading, spacing: 6) {
                            Text(item.title).font(.headline).lineLimit(2)
                            if item.state == .downloading {
                                ProgressView(value: item.progress).frame(maxWidth: 340)
                                Text("Download in corso · \(Int(item.progress * 100))%").font(.caption).foregroundStyle(.secondary)
                            } else if item.state == .completed {
                                Label("Disponibile offline", systemImage: "checkmark.circle.fill").font(.caption).foregroundStyle(.green)
                            } else {
                                Label(item.errorMessage ?? "Download non riuscito", systemImage: "exclamationmark.triangle.fill").font(.caption).foregroundStyle(.orange)
                            }
                        }
                        Spacer()
                        if item.state == .completed, let localURL = item.localURL {
                            NavigationLink { PlayerView(title: item.title, url: localURL) } label: { Label("Riproduci", systemImage: "play.fill") }.buttonStyle(.borderedProminent)
                        }
                        Button(role: .destructive) { session.downloads.remove(item) } label: { Image(systemName: "trash") }.buttonStyle(.borderless)
                    }.padding(.vertical, 8)
                }
            }
        }.navigationTitle("Download")
    }
}

struct EmptyStateView: View {
    let title: String; let systemImage: String; let message: String
    var body: some View { VStack(spacing: 14) { Image(systemName: systemImage).font(.system(size: 44, weight: .semibold)).foregroundStyle(.secondary); Text(title).font(.title2.bold()); Text(message).foregroundStyle(.secondary).multilineTextAlignment(.center).frame(maxWidth: 420) }.padding(40).frame(maxWidth: .infinity, maxHeight: .infinity) }
}

struct SettingsView: View {
    @EnvironmentObject private var session: MacSession
    @AppStorage("mac.autoplay") private var autoplay = true
    @AppStorage("mac.appearance") private var appearance = "Sistema"
    @AppStorage("mac.cellularDownloads") private var allowMetered = false
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                HStack(spacing: 18) {
                    Image(systemName: "play.square.stack.fill").font(.system(size: 44)).foregroundStyle(.white, .purple)
                    VStack(alignment: .leading) { Text("AtlantiX").font(.largeTitle.bold()); Text("Preferenze e account").foregroundStyle(.secondary) }
                    Spacer()
                    Text("v1.0 · Build 7").font(.caption).foregroundStyle(.secondary)
                }.padding(24).background(LinearGradient(colors: [.purple.opacity(0.7), .indigo.opacity(0.45)], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 22))

                SettingsCard(title: "Account", icon: "person.crop.circle.fill") {
                    LabeledContent("Utente", value: session.username)
                    LabeledContent("Stato", value: "Connesso")
                    Divider()
                    Button("Esci dall’account", role: .destructive) { session.logout() }
                }
                SettingsCard(title: "Riproduzione", icon: "play.circle.fill") {
                    Toggle("Avvia automaticamente la riproduzione", isOn: $autoplay)
                    Text("Il player verifica il collegamento prima di aprirlo, evitando chiusure improvvise.").font(.caption).foregroundStyle(.secondary)
                }
                SettingsCard(title: "Download", icon: "arrow.down.circle.fill") {
                    Toggle("Consenti download su reti a consumo", isOn: $allowMetered)
                    LabeledContent("Elementi salvati", value: session.downloads.items.filter { $0.state == .completed }.count.formatted())
                    LabeledContent("Cartella", value: "Application Support/AtlantiX/Downloads")
                }
                SettingsCard(title: "Aspetto", icon: "circle.lefthalf.filled") {
                    Picker("Tema", selection: $appearance) { Text("Sistema").tag("Sistema"); Text("Chiaro").tag("Chiaro"); Text("Scuro").tag("Scuro") }.pickerStyle(.segmented)
                }
            }.padding(28).frame(maxWidth: 760)
        }.navigationTitle("Impostazioni")
    }
}

struct SettingsCard<Content: View>: View {
    let title: String
    let icon: String
    let content: Content
    init(title: String, icon: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.icon = icon
        self.content = content()
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Label(title, systemImage: icon).font(.title2.bold()).foregroundStyle(.primary)
            content
        }.padding(22).frame(maxWidth: .infinity, alignment: .leading).background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18))
    }
}

struct PlayerView: View {
    let title: String; let url: URL
    @State private var player: AVPlayer?
    @State private var errorText: String?
    @State private var preparing = true
    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                Color.black
                if let player { VideoPlayer(player: player) }
                else if preparing { ProgressView("Preparazione del video…").tint(.white).foregroundStyle(.white) }
                else { EmptyStateView(title: "Impossibile riprodurre", systemImage: "exclamationmark.triangle.fill", message: errorText ?? "Il collegamento video non è valido o il server non risponde.") }
            }
            HStack { Text(title).font(.headline).lineLimit(1); Spacer(); Button("Riproduci") { player?.play() }; Button("Pausa") { player?.pause() } }.padding()
        }
        .navigationTitle(title)
        .task { await preparePlayer() }
        .onDisappear { player?.pause(); player = nil }
    }
    @MainActor private func preparePlayer() async {
        guard url.isFileURL || ["http", "https"].contains(url.scheme?.lowercased() ?? "") else { preparing = false; errorText = "Indirizzo video non valido."; return }
        let asset = AVURLAsset(url: url)
        do {
            let playable = try await asset.load(.isPlayable)
            guard playable else { throw URLError(.cannotDecodeContentData) }
            let newPlayer = AVPlayer(playerItem: AVPlayerItem(asset: asset))
            player = newPlayer; preparing = false
            if UserDefaults.standard.object(forKey: "mac.autoplay") as? Bool ?? true { newPlayer.play() }
        } catch {
            preparing = false; errorText = "Il contenuto non è disponibile: \(error.localizedDescription)"
        }
    }
}

struct PosterCard: View {
    let title: String; let subtitle: String?; let image: String?
    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            AsyncImage(url: URL(string: image ?? "")) { phase in if let img = phase.image { img.resizable().scaledToFill() } else { ZStack { Rectangle().fill(.purple.opacity(0.18)); Image(systemName: "play.rectangle.fill").font(.largeTitle).foregroundStyle(.purple) } } }
                .frame(height: 250).clipped().clipShape(RoundedRectangle(cornerRadius: 14))
            Text(title).font(.headline).lineLimit(2)
            if let subtitle, !subtitle.isEmpty { Text(subtitle).font(.caption).foregroundStyle(.secondary).lineLimit(1) }
        }.contentShape(Rectangle())
    }
}

struct MovieRail: View {
    let title: String; let items: [VODStream]
    var body: some View { VStack(alignment: .leading, spacing: 14) { Text(title).font(.title2.bold()); ScrollView(.horizontal) { HStack(spacing: 16) { ForEach(items) { movie in NavigationLink { MovieDetailView(movie: movie) } label: { PosterCard(title: movie.name, subtitle: movie.genre, image: movie.streamIcon).frame(width: 175) }.buttonStyle(.plain) } } } } }
}
struct SeriesRail: View {
    let title: String; let items: [SeriesItem]
    var body: some View { VStack(alignment: .leading, spacing: 14) { Text(title).font(.title2.bold()); ScrollView(.horizontal) { HStack(spacing: 16) { ForEach(items) { item in NavigationLink { SeriesDetailView(item: item) } label: { PosterCard(title: item.name, subtitle: item.genre, image: item.cover).frame(width: 175) }.buttonStyle(.plain) } } } } }
}
struct CategoryRail: View {
    let title: String; let categories: [Category]; let icon: String
    var body: some View { VStack(alignment: .leading, spacing: 14) { Text(title).font(.title2.bold()); LazyVGrid(columns: [GridItem(.adaptive(minimum: 210), spacing: 14)], spacing: 14) { ForEach(categories.prefix(12)) { category in HStack { Image(systemName: icon).foregroundStyle(.purple); Text(category.categoryName).lineLimit(1); Spacer(); Image(systemName: "chevron.right").foregroundStyle(.secondary) }.padding(16).background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14)) } } } }
}
struct DetailLine: View { let label: String; let value: String; var body: some View { VStack(alignment: .leading, spacing: 4) { Text(label).font(.caption).foregroundStyle(.secondary); Text(value) } } }
private func selectedCategoryName(_ categories: [Category], _ id: String?) -> String? { guard let id else { return nil }; return categories.first(where: { $0.categoryID == id })?.categoryName }
