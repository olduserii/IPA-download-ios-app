import Foundation

final class AppCatalogService: @unchecked Sendable {
    static let officialAppsListURL = URL(
        string: "https://raw.githubusercontent.com/kda2495/IPA_Downloader/refs/heads/main/Files/AppsList.txt"
    )!

    /// 20 самых свежих/актуальных RU-приложений и банков (новейшие удалённые ID + основные сервисы из AppsList.txt)
    static let ruTopDefinitions: [(id: String, name: String)] = [
        ("6769745089", "СберБанк Онлайн (Семейный Онлайн)"),
        ("6749261529", "СберБанк Онлайн (Финансы Онлайн)"),
        ("6785551921", "Т-Банк (8PRO)"),
        ("6778332772", "Т-Банк (Air Pilot Log)"),
        ("6756064549", "Т-Банк (Craftersy / Craft T)"),
        ("6774584229", "Альфа-Банк (Апгрейд)"),
        ("6764576497", "Альфа-Банк (Холдер)"),
        ("6755773033", "ВТБ (Алтай)"),
        ("6749962031", "ВТБ (Сириус)"),
        ("6756115455", "Газпромбанк (GiftMate)"),
        ("6803087901", "Совкомбанк (SCB Notes)"),
        ("6786287240", "Авито (Anero)"),
        ("1467701468", "Авито (Аукцион Au.ru)"),
        ("6739530834", "Макс (Max)"),
        ("481627348", "2ГИС"),
        ("564177498", "ВКонтакте (VK)"),
        ("686449807", "Telegram"),
        ("407804998", "Ozon (Озон)"),
        ("597880187", "Wildberries"),
        ("1367959794", "Госуслуги")
    ]

    static let ruTopIDSet: Set<String> = Set(ruTopDefinitions.map(\.id))

    static let ruTopOrder: [String: Int] = {
        var map: [String: Int] = [:]
        for (idx, item) in ruTopDefinitions.enumerated() {
            map[item.id] = idx
        }
        return map
    }()

    private let session: URLSession
    private let fm = FileManager.default
    private let cacheLock = NSLock()
    private let ioQueue = DispatchQueue(label: "com.ipamanage.app.catalog.io", qos: .utility)
    private var memoryMetadataCache: [String: CachedAppMetadata]?
    private var memoryAccountCaches: [String: [String: AccountOwnershipStatus]] = [:]

