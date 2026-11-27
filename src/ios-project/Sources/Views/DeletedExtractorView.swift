import SwiftUI

struct DeletedExtractorView: View {
    @EnvironmentObject var controller: VaultController

    private var filteredVersions: [AppVersionEntry] {
        guard let bundle = controller.resolvedApp else { return [] }
        let q = controller.extractorVersionFilter.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if q.isEmpty { return bundle.versionEntries }
        return bundle.versionEntries.filter { entry in
            entry.externalVersionID.contains(q)
                || (entry.bundleVersion?.lowercased().contains(q) ?? false)
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    if !controller.isAuthenticated {
                        authRequiredCard
                    }

                    extractorInputCard

                    if !controller.extractorStatusText.isEmpty || !controller.extractorErrorText.isEmpty {
                        statusCard
                    }

                    if controller.isDownloading {
                        activeDownloadCard
                    }

                    if let completed = controller.lastCompletedRecord {
                        lastCompletedCard(completed)
                    }

                    if let bundle = controller.resolvedApp {
                        resolvedAppCard(bundle)
                        versionsListCard(bundle)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.top, 10)
                .padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.interactively)
            .liquidGlassScreenBackground()
            .navigationTitle("Удалённые по ID")
            .navigationBarTitleDisplayMode(.inline)
            .liquidGlassNavigationBar()
        }
    }

    private var authRequiredCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: "person.badge.key.fill")
                    .font(.title2)
                    .foregroundStyle(.orange)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Требуется вход в Apple ID")
                        .font(.headline)
                    Text("Войдите на вкладке «Вход» (SideStore Anisette + FairPlay SAP), чтобы извлекать удалённые приложения.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Button {
                controller.selectedTab = 4
            } label: {
                Label("Перейти ко входу", systemImage: "arrow.right.circle.fill")
            }
            .buttonStyle(LiquidGlassPrimaryButtonStyle(tint: .orange))
        }
        .liquidGlassCard(cornerRadius: 22, tint: .orange, padding: 14)
    }

    private var extractorInputCard: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack {
                Text("Поиск по App ID (adamId)")
                    .font(.headline)
                Spacer()
                if controller.inspectedInputAvailability != .unchecked {
                    LiquidGlassBadge(
                        text: controller.inspectedInputAvailability.shortLabel,
                        icon: controller.inspectedInputAvailability.badgeIcon,
                        tint: controller.inspectedInputAvailability.badgeTint
                    )
                }
            }

            LiquidGlassInputRow(icon: "number.square.fill") {
                TextField("App ID (напр. 492224193) или ссылка", text: $controller.appInput)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                if !controller.appInput.isEmpty {
                    Button {
                        controller.appInput = ""
                        controller.inspectedInputAvailability = .unchecked
                        controller.inspectedInputIconURL = nil
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                            .padding(6)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }

            LiquidGlassInputRow(icon: "tag.fill") {
                TextField("External Version ID (необязательно)", text: $controller.manualVersionInput)
                    .keyboardType(.numberPad)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                if !controller.manualVersionInput.isEmpty {
                    Button {
                        controller.manualVersionInput = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                            .padding(6)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }

            Button {
                controller.inspectApp(forceDirectDeleted: true)
            } label: {
                HStack(spacing: 8) {
                    if controller.isInspecting {
                        ProgressView().tint(.white)
                    } else {
                        Image(systemName: "archivebox.fill")
                    }
                    Text("Найти удалённое по ID")
                }
            }
            .buttonStyle(LiquidGlassPrimaryButtonStyle(tint: .blue))
            .disabled(controller.isInspecting || controller.isDownloading || controller.appInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

            LiquidGlassGroup(spacing: 8) {
                HStack(spacing: 8) {
                    Button {
                        controller.inspectApp(forceDirectDeleted: false)
                    } label: {
                        Label("Каталог", systemImage: "magnifyingglass")
                    }
                    .buttonStyle(LiquidGlassSecondaryButtonStyle(tint: .primary))
                    .disabled(controller.isInspecting || controller.isDownloading || controller.appInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                    Button {
                        controller.checkEnteredAppIDStatus()
                    } label: {
                        Label("Статус ID", systemImage: "checkmark.shield")
                    }
                    .buttonStyle(LiquidGlassSecondaryButtonStyle(tint: .primary))
                    .disabled(controller.appInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }

            Text("Каскад Apple: ent/download (kbsync) → volumeStore → redownload → updateProduct.")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .liquidGlassCard(cornerRadius: 22, tint: .blue, padding: 14)
    }

    private var statusCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            if !controller.extractorStatusText.isEmpty {
                Label(controller.extractorStatusText, systemImage: "info.circle.fill")
                    .font(.subheadline.weight(.medium))
            }
            if !controller.extractorErrorText.isEmpty {
                Text(controller.extractorErrorText)
                    .font(.caption)
                    .foregroundStyle(.red)
            }
            if controller.sessionNeedsRefreshForPurchase {
                Button {
                    controller.prepareReLoginForPurchase()
                } label: {
                    Label("Обновить вход для покупки", systemImage: "arrow.clockwise.circle.fill")
                }
                .buttonStyle(LiquidGlassPrimaryButtonStyle(tint: .orange))
                .padding(.top, 2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .liquidGlassCard(
            cornerRadius: 18,
            tint: controller.extractorErrorText.isEmpty ? .clear : .red,
            padding: 12
        )
    }

    private var activeDownloadCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Загрузка IPA", systemImage: "arrow.down.circle.fill")
                    .font(.headline)
                    .foregroundStyle(.blue)
                Spacer()
                Text("\(Int(controller.downloadProgress * 100))%")
                    .font(.headline.monospacedDigit())
                    .foregroundStyle(.blue)
            }
            Text(controller.activeDownloadTitle)
                .font(.subheadline.weight(.medium))
                .lineLimit(2)
            ProgressView(value: controller.downloadProgress)
                .tint(.blue)
            HStack {
                Text(controller.downloadDetailText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Отменить", role: .destructive) {
                    controller.cancelDownload()
                }
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .contentShape(Rectangle())
            }
        }
        .liquidGlassCard(cornerRadius: 20, padding: 14)
    }

    private func lastCompletedCard(_ completed: DownloadRecord) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                AppIconView(
                    urlString: completed.iconURL,
                    appName: completed.appName,
                    appID: completed.appID,
                    status: completed.isDeletedDirect ? .deletedGlobally : .availableRU,
                    size: 50
                )
                VStack(alignment: .leading, spacing: 3) {
                    Text("Последний собранный IPA")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.green)
                    Text(completed.appName)
                        .font(.headline)
                        .lineLimit(1)
                    Text("v\(completed.version) • \(completed.formattedSize) • ID \(completed.appID)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }

            ShareLink(item: completed.fileURL) {
                Label("Экспортировать IPA", systemImage: "square.and.arrow.up")
            }
            .buttonStyle(LiquidGlassPrimaryButtonStyle(tint: .green))
        }
        .liquidGlassCard(cornerRadius: 22, tint: .green, padding: 14)
    }

    private func resolvedAppCard(_ bundle: ResolvedAppBundle) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                AppIconView(
                    urlString: bundle.iconURL,
                    appName: bundle.appName,
                    appID: bundle.appID,
                    status: bundle.availability == .unchecked ? (bundle.isDeletedDirect ? .deletedGlobally : .availableRU) : bundle.availability,
                    size: 58
                )

                VStack(alignment: .leading, spacing: 4) {
                    Text(bundle.appName)
                        .font(.headline.weight(.bold))
                        .lineLimit(2)
                    Text(bundle.bundleID)
                        .font(.caption2.monospaced())
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            if bundle.isOwnedOnAccount {
                                LiquidGlassBadge(
                                    text: "На аккаунте",
                                    icon: "checkmark.seal.fill",
                                    tint: .green
                                )
                            } else {
                                LiquidGlassBadge(
                                    text: "Не куплено",
                                    icon: "lock.fill",
                                    tint: .orange
                                )
                            }

                            LiquidGlassBadge(
                                text: bundle.isDeletedDirect ? "Deleted Direct" : "App Store",
                                icon: bundle.isDeletedDirect ? "archivebox.fill" : "bag.fill",
                                tint: bundle.isDeletedDirect ? .red : .blue
                            )

                            if let minOS = bundle.minOSVersion, !minOS.isEmpty {
                                LiquidGlassBadge(text: "iOS \(minOS)+", icon: "iphone", tint: .purple)
                            }
                            if let price = bundle.formattedPrice, !price.isEmpty {
                                LiquidGlassBadge(text: price, tint: .secondary)
                            }
                        }
                    }
                }
                Spacer(minLength: 0)
            }

            if !bundle.isOwnedOnAccount {
                VStack(alignment: .leading, spacing: 8) {
                    Text(bundle.availability == .deletedGlobally
                         ? "Приложение удалено из App Store и не куплено на текущем Apple ID — скачать можно только с аккаунта, на котором оно ранее было загружено."
                         : "Приложение доступно в App Store, но ещё не добавлено на ваш Apple ID. Нажмите «Приобрести на аккаунт» или сразу «Скачать» на любой версии — лицензия оформится автоматически.")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    if bundle.availability != .deletedGlobally {
                        LiquidGlassGroup(spacing: 8) {
                            HStack(spacing: 8) {
                                Button {
                                    controller.acquireLicenseForResolvedApp()
                                } label: {
                                    HStack(spacing: 6) {
                                        if controller.isAcquiringLicense {
                                            ProgressView().tint(.white)
                                        } else {
                                            Image(systemName: "cart.badge.plus")
                                        }
                                        Text("Приобрести на аккаунт")
                                    }
                                }
                                .buttonStyle(LiquidGlassPrimaryButtonStyle(tint: .green))
                                .disabled(controller.isAcquiringLicense || controller.isInspecting || controller.isDownloading)

                                Button {
                                    controller.inspectApp(forceDirectDeleted: false)
                                } label: {
                                    Label("Обновить", systemImage: "arrow.clockwise")
                                }
                                .buttonStyle(LiquidGlassSecondaryButtonStyle(tint: .primary))
                                .disabled(controller.isInspecting || controller.isAcquiringLicense)
                            }
                        }
                    }
                }
            }

            Divider().opacity(0.35)

            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("App ID")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Text(bundle.appID)
                        .font(.subheadline.monospaced().weight(.semibold))
                }
                Spacer()
                if let storeVer = bundle.storeVersion, !storeVer.isEmpty {
                    VStack(alignment: .center, spacing: 2) {
                        Text("Актуальная")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Text("v\(storeVer)")
                            .font(.subheadline.weight(.semibold))
                    }
                    Spacer()
                }
                VStack(alignment: .trailing, spacing: 2) {
                    Text("Исторических версий")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Text("\(bundle.versionEntries.count)")
                        .font(.subheadline.monospacedDigit().weight(.bold))
                        .foregroundStyle(.blue)
                }
            }
        }
        .liquidGlassCard(cornerRadius: 20, padding: 14)
    }

    private func versionsListCard(_ bundle: ResolvedAppBundle) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Версии (External Version ID)")
                    .font(.headline)
                Spacer()
                Text("\(filteredVersions.count)")
                    .font(.caption.monospacedDigit().weight(.bold))
                    .foregroundStyle(.secondary)
            }

            if bundle.versionEntries.count > 6 {
                LiquidGlassInputRow(icon: "line.3.horizontal.decrease.circle") {
                    TextField("Фильтр по версии (напр. 13.2) или extID…", text: $controller.extractorVersionFilter)
                        .keyboardType(.numbersAndPunctuation)
                        .autocorrectionDisabled()
                }
            }

            if filteredVersions.isEmpty {
                Text(bundle.versionEntries.isEmpty
                     ? "Список исторических версий пока недоступен для этого ID."
                     : "По фильтру версий не найдено.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 6)
            } else {
                LazyVStack(spacing: 8) {
                    ForEach(filteredVersions) { entry in
                        HStack(spacing: 10) {
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    if let bVer = entry.bundleVersion, !bVer.isEmpty {
                                        Text("v\(bVer)")
                                            .font(.subheadline.weight(.semibold))
                                    }
                                    Text(entry.externalVersionID)
                                        .font(.system(.caption, design: .monospaced).weight(entry.bundleVersion == nil ? .semibold : .regular))
                                        .foregroundStyle(entry.bundleVersion == nil ? .primary : .secondary)
                                }

                                HStack(spacing: 6) {
                                    if entry.externalVersionID == bundle.latestExternalVersionID {
                                        Text("Последняя")
                                            .font(.caption2.weight(.medium))
                                            .foregroundStyle(.blue)
                                    }
                                    if let date = entry.formattedDate {
                                        Text(date)
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                    }
                                    if let size = entry.formattedSize {
                                        Text("• \(size)")
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                            }
                            Spacer()
                            Button {
                                controller.startDownload(bundle: bundle, versionID: entry.externalVersionID)
                            } label: {
                                Label("Скачать", systemImage: "arrow.down.circle.fill")
                            }
                            .buttonStyle(LiquidGlassCapsuleButtonStyle(tint: .blue))
                            .disabled(controller.isDownloading)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(Color.primary.opacity(0.06))
                        )
                    }
                }
            }
        }
        .liquidGlassCard(cornerRadius: 22, padding: 14)
    }
}
