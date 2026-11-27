import Foundation
import SwiftUI
import MapleSAP

enum CuratedListSource: String, CaseIterable, Identifiable {
    case popular = "Все .txt"
    case custom = "Свой .txt"
    case byIOS = "По iOS"

    var id: String { rawValue }
}

@MainActor
final class PreparedAppleLoginSession {
    var email: String
    let identity: MachineIdentity
    let loginTransport: AnisetteAuthenticatedTransport
    private let sapTransport = AppleSAPTransport()
    private var signer: SAPSession?
    private var prepareTask: Task<SAPSession, Error>?
    private var closed = false
    var endpoint: URL?
    private(set) var expiresAt = Date.distantPast

    init(email: String = "", cookies: [StoreCookie] = [], anisetteHeaders: [String: String] = [:]) throws {
        self.email = email
        self.identity = try KeychainMachineIdentity.loadOrCreate()
        self.loginTransport = AnisetteAuthenticatedTransport(
            cookies: cookies,
            isolatedConnections: true,
            anisetteHeaders: anisetteHeaders
        )
    }

    func canReuse(for email: String) -> Bool {
        guard !closed else { return false }
        let emailMatches = self.email.isEmpty || self.email == email
        guard emailMatches else { return false }
        if signer != nil && expiresAt > Date() {
            return true
        }
        return prepareTask != nil
    }

    func prepare(progress: @escaping (AuthenticationStage) -> Void) async throws -> SAPSession {
        guard !closed else { throw CancellationError() }
        if let signer, expiresAt > Date() {
            progress(.prepared)
            return signer
        }
        if let existingTask = prepareTask {
            return try await existingTask.value
        }

        let task = Task<SAPSession, Error> { @MainActor in
            progress(.bag)
            let config = try await SAPProtocol(transport: self.sapTransport).bag(identity: self.identity)
            self.endpoint = try AuthenticationEndpoint.validate(config.authenticationURL)
            progress(.sap)
            let created = try SAPSession(guest: NativeSAPGuest(), transport: self.sapTransport)
            self.signer = created
            try await created.initialize(configuration: config, identity: self.identity)
            try Task.checkCancellation()
            guard !self.closed else { throw CancellationError() }
            self.expiresAt = Date().addingTimeInterval(300)
            return created
        }
        self.prepareTask = task
        do {
            let result = try await task.value
            self.prepareTask = nil
            return result
        } catch {
            self.prepareTask = nil
            throw error
        }
    }

    func close() async {
        guard !closed else { return }
        closed = true
        prepareTask?.cancel()
        prepareTask = nil
        sapTransport.close()
        loginTransport.close()
        if let signer {
            await signer.close()
        }
    }
}

@MainActor
final class VaultController: ObservableObject {
    // MARK: - Navigation (0: Популярные, 1: Удалённые/ID, 2: Поиск, 3: Файлы IPA, 4: Аккаунт)
    @Published var selectedTab: Int = 0

    // MARK: - Persistent Tab Selections (Preserved Across Tab Switches)
    @Published var selectedListSource: CuratedListSource = .popular
    @Published var selectedListFilter: PopularListFilter = .all
    @Published var selectedIOSMajor: Int? = nil
    @Published var listSearchText: String = ""
    @Published var extractorVersionFilter: String = ""

    // MARK: - Popular & .txt Lists (IPA_Downloader compatible)
    @Published var popularApps: [CuratedAppEntry] = []
    @Published var customApps: [CuratedAppEntry] = []
    @Published var customListRawText: String = ""
    @Published var isSyncingPopularList: Bool = false
    @Published var isCheckingAvailability: Bool = false
    @Published var availabilityProgress: Double = 0
    @Published var availabilityStatusText: String = ""

    // MARK: - Account Ownership Check State
    @Published var isCheckingAccountOwnership: Bool = false
    @Published var accountCheckProgress: Double = 0
    @Published var accountCheckStatusText: String = ""
    @Published var autoAcquireFreeOnAccountCheck: Bool = UserDefaults.standard.object(forKey: "autoAcquireFreeOnAccountCheck") as? Bool ?? false {
        didSet { UserDefaults.standard.set(autoAcquireFreeOnAccountCheck, forKey: "autoAcquireFreeOnAccountCheck") }
    }
    @Published var isAcquiringLicense: Bool = false
    @Published var sessionNeedsRefreshForPurchase: Bool = false

    // MARK: - SideStore Anisette State
    @Published var useSideStoreAnisette: Bool = UserDefaults.standard.object(forKey: "useSideStoreAnisette") as? Bool ?? true {
        didSet { UserDefaults.standard.set(useSideStoreAnisette, forKey: "useSideStoreAnisette") }
    }
    @Published var anisetteServers: [SideStoreAnisetteServer] = SideStoreAnisetteServer.builtInServers
    @Published var selectedAnisetteURL: String = UserDefaults.standard.string(forKey: "selectedAnisetteURL") ?? SideStoreAnisetteServer.builtInServers[0].address {
        didSet { UserDefaults.standard.set(selectedAnisetteURL, forKey: "selectedAnisetteURL") }
    }
    @Published var customAnisetteURL: String = UserDefaults.standard.string(forKey: "customAnisetteURL") ?? "" {
        didSet { UserDefaults.standard.set(customAnisetteURL, forKey: "customAnisetteURL") }
    }
    @Published var anisetteStatusText: String = "Готово к работе"
    @Published var isTestingAnisette: Bool = false
    @Published var lastAnisettePayload: SideStoreAnisettePayload?

    // MARK: - Auth State
    @Published var appleId: String = ""
    @Published var password: String = ""
    @Published var twoFactorCode: String = ""
    @Published var requires2FA: Bool = false
    @Published var isAuthenticating: Bool = false
    @Published var isAuthenticated: Bool = false
    @Published var activeAccount: StoreAccount?
    @Published var authStatusText: String = "Не выполнен вход"
    @Published var authErrorText: String = ""

    // MARK: - Deleted App / Extractor State
    @Published var appInput: String = ""
    @Published var manualVersionInput: String = ""
    @Published var isInspecting: Bool = false
    @Published var resolvedApp: ResolvedAppBundle?
    @Published var inspectedInputAvailability: AppAvailabilityStatus = .unchecked
    @Published var inspectedInputIconURL: String?
    @Published var extractorStatusText: String = ""
    @Published var extractorErrorText: String = ""

    // MARK: - Download State
    @Published var isDownloading: Bool = false
    @Published var downloadProgress: Double = 0
    @Published var downloadDetailText: String = ""
    @Published var activeDownloadTitle: String = ""
    @Published var lastCompletedRecord: DownloadRecord?
    @Published var downloads: [DownloadRecord] = []

    // MARK: - Catalog Search State
    @Published var searchQuery: String = ""
    @Published var searchCountry: String = "ru"
    @Published var searchResults: [ITunesSearchItem] = []
    @Published var isSearching: Bool = false

    // MARK: - Logs
    @Published var logs: [VaultLogEntry] = []

    private let anisetteClient = SideStoreAnisetteClient()
    private let catalogService = AppCatalogService()
    private var storeSession: StoreSession?
    private var storeTransport: AppleAuthenticationTransport?
    private var preparedLogin: PreparedAppleLoginSession?
    private var pendingCookies: [StoreCookie] = []
    private var authTask: Task<Void, Never>?
    private var prewarmTask: Task<Void, Never>?
    private var downloadTask: Task<Void, Never>?
    private var searchTask: Task<Void, Never>?
    private var availabilityTask: Task<Void, Never>?
    private var accountCheckTask: Task<Void, Never>?
    private var didBootstrap = false

