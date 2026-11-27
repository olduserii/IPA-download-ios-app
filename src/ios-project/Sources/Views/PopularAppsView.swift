import SwiftUI
import UniformTypeIdentifiers

struct PopularAppsView: View {
    @EnvironmentObject var controller: VaultController

    enum AvailabilityFilter: String, CaseIterable, Identifiable {
        case all = "Все"
        case ruTop = "Топ RU"
        case deletedOnly = "Удалённые"
        case deletedRU = "Нет в RU"
        case available = "В App Store"
        case unchecked = "Не проверены"

        var id: String { rawValue }
    }

    private struct ListStats {
        let total: Int
        let deleted: Int
        let deletedRU: Int
        let available: Int
    }

    @State private var selectedSource: CuratedListSource = .popular
    @State private var selectedFilter: AvailabilityFilter = .all
    @State private var selectedIOSMajor: Int? = nil
    @State private var searchText: String = ""
    @State private var showFileImporter: Bool = false
    @State private var showCustomEditor: Bool = false
    @State private var editorDraftText: String = ""

    private var baseItems: [CuratedAppEntry] {
        switch selectedSource {
        case .popular:
            return controller.popularApps
        case .custom:
            return controller.customApps
        case .byIOS:
            let withIOS = controller.customApps.filter { !$0.iosVersionMap.isEmpty }
            if let ios = selectedIOSMajor {
                return withIOS.filter { $0.iosVersionMap[ios] != nil }
            }
            return withIOS
        }
    }

    private func computeStats(for items: [CuratedAppEntry]) -> ListStats {
        var del = 0
        var delRU = 0
        var avail = 0
        for item in items {
            switch item.status {
            case .deletedGlobally: del += 1
            case .deletedInRUAvailableUS: delRU += 1
            case .availableRU: avail += 1
            case .unchecked, .checking: break
            }
        }
        return ListStats(total: items.count, deleted: del, deletedRU: delRU, available: avail)
    }

    private func computeFiltered(from items: [CuratedAppEntry]) -> [CuratedAppEntry] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        var filtered = items.filter { entry in
            switch selectedFilter {
            case .all:
                break
            case .ruTop:
                if !AppCatalogService.ruTopIDSet.contains(entry.id) { return false }
            case .deletedOnly:
                if entry.status != .deletedGlobally && entry.status != .deletedInRUAvailableUS { return false }
            case .deletedRU:
                if entry.status != .deletedInRUAvailableUS { return false }
            case .available:
                if entry.status != .availableRU { return false }
            case .unchecked:
                if entry.status != .unchecked && entry.status != .checking { return false }
            }

            guard !query.isEmpty else { return true }
            return entry.name.lowercased().contains(query)
                || entry.id.contains(query)
                || (entry.bundleID?.lowercased().contains(query) ?? false)
        }

        if selectedFilter == .ruTop {
            // If user is in Custom list where some Top 20 IDs aren't present, still preserve exact curated order
            filtered.sort {
                (AppCatalogService.ruTopOrder[$0.id] ?? Int.max) < (AppCatalogService.ruTopOrder[$1.id] ?? Int.max)
            }
        }

