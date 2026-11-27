import Foundation
import MapleSAP

enum AppAvailabilityStatus: String, Codable, Hashable, CaseIterable {
    case unchecked = "unchecked"
    case checking = "checking"
    case availableRU = "available_ru"
    case deletedInRUAvailableUS = "deleted_ru_available_us"
    case deletedGlobally = "deleted_globally"

    var shortLabel: String {
        switch self {
        case .unchecked: return "Не проверено"
        case .checking: return "Проверка…"
        case .availableRU: return "В App Store"
        case .deletedInRUAvailableUS: return "Удалено в RU"
        case .deletedGlobally: return "Удалено"
        }
    }

    var detailedLabel: String {
        switch self {
        case .unchecked: return "Статус не проверен"
        case .checking: return "Проверка в App Store…"
        case .availableRU: return "Доступно в App Store (RU)"
        case .deletedInRUAvailableUS: return "Удалено в RU (доступно в US)"
        case .deletedGlobally: return "Удалено из App Store"
        }
    }

    var isDeleted: Bool {
        self == .deletedGlobally || self == .deletedInRUAvailableUS
    }
}

enum AccountOwnershipStatus: String, Codable, Hashable, CaseIterable {
    case unchecked = "unchecked"
    case checking = "checking"
    case owned = "owned"
    case notOwned = "not_owned"
    case unavailable = "unavailable"

    var shortLabel: String {
        switch self {
        case .unchecked: return ""
        case .checking: return "Аккаунт…"
        case .owned: return "На аккаунте"
        case .notOwned: return "Нет на акк."
        case .unavailable: return "Нет ответа"
        }
    }
}

enum PopularListFilter: String, CaseIterable, Identifiable {
    case all = "Все"
    case ruTop = "Топ RU"
    case ownedOnAccount = "На аккаунте"
    case deletedOnly = "Удалённые"
    case deletedRU = "Нет в RU"
    case available = "В App Store"
    case unchecked = "Не проверены"

    var id: String { rawValue }
}

struct CuratedAppEntry: Identifiable, Codable, Hashable {
    let id: String // Numeric adamId
    var name: String
    var iosVersionMap: [Int: String]
    var purchaseKind: String?
    var purchaseDate: String?
    var status: AppAvailabilityStatus
    var accountStatus: AccountOwnershipStatus
    var iconURL: String?
    var bundleID: String?
    var artistName: String?
    var storeVersion: String?

    init(
        id: String,
        name: String,
        iosVersionMap: [Int: String] = [:],
        purchaseKind: String? = nil,
        purchaseDate: String? = nil,
        status: AppAvailabilityStatus = .unchecked,
        accountStatus: AccountOwnershipStatus = .unchecked,
        iconURL: String? = nil,
        bundleID: String? = nil,
        artistName: String? = nil,
        storeVersion: String? = nil
    ) {
        self.id = id
        self.name = name
        self.iosVersionMap = iosVersionMap
        self.purchaseKind = purchaseKind
        self.purchaseDate = purchaseDate
        self.status = status
        self.accountStatus = accountStatus
        self.iconURL = iconURL
        self.bundleID = bundleID
        self.artistName = artistName
        self.storeVersion = storeVersion
    }

    var isDeleted: Bool { status.isDeleted }
}

struct CachedAppMetadata: Codable {
    let appID: String
    var status: AppAvailabilityStatus
    var iconURL: String?
    var bundleID: String?
    var artistName: String?
    var storeVersion: String?
    var updatedAt: Date
}

struct AppVersionEntry: Identifiable, Hashable {
    var id: String { externalVersionID }
    let externalVersionID: String
    let bundleVersion: String?
    let sizeBytes: Int64?
    let createdAt: String?

    var formattedSize: String? {
        guard let size = sizeBytes, size > 0 else { return nil }
        return ByteCountFormatter.string(fromByteCount: size, countStyle: .file)
    }

    var formattedDate: String? {
        guard let raw = createdAt, !raw.isEmpty else { return nil }
        return String(raw.prefix(10))
    }
}

struct ResolvedAppBundle: Identifiable {
    var id: String { appID }
    let appID: String
    let bundleID: String
    let appName: String
    let storeApp: StoreApp?
    let latestDownload: StoreDownload?
    let isDeletedDirect: Bool
    let isOwnedOnAccount: Bool
    let iconURL: String?
    let minOSVersion: String?
    let storeVersion: String?
    let formattedPrice: String?
    let availability: AppAvailabilityStatus
    let versionEntries: [AppVersionEntry]

    var versions: [String] {
        versionEntries.map(\.externalVersionID)
    }

    var latestExternalVersionID: String? {
        latestDownload?.externalVersionID ?? versionEntries.first?.externalVersionID
    }
}

