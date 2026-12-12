import BitChordCore
import SwiftUI

// MARK: - Joi mini player
//
// Píldora flotante sobre la barra de pestañas: arte, título, artista y play/siguiente.
// Un tap abre Now Playing. Igual que en las capturas de Joi.

struct JoiMiniPlayer: View {
    @Environment(PlayerController.self) private var player
    @Environment(AppRouter.self) private var router

    var body: some View {
        if let song = player.currentSong {
            HStack(spacing: 12) {
                if let url = song.artworkURL(at: 160) {
                    AsyncImage(url: url) { image in
                        image.resizable().aspectRatio(contentMode: .fill)
                    } placeholder: {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(Color(.tertiarySystemBackground))
                    }
                    .frame(width: 44, height: 44)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                } else {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color(.tertiarySystemBackground))
                        .frame(width: 44, height: 44)
                }

                VStack(alignment: .leading, spacing: 1) {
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
                    JoiCrystalButton(symbol: player.isPlaying ? "pause.fill" : "play.fill",
                                     tint: .white, size: 36, iconSize: 18)
                        .onTapGesture { player.togglePlayPause() }
                    JoiCrystalButton(symbol: "forward.fill", tint: .white, size: 36, iconSize: 18)
                        .onTapGesture { player.next() }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background {
                Capsule(style: .continuous)
                    .fill(.bar)
                    .overlay {
                        Capsule(style: .continuous)
                            .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5)
                    }
                    .shadow(color: Color.black.opacity(0.14), radius: 20, x: 0, y: 8)
            }
            .contentShape(Capsule(style: .continuous))
            .onTapGesture { router.nowPlaying.open() }
            .padding(.horizontal, JoiMetrics.pageGutter)
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }
}
