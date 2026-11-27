import SwiftUI

struct CatalogSearchView: View {
    @EnvironmentObject var controller: VaultController

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 12) {
                    searchBarCard

                    if controller.isSearching {
                        HStack(spacing: 10) {
                            ProgressView()
                            Text("Поиск в App Store (\(controller.searchCountry.uppercased()))…")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        .liquidGlassCard(cornerRadius: 20, padding: 18)
                    } else if controller.searchResults.isEmpty {
                        VStack(spacing: 10) {
                            Image(systemName: "magnifyingglass.circle")
                                .font(.largeTitle)
                                .foregroundStyle(.secondary)
                            Text(controller.searchQuery.isEmpty ? "Поиск по App Store" : "Ничего не найдено")
                                .font(.headline)
                            Text(controller.searchQuery.isEmpty
                                 ? "Введите название приложения или Bundle ID. Удалённые приложения и банки сразу доступны на вкладке «Списки» → «RU Топ»."
                                 : "Попробуйте переключить витрину на US или найти приложение в списке .txt.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                        .liquidGlassCard(cornerRadius: 22, padding: 22)
                    } else {
                        ForEach(controller.searchResults) { item in
                            Button {
                                controller.selectFromSearch(item)
                            } label: {
                                HStack(spacing: 12) {
                                    AppIconView(
                                        urlString: item.bestIconURL,
                                        appName: item.trackName,
                                        appID: String(item.trackId),
                                        status: controller.searchCountry == "ru" ? .availableRU : .deletedInRUAvailableUS,
                                        size: 50
                                    )

                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(item.trackName)
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(.primary)
                                            .lineLimit(1)

                                        if let bundle = item.bundleId {
                                            Text(bundle)
                                                .font(.caption2.monospaced())
                                                .foregroundStyle(.secondary)
                                                .lineLimit(1)
                                        }

                                        HStack(spacing: 6) {
                                            LiquidGlassBadge(
                                                text: "ID \(item.trackId)",
                                                tint: .blue
                                            )
                                            if let ver = item.version {
                                                LiquidGlassBadge(text: "v\(ver)", tint: .teal)
                                            }
                                            if let minOS = item.minimumOsVersion {
                                                LiquidGlassBadge(text: "iOS \(minOS)+", tint: .purple)
                                            }
                                        }
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)

                                    Image(systemName: "chevron.right")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(.tertiary)
                                }
                                .liquidGlassCard(cornerRadius: 20, padding: 12)
                            }
                            .buttonStyle(LiquidGlassCardButtonStyle(cornerRadius: 20))
                        }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.top, 10)
                .padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.interactively)
            .liquidGlassScreenBackground()
            .navigationTitle("Поиск App Store")
            .navigationBarTitleDisplayMode(.inline)
            .liquidGlassNavigationBar()
        }
    }

    private var searchBarCard: some View {
        VStack(spacing: 10) {
            LiquidGlassInputRow(icon: "magnifyingglass") {
                TextField("Название приложения или Bundle ID…", text: $controller.searchQuery)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .onSubmit {
                        controller.searchCatalog()
                    }
                    .onChange(of: controller.searchQuery) { _ in
                        controller.searchCatalog()
                    }
                if !controller.searchQuery.isEmpty {
                    Button {
                        controller.searchQuery = ""
                        controller.searchResults = []
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                            .padding(6)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }

            ScrollView(.horizontal, showsIndicators: false) {
                LiquidGlassGroup(spacing: 8) {
                    HStack(spacing: 8) {
                        Text("Витрина:")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)

                        LiquidGlassFilterChip(
                            title: "Россия (RU)",
                            isSelected: controller.searchCountry == "ru"
                        ) {
                            controller.searchCountry = "ru"
                            controller.searchCatalog()
                        }

                        LiquidGlassFilterChip(
                            title: "США (US)",
                            isSelected: controller.searchCountry == "us"
                        ) {
                            controller.searchCountry = "us"
                            controller.searchCatalog()
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
        }
        .liquidGlassCard(cornerRadius: 20, padding: 12)
    }
}