        return filtered
    }

    var body: some View {
        let items = baseItems
        let stats = computeStats(for: items)
        let displayed = computeFiltered(from: items)

        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 10) {
                    headerControlCard(stats: stats, isEmpty: items.isEmpty)
                    sourceAndFilterStrip
                    if selectedSource == .byIOS {
                        iosSelectorCard
                    }
                    if displayed.isEmpty {
                        emptyStateCard
                    } else {
                        ForEach(displayed) { entry in
                            let mappedVersionID: String = {
                                if selectedSource == .byIOS, let ios = selectedIOSMajor {
                                    return entry.iosVersionMap[ios] ?? ""
                                }
                                return ""
                            }()
                            PopularAppRowView(
                                entry: entry,
                                mappedVersionID: mappedVersionID
                            ) {
                                controller.openCuratedApp(entry, externalVersionID: mappedVersionID)
                            }
                        }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.top, 10)
                .padding(.bottom, 96)
            }
            .scrollDismissesKeyboard(.interactively)
            .liquidGlassScreenBackground()
            .navigationTitle("Списки .txt")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.ultraThinMaterial, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Menu {
                        Button {
                            controller.checkAvailabilityForSource(selectedSource, onlyUnchecked: false)
                        } label: {
                            Label("Проверить все на удаление", systemImage: "checkmark.shield")
                        }

                        Button {
                            controller.checkAvailabilityForSource(selectedSource, onlyUnchecked: true)
                        } label: {
                            Label("Проверить непроверенные", systemImage: "sparkles")
                        }

                        Divider()

                        Button {
                            controller.syncPopularListFromGitHub()
                        } label: {
                            Label("Обновить AppsList.txt с GitHub", systemImage: "arrow.triangle.2.circlepath")
                        }

                        Button {
                            showFileImporter = true
                        } label: {
                            Label("Импортировать файл .txt", systemImage: "doc.badge.plus")
                        }

                        Button {
                            editorDraftText = controller.customListRawText
                            showCustomEditor = true
                        } label: {
                            Label("Редактировать свой .txt", systemImage: "square.and.pencil")
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                            .font(.body.weight(.medium))
                    }
                }
            }
            .fileImporter(
                isPresented: $showFileImporter,
                allowedContentTypes: [.plainText, .text],
                allowsMultipleSelection: false
            ) { result in
                if case .success(let urls) = result, let first = urls.first {
                    controller.importCustomTxtFile(url: first)
                    selectedSource = .custom
                }
            }
            .sheet(isPresented: $showCustomEditor) {
                customTxtEditorSheet
            }
        }
    }

    // MARK: - Minimalist Glass Header & Stats
    private func headerControlCard(stats: ListStats, isEmpty: Bool) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                statTile(title: "Всего", value: "\(stats.total)", tint: .primary)
                statTile(title: "Удалены", value: "\(stats.deleted)", tint: .red)
                statTile(title: "Нет в RU", value: "\(stats.deletedRU)", tint: .orange)
                statTile(title: "В Store", value: "\(stats.available)", tint: .green)
            }

            if controller.isCheckingAvailability || controller.isSyncingPopularList {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        ProgressView()
                            .scaleEffect(0.8)
                        Text(controller.availabilityStatusText)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                        Spacer()
                        if controller.isCheckingAvailability {
                            Button("Стоп") {
                                controller.cancelAvailabilityCheck()
                            }
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.red)
                        }
                    }
                    if controller.isCheckingAvailability {
                        ProgressView(value: controller.availabilityProgress)
                            .tint(.blue)
                    }
                }
            } else if !controller.availabilityStatusText.isEmpty {
                Text(controller.availabilityStatusText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            HStack(spacing: 8) {
                Button {
                    controller.checkAvailabilityForSource(selectedSource, onlyUnchecked: false)
                } label: {
                    Label("Проверить", systemImage: "checkmark.shield")
                }
                .buttonStyle(LiquidGlassPrimaryButtonStyle(tint: .blue))
                .disabled(controller.isCheckingAvailability || isEmpty)

                Button {
                    if selectedSource == .popular {
                        controller.syncPopularListFromGitHub()
                    } else {
                        showFileImporter = true
                    }
                } label: {
                    Label(
                        selectedSource == .popular ? "Синхр. .txt" : "Импорт .txt",
                        systemImage: selectedSource == .popular ? "arrow.clockwise" : "doc.text"
                    )
                }
                .buttonStyle(LiquidGlassSecondaryButtonStyle(tint: .primary))
                .disabled(controller.isSyncingPopularList)
            }
        }
        .liquidGlassCard(cornerRadius: 20, padding: 12)
    }

    private func statTile(title: String, value: String, tint: Color) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.subheadline.monospacedDigit().weight(.semibold))
                .foregroundStyle(tint)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Text(title)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
        .padding(.horizontal, 4)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.primary.opacity(0.05))
        )
    }

    // MARK: - Top Sources (3 clean tabs) + Search + Lower Filter Bar (with Топ RU 20!)
    private var sourceAndFilterStrip: some View {
        VStack(spacing: 10) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(CuratedListSource.allCases) { source in
                        let isSelected = selectedSource == source
                        let count: Int = {
                            switch source {
                            case .popular: return controller.popularApps.count
                            case .custom: return controller.customApps.count
                            case .byIOS: return controller.availableCustomIOSVersions.count
                            }
                        }()
                        LiquidGlassFilterChip(
                            title: source.rawValue,
                            count: count,
                            isSelected: isSelected
                        ) {
                            selectedSource = source
                            if source == .byIOS && selectedIOSMajor == nil {
                                selectedIOSMajor = controller.availableCustomIOSVersions.first
                            }
                        }
                    }
                }
            }

            LiquidGlassInputRow(icon: "magnifyingglass") {
                TextField("Поиск по названию, банку или ID…", text: $searchText)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                if !searchText.isEmpty {
                    Button {
                        searchText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(AvailabilityFilter.allCases) { filter in
                        LiquidGlassFilterChip(
                            title: filter.rawValue,
                            count: filter == .ruTop ? AppCatalogService.ruTopDefinitions.count : nil,
                            icon: filter == .ruTop ? "star.fill" : nil,
                            isSelected: selectedFilter == filter
                        ) {
                            selectedFilter = filter
                        }
                    }
                }
            }
        }
    }

    private var iosSelectorCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Версии по iOS из .txt", systemImage: "iphone")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Button("Изменить .txt") {
                    editorDraftText = controller.customListRawText
                    showCustomEditor = true
                }
                .font(.caption.weight(.semibold))
            }

            if controller.availableCustomIOSVersions.isEmpty {
                Text("Добавьте в свой .txt строки вида «Название: AppID | 15-16=ExternalVersionID» — здесь появится быстрый выбор версии под вашу iOS.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(controller.availableCustomIOSVersions, id: \.self) { ios in
                            LiquidGlassFilterChip(
                                title: "iOS \(ios)",
                                isSelected: selectedIOSMajor == ios
                            ) {
                                selectedIOSMajor = ios
                            }
                        }
                    }
                }
            }
        }
        .liquidGlassCard(cornerRadius: 20, padding: 12)
    }

    private var emptyStateCard: some View {
        VStack(spacing: 8) {
            Image(systemName: "tray")
                .font(.title2)
                .foregroundStyle(.secondary)
            Text("Ничего не найдено")
                .font(.subheadline.weight(.semibold))
            Text(selectedFilter == .all
                 ? "Измените запрос или переключите список."
                 : "Нажмите «Проверить», чтобы просканировать список в App Store.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .liquidGlassCard(cornerRadius: 20, padding: 20)
    }

    // MARK: - Custom .txt Editor Sheet
    private var customTxtEditorSheet: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 12) {
                Text("Форматы IPA_Downloader: «Название: AppID», «Название: AppID | 15-16=ExternalVersionID», ссылки App Store и числовые ID.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal)

                TextEditor(text: $editorDraftText)
                    .font(.system(.footnote, design: .monospaced))
                    .scrollContentBackground(.hidden)
                    .padding(10)
                    .liquidGlassCard(cornerRadius: 18, padding: 4)
                    .padding(.horizontal)
            }
            .padding(.vertical, 12)
            .liquidGlassScreenBackground()
            .navigationTitle("AppsListCustom.txt")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") {
                        showCustomEditor = false
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Сохранить") {
                        controller.saveCustomListText(editorDraftText)
                        selectedSource = .custom
                        showCustomEditor = false
                    }
                    .fontWeight(.semibold)
                }
            }
        }
    }
}

