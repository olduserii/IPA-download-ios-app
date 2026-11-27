import SwiftUI
import UIKit

// MARK: - Ambient Liquid Glass Backdrop (Xcode 16 / iOS 16.4+ compatible)
struct LiquidGlassBackground: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            LinearGradient(
                colors: colorScheme == .dark
                    ? [
                        Color(red: 0.04, green: 0.06, blue: 0.13),
                        Color(red: 0.06, green: 0.08, blue: 0.18),
                        Color(red: 0.03, green: 0.05, blue: 0.10)
                    ]
                    : [
                        Color(red: 0.90, green: 0.94, blue: 0.99),
                        Color(red: 0.95, green: 0.96, blue: 1.00),
                        Color(red: 0.89, green: 0.93, blue: 0.98)
                    ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            Color.cyan.opacity(colorScheme == .dark ? 0.28 : 0.24),
                            Color.blue.opacity(colorScheme == .dark ? 0.10 : 0.06),
                            Color.clear
                        ],
                        center: .center,
                        startRadius: 10,
                        endRadius: 240
                    )
                )
                .frame(width: 440, height: 440)
                .offset(x: -130, y: -270)

            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            Color.indigo.opacity(colorScheme == .dark ? 0.30 : 0.20),
                            Color.purple.opacity(colorScheme == .dark ? 0.10 : 0.06),
                            Color.clear
                        ],
                        center: .center,
                        startRadius: 10,
                        endRadius: 260
                    )
                )
                .frame(width: 480, height: 480)
                .offset(x: 150, y: -40)

            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            Color.teal.opacity(colorScheme == .dark ? 0.22 : 0.18),
                            Color.clear
                        ],
                        center: .center,
                        startRadius: 10,
                        endRadius: 220
                    )
                )
                .frame(width: 400, height: 400)
                .offset(x: -90, y: 290)
        }
        .ignoresSafeArea()
    }
}

// MARK: - Liquid Glass Card Surface
struct LiquidGlassCardModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    var cornerRadius: CGFloat = 22
    var tint: Color = .clear
    var padding: CGFloat = 16

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .padding(padding)
            .background {
                ZStack {
                    shape.fill(.ultraThinMaterial)
                    if tint != .clear {
                        shape.fill(tint.opacity(colorScheme == .dark ? 0.12 : 0.09))
                    }
                    shape.fill(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(colorScheme == .dark ? 0.16 : 0.55),
                                Color.white.opacity(colorScheme == .dark ? 0.03 : 0.12),
                                Color.clear
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                }
            }
            .overlay {
                shape.strokeBorder(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(colorScheme == .dark ? 0.42 : 0.85),
                            Color.white.opacity(colorScheme == .dark ? 0.10 : 0.28),
                            Color.white.opacity(colorScheme == .dark ? 0.22 : 0.55)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.9
                )
            }
            .shadow(
                color: Color.black.opacity(colorScheme == .dark ? 0.35 : 0.09),
                radius: 16,
                x: 0,
                y: 8
            )
    }
}

extension View {
    func liquidGlassCard(
        cornerRadius: CGFloat = 22,
        tint: Color = .clear,
        padding: CGFloat = 16
    ) -> some View {
        modifier(LiquidGlassCardModifier(cornerRadius: cornerRadius, tint: tint, padding: padding))
    }
}

// MARK: - Liquid Glass Capsule Chip / Badge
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
        .padding(.horizontal, 9)
        .padding(.vertical, 4)
        .background {
            Capsule()
                .fill(
                    isSolid
                        ? AnyShapeStyle(tint.gradient)
                        : AnyShapeStyle(tint.opacity(colorScheme == .dark ? 0.20 : 0.14))
                )
        }
        .overlay {
            Capsule()
                .strokeBorder(
                    isSolid
                        ? Color.white.opacity(0.35)
                        : tint.opacity(colorScheme == .dark ? 0.45 : 0.32),
                    lineWidth: 0.75
                )
        }
    }
}

struct LiquidGlassFilterChip: View {
    @Environment(\.colorScheme) private var colorScheme
    let title: String
    var count: Int? = nil
    var tint: Color = .blue
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Text(title)
                    .font(.caption.weight(.semibold))
                if let count = count {
                    Text("\(count)")
                        .font(.caption2.monospacedDigit().weight(.bold))
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(
                            Capsule().fill(
                                isSelected
                                    ? Color.white.opacity(0.24)
                                    : Color.primary.opacity(0.08)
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
                            colors: [Color.white.opacity(isSelected ? 0.28 : 0.16), Color.clear],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                }
            }
            .overlay {
                Capsule().strokeBorder(
                    Color.white.opacity(isSelected ? 0.48 : (colorScheme == .dark ? 0.22 : 0.65)),
                    lineWidth: 0.8
                )
            }
            .shadow(color: isSelected ? tint.opacity(0.35) : .clear, radius: 8, y: 3)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Liquid Glass Buttons
struct LiquidGlassPrimaryButtonStyle: ButtonStyle {
    var tint: Color = .blue

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 15, style: .continuous)
        configuration.label
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background {
                ZStack {
                    shape.fill(tint.gradient)
                    shape.fill(
                        LinearGradient(
                            colors: [Color.white.opacity(0.32), Color.clear],
                            startPoint: .top,
                            endPoint: .center
                        )
                    )
                }
            }
            .overlay {
                shape.strokeBorder(Color.white.opacity(0.45), lineWidth: 0.9)
            }
            .shadow(color: tint.opacity(0.32), radius: 10, x: 0, y: 5)
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .opacity(configuration.isPressed ? 0.90 : 1.0)
            .animation(.spring(response: 0.25, dampingFraction: 0.75), value: configuration.isPressed)
    }
}

