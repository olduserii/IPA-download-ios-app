import SwiftUI
import UIKit
import ImageIO

// MARK: - Minimalist Native iOS Canvas (Zero GPU Blur Overhead — 120fps ProMotion Ready)
struct LiquidGlassBackground: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Group {
            if colorScheme == .dark {
                LinearGradient(
                    colors: [
                        Color(red: 0.05, green: 0.05, blue: 0.07),
                        Color.black
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            } else {
                Color(uiColor: .systemGroupedBackground)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

// MARK: - Native iOS 26 Navigation Chrome Helper
struct LiquidGlassNavigationBarModifier: ViewModifier {
    func body(content: Content) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            content
        } else {
            content.toolbarBackground(.ultraThinMaterial, for: .navigationBar)
        }
        #else
        content.toolbarBackground(.ultraThinMaterial, for: .navigationBar)
        #endif
    }
}

extension View {
    func liquidGlassScreenBackground() -> some View {
        self.background(LiquidGlassBackground())
    }

    func liquidGlassNavigationBar() -> some View {
        self.modifier(LiquidGlassNavigationBarModifier())
    }
}

// MARK: - Native iOS 26 GlassEffectContainer Wrapper (Optical Blending & Morphing)
struct LiquidGlassGroup<Content: View>: View {
    var spacing: CGFloat = 8
    let content: () -> Content

    init(spacing: CGFloat = 8, @ViewBuilder content: @escaping () -> Content) {
        self.spacing = spacing
        self.content = content
    }

    var body: some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) {
                content()
            }
        } else {
            content()
        }
        #else
        content()
        #endif
    }
}

// MARK: - Crystal-Clear Native Liquid Glass Card (Apple iOS 26 Optical Refraction)
struct LiquidGlassCardModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    var cornerRadius: CGFloat = 20
    var tint: Color = .clear
    var padding: CGFloat = 14

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            content
                .padding(padding)
                .glassEffect(Glass.regular, in: shape)
        } else {
            clearGlassBody(content: content, shape: shape)
        }
        #else
        clearGlassBody(content: content, shape: shape)
        #endif
    }

    @ViewBuilder
    private func clearGlassBody(content: Content, shape: RoundedRectangle) -> some View {
        content
            .padding(padding)
            .background {
                ZStack {
                    shape.fill(.ultraThinMaterial)
                    shape.fill(
                        colorScheme == .dark
                            ? Color.white.opacity(0.03)
                            : Color.white.opacity(0.55)
                    )
                }
            }
            .overlay {
                shape.strokeBorder(
                    LinearGradient(
                        colors: colorScheme == .dark
                            ? [Color.white.opacity(0.24), Color.white.opacity(0.06), Color.white.opacity(0.14)]
                            : [Color.white.opacity(0.95), Color.black.opacity(0.06), Color.white.opacity(0.75)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.75
                )
            }
    }
}

extension View {
    func liquidGlassCard(
        cornerRadius: CGFloat = 20,
        tint: Color = .clear,
        padding: CGFloat = 14
    ) -> some View {
        modifier(LiquidGlassCardModifier(cornerRadius: cornerRadius, tint: tint, padding: padding))
    }
}

// MARK: - Minimalist Transparent Glass Badge & Full-Area Tappable Interactive Filter Chip
struct LiquidGlassBadge: View {
    @Environment(\.colorScheme) private var colorScheme
    let text: String
    var icon: String? = nil
    var tint: Color = .secondary
    var isSolid: Bool = false

    var body: some View {
        HStack(spacing: 4) {
            if let icon {
                Image(systemName: icon)
                    .font(.system(size: 9, weight: .semibold))
            }
            Text(text)
                .font(.caption2.weight(.medium))
                .lineLimit(1)
        }
        .foregroundStyle(isSolid ? Color.white : tint)
        .padding(.horizontal, 8)
        .padding(.vertical, 3.5)
        .background {
            Capsule().fill(
                isSolid
                    ? tint
                    : tint.opacity(colorScheme == .dark ? 0.14 : 0.10)
            )
        }
        .overlay {
            Capsule().strokeBorder(
                tint.opacity(isSolid ? 0.35 : (colorScheme == .dark ? 0.28 : 0.20)),
                lineWidth: 0.6
            )
        }
    }
}

struct LiquidGlassChipButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(Capsule())
            .opacity(configuration.isPressed ? 0.80 : 1.0)
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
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
        let label = HStack(spacing: 5) {
            if let icon {
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .semibold))
            }
            Text(title)
                .font(.caption.weight(.semibold))
                .lineLimit(1)
            if let count {
                Text("\(count)")
                    .font(.caption2.monospacedDigit().weight(.semibold))
                    .foregroundStyle(isSelected ? Color.white.opacity(0.92) : Color.secondary)
            }
        }
        .foregroundStyle(isSelected ? Color.white : Color.primary)
        .padding(.horizontal, 13)
        .padding(.vertical, 8)
        .frame(minHeight: 34)
        .contentShape(Capsule())

        Button(action: action) {
            #if compiler(>=6.2)
            if #available(iOS 26.0, *) {
                let chipGlass: Glass = isSelected
                    ? Glass.regular.tint(tint).interactive()
                    : Glass.regular.interactive()
                label
                    .glassEffect(chipGlass, in: Capsule())
                    .contentShape(Capsule())
            } else {
                fallbackChip(label)
            }
            #else
            fallbackChip(label)
            #endif
        }
        .buttonStyle(LiquidGlassChipButtonStyle())
    }

    private func fallbackChip<V: View>(_ label: V) -> some View {
        label
            .background {
                if isSelected {
                    Capsule().fill(tint)
                } else {
                    ZStack {
                        Capsule().fill(.ultraThinMaterial)
                        Capsule().fill(colorScheme == .dark ? Color.white.opacity(0.04) : Color.white.opacity(0.60))
                    }
                }
            }
            .overlay {
                Capsule().strokeBorder(
                    isSelected
                        ? Color.white.opacity(0.32)
                        : (colorScheme == .dark ? Color.white.opacity(0.18) : Color.black.opacity(0.08)),
                    lineWidth: 0.75
                )
            }
            .contentShape(Capsule())
    }
}

