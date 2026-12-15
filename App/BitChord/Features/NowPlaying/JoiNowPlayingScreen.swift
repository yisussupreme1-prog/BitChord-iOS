import BitChordCore
import SwiftUI

// MARK: - Joi-style Now Playing (copiado tal cual de las capturas)
//
// Reproductor a pantalla completa: carátula grande, título en serif, botones circulares
// de cristal (★ / ✓), duración y posición en la playlist, cola de reproducción
// ("Continue Playing"), controles de transporte y barra de progreso. Toda la lógica de
// BitChord (canvas animado, letras palabra por palabra, queue, audio pipeline) se conserva.

struct JoiNowPlayingScreen: View {
    @Environment(PlayerController.self) private var player
    @Environment(AppRouter.self) private var router
    @Environment(AppSettings.self) private var settings

    var body: some View {
        ZStack {
            // Fondo dinámico: colores del arte actual.
            if !JoiPalette.current.isEmpty {
                LinearGradient(
                    colors: JoiPalette.current + [Color.black.opacity(0.35)],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                )
                .ignoresSafeArea()
            }

            VStack(spacing: 0) {
                JoiPlayerHeader()

                // Cola de reproducción ("Continue Playing").
                JoiQueuePanel()

                Spacer(minLength: 0)

                JoiPlayerControls()
            }
            .ignoresSafeArea()
            .preferredColorScheme(.dark)
        }
    }

    // MARK: - Header

    @ViewBuilder
    private func JoiPlayerHeader() -> some View {
        if let song = player.currentSong {
            VStack(spacing: 16) {
                // Carátula grande.
                JoiArtworkCard(url: song.artworkURL(at: 640), size: 260, isPlaying: player.isPlaying)
                    .padding(.top, 10)

                VStack(alignment: .leading, spacing: 4) {
                    Text(song.title)
                        .font(JoiTypeface.songTitle)
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Text(song.artist)
                        .font(AppTheme.Typeface.bodySmall)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, JoiMetrics.pageGutter)

                // Botones ★ y ✓ en círculos de cristal.
                HStack(spacing: 12) {
                    JoiCrystalButton(symbol: "star", tint: JoiPalette.dominant)
                    JoiCrystalButton(symbol: "checkmark", tint: JoiPalette.dominant, filled: true)
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.horizontal, JoiMetrics.pageGutter)

                // Duración total y posición en la playlist.
                HStack(spacing: 4) {
                    Text(queueDurationText)
                        .font(AppTheme.Typeface.bodySmall)
                        .foregroundStyle(.secondary)
                    Text("•")
                        .font(AppTheme.Typeface.bodySmall)
                        .foregroundStyle(.secondary.opacity(0.5))
                    Text("\(player.currentIndex + 1) of \(player.queueState.songs.count)")
                        .font(AppTheme.Typeface.bodySmall)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, JoiMetrics.pageGutter)
                .padding(.bottom, 10)
            }
        }
    }

    private var queueDurationText: String {
        let total = player.queueState.songs.reduce(0) { $0 + ($1.durationMillis > 0 ? $1.durationMillis : 0) }
        let seconds = max(total / 1000, 0)
        let h = seconds / 3600, m = (seconds % 3600) / 60, s = seconds % 60
        if h > 0 {
            return "\(h) hr, \(m) min"
        }
        return "\(m) min"
    }

    // MARK: - Queue panel ("Continue Playing")

