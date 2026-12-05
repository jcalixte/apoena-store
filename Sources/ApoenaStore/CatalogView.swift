import StoreCore
import SwiftUI

struct CatalogView: View {
    @Environment(StoreModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let columns = [GridItem(.adaptive(minimum: 300), spacing: 16)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                if let problem = model.checkProblem {
                    Label(problem, systemImage: "wifi.slash")
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.secondaryText)
                }

                if model.catalog.isEmpty {
                    EmptyCatalog()
                } else {
                    if !model.catalog.updates.isEmpty {
                        section("Updates", items: model.catalog.updates) {
                            Button("Update all") { model.updateAll() }
                                .buttonStyle(AccentButtonStyle())
                                .disabled(model.isBusy)
                        }
                        .transition(.opacity)
                    }
                    if !model.catalog.apps.isEmpty {
                        section("Apps", items: model.catalog.apps) { EmptyView() }
                    }
                    if !model.catalog.tools.isEmpty {
                        section("Tools", items: model.catalog.tools) { EmptyView() }
                    }
                }
            }
            .padding(24)
            .frame(maxWidth: 1000)
            .frame(maxWidth: .infinity)
            .animation(
                Motion.animation(reduced: reduceMotion), value: model.catalog.updates.map(\.id))
        }
    }

    private func section(
        _ title: String, items: [CatalogItem], @ViewBuilder trailing: () -> some View
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                SectionTitle(text: title)
                Spacer()
                trailing()
            }
            LazyVGrid(columns: columns, alignment: .leading, spacing: 16) {
                ForEach(items) { item in
                    NavigationLink(value: item.id) {
                        ItemCard(item: item)
                    }
                    .buttonStyle(CardButtonStyle())
                }
            }
        }
    }
}

struct ItemCard: View {
    let item: CatalogItem

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            ItemIcon(item: item, size: 48)
            VStack(alignment: .leading, spacing: 4) {
                // The pill rides on the name line so the pitch below gets the card's full width.
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(item.name)
                        .font(Theme.title(15))
                        .foregroundStyle(Theme.text)
                        .lineLimit(1)
                    Spacer(minLength: 8)
                    StatePill(item: item)
                }
                Text(item.desc ?? (item.kind == .app ? "An app" : "A command-line tool"))
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.secondaryText)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
        .card(padding: 14)
        .contentShape(RoundedRectangle(cornerRadius: Theme.cardRadius))
    }
}

/// Lifts a card a little on hover and settles it on press.
struct CardButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hovering = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.99 : 1)
            .offset(y: hovering && !reduceMotion ? -1 : 0)
            .brightness(hovering ? 0.01 : 0)
            .onHover { hovering = $0 }
            .animation(Motion.animation(Motion.quick, reduced: reduceMotion), value: hovering)
            .animation(
                Motion.animation(Motion.quick, reduced: reduceMotion),
                value: configuration.isPressed)
    }
}

struct EmptyCatalog: View {
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "shippingbox")
                .font(.system(size: 32, weight: .light))
                .foregroundStyle(Theme.secondaryText)
            Text("Nothing in the tap yet")
                .font(Theme.title(16))
                .foregroundStyle(Theme.text)
            Text("Apps and tools appear here once jcalixte/tap lists them.")
                .font(.system(size: 13))
                .foregroundStyle(Theme.secondaryText)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 80)
    }
}
