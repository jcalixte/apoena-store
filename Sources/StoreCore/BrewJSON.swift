import Foundation

// The shapes `brew tap-info --json` and `brew info --json=v2` print. Every field is optional except
// the token or name: Homebrew adds and reshapes fields between releases, and a missing one should
// cost a blank line on a card, not the whole catalog.

public struct BrewTapInfo: Decodable, Sendable {
    public let name: String
    public let path: String?
    public let installed: Bool?
    public let caskTokens: [String]?
    public let formulaNames: [String]?

    enum CodingKeys: String, CodingKey {
        case name, path, installed
        case caskTokens = "cask_tokens"
        case formulaNames = "formula_names"
    }

    public static func decode(_ data: Data) throws -> BrewTapInfo? {
        try JSONDecoder().decode([BrewTapInfo].self, from: data).first
    }
}

public struct BrewInfo: Decodable, Sendable {
    public let casks: [BrewCask]
    public let formulae: [BrewFormula]

    enum CodingKeys: String, CodingKey { case casks, formulae }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        casks = try container.decodeIfPresent([BrewCask].self, forKey: .casks) ?? []
        formulae = try container.decodeIfPresent([BrewFormula].self, forKey: .formulae) ?? []
    }

    public static func decode(_ data: Data) throws -> BrewInfo {
        try JSONDecoder().decode(BrewInfo.self, from: data)
    }
}

public struct BrewCask: Decodable, Sendable {
    public let token: String
    public let fullToken: String?
    public let name: [String]?
    public let desc: String?
    public let homepage: String?
    public let url: String?
    public let version: String?
    public let installed: String?
    public let outdated: Bool?
    public let caveats: String?
    public let dependsOn: DependsOn?
    public let artifacts: [Artifact]?

    public struct DependsOn: Decodable, Sendable {
        public let formula: [String]?
        public let macOS: [String: [String]]?

        enum CodingKeys: String, CodingKey {
            case formula
            case macOS = "macos"
        }

        public init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            formula = try? container.decodeIfPresent([String].self, forKey: .formula)
            macOS = try? container.decodeIfPresent([String: [String]].self, forKey: .macOS)
        }
    }

    /// One entry of `artifacts`. Only `app` is read; the others (`uninstall`, `zap`, …) have
    /// shapes of their own and are skipped.
    public struct Artifact: Decodable, Sendable {
        public let app: [String]?

        enum CodingKeys: String, CodingKey { case app }

        public init(from decoder: Decoder) throws {
            let container = try? decoder.container(keyedBy: CodingKeys.self)
            app = (try? container?.decodeIfPresent([LenientString].self, forKey: .app))?
                .compactMap(\.value)
        }
    }

    enum CodingKeys: String, CodingKey {
        case token, name, desc, homepage, url, version, installed, outdated, caveats, artifacts
        case fullToken = "full_token"
        case dependsOn = "depends_on"
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        token = try container.decode(String.self, forKey: .token)
        fullToken = try? container.decodeIfPresent(String.self, forKey: .fullToken)
        name = try? container.decodeIfPresent([String].self, forKey: .name)
        desc = try? container.decodeIfPresent(String.self, forKey: .desc)
        homepage = try? container.decodeIfPresent(String.self, forKey: .homepage)
        url = try? container.decodeIfPresent(String.self, forKey: .url)
        version = try? container.decodeIfPresent(String.self, forKey: .version)
        installed = try? container.decodeIfPresent(String.self, forKey: .installed)
        outdated = try? container.decodeIfPresent(Bool.self, forKey: .outdated)
        caveats = try? container.decodeIfPresent(String.self, forKey: .caveats)
        dependsOn = try? container.decodeIfPresent(DependsOn.self, forKey: .dependsOn)
        artifacts = try? container.decodeIfPresent([Artifact].self, forKey: .artifacts)
    }
}

public struct BrewFormula: Decodable, Sendable {
    public let name: String
    public let fullName: String?
    public let desc: String?
    public let homepage: String?
    public let stableVersion: String?
    public let stableURL: String?
    public let installedVersions: [String]
    public let outdated: Bool?
    public let caveats: String?
    public let dependencies: [String]?

    enum CodingKeys: String, CodingKey {
        case name, desc, homepage, versions, urls, installed, outdated, caveats, dependencies
        case fullName = "full_name"
    }

    struct Versions: Decodable { let stable: String? }
    struct URLs: Decodable { let stable: Stable? }
    struct Stable: Decodable { let url: String? }
    struct Installed: Decodable { let version: String? }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        name = try container.decode(String.self, forKey: .name)
        fullName = try? container.decodeIfPresent(String.self, forKey: .fullName)
        desc = try? container.decodeIfPresent(String.self, forKey: .desc)
        homepage = try? container.decodeIfPresent(String.self, forKey: .homepage)
        stableVersion = (try? container.decodeIfPresent(Versions.self, forKey: .versions))??.stable
        stableURL = (try? container.decodeIfPresent(URLs.self, forKey: .urls))??.stable?.url
        installedVersions =
            ((try? container.decodeIfPresent([Installed].self, forKey: .installed)) ?? nil)?
            .compactMap(\.version) ?? []
        outdated = try? container.decodeIfPresent(Bool.self, forKey: .outdated)
        caveats = try? container.decodeIfPresent(String.self, forKey: .caveats)
        dependencies = try? container.decodeIfPresent([String].self, forKey: .dependencies)
    }
}

/// A string, or anything else decoded as nil, for arrays that mix the two.
struct LenientString: Decodable {
    let value: String?

    init(from decoder: Decoder) throws {
        value = try? decoder.singleValueContainer().decode(String.self)
    }
}
