import SwiftUI

struct DownloadsLibraryView: View {
    @EnvironmentObject var controller: VaultController

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 12) {
                    if controller.downloads.isEmpty {
                        VStack(spacing: 12) {
                            Image(systemName: "doc.zipper")
                                .font(.system(size: 36))
                                .foregroundStyle(.secondary)
                            Text("Нет сохранённых IPA")
                                .font(.headline)
                            Text("Все скачанные приложения (включая FairPlay-зашифрованные удалённые сборки с инжектированным SINF) сохраняются в Documents/Downloads и видны в приложении «Файлы» → На iPhone → IPA Dowloader.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                        .liquidGlassCard(cornerRadius: 20, padding: 24)
                    } else {
                        ForEach(controller.downloads) { record in
                            downloadCard(record)
                        }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.top, 10)
                .padding(.bottom, 24)
            }
            .liquidGlassScreenBackground()
            .navigationTitle("Файлы IPA")
            .navigationBarTitleDisplayMode(.inline)
            .liquidGlassNavigationBar()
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
            HStack(spacing: 12) {
                AppIconView(
                    urlString: record.iconURL,
                    appName: record.appName,
                    appID: record.appID,
                    status: record.isDeletedDirect ? .deletedGlobally : .availableRU,
                    size: 52
                )

                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(record.appName)
                            .font(.subheadline.weight(.bold))
                            .lineLimit(1)
                        Spacer()
                        Text(record.formattedSize)
                            .font(.caption2.monospacedDigit().weight(.semibold))
                            .foregroundStyle(.secondary)
                    }

                    Text(record.bundleID)
                        .font(.caption2.monospaced())
                        .foregroundStyle(.secondary)
                        .lineLimit(1)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            LiquidGlassBadge(text: "v\(record.version)", tint: .blue)
                            LiquidGlassBadge(text: "extID \(record.externalVersionID)", tint: .teal)
                            if let minOS = record.minOSVersion, !minOS.isEmpty {
                                LiquidGlassBadge(text: "iOS \(minOS)+", tint: .purple)
                            }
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
                        .frame(minWidth: 46, minHeight: 44)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(Color.red.opacity(0.18))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(Color.red.opacity(0.40), lineWidth: 0.9)
                        )
                        .foregroundStyle(.red)
                        .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(LiquidGlassCardButtonStyle(cornerRadius: 14))
            }
        }
        .liquidGlassCard(cornerRadius: 22, tint: record.isDeletedDirect ? .red : .clear, padding: 14)
    }
}