// MARK: - Full-Area Edge-to-Edge Tappable Interactive Liquid Glass Buttons
struct LiquidGlassPrimaryButtonStyle: ButtonStyle {
    var tint: Color = .blue

    @ViewBuilder
    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        let base = configuration.label
            .font(.subheadline.weight(.semibold))
            .lineLimit(1)
            .minimumScaleFactor(0.82)
            .foregroundStyle(.white)
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .frame(maxWidth: .infinity, minHeight: 44)
            .contentShape(shape)

        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            base
                .glassEffect(Glass.regular.tint(tint).interactive(), in: shape)
                .contentShape(shape)
                .opacity(configuration.isPressed ? 0.86 : 1.0)
        } else {
            fallbackBody(base, shape: shape, isPressed: configuration.isPressed)
        }
        #else
        fallbackBody(base, shape: shape, isPressed: configuration.isPressed)
        #endif
    }

    private func fallbackBody<V: View>(_ base: V, shape: RoundedRectangle, isPressed: Bool) -> some View {
        base
            .background {
                ZStack {
                    shape.fill(tint)
                    shape.fill(
                        LinearGradient(
                            colors: [Color.white.opacity(0.22), Color.clear],
                            startPoint: .top,
                            endPoint: .center
                        )
                    )
                }
            }
            .overlay {
                shape.strokeBorder(Color.white.opacity(0.28), lineWidth: 0.75)
            }
            .contentShape(shape)
            .opacity(isPressed ? 0.82 : 1.0)
            .scaleEffect(isPressed ? 0.98 : 1.0)
            .animation(.easeOut(duration: 0.14), value: isPressed)
    }
}

struct LiquidGlassSecondaryButtonStyle: ButtonStyle {
    @Environment(\.colorScheme) private var colorScheme
    var tint: Color = .primary

