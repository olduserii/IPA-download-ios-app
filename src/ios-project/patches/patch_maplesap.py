#!/usr/bin/env python3
"""
Patches MapleSAP (StoreModels.swift and StoreSession.swift) to support:
1. Direct lookup & extraction of deleted/delisted App Store apps by numeric adamId
   with the 4-tier Apple Store download cascade and 2042 AuthTokenResumeFreeBuy retry.
2. Fast, ipatool-compatible free-license acquisition (MZFinance buyProduct) with
   STDQ -> GAME fallback, 5002 / HTTP 500 already-owned tolerance, and 2042 retry.
"""

from pathlib import Path
import sys


def patch_exact(path: Path, old: str, new: str, label: str) -> None:
    content = path.read_text(encoding="utf-8")
    count = content.count(old)
    if count != 1:
        raise SystemExit(
            f"[ERROR] Anchor mismatch in {path} for '{label}': expected 1 occurrence, found {count}."
        )
    path.write_text(content.replace(old, new, 1), encoding="utf-8")
    print(f"[OK] {path.name}: {label}")


def patch_store_models(sap_dir: Path) -> None:
    path = sap_dir / "StoreModels.swift"
    old = """        return StoreDownload(url: url, externalVersionID: version,
            availableVersionIDs: Array(Set(versions + [version])).sorted { (UInt64($0) ?? 0) > (UInt64($1) ?? 0) },
            metadata: try PropertyListSerialization.data(fromPropertyList: metadata, format: .xml, options: 0),
            sinfs: sinfs, md5: item["md5"] as? String ?? "")
    }
    static func failure(_ root: [String: Any]) throws {"""

    new = """        return StoreDownload(url: url, externalVersionID: version,
            availableVersionIDs: Array(Set(versions + [version])).sorted { (UInt64($0) ?? 0) > (UInt64($1) ?? 0) },
            metadata: try PropertyListSerialization.data(fromPropertyList: metadata, format: .xml, options: 0),
            sinfs: sinfs, md5: item["md5"] as? String ?? "")
    }
    public static func downloadDirect(
        _ root: [String: Any],
        appID: String,
        requestedVersion: String = "",
        expectedBundleID: String? = nil,
        email: String
    ) throws -> (app: StoreApp, download: StoreDownload) {
        try failure(root)
        guard let items = root["songList"] as? [[String: Any]], let item = items.first,
              var metadata = item["metadata"] as? [String: Any] else { throw StoreError.unavailable }
        guard identifier(metadata["itemId"]) == appID else { throw StoreError.versionMismatch }
        let versions = (metadata["softwareVersionExternalIdentifiers"] as? [Any] ?? []).compactMap(identifier)
        let actualVersion = identifier(metadata["softwareVersionExternalIdentifier"]) ?? versions.last ?? ""
        guard !actualVersion.isEmpty else { throw StoreError.invalidResponse }
        if !requestedVersion.isEmpty && actualVersion != requestedVersion {
            throw StoreError.versionMismatch
        }
        guard let bundleID = metadata["softwareVersionBundleId"] as? String, !bundleID.isEmpty else {
            throw StoreError.invalidResponse
        }
        if let expectedBundleID = expectedBundleID, !expectedBundleID.isEmpty, bundleID != expectedBundleID {
            throw StoreError.versionMismatch
        }
        guard let text = item["URL"] as? String else { throw StoreError.invalidResponse }
        let url = try CDNPolicy.validate(text)
        let rawName = (metadata["itemName"] as? String)
            ?? (metadata["bundleDisplayName"] as? String)
            ?? (metadata["playlistName"] as? String)
            ?? bundleID
        let resolvedName = rawName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? bundleID : rawName
        metadata["apple-id"] = email; metadata["userName"] = email
        let sinfItems = item["sinfs"] as? [[String: Any]] ?? []
        var sinfs: [Data] = []
        for entry in sinfItems {
            guard let data = entry["sinf"] as? Data, !data.isEmpty, data.count <= 1 << 20 else { throw StoreError.invalidResponse }
            sinfs.append(data)
        }
        let app = StoreApp(id: appID, bundleID: bundleID, name: resolvedName, price: nil)
        let download = StoreDownload(
            url: url,
            externalVersionID: actualVersion,
            availableVersionIDs: Array(Set(versions + [actualVersion])).sorted { (UInt64($0) ?? 0) > (UInt64($1) ?? 0) },
            metadata: try PropertyListSerialization.data(fromPropertyList: metadata, format: .xml, options: 0),
            sinfs: sinfs,
            md5: item["md5"] as? String ?? ""
        )
        return (app, download)
    }
    static func failure(_ root: [String: Any]) throws {"""

    patch_exact(path, old, new, "add StoreParsing.downloadDirect")


