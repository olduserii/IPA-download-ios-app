import Foundation
import MapleSAP

struct SideStoreAnisetteServer: Codable, Identifiable, Hashable {
    var id: String { address }
    let name: String
    let address: String
    let kind: Int?

    static let serversJSONURL = URL(string: "https://raw.githubusercontent.com/SideStore/anisette-servers/main/servers.json")!

    static let builtInServers: [SideStoreAnisetteServer] = [
        SideStoreAnisetteServer(name: "SideStore Official", address: "https://ani.sidestore.io", kind: 0),
        SideStoreAnisetteServer(name: "iDH Server (SideStore)", address: "https://ani.idevicehacked.com", kind: 0),
        SideStoreAnisetteServer(name: "neoarz", address: "https://ani.neoarz.com", kind: 0),
        SideStoreAnisetteServer(name: "pythonplayer123", address: "https://ani3server.fly.dev", kind: 0),
        SideStoreAnisetteServer(name: "Jayden's Server", address: "https://ani.jaydenha.uk", kind: 0),
        SideStoreAnisetteServer(name: "crystall1nedev", address: "https://anisette.crystall1ne.dev", kind: 0),
        SideStoreAnisetteServer(name: "ethxn omnisette", address: "https://omni.ethxn.xyz", kind: 0),
        SideStoreAnisetteServer(name: "uwucloud", address: "https://ani.uwucloud.fun", kind: 0),
        SideStoreAnisetteServer(name: "koremi", address: "https://ani.sjwon0368.dpdns.org", kind: 0),
    ]
}

struct SideStoreAnisettePayload: Sendable {
    let serverAddress: String
    let serverName: String
    let headers: [String: String]
    let latencyMs: Int

    var oneTimePassword: String { headers["X-Apple-I-MD"] ?? "" }
    var machineID: String { headers["X-Apple-I-MD-M"] ?? "" }
    var routingInfo: String { headers["X-Apple-I-MD-RINFO"] ?? "" }

    /// Converts SideStore Anisette headers to the exact minimal header set used by majd/ipatool
    /// during Apple Store `/authenticate` (avoiding stale timestamps or conflicting client headers).
    func authHeaders() -> [String: String] {
        var mapped: [String: String] = [:]
        if let md = headers["X-Apple-I-MD"], !md.isEmpty {
            mapped["X-Apple-AMD"] = md
        }
        if let mdm = headers["X-Apple-I-MD-M"], !mdm.isEmpty {
            mapped["X-Apple-AMD-M"] = mdm
        }
        for key in ["X-Apple-I-MD-RINFO", "X-MMe-Client-Info", "X-Mme-Device-Id"] {
            if let value = headers[key], !value.isEmpty {
                mapped[key] = value
            }
        }
        return mapped
    }
}

enum SideStoreAnisetteError: Error, LocalizedError {
    case noServers
    case allServersFailed(String)
    case invalidPayload(String)

    var errorDescription: String? {
        switch self {
        case .noServers:
            return "Список серверов SideStore Anisette пуст."
        case .allServersFailed(let detail):
            return "SideStore Anisette серверы не ответили: \(detail)"
        case .invalidPayload(let server):
            return "Сервер \(server) вернул неполный Anisette-ответ."
        }
    }
}

private struct SideStoreServersResponse: Decodable {
    let servers: [SideStoreAnisetteServer]
}