    @ViewBuilder
    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        let base = configuration.label
            .font(.subheadline.weight(.semibold))
            .lineLimit(1)
            .minimumScaleFactor(0.82)
            .foregroundStyle(tint)
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .frame(maxWidth: .infinity, minHeight: 44)
            .contentShape(shape)

        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            base
                .glassEffect(Glass.regular.interactive(), in: shape)
                .contentShape(shape)
                .opacity(configuration.isPressed ? 0.84 : 1.0)
        } else {
            fallbackBody(base, shape: shape, isPressed: configuration.isPressed)
        }
        #else
        fallbackBody(base, shape: shape, isPressed: configuration.isPressed)
        #endif
    }

    private func fallbackBody<V: View>(_ base: V, shape: RoundedRectangle, isPressed: Bool) -> some View {
        base
            .background {
                ZStack {
                    shape.fill(.ultraThinMaterial)
                    shape.fill(colorScheme == .dark ? Color.white.opacity(0.05) : Color.white.opacity(0.65))
                }
            }
            .overlay {
                shape.strokeBorder(
                    colorScheme == .dark ? Color.white.opacity(0.20) : Color.black.opacity(0.08),
                    lineWidth: 0.75
                )
            }
            .contentShape(shape)
            .opacity(isPressed ? 0.78 : 1.0)
            .scaleEffect(isPressed ? 0.98 : 1.0)
            .animation(.easeOut(duration: 0.14), value: isPressed)
    }
}

/// Full-capsule tappable action button (e.g., version "Скачать" pills)
struct LiquidGlassCapsuleButtonStyle: ButtonStyle {
    var tint: Color = .blue

    @ViewBuilder
    func makeBody(configuration: Configuration) -> some View {
        let base = configuration.label
            .font(.caption.weight(.semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .frame(minHeight: 34)
            .contentShape(Capsule())

        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            base
                .glassEffect(Glass.regular.tint(tint).interactive(), in: Capsule())
                .contentShape(Capsule())
                .opacity(configuration.isPressed ? 0.84 : 1.0)
        } else {
            base
                .background(Capsule().fill(tint))
                .contentShape(Capsule())
                .opacity(configuration.isPressed ? 0.80 : 1.0)
                .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
                .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
        }
        #else
        base
            .background(Capsule().fill(tint))
            .contentShape(Capsule())
            .opacity(configuration.isPressed ? 0.80 : 1.0)
            .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
        #endif
    }
}

/// Edge-to-edge tappable glass row card style (fixes taps near card padding/edges)
struct LiquidGlassCardButtonStyle: ButtonStyle {
    var cornerRadius: CGFloat = 18

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        configuration.label
            .contentShape(shape)
            .opacity(configuration.isPressed ? 0.82 : 1.0)
            .scaleEffect(configuration.isPressed ? 0.985 : 1.0)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

// MARK: - Clear Glass Input Row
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
        let inner = HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)
                .frame(width: 18)
            content
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(minHeight: 44)
        .contentShape(shape)

        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            inner
                .glassEffect(Glass.regular, in: shape)
        } else {
            fallbackRow(inner, shape: shape)
        }
        #else
        fallbackRow(inner, shape: shape)
        #endif
    }

    private func fallbackRow<V: View>(_ inner: V, shape: RoundedRectangle) -> some View {
        inner
            .background {
                ZStack {
                    shape.fill(.ultraThinMaterial)
                    shape.fill(colorScheme == .dark ? Color.white.opacity(0.04) : Color.white.opacity(0.65))
                }
            }
            .overlay {
                shape.strokeBorder(
                    colorScheme == .dark ? Color.white.opacity(0.16) : Color.black.opacity(0.08),
                    lineWidth: 0.75
                )
            }
    }
}

// MARK: - Disk + Memory ImageIO-Downsampled Icon Loader (120fps Scroll)
final class AppIconPipeline {
    static let shared = AppIconPipeline()