struct LiquidGlassSecondaryButtonStyle: ButtonStyle {
    @Environment(\.colorScheme) private var colorScheme
    var tint: Color = .primary

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 15, style: .continuous)
        configuration.label
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(tint)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .background {
                ZStack {
                    shape.fill(.ultraThinMaterial)
                    shape.fill(
                        LinearGradient(
                            colors: [Color.white.opacity(colorScheme == .dark ? 0.14 : 0.45), Color.clear],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                }
            }
            .overlay {
                shape.strokeBorder(
                    Color.white.opacity(colorScheme == .dark ? 0.28 : 0.72),
                    lineWidth: 0.85
                )
            }
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .animation(.spring(response: 0.25, dampingFraction: 0.75), value: configuration.isPressed)
    }
}

// MARK: - Glass Input Field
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
                .frame(width: 20)
            content
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background {
            shape.fill(Color.primary.opacity(colorScheme == .dark ? 0.08 : 0.05))
        }
        .overlay {
            shape.strokeBorder(Color.white.opacity(colorScheme == .dark ? 0.16 : 0.55), lineWidth: 0.75)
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
    var size: CGFloat = 50

    @State private var loadedImage: UIImage?
    @State private var attemptedURL: String?

    private var cornerRadius: CGFloat { size * 0.225 }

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
                        colors: [Color.white.opacity(0.60), Color.white.opacity(0.14)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.9
                )
            }
            .shadow(color: Color.black.opacity(0.22), radius: 6, x: 0, y: 3)

            if status == .deletedGlobally || status == .deletedInRUAvailableUS {
                Circle()
                    .fill(status == .deletedGlobally ? Color.red : Color.orange)
                    .frame(width: max(12, size * 0.26), height: max(12, size * 0.26))
                    .overlay {
                        Image(systemName: status == .deletedGlobally ? "archivebox.fill" : "globe")
                            .font(.system(size: max(7, size * 0.14), weight: .bold))
                            .foregroundStyle(.white)
                    }
                    .overlay {
                        Circle().strokeBorder(Color.white.opacity(0.85), lineWidth: 1.2)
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
                colors: [Color.white.opacity(0.35), Color.clear],
                startPoint: .top,
                endPoint: .center
            )
            if let symbol = style.symbol {
                Image(systemName: symbol)
                    .font(.system(size: size * 0.42, weight: .semibold))
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.2), radius: 2, y: 1)
            } else {
                Text(style.monogram)
                    .font(.system(size: size * 0.36, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.2), radius: 2, y: 1)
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
            return FallbackVisual(colors: [Color(red: 0.10, green: 0.68, blue: 0.35), Color(red: 0.04, green: 0.45, blue: 0.28)], symbol: "building.columns.fill", monogram: monogram)
        }
        if lower.contains("т-банк") || lower.contains("тинькофф") || lower.contains("т-инвест") || lower.contains("т-бизнес") {
            return FallbackVisual(colors: [Color(red: 0.98, green: 0.80, blue: 0.14), Color(red: 0.86, green: 0.58, blue: 0.06)], symbol: "creditcard.fill", monogram: monogram)
        }
        if lower.contains("альфа") {
            return FallbackVisual(colors: [Color(red: 0.92, green: 0.18, blue: 0.18), Color(red: 0.64, green: 0.08, blue: 0.14)], symbol: "banknote.fill", monogram: monogram)
        }
        if lower.contains("втб") || lower.contains("газпром") || lower.contains("открытие") || lower.contains("псб") || lower.contains("банк") {
            return FallbackVisual(colors: [Color(red: 0.12, green: 0.45, blue: 0.92), Color(red: 0.08, green: 0.24, blue: 0.68)], symbol: "building.columns.fill", monogram: monogram)
        }
        if lower.contains("яндекс") {
            return FallbackVisual(colors: [Color(red: 0.96, green: 0.24, blue: 0.20), Color(red: 0.98, green: 0.64, blue: 0.12)], symbol: nil, monogram: "Я")
        }
        if lower.contains("vpn") || lower.contains("amnezia") || lower.contains("wireguard") || lower.contains("adguard") {
            return FallbackVisual(colors: [Color(red: 0.15, green: 0.72, blue: 0.78), Color(red: 0.12, green: 0.38, blue: 0.74)], symbol: "shield.lefthalf.filled", monogram: monogram)
        }
        if lower.contains("2гис") || lower.contains("карт") || lower.contains("навигатор") {
            return FallbackVisual(colors: [Color(red: 0.24, green: 0.74, blue: 0.34), Color(red: 0.10, green: 0.52, blue: 0.62)], symbol: "map.fill", monogram: monogram)
        }

        let palettes: [[Color]] = [
            [Color(red: 0.20, green: 0.54, blue: 0.98), Color(red: 0.36, green: 0.30, blue: 0.92)],
            [Color(red: 0.14, green: 0.72, blue: 0.80), Color(red: 0.12, green: 0.46, blue: 0.82)],
            [Color(red: 0.58, green: 0.34, blue: 0.96), Color(red: 0.84, green: 0.26, blue: 0.64)],
            [Color(red: 0.95, green: 0.48, blue: 0.22), Color(red: 0.86, green: 0.22, blue: 0.44)],
            [Color(red: 0.16, green: 0.68, blue: 0.54), Color(red: 0.10, green: 0.44, blue: 0.58)]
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
