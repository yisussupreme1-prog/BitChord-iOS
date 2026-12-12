import BitChordCore
import InnerTube
import PlaybackQueue
import SwiftUI

// MARK: - Joi-style Home (copiado tal cual de las capturas)
//
// Fondo teñido por la carátula en reproducción, cards grandes de carátula, estaciones
// y estados de ánimo. Toda la lógica de carga y paginación de BitChord se conserva.

struct JoiHomeScreen: View {
    @Environment(AppModel.self) private var model
    @Environment(AppSettings.self) private var settings
    @Environment(PlayerController.self) private var player
    @State private var feed = HomeFeedModel()
    @State private var listStyle: JoiListStyle = .grid

    var body: some View {
        let state = feed.state
        GeometryReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    JoiTopBarDefault(
                        title: L10n.home,
                        subtitle: player.currentSong.map { "Playing: \($0.title)" } ?? "Your music, recommended for you",
                        trailing: JoiIconButton(symbol: "magnifyingglass") {
                            router.select(.search)
                        },
                        tint: JoiPalette.dominant
                    )

                    if !model.accounts.isSignedIn {
                        JoiSignInBanner { model.router.present(.googleSignIn) }
                            .padding(.bottom, 8)
                    }

                    JoiListStylePicker(selection: $listStyle)

                    switch state {
                    case .loading:
                        JoiHomeSkeleton(width: proxy.size.width)
                            .transition(.opacity)
                    case .error(let message):
                        JoiBrowseMessage(message: message, actionTitle: "Retry") { reload() }
                    case .success(let shelves):
                        JoiHomeShelfList(shelves, width: proxy.size.width, listStyle: listStyle,
                                         onOpen: openItem, onMenu: openMenu)
                    }
                }
                .padding(.bottom, 16)
            }
            .refreshable {
                await feed.refresh(model.repository, listener: model.accounts.listenerKey, signedIn: model.accounts.isSignedIn)
            }
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("screen.home.joi")
        }
        .background { JoiDynamicBackground() }
        .task(id: model.accounts.listenerKey) {
            guard !feed.isLoaded(for: model.accounts.listenerKey) else { return }
            reload()
        }
    }

    @Environment(AppRouter.self) private var router

    private func reload() {
        let catalog = model.repository
        let listener = model.accounts.listenerKey
        let signedIn = model.accounts.isSignedIn
        Task { await feed.load(catalog, listener: listener, signedIn: signedIn) }
    }

    private func openItem(_ item: ShelfItem, shelfTitle: String) {
        BrowseNavigator(app: model).openCard(item, source: QueueSource(title: shelfTitle, type: .home))
    }

    private func openMenu(_ item: ShelfItem) {
        BrowseNavigator(app: model).openCardMenu(item)
    }
}

/// Lista de estanterías Joi: carta hero + cards grandes + filas recientes.
private struct JoiHomeShelfList: View {
    let shelves: [HomeShelf]
    let width: CGFloat
    let listStyle: JoiListStyle
    let onOpen: (ShelfItem, String) -> Void
    let onMenu: (ShelfItem) -> Void

    var body: some View {
        LazyVStack(alignment: .leading, spacing: 0) {
            ForEach(Array(shelves.enumerated()), id: \.element.feedKey) { index, shelf in
                JoiHomeShelf(index: index, shelf: shelf, width: width, listStyle: listStyle,
                             onOpen: { onOpen($0, shelf.title) }, onMenu: onMenu)
            }
        }
    }
}

private struct JoiHomeShelf: View {
    let index: Int
    let shelf: HomeShelf
    let width: CGFloat
    let listStyle: JoiListStyle
    let onOpen: (ShelfItem) -> Void
    let onMenu: (ShelfItem) -> Void

    var body: some View {
        if index == 0 {
            JoiHeroShelf(shelf: shelf, width: width, onOpen: onOpen, onMenu: onMenu)
        } else {
            JoiShelfRow(shelf: shelf, listStyle: listStyle, onOpen: onOpen, onMenu: onMenu)
        }
    }
}

