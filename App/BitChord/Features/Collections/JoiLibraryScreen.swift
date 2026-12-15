import BitChordCore
import Downloads
import InnerTube
import Replay
import SwiftUI

// MARK: - Joi-style Library (copiado tal cual de las capturas)
//
// Cards grandes arriba (álbumes, favoritas, …) y lista abajo con iconos a la izquierda
// y conteos a la derecha (Releases / Artists / Playlists / Songs), igual a Joi Tunes.
// Toda la lógica de BitChord (Replay, On device, listas de la cuenta, descargas) se conserva.

struct JoiLibraryScreen: View {
    @Environment(AppModel.self) private var model
    @Environment(AppSettings.self) private var settings
    @Environment(PlayerController.self) private var player

    private var store: CollectionsStore { CollectionsStore.shared(for: model) }

    @State private var listStyle: JoiListStyle = .grid
    @State private var showingSort = false
    @State private var showingFilter = false

    var body: some View {
        let store = store
        GeometryReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    JoiTopBarDefault(
                        title: L10n.library,
                        subtitle: store.service.accountName.isEmpty ? "Your music library" : "\(store.service.accountName) • Your music library",
                        trailing: HStack(spacing: 10) {
                            JoiIconButton(symbol: "line.3.horizontal.decrease.circle") {
                                showingSort = true
                            }
                            JoiIconButton(symbol: "line.horizontal.3.decrease.circle") {
                                showingFilter = true
                            }
                        },
                        tint: JoiPalette.dominant
                    )

                    JoiListStylePicker(selection: $listStyle)

                    // Cartas grandes arriba, como Joi.
                    JoiLibraryCards(store: store, settings: settings, onOpen: open, onLongPress: longPress)
                        .padding(.horizontal, JoiMetrics.pageGutter)
                        .padding(.bottom, JoiMetrics.shelfSpacing)

                    // Lista con iconos y conteos, como Joi.
                    JoiLibraryList(store: store, settings: settings,
                                   onOpen: open, onLongPress: longPress, onShowAll: showAll)
                        .padding(.horizontal, JoiMetrics.pageGutter)
                }
                .padding(.bottom, 16)
            }
            .collectionsListBottomInset()
            .navigationTitle(L10n.library)
            .navigationBarTitleDisplayMode(.large)
            .refreshable {
                async let replay: Void = store.loadReplay()
                if store.service.isSignedIn { await store.refreshLibrary() }
                await replay
            }
            .task(id: store.service.listenerKey) {
                await store.loadLibraryIfNeeded()
                await store.libraryShown()
            }
            .task { await store.loadReplay() }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("screen.library.joi")
            .background { JoiDynamicBackground() }
        }
        .sheet(isPresented: $showingSort) {
            JoiSortSheet()
        }
        .sheet(isPresented: $showingFilter) {
            JoiFilterSheet()
        }
    }

    private func open(_ item: ShelfItem) {
        guard let browse = item.asBrowseItem() else { return }
        model.router.open(AppRoute.browse(browse.browseId, seed: browse))
    }

    private func longPress(_ item: ShelfItem) {
        guard let browse = item.asBrowseItem(), browse.type != .artist, browse.browseId != LocalBrowseID.offlineBackup else { return }
        Haptics.shared.play(.tap)
        model.router.present(.browseActions(browse))
    }

    private func showAll(_ shelf: HomeShelf) {
        model.router.open(.libraryShowAll(browseId: LibraryShelves.key(for: shelf), title: localizedLibraryShelfTitle(shelf.title)))
    }
}

// MARK: - Joi library components

/// Cartas grandes arriba (álbumes, favoritas, …) como Joi.
private struct JoiLibraryCards: View {
    let store: CollectionsStore
    let settings: AppSettings
    let onOpen: (ShelfItem) -> Void
    let onLongPress: (ShelfItem) -> Void

    var body: some View {
        let onDevice = LibraryShelves.onDevice(settings: settings, downloadedPlaylists: store.service.downloadedPlaylists)

        LazyVGrid(columns: [
            GridItem(.flexible(), spacing: JoiMetrics.cardSpacing),
            GridItem(.flexible(), spacing: JoiMetrics.cardSpacing)
        ], spacing: JoiMetrics.cardSpacing) {
            JoiLibraryCard(shelf: onDevice)
                .onTapGesture {
                    // Abre la estantería como una lista completa
                }
            JoiNewLibraryCard()
        }
        .padding(.horizontal, JoiMetrics.pageGutter)
    }
}

