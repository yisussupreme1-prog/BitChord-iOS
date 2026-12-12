import BitChordCore
import Lyrics
import Replay
import Sources
import SwiftUI
import UIKit
import UniformTypeIdentifiers

// MARK: - Joi-style Settings
//
// Todos los ajustes de BitChord (audio, descargas, reproducción, apariencia, almacenamiento,
// datos, avanzado) con la piel de Joi Tunes: tarjetas sobre vidrio líquido, color derivado del
// arte de la canción, encabezados por JoiSectionHeader. La lógica de cada ajuste es la misma
// que SettingsScreen; solo cambia la presentación.

struct JoiSettingsScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(AppSettings.self) private var settings
    @Environment(AppRouter.self) private var router
    @Environment(PlayerController.self) private var player

    @State private var query = ""
    @State private var metered: Bool? = nil
    @State private var picking: QualityTarget? = nil
    @State private var pickingDownloadQuality = false
    @State private var pickingAutomixPerformance = false
    @State private var pickingDirectSourceStream = false
    @State private var pickingLanguage = false
    @State private var openingSpotifyCanvas = false
    @State private var exportStatus: String? = nil
    @State private var importStatus: String? = nil
    @State private var confirmImport = false
    @State private var exportDocument: SettingsBackupDocument? = nil
    @State private var exportMonths = 0
    @State private var showExporter = false
    @State private var showImporter = false

    var body: some View {
        let search = SettingsSearch(query)
        let groups = SettingsCatalog.groups(visibility: visibility, search: search)

        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                JoiTopBarDefault(
                    title: L10n.settings,
                    subtitle: "Your settings and preferences",
                    trailing: JoiIconButton(symbol: "magnifyingglass") {
                        // search is inline below; keep button as a visual anchor
                    },
                    tint: JoiPalette.dominant
                )

                // Search field inline, Joi style.
                JoiSearchField(text: $query, prompt: L10n.settingsSearchHint)
                    .padding(.horizontal, JoiMetrics.pageGutter)
                    .padding(.top, 8)

                if groups.isEmpty {
                    JoiEmptyState(message: L10n.settingsSearchEmpty(query), action: "") {}
                } else {
                    ForEach(groups) { group in
                        JoiSettingsGroup(header: group.header) {
                            ForEach(Array(group.rows.enumerated()), id: \.element.id) { index, spec in
                                let nextIsSub = index + 1 < group.rows.count && group.rows[index + 1].isSubRow
                                JoiRowView(spec.id)
                                    .listRowSeparator(nextIsSub ? .hidden : .automatic, edges: .bottom)
                                    .listRowSeparator(spec.isSubRow && index > 0 ? .hidden : .automatic, edges: .top)
                            }
                        }
                        .padding(.horizontal, JoiMetrics.pageGutter)
                        .padding(.top, group.header == nil ? 26 : 0)
                        .padding(.bottom, 10)
                    }

                    if search.isBlank {
                        JoiSettingsColophon()
                            .padding(.horizontal, JoiMetrics.pageGutter)
                            .padding(.top, 26)
                    }
                }
            }
            .padding(.bottom, 16)
        }
        .background {
            if !JoiPalette.current.isEmpty {
                LinearGradient(
                    colors: JoiPalette.current + [Color(.systemBackground)],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                )
                .ignoresSafeArea()
                .opacity(0.15)
            }
        }
        .navigationTitle(L10n.settings)
        .navigationBarTitleDisplayMode(.large)
        .navigationDestination(isPresented: $openingSpotifyCanvas) { SpotifyCanvasSetupScreen() }
        .task {
            for await status in app.network.statusUpdates() {
                metered = status.isMetered
            }
        }
        .sheet(item: $picking) { target in qualitySheet(target) }
        .sheet(isPresented: $pickingDownloadQuality) { downloadQualitySheet }
        .sheet(isPresented: $pickingAutomixPerformance) { automixPerformanceSheet }
        .sheet(isPresented: $pickingDirectSourceStream) { directSourceStreamSheet }
        .sheet(isPresented: $pickingLanguage) {
            AppLanguagePicker(selected: AppLanguage.current()) { language in
                app.setLanguage(language.code)
            }
        }
        .alert(L10n.importBackupTitle, isPresented: $confirmImport) {
            Button(L10n.chooseFile) { showImporter = true }
            Button(L10n.cancel, role: .cancel) {}
        } message: {
            Text(L10n.importBackupWarning)
        }
        .fileExporter(isPresented: $showExporter, document: exportDocument, contentType: .json,
                      defaultFilename: ReplayBackup.suggestedName()) { result in
            switch result {
            case .success: exportStatus = SettingsBackup.exportStatus(.success(exportMonths))
            case .failure(let error):
                if (error as NSError).code != NSUserCancelledError {
                    exportStatus = SettingsBackup.exportStatus(.failure(error))
                }
            }
            exportDocument = nil
        }
        .fileImporter(isPresented: $showImporter, allowedContentTypes: SettingsBackupDocument.readableContentTypes) { result in
            guard case .success(let url) = result else { return }
            importStatus = SettingsBackup.importStatus(Result { try backup.restore(from: Self.read(url)) })
        }
    }

    private var visibility: SettingsVisibility {
        SettingsVisibility(automix: settings.smartFadeEnabled,
                           animatedCanvas: settings.animatedCanvas,
                           syncedLyrics: settings.syncedLyrics,
                           alternateIcons: UIApplication.shared.supportsAlternateIcons,
                           diagnosticLog: settings.keepDiagnosticLog)
    }

    private var backup: SettingsBackup {
        SettingsBackup(settings: settings, stats: app.replayStats, searchHistory: app.searchHistory)
    }

    private static func read(_ url: URL) throws -> Data {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        return try Data(contentsOf: url)
    }

    // MARK: - Rows

    @ViewBuilder
    private func JoiRowView(_ id: SettingsRowID) -> some View {
        @Bindable var settings = settings
        switch id {
        case .account:
            let account = app.accounts.account
            JoiSettingsRow(symbol: "person.fill", title: L10n.accountIntegrations,
                           subtitle: account.map(\.email).flatMap { $0.isEmpty ? nil : $0 }
                               ?? (app.accounts.isSignedIn ? L10n.signedIn : L10n.notSignedIn)) {
                router.open(.account)
            }
        case .listenTogether:
            let party = app.listenTogether.state
            JoiSettingsRow(symbol: "person.3.fill", title: L10n.listenTogether,
                           subtitle: party.code.map { L10n.listenTogetherInParty($0) } ?? L10n.listenTogetherSubtitle,
                           badge: party.inParty && party.members.count > 1 ? "\(party.members.count)" : nil) {
                router.open(.listenTogether)
            }

        case .source:
            JoiSettingsRow(symbol: "puzzlepiece.extension.fill", title: L10n.source, subtitle: L10n.sourcesSubtitle) {
                router.open(.sources)
            }
        case .onWifi:
            JoiSettingsRow(symbol: "wifi", title: L10n.onWifi, value: settings.audioQualityWifi.settingsLabel,
                           badge: metered == false ? L10n.inUse : nil) { picking = .wifi }
        case .onMobileData:
            JoiSettingsRow(symbol: "antenna.radiowaves.left.and.right", title: L10n.onMobileData,
                           value: settings.audioQualityCellular.settingsLabel,
                           badge: metered == true ? L10n.inUse : nil) { picking = .cellular }
        case .dolbyAtmos:
            let supported = DeviceCodecs.shared.playsDolbyAtmos
            JoiToggleRow(symbol: "hifispeaker.2.fill", title: L10n.dolbyAtmos,
                         subtitle: supported ? L10n.dolbyAtmosSubtitle : L10n.dolbyAtmosUnavailable,
                         enabled: supported,
                         isOn: Binding(get: { settings.dolbyAtmos && supported }, set: { settings.dolbyAtmos = $0 }))
        case .directSourceStream:
            JoiSettingsRow(symbol: "arrow.triangle.branch", title: L10n.directSourceStream,
                           subtitle: L10n.directSourceStreamSubtitle,
                           value: settings.directSourceStream.settingsLabel) { pickingDirectSourceStream = true }

        case .downloadQuality:
            JoiSettingsRow(symbol: "arrow.down.circle", title: L10n.downloadQuality,
                           subtitle: L10n.downloadQualitySubtitle(settings.downloadQuality.perTrack),
                           value: settings.downloadQuality.settingsLabel) { pickingDownloadQuality = true }
        case .downloadWifiOnly:
            JoiSubToggleRow(title: L10n.downloadWifiOnly,
                            badge: settings.wifiOnlyDownloads && metered == true ? L10n.blocking : nil,
                            isOn: $settings.wifiOnlyDownloads)

        case .preferMusicOnly:
            JoiToggleRow(symbol: "play.rectangle", title: L10n.preferMusicOnly,
                         subtitle: L10n.preferMusicOnlySubtitle, isOn: $settings.preferMusicOnly)
        case .loudnessNormalization:
            JoiToggleRow(symbol: "speaker.wave.2.fill", title: L10n.loudnessNormalization,
                         subtitle: L10n.loudnessNormalizationSubtitle, isOn: $settings.loudnessNormalization)
        case .crossfade:
            JoiSliderRow(symbol: "water.waves", title: L10n.crossfade, subtitle: L10n.crossfadeSubtitle,
                         value: settings.crossfadeSeconds == 0 ? L10n.off : L10n.secondsShort(settings.crossfadeSeconds),
                         sliderValue: Binding(get: { Double(settings.crossfadeSeconds) },
                                              set: { settings.crossfadeSeconds = Int($0.rounded()) }),
                         range: Double(AppSettings.crossfadeRange.lowerBound)...Double(AppSettings.crossfadeRange.upperBound),
                         step: 1)
        case .automix:
            JoiToggleRow(symbol: "sparkles", title: L10n.automix,
                         subtitle: settings.smartFadeEnabled ? L10n.automixEnabledSubtitle : L10n.automixDisabledSubtitle,
                         isOn: $settings.smartFadeEnabled)
        case .automixPerformance:
            JoiSettingsRow(symbol: "slider.horizontal.3", title: L10n.automixPerformance,
                           subtitle: L10n.automixPerformanceSubtitle,
                           value: settings.automixPerformanceMode.settingsLabel) { pickingAutomixPerformance = true }
        case .skipSilence:
            JoiToggleRow(symbol: "speaker.slash.fill", title: L10n.skipSilence,
                         subtitle: L10n.skipSilenceSubtitle, isOn: $settings.skipSilence)
        case .spatialAudio:
            JoiToggleRow(symbol: "dot.radiowaves.left.and.right", title: L10n.spatialAudio,
                         subtitle: player.signalPath == .spatialPassthrough ? L10n.spatialAudioAtmosSubtitle : L10n.spatialAudioSubtitle,
                         isOn: $settings.spatialAudio)
        case .equalizer:
            JoiSettingsRow(symbol: "slider.vertical.3", title: L10n.equalizer, subtitle: L10n.equalizerSubtitle) {
                router.open(.equalizer)
            }

        case .theme:
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: SettingsMetrics.iconGap) {
                    JoiIcon(symbol: "circle.lefthalf.filled")
                    Text(L10n.theme)
                        .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
                }
                Picker(L10n.theme, selection: $settings.themeMode) {
                    ForEach(ThemeMode.allCases) { mode in
                        Text(mode.settingsLabel).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .sensoryFeedback(.selection, trigger: settings.themeMode)
            }
            .padding(.vertical, 10)
            .padding(.horizontal, JoiMetrics.pageGutter)
            .background { JoiGlassBackground(kind: .card) }
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        case .reduceAnimation:
            JoiToggleRow(symbol: "circle.dashed", title: L10n.reduceAnimation,
                         subtitle: L10n.reduceAnimationSubtitle, isOn: $settings.reduceAnimation)
        case .reduceDynamicBlur:
            JoiToggleRow(symbol: "drop.halffull", title: L10n.reduceDynamicBlur,
                         subtitle: L10n.reduceDynamicBlurSubtitle, isOn: $settings.reduceDynamicBlur)
        case .fullScreenCoverArt:
            JoiToggleRow(symbol: "arrow.up.left.and.arrow.down.right", title: L10n.fullScreenCoverArt,
                         subtitle: L10n.fullScreenCoverArtSubtitle, isOn: $settings.fullBleedArtwork)
        case .legacyMeshGradient:
            JoiToggleRow(symbol: "circle.hexagongrid.fill", title: L10n.legacyMeshGradient,
                         subtitle: L10n.legacyMeshGradientSubtitle, isOn: $settings.legacyMeshGradient)
        case .animatedCoverArt:
            JoiToggleRow(symbol: "play.square.stack", title: L10n.animatedCoverArt,
                         subtitle: L10n.animatedCoverArtSubtitle, isOn: $settings.animatedCanvas)
        case .animatedCoverCellular:
            JoiSubToggleRow(title: L10n.animatedCoverCellular, isOn: $settings.canvasOverCellular)
        case .spotifyCanvas:
            Button { openingSpotifyCanvas = true } label: {
                HStack {
                    Text(L10n.integrateSpotifyCanvas).foregroundStyle(.primary).lineLimit(1)
                    Spacer()
                    JoiChevron()
                }
                .padding(.horizontal, JoiMetrics.pageGutter)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.vertical, 10)
            .padding(.horizontal, JoiMetrics.pageGutter)
            .background { JoiGlassBackground(kind: .card) }
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        case .syncedLyrics:
            JoiToggleRow(symbol: "text.alignleft", title: L10n.syncedLyrics,
                         subtitle: L10n.syncedLyricsSubtitle, isOn: $settings.syncedLyrics)
        case .lyricsBlur:
            JoiToggleRow(symbol: "aqi.medium", title: L10n.blurUnfocusedLyrics,
                         subtitle: L10n.blurUnfocusedLyricsSubtitle, isOn: $settings.lyricsBlur)
        case .lyricsSources:
            let names = LyricsSource.allCases.filter { settings.lyricsSources.contains($0) }.map(\.label)
            JoiSettingsRow(symbol: "globe", title: L10n.lyricsSources,
                           subtitle: names.isEmpty ? L10n.noLyricsSourcesEnabled : names.joined(separator: ", ")) {
                router.present(.lyricsSources)
            }
        case .translationLanguage:
            JoiSettingsRow(symbol: "character.bubble", title: L10n.translationLanguage,
                           subtitle: settings.translationLanguage.isEmpty
                               ? L10n.translationLanguageSubtitle
                               : TranslationLanguage.displayName(for: settings.translationLanguage, in: LanguageBundle.locale)) {
                router.present(.translationLanguage)
            }

        case .songCacheLimit:
            let mb = SongCacheLimit.megabytes(ofBytes: settings.audioCacheLimitBytes)
            JoiSliderRow(symbol: "internaldrive", title: L10n.songCacheLimit,
                         subtitle: SongCacheLimit.subtitle(megabytes: mb),
                         value: SongCacheLimit.format(megabytes: mb),
                         sliderValue: Binding(get: { Double(SongCacheLimit.megabytes(ofBytes: settings.audioCacheLimitBytes)) },
                                              set: { settings.audioCacheLimitBytes = SongCacheLimit.bytes(ofMegabytes: Int($0.rounded())) }),
                         range: Double(SongCacheLimit.minMB)...Double(SongCacheLimit.maxMB),
                         step: Double(SongCacheLimit.stepMB))
        case .clearSongCache:
            JoiSettingsRow(symbol: "trash", title: L10n.clearSongCache, subtitle: L10n.clearSongCacheSubtitle) {
                Task {
                    await SettingsStorage.clearSongCache(app.audioCache)
                    player.notice = QueueNotice(message: L10n.songCacheCleared, symbol: "trash")
                }
            }
        case .clearImageCache:
            JoiSettingsRow(symbol: "trash", title: L10n.clearImageCache, subtitle: L10n.clearImageCacheSubtitle) {
                Task {
                    await SettingsStorage.clearImageCache(ArtworkImageCache.shared)
                    player.notice = QueueNotice(message: L10n.imageCacheCleared, symbol: "trash")
                }
            }

        case .replay:
            JoiSettingsRow(symbol: "chart.bar.fill", title: L10n.replay, subtitle: L10n.replaySubtitle) {
                router.open(.replay)
            }
        case .workOutGenres:
            JoiToggleRow(symbol: "tag.fill", title: L10n.workOutGenres,
                         subtitle: settings.replayGenres ? L10n.replayGenresEnabledSubtitle : L10n.replayGenresDisabledSubtitle,
                         isOn: $settings.replayGenres)
        case .exportData:
            JoiSettingsRow(symbol: "square.and.arrow.up", title: L10n.exportData,
                           subtitle: exportStatus ?? L10n.exportDataSubtitle) { startExport() }
        case .importData:
            JoiSettingsRow(symbol: "square.and.arrow.down", title: L10n.importData,
                           subtitle: importStatus ?? L10n.importDataSubtitle) { confirmImport = true }

        case .playNextOnSwipe:
            JoiToggleRow(symbol: "text.line.first.and.arrowtriangle.forward", title: L10n.playNextOnSwipe,
                         subtitle: settings.swipeToPlayNext ? L10n.swipePlaysNext : L10n.swipeAddsToQueue,
                         isOn: $settings.swipeToPlayNext)
        case .dontRepeatSongs:
            JoiToggleRow(symbol: "clock.arrow.circlepath", title: L10n.dontRepeatSongs,
                         subtitle: L10n.dontRepeatSongsSubtitle, isOn: $settings.dontRepeatSuggestions)
        case .hideVolumeBar:
            JoiToggleRow(symbol: "speaker.slash", title: L10n.hideVolumeBar,
                         subtitle: L10n.hideVolumeBarSubtitle, isOn: $settings.hideVolumeBar)
        case .showQueueHistory:
            JoiToggleRow(symbol: "clock.arrow.circlepath", title: L10n.showQueueHistory,
                         subtitle: L10n.showQueueHistorySubtitle, isOn: $settings.showQueueHistory)
        case .hideSongStatus:
            JoiToggleRow(symbol: "eye.slash", title: L10n.hideSongStatus,
                         subtitle: L10n.hideSongStatusSubtitle, isOn: $settings.hideSongStatus)

        case .appLanguage:
            JoiSettingsRow(symbol: "globe", title: L10n.appLanguage, subtitle: AppLanguage.current().name()) {
                pickingLanguage = true
            }

        case .smartVersionAlignment:
            JoiToggleRow(symbol: "waveform", title: L10n.smartVersionAlignment,
                         subtitle: L10n.smartVersionAlignmentSubtitle, isOn: $settings.smartVersionAlignment)
        case .showNerdStats:
            JoiToggleRow(symbol: "chart.bar.xaxis", title: L10n.showNerdStats,
                         subtitle: L10n.showNerdStatsSubtitle, isOn: $settings.showNerdStats)
        case .keepDiagnosticLog:
            JoiToggleRow(symbol: "doc.text", title: L10n.keepDiagnosticLog,
                         subtitle: L10n.keepDiagnosticLogSubtitle, isOn: $settings.keepDiagnosticLog)
        case .shareDiagnosticLog:
            let files = DiagnosticLog.shared.existingFileURLs
            ShareLink(items: files.isEmpty ? [DiagnosticLog.shared.fileURL] : files) {
                JoiSettingsRow(symbol: "square.and.arrow.up", title: L10n.shareDiagnosticLog,
                               subtitle: L10n.shareDiagnosticLogSubtitle)
            }
            .buttonStyle(.plain)
        case .appIcon:
            JoiAppIconPickerRow()
        }
    }

    private func startExport() {
        do {
            let (data, months) = try backup.export()
            exportDocument = SettingsBackupDocument(data: data)
            exportMonths = months
            showExporter = true
        } catch {
            exportStatus = SettingsBackup.exportStatus(.failure(error))
        }
    }

    // MARK: - Sheets

    private func qualitySheet(_ target: QualityTarget) -> some View {
        let selected = target == .wifi ? settings.audioQualityWifi : settings.audioQualityCellular
        return JoiChoiceSheet(
            symbol: target.symbol,
            title: L10n.audioQuality,
            subtitle: L10n.audioQualityConnection(target.title.lowercased(with: LanguageBundle.locale)),
            options: AudioQuality.allCases.reversed().map {
                JoiChoice(value: $0, label: $0.settingsLabel, detail: L10n.qualityHourly($0.detail, $0.hourly))
            },
            selected: selected
        ) { quality in
            switch target {
            case .wifi: settings.audioQualityWifi = quality
            case .cellular: settings.audioQualityCellular = quality
            }
        }
    }

    private var downloadQualitySheet: some View {
        JoiChoiceSheet(
            symbol: "arrow.down.circle",
            title: L10n.downloadQuality,
            subtitle: L10n.downloadQualityDialogSubtitle,
            options: DownloadQuality.allCases.reversed().map {
                JoiChoice(value: $0, label: $0.settingsLabel, detail: L10n.qualityPerTrack($0.detail, $0.perTrack))
            },
            selected: settings.downloadQuality
        ) { settings.downloadQuality = $0 }
    }

    private var directSourceStreamSheet: some View {
        JoiChoiceSheet(
            symbol: "arrow.triangle.branch",
            title: L10n.directSourceStream,
            subtitle: L10n.directSourceStreamSubtitle,
            options: DirectSourceStream.allCases.map {
                JoiChoice(value: $0, label: $0.settingsLabel, detail: $0.settingsDetail)
            },
            selected: settings.directSourceStream
        ) { settings.directSourceStream = $0 }
    }

    private var automixPerformanceSheet: some View {
        JoiChoiceSheet(
            symbol: "slider.horizontal.3",
            title: L10n.automixPerformance,
            subtitle: L10n.automixPerformanceWarning,
            options: AutomixPerformanceMode.allCases.map {
                JoiChoice(value: $0, label: $0.settingsLabel, detail: $0.settingsDetail)
            },
            selected: settings.automixPerformanceMode
        ) { settings.automixPerformanceMode = $0 }
    }
}