actor SideStoreAnisetteClient {
    private let session: URLSession

    init() {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 3.5
        config.timeoutIntervalForResource = 5.0
        config.urlCache = nil
        config.waitsForConnectivity = false
        self.session = URLSession(configuration: config)
    }

    func fetchOfficialServerList() async -> [SideStoreAnisetteServer] {
        var req = URLRequest(url: SideStoreAnisetteServer.serversJSONURL)
        req.timeoutInterval = 5.0
        req.setValue("SideStore/1.0 IPADowloader/4.0", forHTTPHeaderField: "User-Agent")
        do {
            let (data, response) = try await session.data(for: req)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
                return SideStoreAnisetteServer.builtInServers
            }
            if let wrapped = try? JSONDecoder().decode(SideStoreServersResponse.self, from: data),
               !wrapped.servers.isEmpty {
                return wrapped.servers.filter { $0.address.hasPrefix("https://") }
            }
            if let list = try? JSONDecoder().decode([SideStoreAnisetteServer].self, from: data),
               !list.isEmpty {
                return list.filter { $0.address.hasPrefix("https://") }
            }
        } catch {
            return SideStoreAnisetteServer.builtInServers
        }
        return SideStoreAnisetteServer.builtInServers
    }

    /// Races up to 4 SideStore Anisette servers concurrently and returns the fastest valid payload (~250-600ms).
    /// Falls back to a second parallel batch if the first batch fails, avoiding sequential 10s+ hangs.
    func fetchWithFailover(
        preferredAddress: String,
        servers: [SideStoreAnisetteServer]
    ) async throws -> SideStoreAnisettePayload {
        var ordered: [SideStoreAnisetteServer] = []
        let trimmedPreferred = preferredAddress.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedPreferred.isEmpty {
            if let match = servers.first(where: { $0.address == trimmedPreferred }) {
                ordered.append(match)
            } else if trimmedPreferred.hasPrefix("https://") {
                ordered.append(SideStoreAnisetteServer(name: "Custom Server", address: trimmedPreferred, kind: 0))
            }
        }
        for server in servers where !ordered.contains(where: { $0.address == server.address }) {
            ordered.append(server)
        }
        if ordered.isEmpty {
            ordered = SideStoreAnisetteServer.builtInServers
        }
        guard !ordered.isEmpty else { throw SideStoreAnisetteError.noServers }

        var errors: [String] = []
        let batchSize = 4
        var index = 0
        while index < ordered.count {
            let batch = Array(ordered[index..<min(index + batchSize, ordered.count)])
            index += batchSize

            if let winner = await raceBatch(batch, errors: &errors) {
                return winner
            }
        }
        throw SideStoreAnisetteError.allServersFailed(errors.prefix(3).joined(separator: " | "))
    }

    private func raceBatch(
        _ batch: [SideStoreAnisetteServer],
        errors: inout [String]
    ) async -> SideStoreAnisettePayload? {
        await withTaskGroup(of: Result<SideStoreAnisettePayload, Error>.self) { group in
            for server in batch {
                group.addTask { [weak self] in
                    guard let self else { return .failure(CancellationError()) }
                    do {
                        return .success(try await self.fetchSingle(server: server))
                    } catch {
                        return .failure(error)
                    }
                }
            }
            for await result in group {
                switch result {
                case .success(let payload):
                    group.cancelAll()
                    return payload
                case .failure(let err):
                    if !(err is CancellationError) {
                        errors.append(err.localizedDescription)
                    }
                }
            }
            return nil
        }
    }

    func fetchSingle(server: SideStoreAnisetteServer) async throws -> SideStoreAnisettePayload {
        guard let url = URL(string: server.address), url.scheme == "https" else {
            throw SideStoreAnisetteError.invalidPayload(server.address)
        }
        let started = Date()
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 3.5
        request.setValue("SideStore/1.0 (iOS; IPADowloader)", forHTTPHeaderField: "User-Agent")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw SideStoreAnisetteError.invalidPayload(server.address)
        }
        guard http.statusCode == 200 else {
            throw URLError(.badServerResponse, userInfo: [
                NSLocalizedDescriptionKey: "\(server.name): HTTP \(http.statusCode)"
            ])
        }
        guard let raw = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw SideStoreAnisetteError.invalidPayload(server.address)
        }
        var headers: [String: String] = [:]
        for (key, value) in raw {
            if let text = value as? String {
                headers[key] = text
            } else if let num = value as? NSNumber {
                headers[key] = num.stringValue
            }
        }
        guard let md = headers["X-Apple-I-MD"], !md.isEmpty,
              let mdm = headers["X-Apple-I-MD-M"], !mdm.isEmpty else {
            throw SideStoreAnisetteError.invalidPayload(server.address)
        }
        let elapsedMs = max(1, Int(Date().timeIntervalSince(started) * 1000))
        return SideStoreAnisettePayload(
            serverAddress: server.address,
            serverName: server.name,
            headers: headers,
            latencyMs: elapsedMs
        )
    }
}

/// Wraps AppleAuthenticationTransport to inject fresh SideStore Anisette headers
/// strictly onto Apple Store `/authenticate` login requests (never on `buyProduct`
/// or download endpoints where expired third-party OTPs trigger Apple error 1008/2042).
final class AnisetteAuthenticatedTransport: AuthenticationTransport {
    private let base: AppleAuthenticationTransport
    private let lock = NSLock()
    private var anisetteHeaders: [String: String]

    init(
        cookies: [StoreCookie] = [],
        isolatedConnections: Bool = false,
        anisetteHeaders: [String: String] = [:]
    ) {
        self.base = AppleAuthenticationTransport(cookies: cookies, isolatedConnections: isolatedConnections)
        self.anisetteHeaders = anisetteHeaders
    }

    func updateAnisetteHeaders(_ headers: [String: String]) {
        lock.lock()
        self.anisetteHeaders = headers
        lock.unlock()
    }

    func close() {
        base.close()
    }

    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        var enriched = request
        let headersToApply: [String: String] = {
            lock.lock()
            defer { lock.unlock() }
            return anisetteHeaders
        }()

        if !headersToApply.isEmpty,
           let url = request.url,
           let host = url.host?.lowercased(),
           host.hasSuffix(".itunes.apple.com") || host.hasSuffix(".apple.com") {
            let path = url.path.lowercased()
            // Strictly attach Anisette headers ONLY to authentication requests (ipatool parity)
            if path.contains("/authenticate") || path.contains("/auth/") {
                for (key, value) in headersToApply where enriched.value(forHTTPHeaderField: key) == nil {
                    enriched.setValue(value, forHTTPHeaderField: key)
                }
            }
        }
        return try await base.send(enriched)
    }

    func cookies() async -> [StoreCookie] {
        await base.cookies()
    }

    func cookieDiagnostic(for url: URL) async -> String {
        let baseDiag = await base.cookieDiagnostic(for: url)
        let count: Int = {
            lock.lock()
            defer { lock.unlock() }
            return anisetteHeaders.count
        }()
        return "\(baseDiag); anisette-auth-headers=\(count)"
    }
}