    var availableCustomIOSVersions: [Int] {
        var set = Set<Int>()
        for entry in customApps {
            for ios in entry.iosVersionMap.keys {
                set.insert(ios)
            }
        }
        return set.sorted()
    }

    func bootstrap() {
        guard !didBootstrap else { return }
        didBootstrap = true
        downloads = DownloadRecord.loadAll()
        popularApps = catalogService.loadBundledOrCachedPopularList()
        customListRawText = catalogService.loadCustomListRawText()
        customApps = catalogService.loadCustomList()
        restoreSavedAccount()

        log(.info, category: "List", "Загружено: AppsList.txt \(popularApps.count), свой .txt \(customApps.count)")

        Task {
            await refreshAnisetteServers()
        }

        // Automatically check the 20 freshest RU Top IDs first, then custom .txt + top 40 of AppsList
        let topIDs = AppCatalogService.ruTopDefinitions.map(\.id)
        let statusByID = Dictionary((popularApps + customApps).map { ($0.id, $0.status) }, uniquingKeysWith: { first, _ in first })
        let initialCandidates = topIDs + customApps.map(\.id) + popularApps.prefix(40).map(\.id)
        let initialUnchecked = initialCandidates.filter { (statusByID[$0] ?? .unchecked) == .unchecked }
        if !initialUnchecked.isEmpty {
            checkAvailability(appIDs: initialUnchecked, label: "Проверка Топ RU и списка")
        }
    }

    // MARK: - Logging (redacted)
    func log(_ level: VaultLogEntry.Level, category: String, _ message: String) {
        var clean = message
        for secret in [password, activeAccount?.passwordToken ?? "", activeAccount?.dsid ?? ""] where !secret.isEmpty {
            clean = clean.replacingOccurrences(of: secret, with: "[redacted]")
        }
        logs.insert(VaultLogEntry(timestamp: Date(), level: level, category: category, message: clean), at: 0)
        if logs.count > 200 {
            logs.removeLast(logs.count - 200)
        }
    }

    var formattedLogsText: String {
        logs.reversed().map { "[\($0.formattedTime)] [\($0.level.rawValue)] [\($0.category)] \($0.message)" }.joined(separator: "\n")
    }

    // MARK: - Shared List Mutation Helper (Avoids Duplicate Loops & Unnecessary Diffs)
    private func mutateCuratedEntries(_ transform: (inout CuratedAppEntry) -> Bool) {
        var nextPopular = popularApps
        var popularChanged = false
        for idx in nextPopular.indices where transform(&nextPopular[idx]) {
            popularChanged = true
        }
        if popularChanged { popularApps = nextPopular }

        var nextCustom = customApps
        var customChanged = false
        for idx in nextCustom.indices where transform(&nextCustom[idx]) {
            customChanged = true
        }
        if customChanged { customApps = nextCustom }
    }

    // MARK: - Popular & .txt Lists + Deleted-Status Checker
    func syncPopularListFromGitHub() {
        guard !isSyncingPopularList else { return }
        isSyncingPopularList = true
        availabilityStatusText = "Загрузка AppsList.txt с GitHub…"
        Task {
            defer { isSyncingPopularList = false }
            do {
                let updated = try await catalogService.syncPopularListFromGitHub()
                popularApps = updated
                applySavedAccountOwnershipCache()
                availabilityStatusText = "Список обновлён: \(updated.count) приложений"
                log(.success, category: "List", "Синхронизирован AppsList.txt с GitHub (\(updated.count) шт.)")
                let unchecked = updated.prefix(120).filter { $0.status == .unchecked }.map(\.id)
                if !unchecked.isEmpty {
                    checkAvailability(appIDs: unchecked, label: "Проверка новых позиций")
                }
            } catch {
                availabilityStatusText = "Не удалось загрузить AppsList.txt"
                log(.error, category: "List", "Ошибка загрузки AppsList.txt: \(error.localizedDescription)")
            }
        }
    }

    func saveCustomListText(_ text: String) {
        do {
            let parsed = try catalogService.saveCustomListRawText(text)
            customListRawText = text
            customApps = parsed
            applySavedAccountOwnershipCache()
            availabilityStatusText = "Сохранён свой .txt: \(parsed.count) шт."
            log(.success, category: "List", "Обновлён AppsListCustom.txt (\(parsed.count) приложений)")
            if !parsed.isEmpty {
                checkAvailability(appIDs: parsed.map(\.id), label: "Проверка своего .txt")
            }
        } catch {
            availabilityStatusText = "Ошибка сохранения .txt"
            log(.error, category: "List", "Ошибка сохранения AppsListCustom.txt: \(error.localizedDescription)")
        }
    }

    func importCustomTxtFile(url: URL) {
        let accessed = url.startAccessingSecurityScopedResource()
        defer {
            if accessed { url.stopAccessingSecurityScopedResource() }
        }
        do {
            let text = try String(contentsOf: url, encoding: .utf8)
            saveCustomListText(text)
            log(.success, category: "List", "Импортирован файл \(url.lastPathComponent)")
        } catch {
            availabilityStatusText = "Не удалось прочитать файл .txt"
            log(.error, category: "List", "Ошибка чтения .txt: \(error.localizedDescription)")
        }
    }

    func checkAvailabilityForSource(_ source: CuratedListSource, onlyUnchecked: Bool = false) {
        let items: [CuratedAppEntry]
        switch source {
        case .popular: items = popularApps
        case .custom: items = customApps
        case .byIOS: items = customApps.filter { !$0.iosVersionMap.isEmpty }
        }
        let targetIDs = (onlyUnchecked ? items.filter { $0.status == .unchecked } : items).map(\.id)
        guard !targetIDs.isEmpty else {
            availabilityStatusText = "Все приложения уже проверены"
            return
        }
        checkAvailability(appIDs: targetIDs, label: "Проверка: \(source.rawValue)")
    }

    func checkAvailability(appIDs: [String], label: String) {
        availabilityTask?.cancel()
        var seen = Set<String>()
        let uniqueIDs = appIDs.filter { seen.insert($0).inserted }
        guard !uniqueIDs.isEmpty else { return }

        isCheckingAvailability = true
        availabilityProgress = 0
        availabilityStatusText = "\(label) (0/\(uniqueIDs.count))…"

        let idSet = Set(uniqueIDs)
        mutateCuratedEntries { entry in
            guard idSet.contains(entry.id), entry.status == .unchecked else { return false }
            entry.status = .checking
            return true
        }

        availabilityTask = Task {
            defer {
                isCheckingAvailability = false
                availabilityTask = nil
            }
            let updates = await catalogService.checkAvailability(appIDs: uniqueIDs, chunkSize: 80) { [weak self] chunk, processed, total in
                Task { @MainActor in
                    guard let self else { return }
                    self.applyMetadataUpdates(chunk)
                    self.availabilityProgress = Double(processed) / Double(max(1, total))
                    self.availabilityStatusText = "\(label): \(processed) / \(total)"
                }
            }
            if !Task.isCancelled {
                applyMetadataUpdates(updates)
                let deletedCount = updates.values.filter { $0.status.isDeleted }.count
                availabilityProgress = 1.0
                availabilityStatusText = "Проверено \(updates.count) • удалённых: \(deletedCount)"
                log(.success, category: "Check", "Проверено \(updates.count) приложений (удалённых/нет в RU: \(deletedCount))")
            }
        }
    }

    func cancelAvailabilityCheck() {
        availabilityTask?.cancel()
        isCheckingAvailability = false
        availabilityStatusText = "Проверка остановлена"
    }

