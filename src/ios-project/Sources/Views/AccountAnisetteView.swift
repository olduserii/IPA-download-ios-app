import SwiftUI
import UIKit

struct AccountAnisetteView: View {
    @EnvironmentObject var controller: VaultController
    @State private var showPassword: Bool = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    appleIDCard
                    sideStoreAnisetteCard
                    diagnosticLogsCard
                }
                .padding(.horizontal, 14)
                .padding(.top, 10)
                .padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.interactively)
            .liquidGlassScreenBackground()
            .navigationTitle("Аккаунт и Anisette")
            .navigationBarTitleDisplayMode(.inline)
            .liquidGlassNavigationBar()
            .task {
                controller.prewarmLoginSessionIfNeeded()
            }
        }
    }

    // MARK: - Apple ID Login Card
    private var appleIDCard: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack {
                Label("Вход в Apple ID", systemImage: "person.badge.key.fill")
                    .font(.headline)
                Spacer()
                LiquidGlassBadge(
                    text: controller.isAuthenticated ? "Активен" : "Не выполнен",
                    icon: controller.isAuthenticated ? "checkmark.circle.fill" : "lock.fill",
                    tint: controller.isAuthenticated ? .green : .orange
                )
            }

            if controller.isAuthenticated && !controller.sessionNeedsRefreshForPurchase, let account = controller.activeAccount {
                VStack(alignment: .leading, spacing: 8) {
                    infoRow(label: "Apple ID", value: account.email)
                    infoRow(label: "Storefront", value: account.storefront)
                    if let pod = account.pod, !pod.isEmpty {
                        infoRow(label: "Store Pod", value: "p\(pod)")
                    }
                }
                .padding(12)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color.primary.opacity(0.06))
                )

                LiquidGlassGroup(spacing: 8) {
                    HStack(spacing: 8) {
                        Button {
                            controller.prepareReLoginForPurchase()
                        } label: {
                            Label("Обновить вход", systemImage: "arrow.clockwise")
                        }
                        .buttonStyle(LiquidGlassSecondaryButtonStyle(tint: .blue))

                        Button(role: .destructive) {
                            controller.signOut()
                        } label: {
                            Label("Выйти", systemImage: "rectangle.portrait.and.arrow.right")
                        }
                        .buttonStyle(LiquidGlassSecondaryButtonStyle(tint: .red))
                    }
                }
            } else {
                LiquidGlassInputRow(icon: "envelope.fill") {
                    TextField("Apple ID (email)", text: $controller.appleId)
                        .keyboardType(.emailAddress)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                        .disabled(controller.requires2FA || controller.isAuthenticating)
                }

                LiquidGlassInputRow(icon: "lock.fill") {
                    if showPassword {
                        TextField("Пароль", text: $controller.password)
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.never)
                    } else {
                        SecureField("Пароль", text: $controller.password)
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.never)
                    }
                    Button {
                        showPassword.toggle()
                    } label: {
                        Image(systemName: showPassword ? "eye.slash" : "eye")
                            .foregroundStyle(.secondary)
                            .padding(6)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                .disabled(controller.requires2FA || controller.isAuthenticating)

                if controller.requires2FA {
                    LiquidGlassInputRow(icon: "number.circle.fill") {
                        TextField("6-значный код 2FA", text: $controller.twoFactorCode)
                            .keyboardType(.numberPad)
                            .autocorrectionDisabled()
                    }
                }

                if !controller.authErrorText.isEmpty {
                    Text(controller.authErrorText)
                        .font(.caption)
                        .foregroundStyle(.red)
                }

                Button {
                    controller.signIn()
                } label: {
                    HStack(spacing: 8) {
                        if controller.isAuthenticating {
                            ProgressView().tint(.white)
                        } else {
                            Image(systemName: controller.requires2FA ? "checkmark.shield.fill" : "key.fill")
                        }
                        Text(controller.requires2FA ? "Подтвердить 2FA" : "Войти в Apple ID")
                    }
                }
                .buttonStyle(LiquidGlassPrimaryButtonStyle(tint: .blue))
                .disabled(
                    controller.isAuthenticating
                    || controller.appleId.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    || controller.password.isEmpty
                    || (controller.requires2FA && controller.twoFactorCode.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                )

                if controller.requires2FA {
                    Button("Сбросить 2FA", role: .destructive) {
                        controller.resetTwoFactor()
                    }
                    .buttonStyle(LiquidGlassSecondaryButtonStyle(tint: .red))
                } else if controller.isAuthenticated && controller.sessionNeedsRefreshForPurchase {
                    Button("Отмена") {
                        controller.sessionNeedsRefreshForPurchase = false
                    }
                    .buttonStyle(LiquidGlassSecondaryButtonStyle(tint: .secondary))
                }
            }

            Text("Статус: \(controller.authStatusText)")
                .font(.caption)
                .foregroundStyle(.secondary)
            Text("Токен сессии, DSID и kbsync хранятся только в зашифрованном iOS Keychain.")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .liquidGlassCard(cornerRadius: 22, tint: controller.isAuthenticated ? .green : .blue, padding: 14)
    }

    // MARK: - SideStore Anisette Card
    private var sideStoreAnisetteCard: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack {
                Label("SideStore Anisette", systemImage: "bolt.shield.fill")
                    .font(.headline)
                Spacer()
                LiquidGlassBadge(
                    text: controller.useSideStoreAnisette ? "Anisette + SAP" : "Только SAP",
                    tint: controller.useSideStoreAnisette ? .blue : .secondary
                )
            }

            Toggle("SideStore Anisette + FairPlay SAP", isOn: $controller.useSideStoreAnisette)
                .font(.subheadline)
                .tint(.blue)

            HStack {
                Text("Сервер")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Spacer()
                Picker("Сервер Anisette", selection: $controller.selectedAnisetteURL) {
                    ForEach(controller.anisetteServers) { server in
                        Text(server.name).tag(server.address)
                    }
                }
                .pickerStyle(.menu)
            }

            LiquidGlassInputRow(icon: "link") {
                TextField("Свой URL Anisette (необязательно)", text: $controller.customAnisetteURL)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .keyboardType(.URL)
            }

            LiquidGlassGroup(spacing: 8) {
                HStack(spacing: 8) {
                    Button {
                        controller.testSideStoreAnisette()
                    } label: {
                        HStack(spacing: 6) {
                            if controller.isTestingAnisette {
                                ProgressView().tint(.white)
                            } else {
                                Image(systemName: "waveform.path.ecg")
                            }
                            Text("Тест сервера")
                        }
                    }
                    .buttonStyle(LiquidGlassPrimaryButtonStyle(tint: .blue))
                    .disabled(controller.isTestingAnisette)

                    Button {
                        Task { await controller.refreshAnisetteServers() }
                    } label: {
                        Label("Обновить", systemImage: "arrow.triangle.2.circlepath")
                    }
                    .buttonStyle(LiquidGlassSecondaryButtonStyle(tint: .primary))
                }
            }

            Text("Статус Anisette: \(controller.anisetteStatusText)")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .liquidGlassCard(cornerRadius: 20, padding: 14)
    }

    // MARK: - Redacted Diagnostic Logs Card
    private var diagnosticLogsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Журнал (\(controller.logs.count))", systemImage: "terminal.fill")
                    .font(.headline)
                Spacer()
                if !controller.logs.isEmpty {
                    Button {
                        UIPasteboard.general.string = controller.formattedLogsText
                    } label: {
                        Image(systemName: "doc.on.doc")
                            .font(.subheadline)
                            .padding(8)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    Button(role: .destructive) {
                        controller.logs.removeAll()
                    } label: {
                        Image(systemName: "trash")
                            .font(.subheadline)
                            .foregroundStyle(.red)
                            .padding(8)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }

            if controller.logs.isEmpty {
                Text("Событий пока нет.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                LazyVStack(alignment: .leading, spacing: 8) {
                    ForEach(controller.logs.prefix(35)) { entry in
                        VStack(alignment: .leading, spacing: 2) {
                            HStack {
                                Text("[\(entry.formattedTime)] \(entry.category)")
                                    .font(.caption2.monospaced())
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Text(entry.level.rawValue)
                                    .font(.caption2.monospaced().bold())
                                    .foregroundStyle(colorForLevel(entry.level))
                            }
                            Text(entry.message)
                                .font(.caption.monospaced())
                                .foregroundStyle(.primary)
                        }
                        .padding(8)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(Color.primary.opacity(0.05))
                        )
                    }
                }
            }
        }
        .liquidGlassCard(cornerRadius: 22, padding: 14)
    }

    private func infoRow(label: String, value: String) -> some View {
        HStack {
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(.caption.monospaced().weight(.semibold))
                .lineLimit(1)
        }
    }

    private func colorForLevel(_ level: VaultLogEntry.Level) -> Color {
        switch level {
        case .info: return .secondary
        case .success: return .green
        case .warning: return .orange
        case .error: return .red
        }
    }
}