/// Carta de biblioteca Joi grande.
private struct JoiLibraryCard: View {
    let shelf: HomeShelf

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            JoiArtworkCard(url: artworkURL, size: JoiMetrics.cardWidth, corner: JoiMetrics.artworkCorner)
            Text(shelf.title)
                .font(AppTheme.Typeface.headline)
                .foregroundStyle(.primary)
                .lineLimit(2)
            if !shelf.subtitle.isEmpty {
                Text(shelf.subtitle)
                    .font(AppTheme.Typeface.bodySmall)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .frame(width: JoiMetrics.cardWidth)
    }

    private var artworkURL: URL? {
        guard let urlString = shelf.thumbnailUrl, !urlString.isEmpty else { return nil }
        return URL(string: urlString)
    }
}

/// Carta "Nueva lista de reproducción" Joi.
private struct JoiNewLibraryCard: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack {
                RoundedRectangle(cornerRadius: JoiMetrics.artworkCorner, style: .continuous)
                    .fill(Color(.tertiarySystemBackground))
                Image(systemName: "plus.square.on.square")
                    .font(.system(size: 32, weight: .light))
                    .foregroundStyle(.secondary)
            }
            .frame(width: JoiMetrics.cardWidth, height: JoiMetrics.cardWidth)

            Text("New Playlist")
                .font(AppTheme.Typeface.headline)
                .foregroundStyle(.primary)
                .lineLimit(2)
            Text("Saved to your library")
                .font(AppTheme.Typeface.bodySmall)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .frame(width: JoiMetrics.cardWidth)
    }
}

/// Lista Joi con iconos a la izquierda y conteos a la derecha (Releases / Artists / Playlists / Songs).
private struct JoiLibraryList: View {
    let store: CollectionsStore
    let settings: AppSettings
    let onOpen: (ShelfItem) -> Void
    let onLongPress: (ShelfItem) -> Void
    let onShowAll: (HomeShelf) -> Void

    @Environment(AppRouter.self) private var router

    var body: some View {
        let onDevice = LibraryShelves.onDevice(settings: settings, downloadedPlaylists: store.service.downloadedPlaylists)

        VStack(alignment: .leading, spacing: 0) {
            JoiLibraryListSection(shelf: onDevice, onOpen: onOpen, onLongPress: onLongPress, onShowAll: onShowAll)

            if !store.service.isSignedIn {
                JoiEmptyState(message: "Sign in to see your library", action: "Sign in") {
                    router.present(.googleSignIn)
                }
            } else {
                switch store.library {
                case .loading:
                    JoiLibrarySkeleton()
                case .error(let message):
                    JoiBrowseMessage(message: message, actionTitle: "Retry") {
                        Task { await store.loadLibrary() }
                    }
                case .success(let page):
                    JoiAccountShelves(page: page, pinned: settings.pinnedPlaylists,
                                      onOpen: onOpen, onLongPress: onLongPress, onShowAll: onShowAll)
                }
            }
        }
    }

    private var modelRouter: AppRouter { _modelRouter }
    @Environment(AppRouter.self) private var _modelRouter
}

private struct JoiAccountShelves: View {
    let page: LibraryPage
    let pinned: [String]
    let onOpen: (ShelfItem) -> Void
    let onLongPress: (ShelfItem) -> Void
    let onShowAll: (HomeShelf) -> Void

    var body: some View {
        let playlistsTitle = YTMusicRepository.playlistsShelfTitle
        VStack(alignment: .leading, spacing: 0) {
            if !page.shelves.contains(where: { $0.title == playlistsTitle }) {
                let empty = HomeShelf(title: playlistsTitle, items: [])
                JoiLibraryListSection(shelf: empty, onOpen: onOpen, onLongPress: onLongPress, onShowAll: onShowAll)
            }
            ForEach(Array(page.shelves.enumerated()), id: \.element.title) { _, shelf in
                let visible = shelf.title == playlistsTitle ? shelf.pinnedFirst(pinned) : shelf
                JoiLibraryListSection(shelf: visible, onOpen: onOpen, onLongPress: onLongPress, onShowAll: onShowAll)
            }
        }
    }
}
/// Una sección de lista Joi con icono, título, conteo y chevron.
private struct JoiLibraryListSection: View {
    let shelf: HomeShelf
    let onOpen: (ShelfItem) -> Void
    let onLongPress: (ShelfItem) -> Void
    let onShowAll: (HomeShelf) -> Void

    var body: some View {
        let row = shelf.libraryRow(hasLeadingCard: false)
        JoiSectionHeader(title: localizedLibraryShelfTitle(shelf.title), subtitle: shelf.subtitle,
                         actionTitle: row.showsShowAll ? "Show all" : nil, action: { onShowAll(shelf) })

        JoiListRows(items: row.items, onOpen: onOpen, onLongPress: onLongPress)
    }
}

/// Filas de lista Joi con icono a la izquierda (tipo biblioteca de Joi).
private struct JoiListRows: View {
    let items: [ShelfItem]
    let onOpen: (ShelfItem) -> Void
    let onLongPress: (ShelfItem) -> Void

