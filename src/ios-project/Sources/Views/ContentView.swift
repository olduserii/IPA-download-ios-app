import SwiftUI

struct ContentView: View {
    @EnvironmentObject var controller: VaultController
    @Environment(\.colorScheme) private var colorScheme
    @Namespace private var tabGlassNamespace

    private struct TabItemMeta: Identifiable {
        let id: Int
        let title: String
        let icon: String
    }

    private let tabs: [TabItemMeta] = [
        TabItemMeta(id: 0, title: "Списки", icon: "sparkles.rectangle.stack.fill"),
        TabItemMeta(id: 1, title: "По ID", icon: "archivebox.fill"),
        TabItemMeta(id: 2, title: "Поиск", icon: "magnifyingglass"),
        TabItemMeta(id: 3, title: "IPA", icon: "doc.zipper"),
        TabItemMeta(id: 4, title: "Вход", icon: "person.badge.key.fill")
    ]

    var body: some View {
        ZStack(alignment: .bottom) {
            Group {
                switch controller.selectedTab {
                case 0:
                    PopularAppsView()
                case 1:
                    DeletedExtractorView()
                case 2:
                    CatalogSearchView()
                case 3:
                    DownloadsLibraryView()
                default:
                    AccountAnisetteView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            floatingLiquidGlassTabBar
                .padding(.horizontal, 14)
                .padding(.bottom, 6)
        }
        .ignoresSafeArea(.keyboard, edges: .bottom)
        .tint(.blue)
    }

    private var floatingLiquidGlassTabBar: some View {
        HStack(spacing: 4) {
            ForEach(tabs) { tab in
                let isSelected = controller.selectedTab == tab.id
                Button {
                    withAnimation(.spring(response: 0.34, dampingFraction: 0.78)) {
                        controller.selectedTab = tab.id
                    }
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: tab.icon)
                            .font(.system(size: 18, weight: isSelected ? .bold : .medium))
                            .symbolRenderingMode(.hierarchical)
                        Text(tab.title)
                            .font(.system(size: 10, weight: isSelected ? .bold : .medium))
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }
                    .foregroundStyle(isSelected ? Color.white : Color.primary.opacity(0.72))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background {
                        if isSelected {
                            Capsule()
                                .fill(
                                    LinearGradient(
                                        colors: [
                                            Color(red: 0.14, green: 0.56, blue: 1.0),
                                            Color(red: 0.24, green: 0.38, blue: 0.98)
                                        ],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                                .overlay {
                                    Capsule()
                                        .fill(
                                            LinearGradient(
                                                colors: [Color.white.opacity(0.38), Color.clear],
                                                startPoint: .top,
                                                endPoint: .center
                                            )
                                        )
                                }
                                .overlay {
                                    Capsule()
                                        .strokeBorder(Color.white.opacity(0.65), lineWidth: 1.0)
                                }
                                .shadow(color: Color.blue.opacity(0.45), radius: 10, y: 3)
                                .matchedGeometryEffect(id: "liquidGlassActiveTab", in: tabGlassNamespace)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(6)
        .background {
            ZStack {
                Capsule().fill(.ultraThinMaterial)
                Capsule().fill(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(colorScheme == .dark ? 0.22 : 0.72),
                            Color.white.opacity(colorScheme == .dark ? 0.04 : 0.20),
                            Color.cyan.opacity(colorScheme == .dark ? 0.10 : 0.08)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            }
        }
        .overlay {
            Capsule()
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(colorScheme == .dark ? 0.68 : 0.95),
                            Color.white.opacity(colorScheme == .dark ? 0.16 : 0.35),
                            Color.cyan.opacity(colorScheme == .dark ? 0.34 : 0.22)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.2
                )
        }
        .shadow(
            color: Color.black.opacity(colorScheme == .dark ? 0.45 : 0.16),
            radius: 20,
            x: 0,
            y: 10
        )
    }
}
