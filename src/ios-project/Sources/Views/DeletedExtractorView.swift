import SwiftUI

struct DeletedExtractorView: View {
    @EnvironmentObject var controller: VaultController
    @State private var versionFilter: String = ""

    private var filteredVersions: [String] {
        guard let bundle = controller.resolvedApp else { return [] }
        let q = versionFilter.trimmingCharacters(in: .whitespacesAndNewlines)
        if q.isEmpty { return bundle.versions }
        return bundle.versions.filter { $0.contains(q) }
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
                .padding(.bottom, 96)
            }
            .scrollDismissesKeyboard(.interactively)
            .liquidGlassScreenBackground()
            .navigationTitle("Удалённые по ID")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.ultraThinMaterial, for: .navigationBar)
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
                .buttonStyle(LiquidGlassSecondaryButtonStyle(tint: .cyan))
                .disabled(controller.appInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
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
                    .foregroundStyle(.cyan)
                Spacer()
                Text("\(Int(controller.downloadProgress * 100))%")
                    .font(.headline.monospacedDigit())
                    .foregroundStyle(.cyan)
            }
            Text(controller.activeDownloadTitle)
                .font(.subheadline.weight(.medium))
                .lineLimit(2)
            ProgressView(value: controller.downloadProgress)
                .tint(.cyan)
            HStack {
                Text(controller.downloadDetailText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Отменить", role: .destructive) {
                    controller.cancelDownload()
                }
                .font(.caption.weight(.semibold))
            }
        }
        .liquidGlassCard(cornerRadius: 22, tint: .cyan, padding: 14)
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
                    appName: bundle.app.name,
                    appID: bundle.app.id,
                    status: bundle.availability == .unchecked ? (bundle.isDeletedDirect ? .deletedGlobally : .availableRU) : bundle.availability,
                    size: 58
                )

                VStack(alignment: .leading, spacing: 4) {
                    Text(bundle.app.name)
                        .font(.headline.weight(.bold))
                        .lineLimit(2)
                    Text(bundle.app.bundleID)
                        .font(.caption2.monospaced())
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    HStack(spacing: 6) {
                        LiquidGlassBadge(
                            text: bundle.isDeletedDirect ? "Deleted Direct" : "Каталог",
                            icon: bundle.isDeletedDirect ? "archivebox.fill" : "checkmark.seal.fill",
                            tint: bundle.isDeletedDirect ? .red : .green
                        )
                        if let minOS = bundle.minOSVersion, !minOS.isEmpty {
                            LiquidGlassBadge(text: "iOS \(minOS)+", icon: "iphone", tint: .purple)
                        }
                    }
                }
                Spacer(minLength: 0)
            }

            Divider().opacity(0.35)

            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("App ID")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Text(bundle.app.id)
                        .font(.subheadline.monospaced().weight(.semibold))
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("Исторических версий")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Text("\(bundle.versions.count)")
                        .font(.subheadline.monospacedDigit().weight(.bold))
                        .foregroundStyle(.cyan)
                }
            }
        }
        .liquidGlassCard(
            cornerRadius: 22,
            tint: bundle.isDeletedDirect ? .red : .blue,
            padding: 14
        )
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

            if bundle.versions.count > 6 {
                LiquidGlassInputRow(icon: "line.3.horizontal.decrease.circle") {
                    TextField("Фильтр по номеру версии…", text: $versionFilter)
                        .keyboardType(.numberPad)
                }
            }

            LazyVStack(spacing: 8) {
                ForEach(filteredVersions, id: \.self) { versionID in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(versionID)
                                .font(.system(.subheadline, design: .monospaced).weight(.semibold))
                            if versionID == bundle.latestDownload.externalVersionID {
                                Text("Последняя доступная сборка")
                                    .font(.caption2.weight(.medium))
                                    .foregroundStyle(.cyan)
                            }
                        }
                        Spacer()
                        Button {
                            controller.startDownload(bundle: bundle, versionID: versionID)
                        } label: {
                            Label("Скачать", systemImage: "arrow.down.circle.fill")
                                .font(.caption.weight(.semibold))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(Capsule().fill(Color.blue.gradient))
                                .overlay(Capsule().strokeBorder(Color.white.opacity(0.45), lineWidth: 0.8))
                                .foregroundStyle(.white)
                        }
                        .buttonStyle(.plain)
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
        .liquidGlassCard(cornerRadius: 22, padding: 14)
    }
}
