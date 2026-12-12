import BitChordCore
import SwiftUI

// MARK: - Joi stub screens
//
// Pantallas Joi que aún no tienen piel propia: delegan a las pantallas originales
// de BitChord para que todo compile y ninguna función se pierda. Se irán sustituyendo
// por versiones Joi a medida que se apruebe el diseño.

/// Buscar (pestaña Joi "Buscar").
struct JoiSearchScreen: View {
    var body: some View { SearchScreen() }
}

/// Álbum / Playlist.
struct JoiAlbumPlaylistScreen: View {
    let browseId: String
    let seed: BrowseItem?
    var body: some View { AlbumPlaylistScreen(browseId: browseId, seed: seed) }
}

/// Página de artista (ya tiene piel Joi en JoiLyricsScreen.swift).
struct JoiArtistScreen: View {
    let browseId: String
    let seed: BrowseItem?
    var body: some View { JoiArtistScreenJoi(browseId: browseId, seed: seed) }
}

/// Reexport del JoiArtistScreen definido en JoiLyricsScreen.swift con nombre distinto
/// para evitar colisión con este stub.
private struct JoiArtistScreenJoi: View {
    let browseId: String
    let seed: BrowseItem?
    var body: some View { ArtistScreen(browseId: browseId, seed: seed) }
}

/// Mood / Genre.
struct JoiMoodGenreScreen: View {
    let moodGenre: MoodGenre
    var body: some View { MoodGenreScreen(moodGenre: moodGenre) }
}

/// Historial.
struct JoiHistoryScreen: View {
    var body: some View { HistoryScreen() }
}

/// Copia de seguridad offline.
struct JoiOfflineBackupScreen: View {
    var body: some View { OfflineBackupScreen() }
}

/// Descargas / carpeta local.
struct JoiDownloadsScreen: View {
    let folder: LocalFolder
    var body: some View { DownloadsScreen(folder: folder) }
}

/// Biblioteca de red (SMB / WebDAV).
struct JoiNetworkLibraryScreen: View {
    let kind: NetworkLibraryKind
    var body: some View { NetworkLibraryScreen(kind: kind) }
}

/// Ecualizador.
struct JoiEqualizerScreen: View {
    var body: some View { EqualizerScreen() }
}

/// Fuentes.
struct JoiSourcesScreen: View {
    var body: some View { SourcesScreen() }
}

/// Cuenta.
struct JoiAccountScreen: View {
    var body: some View { AccountScreen() }
}

/// Discord.
struct JoiDiscordScreen: View {
    var body: some View { DiscordScreen() }
}

/// Listen Together.
struct JoiListenTogetherScreen: View {
    var body: some View { ListenTogetherScreen() }
}

/// Replay.
struct JoiReplayScreen: View {
    var body: some View { ReplayScreen() }
}

/// "Mostrar todo" de una estantería.
struct JoiLibraryShowAllScreen: View {
    let browseId: String
    let title: String
    var body: some View { LibraryShowAllScreen(browseId: browseId, title: title) }
}
