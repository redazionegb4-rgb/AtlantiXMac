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
        isLoggedIn = !username.isEmpty && !password.isEmpty && !baseURL.isEmpty
        if isLoggedIn { Task { await reloadAll() } }
    }

    func login() async {
        guard !username.isEmpty, !password.isEmpty, !baseURL.isEmpty else {
            errorMessage = "Inserisci server, username e password."
            return
        }
        isLoading = true
        defer { isLoading = false }
        do {
            let result = try await APIClient.shared.login(baseURL: normalizedBaseURL, username: username, password: password)
            guard result.userInfo?.auth == 1 else { throw APIError.invalidCredentials }
            defaults.set(username, forKey: "mac.username")
            defaults.set(password, forKey: "mac.password")
            defaults.set(normalizedBaseURL, forKey: "mac.baseURL")
            baseURL = normalizedBaseURL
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