    private let memCache = NSCache<NSString, UIImage>()
    private let diskDir: URL
    private let session: URLSession
    private let lock = NSLock()
    private var inFlight: [String: Task<UIImage?, Never>] = [:]

    private init() {
        memCache.countLimit = 500
        memCache.totalCostLimit = 48 * 1024 * 1024

        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        diskDir = caches.appendingPathComponent("IPAVaultIcons", isDirectory: true)
        try? FileManager.default.createDirectory(at: diskDir, withIntermediateDirectories: true)

        let config = URLSessionConfiguration.default
        config.urlCache = nil
        config.timeoutIntervalForRequest = 10
        config.httpMaximumConnectionsPerHost = 6
        session = URLSession(configuration: config)
    }

    func cachedMemoryImage(for urlString: String) -> UIImage? {
        memCache.object(forKey: urlString as NSString)
    }

    private func diskFileURL(for urlString: String) -> URL {
        var hash: UInt64 = 14695981039346656037
        for byte in urlString.utf8 {
            hash ^= UInt64(byte)
            hash &*= 1099511628211
        }
        return diskDir.appendingPathComponent(String(hash, radix: 16) + ".img")
    }

    private static func downsample(data: Data, maxPixelSize: Int = 144) -> UIImage? {
        let cfData = data as CFData
        guard let source = CGImageSourceCreateWithData(cfData, nil) else {
            return UIImage(data: data)
        }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize
        ]
        if let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) {
            return UIImage(cgImage: cgImage)
        }
        return UIImage(data: data)
    }

    func load(urlString: String) async -> UIImage? {
        if let mem = cachedMemoryImage(for: urlString) {
            return mem
        }

        let existingTask: Task<UIImage?, Never>? = {
            lock.lock()
            defer { lock.unlock() }
            return inFlight[urlString]
        }()
        if let existingTask {
            return await existingTask.value
        }

        let task = Task.detached(priority: .utility) { [weak self] () -> UIImage? in
            guard let self else { return nil }
            let fileURL = self.diskFileURL(for: urlString)
            if let diskData = try? Data(contentsOf: fileURL),
               let img = Self.downsample(data: diskData) {
                self.memCache.setObject(img, forKey: urlString as NSString)
                return img
            }
            guard let url = URL(string: urlString) else { return nil }
            do {
                let (data, response) = try await self.session.data(from: url)
                guard let http = response as? HTTPURLResponse,
                      (200..<300).contains(http.statusCode),
                      let img = Self.downsample(data: data) else {
                    return nil
                }
                try? data.write(to: fileURL, options: .atomic)
                self.memCache.setObject(img, forKey: urlString as NSString)
                return img
            } catch {
                return nil
            }
        }

        lock.lock()
        inFlight[urlString] = task
        lock.unlock()

        let result = await task.value

        lock.lock()
        inFlight.removeValue(forKey: urlString)
        lock.unlock()

        return result
    }
}

struct AppIconView: View {
    let urlString: String?
    let appName: String
    let appID: String
    var status: AppAvailabilityStatus = .unchecked
    var size: CGFloat = 46

    @State private var loadedImage: UIImage?

    private var cornerRadius: CGFloat { size * 0.23 }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let currentImage: UIImage? = {
            if let loaded = loadedImage { return loaded }
            if let urlString {
                return AppIconPipeline.shared.cachedMemoryImage(for: urlString)
            }
            return nil
        }()

