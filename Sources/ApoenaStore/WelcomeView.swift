import AppKit
import SwiftUI

/// No brew found: what Homebrew is, the official install command, and a way back in once it is
/// installed. The installer needs sudo and a terminal, so the store never runs it.
struct WelcomeView: View {
    @Environment(StoreModel.self) private var model
    @State private var copied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Image(systemName: "shippingbox")
                .font(.system(size: 34, weight: .light))
                .foregroundStyle(Theme.accentText)

            VStack(alignment: .leading, spacing: 6) {
                Text("Apoena Store needs Homebrew")
                    .font(Theme.title(22))
                    .foregroundStyle(Theme.text)
                Text(
                    "Homebrew is the free package manager for the Mac that installs, updates and removes everything this store lists."
                )
                .font(.system(size: 14))
                .foregroundStyle(Theme.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Paste this in Terminal, then follow what it says:")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.text)
                Text(BrewLocator.installCommand)
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(Theme.text)
                    .textSelection(.enabled)
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(Theme.neutralWash))
            }

            HStack(spacing: 10) {
                Button(copied ? "Copied" : "Copy") {
                    Clipboard.copy(BrewLocator.installCommand)
                    copied = true
                }
                .buttonStyle(AccentButtonStyle())
                Button("Open Terminal") {
                    NSWorkspace.shared.open(
                        URL(fileURLWithPath: "/System/Applications/Utilities/Terminal.app"))
                }
                .buttonStyle(SoftButtonStyle())
                Spacer()
                Button("Check again") { model.recheckBrew() }
                    .buttonStyle(SoftButtonStyle())
            }

            Link(
                "What is Homebrew? brew.sh",
                destination: URL(string: "https://brew.sh")!
            )
            .font(.system(size: 12))
            .foregroundStyle(Theme.accentText)
        }
        .frame(maxWidth: 560)
        .card(padding: 28)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.background)
    }
}
