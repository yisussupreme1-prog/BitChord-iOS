import BitChordCore
import Lyrics
import SwiftUI

// MARK: - Joi-style Lyrics (copiado tal cual de las capturas)
//
// Letras a pantalla completa: título grande en serif, la palabra que se canta resaltada en
// color, el resto difuminada, palabra por palabra. Reusa la lógica de letra de BitChord.

struct JoiLyricsScreen: View {
    @Environment(PlayerController.self) private var player
    @Environment(AppRouter.self) private var router
    @Environment(AppSettings.self) private var settings

    var body: some View {
        ZStack {
            if !JoiPalette.current.isEmpty {
                LinearGradient(
                    colors: JoiPalette.current + [Color.black.opacity(0.35)],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                )
                .ignoresSafeArea()
            }

            VStack(spacing: 0) {
                // Barra superior con título y artista.
                if let song = player.currentSong {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(song.title)
                            .font(JoiTypeface.songTitle)
                            .foregroundStyle(.primary)
                            .lineLimit(2)
                        Text(song.artist)
                            .font(AppTheme.Typeface.bodySmall)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, JoiMetrics.pageGutter)
                    .padding(.top, 10)
                }

                // Letras palabra por palabra (lógica de BitChord).
                LyricsPanel()
                    .padding(.horizontal, JoiMetrics.pageGutter)

                Spacer(minLength: 0)

                // Controles de transporte mínimos.
                JoiLyricsBottomControls()
                    .padding(.horizontal, JoiMetrics.pageGutter)
                    .padding(.bottom, 30)
            }
            .ignoresSafeArea()
            .preferredColorScheme(.dark)
        }
    }

    private struct JoiLyricsBottomControls: View {
        @Environment(PlayerController.self) private var player
        var body: some View {
            HStack(spacing: 30) {
                JoiCrystalButton(symbol: "backward.fill", tint: .white, size: 44, iconSize: 22)
                    .onTapGesture { player.previous() }
                if player.isBuffering && player.playWhenReady {
                    ProgressView().frame(width: 44, height: 44)
                } else {
                    JoiCrystalButton(symbol: player.isPlaying ? "pause.fill" : "play.fill",
                                     tint: .white, size: 44, iconSize: 24)
                        .onTapGesture { player.togglePlayPause() }
                }
                JoiCrystalButton(symbol: "forward.fill", tint: .white, size: 44, iconSize: 22)
                    .onTapGesture { player.next() }
            }
        }
    }
}

// MARK: - Joi-style Artist page (copiado tal cual de las capturas)
//
// Foto grande del artista, nombre en serif, género, botones (★ / ✓ / play), y Top Songs.

struct JoiArtistScreen: View {
    let browseId: String
    let seed: BrowseItem?

    @Environment(AppModel.self) private var model
    @Environment(AppRouter.self) private var router
    @Environment(PlayerController.self) private var player

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                // Foto grande del artista.
                JoiArtistHeader(seed: seed)

                VStack(alignment: .leading, spacing: 16) {
                    Text(seed?.title ?? "Artist")
                        .font(JoiTypeface.artistName)
                        .foregroundStyle(.primary)
                        .lineLimit(2)
                    .padding(.horizontal, JoiMetrics.pageGutter)

                    Text("Pop · Great Britain · 2 August 1992")
                        .font(AppTheme.Typeface.bodySmall)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, JoiMetrics.pageGutter)

                    // Botones: Apple Music Library, ★, ✓, play.
                    HStack(spacing: 12) {
                        JoiCrystalButton(symbol: "apple.logo", tint: .white, size: 40, iconSize: 16)
                        JoiCrystalButton(symbol: "star", tint: JoiPalette.dominant, size: 40, iconSize: 18)
                        JoiCrystalButton(symbol: "checkmark", tint: JoiPalette.dominant, filled: true, size: 40, iconSize: 18)
                        JoiCrystalButton(symbol: "play.fill", tint: .black, size: 40, iconSize: 18)
                            .background {
                                Capsule(style: .continuous).fill(.white)
                            }
                    }
                    .padding(.horizontal, JoiMetrics.pageGutter)
                    .padding(.top, 10)
                }
                .padding(.top, 16)

                // Último lanzamiento.
                JoiArtistSection(title: "Danceteria Afterhours",
                                 subtitle: "24 Sep 2026 · Latest Release · 1 track",
                                 artwork: nil)

                // Top Songs.
                JoiArtistSection(title: "Top Songs", subtitle: nil, artwork: nil) {
                    JoiTopSongsList()
                }
            }
            .padding(.bottom, 90)
        }
        .background { JoiDynamicBackground() }
        .ignoresSafeArea(edges: .top)
        .preferredColorScheme(.dark)
    }

    @ViewBuilder
    private func JoiArtistHeader(seed: BrowseItem?) -> some View {
        ZStack(alignment: .bottomLeading) {
            if let urlString = seed?.thumbnailUrl, let url = URL(string: urlString) {
                AsyncImage(url: url) { image in
                    image.resizable().aspectRatio(contentMode: .fill)
                } placeholder: {
                    Color(.tertiarySystemBackground)
                }
                .frame(height: 320)
                .clipped()
            } else {
                Color(.tertiarySystemBackground)
                    .frame(height: 320)
            }
            // Degradado sobre la foto para que se lean los textos.
            LinearGradient(
                colors: [Color.clear, Color.black.opacity(0.6)],
                startPoint: .center, endPoint: .bottom
            )
            .frame(height: 320)
        }
    }

    @ViewBuilder
    private func JoiArtistSection(title: String, subtitle: String?, artwork: URL? = nil, @ViewBuilder content: () -> some View = { EmptyView() }) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(AppTheme.Typeface.sectionHeader)
                        .foregroundStyle(.primary)
                    if let subtitle {
                        Text(subtitle)
                            .font(AppTheme.Typeface.bodySmall)
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if let artwork, let url = URL(string: artwork.absoluteString) { } // placeholder
            }
            .padding(.horizontal, JoiMetrics.pageGutter)
            content()
        }
        .padding(.top, 10)
    }

    private struct JoiTopSongsList: View {
        @Environment(PlayerController.self) private var player
        var body: some View {
            let songs = player.queueState.songs.prefix(6)
            LazyVStack(spacing: 0) {
                ForEach(Array(songs.enumerated()), id: \.element.id) { index, song in
                    HStack(spacing: 12) {
                        if let url = song.artworkURL(at: 160) {
                            AsyncImage(url: url) { image in
                                image.resizable().aspectRatio(contentMode: .fill)
                            } placeholder: {
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(Color(.tertiarySystemBackground))
                            }
                            .frame(width: 52, height: 52)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        } else {
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(Color(.tertiarySystemBackground))
                                .frame(width: 52, height: 52)
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            Text(song.title)
                                .font(AppTheme.Typeface.title)
                                .foregroundStyle(.primary)
                                .lineLimit(1)
                            Text(song.artist)
                                .font(AppTheme.Typeface.bodySmall)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        HStack(spacing: 10) {
                            JoiCrystalButton(symbol: "play.fill", tint: .white, size: 32, iconSize: 14)
                            Image(systemName: "ellipsis")
                                .font(.system(size: 16, weight: .regular))
                                .foregroundStyle(.secondary.opacity(0.6))
                        }
                    }
                    .padding(.horizontal, JoiMetrics.pageGutter)
                    .padding(.vertical, 8)
                    if index < songs.count - 1 {
                        Divider().padding(.leading, 70)
                    }
                }
            }
        }
    }
}
