import AppKit
import StoreCore
import SwiftUI

struct DetailView: View {
    @Environment(StoreModel.self) private var model
    let id: CatalogItem.ID

    var body: some View {
        if let item = model.catalog.item(id: id) {
            DetailPage(item: item)
        } else {
            VStack(spacing: 8) {
                Text("No longer in the tap")
                    .font(Theme.title(16))
                    .foregroundStyle(Theme.text)
                Text("It was removed from jcalixte/tap since the catalog was read.")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.secondaryText)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

private struct DetailPage: View {
    @Environment(StoreModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let item: CatalogItem

    @State private var confirmingInstall = false
    @State private var confirmingUninstall = false
    @State private var showLog = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                hero
                if let activity = model.activities[item.id] {
                    activitySection(activity)
                }
                if item.isOutdated {
                    WhatsNew(item: item)
                }
                if let caveats = item.caveats {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionTitle(text: item.isInstalled ? "Setup notes" : "Before you install")
                        Text(caveats)
                            .font(.system(size: 13))
                            .foregroundStyle(Theme.text)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .card()
                }
                needs
            }
            .padding(24)
            .frame(maxWidth: 760)
            .frame(maxWidth: .infinity)
            .animation(Motion.layout(reduced: reduceMotion), value: layoutKey)
        }
        .navigationTitle(item.name)
        .sheet(isPresented: $confirmingInstall) {
            CaveatsSheet(item: item) {
                confirmingInstall = false
                model.install(item)
                showLog = true
            } cancel: {
                confirmingInstall = false
            }
        }
        .confirmationDialog(
            "Uninstall \(item.name)?", isPresented: $confirmingUninstall
        ) {
            Button("Uninstall", role: .destructive) {
                model.uninstall(item)
                showLog = true
            }
        } message: {
            Text("brew removes it; its settings stay until you reinstall or zap it.")
        }
    }

    /// What opens or closes a gap on the page: the activity card, What's new, the primary action.
    private var layoutKey: [Bool] {
        [model.activities[item.id] != nil, item.isOutdated, item.isInstalled]
    }

    // MARK: Hero

    private var hero: some View {
        HStack(alignment: .top, spacing: 20) {
            ItemIcon(item: item, size: 96)
            VStack(alignment: .leading, spacing: 6) {
                Text(item.name)
                    .font(Theme.title(26))
                    .foregroundStyle(Theme.text)
                if let desc = item.desc {
                    Text(desc)
                        .font(.system(size: 14))
                        .foregroundStyle(Theme.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text(versionLine)
                    .font(.system(size: 12))
                    .monospacedDigit()
                    .foregroundStyle(Theme.secondaryText)
                    .padding(.top, 2)
                HStack(spacing: 10) {
                    primaryButton
                    moreMenu
                }
                .padding(.top, 10)
                .disabled(model.busyItem == item.id || model.isQueued(item.id))
            }
            Spacer(minLength: 0)
        }
        .card(padding: 20)
    }

    private var versionLine: String {
        let latest = item.latestVersion ?? "unknown"
        switch (item.installedVersion, item.isOutdated) {
        case (let installed?, true): return "\(installed) installed, \(latest) available"
        case (let installed?, false): return "\(installed) installed"
        default: return "Version \(latest)"
        }
    }

    @ViewBuilder private var primaryButton: some View {
        if model.needsSelfRelaunch, item.token == "apoena-store" {
            Button("Relaunch to finish") { model.relaunchSelf() }
                .buttonStyle(AccentButtonStyle())
        } else if item.isOutdated {
            Button("Update to \(item.latestVersion ?? "latest")") {
                model.upgrade(item)
                showLog = true
            }
            .buttonStyle(AccentButtonStyle())
        } else if !item.isInstalled {
            Button("Install") {
                if item.caveats == nil {
                    model.install(item)
                    showLog = true
                } else {
                    confirmingInstall = true
                }
            }
            .buttonStyle(AccentButtonStyle())
        } else if item.kind == .app {
            Button("Open") { model.open(item) }
                .buttonStyle(AccentButtonStyle())
                .disabled(model.installedAppURL(item) == nil)
        } else {
            Button("Copy command") { Clipboard.copy(item.token) }
                .buttonStyle(AccentButtonStyle())
                .help("Copies “\(item.token)” to paste in Terminal")
        }
    }

    private var moreMenu: some View {
        Menu {
            if let repo = item.gitHubRepo {
                Button("View on GitHub") { NSWorkspace.shared.open(repo.webURL) }
            } else if let homepage = item.homepage.flatMap(URL.init(string:)) {
                Button("Open homepage") { NSWorkspace.shared.open(homepage) }
            }
            Button("Copy install command") {
                Clipboard.copy(
                    BrewRunner.commandLine(StoreModel.arguments(.install, item)))
            }
            if item.isInstalled {
                Divider()
                Button("Uninstall…", role: .destructive) { confirmingUninstall = true }
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.accentText)
                .frame(width: 30, height: 28)
                .background(Capsule().fill(Theme.accentWash))
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
        .accessibilityLabel("More")
    }

    // MARK: Activity

    @ViewBuilder
    private func activitySection(_ activity: StoreModel.Activity) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                if !activity.finished {
                    ProgressView().controlSize(.small)
                    Text("\(activity.kind.verb) \(item.name)…")
                } else if activity.succeeded {
                    Image(systemName: "checkmark.circle")
                        .foregroundStyle(Theme.accentText)
                    Text(doneMessage(activity.kind))
                } else {
                    Image(systemName: "exclamationmark.circle")
                        .foregroundStyle(Theme.accentText)
                    Text("brew stopped before finishing.")
                }
                Spacer()
                if activity.finished, !activity.succeeded {
                    Button("Copy command") { Clipboard.copy(activity.command) }
                        .buttonStyle(SoftButtonStyle())
                        .help("Run it in Terminal, where brew can ask for a password")
                }
            }
            .font(Theme.title(13, weight: .medium))
            .foregroundStyle(Theme.text)

            if model.needsSelfRelaunch, item.token == "apoena-store", activity.succeeded {
                Text("The new version is in place. Relaunch to start using it.")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.secondaryText)
            }

            DisclosureGroup(isExpanded: logExpanded(activity)) {
                LogView(lines: activity.log).padding(.top, 6)
            } label: {
                Text("brew log")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.secondaryText)
            }
        }
        .card()
        .transition(.opacity)
        .animation(Motion.fade(), value: activity.finished)
    }

    private func logExpanded(_ activity: StoreModel.Activity) -> Binding<Bool> {
        Binding(
            get: { showLog || (activity.finished && !activity.succeeded) },
            set: { showLog = $0 })
    }

    private func doneMessage(_ kind: StoreModel.ActionKind) -> String {
        switch kind {
        case .install: "\(item.name) is installed."
        case .upgrade: "\(item.name) is up to date."
        case .uninstall: "\(item.name) is uninstalled."
        }
    }

    // MARK: Needs

    @ViewBuilder private var needs: some View {
        if !item.formulaDependencies.isEmpty || item.minimumMacOSName != nil {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(text: "Needs")
                if let macOS = item.minimumMacOSName {
                    needRow(symbol: "desktopcomputer", text: "\(macOS) or later")
                }
                ForEach(item.formulaDependencies, id: \.self) { dependency in
                    needRow(symbol: "shippingbox", text: dependency)
                }
                if !item.formulaDependencies.isEmpty {
                    Text("brew installs these along with it.")
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.secondaryText)
                        .padding(.top, 2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .card()
        }
    }

    private func needRow(symbol: String, text: String) -> some View {
        Label {
            Text(text).foregroundStyle(Theme.text)
        } icon: {
            Image(systemName: symbol)
                .foregroundStyle(Theme.secondaryText)
                .frame(width: 20)
        }
        .font(.system(size: 13))
    }
}