def patch_store_session(sap_dir: Path) -> None:
    path = sap_dir / "StoreSession.swift"

    old_descriptor_end = """            return try await requestDescriptor(app, version: version)
        }
    }
    private func catalogCountry(_ override: String?) throws -> String {"""

    new_descriptor_end = """            return try await requestDescriptor(app, version: version)
        }
    }
    public func inspectDeleted(
        appID: String,
        externalVersionID: String = "",
        expectedBundleID: String? = nil
    ) async throws -> (app: StoreApp, download: StoreDownload) {
        guard !busy else { throw SAPError.invalidState }
        busy = true; defer { busy = false }
        guard StoreParsing.identifier(appID) != nil else { throw StoreError.invalidApp }
        guard externalVersionID.isEmpty || StoreParsing.identifier(externalVersionID) != nil else { throw StoreError.invalidApp }
        try await resolveBag()
        let placeholder = StoreApp(id: appID, bundleID: expectedBundleID ?? "", name: "App \\(appID)", price: nil)
        return try await requestDescriptorDirect(placeholder, version: externalVersionID, expectedBundleID: expectedBundleID)
    }
    public func acquireFreeLicense(
        appID: String,
        country: String? = nil,
        skipLookup: Bool = false
    ) async throws {
        guard !busy else { throw SAPError.invalidState }
        busy = true; defer { busy = false }
        guard StoreParsing.identifier(appID) != nil else { throw StoreError.invalidApp }
        try await resolveBag()
        let app: StoreApp
        if skipLookup {
            app = StoreApp(id: appID, bundleID: "", name: "App \\(appID)", price: 0, catalogCountry: country)
        } else if let lookedUp = try? await lookup(appID, country: country) {
            app = lookedUp
        } else if country == nil, let usLookedUp = try? await lookup(appID, country: "us") {
            app = usLookedUp
        } else {
            app = StoreApp(id: appID, bundleID: "", name: "App \\(appID)", price: 0, catalogCountry: country)
        }
        guard (app.price ?? 0) == 0 else { throw StoreError.paidPurchase }
        do {
            try await directBuyProduct(app)
        } catch let purchaseError as StoreError where purchaseError == .http(500) || purchaseError == .invalidResponse {
            await diagnostic("purchase-outcome=ambiguous-verifying-license")
            _ = try await requestDescriptorDirect(app, version: "", expectedBundleID: nil)
        }
    }
    private func directBuyProduct(_ app: StoreApp) async throws {
        let prefix = account.pod.map { $0.isEmpty ? "" : "p\\($0)-" } ?? ""
        let purchaseURL = URL(string: "https://\\(prefix)buy.itunes.apple.com/WebObjects/MZFinance.woa/wa/buyProduct")!
        let accountCountry = try? Storefront.country(account.storefront)
        let regional = app.catalogCountry.map { $0 != accountCountry } ?? false
        let purchaseAgent = regional
            ? "Configurator/2.20 (Macintosh; OS X 26.5.1; 25F80) AppleWebKit/1624.2.5.11.4"
            : SAPProtocol.userAgent

        func makeBody(pricing: String, authedForBuy: Bool) -> [String: Any] {
            var body: [String: Any] = [
                "appExtVrsId": "0",
                "hasAskedToFulfillPreorder": "true",
                "buyWithoutAuthorization": "true",
                "hasDoneAgeCheck": "true",
                "guid": identity.guid,
                "price": "0",
                "pricingParameters": pricing,
                "productType": "C"
            ]
            if regional {
                body["salableAdamId"] = app.id
            } else {
                body["salableAdamId"] = NSNumber(value: UInt64(app.id) ?? 0)
                body["needDiv"] = "0"
                body["origPage"] = "Software-\\(app.id)"
                body["origPageLocation"] = "Buy"
            }
            if authedForBuy {
                body["hasBeenAuthedForBuy"] = "true"
            }
            return body
        }

        for pricing in ["STDQ", "GAME"] {
            var authedForBuy = false
            for round in 0..<2 {
                await progress(.purchase)
                await diagnostic("purchase-route=MZFinance-direct; pricing=\\(pricing); round=\\(round + 1)")
                let result: [String: Any]
                do {
                    result = try await post(
                        purchaseURL,
                        body: makeBody(pricing: pricing, authedForBuy: authedForBuy),
                        token: true,
                        retry: false,
                        guidQuery: false,
                        userAgent: purchaseAgent
                    )
                } catch let err as StoreError where err == .http(500) {
                    await diagnostic("purchase-outcome=http500-already-owned")
                    return
                }

                let failureCode = StoreParsing.identifier(result["failureType"]) ?? ""
                if failureCode == "5002" {
                    await diagnostic("purchase-outcome=already-owned")
                    return
                }
                if failureCode == "2059", pricing == "STDQ" {
                    await diagnostic("purchase-recovery=2059-STDQ-to-GAME")
                    break
                }
                // Apple 2042 AuthTokenResumeFreeBuy confirmation retry (ipatool-cpp parity)
                if failureCode == "2042", !authedForBuy {
                    await diagnostic("purchase-recovery=2042-hasBeenAuthedForBuy")
                    authedForBuy = true
                    continue
                }
                try StoreParsing.failure(result)
                guard result["jingleDocType"] as? String == "purchaseSuccess",
                      StoreParsing.identifier(result["status"]) == "0" else {
                    throw StoreError.licenseRequired
                }
                await diagnostic("purchase-outcome=confirmed")
                return
            }
        }
        throw StoreError.invalidResponse
    }
    private func catalogCountry(_ override: String?) throws -> String {"""

    patch_exact(path, old_descriptor_end, new_descriptor_end, "add inspectDeleted & ipatool-parity acquireFreeLicense")

    old_payload = """    private func payload(_ app: StoreApp, version: String, key: String) -> [String: Any] {
        ["creditDisplay": "", "guid": identity.guid, "salableAdamId": NSNumber(value: UInt64(app.id) ?? 0), "serialNumber": "0", key: version]
    }"""

    new_payload = """    private static func pickPreferredError(current: Error?, candidate: Error) -> Error {
        guard let current = current else { return candidate }
        if let storeErr = candidate as? StoreError, storeErr == .licenseRequired {
            return candidate
        }
        return current
    }

    private func requestDescriptorDirect(
        _ app: StoreApp,
        version: String,
        expectedBundleID: String?
    ) async throws -> (app: StoreApp, download: StoreDownload) {
        var preferredError: Error?
        var lastError: Error?

        // 1. Enterprise / Configurator ent/download with account-bound kbsync
        if let endpoint = bag?["volumeStoreDownloadProduct"],
           URL(string: endpoint)?.path == "/WebObjects/DownloadDispatch.woa/wa/ent/download" {
            do {
                let url = try dispatchURL(endpoint, path: "/WebObjects/DownloadDispatch.woa/wa/ent/download")
                if let cached = try persistence.load(dsid: account.dsid, guid: account.guid) {
                    do {
                        return try await entDirect(url, app: app, version: version, expectedBundleID: expectedBundleID, blob: cached)
                    } catch {
                        try Task.checkCancellation()
                        if (error as? StoreError) == .sessionExpired { throw error }
                        if (error as? StoreError) == .licenseRequired { throw error }
                        await diagnostic("recovery=deleted-rejected-cached-kbsync; category=\\(ResponseDiagnostic.category(error))")
                        try? persistence.clear()
                    }
                }
                guard let dsid = UInt64(account.dsid), dsid > 0 else { throw AuthenticationError.invalidSession }
                await progress(.kbsync)
                let blob = try generator.generate(identity: identity, dsid: dsid)
                try Task.checkCancellation()
                let result = try await entDirect(url, app: app, version: version, expectedBundleID: expectedBundleID, blob: blob)
                try? persistence.save(blob, dsid: account.dsid, guid: account.guid)
                return result
            } catch {
                try Task.checkCancellation()
                if (error as? StoreError) == .sessionExpired { throw error }
                await diagnostic("recovery=deleted-ent-to-pod; category=\\(ResponseDiagnostic.category(error))")
                lastError = error
                preferredError = Self.pickPreferredError(current: preferredError, candidate: error)
            }
        }

        // 2. Pod volumeStoreDownloadProduct (cookie session, then X-Token)
        let prefix = account.pod.map { $0.isEmpty ? "" : "p\\($0)-" } ?? ""
        let legacy = URL(string: "https://\\(prefix)buy.itunes.apple.com/WebObjects/MZFinance.woa/wa/volumeStoreDownloadProduct")!
        for useToken in [false, true] {
            do {
                await progress(.legacy)
                let root = try await post(legacy, body: payload(app, version: version, key: "externalVersionId"), token: useToken)
                return try StoreParsing.downloadDirect(root, appID: app.id, requestedVersion: version, expectedBundleID: expectedBundleID, email: account.email)
            } catch {
                try Task.checkCancellation()
                if (error as? StoreError) == .sessionExpired && useToken { throw error }
                await diagnostic("recovery=deleted-pod-token-\\(useToken); category=\\(ResponseDiagnostic.category(error))")
                lastError = error
                preferredError = Self.pickPreferredError(current: preferredError, candidate: error)
            }
        }

        // 3. Bag redownloadProduct (/r/redownload)
        if let redownload = bag?["redownloadProduct"] {
            for useToken in [false, true] {
                do {
                    await progress(.redownload)
                    let root = try await post(dispatchURL(redownload, path: "/r/redownload"), body: payload(app, version: version, key: "appExtVrsId"), token: useToken)
                    return try StoreParsing.downloadDirect(root, appID: app.id, requestedVersion: version, expectedBundleID: expectedBundleID, email: account.email)
                } catch {
                    try Task.checkCancellation()
                    if (error as? StoreError) == .sessionExpired && useToken { throw error }
                    await diagnostic("recovery=deleted-redownload-token-\\(useToken); category=\\(ResponseDiagnostic.category(error))")
                    lastError = error
                    preferredError = Self.pickPreferredError(current: preferredError, candidate: error)
                }
            }
        }

        // 4. Bag updateProduct (/up/updateProduct)
        if let update = bag?["updateProduct"] {
            for useToken in [false, true] {
                do {
                    await progress(.update)
                    let root = try await post(dispatchURL(update, path: "/up/updateProduct"), body: payload(app, version: version, key: "appExtVrsId"), token: useToken)
                    return try StoreParsing.downloadDirect(root, appID: app.id, requestedVersion: version, expectedBundleID: expectedBundleID, email: account.email)
                } catch {
                    try Task.checkCancellation()
                    if (error as? StoreError) == .sessionExpired && useToken { throw error }
                    await diagnostic("recovery=deleted-update-token-\\(useToken); category=\\(ResponseDiagnostic.category(error))")
                    lastError = error
                    preferredError = Self.pickPreferredError(current: preferredError, candidate: error)
                }
            }
        }

        throw preferredError ?? lastError ?? StoreError.unavailable
    }

    private func entDirect(
        _ url: URL,
        app: StoreApp,
        version: String,
        expectedBundleID: String?,
        blob: Data
    ) async throws -> (app: StoreApp, download: StoreDownload) {
        guard !blob.isEmpty else { throw StoreError.native(8) }
        var body = payload(app, version: version, key: "externalVersionId")
        body["salableAdamId"] = app.id
        body["kbsync"] = blob.base64EncodedString()
        body["serialNumber"] = (Data([0x54, 0xc8, 0xb0, 0xa9, 0x88]) + identity.hardwareID.dropFirst(2)).base64EncodedString()
        await progress(.ent)
        var root = try await post(url, body: body, token: true, ent: true)
        if StoreParsing.identifier(root["failureType"]) == "2042" {
            await diagnostic("recovery=ent-2042-hasBeenAuthedForBuy")
            body["hasBeenAuthedForBuy"] = "true"
            root = try await post(url, body: body, token: true, ent: true)
        }
        return try StoreParsing.downloadDirect(root, appID: app.id, requestedVersion: version, expectedBundleID: expectedBundleID, email: account.email)
    }

    private func payload(_ app: StoreApp, version: String, key: String) -> [String: Any] {
        var body: [String: Any] = ["creditDisplay": "", "guid": identity.guid, "salableAdamId": NSNumber(value: UInt64(app.id) ?? 0), "serialNumber": "0"]
        if !version.isEmpty {
            body[key] = version
        }
        return body
    }"""

    patch_exact(path, old_payload, new_payload, "add 4-tier deleted-app cascade, 2042 recovery & optional version payload")


def main() -> None:
    if len(sys.argv) != 2:
        raise SystemExit("Usage: patch_maplesap.py <path-to-MapleSAP-Sources>")
    sap_dir = Path(sys.argv[1]).resolve()
    if not (sap_dir / "StoreSession.swift").exists():
        raise SystemExit(f"[ERROR] StoreSession.swift not found under {sap_dir}")
    patch_store_models(sap_dir)
    patch_store_session(sap_dir)
    print("[SUCCESS] MapleSAP patched cleanly for Deleted Apps & fast ipatool-parity purchase.")


if __name__ == "__main__":
    main()
