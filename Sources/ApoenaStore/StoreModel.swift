import AppKit
import Observation
import StoreCore

/// What the window shows, and every brew action the store runs.
@MainActor
@Observable
final class StoreModel {
    static let tap = "jcalixte/tap"
    static let ownBundleID = "dev.apoena.store"

    enum Phase {
        case starting
        case noBrew
        case failed(message: String, log: String)
        case ready
    }

    enum ActionKind: String {
        case install, upgrade, uninstall

        var verb: String {
            switch self {
            case .install: "Installing"
            case .upgrade: "Updating"
            case .uninstall: "Uninstalling"
            }
        }
    }

    struct Activity {
        let itemID: CatalogItem.ID
        let kind: ActionKind
        let command: String
        var log: [String] = []
        var finished = false
        var succeeded = false
    }

    private(set) var phase: Phase = .starting
    private(set) var catalog = Catalog(items: [])
    private(set) var isChecking = false
    private(set) var lastChecked: Date?
    private(set) var checkProblem: String?
    /// The running or last action per item, so its page can show the log after it ends.
    private(set) var activities: [CatalogItem.ID: Activity] = [:]
    private(set) var busyItem: CatalogItem.ID?
    private(set) var queued: [CatalogItem.ID] = []
    private(set) var needsSelfRelaunch = false

    private var runner: BrewRunner?

    var isBusy: Bool { busyItem != nil || !queued.isEmpty }

    // MARK: Loading

    func start() {
        Task { await load(update: true) }
    }

    func refresh() {
        guard !isChecking else { return }
        Task {
            await GitHubReleases.shared.forget()
            await load(update: true)
        }
    }

    /// Reads the local tap at once, then `brew update` and reads it again.
    private func load(update: Bool) async {
        guard let brew = BrewLocator.locate() else {
            runner = nil
            phase = .noBrew
            return
        }
        if runner?.brew != brew { runner = BrewRunner(brew: brew) }
        guard let runner else { return }

        isChecking = true
        defer { isChecking = false }

        if case .ready = phase {
        } else {
            phase = .starting
        }

        do {
            try await readCatalog(runner)
            phase = .ready
        } catch let failure as LoadFailure {
            phase = .failed(message: failure.message, log: failure.log)
            return
        } catch {
            phase = .failed(message: error.localizedDescription, log: "")
            return
        }

        guard update else { return }
        let updated = await runner.run(["update", "--quiet"])
        checkProblem =
            updated.succeeded
            ? nil : "Could not reach the tap, so this is what was known before."
        if updated.succeeded { try? await readCatalog(runner) }
        lastChecked = Date()
    }

    private struct LoadFailure: Error {
        let message: String
        let log: String
    }

    private func readCatalog(_ runner: BrewRunner) async throws {
        var tapInfo = try await self.tapInfo(runner)
        if tapInfo?.installed != true {
            let tapped = await runner.run(["tap", Self.tap])
            guard tapped.succeeded else {
                throw LoadFailure(
                    message: "Could not add the \(Self.tap) tap.", log: tapped.log)
            }
            tapInfo = try await self.tapInfo(runner)
        }

        var casks: [BrewCask] = []
        var formulas: [BrewFormula] = []
        if let tokens = tapInfo?.caskTokens, !tokens.isEmpty {
            casks = try await info(runner, ["--cask"] + tokens).casks
        }
        if let names = tapInfo?.formulaNames, !names.isEmpty {
            formulas = try await info(runner, ["--formula"] + names).formulae
        }
        catalog = Catalog.build(tapInfo: tapInfo, casks: casks, formulas: formulas)
    }

    private func tapInfo(_ runner: BrewRunner) async throws -> BrewTapInfo? {
        let result = await runner.run(["tap-info", "--json", Self.tap])
        guard result.succeeded else {
            throw LoadFailure(message: "brew could not describe the tap.", log: result.log)
        }
        do {
            return try BrewTapInfo.decode(result.stdout)
        } catch {
            throw LoadFailure(
                message: "brew described the tap in a shape this version cannot read.",
                log: "\(error)")
        }
    }

