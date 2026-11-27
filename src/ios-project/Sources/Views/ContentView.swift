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
        TabItemMeta(id: 0, title: "Списки", icon: "square.stack.fill"),
        TabItemMeta(id: 1, title: "По ID", icon: "archivebox.fill"),
        TabItemMeta(id: 2, title: "Поиск", icon: "magnifyingglass"),
        TabItemMeta(id: 3, title: "IPA", icon: "doc.zipper"),
        TabItemMeta(id: 4, title: "Вход", icon: "person.fill")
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

            floatingClearGlassTabBar
                .padding(.horizontal, 16)
                .padding(.bottom, 6)
        }
        .ignoresSafeArea(.keyboard, edges: .bottom)
        .tint(.blue)
    }

    @ViewBuilder
    private var floatingClearGlassTabBar: some View {
        let content = HStack(spacing: 2) {
            ForEach(tabs) { tab in
                let isSelected = controller.selectedTab == tab.id
                Button {
                    withAnimation(.spring(response: 0.30, dampingFraction: 0.82)) {
                        controller.selectedTab = tab.id
                    }
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: tab.icon)
                            .font(.system(size: 18, weight: isSelected ? .semibold : .regular))
                        Text(tab.title)
                            .font(.system(size: 10, weight: isSelected ? .semibold : .medium))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .foregroundStyle(isSelected ? Color.blue : Color.primary.opacity(0.68))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background {
                        if isSelected {
                            Capsule()
                                .fill(
                                    colorScheme == .dark
                                        ? Color.white.opacity(0.13)
                                        : Color.black.opacity(0.07)
                                )
                                .overlay {
                                    Capsule().strokeBorder(
                                        colorScheme == .dark
                                            ? Color.white.opacity(0.24)
                                            : Color.white.opacity(0.85),
                                        lineWidth: 0.7
                                    )
                                }
                                .matchedGeometryEffect(id: "clearGlassActiveTab", in: tabGlassNamespace)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(5)

        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            content
                .glassEffect(.regular, in: Capsule())
        } else {
            clearGlassCapsuleChrome(content)
        }
        #else
        clearGlassCapsuleChrome(content)
        #endif
    }

    private func clearGlassCapsuleChrome<V: View>(_ content: V) -> some View {
        content
            .background {
                ZStack {
                    Capsule().fill(.ultraThinMaterial)
                    Capsule().fill(
                        colorScheme == .dark
                            ? Color.white.opacity(0.04)
                            : Color.white.opacity(0.55)
                    )
                }
            }
            .overlay {
                Capsule().strokeBorder(
                    LinearGradient(
                        colors: colorScheme == .dark
                            ? [Color.white.opacity(0.32), Color.white.opacity(0.08), Color.white.opacity(0.20)]
                            : [Color.white.opacity(0.95), Color.black.opacity(0.08), Color.white.opacity(0.80)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.85
                )
            }
            .shadow(
                color: Color.black.opacity(colorScheme == .dark ? 0.45 : 0.12),
                radius: 16,
                x: 0,
                y: 8
            )
    }
}