    init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 12
        config.timeoutIntervalForResource = 25
        config.waitsForConnectivity = false
        self.session = URLSession(configuration: config)
    }

    private var documentsDir: URL {
        fm.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    var cachedPopularListURL: URL {
        documentsDir.appendingPathComponent("AppsList.txt")
    }

    var customListURL: URL {
        documentsDir.appendingPathComponent("AppsListCustom.txt")
    }

    private var metadataCacheURL: URL {
        documentsDir.appendingPathComponent("app_status_cache.json")
    }

    // MARK: - Popular & Custom .txt List Loading
    func loadBundledOrCachedPopularList() -> [CuratedAppEntry] {
        if let cached = try? String(contentsOf: cachedPopularListURL, encoding: .utf8) {
            let parsed = AppsListParser.parse(cached)
            if !parsed.isEmpty {
                return applyCachedMetadata(to: parsed)
            }
        }
        if let bundleURL = Bundle.main.url(forResource: "AppsList", withExtension: "txt"),
           let bundled = try? String(contentsOf: bundleURL, encoding: .utf8) {
            let parsed = AppsListParser.parse(bundled)
            if !parsed.isEmpty {
                return applyCachedMetadata(to: parsed)
            }
        }
        let fallback = Self.ruTopDefinitions.map { CuratedAppEntry(id: $0.id, name: $0.name) }
        return applyCachedMetadata(to: fallback)
    }

    func syncPopularListFromGitHub() async throws -> [CuratedAppEntry] {
        var req = URLRequest(url: Self.officialAppsListURL)
        req.cachePolicy = .reloadIgnoringLocalCacheData
        let (data, response) = try await session.data(for: req)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode),
              let text = String(data: data, encoding: .utf8) else {
            throw URLError(.badServerResponse)
        }
        let cleaned = text.replacingOccurrences(of: "\u{FEFF}", with: "")
        let parsed = AppsListParser.parse(cleaned)
        guard !parsed.isEmpty else {
            throw URLError(.cannotDecodeContentData)
        }
        try cleaned.write(to: cachedPopularListURL, atomically: true, encoding: .utf8)
        return applyCachedMetadata(to: parsed)
    }

    func loadCustomListRawText() -> String {
        if let text = try? String(contentsOf: customListURL, encoding: .utf8),
           !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return text
        }
        return Self.defaultCustomListTemplate
    }

    func loadCustomList() -> [CuratedAppEntry] {
        applyCachedMetadata(to: AppsListParser.parse(loadCustomListRawText()))
    }

    func saveCustomListRawText(_ text: String) throws -> [CuratedAppEntry] {
        let cleaned = text.replacingOccurrences(of: "\u{FEFF}", with: "")
        try cleaned.write(to: customListURL, atomically: true, encoding: .utf8)
        return applyCachedMetadata(to: AppsListParser.parse(cleaned))
    }

    // MARK: - In-Memory + Async-Disk Metadata & Icon Cache
    func loadMetadataCache() -> [String: CachedAppMetadata] {
        cacheLock.lock()
        if let cached = memoryMetadataCache {
            cacheLock.unlock()
            return cached
        }
        cacheLock.unlock()

        let decoded: [String: CachedAppMetadata]
        if let data = try? Data(contentsOf: metadataCacheURL),
           let loaded = try? JSONDecoder().decode([String: CachedAppMetadata].self, from: data) {
            decoded = loaded
        } else {
            decoded = [:]
        }

        cacheLock.lock()
        if memoryMetadataCache == nil {
            memoryMetadataCache = decoded
        }
        let snapshot = memoryMetadataCache ?? decoded
        cacheLock.unlock()
        return snapshot
    }

    func saveMetadataCache(_ cache: [String: CachedAppMetadata]) {
        cacheLock.lock()
        memoryMetadataCache = cache
        cacheLock.unlock()

        let url = metadataCacheURL
        ioQueue.async {
            if let data = try? JSONEncoder().encode(cache) {
                try? data.write(to: url, options: .atomic)
            }
        }
    }

    func recordResolvedIcon(appID: String, iconURL: String?, bundleID: String?, status: AppAvailabilityStatus? = nil) {
        var cache = loadMetadataCache()
        var current = cache[appID] ?? CachedAppMetadata(
            appID: appID,
            status: status ?? .unchecked,
            iconURL: nil,
            bundleID: nil,
            artistName: nil,
            storeVersion: nil,
            updatedAt: Date()
        )
        if let iconURL, !iconURL.isEmpty { current.iconURL = iconURL }
        if let bundleID, !bundleID.isEmpty { current.bundleID = bundleID }
        if let status, status != .unchecked { current.status = status }
        current.updatedAt = Date()
        cache[appID] = current
        saveMetadataCache(cache)
    }

    func cachedIconURL(for appID: String) -> String? {
        loadMetadataCache()[appID]?.iconURL
    }

    func applyCachedMetadata(to entries: [CuratedAppEntry]) -> [CuratedAppEntry] {
        let cache = loadMetadataCache()
        return entries.map { entry in
            guard let cached = cache[entry.id] else { return entry }
            var copy = entry
            copy.status = cached.status
            copy.iconURL = cached.iconURL ?? entry.iconURL
            copy.bundleID = cached.bundleID ?? entry.bundleID
            copy.artistName = cached.artistName ?? entry.artistName
            copy.storeVersion = cached.storeVersion ?? entry.storeVersion
            return copy
        }
    }

    // MARK: - Per-Account Ownership Cache (Keyed by Apple ID DSID)
    private func accountOwnershipCacheURL(dsid: String) -> URL {
        let safeDSID = dsid.filter(\.isNumber)
        let suffix = safeDSID.isEmpty ? "default" : safeDSID
        return documentsDir.appendingPathComponent("account_ownership_\(suffix).json")
    }

    func loadAccountOwnershipCache(dsid: String) -> [String: AccountOwnershipStatus] {
        cacheLock.lock()
        if let cached = memoryAccountCaches[dsid] {
            cacheLock.unlock()
            return cached
        }
        cacheLock.unlock()

        let url = accountOwnershipCacheURL(dsid: dsid)
        let decoded: [String: AccountOwnershipStatus]
        if let data = try? Data(contentsOf: url),
           let loaded = try? JSONDecoder().decode([String: AccountOwnershipStatus].self, from: data) {
            decoded = loaded
        } else {
            decoded = [:]
        }

        cacheLock.lock()
        if memoryAccountCaches[dsid] == nil {
            memoryAccountCaches[dsid] = decoded
        }
        let snapshot = memoryAccountCaches[dsid] ?? decoded
        cacheLock.unlock()
        return snapshot
    }

    func saveAccountOwnershipCache(_ cache: [String: AccountOwnershipStatus], dsid: String) {
        cacheLock.lock()
        memoryAccountCaches[dsid] = cache
        cacheLock.unlock()

        let url = accountOwnershipCacheURL(dsid: dsid)
        ioQueue.async {
            if let data = try? JSONEncoder().encode(cache) {
                try? data.write(to: url, options: .atomic)
            }
        }
    }

    func recordAccountOwnership(appID: String, status: AccountOwnershipStatus, dsid: String) {
        guard status == .owned || status == .notOwned || status == .unavailable else { return }
        var cache = loadAccountOwnershipCache(dsid: dsid)
        guard cache[appID] != status else { return }
        cache[appID] = status
        saveAccountOwnershipCache(cache, dsid: dsid)
    }

    // MARK: - Fast Batch Deleted-Status & App Icon Checker
    func checkAvailability(
        appIDs: [String],
        chunkSize: Int = 80,
        onChunk: @escaping @Sendable ([String: CachedAppMetadata], Int, Int) -> Void
    ) async -> [String: CachedAppMetadata] {
        var seen = Set<String>()
        let uniqueIDs = appIDs.filter { seen.insert($0).inserted }
        guard !uniqueIDs.isEmpty else { return [:] }

        var cache = loadMetadataCache()
        var updatedAll: [String: CachedAppMetadata] = [:]
        var processed = 0
        let total = uniqueIDs.count

        var start = 0
        while start < total {
            if Task.isCancelled { break }
            let end = min(start + chunkSize, total)
            let batch = Array(uniqueIDs[start..<end])
            start = end

            let ruResults = await lookupBatch(ids: batch, country: "ru")
            var batchUpdates: [String: CachedAppMetadata] = [:]
            var missingInRU: [String] = []

            for id in batch {
                if let item = ruResults[id] {
                    batchUpdates[id] = makeMetadata(appID: id, status: .availableRU, item: item, fallback: cache[id])
                } else {
                    missingInRU.append(id)
                }
            }

            if !missingInRU.isEmpty && !Task.isCancelled {
                let usResults = await lookupBatch(ids: missingInRU, country: "us")
                for id in missingInRU {
                    if let item = usResults[id] {
                        batchUpdates[id] = makeMetadata(appID: id, status: .deletedInRUAvailableUS, item: item, fallback: cache[id])
                    } else {
                        batchUpdates[id] = makeMetadata(appID: id, status: .deletedGlobally, item: nil, fallback: cache[id])
                    }
                }
            }

            for (id, meta) in batchUpdates {
                cache[id] = meta
                updatedAll[id] = meta
            }
            processed = min(total, processed + batch.count)
            onChunk(batchUpdates, processed, total)
        }

        saveMetadataCache(cache)
        return updatedAll
    }

    func lookupSingleStatus(appID: String) async -> CachedAppMetadata {
        await lookupStoreItem(appID: appID).meta
    }

    /// Returns full iTunes lookup item (RU -> US) + availability status so unowned apps can still be inspected.
    func lookupStoreItem(appID: String) async -> (item: ITunesSearchItem?, meta: CachedAppMetadata) {
        var cache = loadMetadataCache()
        let existing = cache[appID]

        if let item = await lookupBatch(ids: [appID], country: "ru")[appID] {
            let meta = makeMetadata(appID: appID, status: .availableRU, item: item, fallback: existing)
            cache[appID] = meta
            saveMetadataCache(cache)
            return (item, meta)
        }

        if let item = await lookupBatch(ids: [appID], country: "us")[appID] {
            let meta = makeMetadata(appID: appID, status: .deletedInRUAvailableUS, item: item, fallback: existing)
            cache[appID] = meta
            saveMetadataCache(cache)
            return (item, meta)
        }

        let meta = makeMetadata(appID: appID, status: .deletedGlobally, item: nil, fallback: existing)
        cache[appID] = meta
        saveMetadataCache(cache)
        return (nil, meta)
    }

    private func makeMetadata(
        appID: String,
        status: AppAvailabilityStatus,
        item: ITunesSearchItem?,
        fallback: CachedAppMetadata?
    ) -> CachedAppMetadata {
        CachedAppMetadata(
            appID: appID,
            status: status,
            iconURL: item?.bestIconURL ?? fallback?.iconURL,
            bundleID: item?.bundleId ?? fallback?.bundleID,
            artistName: item?.artistName ?? fallback?.artistName,
            storeVersion: item?.version ?? fallback?.storeVersion,
            updatedAt: Date()
        )
    }

    /// Races public historical External Version ID endpoints concurrently (<= 4.5s) so opening apps feels instant.
    func fetchPublicVersionHistory(appID: String) async -> [AppVersionEntry] {
        let endpoints = [
            "https://apis.bilin.eu.org/history/\(appID)",
            "https://api.timbrd.com/apple/app-version/index.php?id=\(appID)"
        ]
        return await withTaskGroup(of: [AppVersionEntry].self) { group in
            for endpoint in endpoints {
                guard let url = URL(string: endpoint) else { continue }
                group.addTask { [session] in
                    var req = URLRequest(url: url)
                    req.timeoutInterval = 4.5
                    req.cachePolicy = .reloadIgnoringLocalCacheData
                    do {
                        let (data, response) = try await session.data(for: req)
                        guard let http = response as? HTTPURLResponse,
                              (200..<300).contains(http.statusCode) else {
                            return []
                        }
                        return Self.parsePublicHistoryJSON(data)
                    } catch {
                        return []
                    }
                }
            }
            for await entries in group where !entries.isEmpty {
                group.cancelAll()
                return entries
            }
            return []
        }
    }

    private static func parsePublicHistoryJSON(_ data: Data) -> [AppVersionEntry] {
        guard let raw = try? JSONSerialization.jsonObject(with: data, options: []) else {
            return []
        }

        let rows: [[String: Any]]
        if let dict = raw as? [String: Any], let dataArr = dict["data"] as? [[String: Any]] {
            rows = dataArr
        } else if let directArr = raw as? [[String: Any]] {
            rows = directArr
        } else {
            return []
        }

        var byID: [String: AppVersionEntry] = [:]
        for row in rows {
            let extID: String?
            if let num = row["external_identifier"] as? NSNumber {
                extID = num.stringValue
            } else if let str = row["external_identifier"] as? String {
                extID = str.trimmingCharacters(in: .whitespacesAndNewlines)
            } else {
                extID = nil
            }
            guard let cleanID = extID, !cleanID.isEmpty, cleanID.allSatisfy(\.isNumber) else {
                continue
            }

            let bundleVer = (row["bundle_version"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
            let sizeNum = (row["size"] as? NSNumber)?.int64Value
            let created = (row["created_at"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)

            if byID[cleanID] == nil {
                byID[cleanID] = AppVersionEntry(
                    externalVersionID: cleanID,
                    bundleVersion: (bundleVer?.isEmpty == false) ? bundleVer : nil,
                    sizeBytes: sizeNum,
                    createdAt: (created?.isEmpty == false) ? created : nil
                )
            }
        }

        return byID.values.sorted { (UInt64($0.externalVersionID) ?? 0) > (UInt64($1.externalVersionID) ?? 0) }
    }

    private func lookupBatch(ids: [String], country: String) async -> [String: ITunesSearchItem] {
        guard !ids.isEmpty else { return [:] }
        let joined = ids.joined(separator: ",")
        guard let url = URL(string: "https://itunes.apple.com/lookup?id=\(joined)&country=\(country)&entity=software") else {
            return [:]
        }
        do {
            let (data, response) = try await session.data(from: url)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                return [:]
            }
            let decoded = try JSONDecoder().decode(ITunesSearchResponse.self, from: data)
            var map: [String: ITunesSearchItem] = [:]
            for item in decoded.results {
                map[String(item.trackId)] = item
            }
            return map
        } catch {
            return [:]
        }
    }

    static let defaultCustomListTemplate: String = """
    # Формат IPA_Downloader (AppsListCustom.txt):
    # Название: AppID
    # Или с привязкой версий к iOS:
    # Название: AppID | 15-16=ExternalVersionID | 17=ExternalVersionID
    СберБанк Онлайн (Семейный Онлайн): 6769745089
    СберБанк Онлайн (Финансы Онлайн): 6749261529
    Т-Банк (8PRO): 6785551921
    Альфа-Банк (Апгрейд): 6774584229
    ВТБ (Алтай): 6755773033
    Авито (Anero): 6786287240
    Авито (Аукцион Au.ru): 1467701468
    Макс (Max): 6739530834
    """
}
