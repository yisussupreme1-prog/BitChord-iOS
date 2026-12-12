import BitChordCore
import SwiftUI

// MARK: - Joi bottom navigation bar
//
// Tres pestañas igual a Joi Tunes: Inicio, Biblioteca y Configuración,
// sobre una barra translúcida tipo Liquid Glass que deja ver el arte de fondo.

/// Las tres pestañas de Joi (Inicio, Biblioteca, Configuración). Se conserva el
/// enrutamiento interno de BitChord (Home/Explore/Search se agrupan en Inicio).
enum JoiTab: Int, CaseIterable, Identifiable, Hashable, Codable {
    case home = 0
    case library = 1
    case settings = 2

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .home: return L10n.home
        case .library: return L10n.library
        case .settings: return L10n.settings
        }
    }

    var symbol: String {
        switch self {
        case .home: return "house.fill"
        case .library: return "square.stack.fill"
        case .settings: return "gearshape.fill"
        }
    }

    var symbolInactive: String {
        switch self {
        case .home: return "house"
        case .library: return "square.stack"
        case .settings: return "gearshape"
        }
    }

    var accessibilityID: String { "joiTab.\(self)" }
}

/// Barra inferior Joi: botones grandes sobre vidrio líquido, estado activo con
/// color derivado del arte (JoiPalette.dominant).
struct JoiBottomBar: View {
    @Environment(AppRouter.self) private var router
    @Environment(PlayerController.self) private var player
    @Environment(AppSettings.self) private var settings

    @State private var dragOffset: CGFloat = 0

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let buttonWidth = (width - JoiMetrics.pageGutter * 2 - 16) / 3

            HStack(spacing: 8) {
                ForEach(Array(JoiTab.allCases.enumerated()), id: \.element.id) { index, tab in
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
                    .shadow(color: Color.black.opacity(0.12), radius: 20, x: 0, y: 8)
            }
            .offset(x: dragOffset)
            .gesture(drag)
            .frame(maxWidth: JoiMetrics.floatingBarMaxWidth)
            .position(x: width / 2, y: proxy.size.height / 2)
        }
        .ignoresSafeArea(edges: .bottom)
        .safeAreaInset(edge: .bottom) {
            Color.clear.frame(height: JoiMetrics.bottomBarHeight)
        }
    }

    @ViewBuilder
    private func JoiTabButton(tab: JoiTab, width: CGFloat) -> some View {
        let current = router.selectedTab
        let isActive = joiTab(for: current) == tab
        Button {
            withAnimation(.spring(duration: 0.25)) {
                switch tab {
                case .home: router.select(.home)
                case .library: router.select(.library)
                case .settings: router.open(.settings)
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
            case .settings: router.open(.settings)
            }
        }
        Haptics.shared.play(.select)
    }

    private func joiTab(for appTab: AppTab) -> JoiTab {
        switch appTab {
        case .home, .explore, .search: return .home
        case .library: return .library
        }
    }
}

// MARK: - Tab shell adapted to Joi tabs

struct JoiTabView: View {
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
                JoiTabStack(tab: .settings, appTab: .library) {
                    JoiSettingsScreen()
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))

            JoiBottomBar()
        }
        .sheet(item: $router.sheet) { sheet in
            presented(SheetDestination(sheet: sheet))
        }
        .fullScreenCover(isPresented: router.nowPlaying.presentation) {
            presented(JoiNowPlayingScreen(), themed: false)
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

    private func presented<Content: View>(_ content: Content, themed: Bool = true) -> some View {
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
                    case .settings: router.open(.settings)
                    }
                }
                Haptics.shared.play(.select)
            }
        )
    }

    private func joiTab(for appTab: AppTab) -> JoiTab {
        switch appTab {
        case .home, .explore, .search: return .home
        case .library: return .library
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

/// Una pestaña Joi: NavigationStack con su propio historial y la barra superior Joi.
private struct JoiTabStack<Content: View>: View {
    let tab: JoiTab
    let appTab: AppTab
    let content: Content
    @Environment(AppRouter.self) private var router

    var body: some View {
        NavigationStack(path: pathBinding) {
            content
                .appTopBar(TopBarPlacement(tab: appTab, route: nil, path: router.path(for: appTab)))
                .navigationDestination(for: AppRoute.self) { route in
                    RouteDestination(route: route)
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
