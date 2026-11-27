import SwiftUI

struct CatalogSearchView: View {
    @EnvironmentObject var controller: VaultController

    var body: some View {
        NavigationStack {
            ZStack {
                LiquidGlassBackground()

                ScrollView {
                    LazyVStack(spacing: 14) {
                        searchBarCard

                        if controller.isSearching {
                            HStack(spacing: 10) {
                                ProgressView()
                                Text("Поиск в App Store (\(controller.searchCountry.uppercased()))…")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity)
                            .liquidGlassCard(cornerRadius: 20, padding: 20)
                        } else if controller.searchResults.isEmpty {
                            VStack(spacing: 10) {
                                Image(systemName: "magnifyingglass.circle")
                                    .font(.largeTitle)
                                    .foregroundStyle(.secondary)
                                Text(controller.searchQuery.isEmpty ? "Поиск по App Store" : "Ничего не найдено")
                                    .font(.headline)
                                Text(controller.searchQuery.isEmpty
                                     ? "Введите название приложения или Bundle ID. Для удалённых из App Store приложений используйте вкладку «Популярные» или поиск по ID на вкладке «Удалённые»."
                                     : "Попробуйте переключить регион на US или найти приложение в списке .txt.")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .multilineTextAlignment(.center)
                            }
                            .frame(maxWidth: .infinity)
                            .liquidGlassCard(cornerRadius: 22, padding: 24)
                        } else {
                            ForEach(controller.searchResults) { item in
                                Button {
                                    controller.selectFromSearch(item)
                                } label: {
                                    HStack(spacing: 13) {
                                        AppIconView(
                                            urlString: item.bestIconURL,
                                            appName: item.trackName,
                                            appID: String(item.trackId),
                                            status: controller.searchCountry == "ru" ? .availableRU : .deletedInRUAvailableUS,
                                            size: 54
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

                                        Spacer(minLength: 4)

                                        Image(systemName: "arrow.down.circle.fill")
                                            .font(.title2)
                                            .symbolRenderingMode(.hierarchical)
                                            .foregroundStyle(.blue)
                                    }
                                }
                                .buttonStyle(.plain)
                                .liquidGlassCard(cornerRadius: 20, padding: 12)
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 28)
                }
            }
            .navigationTitle("Поиск App Store")
            .navigationBarTitleDisplayMode(.large)
            .toolbarBackground(.ultraThinMaterial, for: .navigationBar)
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
                    }
                    .buttonStyle(.plain)
                }
            }

            HStack(spacing: 8) {
                Text("Витрина:")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)

                LiquidGlassFilterChip(
                    title: "Россия (RU)",
                    tint: .blue,
                    isSelected: controller.searchCountry == "ru"
                ) {
                    controller.searchCountry = "ru"
                    controller.searchCatalog()
                }

                LiquidGlassFilterChip(
                    title: "США (US)",
                    tint: .indigo,
                    isSelected: controller.searchCountry == "us"
                ) {
                    controller.searchCountry = "us"
                    controller.searchCatalog()
                }

                Spacer()
            }
        }
        .liquidGlassCard(cornerRadius: 22, tint: .blue, padding: 14)
    }
}
