import StoreCore
import SwiftUI

struct RootView: View {
    @Environment(StoreModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var path: [CatalogItem.ID] = []

    var body: some View {
        NavigationStack(path: $path) {
            content
                .navigationTitle("Apoena Store")
                .navigationDestination(for: CatalogItem.ID.self) { id in
                    DetailView(id: id)
                        .background(Theme.background)
                }
        }
        .background(Theme.background)
        .toolbarBackground(Theme.background, for: .windowToolbar)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                if model.needsSelfRelaunch {
                    Button("Relaunch to finish") { model.relaunchSelf() }
                        .buttonStyle(AccentButtonStyle())
                }
                CheckStatus()
                Button {
                    model.refresh()
                } label: {
                    Label("Check again", systemImage: "arrow.clockwise")
                }
                .keyboardShortcut("r", modifiers: .command)
                .disabled(model.isChecking || isNoBrew)
                .help("Check the tap for new versions (⌘R)")
            }
        }
        .frame(minWidth: 720, minHeight: 520)
        .tint(Theme.accent)
        .animation(Motion.animation(reduced: reduceMotion), value: phaseKey)
    }

    @ViewBuilder private var content: some View {
        switch model.phase {
        case .starting:
            LoadingView()
        case .noBrew:
            WelcomeView()
        case .failed(let message, let log):
            FailedView(message: message, log: log)
        case .ready:
            CatalogView()
        }
    }

    private var isNoBrew: Bool {
        if case .noBrew = model.phase { return true }
        return false
    }

    private var phaseKey: String {
        switch model.phase {
        case .starting: "starting"
        case .noBrew: "noBrew"
        case .failed: "failed"
        case .ready: "ready"
        }
    }
}

/// "Checked just now" or "Checking…", quietly, next to the refresh button.
private struct CheckStatus: View {
    @Environment(StoreModel.self) private var model

    var body: some View {
        Group {
            if model.isChecking {
                HStack(spacing: 6) {
                    ProgressView().controlSize(.mini)
                    Text("Checking…")
                }
            } else if let checked = model.lastChecked {
                TimelineView(.periodic(from: .now, by: 30)) { context in
                    Text("Checked \(relative(checked, now: context.date))")
                }
            }
        }
        .font(.system(size: 12))
        .foregroundStyle(Theme.secondaryText)
        .fixedSize()
    }

    private func relative(_ date: Date, now: Date) -> String {
        let seconds = now.timeIntervalSince(date)
        if seconds < 60 { return "just now" }
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .full
        return formatter.localizedString(for: date, relativeTo: now)
    }
}

private struct LoadingView: View {
    var body: some View {
        VStack(spacing: 12) {
            ProgressView().controlSize(.small)
            Text("Reading the tap…")
                .font(.system(size: 13))
                .foregroundStyle(Theme.secondaryText)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.background)
    }
}

private struct FailedView: View {
    @Environment(StoreModel.self) private var model
    let message: String
    let log: String

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("The catalog could not be read")
                .font(Theme.title(20))
                .foregroundStyle(Theme.text)
            Text(message)
                .font(.system(size: 13))
                .foregroundStyle(Theme.secondaryText)
            if !log.isEmpty {
                LogView(lines: log.components(separatedBy: "\n"))
            }
            HStack {
                Button("Try again") { model.refresh() }
                    .buttonStyle(AccentButtonStyle())
                if !log.isEmpty {
                    Button("Copy log") { Clipboard.copy(log) }
                        .buttonStyle(SoftButtonStyle())
                }
            }
        }
        .frame(maxWidth: 560)
        .card(padding: 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.background)
    }
}
