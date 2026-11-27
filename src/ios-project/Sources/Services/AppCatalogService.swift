import Foundation

final class AppCatalogService {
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

    init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 15
        config.timeoutIntervalForResource = 30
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
        let raw = loadCustomListRawText()
        return applyCachedMetadata(to: AppsListParser.parse(raw))
    }

    func saveCustomListRawText(_ text: String) throws -> [CuratedAppEntry] {
        let cleaned = text.replacingOccurrences(of: "\u{FEFF}", with: "")
        try cleaned.write(to: customListURL, atomically: true, encoding: .utf8)
        return applyCachedMetadata(to: AppsListParser.parse(cleaned))
    }

    // MARK: - Metadata & Icon Cache
    func loadMetadataCache() -> [String: CachedAppMetadata] {
        guard let data = try? Data(contentsOf: metadataCacheURL),
              let decoded = try? JSONDecoder().decode([String: CachedAppMetadata].self, from: data) else {
            return [:]
        }
        return decoded
    }

    func saveMetadataCache(_ cache: [String: CachedAppMetadata]) {
        if let data = try? JSONEncoder().encode(cache) {
            try? data.write(to: metadataCacheURL, options: .atomic)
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
        if let iconURL = iconURL, !iconURL.isEmpty {
            current.iconURL = iconURL
        }
        if let bundleID = bundleID, !bundleID.isEmpty {
            current.bundleID = bundleID
        }
        if let status = status, status != .unchecked {
            current.status = status
        }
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
        let url = accountOwnershipCacheURL(dsid: dsid)
        guard let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode([String: AccountOwnershipStatus].self, from: data) else {
            return [:]
        }
        return decoded
    }

    func saveAccountOwnershipCache(_ cache: [String: AccountOwnershipStatus], dsid: String) {
        let url = accountOwnershipCacheURL(dsid: dsid)
        if let data = try? JSONEncoder().encode(cache) {
            try? data.write(to: url, options: .atomic)
        }
    }

    func recordAccountOwnership(appID: String, status: AccountOwnershipStatus, dsid: String) {
        guard status == .owned || status == .notOwned || status == .unavailable else { return }
        var cache = loadAccountOwnershipCache(dsid: dsid)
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
                    let meta = CachedAppMetadata(
                        appID: id,
                        status: .availableRU,
                        iconURL: item.bestIconURL ?? cache[id]?.iconURL,
                        bundleID: item.bundleId ?? cache[id]?.bundleID,
                        artistName: item.artistName ?? cache[id]?.artistName,
                        storeVersion: item.version ?? cache[id]?.storeVersion,
                        updatedAt: Date()
                    )
                    batchUpdates[id] = meta
                } else {
                    missingInRU.append(id)
                }
            }

            if !missingInRU.isEmpty && !Task.isCancelled {
                let usResults = await lookupBatch(ids: missingInRU, country: "us")
                for id in missingInRU {
                    if let item = usResults[id] {
                        let meta = CachedAppMetadata(
                            appID: id,
                            status: .deletedInRUAvailableUS,
                            iconURL: item.bestIconURL ?? cache[id]?.iconURL,
                            bundleID: item.bundleId ?? cache[id]?.bundleID,
                            artistName: item.artistName ?? cache[id]?.artistName,
                            storeVersion: item.version ?? cache[id]?.storeVersion,
                            updatedAt: Date()
                        )
                        batchUpdates[id] = meta
                    } else {
                        let meta = CachedAppMetadata(
                            appID: id,
                            status: .deletedGlobally,
                            iconURL: cache[id]?.iconURL,
                            bundleID: cache[id]?.bundleID,
                            artistName: cache[id]?.artistName,
                            storeVersion: cache[id]?.storeVersion,
                            updatedAt: Date()
                        )
                        batchUpdates[id] = meta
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
        let existing = loadMetadataCache()[appID]
        let ru = await lookupBatch(ids: [appID], country: "ru")
        if let item = ru[appID] {
            let meta = CachedAppMetadata(
                appID: appID,
                status: .availableRU,
                iconURL: item.bestIconURL ?? existing?.iconURL,
                bundleID: item.bundleId ?? existing?.bundleID,
                artistName: item.artistName ?? existing?.artistName,
                storeVersion: item.version ?? existing?.storeVersion,
                updatedAt: Date()
            )
            var cache = loadMetadataCache()
            cache[appID] = meta
            saveMetadataCache(cache)
            return meta
        }

        let us = await lookupBatch(ids: [appID], country: "us")
        if let item = us[appID] {
            let meta = CachedAppMetadata(
                appID: appID,
                status: .deletedInRUAvailableUS,
                iconURL: item.bestIconURL ?? existing?.iconURL,
                bundleID: item.bundleId ?? existing?.bundleID,
                artistName: item.artistName ?? existing?.artistName,
                storeVersion: item.version ?? existing?.storeVersion,
                updatedAt: Date()
            )
            var cache = loadMetadataCache()
            cache[appID] = meta
            saveMetadataCache(cache)
            return meta
        }

        let meta = CachedAppMetadata(
            appID: appID,
            status: .deletedGlobally,
            iconURL: existing?.iconURL,
            bundleID: existing?.bundleID,
            artistName: existing?.artistName,
            storeVersion: existing?.storeVersion,
            updatedAt: Date()
        )
        var cache = loadMetadataCache()
        cache[appID] = meta
        saveMetadataCache(cache)
        return meta
    }

    /// Returns full iTunes lookup item (RU -> US) + availability status so unowned apps can still be inspected.
    func lookupStoreItem(appID: String) async -> (item: ITunesSearchItem?, meta: CachedAppMetadata) {
        let existing = loadMetadataCache()[appID]
        let ru = await lookupBatch(ids: [appID], country: "ru")
        if let item = ru[appID] {
            let meta = CachedAppMetadata(
                appID: appID,
                status: .availableRU,
                iconURL: item.bestIconURL ?? existing?.iconURL,
                bundleID: item.bundleId ?? existing?.bundleID,
                artistName: item.artistName ?? existing?.artistName,
                storeVersion: item.version ?? existing?.storeVersion,
                updatedAt: Date()
            )
            var cache = loadMetadataCache()
            cache[appID] = meta
            saveMetadataCache(cache)
            return (item, meta)
        }

        let us = await lookupBatch(ids: [appID], country: "us")
        if let item = us[appID] {
            let meta = CachedAppMetadata(
                appID: appID,
                status: .deletedInRUAvailableUS,
                iconURL: item.bestIconURL ?? existing?.iconURL,
                bundleID: item.bundleId ?? existing?.bundleID,
                artistName: item.artistName ?? existing?.artistName,
                storeVersion: item.version ?? existing?.storeVersion,
                updatedAt: Date()
            )
            var cache = loadMetadataCache()
            cache[appID] = meta
            saveMetadataCache(cache)
            return (item, meta)
        }

        let meta = CachedAppMetadata(
            appID: appID,
            status: .deletedGlobally,
            iconURL: existing?.iconURL,
            bundleID: existing?.bundleID,
            artistName: existing?.artistName,
            storeVersion: existing?.storeVersion,
            updatedAt: Date()
        )
        var cache = loadMetadataCache()
        cache[appID] = meta
        saveMetadataCache(cache)
        return (nil, meta)
    }

    /// Fetches public historical External Version IDs (works even when the app is NOT purchased on the Apple ID).
    func fetchPublicVersionHistory(appID: String) async -> [AppVersionEntry] {
        let endpoints = [
            "https://apis.bilin.eu.org/history/\(appID)",
            "https://api.timbrd.com/apple/app-version/index.php?id=\(appID)"
        ]

        for endpoint in endpoints {
            guard let url = URL(string: endpoint) else { continue }
            var req = URLRequest(url: url)
            req.timeoutInterval = 8
            req.cachePolicy = .reloadIgnoringLocalCacheData
            do {
                let (data, response) = try await session.data(for: req)
                guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                    continue
                }
                let parsed = Self.parsePublicHistoryJSON(data)
                if !parsed.isEmpty {
                    return parsed
                }
            } catch {
                continue
            }
        }
        return []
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
