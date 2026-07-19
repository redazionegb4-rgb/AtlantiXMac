import Foundation
import SwiftUI

@MainActor
final class MacSession: ObservableObject {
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
    case home = "Home", live = "Diretta", movies = "Film", series = "Serie", downloads = "Download"
    var id: String { rawValue }
    var icon: String {
        switch self {
        case .home: return "house.fill"
        case .live: return "dot.radiowaves.left.and.right"
        case .movies: return "film.fill"
        case .series: return "rectangle.stack.fill"
        case .downloads: return "arrow.down.circle.fill"
        }
    }
}