    private func info(_ runner: BrewRunner, _ arguments: [String]) async throws -> BrewInfo {
        let result = await runner.run(["info", "--json=v2"] + arguments)
        guard result.succeeded else {
            throw LoadFailure(message: "brew could not read the tap's items.", log: result.log)
        }
        do {
            return try BrewInfo.decode(result.stdout)
        } catch {
            throw LoadFailure(
                message: "brew described the tap's items in a shape this version cannot read.",
                log: "\(error)")
        }
    }

    // MARK: Actions

    static func arguments(_ kind: ActionKind, _ item: CatalogItem) -> [String] {
        let type = item.kind == .app ? "--cask" : "--formula"
        return [kind.rawValue, type, item.fullToken]
    }

    func install(_ item: CatalogItem) { enqueue(.install, item) }
    func upgrade(_ item: CatalogItem) { enqueue(.upgrade, item) }
    func uninstall(_ item: CatalogItem) { enqueue(.uninstall, item) }

    func updateAll() {
        for item in catalog.updates { enqueue(.upgrade, item) }
    }

    func isQueued(_ id: CatalogItem.ID) -> Bool { queued.contains(id) }

    private var pending: [(ActionKind, CatalogItem)] = []

    private func enqueue(_ kind: ActionKind, _ item: CatalogItem) {
        guard busyItem != item.id, !queued.contains(item.id) else { return }
        pending.append((kind, item))
        queued.append(item.id)
        if busyItem == nil { Task { await drain() } }
    }

    private func drain() async {
        while !pending.isEmpty {
            let (kind, item) = pending.removeFirst()
            queued.removeAll { $0 == item.id }
            await perform(kind, item)
        }
    }

    private func perform(_ kind: ActionKind, _ item: CatalogItem) async {
        guard let runner else { return }
        let arguments = Self.arguments(kind, item)
        busyItem = item.id
        activities[item.id] = Activity(
            itemID: item.id, kind: kind, command: BrewRunner.commandLine(arguments))

        let bundleID = kind == .upgrade ? installedBundleID(item) : nil
        let isSelf = bundleID == Self.ownBundleID
        let wasRunning =
            bundleID.map {
                !NSRunningApplication.runningApplications(withBundleIdentifier: $0).isEmpty
            }
            ?? false

        let id = item.id
        let result = await runner.run(arguments) { line in
            Task { @MainActor in self.activities[id]?.log.append(line) }
        }
        // Lines still in flight reach the log before it is marked finished.
        await Task.yield()
        activities[id]?.finished = true
        activities[id]?.succeeded = result.succeeded
        busyItem = nil

        if result.succeeded, kind == .upgrade, let bundleID, wasRunning {
            if isSelf {
                needsSelfRelaunch = true
            } else {
                await relaunchIfQuit(bundleID: bundleID, item: item)
            }
        }
        try? await readCatalog(runner)
    }

    /// The bundle id of the item's installed app, read from the bundle's Info.plist.
    func installedBundleID(_ item: CatalogItem) -> String? {
        guard let url = installedAppURL(item) else { return nil }
        return Bundle(url: url)?.bundleIdentifier
    }

    func installedAppURL(_ item: CatalogItem) -> URL? {
        guard item.isInstalled, let name = item.appBundleName else { return nil }
        let candidates = [
            URL(fileURLWithPath: "/Applications").appendingPathComponent(name),
            FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent("Applications").appendingPathComponent(name),
        ]
        return candidates.first { FileManager.default.fileExists(atPath: $0.path) }
    }

    /// Cran's and Starkit's casks quit the app on upgrade; reopen it so it keeps doing its job.
    private func relaunchIfQuit(bundleID: String, item: CatalogItem) async {
        try? await Task.sleep(for: .milliseconds(500))
        guard NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).isEmpty,
            let url = installedAppURL(item)
                ?? NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID)
        else { return }
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = false
        _ = try? await NSWorkspace.shared.openApplication(at: url, configuration: configuration)
        activities[item.id]?.log.append("Reopened \(item.name).")
    }

    func open(_ item: CatalogItem) {
        guard let url = installedAppURL(item) else { return }
        NSWorkspace.shared.openApplication(at: url, configuration: .init())
    }

    /// brew has replaced the running bundle; a detached shell reopens it once this process is
    /// gone.
    func relaunchSelf() {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments = ["-c", "sleep 1; open -b \(Self.ownBundleID)"]
        try? process.run()
        NSApp.terminate(nil)
    }

    func recheckBrew() {
        Task { await load(update: false) }
    }
}