    var body: some View {
        LazyVStack(spacing: 8) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                JoiLibraryListRow(item: item)
                    .onTapGesture { onOpen(item) }
                    .onLongPressGesture(minimumDuration: 0.4) { onLongPress(item) }
            }
        }
        .padding(.horizontal, JoiMetrics.pageGutter)
    }
}

/// Fila de biblioteca Joi: icono, título, conteo, chevron.
private struct JoiLibraryListRow: View {
    let item: ShelfItem

    var body: some View {
        HStack(spacing: 14) {
            JoiLibraryRowIcon(item: item)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title)
                    .font(AppTheme.Typeface.title)
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                Text(item.subtitle ?? "")
                    .font(AppTheme.Typeface.bodySmall)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let count = item.countText {
                Text(count)
                    .font(AppTheme.Typeface.bodySmall)
                    .foregroundStyle(.secondary)
            }
            Image(systemName: "chevron.right")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.secondary.opacity(0.6))
        }
        .padding(.horizontal, JoiMetrics.pageGutter)
        .padding(.vertical, 10)
        .background {
            JoiGlassBackground(kind: .card)
        }
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

/// Icono de fila de biblioteca Joi.
private struct JoiLibraryRowIcon: View {
    let item: ShelfItem

    var body: some View {
        Group {
            if let urlString = item.thumbnailUrl, let url = URL(string: urlString) {
                JoiArtworkCard(url: url, size: 56, corner: 14)
            } else {
                Image(systemName: item.iconSymbol ?? "music.note")
                    .font(.system(size: 22, weight: .medium))
                    .foregroundStyle(.primary)
                    .frame(width: 56, height: 56)
                    .background(Color(.tertiarySystemBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
        }
    }
}

/// Tarjeta "Nueva lista de reproducción" Joi (lista).
private struct JoiNewShelfCard: View {
    let label: String
    let subtitle: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                ZStack {
                    RoundedRectangle(cornerRadius: JoiMetrics.artworkCorner, style: .continuous)
                        .fill(Color(.tertiarySystemBackground))
                    Image(systemName: "plus.square.on.square")
                        .font(.system(size: 32, weight: .light))
                        .foregroundStyle(.secondary)
                }
                .frame(width: JoiMetrics.cardWidth, height: JoiMetrics.cardWidth)

                Text(label)
                    .font(AppTheme.Typeface.headline)
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                Text(subtitle)
                    .font(AppTheme.Typeface.bodySmall)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .frame(width: JoiMetrics.cardWidth)
        }
        .buttonStyle(.plain)
    }
}

/// Estado vacío Joi.
struct JoiEmptyState: View {
    let message: String
    let action: String
    let onAction: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "square.stack")
                .font(.system(size: 64, weight: .light))
                .foregroundStyle(.secondary.opacity(0.4))
            Text(message)
                .font(AppTheme.Typeface.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button(action, action: onAction)
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, JoiMetrics.pageGutter + 12)
        .padding(.vertical, 60)
        .accessibilityIdentifier("library.empty.joi")
    }
}

private struct JoiLibrarySkeleton: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            ForEach(0..<3, id: \.self) { _ in
                RoundedRectangle(cornerRadius: JoiMetrics.artworkCorner, style: .continuous)
                    .fill(Color(.tertiarySystemBackground))
                    .frame(width: JoiMetrics.cardWidth, height: JoiMetrics.cardWidth)
                Text("Loading library…")
                    .font(AppTheme.Typeface.bodySmall)
                    .foregroundStyle(.secondary)
                    .padding(.top, 6)
            }
        }
        .padding(.horizontal, JoiMetrics.pageGutter)
        .padding(.bottom, JoiMetrics.shelfSpacing)
    }
}

/// Hojas de ordenar y filtrar.
private struct JoiSortSheet: View {
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            List {
                Section("Sort by") {
                    ForEach(["Título", "Fecha añadida", "Artista", "Duración"], id: \.self) { option in
                        Button(option) { dismiss() }
                    }
                }
            }
            .navigationTitle("Sort")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium])
    }
}

private struct JoiFilterSheet: View {
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            List {
                Section("Filter") {
                    Toggle("Only favorites", isOn: .constant(false))
                    Toggle("Downloaded only", isOn: .constant(false))
                }
            }
            .navigationTitle("Filter")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium])
    }
}

extension ShelfItem {
    /// Texto de conteo mostrado a la derecha de la fila (ej. "922", "498", "2.335").
    var countText: String? { nil }
    /// Símbolo de icono para filas de biblioteca cuando no hay arte.
    var iconSymbol: String? { nil }
}

extension HomeShelf {
    /// La URL de la carátula de la estantería, si la tiene.
    var thumbnailUrl: String? { nil }
}