    private func applyMetadataUpdates(_ updates: [String: CachedAppMetadata]) {
        guard !updates.isEmpty else { return }
        mutateCuratedEntries { entry in
            guard let meta = updates[entry.id] else { return false }
            var changed = false
            if entry.status != meta.status { entry.status = meta.status; changed = true }
            if let icon = meta.iconURL, entry.iconURL != icon { entry.iconURL = icon; changed = true }
            if let bundle = meta.bundleID, entry.bundleID != bundle { entry.bundleID = bundle; changed = true }
            if let artist = meta.artistName, entry.artistName != artist { entry.artistName = artist; changed = true }
            if let ver = meta.storeVersion, entry.storeVersion != ver { entry.storeVersion = ver; changed = true }
            return changed
        }
    }

    // MARK: - Per-Account Ownership Check (Selected/Filtered List on Apple ID)
    func applySavedAccountOwnershipCache() {
        guard let dsid = activeAccount?.dsid, !dsid.isEmpty else {
            applyAccountStatusUpdates([:], resetUnlisted: true)
            return
        }
        let cache = catalogService.loadAccountOwnershipCache(dsid: dsid)
        applyAccountStatusUpdates(cache, resetUnlisted: true)
    }

    private func applyAccountStatusUpdates(_ updates: [String: AccountOwnershipStatus], resetUnlisted: Bool = false) {
        mutateCuratedEntries { entry in
            if let next = updates[entry.id] {
                guard entry.accountStatus != next else { return false }
                entry.accountStatus = next
                return true
            } else if resetUnlisted && entry.accountStatus != .unchecked {
                entry.accountStatus = .unchecked
                return true
            }
            return false
        }
    }

    func cancelAccountOwnershipCheck() {
        accountCheckTask?.cancel()
        isCheckingAccountOwnership = false
        accountCheckStatusText = "Проверка аккаунта остановлена"
    }

    func checkAccountOwnership(for entries: [CuratedAppEntry], onlyUnchecked: Bool = false) {
        guard isAuthenticated, let account = activeAccount else {
            accountCheckStatusText = "Войдите в Apple ID на вкладке «Вход», чтобы проверить покупки"
            selectedTab = 4
            return
        }
        guard !isInspecting && !isDownloading else {
            accountCheckStatusText = "Дождитесь завершения текущей операции"
            return
        }

        accountCheckTask?.cancel()

        var seen = Set<String>()
        let uniqueEntries = entries.filter { seen.insert($0.id).inserted }
        let filteredTargets = onlyUnchecked
            ? uniqueEntries.filter { $0.accountStatus == .unchecked || $0.accountStatus == .unavailable }
            : uniqueEntries

        guard !filteredTargets.isEmpty else {
            accountCheckStatusText = "Все приложения из выбранного списка уже проверены"
            return
        }

        let maxBatch = 50
        let wasCapped = filteredTargets.count > maxBatch
        let targets = Array(filteredTargets.prefix(maxBatch))
        let dsid = account.dsid
        let shouldAutoAcquire = autoAcquireFreeOnAccountCheck

        isCheckingAccountOwnership = true
        accountCheckProgress = 0
        accountCheckStatusText = shouldAutoAcquire
            ? "Подготовка проверки и покупки (\(targets.count) шт.)…"
            : "Подготовка проверки на аккаунте (\(targets.count) шт.)…"

        accountCheckTask = Task {
            defer {
                isCheckingAccountOwnership = false
                accountCheckTask = nil
            }

            do {
                let session = try await getStoreSession()
                var cache = catalogService.loadAccountOwnershipCache(dsid: dsid)
                var ownedCount = 0
                var acquiredCount = 0
                var notOwnedCount = 0
                var checkedCount = 0
                let total = targets.count

                log(.info, category: "AccountCheck", "Старт проверки \(total) приложений на аккаунте \(account.email) (автопокупка: \(shouldAutoAcquire ? "вкл" : "выкл"))")

                accountLoop: for (index, entry) in targets.enumerated() {
                    if Task.isCancelled { break }

                    applyAccountStatusUpdates([entry.id: .checking])
                    accountCheckStatusText = "Аккаунт \(index + 1)/\(total): \(entry.name)"

                    var resolvedStatus: AccountOwnershipStatus = .unavailable
                    do {
                        let result = try await session.inspectDeleted(appID: entry.id)
                        resolvedStatus = .owned
                        ownedCount += 1

                        if let icon = StoreMetadataInspector.extractIconURL(from: result.download.metadata) {
                            catalogService.recordResolvedIcon(
                                appID: entry.id,
                                iconURL: icon,
                                bundleID: result.app.bundleID,
                                status: nil
                            )
                            let iconPatch = CachedAppMetadata(
                                appID: entry.id,
                                status: entry.status,
                                iconURL: icon,
                                bundleID: result.app.bundleID,
                                artistName: entry.artistName,
                                storeVersion: entry.storeVersion,
                                updatedAt: Date()
                            )
                            applyMetadataUpdates([entry.id: iconPatch])
                        }
                    } catch is CancellationError {
                        applyAccountStatusUpdates([entry.id: cache[entry.id] ?? .unchecked])
                        break accountLoop
                    } catch let storeErr as StoreError {
                        switch storeErr {
                        case .licenseRequired:
                            if shouldAutoAcquire && entry.status != .deletedGlobally {
                                accountCheckStatusText = "Покупка \(index + 1)/\(total): \(entry.name)…"
                                do {
                                    let preferredCountry: String? = entry.status == .deletedInRUAvailableUS ? "us" : nil
                                    try await session.acquireFreeLicense(appID: entry.id, country: preferredCountry, skipLookup: false)
                                    sessionNeedsRefreshForPurchase = false
                                    resolvedStatus = .owned
                                    ownedCount += 1
                                    acquiredCount += 1
                                    log(.success, category: "Purchase", "Приобретено на аккаунт: \(entry.name) (ID \(entry.id))")
                                } catch is CancellationError {
                                    applyAccountStatusUpdates([entry.id: cache[entry.id] ?? .unchecked])
                                    break accountLoop
                                } catch let buyErr as StoreError where buyErr == .sessionExpired {
                                    sessionNeedsRefreshForPurchase = true
                                    applyAccountStatusUpdates([entry.id: cache[entry.id] ?? .unchecked])
                                    catalogService.saveAccountOwnershipCache(cache, dsid: dsid)
                                    accountCheckStatusText = "Токен покупок истёк — обновите вход на вкладке «Вход»"
                                    log(.error, category: "AccountCheck", "Сессия покупок истекла (2034) — требуется повторный вход")
                                    return
                                } catch {
                                    resolvedStatus = .notOwned
                                    notOwnedCount += 1
                                }
                            } else {
                                resolvedStatus = .notOwned
                                notOwnedCount += 1
                            }
                        case .sessionExpired:
                            sessionNeedsRefreshForPurchase = true
                            applyAccountStatusUpdates([entry.id: cache[entry.id] ?? .unchecked])
                            catalogService.saveAccountOwnershipCache(cache, dsid: dsid)
                            accountCheckStatusText = "Сессия Apple ID истекла — обновите вход на вкладке «Вход»"
                            log(.error, category: "AccountCheck", "Сессия истекла во время проверки списка")
                            return
                        default:
                            resolvedStatus = .unavailable
                        }
                    } catch {
                        resolvedStatus = .unavailable
                    }

                    checkedCount += 1
                    cache[entry.id] = resolvedStatus
                    applyAccountStatusUpdates([entry.id: resolvedStatus])
                    accountCheckProgress = Double(checkedCount) / Double(max(1, total))

                    if checkedCount % 5 == 0 {
                        catalogService.saveAccountOwnershipCache(cache, dsid: dsid)
                    }

                    if index + 1 < total && !Task.isCancelled {
                        try? await Task.sleep(nanoseconds: 80_000_000)
                    }
                }

                catalogService.saveAccountOwnershipCache(cache, dsid: dsid)

                if !Task.isCancelled {
                    accountCheckProgress = 1.0
                    let capNote = wasCapped ? " (первые \(maxBatch))" : ""
                    let addedNote = acquiredCount > 0 ? " (добавлено: \(acquiredCount))" : ""
                    accountCheckStatusText = "На аккаунте: \(ownedCount) из \(checkedCount)\(addedNote) • нет: \(notOwnedCount)\(capNote)"
                    log(.success, category: "AccountCheck", "Проверено \(checkedCount) шт.: на аккаунте \(ownedCount), куплено новых \(acquiredCount), нет лицензии \(notOwnedCount)")
                }
            } catch is CancellationError {
                accountCheckStatusText = "Проверка аккаунта отменена"
            } catch {
                let msg = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
                accountCheckStatusText = "Ошибка проверки: \(msg)"
                log(.error, category: "AccountCheck", msg)
            }
        }
    }