struct DownloadRecord: Codable, Identifiable, Hashable {
    var id: String { filename }
    let filename: String
    let appID: String
    let appName: String
    let bundleID: String
    let version: String
    let build: String?
    let externalVersionID: String
    let date: Date
    let isDeletedDirect: Bool
    let iconURL: String?
    let minOSVersion: String?

    init(
        filename: String,
        appID: String,
        appName: String,
        bundleID: String,
        version: String,
        build: String?,
        externalVersionID: String,
        date: Date,
        isDeletedDirect: Bool,
        iconURL: String? = nil,
        minOSVersion: String? = nil
    ) {
        self.filename = filename
        self.appID = appID
        self.appName = appName
        self.bundleID = bundleID
        self.version = version
        self.build = build
        self.externalVersionID = externalVersionID
        self.date = date
        self.isDeletedDirect = isDeletedDirect
        self.iconURL = iconURL
        self.minOSVersion = minOSVersion
    }

    static var downloadsDirectory: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dir = docs.appendingPathComponent("Downloads", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    var fileURL: URL {
        Self.downloadsDirectory.appendingPathComponent(filename)
    }

    var sidecarURL: URL {
        fileURL.deletingPathExtension().appendingPathExtension("json")
    }

    var fileSizeBytes: Int64 {
        let values = try? fileURL.resourceValues(forKeys: [.fileSizeKey])
        return Int64(values?.fileSize ?? 0)
    }

    var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: fileSizeBytes, countStyle: .file)
    }

    static func loadAll() -> [DownloadRecord] {
        let fm = FileManager.default
        let dir = downloadsDirectory
        guard let files = try? fm.contentsOfDirectory(
            at: dir,
            includingPropertiesForKeys: [.contentModificationDateKey]
        ) else { return [] }

        var records: [DownloadRecord] = []
        let decoder = JSONDecoder()
        for url in files where url.pathExtension == "json" {
            if let data = try? Data(contentsOf: url),
               let record = try? decoder.decode(DownloadRecord.self, from: data),
               fm.fileExists(atPath: record.fileURL.path) {
                records.append(record)
            }
        }
        return records.sorted { $0.date > $1.date }
    }

    func deleteFiles() throws {
        let fm = FileManager.default
        if fm.fileExists(atPath: fileURL.path) {
            try fm.removeItem(at: fileURL)
        }
        if fm.fileExists(atPath: sidecarURL.path) {
            try fm.removeItem(at: sidecarURL)
        }
    }
}

struct ITunesSearchResponse: Decodable {
    let resultCount: Int?
    let results: [ITunesSearchItem]
}

struct ITunesSearchItem: Decodable, Identifiable {
    var id: Int { trackId }
    let trackId: Int
    let trackName: String
    let bundleId: String?
    let artistName: String?
    let version: String?
    let price: Double?
    let formattedPrice: String?
    let artworkUrl100: String?
    let artworkUrl512: String?
    let minimumOsVersion: String?

    var bestIconURL: String? {
        if let big = artworkUrl512, !big.isEmpty { return big }
        if let normal = artworkUrl100, !normal.isEmpty {
            return normal.replacingOccurrences(of: "100x100bb", with: "256x256bb")
        }
        return nil
    }
}

struct VaultLogEntry: Identifiable {
    enum Level: String {
        case info = "INFO"
        case success = "OK"
        case warning = "WARN"
        case error = "ERR"
    }

    let id = UUID()
    let timestamp: Date
    let level: Level
    let category: String
    let message: String

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        return formatter
    }()

    var formattedTime: String {
        Self.timeFormatter.string(from: timestamp)
    }
}

enum StoreMetadataInspector {
    static func extractIconURL(from metadataPlist: Data) -> String? {
        guard let raw = try? PropertyListSerialization.propertyList(from: metadataPlist, options: [], format: nil),
              let dict = raw as? [String: Any] else {
            return nil
        }
        let keys = [
            "artworkURL",
            "softwareIcon57x57URL",
            "iconUrl",
            "artworkUrl512",
            "artworkUrl100"
        ]
        for key in keys {
            if let value = dict[key] as? String, value.hasPrefix("http") {
                return value.replacingOccurrences(of: "57x57", with: "256x256")
            }
        }
        return nil
    }

    static func extractMinOSVersion(from metadataPlist: Data) -> String? {
        guard let raw = try? PropertyListSerialization.propertyList(from: metadataPlist, options: [], format: nil),
              let dict = raw as? [String: Any] else {
            return nil
        }
        for key in ["minimumOsVersion", "MinimumOSVersion", "minOSVersion"] {
            if let value = dict[key] as? String, !value.isEmpty {
                return value
            }
        }
        return nil
    }
}

