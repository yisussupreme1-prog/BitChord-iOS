import BitChordCore
import SwiftUI

// MARK: - Joi design system
//
// Estilo copiado tal cual de las capturas de Joi Tunes:
// - Fondo teñido por el color dominante de la carátula (colores dinámicos)
// - Barra inferior en píldora flotante (Liquid Glass) con 3 pestañas: Inicio / Biblioteca / Buscar
// - Reproductor a pantalla completa: carátula grande, título en serif, botones circulares de cristal
// - Letras palabra por palabra con la palabra cantada en color
// - Biblioteca: cards grandes arriba, lista (Releases / Artists / Playlists / Songs) con iconos y conteos
// - Página de artista/álbum: foto grande, nombre, género, botones estrella y check

/// Colores dinámicos derivados de la carátula en reproducción.
enum JoiPalette {
    static var current: [Color] = []
    static var dominant: Color = .accentColor
    static var soft: Color = .accentColor.opacity(0.3)

    static func update(from colors: [Color]) {
        current = colors
        dominant = colors.first ?? .accentColor
        soft = dominant.opacity(0.3)
    }
}

/// Tipo de vidrio (Liquid Glass).
enum JoiGlass {
    case bar      // barra inferior píldora
    case card     // tarjetas flotantes
    case pill     // píldora de pestañas
    case button   // botón circular de cristal
    case strong   // fondo denso detrás de texto

    var material: Material {
        switch self {
        case .bar:    return .ultraThinMaterial
        case .card:   return .regularMaterial
        case .pill:   return .thinMaterial
        case .button: return .regularMaterial
        case .strong: return .ultraThinMaterial
        }
    }
}

/// Fondo de vidrio líquido con borde sutil y sombra.
struct JoiGlassBackground: View {
    let kind: JoiGlass
    var tint: Color? = nil

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: corner, style: .continuous)
                .fill(kind.material)
            if let tint {
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .fill(tint.opacity(tintOpacity))
                    .blendMode(.plusLighter)
            }
            RoundedRectangle(cornerRadius: corner, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5)
        }
        .shadow(color: Color.black.opacity(shadowOpacity), radius: shadowRadius, x: 0, y: shadowY)
    }

    private var corner: CGFloat {
        switch kind {
        case .bar, .pill: return 30
        case .button: return 14
        default: return 20
        }
    }
    private var tintOpacity: Double { 0.14 }
    private var shadowOpacity: Double { kind == .bar ? 0.12 : 0.10 }
    private var shadowRadius: CGFloat { kind == .bar ? 20 : 12 }
    private var shadowY: CGFloat { kind == .bar ? 8 : 4 }
}

/// Botón circular de cristal Joi (estrella, check, menú, …).
struct JoiCrystalButton: View {
    let symbol: String
    var action: () -> Void = {}
    var tint: Color? = nil
    var filled: Bool = false
    var size: CGFloat = 44
    var iconSize: CGFloat = 20
    var label: String? = nil

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .fill(filled ? (tint ?? JoiPalette.dominant) : Color(.secondarySystemBackground).opacity(0.5))
                Image(systemName: symbol)
                    .font(.system(size: iconSize, weight: .semibold))
                    .foregroundStyle(filled ? .white : (tint ?? JoiPalette.dominant))
            }
            .frame(width: size, height: size)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label ?? symbol)
    }
}

/// Tarjeta de carátula Joi: esquinas grandes, brillo cuando suena.
struct JoiArtworkCard: View {
    let url: URL?
    let size: CGFloat
    var isPlaying: Bool = false
    var corner: CGFloat = JoiMetrics.artworkCorner

    var body: some View {
        Group {
            if let url {
                AsyncImage(url: url) { image in
                    image.resizable().aspectRatio(contentMode: .fill)
                } placeholder: {
                    RoundedRectangle(cornerRadius: corner, style: .continuous)
                        .fill(Color(.tertiarySystemBackground))
                        .overlay {
                            Image(systemName: "music.note")
                                .font(.title2.weight(.light))
                                .foregroundStyle(.secondary)
                        }
                }
            } else {
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .fill(Color(.tertiarySystemBackground))
                    .overlay {
                        Image(systemName: "music.note")
                            .font(.title2.weight(.light))
                            .foregroundStyle(.secondary)
                    }
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
        .overlay {
            if isPlaying {
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .stroke(JoiPalette.dominant, lineWidth: 2.5)
                    .shadow(color: JoiPalette.dominant.opacity(0.6), radius: 18)
            } else {
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.10), lineWidth: 1)
            }
        }
        .shadow(color: Color.black.opacity(0.20), radius: 24, x: 0, y: 12)
        .symbolEffect(.variableColor.iterative, isActive: isPlaying)
    }
}

/// Filtro de vista Joi (lista / compacto / cuadrícula).
enum JoiListStyle: String, CaseIterable, Identifiable {
    case list = "list.bullet"
    case compact = "text.list"
    case grid = "square.grid.2x2"

    var id: String { rawValue }
    var label: String {
        switch self {
        case .list: return "Lista"
        case .compact: return "Compacto"
        case .grid: return "Cuadrícula"
        }
    }
}

