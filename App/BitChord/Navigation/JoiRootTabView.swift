import BitChordCore
import SwiftUI

// MARK: - Joi root tab shell
//
// Barra inferior en píldora flotante (Liquid Glass) con 3 pestañas igual a Joi Tunes:
// Inicio, Biblioteca, Buscar. El mini player Joi flota sobre ella y el reproductor
// sube a pantalla completa desde el mini player. Toda la lógica de navegación,
// reproducción y ajustes de BitChord se conserva; solo cambia la piel.

struct JoiRootTabView: View {
    @Environment(AppRouter.self) private var router
    @Environment(PlayerController.self) private var player
    @Environment(AppModel.self) private var model
    @Environment(AppSettings.self) private var settings
    @Environment(LikeState.self) private var likeState
    @Environment(SearchHistory.self) private var searchHistory
    @Environment(\.locale) private var locale
    @Environment(\.layoutDirection) private var layoutDirection
    @State private var downloadsReady = false

    var body: some View {
        @Bindable var router = router
        ZStack {
            // Cada pestaña con su propio NavigationStack.
            TabView(selection: tabSelection) {
                JoiTabStack(tab: .home, appTab: .home) {
                    JoiHomeScreen()
                }
                JoiTabStack(tab: .library, appTab: .library) {
                    JoiLibraryScreen()
                }
                JoiTabStack(tab: .search, appTab: .search) {
                    JoiSearchScreen()
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))

            JoiBottomBar()

            if player.currentSong != nil {
                JoiMiniPlayer()
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .sheet(item: $router.sheet) { sheet in
            JoiPresented(SheetDestination(sheet: sheet))
        }
        .fullScreenCover(isPresented: router.nowPlaying.presentation) {
            JoiPresented(JoiNowPlayingScreen(), themed: false)
                .presentationBackground(.clear)
        }
        .onGeometryChange(for: CGFloat.self, of: { $0.size.height + $0.safeAreaInsets.top + $0.safeAreaInsets.bottom }) {
            router.nowPlaying.travel = $0
        }
        .onChange(of: player.currentSong == nil) { _, nothingLoaded in
            if nothingLoaded { router.nowPlaying.close() }
        }
        .environment(\.downloadsReady, downloadsReady)
        .task(id: model.accounts.listenerKey) {
            guard model.accounts.isSignedIn, model.accounts.account == nil else { return }
            await model.accounts.refreshAccount()
        }
        .task {
            try? await Task.sleep(for: .seconds(2.5))
            downloadsReady = true
        }
        #if DEBUG
        .task { openAccountDebugTarget() }
        .dockProbe()
        #endif
    }

    private func JoiPresented<Content: View>(_ content: Content, themed: Bool = true) -> some View {
        content
            .environment(model)
            .environment(router)
            .environment(player)
            .environment(settings)
            .environment(likeState)
            .environment(searchHistory)
            .environment(\.locale, locale)
            .environment(\.layoutDirection, layoutDirection)
            .preferredColorScheme(themed ? settings.themeMode.colorScheme : nil)
    }

    private var tabSelection: Binding<Int> {
        Binding(
            get: { JoiTab.allCases.firstIndex(of: joiTab(for: router.selectedTab)) ?? 0 },
            set: { index in
                let tab = JoiTab.allCases[index]
                withAnimation(.spring(duration: 0.25)) {
                    switch tab {
                    case .home: router.select(.home)
                    case .library: router.select(.library)
                    case .search: router.select(.search)
                    }
                }
                Haptics.shared.play(.select)
            }
        )
    }

    private func joiTab(for appTab: AppTab) -> JoiTab {
        switch appTab {
        case .home, .explore: return .home
        case .library: return .library
        case .search: return .search
        }
    }

    #if DEBUG
    private func openAccountDebugTarget() {
        switch AccountDebugLaunch.target {
        case .account, .listenBrainzToken, .lastfmLogin:
            router.open(.settings)
            router.open(.account)
        case .discord, .discordToken, .discordStatus, .discordLogin:
            router.open(.settings)
            router.open(.account)
            router.open(.discord)
        case .profiles: router.present(.profileSwitcher)
        case .signIn: router.present(.googleSignIn)
        case .library: router.selectedTab = .library
        case .nil: break
        }
    }
    #endif
}

/// Las 3 pestañas de Joi (Inicio, Biblioteca, Buscar).
enum JoiTab: Int, CaseIterable, Identifiable, Hashable, Codable {
    case home = 0
    case library = 1
    case search = 2

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .home: return L10n.home
        case .library: return L10n.library
        case .search: return L10n.search
        }
    }

    var symbol: String {
        switch self {
        case .home: return "house.fill"
        case .library: return "square.stack.fill"
        case .search: return "magnifyingglass"
        }
    }

    var symbolInactive: String {
        switch self {
        case .home: return "house"
        case .library: return "square.stack"
        case .search: return "magnifyingglass"
        }
    }

    var accessibilityID: String { "joiTab.\(self)" }
}

/// Barra inferior Joi: píldora flotante con 3 botones grandes sobre vidrio líquido.
struct JoiBottomBar: View {
    @Environment(AppRouter.self) private var router

    @State private var dragOffset: CGFloat = 0

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let buttonWidth = (width - JoiMetrics.pageGutter * 2 - 16) / 3