    func openCuratedApp(_ entry: CuratedAppEntry, externalVersionID: String = "") {
        appInput = entry.id
        manualVersionInput = externalVersionID
        inspectedInputIconURL = entry.iconURL
        inspectedInputAvailability = entry.status
        selectedTab = 1
        let preferDirectDeleted = entry.status == .deletedGlobally || entry.status == .deletedInRUAvailableUS
        inspectApp(forceDirectDeleted: preferDirectDeleted)
    }

    func checkEnteredAppIDStatus() {
        guard let numericID = AppIDParser.extractNumericID(from: appInput) else { return }
        inspectedInputAvailability = .checking
        Task {
            let meta = await catalogService.lookupSingleStatus(appID: numericID)
            inspectedInputAvailability = meta.status
            if let icon = meta.iconURL {
                inspectedInputIconURL = icon
            }
            applyMetadataUpdates([numericID: meta])
        }
    }

    // MARK: - SideStore Anisette Management
    func refreshAnisetteServers() async {
        let fetched = await anisetteClient.fetchOfficialServerList()
        if !fetched.isEmpty {
            anisetteServers = fetched
            log(.info, category: "Anisette", "Загружен список SideStore серверов: \(fetched.count) шт.")
        }
    }

    func activePreferredAnisetteAddress() -> String {
        let custom = customAnisetteURL.trimmingCharacters(in: .whitespacesAndNewlines)
        return custom.hasPrefix("https://") ? custom : selectedAnisetteURL
    }

    func testSideStoreAnisette() {
        guard !isTestingAnisette else { return }
        isTestingAnisette = true
        anisetteStatusText = "Быстрый опрос серверов SideStore…"
        Task {
            defer { isTestingAnisette = false }
            do {
                let payload = try await anisetteClient.fetchWithFailover(
                    preferredAddress: activePreferredAnisetteAddress(),
                    servers: anisetteServers
                )
                lastAnisettePayload = payload
                selectedAnisetteURL = payload.serverAddress
                anisetteStatusText = "OK: \(payload.serverName) (\(payload.latencyMs) мс)"
                log(.success, category: "Anisette", "Anisette готов: \(payload.serverName) за \(payload.latencyMs) мс (RINFO=\(payload.routingInfo))")
            } catch {
                anisetteStatusText = "Ошибка: \(error.localizedDescription)"
                log(.error, category: "Anisette", error.localizedDescription)
            }
        }
    }

    private func fetchAnisetteAuthHeadersIfEnabled() async -> [String: String] {
        guard useSideStoreAnisette else {
            return [:]
        }
        do {
            let payload = try await anisetteClient.fetchWithFailover(
                preferredAddress: activePreferredAnisetteAddress(),
                servers: anisetteServers
            )
            lastAnisettePayload = payload
            anisetteStatusText = "OK: \(payload.serverName) (\(payload.latencyMs) мс)"
            log(.success, category: "Anisette", "SideStore Anisette: \(payload.serverName) (\(payload.latencyMs) мс)")
            return payload.authHeaders()
        } catch {
            anisetteStatusText = "Fallback: только FairPlay SAP"
            log(.warning, category: "Anisette", "Anisette недоступен — вход через чистый FairPlay SAP")
            return [:]
        }
    }

    // MARK: - Pre-Warm FairPlay SAP Session (Anonymous — Cuts Login Time in Half!)
    func prewarmLoginSessionIfNeeded() {
        guard !isAuthenticated || sessionNeedsRefreshForPurchase else { return }
        guard !isAuthenticating else { return }
        if let existing = preparedLogin, existing.canReuse(for: appleId.trimmingCharacters(in: .whitespacesAndNewlines)) {
            return
        }
        prewarmTask?.cancel()
        prewarmTask = Task {
            do {
                let prepared = try PreparedAppleLoginSession(email: "")
                self.preparedLogin = prepared
                _ = try await prepared.prepare { _ in }
                log(.info, category: "SAP", "FairPlay SAP прогрет заранее — вход будет мгновенным")
            } catch {
                if let failed = self.preparedLogin {
                    self.preparedLogin = nil
                    await failed.close()
                }
            }
        }
    }

    // MARK: - Apple ID Authentication (Fast Parallel SideStore Anisette + Native FairPlay SAP)
    func restoreSavedAccount() {
        do {
            guard let saved = try KeychainStoreAccount().load() else { return }
            try saved.validate(identity: KeychainMachineIdentity.loadOrCreate())
            activeAccount = saved
            appleId = saved.email
            isAuthenticated = true
            sessionNeedsRefreshForPurchase = false
            authStatusText = "Сессия восстановлена: \(saved.email)"
            applySavedAccountOwnershipCache()
            log(.success, category: "Auth", "Сохранённая сессия восстановлена из Keychain (\(saved.email))")
        } catch {
            log(.warning, category: "Auth", "Не удалось восстановить сохранённую сессию — требуется повторный вход")
        }
    }

    func prepareReLoginForPurchase() {
        if let email = activeAccount?.email, !email.isEmpty {
            appleId = email
        }
        resetTwoFactor()
        sessionNeedsRefreshForPurchase = true
        selectedTab = 4
        prewarmLoginSessionIfNeeded()
    }