        ZStack(alignment: .bottomTrailing) {
            Group {
                if let image = currentImage {
                    Image(uiImage: image)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                } else {
                    placeholderIcon
                }
            }
            .frame(width: size, height: size)
            .clipShape(shape)
            .overlay {
                shape.strokeBorder(Color.white.opacity(0.18), lineWidth: 0.6)
            }

            if status == .deletedGlobally || status == .deletedInRUAvailableUS {
                Circle()
                    .fill(status == .deletedGlobally ? Color.red : Color.orange)
                    .frame(width: 12, height: 12)
                    .overlay {
                        Circle().strokeBorder(Color(uiColor: .systemBackground), lineWidth: 1.5)
                    }
                    .offset(x: 2, y: 2)
            }
        }
        .task(id: urlString) {
            guard let urlString, !urlString.isEmpty else {
                loadedImage = nil
                return
            }
            if let cached = AppIconPipeline.shared.cachedMemoryImage(for: urlString) {
                loadedImage = cached
                return
            }
            let image = await AppIconPipeline.shared.load(urlString: urlString)
            if !Task.isCancelled, self.urlString == urlString {
                loadedImage = image
            }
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
            if let symbol = style.symbol {
                Image(systemName: symbol)
                    .font(.system(size: size * 0.40, weight: .semibold))
                    .foregroundStyle(.white)
            } else {
                Text(style.monogram)
                    .font(.system(size: size * 0.36, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
            }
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
            return FallbackVisual(colors: [Color(red: 0.12, green: 0.66, blue: 0.34), Color(red: 0.06, green: 0.48, blue: 0.28)], symbol: "building.columns.fill", monogram: monogram)
        }
        if lower.contains("т-банк") || lower.contains("тинькофф") {
            return FallbackVisual(colors: [Color(red: 0.96, green: 0.78, blue: 0.14), Color(red: 0.84, green: 0.60, blue: 0.08)], symbol: "creditcard.fill", monogram: monogram)
        }
        if lower.contains("альфа") {
            return FallbackVisual(colors: [Color(red: 0.88, green: 0.18, blue: 0.18), Color(red: 0.66, green: 0.10, blue: 0.14)], symbol: "banknote.fill", monogram: monogram)
        }
        if lower.contains("втб") || lower.contains("газпром") || lower.contains("совком") || lower.contains("банк") {
            return FallbackVisual(colors: [Color(red: 0.14, green: 0.44, blue: 0.88), Color(red: 0.09, green: 0.28, blue: 0.68)], symbol: "building.columns.fill", monogram: monogram)
        }
        if lower.contains("авито") || lower.contains("au.ru") {
            return FallbackVisual(colors: [Color(red: 0.16, green: 0.62, blue: 0.96), Color(red: 0.12, green: 0.44, blue: 0.82)], symbol: "bag.fill", monogram: monogram)
        }
        if lower.contains("макс") || lower.contains("max") {
            return FallbackVisual(colors: [Color(red: 0.38, green: 0.34, blue: 0.92), Color(red: 0.24, green: 0.22, blue: 0.72)], symbol: "message.fill", monogram: monogram)
        }

        let palettes: [[Color]] = [
            [Color(white: 0.28), Color(white: 0.18)],
            [Color(red: 0.18, green: 0.46, blue: 0.84), Color(red: 0.14, green: 0.32, blue: 0.66)],
            [Color(red: 0.20, green: 0.56, blue: 0.58), Color(red: 0.14, green: 0.40, blue: 0.46)],
            [Color(red: 0.36, green: 0.36, blue: 0.48), Color(red: 0.24, green: 0.24, blue: 0.34)]
        ]
        let hash = abs(appID.hashValue)
        return FallbackVisual(colors: palettes[hash % palettes.count], symbol: nil, monogram: monogram)
    }
}

// MARK: - Availability & Account Ownership Badge Styling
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
        case .unchecked: return "circle"
        case .checking: return "arrow.triangle.2.circlepath"
        case .availableRU: return "checkmark.circle.fill"
        case .deletedInRUAvailableUS: return "globe"
        case .deletedGlobally: return "archivebox.fill"
        }
    }
}

extension AccountOwnershipStatus {
    var badgeTint: Color {
        switch self {
        case .unchecked: return .secondary
        case .checking: return .blue
        case .owned: return .green
        case .notOwned: return .red
        case .unavailable: return .secondary
        }
    }

    var badgeIcon: String {
        switch self {
        case .unchecked: return "circle"
        case .checking: return "arrow.triangle.2.circlepath"
        case .owned: return "checkmark.seal.fill"
        case .notOwned: return "lock.fill"
        case .unavailable: return "questionmark.circle"
        }
    }
}