// MARK: - Isolated Lightweight Row Subview (Fast SwiftUI Diffing)
private struct PopularAppRowView: View {
    let entry: CuratedAppEntry
    let mappedVersionID: String
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                AppIconView(
                    urlString: entry.iconURL,
                    appName: entry.name,
                    appID: entry.id,
                    status: entry.status,
                    size: 46
                )

                VStack(alignment: .leading, spacing: 3) {
                    Text(entry.name)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.primary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)

                    HStack(spacing: 6) {
                        Text("ID \(entry.id)")
                            .font(.caption2.monospaced())
                            .foregroundStyle(.secondary)
                            .lineLimit(1)

                        if let ver = entry.storeVersion, !ver.isEmpty {
                            Text("• v\(ver)")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }

                    HStack(spacing: 6) {
                        LiquidGlassBadge(
                            text: entry.status.shortLabel,
                            icon: entry.status.badgeIcon,
                            tint: entry.status.badgeTint
                        )

                        if !mappedVersionID.isEmpty {
                            LiquidGlassBadge(
                                text: "extID \(mappedVersionID)",
                                icon: "tag",
                                tint: .blue
                            )
                        } else if !entry.iosVersionMap.isEmpty {
                            let keys = entry.iosVersionMap.keys.sorted().map { "\($0)" }.joined(separator: ",")
                            LiquidGlassBadge(
                                text: "iOS \(keys)",
                                icon: "iphone",
                                tint: .secondary
                            )
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .liquidGlassCard(cornerRadius: 18, padding: 11)
    }
}