    func signIn() {
        let email = appleId.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !isAuthenticating, !email.isEmpty, !password.isEmpty else { return }
        let secret = password
        let code = requires2FA ? twoFactorCode : ""
        let challengeCookies = requires2FA ? pendingCookies : []

        isAuthenticating = true
        authErrorText = ""
        authStatusText = requires2FA ? "Отправка кода 2FA…" : "Инициализация SAP и Anisette…"

        authTask = Task {
            defer {
                isAuthenticating = false
                authTask = nil
            }
            var currentPrep: PreparedAppleLoginSession?
            var keepPrepared = false

            do {
                _ = try TwoFactorAuthentication.normalize(code)

                // Reuse warm/pre-warmed SAP session if available; otherwise initialize SAP + race Anisette in PARALLEL!
                let prepared: PreparedAppleLoginSession
                if let existing = preparedLogin, existing.canReuse(for: email) {
                    existing.email = email
                    prepared = existing
                    log(.info, category: "SAP", "Используется готовая SAP-сессия")
                } else {
                    if let existing = preparedLogin {
                        await existing.close()
                    }
                    preparedLogin = nil
                    prepared = try PreparedAppleLoginSession(email: email, cookies: challengeCookies)
                    preparedLogin = prepared
                }
                currentPrep = prepared

                // Run SideStore Anisette 4-way race and SAP bag/initialization concurrently!
                async let anisetteHeadersTask = fetchAnisetteAuthHeadersIfEnabled()
                let signer = try await prepared.prepare { stage in
                    self.authStatusText = Self.localizedAuthStage(stage)
                    self.log(.info, category: "SAP", stage.rawValue)
                }
                let anisetteHeaders = await anisetteHeadersTask
                prepared.loginTransport.updateAnisetteHeaders(anisetteHeaders)

                guard let endpoint = prepared.endpoint else { throw CancellationError() }

                func runLogin() async throws -> AuthenticationOutcome {
                    let authentication = AppleAuthentication(
                        transport: prepared.loginTransport,
                        signer: signer,
                        persistence: KeychainStoreAccount(),
                        diagnostic: { [weak self] event in
                            await MainActor.run {
                                self?.log(.info, category: "Auth", event)
                            }
                        },
                        automaticRecovery: false
                    )
                    return try await authentication.login(
                        email: email,
                        password: secret,
                        code: code,
                        identity: prepared.identity,
                        endpoint: prepared.endpoint ?? endpoint,
                        resolvedEndpoint: { resolved in
                            await MainActor.run {
                                prepared.endpoint = resolved
                            }
                        }
                    ) { stage in
                        await MainActor.run {
                            self.authStatusText = Self.localizedAuthStage(stage)
                            self.log(.info, category: "Auth", stage.rawValue)
                        }
                    }
                }

                let outcome: AuthenticationOutcome
                do {
                    outcome = try await runLogin()
                } catch let firstError where !anisetteHeaders.isEmpty && Self.shouldFallbackWithoutAnisette(firstError) {
                    // Instant automatic fallback: if third-party SideStore Anisette headers triggered a rejection,
                    // retry immediately with pure on-device FairPlay SAP on the already-warm SAPSession!
                    log(.warning, category: "Auth", "Anisette отклонён Apple — мгновенный повтор через чистый FairPlay SAP")
                    authStatusText = "Повтор через чистый FairPlay SAP…"
                    prepared.loginTransport.updateAnisetteHeaders([:])
                    outcome = try await runLogin()
                }

                switch outcome {
                case .twoFactorRequired(let cookies):
                    pendingCookies = cookies
                    keepPrepared = true
                    requires2FA = true
                    twoFactorCode = ""
                    authStatusText = "Введите 6-значный код 2FA с доверенного устройства"
                    log(.warning, category: "2FA", "Apple запросил 6-значный код подтверждения")

                case .authenticated(let account):
                    resetStoreSession()
                    activeAccount = account
                    isAuthenticated = true
                    sessionNeedsRefreshForPurchase = false
                    requires2FA = false
                    password = ""
                    twoFactorCode = ""
                    pendingCookies = []
                    authStatusText = "Вход выполнен: \(account.email)"
                    applySavedAccountOwnershipCache()
                    log(.success, category: "Auth", "Успешный вход! Storefront=\(account.storefront), pod=\(account.pod ?? "default")")
                }
            } catch is CancellationError {
                authStatusText = "Вход отменён"
                log(.warning, category: "Auth", "Вход отменён")
            } catch {
                if let prep = currentPrep {
                    if requires2FA {
                        pendingCookies = await prep.loginTransport.cookies()
                    }
                    if let authErr = error as? AuthenticationError {
                        switch authErr {
                        case .http, .network, .rateLimited, .retryLater, .invalidResponse, .verificationRejected, .invalidCode:
                            keepPrepared = true
                        default:
                            break
                        }
                    }
                }
                let message = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
                authErrorText = message
                authStatusText = "Ошибка входа"
                twoFactorCode = ""
                log(.error, category: "Auth", message)
            }

            if let prep = currentPrep, !keepPrepared {
                if preparedLogin === prep {
                    preparedLogin = nil
                }
                await prep.close()
            }
        }
    }

    private static func shouldFallbackWithoutAnisette(_ error: Error) -> Bool {
        if error is CancellationError { return false }
        if let authErr = error as? AuthenticationError {
            switch authErr {
            case .invalidCredentials, .invalidCode, .accountDisabled:
                return false
            default:
                return true
            }
        }
        return false
    }

    private static func localizedAuthStage(_ stage: AuthenticationStage) -> String {
        switch stage {
        case .bag: return "Загрузка конфигурации Apple…"
        case .sap: return "Инициализация FairPlay SAP…"
        case .signing: return "Подпись запроса…"
        case .authenticating: return "Подключение к Apple ID…"
        case .redirect: return "Перенаправление на сервер Apple…"
        case .retrying: return "Повторная попытка…"
        case .prepared: return "Быстрый вход (SAP готов)…"
        case .twoFactor: return "Код 2FA отправлен на ваше устройство"
        case .saving: return "Сохранение сессии в Keychain…"
        }
    }

    func resetTwoFactor() {
        authTask?.cancel()
        if let prep = preparedLogin {
            preparedLogin = nil
            Task { await prep.close() }
        }
        requires2FA = false
        twoFactorCode = ""
        pendingCookies = []
        authErrorText = ""
        authStatusText = "Готово к новому входу"
    }

    func signOut() {
        authTask?.cancel()
        prewarmTask?.cancel()
        downloadTask?.cancel()
        accountCheckTask?.cancel()
        isCheckingAccountOwnership = false
        accountCheckStatusText = ""
        sessionNeedsRefreshForPurchase = false
        resetTwoFactor()
        resetStoreSession()
        try? KeychainKBSync().clear()
        try? KeychainStoreAccount().clear()
        activeAccount = nil
        isAuthenticated = false
        password = ""
        resolvedApp = nil
        applyAccountStatusUpdates([:], resetUnlisted: true)
        authStatusText = "Выход выполнен"
        log(.info, category: "Auth", "Сессия и kbsync очищены")
    }

    // MARK: - StoreSession Factory (Clean AppleAuthenticationTransport — Zero Stale Anisette Headers!)
    private func resetStoreSession() {
        storeTransport?.close()
        storeTransport = nil
        storeSession = nil
    }

    private func getStoreSession() async throws -> StoreSession {
        if let existing = storeSession {
            return existing
        }
        guard let account = activeAccount else {
            throw AuthenticationError.invalidSession
        }
        // IMPORTANT (ipatool / WaffleStore parity):
        // Store commerce & buyProduct MUST NOT carry frozen third-party Anisette OTP headers
        // (X-Apple-AMD / X-Apple-I-Time), which expire after ~60s and cause Apple error 1008/2042 ("session expired")!
        let transport = AppleAuthenticationTransport(
            cookies: account.cookies,
            isolatedConnections: false
        )
        let session = try StoreSession(
            account: account,
            identity: KeychainMachineIdentity.loadOrCreate(),
            transport: transport,
            generator: NativeKBSyncGenerator(),
            persistence: KeychainKBSync(),
            progress: { [weak self] stage in
                await MainActor.run {
                    self?.extractorStatusText = stage.rawValue
                    self?.downloadDetailText = stage.rawValue
                    self?.log(.info, category: "Store", stage.rawValue)
                }
            },
            diagnostic: { [weak self] event in
                await MainActor.run {
                    self?.log(.info, category: "StoreDiag", event)
                }
            }
        )
        self.storeTransport = transport
        self.storeSession = session
        return session
    }