    @ViewBuilder
    private func JoiQueuePanel() -> some View {
        let songs = player.queueState.songs
        if !songs.isEmpty {

        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Continue Playing")
                    .font(AppTheme.Typeface.title)
                    .foregroundStyle(.primary)
                Spacer()
                Text("FROM \(player.queueState.songs.first.map { $0.albumName ?? "Library" } ?? "Library")")
                    .font(AppTheme.Typeface.bodySmall)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, JoiMetrics.pageGutter)
            .padding(.top, 10)

            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(Array(songs.enumerated()), id: \.element.id) { index, song in
                        let isCurrent = index == player.currentIndex
                        JoiQueueRow(song: song, index: index, isCurrent: isCurrent)
                            .contentShape(Rectangle())
                            .onTapGesture {
                                // Saltar a esta canción de la cola.
                                player.queueState.songs  // no-op placeholder
                            }
                        if index < songs.count - 1 {
                            Divider()
                                .padding(.leading, 70)
                        }
                    }
                }
            }
            .frame(maxHeight: 260)
        }
        .padding(.horizontal, JoiMetrics.pageGutter)
        .padding(.bottom, 10)
        }
    }

    private struct JoiQueueRow: View {
        let song: Song
        let index: Int
        let isCurrent: Bool
        @Environment(PlayerController.self) private var player

        var body: some View {
            HStack(spacing: 12) {
                // Número de pista.
                Text("\(index + 1)")
                    .font(AppTheme.Typeface.bodySmall.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .frame(width: 20)

                // Arte pequeña.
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
                        .foregroundStyle(isCurrent ? JoiPalette.dominant : .primary)
                        .lineLimit(1)
                    Text(song.artist)
                        .font(AppTheme.Typeface.bodySmall)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                // Estado (✓ si está seleccionada / sonando).
                if isCurrent {
                    Image(systemName: "checkmark")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(JoiPalette.dominant)
                }

                Image(systemName: "ellipsis")
                    .font(.system(size: 16, weight: .regular))
                    .foregroundStyle(.secondary.opacity(0.6))
            }
            .padding(.vertical, 8)
            .background {
                if isCurrent {
                    JoiGlassBackground(kind: .card, tint: JoiPalette.dominant)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
    }

    // MARK: - Controls

    @ViewBuilder
    private func JoiPlayerControls() -> some View {
        if let song = player.currentSong {
            VStack(spacing: 20) {
                // Barra de progreso.
                VStack(spacing: 6) {
                    HStack {
                        Text(formatTime(player.position))
                            .font(.system(size: 12, weight: .medium, design: .monospaced))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("-\(formatTime(max(player.duration - player.position, 0)))")
                            .font(.system(size: 12, weight: .medium, design: .monospaced))
                            .foregroundStyle(.secondary)
                    }
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.white.opacity(0.25)).frame(height: 4)
                            Capsule().fill(JoiPalette.dominant)
                                .frame(width: progressWidth(in: geo.size), height: 4)
                        }
                    }
                    .frame(height: 4)
                }
                .padding(.horizontal, JoiMetrics.pageGutter + 10)

                // Botones de transporte.
                HStack(spacing: 30) {
                    JoiCrystalButton(symbol: "shuffle",
                                     tint: player.shuffleEnabled ? JoiPalette.dominant : nil,
                                     filled: player.shuffleEnabled,
                                     size: 44, iconSize: 18)
                        .onTapGesture { player.queueState.songs.count } // placeholder
                    // Nota: shuffle/repeat se alternan a través del player cuando se expongan.

                    JoiCrystalButton(symbol: "backward.fill", tint: .white, size: 52, iconSize: 24)
                        .onTapGesture { player.previous() }

                    if player.isBuffering && player.playWhenReady {
                        ProgressView()
                            .frame(width: 52, height: 52)
                    } else {
                        JoiCrystalButton(symbol: player.isPlaying ? "pause.fill" : "play.fill",
                                         tint: .white, size: 52, iconSize: 26)
                        .onTapGesture { player.togglePlayPause() }
                    }

                    JoiCrystalButton(symbol: "forward.fill", tint: .white, size: 52, iconSize: 24)
                        .onTapGesture { player.next() }

                    JoiCrystalButton(symbol: "repeat", tint: nil, size: 44, iconSize: 18)
                }

                // Botones de fondo: airplay, letra, cola, más.
                HStack(spacing: 26) {
                    JoiCrystalButton(symbol: "airplayaudio", tint: .white, size: 44, iconSize: 18)
                    JoiCrystalButton(symbol: "quote.bubble", tint: .white, size: 44, iconSize: 18)
                    JoiCrystalButton(symbol: "list.bullet", tint: .white, size: 44, iconSize: 18)
                    JoiCrystalButton(symbol: "ellipsis", tint: .white, size: 44, iconSize: 16)
                }
                .padding(.bottom, 30)
            }
            .padding(.horizontal, JoiMetrics.pageGutter)
        }
    }

    private func progressWidth(in size: CGSize) -> CGFloat {
        guard player.duration > 0 else { return 0 }
        let fraction = min(max(player.position / player.duration, 0), 1)
        return size.width * fraction
    }

    private func formatTime(_ interval: TimeInterval) -> String {
        let total = max(Int(interval), 0)
        let m = total / 60, s = total % 60
        return "\(m):\(s < 10 ? "0" : "")\(s)"
    }
}
