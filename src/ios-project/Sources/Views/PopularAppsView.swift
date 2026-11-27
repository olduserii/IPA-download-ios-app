import SwiftUI
import UniformTypeIdentifiers

struct PopularAppsView: View {
    @EnvironmentObject var controller: VaultController

    enum AvailabilityFilter: String, CaseIterable, Identifiable {
        case all = "Все"
        case ruTopOnly = "RU Топ и банки"
        case deletedOnly = "Удалённые"
        case deletedRU = "Нет в RU"
        case available = "В App Store"
        case unchecked = "Не проверены"

        var id: String { rawValue }
    }

    @State private var selectedSource: CuratedListSource = .ruTop
    @State private var selectedFilter: AvailabilityFilter = .all
    @State private var selectedIOSMajor: Int? = nil
    @State private var searchText: String = ""
    @State private var showFileImporter: Bool = false
    @State private var showCustomEditor: Bool = false
    @State private var editorDraftText: String = ""

    private var baseItems: [CuratedAppEntry] {
        switch selectedSource {
        case .ruTop:
            return controller.ruTopApps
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

    private var filteredItems: [CuratedAppEntry] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return baseItems.filter { entry in
            switch selectedFilter {
            case .all: break
            case .ruTopOnly:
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
    }

    private var deletedGloballyCount: Int {
        baseItems.filter { $0.status == .deletedGlobally }.count
    }

    private var deletedRUCount: Int {
        baseItems.filter { $0.status == .deletedInRUAvailableUS }.count
    }

    private var availableRUCount: Int {
        baseItems.filter { $0.status == .availableRU }.count
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 12) {
                    headerControlCard
                    sourceAndFilterStrip
                    if selectedSource == .byIOS {
                        iosSelectorCard
                    }
                    if filteredItems.isEmpty {
                        emptyStateCard
                    } else {
                        ForEach(filteredItems) { entry in
                            appRowCard(entry)
                        }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.top, 10)
                .padding(.bottom, 96)
            }
            .scrollDismissesKeyboard(.interactively)
            .liquidGlassScreenBackground()
            .navigationTitle("Популярные и .txt")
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
                        Image(systemName: "ellipsis.circle.fill")
                            .font(.title3)
                            .symbolRenderingMode(.hierarchical)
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

    // MARK: - Compact Mobile Glass Header & Live Stats
    private var headerControlCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                statTile(title: "Всего", value: "\(baseItems.count)", tint: .blue)
                statTile(title: "Удалены", value: "\(deletedGloballyCount)", tint: .red)
                statTile(title: "Нет в RU", value: "\(deletedRUCount)", tint: .orange)
                statTile(title: "В Store", value: "\(availableRUCount)", tint: .green)
            }

            if controller.isCheckingAvailability || controller.isSyncingPopularList {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        ProgressView()
                            .scaleEffect(0.8)
                        Text(controller.availabilityStatusText)
                            .font(.caption.weight(.medium))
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
                            .tint(.cyan)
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
                    Label("Проверить", systemImage: "checkmark.shield.fill")
                }
                .buttonStyle(LiquidGlassPrimaryButtonStyle(tint: .blue))
                .disabled(controller.isCheckingAvailability || baseItems.isEmpty)

                Button {
                    if selectedSource == .popular || selectedSource == .ruTop {
                        controller.syncPopularListFromGitHub()
                    } else {
                        showFileImporter = true
                    }
                } label: {
                    Label(
                        (selectedSource == .popular || selectedSource == .ruTop) ? "Синхр. .txt" : "Импорт .txt",
                        systemImage: (selectedSource == .popular || selectedSource == .ruTop) ? "arrow.clockwise" : "doc.text.fill"
                    )
                }
                .buttonStyle(LiquidGlassSecondaryButtonStyle(tint: .primary))
                .disabled(controller.isSyncingPopularList)
            }
        }
        .liquidGlassCard(cornerRadius: 22, tint: .cyan, padding: 12)
    }

    private func statTile(title: String, value: String, tint: Color) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.subheadline.monospacedDigit().weight(.bold))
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
        .padding(.vertical, 7)
        .padding(.horizontal, 4)
        .background(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(tint.opacity(0.14))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .strokeBorder(tint.opacity(0.32), lineWidth: 0.8)
        )
    }

    // MARK: - Scrollable Source Switcher, Search & Filters (Zero Horizontal Clipping)
    private var sourceAndFilterStrip: some View {
        VStack(spacing: 10) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(CuratedListSource.allCases) { source in
                        let isSelected = selectedSource == source
                        let count: Int = {
                            switch source {
                            case .ruTop: return controller.ruTopApps.count
                            case .popular: return controller.popularApps.count
                            case .custom: return controller.customApps.count
                            case .byIOS: return controller.availableCustomIOSVersions.count
                            }
                        }()
                        LiquidGlassFilterChip(
                            title: source.rawValue,
                            count: count,
                            icon: iconForSource(source),
                            tint: tintForSource(source),
                            isSelected: isSelected
                        ) {
                            withAnimation(.spring(response: 0.28, dampingFraction: 0.8)) {
                                selectedSource = source
                                if source == .ruTop && selectedFilter == .ruTopOnly {
                                    selectedFilter = .all
                                }
                                if source == .byIOS && selectedIOSMajor == nil {
                                    selectedIOSMajor = controller.availableCustomIOSVersions.first
                                }
                            }
                        }
                    }
                }
                .padding(.vertical, 2)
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
                        if !(selectedSource == .ruTop && filter == .ruTopOnly) {
                            LiquidGlassFilterChip(
                                title: filter.rawValue,
                                tint: tintForFilter(filter),
                                isSelected: selectedFilter == filter
                            ) {
                                withAnimation(.easeInOut(duration: 0.2)) {
                                    selectedFilter = filter
                                }
                            }
                        }
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }

    private var iosSelectorCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Версии по iOS из .txt", systemImage: "iphone.gen3")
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
                                tint: .teal,
                                isSelected: selectedIOSMajor == ios
                            ) {
                                selectedIOSMajor = ios
                            }
                        }
                    }
                }
            }
        }
        .liquidGlassCard(cornerRadius: 20, tint: .teal, padding: 12)
    }

    // MARK: - App Row Card with Icon & Deleted Status
    private func appRowCard(_ entry: CuratedAppEntry) -> some View {
        let mappedVersionID: String = {
            if selectedSource == .byIOS, let ios = selectedIOSMajor {
                return entry.iosVersionMap[ios] ?? ""
            }
            return ""
        }()

        return Button {
            controller.openCuratedApp(entry, externalVersionID: mappedVersionID)
        } label: {
            HStack(spacing: 12) {
                AppIconView(
                    urlString: entry.iconURL,
                    appName: entry.name,
                    appID: entry.id,
                    status: entry.status,
                    size: 48
                )

                VStack(alignment: .leading, spacing: 4) {
                    Text(entry.name)
                        .font(.subheadline.weight(.semibold))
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
                                icon: "tag.fill",
                                tint: .teal
                            )
                        } else if !entry.iosVersionMap.isEmpty {
                            let keys = entry.iosVersionMap.keys.sorted().map { "\($0)" }.joined(separator: ",")
                            LiquidGlassBadge(
                                text: "iOS \(keys)",
                                icon: "iphone",
                                tint: .purple
                            )
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Image(systemName: "arrow.down.circle.fill")
                    .font(.title2)
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(entry.isDeleted ? Color.red : Color.cyan)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .liquidGlassCard(
            cornerRadius: 20,
            tint: entry.status == .deletedGlobally ? .red : (entry.status == .deletedInRUAvailableUS ? .orange : .clear),
            padding: 12
        )
    }

    private var emptyStateCard: some View {
        VStack(spacing: 10) {
            Image(systemName: "tray")
                .font(.largeTitle)
                .foregroundStyle(.secondary)
            Text("Ничего не найдено")
                .font(.headline)
            Text(selectedFilter == .all
                 ? "Измените поисковый запрос или переключите категорию выше."
                 : "Нажмите «Проверить», чтобы просканировать список в App Store и отфильтровать удалённые приложения.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .liquidGlassCard(cornerRadius: 22, padding: 22)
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

    private func iconForSource(_ source: CuratedListSource) -> String {
        switch source {
        case .ruTop: return "star.fill"
        case .popular: return "list.bullet.rectangle.portrait.fill"
        case .custom: return "doc.text.fill"
        case .byIOS: return "iphone"
        }
    }

    private func tintForSource(_ source: CuratedListSource) -> Color {
        switch source {
        case .ruTop: return .indigo
        case .popular: return .blue
        case .custom: return .purple
        case .byIOS: return .teal
        }
    }

    private func tintForFilter(_ filter: AvailabilityFilter) -> Color {
        switch filter {
        case .all: return .blue
        case .ruTopOnly: return .indigo
        case .deletedOnly: return .red
        case .deletedRU: return .orange
        case .available: return .green
        case .unchecked: return .gray
        }
    }
}