            HStack(spacing: 8) {
                ForEach(Array(JoiTab.allCases.enumerated()), id: \.element.id) { _, tab in
                    JoiTabButton(tab: tab, width: buttonWidth)
                }
            }
            .padding(.horizontal, JoiMetrics.pageGutter + 8)
            .padding(.vertical, 10)
            .background {
                Capsule(style: .continuous)
                    .fill(.bar)
                    .overlay {
                        Capsule(style: .continuous)
                            .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5)
                    }
                    .shadow(color: Color.black.opacity(0.14), radius: 24, x: 0, y: 10)
            }
            .offset(x: dragOffset)
            .gesture(drag)
            .frame(maxWidth: JoiMetrics.pillWidthMax)
            .position(x: width / 2, y: proxy.size.height / 2)
        }
        .ignoresSafeArea(edges: .bottom)
        .safeAreaInset(edge: .bottom) {
            Color.clear.frame(height: JoiMetrics.bottomBarHeight)
        }
    }

    @ViewBuilder
    private func JoiTabButton(tab: JoiTab, width: CGFloat) -> some View {
        let isActive = joiTab(for: router.selectedTab) == tab
        Button {
            withAnimation(.spring(duration: 0.25)) {
                switch tab {
                case .home: router.select(.home)
                case .library: router.select(.library)
                case .search: router.select(.search)
                }
            }
            Haptics.shared.play(.select)
        } label: {
            VStack(spacing: 4) {
                Image(systemName: isActive ? tab.symbol : tab.symbolInactive)
                    .font(.system(size: 22, weight: .semibold))
                Text(tab.title)
                    .font(.caption2.weight(.semibold))
                    .lineLimit(1)
            }
            .frame(width: width, height: 44)
            .foregroundStyle(isActive ? JoiPalette.dominant : .secondary)
            .background {
                if isActive {
                    JoiGlassBackground(kind: .card, tint: JoiPalette.dominant)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(tab.accessibilityID)
        .accessibilityAddTraits(isActive ? .isSelected : [])
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 10)
            .onChanged { value in
                dragOffset = value.translation.width
            }
            .onEnded { value in
                withAnimation(.spring(duration: 0.25)) { dragOffset = 0 }
                let dx = value.translation.width
                if dx < -80 {
                    nextTab()
                } else if dx > 80 {
                    previousTab()
                }
            }
    }

    private func nextTab() {
        let all = JoiTab.allCases
        let current = joiTab(for: router.selectedTab)
        guard let idx = all.firstIndex(of: current) else { return }
        switchTab(all[(idx + 1) % all.count])
    }

    private func previousTab() {
        let all = JoiTab.allCases
        let current = joiTab(for: router.selectedTab)
        guard let idx = all.firstIndex(of: current) else { return }
        switchTab(all[(idx - 1 + all.count) % all.count])
    }

    private func switchTab(_ tab: JoiTab) {
        withAnimation(.spring(duration: 0.25)) {
            switch tab {
            case .home: router.select(.home)
            case .library: router.select(.library)
            case .search: router.select(.search)
            }
        }
        Haptics.shared.play(.select)
    }

    private func joiTab(for appTab: AppTab) -> JoiTab {
        switch appTab {
        case .home, .explore: return .home
        case .library: return .library
        case .search: return .search
        }
    }
}

/// Una pestaña Joi: NavigationStack con su propio historial.
private struct JoiTabStack<Content: View>: View {
    let tab: JoiTab
    let appTab: AppTab
    let content: Content
    @Environment(AppRouter.self) private var router

    init(tab: JoiTab, appTab: AppTab, @ViewBuilder content: () -> Content) {
        self.tab = tab
        self.appTab = appTab
        self.content = content()
    }

    var body: some View {
        NavigationStack(path: pathBinding) {
            content
                .appTopBar(TopBarPlacement(tab: appTab, route: nil, path: router.path(for: appTab)))
                .navigationDestination(for: AppRoute.self) { route in
                    JoiRouteDestination(route: route)
                        .appTopBar(TopBarPlacement(tab: appTab, route: route, path: router.path(for: appTab)))
                }
        }
        .tabItem { Label(tab.title, systemImage: tab.symbol) }
        .tag(joiIndex(for: tab))
    }

    private var pathBinding: Binding<[AppRoute]> {
        Binding(get: { router.path(for: appTab) },
                set: { router.setPath($0, for: appTab) })
    }

    private func joiIndex(for joi: JoiTab) -> Int {
        JoiTab.allCases.firstIndex(of: joi) ?? 0
    }
}

/// Destino de ruta Joi: reusa las pantallas de BitChord (álbum, playlist, artista, …)
/// pero envuelve Ahora Playing y Ajustes en sus versiones Joi.
private struct JoiRouteDestination: View {
    let route: AppRoute

    var body: some View {
        switch route {
        case .album(let browseId, let seed), .playlist(let browseId, let seed):
            JoiAlbumPlaylistScreen(browseId: browseId, seed: seed)
        case .artist(let browseId, let seed):
            JoiArtistScreen(browseId: browseId, seed: seed)
        case .moodGenre(let moodGenre):
            JoiMoodGenreScreen(moodGenre: moodGenre)
        case .history:
            JoiHistoryScreen()
        case .offlineBackup:
            JoiOfflineBackupScreen()
        case .folder(let folder):
            JoiDownloadsScreen(folder: folder)
        case .networkLibrary(let kind):
            JoiNetworkLibraryScreen(kind: kind)
        case .settings:
            JoiSettingsScreen()
        case .equalizer:
            JoiEqualizerScreen()
        case .sources:
            JoiSourcesScreen()
        case .account:
            JoiAccountScreen()
        case .discord:
            JoiDiscordScreen()
        case .listenTogether:
            JoiListenTogetherScreen()
        case .replay:
            JoiReplayScreen()
        case .libraryShowAll(let browseId, let title):
            JoiLibraryShowAllScreen(browseId: browseId, title: title)
        }
    }
}