/// Selector de estilo Joi sobre vidrio.
struct JoiListStylePicker: View {
    @Binding var selection: JoiListStyle

    var body: some View {
        HStack(spacing: 8) {
            ForEach(JoiListStyle.allCases) { style in
                Button { selection = style } label: {
                    VStack(spacing: 6) {
                        Image(systemName: style.rawValue)
                            .font(.system(size: 16, weight: .semibold))
                        Text(style.label)
                            .font(.caption2.weight(.semibold))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background {
                        if selection == style {
                            JoiGlassBackground(kind: .card, tint: JoiPalette.dominant)
                        } else {
                            JoiGlassBackground(kind: .card)
                        }
                    }
                }
                .buttonStyle(.plain)
                .foregroundStyle(selection == style ? .primary : .secondary)
            }
        }
        .padding(.horizontal, JoiMetrics.pageGutter)
    }
}

/// Encabezado de sección Joi.
struct JoiSectionHeader: View {
    let title: String
    var subtitle: String? = nil
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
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
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .font(AppTheme.Typeface.label.weight(.bold))
                    .foregroundStyle(JoiPalette.dominant)
            }
        }
        .padding(.horizontal, JoiMetrics.pageGutter)
        .padding(.top, 4)
    }
}

/// Métricas Joi.
enum JoiMetrics {
    static let pageGutter: CGFloat = 16
    static let cardSpacing: CGFloat = 14
    static let floatingBarMaxWidth: CGFloat = 640
    static let barTopPadding: CGFloat = 8
    static let barBottomPadding: CGFloat = 8
    static let artworkCorner: CGFloat = 24
    static let cardWidth: CGFloat = 164
    static let cardHeight: CGFloat = 164
    static let bottomBarHeight: CGFloat = 96
    static let pillWidthMax: CGFloat = 500
    static let shelfSpacing: CGFloat = 24
}

/// Tipografía característica del artista Joi (serif como en las capturas).
enum JoiTypeface {
    static let artistName = Font.system(size: 40, weight: .heavy, design: .serif)
    static let artistNameSmall = Font.system(size: 26, weight: .bold, design: .serif)
    static let songTitle = Font.system(size: 22, weight: .semibold, design: .serif)
    static let albumTitle = Font.system(size: 34, weight: .heavy)
    static let playControls = Font.system(size: 28, weight: .semibold)
    static let sectionHeader = Font.system(size: 20, weight: .bold)
}

/// Colores semánticos Joi por estado de reproducción.
enum JoiStateColor {
    static let playing = Color.green
    static let paused = Color.secondary
    static let loading = Color.secondary.opacity(0.6)
}

/// Barra de navegación superior Joi (título + subtítulo + acciones sobre vidrio).
struct JoiTopBar<Leading: View, Trailing: View>: View {
    let title: String
    let subtitle: String?
    let leading: Leading
    let trailing: Trailing
    var tint: Color? = nil

    var body: some View {
        HStack(spacing: 12) {
            leading
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(AppTheme.Typeface.headlineLarge)
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                if let subtitle {
                    Text(subtitle)
                        .font(AppTheme.Typeface.bodySmall)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            trailing
        }
        .padding(.horizontal, JoiMetrics.pageGutter)
        .padding(.top, JoiMetrics.barTopPadding)
        .padding(.bottom, JoiMetrics.barBottomPadding)
        .background {
            JoiGlassBackground(kind: .bar, tint: tint)
        }
    }
}

/// Barra superior Joi por defecto (icono de música a la izquierda).
struct JoiTopBarDefault<Trailing: View>: View {
    let title: String
    let subtitle: String?
    let trailing: Trailing
    var tint: Color? = nil

    var body: some View {
        JoiTopBar(title: title, subtitle: subtitle,
                  leading: Image(systemName: AppSymbol.musicNote)
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(JoiPalette.dominant)
                        .frame(width: 32, height: 32),
                  trailing: trailing, tint: tint)
    }
}

/// Botón de acción Joi (silueta sobre vidrio).
struct JoiIconButton: View {
    let symbol: String
    var action: () -> Void = {}
    var tint: Color? = nil
    var size: CGFloat = 24
    var label: String? = nil

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size, weight: .semibold))
                .foregroundStyle(tint ?? JoiPalette.dominant)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label ?? symbol)
    }
}

/// Badge de calidad de audio Joi.
struct JoiQualityBadge: View {
    let text: String
    var color: Color = JoiPalette.dominant

    var body: some View {
        Text(text)
            .font(AppTheme.Typeface.labelSmall.weight(.bold))
            .foregroundStyle(color)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Color(.secondarySystemBackground), in: Capsule())
            .overlay(Capsule().strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.5))
    }
}

/// Colores dinámicos del artista: fondo teñido por la carátula.
struct JoiDynamicBackground: View {
    var opacity: Double = 0.20

    var body: some View {
        Group {
            if !JoiPalette.current.isEmpty {
                LinearGradient(
                    colors: JoiPalette.current + [Color(.systemBackground)],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                )
                .ignoresSafeArea()
                .opacity(opacity)
            }
        }
    }
}
