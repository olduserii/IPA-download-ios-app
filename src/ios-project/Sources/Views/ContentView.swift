import SwiftUI

struct ContentView: View {
    @EnvironmentObject var controller: VaultController

    var body: some View {
        TabView(selection: $controller.selectedTab) {
            PopularAppsView()
                .tabItem {
                    Label("Популярные", systemImage: "sparkles.rectangle.stack.fill")
                }
                .tag(0)

            DeletedExtractorView()
                .tabItem {
                    Label("Удалённые", systemImage: "archivebox.fill")
                }
                .tag(1)

            CatalogSearchView()
                .tabItem {
                    Label("Поиск", systemImage: "magnifyingglass")
                }
                .tag(2)

            DownloadsLibraryView()
                .tabItem {
                    Label("Файлы IPA", systemImage: "doc.zipper")
                }
                .tag(3)

            AccountAnisetteView()
                .tabItem {
                    Label("Аккаунт", systemImage: "person.badge.key.fill")
                }
                .tag(4)
        }
        .tint(.blue)
    }
}
