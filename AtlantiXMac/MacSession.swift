import Foundation
import SwiftUI

@MainActor
final class MacSession: ObservableObject {
    let downloads = DownloadManager()
    @Published var isLoggedIn = false
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var username = ""
    @Published var password = ""
    @Published var baseURL = ""
    @Published var liveCategories: [Category] = []
    @Published var movieCategories: [Category] = []
    @Published var seriesCategories: [Category] = []
    @Published var liveStreams: [LiveStream] = []
    @Published var movies: [VODStream] = []
    @Published var series: [SeriesItem] = []
    @Published var selectedSection: SidebarSection? = .home

    private let defaults = UserDefaults.standard

    init() {
        username = defaults.string(forKey: "mac.username") ?? ""
        password = defaults.string(forKey: "mac.password") ?? ""
        baseURL = defaults.string(forKey: "mac.baseURL") ?? ""

        let hasSavedSession = defaults.bool(forKey: "mac.hasSavedSession")
        isLoggedIn = hasSavedSession && !username.isEmpty && !password.isEmpty

        if isLoggedIn {
            Task { await restoreSession() }
        }
    }

    private func restoreSession() async {
        do {
            let config = try await APIClient.shared.fetchConfig()
            guard config.enabled else { throw APIError.disabled(config.message) }
            baseURL = config.dns.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            defaults.set(baseURL, forKey: "mac.baseURL")

            let result = try await APIClient.shared.login(
                baseURL: baseURL,
                username: username,
                password: password
            )
            guard result.userInfo?.auth == 1,
                  (result.userInfo?.status ?? "").lowercased() == "active" else {
                throw APIError.invalidCredentials
            }

            isLoggedIn = true
            await reloadAll()
        } catch {
            // Come su iOS, se manca soltanto la connessione manteniamo la sessione salvata.
            if let apiError = error as? APIError {
                switch apiError {
                case .invalidCredentials, .disabled(_), .activation(_):
                    isLoggedIn = false
                    defaults.set(false, forKey: "mac.hasSavedSession")
                    errorMessage = apiError.localizedDescription
                default:
                    isLoggedIn = true
                    errorMessage = nil
                }
            } else {
                isLoggedIn = true
                errorMessage = nil
            }
        }
    }

