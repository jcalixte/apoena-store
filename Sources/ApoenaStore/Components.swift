import AppKit
import StoreCore
import SwiftUI

enum Clipboard {
    static func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }
}

/// The tap's icons/<token>.png, else the installed bundle's icon, else a quiet symbol.
struct ItemIcon: View {
    @Environment(StoreModel.self) private var model
    let item: CatalogItem
    var size: CGFloat = 48

    var body: some View {
        Group {
            if let image {
                Image(nsImage: image)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fit)
            } else {
                RoundedRectangle(cornerRadius: size * 0.225, style: .continuous)
                    .fill(Theme.neutralWash)
                    .overlay(
                        Image(systemName: item.kind == .app ? "app.dashed" : "terminal")
                            .font(.system(size: size * 0.42, weight: .light))
                            .foregroundStyle(Theme.secondaryText)
                    )
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    private var image: NSImage? {
        if let tap = model.catalog.tapPath {
            let path = "\(tap)/icons/\(item.token).png"
            if let image = NSImage(contentsOfFile: path) { return image }
        }
        if let url = model.installedAppURL(item) {
            return NSWorkspace.shared.icon(forFile: url.path)
        }
        return nil
    }
}

/// Install, Update 1.1.0 → 1.2.0, Installed, or the action under way.
struct StatePill: View {
    @Environment(StoreModel.self) private var model
    let item: CatalogItem

    var body: some View {
        Group {
            if model.busyItem == item.id, let activity = model.activities[item.id] {
                HStack(spacing: 6) {
                    ProgressView().controlSize(.mini)
                    Text("\(activity.kind.verb)…")
                }
                .pill(foreground: Theme.accentText, background: Theme.accentWash)
            } else if model.isQueued(item.id) {
                Text("Waiting…").pill(
                    foreground: Theme.secondaryText, background: Theme.neutralWash)
            } else if item.isOutdated {
                Text("Update \(item.installedVersion ?? "") → \(item.latestVersion ?? "")")
                    .monospacedDigit()
                    .pill(foreground: Theme.onAccent, background: Theme.accent)
            } else if item.isInstalled {
                Text("Installed").pill(
                    foreground: Theme.secondaryText, background: Theme.neutralWash)
            } else {
                Text("Install").pill(foreground: Theme.accentText, background: Theme.accentWash)
            }
        }
        .fixedSize()
        .animation(Motion.fade(Motion.quick), value: state)
    }

    private var state: String {
        if model.busyItem == item.id { return "busy" }
        if model.isQueued(item.id) { return "queued" }
        if item.isOutdated { return "outdated" }
        return item.isInstalled ? "installed" : "available"
    }
}

extension View {
    func pill(foreground: Color, background: Color) -> some View {
        self
            .font(Theme.title(12, weight: .medium))
            .foregroundStyle(foreground)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(Capsule().fill(background))
    }
}

/// A section title in the soft style.
struct SectionTitle: View {
    let text: String

    var body: some View {
        Text(text)
            .font(Theme.title(15))
            .foregroundStyle(Theme.text)
            .accessibilityAddTraits(.isHeader)
    }
}

/// Release-note blocks, with inline Markdown rendered by AttributedString.
struct MarkdownView: View {
    let blocks: [MarkdownBlock]

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
                switch block {
                case .heading(let level, let text):
                    Text(inline(text))
                        .font(Theme.title(level == 1 ? 15 : level == 2 ? 14 : 13))
                        .foregroundStyle(Theme.text)
                        .padding(.top, 4)
                case .bullet(let text):
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text("•").foregroundStyle(Theme.secondaryText)
                        Text(inline(text)).foregroundStyle(Theme.text)
                    }
                case .paragraph(let text):
                    Text(inline(text)).foregroundStyle(Theme.secondaryText)
                }
            }
        }
        .font(.system(size: 13))
        .tint(Theme.accentText)
        .textSelection(.enabled)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func inline(_ text: String) -> AttributedString {
        (try? AttributedString(
            markdown: text,
            options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)))
            ?? AttributedString(text)
    }
}

/// A brew log in a quiet monospaced box.
struct LogView: View {
    let lines: [String]

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                Text(lines.isEmpty ? "Waiting for brew…" : lines.joined(separator: "\n"))
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(Theme.secondaryText)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(10)
                    .id("end")
            }
            .frame(maxHeight: 220)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.neutralWash)
            )
            .onChange(of: lines.count) { proxy.scrollTo("end", anchor: .bottom) }
        }
    }
}
