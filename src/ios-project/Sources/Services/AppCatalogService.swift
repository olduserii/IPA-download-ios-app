import Foundation

final class AppCatalogService {
    static let officialAppsListURL = URL(
        string: "https://raw.githubusercontent.com/kda2495/IPA_Downloader/refs/heads/main/Files/AppsList.txt"
    )!

    /// 20 основных RU-приложений и банков (все ID сверены с AppsList.txt)
    static let ruTopDefinitions: [(id: String, name: String)] = [
        ("492224193", "СберБанк Онлайн (Оригинал)"),
        ("455652438", "Тинькофф / Т-Банк (Оригинал)"),
        ("353127685", "Альфа-Банк (Оригинал)"),
        ("1621707689", "ВТБ (Прайм баланс Юником)"),
        ("6482298042", "Газпромбанк (Спутник)"),
        ("1208055056", "Совкомбанк (Оригинал)"),
        ("1184367593", "МТС Банк"),
        ("1574648369", "СБПэй"),
        ("481627348", "2ГИС"),
        ("417281773", "Авито"),
        ("564177498", "ВКонтакте (VK)"),
        ("686449807", "Telegram"),
        ("310633997", "WhatsApp"),
        ("407804998", "Ozon (Озон)"),
        ("597880187", "Wildberries"),
        ("1367959794", "Госуслуги"),
        ("472650686", "Яндекс Go"),
        ("313877526", "Яндекс Карты"),
        ("520797969", "Яндекс Музыка"),
        ("477718890", "Кинопоиск")
    ]

    static let ruTopIDSet: Set<String> = Set(ruTopDefinitions.map(\.id))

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

    // MARK: - RU Top 20 + Popular & Custom .txt List Loading
    func loadRUTopList() -> [CuratedAppEntry] {
        let base = Self.ruTopDefinitions.map { CuratedAppEntry(id: $0.id, name: $0.name) }
        return applyCachedMetadata(to: base)
    }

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
        return loadRUTopList()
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
    СберБанк Онлайн (Оригинал): 492224193
    Тинькофф / Т-Банк (Оригинал): 455652438
    Альфа-Банк (Оригинал): 353127685
    ВТБ (Прайм баланс Юником): 1621707689
    2ГИС: 481627348
    Google: 284815942
    """
}