    func login() async {
        let cleanUsername = username.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanUsername.isEmpty, !password.isEmpty else {
            errorMessage = "Inserisci nome utente e password."
            return
        }

        username = cleanUsername
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            let config = try await APIClient.shared.fetchConfig()
            guard config.enabled else { throw APIError.disabled(config.message) }

            let cleanBaseURL = config.dns.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            let result = try await APIClient.shared.login(
                baseURL: cleanBaseURL,
                username: username,
                password: password
            )

            guard result.userInfo?.auth == 1,
                  (result.userInfo?.status ?? "").lowercased() == "active" else {
                throw APIError.invalidCredentials
            }

            baseURL = cleanBaseURL
            defaults.set(username, forKey: "mac.username")
            defaults.set(password, forKey: "mac.password")
            defaults.set(baseURL, forKey: "mac.baseURL")
            defaults.set(true, forKey: "mac.hasSavedSession")
            isLoggedIn = true
            await reloadAll()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func logout() {
        defaults.removeObject(forKey: "mac.username")
        defaults.removeObject(forKey: "mac.password")
        defaults.removeObject(forKey: "mac.baseURL")
        defaults.set(false, forKey: "mac.hasSavedSession")
        liveCategories = []; movieCategories = []; seriesCategories = []
        liveStreams = []; movies = []; series = []
        isLoggedIn = false
    }

    func reloadAll() async {
        guard isLoggedIn else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            async let lc = APIClient.shared.categories(baseURL: normalizedBaseURL, username: username, password: password, type: .live)
            async let mc = APIClient.shared.categories(baseURL: normalizedBaseURL, username: username, password: password, type: .movies)
            async let sc = APIClient.shared.categories(baseURL: normalizedBaseURL, username: username, password: password, type: .series)
            async let ls = APIClient.shared.liveStreams(baseURL: normalizedBaseURL, username: username, password: password)
            async let ms = APIClient.shared.vodStreams(baseURL: normalizedBaseURL, username: username, password: password)
            async let ss = APIClient.shared.series(baseURL: normalizedBaseURL, username: username, password: password)
            (liveCategories, movieCategories, seriesCategories, liveStreams, movies, series) = try await (lc, mc, sc, ls, ms, ss)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    var normalizedBaseURL: String {
        var value = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        if !value.hasPrefix("http://") && !value.hasPrefix("https://") { value = "http://" + value }
        return value.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
    }

    func liveURL(for stream: LiveStream) -> URL? {
        URL(string: "\(normalizedBaseURL)/live/\(username)/\(password)/\(stream.streamID).m3u8")
    }

    func movieURL(for movie: VODStream) -> URL? {
        let ext = movie.containerExtension?.isEmpty == false ? movie.containerExtension! : "mp4"
        return URL(string: "\(normalizedBaseURL)/movie/\(username)/\(password)/\(movie.streamID).\(ext)")
    }

    func episodeURL(for episode: Episode) -> URL? {
        let ext = episode.containerExtension?.isEmpty == false ? episode.containerExtension! : "mp4"
        return URL(string: "\(normalizedBaseURL)/series/\(username)/\(password)/\(episode.id).\(ext)")
    }

    func loadMovieInfo(_ movie: VODStream) async throws -> VODInfoResponse {
        try await APIClient.shared.vodInfo(baseURL: normalizedBaseURL, username: username, password: password, vodID: movie.streamID)
    }

    func loadSeriesInfo(_ item: SeriesItem) async throws -> SeriesInfoResponse {
        try await APIClient.shared.seriesInfo(baseURL: normalizedBaseURL, username: username, password: password, seriesID: item.seriesID)
    }
}

enum SidebarSection: String, CaseIterable, Identifiable {
    case home = "Home", live = "Diretta", movies = "Film", series = "Serie", downloads = "Download", settings = "Impostazioni"
    var id: String { rawValue }
    var icon: String {
        switch self {
        case .home: return "house.fill"
        case .live: return "dot.radiowaves.left.and.right"
        case .movies: return "film.fill"
        case .series: return "rectangle.stack.fill"
        case .downloads: return "arrow.down.circle.fill"
        case .settings: return "gearshape.fill"
        }
    }
}

enum DownloadKind: String, Codable, Hashable { case movie = "Film", episode = "Episodio" }
enum DownloadState: String, Codable, Hashable { case downloading, completed, failed }

struct OfflineDownload: Identifiable, Codable, Equatable {
    let id: UUID
    let title: String
    let kind: DownloadKind
    let remoteURLString: String
    let artwork: String?
    var localFilename: String?
    var progress: Double
    var state: DownloadState
    var errorMessage: String?
    var localURL: URL? {
        guard let localFilename else { return nil }
        return DownloadManager.downloadsDirectory.appendingPathComponent(localFilename)
    }
}

@MainActor
final class DownloadManager: ObservableObject {
    @Published private(set) var items: [OfflineDownload] = []
    static let downloadsDirectory: URL = {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let folder = base.appendingPathComponent("AtlantiX/Downloads", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }()
    private var tasks: [UUID: Task<Void, Never>] = [:]
    private let metadataURL = downloadsDirectory.appendingPathComponent("downloads.json")

    init() { load() }

    func contains(remoteURL: URL) -> Bool { items.contains { $0.remoteURLString == remoteURL.absoluteString && $0.state != .failed } }

    func start(title: String, kind: DownloadKind, remoteURL: URL, artwork: String?) {
        guard !contains(remoteURL: remoteURL) else { return }
        let id = UUID()
        let item = OfflineDownload(id: id, title: title, kind: kind, remoteURLString: remoteURL.absoluteString, artwork: artwork, localFilename: nil, progress: 0.05, state: .downloading, errorMessage: nil)
        items.insert(item, at: 0); save()
        tasks[id] = Task { [weak self] in
            guard let self else { return }
            do {
                let (temporaryURL, response) = try await URLSession.shared.download(from: remoteURL)
                guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else { throw URLError(.badServerResponse) }
                let ext = remoteURL.pathExtension.isEmpty ? "mp4" : remoteURL.pathExtension
                let filename = "\(id.uuidString).\(ext)"
                let destination = Self.downloadsDirectory.appendingPathComponent(filename)
                try? FileManager.default.removeItem(at: destination)
                try FileManager.default.moveItem(at: temporaryURL, to: destination)
                if let index = self.items.firstIndex(where: { $0.id == id }) {
                    self.items[index].localFilename = filename; self.items[index].progress = 1; self.items[index].state = .completed; self.save()
                }
            } catch {
                if let index = self.items.firstIndex(where: { $0.id == id }) {
                    self.items[index].state = .failed; self.items[index].errorMessage = error.localizedDescription; self.save()
                }
            }
            self.tasks[id] = nil
        }
    }

    func remove(_ item: OfflineDownload) {
        tasks[item.id]?.cancel(); tasks[item.id] = nil
        if let url = item.localURL { try? FileManager.default.removeItem(at: url) }
        items.removeAll { $0.id == item.id }; save()
    }
    private func load() {
        guard let data = try? Data(contentsOf: metadataURL), let decoded = try? JSONDecoder().decode([OfflineDownload].self, from: data) else { return }
        items = decoded.map { value in
            var copy = value
            if copy.state == .downloading { copy.state = .failed; copy.errorMessage = "Download interrotto. Eliminalo e riprova." }
            if copy.state == .completed, let url = copy.localURL, !FileManager.default.fileExists(atPath: url.path) { copy.state = .failed; copy.errorMessage = "File offline non trovato." }
            return copy
        }
    }
    private func save() { if let data = try? JSONEncoder().encode(items) { try? data.write(to: metadataURL, options: .atomic) } }
}
