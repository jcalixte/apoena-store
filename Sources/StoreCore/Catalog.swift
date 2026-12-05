import Foundation

/// One app (cask) or tool (formula) of the tap, as the store shows it.
public struct CatalogItem: Identifiable, Hashable, Sendable {
    public enum Kind: String, Sendable {
        case app
        case tool
    }

    public let kind: Kind
    public let token: String
    public let fullToken: String
    public let name: String
    public let desc: String?
    public let homepage: String?
    /// The download URL; where the GitHub repo is read from when the homepage is elsewhere.
    public let url: String?
    public let latestVersion: String?
    public let installedVersion: String?
    public let caveats: String?
    public let formulaDependencies: [String]
    /// `Cran.app` for a cask, from its `app` artifact.
    public let appBundleName: String?
    /// `14` for a cask with `depends_on macos: :sonoma`.
    public let minimumMacOS: String?
    private let brewSaysOutdated: Bool

    public var id: String { fullToken }
    public var isInstalled: Bool { installedVersion != nil }

    /// Brew's answer, or a version comparison when brew's is stale (a cask reinstalled from an
    /// older checkout of the tap is installed at an older version but not flagged).
    public var isOutdated: Bool {
        guard let installed = installedVersion.flatMap(Version.init) else { return false }
        if brewSaysOutdated { return true }
        guard let latest = latestVersion.flatMap(Version.init) else { return false }
        return installed < latest
    }

    public var gitHubRepo: GitHubRepo? {
        homepage.flatMap(GitHubRepo.init(url:)) ?? url.flatMap(GitHubRepo.init(url:))
    }

    public var minimumMacOSName: String? {
        guard let minimumMacOS else { return nil }
        let names = [
            "11": "Big Sur", "12": "Monterey", "13": "Ventura", "14": "Sonoma", "15": "Sequoia",
            "26": "Tahoe",
        ]
        if let name = names[minimumMacOS] { return "macOS \(minimumMacOS) \(name)" }
        return "macOS \(minimumMacOS)"
    }

    public init(
        kind: Kind, token: String, fullToken: String, name: String, desc: String? = nil,
        homepage: String? = nil, url: String? = nil, latestVersion: String? = nil,
        installedVersion: String? = nil, outdated: Bool = false, caveats: String? = nil,
        formulaDependencies: [String] = [], appBundleName: String? = nil,
        minimumMacOS: String? = nil
    ) {
        self.kind = kind
        self.token = token
        self.fullToken = fullToken
        self.name = name
        self.desc = desc
        self.homepage = homepage
        self.url = url
        self.latestVersion = latestVersion
        self.installedVersion = installedVersion
        self.brewSaysOutdated = outdated
        self.caveats = caveats
        self.formulaDependencies = formulaDependencies
        self.appBundleName = appBundleName
        self.minimumMacOS = minimumMacOS
    }

    public init(cask: BrewCask) {
        let blank: (String?) -> String? = { text in
            guard let text, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                return nil
            }
            return text
        }
        let minimum = cask.dependsOn?.macOS?[">="]?.first
        self.init(
            kind: .app,
            token: cask.token,
            fullToken: cask.fullToken ?? cask.token,
            name: cask.name?.first ?? cask.token,
            desc: blank(cask.desc),
            homepage: cask.homepage,
            url: cask.url,
            latestVersion: cask.version,
            installedVersion: cask.installed,
            outdated: cask.outdated ?? false,
            caveats: blank(cask.caveats)?.trimmingCharacters(in: .whitespacesAndNewlines),
            formulaDependencies: cask.dependsOn?.formula ?? [],
            appBundleName: cask.artifacts?.lazy.compactMap { $0.app?.first }.first,
            minimumMacOS: minimum.map { $0.hasSuffix(".0") ? String($0.dropLast(2)) : $0 }
        )
    }

    public init(formula: BrewFormula) {
        self.init(
            kind: .tool,
            token: formula.name,
            fullToken: formula.fullName ?? formula.name,
            name: formula.name,
            desc: formula.desc,
            homepage: formula.homepage,
            url: formula.stableURL,
            latestVersion: formula.stableVersion,
            installedVersion: formula.installedVersions.last,
            outdated: formula.outdated ?? false,
            caveats: formula.caveats?.trimmingCharacters(in: .whitespacesAndNewlines),
            formulaDependencies: formula.dependencies ?? []
        )
    }
}

/// The tap, sorted into the catalog page's sections.
public struct Catalog: Sendable {
    public let tapPath: String?
    public let updates: [CatalogItem]
    public let apps: [CatalogItem]
    public let tools: [CatalogItem]

    public var items: [CatalogItem] { apps + tools }
    public var isEmpty: Bool { apps.isEmpty && tools.isEmpty }

    public init(tapPath: String? = nil, items: [CatalogItem]) {
        let byName: (CatalogItem, CatalogItem) -> Bool = {
            $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }
        self.tapPath = tapPath
        apps = items.filter { $0.kind == .app }.sorted(by: byName)
        tools = items.filter { $0.kind == .tool }.sorted(by: byName)
        updates = (apps + tools).filter(\.isOutdated).sorted(by: byName)
    }

    public static func build(tapInfo: BrewTapInfo?, casks: [BrewCask], formulas: [BrewFormula])
        -> Catalog
    {
        Catalog(
            tapPath: tapInfo?.path,
            items: casks.map(CatalogItem.init(cask:)) + formulas.map(CatalogItem.init(formula:))
        )
    }

    public func item(id: CatalogItem.ID) -> CatalogItem? {
        items.first { $0.id == id }
    }
}