/// "What's new since 1.1.0": every release between the installed and the latest version.
private struct WhatsNew: View {
    let item: CatalogItem

    @State private var outcome: GitHubReleases.Outcome?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionTitle(text: "What’s new since \(item.installedVersion ?? "")")
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
        .task(id: "\(item.id) \(item.installedVersion ?? "") \(item.latestVersion ?? "")") {
            guard let repo = item.gitHubRepo else {
                outcome = .unavailable("This item does not live on GitHub.")
                return
            }
            outcome = await GitHubReleases.shared.releases(of: repo)
        }
    }

    @ViewBuilder private var content: some View {
        switch outcome {
        case nil:
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text("Reading the release notes…")
            }
            .font(.system(size: 13))
            .foregroundStyle(Theme.secondaryText)
        case .nonePublished:
            quiet("No release notes published.")
        case .unavailable(let reason):
            quiet(reason)
        case .releases(let releases, let fromCache):
            let notes = range(releases)
            if notes.isEmpty {
                quiet("No release notes published for these versions.")
            } else {
                ForEach(Array(notes.enumerated()), id: \.element.tagName) { index, release in
                    if index > 0 { Hairline() }
                    releaseBlock(release)
                }
                if fromCache {
                    quiet("Offline: showing the notes saved last time.")
                }
            }
        }
    }

    private func range(_ releases: [Release]) -> [Release] {
        guard let installed = item.installedVersion.flatMap(Version.init),
            let latest = item.latestVersion.flatMap(Version.init)
        else { return [] }
        return notesBetween(installed: installed, latest: latest, releases: releases)
    }

    private func releaseBlock(_ release: Release) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(release.version?.description ?? release.tagName)
                    .font(Theme.title(14))
                    .foregroundStyle(Theme.accentText)
                if let date = release.publishedAt {
                    Text(date.formatted(date: .abbreviated, time: .omitted))
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.secondaryText)
                }
            }
            if let body = release.body, !body.isEmpty {
                MarkdownView(blocks: parse(markdown: body))
            } else {
                quiet("No notes for this version.")
            }
        }
    }

    private func quiet(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 13))
            .foregroundStyle(Theme.secondaryText)
    }
}

/// Install pressed on an item with caveats: they are read before brew runs, not after.
private struct CaveatsSheet: View {
    let item: CatalogItem
    let confirm: () -> Void
    let cancel: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 14) {
                ItemIcon(item: item, size: 44)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Before you install \(item.name)")
                        .font(Theme.title(17))
                        .foregroundStyle(Theme.text)
                    Text("What it will ask of you afterwards.")
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.secondaryText)
                }
            }
            ScrollView {
                Text(item.caveats ?? "")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.text)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxHeight: 260)
            HStack {
                Spacer()
                Button("Cancel", action: cancel)
                    .buttonStyle(SoftButtonStyle())
                    .keyboardShortcut(.cancelAction)
                Button("Install", action: confirm)
                    .buttonStyle(AccentButtonStyle())
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 480)
        .background(Theme.background)
    }
}
