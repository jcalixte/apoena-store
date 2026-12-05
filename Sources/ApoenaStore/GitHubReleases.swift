import Foundation
import StoreCore

/// Release notes from the GitHub Releases API, unauthenticated. Each repo's answer is kept on disk
/// with its ETag; revalidating with If-None-Match costs nothing against the 60 requests/hour
/// limit, and the copy is what is shown when offline or rate-limited.
actor GitHubReleases {
    enum Outcome: Sendable {
        case releases([Release], fromCache: Bool)
        case nonePublished
        case unavailable(String)
    }

    private struct CacheEntry: Codable {
        let etag: String?
        let fetchedAt: Date
        let releases: [Release]
    }

    static let shared = GitHubReleases()

    private let directory: URL
    private let session: URLSession
    private var answered: [GitHubRepo: Outcome] = [:]

    init(
        directory: URL = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("dev.apoena.store/releases", isDirectory: true)
    ) {
        self.directory = directory
        let configuration = URLSessionConfiguration.ephemeral
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        configuration.timeoutIntervalForRequest = 15
        session = URLSession(configuration: configuration)
    }

    /// Answers once per repo per launch unless `refresh` asks again.
    func releases(of repo: GitHubRepo, refresh: Bool = false) async -> Outcome {
        if !refresh, let known = answered[repo] { return known }
        let outcome = await fetch(repo)
        answered[repo] = outcome
        return outcome
    }

    func forget() {
        answered = [:]
    }

    private func fetch(_ repo: GitHubRepo) async -> Outcome {
        let cached = readCache(repo)
        var request = URLRequest(
            url: URL(
                string:
                    "https://api.github.com/repos/\(repo.owner)/\(repo.name)/releases?per_page=100"
            )!)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("2022-11-28", forHTTPHeaderField: "X-GitHub-Api-Version")
        request.setValue("ApoenaStore", forHTTPHeaderField: "User-Agent")
        if let etag = cached?.etag { request.setValue(etag, forHTTPHeaderField: "If-None-Match") }

        do {
            let (data, response) = try await session.data(for: request)
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            switch status {
            case 304:
                if let cached { return wrap(cached.releases, fromCache: false) }
            case 200:
                let releases = try Release.decodeList(data)
                let etag = (response as? HTTPURLResponse)?.value(forHTTPHeaderField: "ETag")
                writeCache(
                    repo, CacheEntry(etag: etag, fetchedAt: Date(), releases: releases))
                return wrap(releases, fromCache: false)
            case 404:
                return .nonePublished
            default:
                break
            }
            if let cached { return wrap(cached.releases, fromCache: true) }
            return .unavailable(
                status == 403 || status == 429
                    ? "GitHub is limiting requests for now. Try again in a while."
                    : "GitHub answered \(status).")
        } catch {
            if let cached { return wrap(cached.releases, fromCache: true) }
            return .unavailable("Release notes need a connection the first time.")
        }
    }

    private func wrap(_ releases: [Release], fromCache: Bool) -> Outcome {
        releases.isEmpty ? .nonePublished : .releases(releases, fromCache: fromCache)
    }

    private func file(_ repo: GitHubRepo) -> URL {
        directory.appendingPathComponent("\(repo.owner)__\(repo.name).json")
    }

    private func readCache(_ repo: GitHubRepo) -> CacheEntry? {
        guard let data = try? Data(contentsOf: file(repo)) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(CacheEntry.self, from: data)
    }

    private func writeCache(_ repo: GitHubRepo, _ entry: CacheEntry) {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(entry) else { return }
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try? data.write(to: file(repo), options: .atomic)
    }
}