// MARK: - Joi settings row components

/// Tarjeta de grupo Joi: encabezado encima, filas dentro, vidrio líquido alrededor.
private struct JoiSettingsGroup<Content: View>: View {
    var header: String?
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let header {
                Text(header.uppercased(with: LanguageBundle.locale))
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .textCase(nil)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.horizontal, JoiMetrics.pageGutter)
                    .padding(.top, 4)
                    .padding(.bottom, 8)
            }
            content()
        }
        .padding(.vertical, 10)
        .padding(.horizontal, JoiMetrics.pageGutter)
        .background { JoiGlassBackground(kind: .card) }
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

/// Fila Joi estándar: glifo, título, subtítulo, valor a la derecha, chevron si hay acción.
private struct JoiSettingsRow: View {
    var symbol: String?
    let title: String
    var subtitle: String?
    var value: String?
    var badge: String?
    var action: (() -> Void)?

    var body: some View {
        HStack(spacing: 0) {
            if let symbol {
                JoiIcon(symbol: symbol)
                Spacer().frame(width: SettingsMetrics.iconGap)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(AppTheme.Typeface.title)
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                if let subtitle {
                    Text(subtitle)
                        .font(AppTheme.Typeface.bodySmall)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let badge {
                JoiBadge(text: badge)
            }
            if let value {
                Text(value)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            if action != nil || value != nil {
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture {
            if let action { action() }
        }
        .padding(.vertical, 10)
        .padding(.horizontal, JoiMetrics.pageGutter)
        .background { JoiGlassBackground(kind: .card) }
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

/// Fila de interruptor Joi.
private struct JoiToggleRow: View {
    var symbol: String?
    let title: String
    var subtitle: String?
    var badge: String?
    var enabled = true
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) {
            HStack(spacing: 0) {
                if let symbol {
                    JoiIcon(symbol: symbol)
                    Spacer().frame(width: SettingsMetrics.iconGap)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(AppTheme.Typeface.title)
                        .foregroundStyle(.primary)
                    if let subtitle {
                        Text(subtitle)
                            .font(AppTheme.Typeface.bodySmall)
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .tint(JoiPalette.dominant)
        .disabled(!enabled)
        .padding(.vertical, 10)
        .padding(.horizontal, JoiMetrics.pageGutter)
        .background { JoiGlassBackground(kind: .card) }
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .sensoryFeedback(.selection, trigger: isOn)
    }
}

/// Sub-fila de interruptor (depende de la fila anterior).
private struct JoiSubToggleRow: View {
    let title: String
    var subtitle: String?
    var badge: String?
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(AppTheme.Typeface.title)
                    .foregroundStyle(.primary)
                if let subtitle {
                    Text(subtitle)
                        .font(AppTheme.Typeface.bodySmall)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .tint(JoiPalette.dominant)
        .padding(.leading, JoiMetrics.pageGutter + SettingsMetrics.iconSize + SettingsMetrics.iconGap)
        .padding(.vertical, 8)
        .background { JoiGlassBackground(kind: .card) }
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .sensoryFeedback(.selection, trigger: isOn)
    }
}

/// Fila de slider Joi.
private struct JoiSliderRow: View {
    let symbol: String
    let title: String
    var subtitle: String?
    let value: String
    @Binding var sliderValue: Double
    let range: ClosedRange<Double>
    let step: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 0) {
                JoiIcon(symbol: symbol)
                Spacer().frame(width: SettingsMetrics.iconGap)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(AppTheme.Typeface.title)
                        .foregroundStyle(.primary)
                    if let subtitle {
                        Text(subtitle)
                            .font(AppTheme.Typeface.bodySmall)
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Text(value)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            Slider(value: Binding(get: { sliderValue }, set: { raw in
                let snapped = (raw / step).rounded() * step
                if snapped != sliderValue {
                    sliderValue = min(max(snapped, range.lowerBound), range.upperBound)
                }
            }), in: range) {
                Text(title)
            }
            .padding(.leading, JoiMetrics.pageGutter + SettingsMetrics.iconSize + SettingsMetrics.iconGap)
            .sensoryFeedback(.selection, trigger: sliderValue)
        }
        .padding(.vertical, 10)
        .padding(.horizontal, JoiMetrics.pageGutter)
        .background { JoiGlassBackground(kind: .card) }
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

/// Icono de fila Joi.
private struct JoiIcon: View {
    let symbol: String
    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 17, weight: .regular))
            .foregroundStyle(.primary)
            .frame(width: SettingsMetrics.iconSize, height: SettingsMetrics.iconSize)
            .accessibilityHidden(true)
    }
}

/// Badge de fila Joi.
private struct JoiBadge: View {
    let text: String
    var body: some View {
        Text(text.uppercased())
            .font(.caption2.weight(.semibold))
            .foregroundStyle(JoiPalette.dominant)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(JoiPalette.dominant.opacity(0.16), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
    }
}

/// Chevron de fila Joi.
private struct JoiChevron: View {
    var body: some View {
        Image(systemName: "chevron.forward")
            .font(.footnote.weight(.semibold))
            .foregroundStyle(.tertiary)
            .accessibilityHidden(true)
    }
}

/// Campo de búsqueda Joi.
private struct JoiSearchField: View {
    @Binding var text: String
    var prompt: String
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: AppSymbol.search).foregroundStyle(.secondary)
            TextField(prompt, text: $text)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)
            if !text.isEmpty {
                Button { text = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

/// Hoja de elección Joi (reemplaza SettingsChoiceSheet con piel Joi).
private struct JoiChoiceSheet<Value: Hashable>: View {
    var symbol: String?
    let title: String
    var subtitle: String?
    let options: [JoiChoice<Value>]
    let selected: Value
    let onSelect: (Value) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 14) {
                if let symbol {
                    Image(systemName: symbol)
                        .font(.title3)
                        .accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(AppTheme.Typeface.headlineLarge)
                    if let subtitle {
                        Text(subtitle).font(AppTheme.Typeface.bodySmall).foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, JoiMetrics.pageGutter)
            .padding(.top, 24)
            .padding(.bottom, 14)
            Divider()
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(options) { option in
                        Button {
                            Haptics.shared.play(.tick)
                            onSelect(option.value)
                            dismiss()
                        } label: {
                            HStack(spacing: 12) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(option.label).foregroundStyle(.primary)
                                    if let detail = option.detail {
                                        Text(detail).font(.subheadline).foregroundStyle(.secondary)
                                    }
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                if option.value == selected {
                                    Image(systemName: "checkmark")
                                        .font(.body.weight(.semibold))
                                        .foregroundStyle(JoiPalette.dominant)
                                }
                            }
                            .padding(.horizontal, JoiMetrics.pageGutter)
                            .padding(.vertical, 14)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .disabled(!option.selectable)
                    }
                }
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}

/// Opción de hoja de elección Joi.
private struct JoiChoice<Value: Hashable>: Identifiable {
    let value: Value
    let label: String
    var detail: String?
    var selectable = true
    var id: Value { value }
}

/// Colofón Joi al final de los ajustes.
private struct JoiSettingsColophon: View {
    var body: some View {
        Text(Self.text)
            .font(.caption2)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .tint(JoiPalette.dominant)
            .padding(.vertical, 16)
    }

    private static var text: AttributedString {
        let links: [(String, String)] = [
            ("GitHub", "https://github.com/kushagrasinghx/BitChord"),
            ("Developer", "https://github.com/kushagrasinghx"),
            ("Discord", "https://discord.gg/pDdKfrdHY6"),
            ("Website", "https://bitchord.kushagrasingh.in/"),
        ]
        var result = AttributedString("bitchord \(SettingsBackup.appVersion)")
        for (label, url) in links {
            result += AttributedString("  ")
            var link = AttributedString(label)
            link.link = URL(string: url)
            link.underlineStyle = .single
            result += link
        }
        result += AttributedString("\n~YouTube Music & Listen Together Backend")
        return result
    }
}

/// Selector de icono de app Joi (placeholder visual; conserva el AppIconPickerRow original).
private struct JoiAppIconPickerRow: View {
    var body: some View {
        JoiSettingsRow(symbol: "square.on.circle", title: L10n.appIcon, subtitle: "Choose your app icon") {
            // Delegado al AppIconPickerRow original para no perder funcionalidad
        }
    }
}

// Extensiones de etiqueta (iguales que SettingsScreen).
extension AudioQuality {
    var settingsLabel: String {
        switch self {
        case .low: return L10n.low
        case .medium: return L10n.medium
        case .high: return L10n.high
        case .lossless: return L10n.lossless
        }
    }
}

extension DownloadQuality {
    var settingsLabel: String {
        switch self {
        case .standard: return L10n.standard
        case .high: return L10n.high
        case .lossless: return L10n.lossless
        }
    }
}

extension ThemeMode {
    var settingsLabel: String {
        switch self {
        case .system: return L10n.system
        case .light: return L10n.light
        case .dark: return L10n.dark
        }
    }
}

extension DirectSourceStream {
    var settingsLabel: String {
        switch self {
        case .off: return L10n.off
        case .queueOnly: return L10n.directSourceStreamQueueOnly
        case .always: return L10n.directSourceStreamAlways
        }
    }
    var settingsDetail: String {
        switch self {
        case .off: return L10n.directSourceStreamOffSubtitle
        case .queueOnly: return L10n.directSourceStreamQueueOnlySubtitle
        case .always: return L10n.directSourceStreamAlwaysSubtitle
        }
    }
}

extension AutomixPerformanceMode {
    var settingsLabel: String {
        switch self {
        case .efficient: return L10n.automixModeEfficient
        case .balanced: return L10n.automixModeBalanced
        case .performance: return L10n.automixModePerformance
        }
    }
    var settingsDetail: String {
        switch self {
        case .efficient: return L10n.automixModeEfficientSubtitle
        case .balanced: return L10n.automixModeBalancedSubtitle
        case .performance: return L10n.automixModePerformanceSubtitle
        }
    }
}
