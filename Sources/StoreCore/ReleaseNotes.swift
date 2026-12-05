import Foundation

/// `owner/name` of a GitHub repository, read from a homepage or download URL.
public struct GitHubRepo: Hashable, Sendable, CustomStringConvertible {
    public let owner: String
    public let name: String

    public var description: String { "\(owner)/\(name)" }
    public var webURL: URL { URL(string: "https://github.com/\(owner)/\(name)")! }

    public init(owner: String, name: String) {
        self.owner = owner
        self.name = name
    }

    public init?(url text: String) {
        guard let url = URL(string: text), let host = url.host?.lowercased(),
            host == "github.com" || host == "www.github.com"
        else { return nil }
        let parts = url.path.split(separator: "/").map(String.init)
        guard parts.count >= 2 else { return nil }
        var name = parts[1]
        if name.hasSuffix(".git") { name.removeLast(4) }
        guard !parts[0].isEmpty, !name.isEmpty else { return nil }
        self.init(owner: parts[0], name: name)
    }
}

/// A GitHub release, as `GET /repos/{owner}/{repo}/releases` returns it.
public struct Release: Codable, Hashable, Sendable {
    public let tagName: String
    public let name: String?
    public let body: String?
    public let publishedAt: Date?
    public let draft: Bool?
    public let prerelease: Bool?

    enum CodingKeys: String, CodingKey {
        case name, body, draft, prerelease
        case tagName = "tag_name"
        case publishedAt = "published_at"
    }

    public init(
        tagName: String, name: String? = nil, body: String? = nil, publishedAt: Date? = nil,
        draft: Bool = false, prerelease: Bool = false
    ) {
        self.tagName = tagName
        self.name = name
        self.body = body
        self.publishedAt = publishedAt
        self.draft = draft
        self.prerelease = prerelease
    }

    public var version: Version? { Version(tagName) }

    public static func decodeList(_ data: Data) throws -> [Release] {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode([Release].self, from: data)
    }
}

/// The releases a user skips by updating from `installed` to `latest`: installed < v <= latest,
/// newest first. Drafts and prereleases are left out; brew never installs them.
public func notesBetween(installed: Version, latest: Version, releases: [Release]) -> [Release] {
    releases
        .filter { $0.draft != true && $0.prerelease != true }
        .compactMap { release in release.version.map { (release, $0) } }
        .filter { installed < $0.1 && $0.1 <= latest }
        .sorted { $0.1 > $1.1 }
        .map(\.0)
}