enum AppIDParser {
    static func extractNumericID(from raw: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if let direct = StoreParsing.identifier(trimmed) {
            return direct
        }
        if trimmed.lowercased().hasPrefix("id"),
           let direct = StoreParsing.identifier(String(trimmed.dropFirst(2))) {
            return direct
        }
        if let regex = try? NSRegularExpression(
            pattern: #"(?:^|/|id)(\d{5,})(?:$|[/?#&])"#,
            options: [.caseInsensitive]
        ) {
            let range = NSRange(trimmed.startIndex..<trimmed.endIndex, in: trimmed)
            if let match = regex.matches(in: trimmed, range: range).last,
               match.numberOfRanges > 1,
               let numRange = Range(match.range(at: 1), in: trimmed) {
                return StoreParsing.identifier(String(trimmed[numRange]))
            }
        }
        return nil
    }
}

enum AppsListParser {
    /// Parses IPA_Downloader .txt formats:
    /// 1) `Name: 123456789` (AppsList.txt)
    /// 2) `Name: 123456789 | 15-16=861234567 | 17=872345678` (AppsListCustom.txt with iOS version mapping)
    /// 3) `Name: 123456789 | iOS | 2024-05-01` (AppsListAccount_*.txt)
    /// 4) Raw numeric ID or App Store URL per line
    static func parse(_ content: String) -> [CuratedAppEntry] {
        var seen = Set<String>()
        var result: [CuratedAppEntry] = []

        let rowRegex = try? NSRegularExpression(
            pattern: #"^\s*(.+?)\s*:\s*(\d{5,})(?:\s*\|\s*(.*))?\s*$"#,
            options: []
        )
        let iosFieldRegex = try? NSRegularExpression(
            pattern: #"^\s*(\d{1,2})(?:\s*-\s*(\d{1,2}))?\s*=\s*(\d+|NO_SUPPORT)\s*$"#,
            options: [.caseInsensitive]
        )

        for rawLine in content.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            if line.isEmpty || line.hasPrefix("#") || line.hasPrefix("//") {
                continue
            }

            if let rowRegex = rowRegex {
                let nsRange = NSRange(line.startIndex..<line.endIndex, in: line)
                if let match = rowRegex.firstMatch(in: line, range: nsRange),
                   let nameRange = Range(match.range(at: 1), in: line),
                   let idRange = Range(match.range(at: 2), in: line) {
                    let name = String(line[nameRange]).trimmingCharacters(in: .whitespacesAndNewlines)
                    let appID = String(line[idRange]).trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !seen.contains(appID) else { continue }
                    seen.insert(appID)

                    var iosMap: [Int: String] = [:]
                    var purchaseKind: String?
                    var purchaseDate: String?

                    if match.numberOfRanges > 3,
                       match.range(at: 3).location != NSNotFound,
                       let tailRange = Range(match.range(at: 3), in: line) {
                        let fields = String(line[tailRange])
                            .components(separatedBy: "|")
                            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                            .filter { !$0.isEmpty }

                        var iosCandidates: [Int: Set<String>] = [:]
                        var nonIOSFields: [String] = []

                        for field in fields {
                            let fRange = NSRange(field.startIndex..<field.endIndex, in: field)
                            if let iosRegex = iosFieldRegex,
                               let fMatch = iosRegex.firstMatch(in: field, range: fRange),
                               let firstRange = Range(fMatch.range(at: 1), in: field),
                               let valRange = Range(fMatch.range(at: 3), in: field),
                               let firstIOS = Int(field[firstRange]) {
                                let lastIOS: Int
                                if fMatch.range(at: 2).location != NSNotFound,
                                   let secondRange = Range(fMatch.range(at: 2), in: field),
                                   let parsedLast = Int(field[secondRange]) {
                                    lastIOS = parsedLast
                                } else {
                                    lastIOS = firstIOS
                                }
                                let value = String(field[valRange]).uppercased()
                                if firstIOS >= 1 && lastIOS >= firstIOS && lastIOS <= 99 {
                                    for ios in firstIOS...lastIOS {
                                        iosCandidates[ios, default: []].insert(value)
                                    }
                                }
                            } else {
                                nonIOSFields.append(field)
                            }
                        }

                        for (ios, values) in iosCandidates {
                            if values.count == 1, let only = values.first, only.allSatisfy(\.isNumber) {
                                iosMap[ios] = only
                            }
                        }

                        if let first = nonIOSFields.first {
                            purchaseKind = first
                        }
                        if nonIOSFields.count >= 2 {
                            purchaseDate = nonIOSFields[1]
                        }
                    }

                    result.append(CuratedAppEntry(
                        id: appID,
                        name: name.isEmpty ? "App \(appID)" : name,
                        iosVersionMap: iosMap,
                        purchaseKind: purchaseKind,
                        purchaseDate: purchaseDate
                    ))
                    continue
                }
            }

            if let fallbackID = AppIDParser.extractNumericID(from: line), !seen.contains(fallbackID) {
                seen.insert(fallbackID)
                result.append(CuratedAppEntry(id: fallbackID, name: "App \(fallbackID)"))
            }
        }

        return result
    }
}
