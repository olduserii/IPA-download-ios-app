import SwiftUI

struct DownloadsLibraryView: View {
    @EnvironmentObject var controller: VaultController

    var body: some View {
        NavigationStack {
            ZStack {
                LiquidGlassBackground()

                ScrollView {
                    LazyVStack(spacing: 14) {
                        if controller.downloads.isEmpty {
                            VStack(spacing: 12) {
                                Image(systemName: "doc.zipper")
                                    .font(.system(size: 40))
                                    .foregroundStyle(.blue)
                                Text("Нет сохранённых IPA")
                                    .font(.headline)
                                Text("Все скачанные приложения (включая FairPlay-зашифрованные удалённые сборки с инжектированным SINF) сохраняются в Documents/Downloads и видны в приложении «Файлы» → На iPhone → IPAVault.")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .multilineTextAlignment(.center)
                            }
                            .frame(maxWidth: .infinity)
                            .liquidGlassCard(cornerRadius: 24, tint: .blue, padding: 26)
                        } else {
                            ForEach(controller.downloads) { record in
                                downloadCard(record)
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 28)
                }
            }
            .navigationTitle("Файлы IPA")
            .navigationBarTitleDisplayMode(.large)
            .toolbarBackground(.ultraThinMaterial, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        controller.downloads = DownloadRecord.loadAll()
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                }
            }
        }
    }

    private func downloadCard(_ record: DownloadRecord) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 13) {
                AppIconView(
                    urlString: record.iconURL,
                    appName: record.appName,
                    appID: record.appID,
                    status: record.isDeletedDirect ? .deletedGlobally : .availableRU,
                    size: 56
                )

                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(record.appName)
                            .font(.headline)
                            .lineLimit(1)
                        Spacer()
                        Text(record.formattedSize)
                            .font(.caption.monospacedDigit().weight(.semibold))
                            .foregroundStyle(.secondary)
                    }

                    Text(record.bundleID)
                        .font(.caption2.monospaced())
                        .foregroundStyle(.secondary)
                        .lineLimit(1)

                    HStack(spacing: 6) {
                        LiquidGlassBadge(text: "v\(record.version)", tint: .blue)
                        LiquidGlassBadge(text: "extID \(record.externalVersionID)", tint: .teal)
                        if let minOS = record.minOSVersion, !minOS.isEmpty {
                            LiquidGlassBadge(text: "iOS \(minOS)+", tint: .purple)
                        }
                    }
                }
            }

            HStack(spacing: 10) {
                ShareLink(item: record.fileURL) {
                    Label("Экспортировать IPA", systemImage: "square.and.arrow.up")
                }
                .buttonStyle(LiquidGlassPrimaryButtonStyle(tint: .blue))

                Button(role: .destructive) {
                    controller.deleteRecord(record)
                } label: {
                    Image(systemName: "trash.fill")
                        .font(.subheadline)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                        .background(
                            RoundedRectangle(cornerRadius: 15, style: .continuous)
                                .fill(Color.red.opacity(0.16))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 15, style: .continuous)
                                .strokeBorder(Color.red.opacity(0.35), lineWidth: 0.8)
                        )
                        .foregroundStyle(.red)
                }
                .buttonStyle(.plain)
            }
        }
        .liquidGlassCard(cornerRadius: 22, tint: record.isDeletedDirect ? .red : .clear, padding: 14)
    }
}