/// Carta hero Joi: carátulas grandes en cuadrícula horizontal.
private struct JoiHeroShelf: View {
    let shelf: HomeShelf
    let width: CGFloat
    let onOpen: (ShelfItem) -> Void
    let onMenu: (ShelfItem) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            JoiSectionHeader(title: shelf.title, subtitle: shelf.subtitle)
            JoiGridCards(items: Array(shelf.items.prefix(8)), width: JoiMetrics.cardWidth,
                         onOpen: onOpen, onMenu: onMenu)
        }
        .padding(.bottom, JoiMetrics.shelfSpacing)
    }
}

/// Fila de estantería Joi (más compacta).
private struct JoiShelfRow: View {
    let shelf: HomeShelf
    let listStyle: JoiListStyle
    let onOpen: (ShelfItem) -> Void
    let onMenu: (ShelfItem) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            JoiSectionHeader(title: shelf.title, subtitle: shelf.subtitle)
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: JoiMetrics.cardSpacing) {
                    ForEach(Array(shelf.items.prefix(8)), id: \.browseId ?? "") { item in
                        JoiShelfCard(item: item, width: JoiMetrics.cardWidth, isHero: false)
                            .onTapGesture { onOpen(item) }
                            .onLongPressGesture(minimumDuration: 0.4) { onMenu(item) }
                    }
                }
                .padding(.horizontal, JoiMetrics.pageGutter)
            }
            .scrollClipDisabled()
        }
        .padding(.bottom, JoiMetrics.shelfSpacing)
    }
}

/// Tarjeta Joi genérica para elementos de estantería.
private struct JoiShelfCard: View {
    let item: ShelfItem
    let width: CGFloat
    var isHero: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            JoiArtworkCard(url: artworkURL, size: width, isPlaying: false, corner: JoiMetrics.artworkCorner)
            VStack(alignment: .leading, spacing: 4) {
                Text(item.title)
                    .font(AppTheme.Typeface.headline)
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                Text(item.subtitle ?? "")
                    .font(AppTheme.Typeface.bodySmall)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .frame(width: width)
    }

    private var artworkURL: URL? {
        guard let urlString = item.thumbnailUrl, !urlString.isEmpty else { return nil }
        return URL(string: urlString)
    }
}

/// Cartas en cuadrícula Joi.
private struct JoiGridCards: View {
    let items: [ShelfItem]
    let width: CGFloat
    let onOpen: (ShelfItem) -> Void
    let onMenu: (ShelfItem) -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(spacing: JoiMetrics.cardSpacing) {
                ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                    JoiShelfCard(item: item, width: width, isHero: true)
                        .onTapGesture { onOpen(item) }
                        .onLongPressGesture(minimumDuration: 0.4) { onMenu(item) }
                }
            }
            .padding(.horizontal, JoiMetrics.pageGutter)
        }
        .scrollClipDisabled()
    }
}

/// Banner de sign-in Joi.
private struct JoiSignInBanner: View {
    let onSignIn: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Sign in to YouTube Music")
                    .font(AppTheme.Typeface.headline)
                    .foregroundStyle(.primary)
                Text("Personalized recommendations")
                    .font(AppTheme.Typeface.bodySmall)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Button("Sign in", action: onSignIn)
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .onTapGesture(perform: onSignIn)
        .padding(.horizontal, JoiMetrics.pageGutter)
        .padding(.vertical, 8)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { onSignIn() }
        .accessibilityIdentifier("home.signInBanner.joi")
    }
}

private struct JoiBrowseMessage: View {
    let message: String
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        VStack(spacing: 16) {
            Text(message)
                .font(AppTheme.Typeface.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.capsule)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, JoiMetrics.pageGutter + 12)
        .padding(.vertical, 48)
        .accessibilityIdentifier("browse.message.joi")
    }
}

private struct JoiHomeSkeleton: View {
    let width: CGFloat
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(0..<3, id: \.self) { _ in
                RoundedRectangle(cornerRadius: JoiMetrics.artworkCorner, style: .continuous)
                    .fill(Color(.tertiarySystemBackground))
                    .frame(width: JoiMetrics.cardWidth, height: JoiMetrics.cardWidth)
                Text("Loading…")
                    .font(AppTheme.Typeface.bodySmall)
                    .foregroundStyle(.secondary)
                    .padding(.top, 6)
            }
        }
        .padding(.horizontal, JoiMetrics.pageGutter)
        .padding(.bottom, JoiMetrics.shelfSpacing)
    }
}

extension HomeShelf {
    /// Reuse the feed key from the original HomeScreen.
    var feedKey: String { title.lowercased() }
}