    // MARK: - Direct Deleted App & Version Discovery (Works even for unowned App Store apps!)
    func inspectApp(forceDirectDeleted: Bool) {
        let rawInput = appInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !rawInput.isEmpty else {
            extractorErrorText = "Введите числовой App ID (например, 6756064549) или ссылку App Store."
            return
        }
        let cleanVersion = manualVersionInput.trimmingCharacters(in: .whitespacesAndNewlines)

        isInspecting = true
        extractorErrorText = ""
        extractorStatusText = forceDirectDeleted
            ? "Прямой запрос приложения и списка версий…"
            : "Поиск приложения и списка версий…"

        Task {
            defer { isInspecting = false }
            if let runningCheck = accountCheckTask {
                runningCheck.cancel()
                await runningCheck.value
            }

            let numericID = AppIDParser.extractNumericID(from: rawInput)
            var storeItem: ITunesSearchItem? = nil
            var detectedAvailability: AppAvailabilityStatus = inspectedInputAvailability
            var detectedIconURL: String? = inspectedInputIconURL

            // Race public lookup & version history concurrently in the background while checking Apple Store!
            let publicHistoryTask: Task<[AppVersionEntry], Never>? = numericID.map { id in
                Task { [catalogService] in
                    await catalogService.fetchPublicVersionHistory(appID: id)
                }
            }

            if let appID = numericID {
                let lookupResult = await catalogService.lookupStoreItem(appID: appID)
                storeItem = lookupResult.item
                detectedAvailability = lookupResult.meta.status
                if let lookupIcon = lookupResult.meta.iconURL {
                    detectedIconURL = lookupIcon
                }
                inspectedInputAvailability = lookupResult.meta.status
                inspectedInputIconURL = detectedIconURL
                applyMetadataUpdates([appID: lookupResult.meta])
            }

            if !isAuthenticated {
                if let appID = numericID {
                    let history = await (publicHistoryTask?.value ?? [])
                    await buildUnownedPreview(
                        appID: appID,
                        storeItem: storeItem,
                        availability: detectedAvailability,
                        fallbackIcon: detectedIconURL,
                        prefetchedHistory: history,
                        reason: "Войдите в Apple ID для скачивания IPA"
                    )
                } else {
                    extractorErrorText = "Сначала войдите в Apple ID на вкладке «Вход»."
                    extractorStatusText = ""
                }
                return
            }

            do {
                let session = try await getStoreSession()

                let appObj: StoreApp
                let downloadObj: StoreDownload
                let isDeletedDirect: Bool

                if forceDirectDeleted {
                    guard let appID = numericID else { throw StoreError.invalidApp }
                    log(.info, category: "Deleted", "Прямой запрос adamId=\(appID), version=\(cleanVersion.isEmpty ? "latest" : cleanVersion)")
                    let result = try await session.inspectDeleted(appID: appID, externalVersionID: cleanVersion)
                    appObj = result.app
                    downloadObj = result.download
                    isDeletedDirect = true
                } else {
                    do {
                        let app = try await session.lookup(rawInput)
                        let dl = try await session.descriptor(app: app, externalVersionID: cleanVersion, acquireFreeLicense: false)
                        appObj = app
                        downloadObj = dl
                        isDeletedDirect = false
                    } catch {
                        if let appID = numericID,
                           let storeErr = error as? StoreError,
                           storeErr == .unavailable || storeErr == .http(404) || storeErr == .invalidResponse {
                            log(.warning, category: "Deleted", "Нет в публичном каталоге — автопереход в прямой режим для ID \(appID)")
                            let result = try await session.inspectDeleted(appID: appID, externalVersionID: cleanVersion)
                            appObj = result.app
                            downloadObj = result.download
                            isDeletedDirect = true
                        } else {
                            throw error
                        }
                    }
                }

                let plistIcon = StoreMetadataInspector.extractIconURL(from: downloadObj.metadata)
                let finalIcon = plistIcon ?? detectedIconURL ?? catalogService.cachedIconURL(for: appObj.id)
                let minOS = StoreMetadataInspector.extractMinOSVersion(from: downloadObj.metadata) ?? storeItem?.minimumOsVersion

                catalogService.recordResolvedIcon(
                    appID: appObj.id,
                    iconURL: finalIcon,
                    bundleID: appObj.bundleID,
                    status: detectedAvailability == .unchecked ? (isDeletedDirect ? .deletedGlobally : .availableRU) : detectedAvailability
                )
                if let finalIcon {
                    inspectedInputIconURL = finalIcon
                    let patch = CachedAppMetadata(
                        appID: appObj.id,
                        status: detectedAvailability,
                        iconURL: finalIcon,
                        bundleID: appObj.bundleID,
                        artistName: storeItem?.artistName,
                        storeVersion: storeItem?.version,
                        updatedAt: Date()
                    )
                    applyMetadataUpdates([appObj.id: patch])
                }

                let publicHistory: [AppVersionEntry]
                if let task = publicHistoryTask {
                    publicHistory = await task.value
                } else {
                    publicHistory = await catalogService.fetchPublicVersionHistory(appID: appObj.id)
                }
                let historyByID = Dictionary(publicHistory.map { ($0.externalVersionID, $0) }, uniquingKeysWith: { first, _ in first })
                let mergedEntries: [AppVersionEntry] = downloadObj.availableVersionIDs.map { verID in
                    if let rich = historyByID[verID] { return rich }
                    return AppVersionEntry(
                        externalVersionID: verID,
                        bundleVersion: verID == downloadObj.externalVersionID ? storeItem?.version : nil,
                        sizeBytes: nil,
                        createdAt: nil
                    )
                }

                let bundle = ResolvedAppBundle(
                    appID: appObj.id,
                    bundleID: appObj.bundleID,
                    appName: appObj.name,
                    storeApp: appObj,
                    latestDownload: downloadObj,
                    isDeletedDirect: isDeletedDirect,
                    isOwnedOnAccount: true,
                    iconURL: finalIcon,
                    minOSVersion: minOS,
                    storeVersion: storeItem?.version,
                    formattedPrice: storeItem?.formattedPrice,
                    availability: detectedAvailability,
                    versionEntries: mergedEntries
                )

                resolvedApp = bundle
                if let dsid = activeAccount?.dsid, !dsid.isEmpty {
                    catalogService.recordAccountOwnership(appID: bundle.appID, status: .owned, dsid: dsid)
                    applyAccountStatusUpdates([bundle.appID: .owned])
                }
                extractorStatusText = "Найдено: \(bundle.appName) • версий: \(bundle.versions.count)"
                log(.success, category: "Extractor", "\(bundle.appName) (\(bundle.bundleID)) — доступно \(bundle.versions.count) версий (\(bundle.isDeletedDirect ? "Deleted Direct" : "Catalog"))")

                if !cleanVersion.isEmpty {
                    startDownload(bundle: bundle, versionID: downloadObj.externalVersionID)
                }
            } catch {
                let isLicenseMissing = (error as? StoreError) == .licenseRequired
                if isLicenseMissing,
                   let appID = numericID,
                   let dsid = activeAccount?.dsid, !dsid.isEmpty {
                    catalogService.recordAccountOwnership(appID: appID, status: .notOwned, dsid: dsid)
                    applyAccountStatusUpdates([appID: .notOwned])
                }

                if let appID = numericID {
                    let history = await (publicHistoryTask?.value ?? [])
                    let showedPreview = await buildUnownedPreview(
                        appID: appID,
                        storeItem: storeItem,
                        availability: detectedAvailability,
                        fallbackIcon: detectedIconURL,
                        prefetchedHistory: history,
                        reason: isLicenseMissing
                            ? "Нет на текущем Apple ID — просмотр версий из App Store"
                            : "Просмотр каталога и истории версий"
                    )
                    if showedPreview {
                        log(.warning, category: "Extractor", "ID \(appID) не куплен на аккаунте — открыт предпросмотр и история версий")
                        return
                    }
                }

                let msg = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
                extractorErrorText = msg
                extractorStatusText = "Не удалось получить данные"
                log(.error, category: "Extractor", msg)
            }
        }
    }

