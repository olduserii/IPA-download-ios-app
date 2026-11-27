import SwiftUI

struct ContentView: View {
    @EnvironmentObject var controller: VaultController

    var body: some View {
        // Native SwiftUI TabView compiled against Xcode 26 / iOS 26 SDK:
        // 1) Renders Apple's real optical Liquid Glass floating lens tab bar
        //    (magnifying distortion, chromatic edge refraction, fluid finger-drag bubble).
        // 2) Keeps every tab's NavigationStack, scroll position, and filters alive across tab switches.
        TabView(selection: $controller.selectedTab) {
            PopularAppsView()
                .tabItem {
                    Label("Списки", systemImage: "square.stack.fill")
                }
                .tag(0)

            DeletedExtractorView()
                .tabItem {
                    Label("По ID", systemImage: "archivebox.fill")
                }
                .tag(1)

            CatalogSearchView()
                .tabItem {
                    Label("Поиск", systemImage: "magnifyingglass")
                }
                .tag(2)

            DownloadsLibraryView()
                .tabItem {
                    Label("IPA", systemImage: "doc.zipper")
                }
                .badge(controller.downloads.count)
                .tag(3)

            AccountAnisetteView()
                .tabItem {
                    Label(
                        "Вход",
                        systemImage: controller.isAuthenticated
                            ? "person.crop.circle.fill"
                            : "person.crop.circle"
                    )
                }
                .tag(4)
        }
        .tint(.blue)
    }
}
