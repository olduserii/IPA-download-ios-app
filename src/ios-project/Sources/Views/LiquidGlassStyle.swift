import SwiftUI
import UIKit

// MARK: - Luminous Liquid Glass Backdrop (Bounded via GeometryReader — NEVER expands ScrollView width!)
struct LiquidGlassBackground: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height

            ZStack {
                LinearGradient(
                    colors: colorScheme == .dark
                        ? [
                            Color(red: 0.03, green: 0.07, blue: 0.17),
                            Color(red: 0.05, green: 0.11, blue: 0.25),
                            Color(red: 0.07, green: 0.06, blue: 0.20),
                            Color(red: 0.03, green: 0.05, blue: 0.12)
                        ]
                        : [
                            Color(red: 0.84, green: 0.91, blue: 0.99),
                            Color(red: 0.92, green: 0.95, blue: 1.00),
                            Color(red: 0.88, green: 0.90, blue: 0.99),
                            Color(red: 0.84, green: 0.93, blue: 0.98)
                        ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )

                // Vibrant fluid cyan refraction wave (top-left)
                Ellipse()
                    .fill(
                        RadialGradient(
                            colors: [
                                Color(red: 0.08, green: 0.78, blue: 1.00).opacity(colorScheme == .dark ? 0.55 : 0.45),
                                Color(red: 0.12, green: 0.45, blue: 0.98).opacity(colorScheme == .dark ? 0.22 : 0.18),
                                Color.clear
                            ],
                            center: .center,
                            startRadius: 10,
                            endRadius: w * 0.65
                        )
                    )
                    .frame(width: w * 1.15, height: w * 0.95)
                    .position(x: w * 0.12, y: h * 0.10)
                    .blur(radius: 36)

                // Electric cobalt / violet prism bloom (right-mid)
                Ellipse()
                    .fill(
                        RadialGradient(
                            colors: [
                                Color(red: 0.46, green: 0.30, blue: 1.00).opacity(colorScheme == .dark ? 0.52 : 0.34),
                                Color(red: 0.20, green: 0.52, blue: 1.00).opacity(colorScheme == .dark ? 0.24 : 0.16),
                                Color.clear
                            ],
                            center: .center,
                            startRadius: 10,
                            endRadius: w * 0.68
                        )
                    )
                    .frame(width: w * 1.10, height: w * 1.05)
                    .position(x: w * 0.92, y: h * 0.44)
                    .blur(radius: 42)

                // Aqua / emerald liquid glow (bottom-left)
                Ellipse()
                    .fill(
                        RadialGradient(
                            colors: [
                                Color(red: 0.06, green: 0.84, blue: 0.78).opacity(colorScheme == .dark ? 0.42 : 0.34),
                                Color(red: 0.14, green: 0.50, blue: 0.92).opacity(colorScheme == .dark ? 0.16 : 0.10),
                                Color.clear
                            ],
                            center: .center,
                            startRadius: 10,
                            endRadius: w * 0.60
                        )
                    )
                    .frame(width: w * 1.05, height: w * 0.90)
                    .position(x: w * 0.18, y: h * 0.84)
                    .blur(radius: 40)
            }
            .frame(width: w, height: h)
            .clipped()
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

extension View {
    func liquidGlassScreenBackground() -> some View {
        self.background(LiquidGlassBackground())
    }
}

// MARK: - Optical Liquid Glass Card Surface (iOS 26 .glassEffect when Xcode 26 + High-Fidelity Multi-Layer Glass on Xcode 16)
struct LiquidGlassCardModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    var cornerRadius: CGFloat = 22
    var tint: Color = .clear
    var padding: CGFloat = 14

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            content
                .padding(padding)
                .glassEffect(
                    tint == .clear ? .regular : .regular.tint(tint.opacity(0.22)),
                    in: shape
                )
        } else {
            opticalGlassBody(content: content, shape: shape)
        }
        #else
        opticalGlassBody(content: content, shape: shape)
        #endif
    }

    @ViewBuilder
    private func opticalGlassBody(content: Content, shape: RoundedRectangle) -> some View {
        content
            .padding(padding)
            .background {
                ZStack {
                    shape.fill(.ultraThinMaterial)

                    if tint != .clear {
                        shape.fill(tint.opacity(colorScheme == .dark ? 0.16 : 0.10))
                    }

                    // Internal liquid refraction gradient
                    shape.fill(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(colorScheme == .dark ? 0.22 : 0.68),
                                Color.white.opacity(colorScheme == .dark ? 0.05 : 0.20),
                                Color.clear,
                                Color.cyan.opacity(colorScheme == .dark ? 0.08 : 0.06)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )

                    // Top curved glass specular lens sheen
                    VStack(spacing: 0) {
                        LinearGradient(
                            colors: [
                                Color.white.opacity(colorScheme == .dark ? 0.24 : 0.55),
                                Color.white.opacity(0.0)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                        .frame(height: 28)
                        Spacer(minLength: 0)
                    }
                    .clipShape(shape)
                }
            }
            .overlay {
                // Crisp double-edge specular refraction rim
                ZStack {
                    shape.strokeBorder(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(colorScheme == .dark ? 0.68 : 0.95),
                                Color.white.opacity(colorScheme == .dark ? 0.14 : 0.35),
                                Color.cyan.opacity(colorScheme == .dark ? 0.30 : 0.22),
                                Color.white.opacity(colorScheme == .dark ? 0.42 : 0.78)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.15
                    )
                }
            }
            .shadow(
                color: Color.black.opacity(colorScheme == .dark ? 0.36 : 0.10),
                radius: 14,
                x: 0,
                y: 7
            )
    }
}

extension View {
    func liquidGlassCard(
        cornerRadius: CGFloat = 22,
        tint: Color = .clear,
        padding: CGFloat = 14
    ) -> some View {
        modifier(LiquidGlassCardModifier(cornerRadius: cornerRadius, tint: tint, padding: padding))
    }
}

// MARK: - Liquid Glass Capsule Badge & Filter Chip
struct LiquidGlassBadge: View {
    @Environment(\.colorScheme) private var colorScheme
    let text: String
    var icon: String? = nil
    var tint: Color = .blue
    var isSolid: Bool = false

    var body: some View {
        HStack(spacing: 4) {
            if let icon = icon {
                Image(systemName: icon)
                    .font(.system(size: 10, weight: .semibold))
            }
            Text(text)
                .font(.caption2.weight(.semibold))
                .lineLimit(1)
        }
        .foregroundStyle(isSolid ? Color.white : tint)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background {
            ZStack {
                if isSolid {
                    Capsule().fill(tint.gradient)
                } else {
                    Capsule().fill(.ultraThinMaterial)
                    Capsule().fill(tint.opacity(colorScheme == .dark ? 0.24 : 0.15))
                }
                Capsule().fill(
                    LinearGradient(
                        colors: [Color.white.opacity(0.28), Color.clear],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
            }
        }
        .overlay {
            Capsule()
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(isSolid ? 0.55 : 0.42),
                            tint.opacity(0.45)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.85
                )
        }
    }
}

struct LiquidGlassFilterChip: View {
    @Environment(\.colorScheme) private var colorScheme
    let title: String
    var count: Int? = nil
    var icon: String? = nil
    var tint: Color = .blue
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if let icon = icon {
                    Image(systemName: icon)
                        .font(.system(size: 11, weight: .semibold))
                }
                Text(title)
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
                if let count = count {
                    Text("\(count)")
                        .font(.caption2.monospacedDigit().weight(.bold))
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(
                            Capsule().fill(
                                isSelected
                                    ? Color.white.opacity(0.26)
                                    : Color.primary.opacity(0.10)
                            )
                        )
                }
            }
            .foregroundStyle(isSelected ? Color.white : Color.primary)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background {
                ZStack {
                    if isSelected {
                        Capsule().fill(tint.gradient)
                    } else {
                        Capsule().fill(.ultraThinMaterial)
                    }
                    Capsule().fill(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(isSelected ? 0.36 : (colorScheme == .dark ? 0.18 : 0.55)),
                                Color.clear
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                }
            }
            .overlay {
                Capsule().strokeBorder(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(isSelected ? 0.72 : (colorScheme == .dark ? 0.45 : 0.85)),
                            Color.white.opacity(isSelected ? 0.25 : 0.14)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.0
                )
            }
            .shadow(color: isSelected ? tint.opacity(0.42) : Color.black.opacity(0.14), radius: 8, y: 3)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Liquid Glass Buttons
struct LiquidGlassPrimaryButtonStyle: ButtonStyle {
    var tint: Color = .blue

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        configuration.label
            .font(.subheadline.weight(.semibold))
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 12)
            .padding(.vertical, 12)
            .background {
                ZStack {
                    shape.fill(tint.gradient)
                    shape.fill(
                        LinearGradient(
                            colors: [Color.white.opacity(0.42), Color.white.opacity(0.06), Color.clear],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                }
            }
            .overlay {
                shape.strokeBorder(
                    LinearGradient(
                        colors: [Color.white.opacity(0.72), Color.white.opacity(0.22)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.1
                )
            }
            .shadow(color: tint.opacity(0.42), radius: 12, x: 0, y: 5)
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .opacity(configuration.isPressed ? 0.90 : 1.0)
            .animation(.spring(response: 0.25, dampingFraction: 0.75), value: configuration.isPressed)
    }
}

struct LiquidGlassSecondaryButtonStyle: ButtonStyle {
    @Environment(\.colorScheme) private var colorScheme
    var tint: Color = .primary

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        configuration.label
            .font(.subheadline.weight(.semibold))
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .foregroundStyle(tint)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 12)
            .padding(.vertical, 12)
            .background {
                ZStack {
                    shape.fill(.ultraThinMaterial)
                    shape.fill(
                        LinearGradient(
                            colors: [Color.white.opacity(colorScheme == .dark ? 0.20 : 0.62), Color.clear],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                }
            }
            .overlay {
                shape.strokeBorder(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(colorScheme == .dark ? 0.50 : 0.88),
                            Color.white.opacity(0.16)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.0
                )
            }
            .shadow(color: Color.black.opacity(0.16), radius: 8, x: 0, y: 4)
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .animation(.spring(response: 0.25, dampingFraction: 0.75), value: configuration.isPressed)
    }
}

// MARK: - Glass Input Row
struct LiquidGlassInputRow<Content: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    let icon: String
    let content: Content

    init(icon: String, @ViewBuilder content: () -> Content) {
        self.icon = icon
        self.content = content()
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)
                .frame(width: 18)
            content
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background {
            ZStack {
                shape.fill(.ultraThinMaterial)
                shape.fill(Color.white.opacity(colorScheme == .dark ? 0.06 : 0.25))
            }
        }
        .overlay {
            shape.strokeBorder(
                LinearGradient(
                    colors: [
                        Color.white.opacity(colorScheme == .dark ? 0.36 : 0.78),
                        Color.white.opacity(0.12)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                lineWidth: 0.95
            )
        }
    }
}

// MARK: - Fast In-Memory Image Cache + App Icon Squircle View
final class AppIconMemoryCache {
    static let shared = AppIconMemoryCache()
    private let cache = NSCache<NSString, UIImage>()

    private init() {
        cache.countLimit = 400
        cache.totalCostLimit = 64 * 1024 * 1024
    }

    func image(for urlString: String) -> UIImage? {
        cache.object(forKey: urlString as NSString)
    }

    func store(_ image: UIImage, for urlString: String) {
        cache.setObject(image, forKey: urlString as NSString)
    }
}

struct AppIconView: View {
    let urlString: String?
    let appName: String
    let appID: String
    var status: AppAvailabilityStatus = .unchecked
    var size: CGFloat = 48

    @State private var loadedImage: UIImage?
    @State private var attemptedURL: String?

    private var cornerRadius: CGFloat { size * 0.23 }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        ZStack(alignment: .bottomTrailing) {
            Group {
                if let image = loadedImage {
                    Image(uiImage: image)
                        .resizable()
                        .interpolation(.high)
                        .aspectRatio(contentMode: .fill)
                } else {
                    placeholderIcon
                }
            }
            .frame(width: size, height: size)
            .clipShape(shape)
            .overlay {
                shape.strokeBorder(
                    LinearGradient(
                        colors: [Color.white.opacity(0.72), Color.white.opacity(0.16)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.0
                )
            }
            .shadow(color: Color.black.opacity(0.24), radius: 6, x: 0, y: 3)

            if status == .deletedGlobally || status == .deletedInRUAvailableUS {
                Circle()
                    .fill(status == .deletedGlobally ? Color.red : Color.orange)
                    .frame(width: max(13, size * 0.28), height: max(13, size * 0.28))
                    .overlay {
                        Image(systemName: status == .deletedGlobally ? "archivebox.fill" : "globe")
                            .font(.system(size: max(7, size * 0.14), weight: .bold))
                            .foregroundStyle(.white)
                    }
                    .overlay {
                        Circle().strokeBorder(Color.white.opacity(0.9), lineWidth: 1.2)
                    }
                    .offset(x: 3, y: 3)
            }
        }
        .task(id: urlString) {
            await loadIfNeeded()
        }
    }

    private var placeholderIcon: some View {
        let style = Self.fallbackVisual(name: appName, appID: appID)
        return ZStack {
            LinearGradient(
                colors: style.colors,
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            LinearGradient(
                colors: [Color.white.opacity(0.40), Color.clear],
                startPoint: .top,
                endPoint: .center
            )
            if let symbol = style.symbol {
                Image(systemName: symbol)
                    .font(.system(size: size * 0.42, weight: .semibold))
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.22), radius: 2, y: 1)
            } else {
                Text(style.monogram)
                    .font(.system(size: size * 0.36, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.22), radius: 2, y: 1)
            }
        }
    }

    private func loadIfNeeded() async {
        guard let urlString = urlString, !urlString.isEmpty else {
            loadedImage = nil
            return
        }
        if let cached = AppIconMemoryCache.shared.image(for: urlString) {
            loadedImage = cached
            return
        }
        if attemptedURL == urlString { return }
        attemptedURL = urlString
        guard let url = URL(string: urlString) else { return }
        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode),
                  let image = UIImage(data: data) else {
                return
            }
            AppIconMemoryCache.shared.store(image, for: urlString)
            await MainActor.run {
                if self.urlString == urlString {
                    self.loadedImage = image
                }
            }
        } catch {
            // Keep rich monogram placeholder
        }
    }

    private struct FallbackVisual {
        let colors: [Color]
        let symbol: String?
        let monogram: String
    }

    private static func fallbackVisual(name: String, appID: String) -> FallbackVisual {
        let lower = name.lowercased()
        let letters = name
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
        let monogram: String
        if letters.count >= 2 {
            monogram = String(letters[0].prefix(1) + letters[1].prefix(1)).uppercased()
        } else if let first = letters.first {
            monogram = String(first.prefix(2)).uppercased()
        } else {
            monogram = "IP"
        }

        if lower.contains("сбер") {
            return FallbackVisual(colors: [Color(red: 0.10, green: 0.72, blue: 0.36), Color(red: 0.04, green: 0.45, blue: 0.28)], symbol: "building.columns.fill", monogram: monogram)
        }
        if lower.contains("т-банк") || lower.contains("тинькофф") || lower.contains("т-инвест") || lower.contains("т-бизнес") {
            return FallbackVisual(colors: [Color(red: 0.99, green: 0.82, blue: 0.16), Color(red: 0.86, green: 0.58, blue: 0.06)], symbol: "creditcard.fill", monogram: monogram)
        }
        if lower.contains("альфа") {
            return FallbackVisual(colors: [Color(red: 0.94, green: 0.18, blue: 0.18), Color(red: 0.64, green: 0.08, blue: 0.14)], symbol: "banknote.fill", monogram: monogram)
        }
        if lower.contains("втб") || lower.contains("газпром") || lower.contains("открытие") || lower.contains("псб") || lower.contains("банк") {
            return FallbackVisual(colors: [Color(red: 0.12, green: 0.48, blue: 0.96), Color(red: 0.08, green: 0.24, blue: 0.70)], symbol: "building.columns.fill", monogram: monogram)
        }
        if lower.contains("яндекс") {
            return FallbackVisual(colors: [Color(red: 0.96, green: 0.24, blue: 0.20), Color(red: 0.98, green: 0.64, blue: 0.12)], symbol: nil, monogram: "Я")
        }
        if lower.contains("vpn") || lower.contains("amnezia") || lower.contains("wireguard") || lower.contains("adguard") {
            return FallbackVisual(colors: [Color(red: 0.14, green: 0.76, blue: 0.84), Color(red: 0.12, green: 0.38, blue: 0.76)], symbol: "shield.lefthalf.filled", monogram: monogram)
        }
        if lower.contains("2гис") || lower.contains("карт") || lower.contains("навигатор") {
            return FallbackVisual(colors: [Color(red: 0.24, green: 0.76, blue: 0.34), Color(red: 0.10, green: 0.52, blue: 0.64)], symbol: "map.fill", monogram: monogram)
        }

        let palettes: [[Color]] = [
            [Color(red: 0.20, green: 0.54, blue: 0.98), Color(red: 0.36, green: 0.30, blue: 0.92)],
            [Color(red: 0.14, green: 0.74, blue: 0.84), Color(red: 0.12, green: 0.46, blue: 0.84)],
            [Color(red: 0.58, green: 0.34, blue: 0.98), Color(red: 0.84, green: 0.26, blue: 0.64)],
            [Color(red: 0.95, green: 0.48, blue: 0.22), Color(red: 0.86, green: 0.22, blue: 0.44)],
            [Color(red: 0.16, green: 0.70, blue: 0.56), Color(red: 0.10, green: 0.44, blue: 0.60)]
        ]
        let hash = abs(appID.hashValue)
        return FallbackVisual(colors: palettes[hash % palettes.count], symbol: nil, monogram: monogram)
    }
}

// MARK: - Availability Status Color Helper
extension AppAvailabilityStatus {
    var badgeTint: Color {
        switch self {
        case .unchecked: return .secondary
        case .checking: return .blue
        case .availableRU: return .green
        case .deletedInRUAvailableUS: return .orange
        case .deletedGlobally: return .red
        }
    }

    var badgeIcon: String {
        switch self {
        case .unchecked: return "questionmark.circle"
        case .checking: return "arrow.triangle.2.circlepath"
        case .availableRU: return "checkmark.circle.fill"
        case .deletedInRUAvailableUS: return "globe.europe.africa.fill"
        case .deletedGlobally: return "archivebox.fill"
        }
    }
}
