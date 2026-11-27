import SwiftUI
import UniformTypeIdentifiers

struct PopularAppsView: View {
    @EnvironmentObject var controller: VaultController

    private struct ListStats {
        let total: Int
        let deleted: Int
        let deletedRU: Int
        let owned: Int
    }

    @State private var showFileImporter: Bool = false
    @State private var showCustomEditor: Bool = false
    @State private var editorDraftText: String = ""

    private var baseItems: [CuratedAppEntry] {
        switch controller.selectedListSource {
        case .popular:
            return controller.popularApps
        case .custom:
            return controller.customApps
        case .byIOS:
            let withIOS = controller.customApps.filter { !$0.iosVersionMap.isEmpty }
            if let ios = controller.selectedIOSMajor {
                return withIOS.filter { $0.iosVersionMap[ios] != nil }
            }
            return withIOS
        }
    }

    private func computeStats(for items: [CuratedAppEntry]) -> ListStats {
        var del = 0
        var delRU = 0
        var owned = 0
        for item in items {
            switch item.status {
            case .deletedGlobally: del += 1
            case .deletedInRUAvailableUS: delRU += 1
            case .availableRU, .unchecked, .checking: break
            }
            if item.accountStatus == .owned {
                owned += 1
            }
        }
        return ListStats(total: items.count, deleted: del, deletedRU: delRU, owned: owned)
    }