    @discardableResult
    private func buildUnownedPreview(
        appID: String,
        storeItem: ITunesSearchItem?,
        availability: AppAvailabilityStatus,
        fallbackIcon: String?,
        prefetchedHistory: [AppVersionEntry],
        reason: String
    ) async -> Bool {
        let knownEntry = (popularApps + customApps).first(where: { $0.id == appID })

        var versionEntries = prefetchedHistory
        if versionEntries.isEmpty, let mapped = knownEntry?.iosVersionMap, !mapped.isEmpty {
            let uniqueMapped = Array(Set(mapped.values)).sorted { (UInt64($0) ?? 0) > (UInt64($1) ?? 0) }
            versionEntries = uniqueMapped.map {
                AppVersionEntry(externalVersionID: $0, bundleVersion: nil, sizeBytes: nil, createdAt: nil)
            }
        }

        guard storeItem != nil || !versionEntries.isEmpty else {
            return false
        }

        let resolvedName = storeItem?.trackName ?? knownEntry?.name ?? "App \(appID)"
        let resolvedBundleID = storeItem?.bundleId ?? knownEntry?.bundleID ?? "id\(appID)"
        let resolvedIcon = storeItem?.bestIconURL ?? fallbackIcon ?? knownEntry?.iconURL ?? catalogService.cachedIconURL(for: appID)

        let bundle = ResolvedAppBundle(
            appID: appID,
            bundleID: resolvedBundleID,
            appName: resolvedName,
            storeApp: nil,
            latestDownload: nil,
            isDeletedDirect: availability.isDeleted,
            isOwnedOnAccount: false,
            iconURL: resolvedIcon,
            minOSVersion: storeItem?.minimumOsVersion,
            storeVersion: storeItem?.version ?? versionEntries.first?.bundleVersion,
            formattedPrice: storeItem?.formattedPrice,
            availability: availability,
            versionEntries: versionEntries
        )

        resolvedApp = bundle
        extractorErrorText = ""
        extractorStatusText = "\(reason) • версий: \(versionEntries.count)"
        return true
    }

    // MARK: - Native In-App Free License Purchase (ipatool-parity MZFinance buyProduct)
    private static func isKnownFreePrice(_ formattedPrice: String?) -> Bool {
        guard let price = formattedPrice?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(), !price.isEmpty else {
            return false
        }
        return price == "free" || price == "бесплатно" || price == "0" || price == "0 ₽" || price == "$0.00"
    }

    func acquireLicenseForResolvedApp() {
        guard let bundle = resolvedApp else { return }
        guard isAuthenticated, let dsid = activeAccount?.dsid, !dsid.isEmpty else {
            extractorErrorText = "Войдите в Apple ID на вкладке «Вход», чтобы добавить приложение на аккаунт."
            selectedTab = 4
            return
        }
        guard !isAcquiringLicense && !isInspecting && !isDownloading else { return }

        isAcquiringLicense = true
        extractorErrorText = ""
        extractorStatusText = "Приобретение лицензии для \(bundle.appName)…"

        Task {
            defer { isAcquiringLicense = false }
            if let runningCheck = accountCheckTask {
                runningCheck.cancel()
                await runningCheck.value
            }
            do {
                let session = try await getStoreSession()
                let preferredCountry: String? = bundle.availability == .deletedInRUAvailableUS ? "us" : nil
                let knownFree = Self.isKnownFreePrice(bundle.formattedPrice)
                try await session.acquireFreeLicense(
                    appID: bundle.appID,
                    country: preferredCountry,
                    skipLookup: knownFree
                )
                sessionNeedsRefreshForPurchase = false

                catalogService.recordAccountOwnership(appID: bundle.appID, status: .owned, dsid: dsid)
                applyAccountStatusUpdates([bundle.appID: .owned])
                extractorStatusText = "Лицензия добавлена на аккаунт! Обновляем список версий…"
                log(.success, category: "Purchase", "Приобретена лицензия для \(bundle.appName) (ID \(bundle.appID))")

                inspectApp(forceDirectDeleted: bundle.isDeletedDirect)
            } catch let storeErr as StoreError where storeErr == .sessionExpired {
                sessionNeedsRefreshForPurchase = true
                extractorErrorText = "Токен Apple ID для покупок истёк (для удалённых приложений kbsync ещё действует, но для покупки новой лицензии нужно обновить вход)."
                extractorStatusText = "Требуется обновить вход для покупки"
                log(.error, category: "Purchase", "Сессия покупок истекла (2034) для ID \(bundle.appID)")
            } catch {
                let msg = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
                extractorErrorText = msg
                extractorStatusText = "Не удалось приобрести лицензию"
                log(.error, category: "Purchase", "Ошибка покупки ID \(bundle.appID): \(msg)")
            }
        }
    }

    // MARK: - Streaming Download & Native SINF IPA Packaging
    func startDownload(bundle: ResolvedAppBundle, versionID: String) {
        guard !isDownloading else { return }
        guard isAuthenticated else {
            extractorErrorText = "Войдите в Apple ID на вкладке «Вход», чтобы скачать IPA."
            selectedTab = 4
            return
        }
        isDownloading = true
        downloadProgress = 0
        activeDownloadTitle = "\(bundle.appName) (\(versionID))"
        downloadDetailText = "Запрос ссылки на скачивание…"
        extractorErrorText = ""

        downloadTask = Task {
            defer {
                isDownloading = false
                downloadTask = nil
            }
            let fm = FileManager.default
            let scratch = fm.temporaryDirectory.appendingPathComponent("ipavault-\(UUID().uuidString)", isDirectory: true)
            defer { try? fm.removeItem(at: scratch) }

            do {
                if let runningCheck = accountCheckTask {
                    runningCheck.cancel()
                    await runningCheck.value
                }
                try fm.createDirectory(at: scratch, withIntermediateDirectories: true)
                let session = try await getStoreSession()
                let expectedBundle: String? = bundle.bundleID.hasPrefix("id") ? nil : bundle.bundleID
                let preferredCountry: String? = bundle.availability == .deletedInRUAvailableUS ? "us" : nil
                let knownFree = Self.isKnownFreePrice(bundle.formattedPrice)

                // If unowned & available in App Store, acquire free license first via hardened ipatool-parity buyProduct
                if !bundle.isOwnedOnAccount && bundle.availability != .deletedGlobally {
                    downloadDetailText = "Добавление бесплатной лицензии на аккаунт…"
                    try await session.acquireFreeLicense(
                        appID: bundle.appID,
                        country: preferredCountry,
                        skipLookup: knownFree
                    )
                    sessionNeedsRefreshForPurchase = false
                }

                var resolvedStoreApp: StoreApp
                var descriptor: StoreDownload

                if bundle.isDeletedDirect {
                    do {
                        let result = try await session.inspectDeleted(
                            appID: bundle.appID,
                            externalVersionID: versionID,
                            expectedBundleID: expectedBundle
                        )
                        resolvedStoreApp = result.app
                        descriptor = result.download
                    } catch let err as StoreError where err == .licenseRequired && bundle.availability != .deletedGlobally {
                        downloadDetailText = "Добавление бесплатной лицензии на аккаунт…"
                        try await session.acquireFreeLicense(
                            appID: bundle.appID,
                            country: preferredCountry,
                            skipLookup: knownFree
                        )
                        sessionNeedsRefreshForPurchase = false
                        let result = try await session.inspectDeleted(
                            appID: bundle.appID,
                            externalVersionID: versionID,
                            expectedBundleID: expectedBundle
                        )
                        resolvedStoreApp = result.app
                        descriptor = result.download
                    }
                } else {
                    do {
                        let appObj: StoreApp
                        if let existing = bundle.storeApp {
                            appObj = existing
                        } else {
                            appObj = try await session.lookup(bundle.appID, country: preferredCountry)
                        }
                        do {
                            let dl = try await session.descriptor(
                                app: appObj,
                                externalVersionID: versionID,
                                acquireFreeLicense: false
                            )
                            resolvedStoreApp = appObj
                            descriptor = dl
                        } catch let err as StoreError where err == .licenseRequired {
                            downloadDetailText = "Добавление бесплатной лицензии на аккаунт…"
                            try await session.acquireFreeLicense(
                                appID: bundle.appID,
                                country: preferredCountry,
                                skipLookup: knownFree
                            )
                            sessionNeedsRefreshForPurchase = false
                            let dl = try await session.descriptor(
                                app: appObj,
                                externalVersionID: versionID,
                                acquireFreeLicense: false
                            )
                            resolvedStoreApp = appObj
                            descriptor = dl
                        }
                    } catch let storeErr as StoreError where storeErr == .unavailable || storeErr == .http(404) {
                        let result = try await session.inspectDeleted(
                            appID: bundle.appID,
                            externalVersionID: versionID,
                            expectedBundleID: expectedBundle
                        )
                        resolvedStoreApp = result.app
                        descriptor = result.download
                    }
                }

                if let dsid = activeAccount?.dsid, !dsid.isEmpty {
                    catalogService.recordAccountOwnership(appID: bundle.appID, status: .owned, dsid: dsid)
                    applyAccountStatusUpdates([bundle.appID: .owned])
                }

                try Task.checkCancellation()
                downloadDetailText = "Загрузка IPA с CDN Apple…"
                let sourceURL = scratch.appendingPathComponent("source.ipa")
                var receivedURL: URL?

                for attempt in 0..<3 {
                    do {
                        let downloader = CDNDownload(destination: sourceURL) { progress, written, expected in
                            Task { @MainActor in
                                self.downloadProgress = progress * 0.85
                                let writtenMB = Double(written) / 1_048_576.0
                                if expected > 0 {
                                    let totalMB = Double(expected) / 1_048_576.0
                                    self.downloadDetailText = String(format: "Скачивание: %.1f / %.1f МБ", writtenMB, totalMB)
                                } else {
                                    self.downloadDetailText = String(format: "Скачивание: %.1f МБ", writtenMB)
                                }
                            }
                        }
                        receivedURL = try await downloader.run(descriptor.url)
                        break
                    } catch {
                        try Task.checkCancellation()
                        guard attempt < 2 else { throw error }
                        try? fm.removeItem(at: sourceURL)
                        downloadDetailText = "Повтор подключения к CDN (\(attempt + 2)/3)…"
                        try await Task.sleep(nanoseconds: UInt64((attempt + 1) * 2) * 1_000_000_000)
                    }
                }

                guard let downloadedSource = receivedURL else { throw StoreError.packageInvalid }

                downloadProgress = 0.88
                downloadDetailText = "Проверка MD5, инжект SINF и iTunesMetadata…"
                let stagedURL = scratch.appendingPathComponent("prepared.ipa")
                let appCopy = resolvedStoreApp
                let descriptorCopy = descriptor
                let info = try await Task.detached(priority: .userInitiated) {
                    try NativePackage.prepare(source: downloadedSource, destination: stagedURL, app: appCopy, descriptor: descriptorCopy)
                }.value

                try Task.checkCancellation()
                let safeName = bundle.appName
                    .components(separatedBy: CharacterSet.alphanumerics.inverted)
                    .filter { !$0.isEmpty }
                    .prefix(3)
                    .joined(separator: "_")
                let prefix = safeName.isEmpty ? "App" : safeName
                let filename = "\(prefix)-\(bundle.appID)-\(descriptor.externalVersionID).ipa"
                let destination = DownloadRecord.downloadsDirectory.appendingPathComponent(filename)
                if fm.fileExists(atPath: destination.path) {
                    try fm.removeItem(at: destination)
                }

                let resolvedIcon = StoreMetadataInspector.extractIconURL(from: descriptor.metadata) ?? bundle.iconURL
                let minOS = StoreMetadataInspector.extractMinOSVersion(from: descriptor.metadata) ?? bundle.minOSVersion

                let record = DownloadRecord(
                    filename: filename,
                    appID: bundle.appID,
                    appName: bundle.appName,
                    bundleID: info.bundleID,
                    version: info.version,
                    build: info.build,
                    externalVersionID: descriptor.externalVersionID,
                    date: Date(),
                    isDeletedDirect: bundle.isDeletedDirect,
                    iconURL: resolvedIcon,
                    minOSVersion: minOS
                )
                let sidecarData = try JSONEncoder().encode(record)
                try sidecarData.write(to: record.sidecarURL, options: .atomic)
                try fm.moveItem(at: stagedURL, to: destination)

                downloadProgress = 1.0
                downloadDetailText = "Готово! Сохранено в Documents/Downloads"
                lastCompletedRecord = record
                downloads = DownloadRecord.loadAll()
                log(.success, category: "IPA", "Сохранён \(filename) (v\(info.version), \(record.formattedSize))")
            } catch is CancellationError {
                downloadDetailText = "Загрузка отменена"
                log(.warning, category: "IPA", "Загрузка отменена")
            } catch let storeErr as StoreError where storeErr == .sessionExpired {
                sessionNeedsRefreshForPurchase = true
                let msg = "Токен Apple ID истёк — обновите вход на вкладке «Вход» и повторите."
                extractorErrorText = msg
                downloadDetailText = "Сессия истекла"
                log(.error, category: "IPA", msg)
            } catch {
                let isLicense = (error as? StoreError) == .licenseRequired
                let msg = isLicense
                    ? "Нет лицензии на аккаунте. Нажмите «Приобрести на аккаунт» (для доступных в App Store) или используйте Apple ID, на котором приложение было куплено ранее."
                    : ((error as? LocalizedError)?.errorDescription ?? error.localizedDescription)
                extractorErrorText = msg
                downloadDetailText = isLicense ? "Нет лицензии на аккаунте" : "Ошибка загрузки"
                log(.error, category: "IPA", msg)
            }
        }
    }

    func cancelDownload() {
        downloadTask?.cancel()
    }

    func deleteRecord(_ record: DownloadRecord) {
        try? record.deleteFiles()
        if lastCompletedRecord?.id == record.id {
            lastCompletedRecord = nil
        }
        downloads = DownloadRecord.loadAll()
    }

    // MARK: - Public App Store Search
    func searchCatalog() {
        searchTask?.cancel()
        let q = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else {
            searchResults = []
            isSearching = false
            return
        }
        let country = searchCountry
        isSearching = true
        searchTask = Task {
            try? await Task.sleep(nanoseconds: 220_000_000)
            guard !Task.isCancelled else { return }
            guard let encoded = q.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
                  let url = URL(string: "https://itunes.apple.com/search?term=\(encoded)&country=\(country)&entity=software&limit=30") else {
                isSearching = false
                return
            }
            do {
                let (data, _) = try await URLSession.shared.data(from: url)
                guard !Task.isCancelled else { return }
                let decoded = try JSONDecoder().decode(ITunesSearchResponse.self, from: data)
                searchResults = decoded.results
            } catch {
                log(.error, category: "Search", error.localizedDescription)
            }
            isSearching = false
        }
    }

    func selectFromSearch(_ item: ITunesSearchItem) {
        appInput = String(item.trackId)
        manualVersionInput = ""
        inspectedInputIconURL = item.bestIconURL
        inspectedInputAvailability = searchCountry == "ru" ? .availableRU : .deletedInRUAvailableUS
        selectedTab = 1
        inspectApp(forceDirectDeleted: false)
    }
}