    private func computeFiltered(from items: [CuratedAppEntry]) -> [CuratedAppEntry] {
        let query = controller.listSearchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        var filtered = items.filter { entry in
            switch controller.selectedListFilter {
            case .all:
                break
            case .ruTop:
                if !AppCatalogService.ruTopIDSet.contains(entry.id) { return false }
            case .ownedOnAccount:
                if entry.accountStatus != .owned { return false }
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

        if controller.selectedListFilter == .ruTop {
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
                    headerControlCard(stats: stats, displayed: displayed)
                    sourceAndFilterStrip(ownedCount: stats.owned)
                    if controller.selectedListSource == .byIOS {
                        iosSelectorCard
                    }
                    if displayed.isEmpty {
                        emptyStateCard
                    } else {
                        ForEach(displayed) { entry in
                            let mappedVersionID: String = {
                                if controller.selectedListSource == .byIOS, let ios = controller.selectedIOSMajor {
                                    return entry.iosVersionMap[ios] ?? ""
                                }
                                return ""
                            }()
                            PopularAppRowView(
                                entry: entry,
                                mappedVersionID: mappedVersionID,
                                onTap: {
                                    controller.openCuratedApp(entry, externalVersionID: mappedVersionID)
                                }
                            )
                            .equatable()
                        }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.top, 10)
                .padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.interactively)
            .liquidGlassScreenBackground()
            .navigationTitle("Списки .txt")
            .navigationBarTitleDisplayMode(.inline)
            .liquidGlassNavigationBar()
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Menu {
                        Button {
                            controller.checkAccountOwnership(for: displayed, onlyUnchecked: false)
                        } label: {
                            Label("Проверить список на аккаунте (\(displayed.count))", systemImage: "person.crop.circle.badge.checkmark")
                        }

                        Button {
                            controller.checkAccountOwnership(for: displayed, onlyUnchecked: true)
                        } label: {
                            Label("Только непроверенные на аккаунте", systemImage: "person.badge.clock")
                        }

                        Divider()

                        Button {
                            controller.checkAvailabilityForSource(controller.selectedListSource, onlyUnchecked: false)
                        } label: {
                            Label("Проверить все на удаление", systemImage: "checkmark.shield")
                        }

                        Button {
                            controller.checkAvailabilityForSource(controller.selectedListSource, onlyUnchecked: true)
                        } label: {
                            Label("Проверить непроверенные в Store", systemImage: "sparkles")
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
                    controller.selectedListSource = .custom
                }
            }
            .sheet(isPresented: $showCustomEditor) {
                customTxtEditorSheet
            }
        }
    }

    // MARK: - Minimalist Glass Header & Stats
    private func headerControlCard(stats: ListStats, displayed: [CuratedAppEntry]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                statTile(title: "Всего", value: "\(stats.total)", tint: .primary)
                statTile(title: "Удалены", value: "\(stats.deleted)", tint: .red)
                statTile(title: "Нет в RU", value: "\(stats.deletedRU)", tint: .orange)
                statTile(title: "На акк.", value: "\(stats.owned)", tint: .green)
            }

            if controller.isCheckingAccountOwnership {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        ProgressView()
                            .scaleEffect(0.8)
                        Text(controller.accountCheckStatusText)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                        Spacer()
                        Button("Стоп") {
                            controller.cancelAccountOwnershipCheck()
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.red)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .contentShape(Rectangle())
                    }
                    ProgressView(value: controller.accountCheckProgress)
                        .tint(.green)
                }
            } else if !controller.accountCheckStatusText.isEmpty {
                HStack(spacing: 8) {
                    Text(controller.accountCheckStatusText)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                    Spacer(minLength: 0)
                    if controller.sessionNeedsRefreshForPurchase {
                        Button("Обновить вход") {
                            controller.prepareReLoginForPurchase()
                        }
                        .buttonStyle(LiquidGlassCapsuleButtonStyle(tint: .orange))
                    }
                }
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
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .contentShape(Rectangle())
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

            Toggle(isOn: $controller.autoAcquireFreeOnAccountCheck) {
                Text("Приобрести и добавить на аккаунт доступные")
                    .font(.caption.weight(.medium))
                    .lineLimit(2)
            }
            .tint(.green)
            .disabled(controller.isCheckingAccountOwnership)

            LiquidGlassGroup(spacing: 8) {
                HStack(spacing: 8) {
                    Button {
                        controller.checkAccountOwnership(for: displayed, onlyUnchecked: false)
                    } label: {
                        Label(
                            displayed.count <= 50
                                ? "На аккаунте (\(displayed.count))"
                                : "На аккаунте (50)",
                            systemImage: controller.autoAcquireFreeOnAccountCheck
                                ? "cart.badge.plus"
                                : "person.crop.circle.badge.checkmark"
                        )
                    }
                    .buttonStyle(LiquidGlassPrimaryButtonStyle(tint: controller.autoAcquireFreeOnAccountCheck ? .green : .blue))
                    .disabled(controller.isCheckingAccountOwnership || displayed.isEmpty)

                    Button {
                        let ids = displayed.isEmpty
                            ? baseItems.map(\.id)
                            : displayed.map(\.id)
                        controller.checkAvailability(appIDs: ids, label: "Статус в Store")
                    } label: {
                        Label("Статус Store", systemImage: "checkmark.shield")
                    }
                    .buttonStyle(LiquidGlassSecondaryButtonStyle(tint: .primary))
                    .disabled(controller.isCheckingAvailability || (displayed.isEmpty && baseItems.isEmpty))
                }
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

    // MARK: - Top Sources + Search + Lower Filter Bar (with Топ RU 20 & На аккаунте!)
    private func sourceAndFilterStrip(ownedCount: Int) -> some View {
        VStack(spacing: 10) {
            ScrollView(.horizontal, showsIndicators: false) {
                LiquidGlassGroup(spacing: 8) {
                    HStack(spacing: 8) {
                        ForEach(CuratedListSource.allCases) { source in
                            let isSelected = controller.selectedListSource == source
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
                                controller.selectedListSource = source
                                if source == .byIOS && controller.selectedIOSMajor == nil {
                                    controller.selectedIOSMajor = controller.availableCustomIOSVersions.first
                                }
                            }
                        }
                    }
                    .padding(.vertical, 2)
                }
            }

            LiquidGlassInputRow(icon: "magnifyingglass") {
                TextField("Поиск по названию, банку или ID…", text: $controller.listSearchText)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                if !controller.listSearchText.isEmpty {
                    Button {
                        controller.listSearchText = ""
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
                        ForEach(PopularListFilter.allCases) { filter in
                            let chipCount: Int? = {
                                switch filter {
                                case .ruTop: return AppCatalogService.ruTopDefinitions.count
                                case .ownedOnAccount: return ownedCount > 0 ? ownedCount : nil
                                default: return nil
                                }
                            }()
                            let chipIcon: String? = {
                                switch filter {
                                case .ruTop: return "star.fill"
                                case .ownedOnAccount: return "checkmark.seal.fill"
                                default: return nil
                                }
                            }()
                            let chipTint: Color = filter == .ownedOnAccount ? .green : .blue

                            LiquidGlassFilterChip(
                                title: filter.rawValue,
                                count: chipCount,
                                icon: chipIcon,
                                tint: chipTint,
                                isSelected: controller.selectedListFilter == filter
                            ) {
                                controller.selectedListFilter = filter
                            }
                        }
                    }
                    .padding(.vertical, 2)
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
                    LiquidGlassGroup(spacing: 8) {
                        HStack(spacing: 8) {
                            ForEach(controller.availableCustomIOSVersions, id: \.self) { ios in
                                LiquidGlassFilterChip(
                                    title: "iOS \(ios)",
                                    isSelected: controller.selectedIOSMajor == ios
                                ) {
                                    controller.selectedIOSMajor = ios
                                }
                            }
                        }
                        .padding(.vertical, 2)
                    }
                }
            }
        }
        .liquidGlassCard(cornerRadius: 20, padding: 12)
    }

    private var emptyStateCard: some View {
        VStack(spacing: 10) {
            Image(systemName: controller.selectedListFilter == .ownedOnAccount ? "person.crop.circle.badge.questionmark" : "tray")
                .font(.title2)
                .foregroundStyle(.secondary)
            Text("Ничего не найдено")
                .font(.subheadline.weight(.semibold))
            Text(emptyHintText)
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            if controller.selectedListFilter == .ownedOnAccount && !baseItems.isEmpty {
                Button {
                    controller.checkAccountOwnership(for: baseItems, onlyUnchecked: true)
                } label: {
                    Label("Проверить список на аккаунте", systemImage: "person.crop.circle.badge.checkmark")
                }
                .buttonStyle(LiquidGlassPrimaryButtonStyle(tint: .blue))
                .disabled(controller.isCheckingAccountOwnership)
                .padding(.top, 2)
            }
        }
        .frame(maxWidth: .infinity)
        .liquidGlassCard(cornerRadius: 20, padding: 20)
    }

    private var emptyHintText: String {
        switch controller.selectedListFilter {
        case .all:
            return "Измените запрос или переключите список."
        case .ownedOnAccount:
            return "Выберите нужный список (например «Топ RU» или «Свой .txt») и нажмите «На аккаунте», чтобы проверить доступность приложений на вашем Apple ID."
        default:
            return "Нажмите «Статус Store», чтобы просканировать список в App Store."
        }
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
                        controller.selectedListSource = .custom
                        showCustomEditor = false
                    }
                    .fontWeight(.semibold)
                }
            }
        }
    }
}

// MARK: - Isolated Lightweight Equatable Row Subview (120fps Diffing & Full-Card Tap Target)
private struct PopularAppRowView: View, Equatable {
    let entry: CuratedAppEntry
    let mappedVersionID: String
    let onTap: () -> Void

    static func == (lhs: PopularAppRowView, rhs: PopularAppRowView) -> Bool {
        lhs.entry == rhs.entry && lhs.mappedVersionID == rhs.mappedVersionID
    }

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

                        if entry.accountStatus != .unchecked {
                            LiquidGlassBadge(
                                text: entry.accountStatus.shortLabel,
                                icon: entry.accountStatus.badgeIcon,
                                tint: entry.accountStatus.badgeTint
                            )
                        }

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
            .liquidGlassCard(cornerRadius: 18, padding: 11)
        }
        .buttonStyle(LiquidGlassCardButtonStyle(cornerRadius: 18))
    }
}
