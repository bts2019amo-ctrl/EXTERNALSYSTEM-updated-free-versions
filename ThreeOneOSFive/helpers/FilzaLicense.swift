import Foundation
import CryptoKit

/// Result of a remote key validation.
struct FilzaValidationResult {
    let valid: Bool
    let message: String?
    let detail: String?
    let expiresAt: String?
    let expiration: String?
    let type: String?
    let lifetime: Bool?
}

enum PatchHubDownloadOutcome: Sendable {
    case success(URL)
    case failure(String)
}

private final class HostBoundRedirectDelegate: NSObject, URLSessionTaskDelegate {
    private let allowedHost: String

    init(allowedHost: String) {
        self.allowedHost = allowedHost.lowercased()
    }

    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping (URLRequest?) -> Void
    ) {
        guard let url = request.url,
              url.scheme?.lowercased() == "https",
              url.host?.lowercased() == allowedHost else {
            completionHandler(nil)
            return
        }
        completionHandler(request)
    }
}

/// Validates login keys through PatchHub and consumes its authenticated feed.
enum FilzaLicense {
    static let patchHubBaseURL = URL(string: "https://painel.proxysystem.org/catalogo/patches76")!
    static let timeout: TimeInterval = 15

    private static func log(_ message: String) {
        #if DEBUG
        NSLog("[FilzaLicense] %@", message)
        #endif
    }

    static func hostBoundSession(allowedHost: String) -> URLSession {
        URLSession(
            configuration: .ephemeral,
            delegate: HostBoundRedirectDelegate(allowedHost: allowedHost),
            delegateQueue: nil
        )
    }

    private static func downloadFailureMessage(_ error: Error, stage: String) -> String {
        if stage == "package validation", let packageError = error as? PatchPackageError {
            switch packageError {
            case .unsupportedFormat:
                return "O servidor não enviou um pacote .3105 compatível com o app (pode ter retornado uma página HTML ou outro arquivo)."
            case .unsupportedVersion:
                return "O pacote .3105 usa uma versão que esta versão do app não reconhece."
            case .invalidPasswordOrCorruptedPackage:
                return "O pacote .3105 está incompleto ou corrompido."
            default:
                return "O conteúdo recebido não passou pela validação do pacote .3105."
            }
        }
        if let urlError = error as? URLError {
            switch urlError.code {
            case .notConnectedToInternet:
                return "Sem conexão com a internet para baixar o pacote."
            case .timedOut:
                return "O servidor demorou para responder; tente baixar novamente."
            case .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed, .networkConnectionLost:
                return "Não foi possível conectar ao servidor do PatchHub."
            default:
                return "Falha de rede ao baixar o pacote .3105."
            }
        }
        switch stage {
        case "protected cache write":
            return "O pacote foi recebido, mas não pôde ser salvo no cache protegido do app."
        case "cache verification":
            return "O pacote foi salvo, mas a verificação do cache protegido falhou."
        default:
            return "Não foi possível validar ou salvar o pacote .3105."
        }
    }

    // MARK: - Device HWID (anti-crack binding)
    //
    // Derived from the device's anonymous identifier (ASIdentifierManager)
    // hashed with SHA-256. Not a fixed value – each device gets its own.
    // If the IDFA is unavailable (privacy), falls back to a stable UUID
    // stored in Keychain so the same device always presents the same HWID.

    static func deviceHWID() -> String {
        if let idfa = UIDevice.current.identifierForVendor?.uuidString {
            let data = Data(idfa.utf8)
            let hash = SHA256.hash(data: data)
            return hash.compactMap { String(format: "%02x", $0) }.joined()
        }
        // Fallback: persistent UUID in Keychain
        let service = "com.apple.mobile.MobileHouseArrest.hwid"
        let account = "device-id"
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: CFTypeRef?
        if SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
           let d = result as? Data, let s = String(data: d, encoding: .utf8) {
            return s
        }
        let newID = UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased()
        var item = query
        item[kSecValueData as String] = Data(newID.utf8)
        item[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        SecItemAdd(item as CFDictionary, nil)
        return newID
    }

    /// Performs only a basic Mach-O header sanity check; this is not signature attestation.
    static func verifyBinaryIntegrity() -> Bool {
        #if targetEnvironment(simulator)
        return true
        #else
        guard let exePath = Bundle.main.executablePath else { return false }

        do {
            let handle = try FileHandle(forReadingFrom: URL(fileURLWithPath: exePath))
            defer { try? handle.close() }

            guard let header = try handle.read(upToCount: 4),
                  header.count == 4 else {
                return false
            }

            let magic = header.enumerated().reduce(UInt32(0)) { result, item in
                result | (UInt32(item.element) << UInt32(item.offset * 8))
            }

            return magic == 0xFEEDFACE ||
                   magic == 0xFEEDFACF ||
                   magic == 0xCEFAEDFE ||
                   magic == 0xCFFAEDFE
        } catch {
            return false
        }
        #endif
    }

    // MARK: - Public API

    /// Validate a key through the PatchHub POST route; credentials never enter a URL.
    static func validate(key: String) async -> FilzaValidationResult {
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return FilzaValidationResult(valid: false, message: nil, detail: nil,
                                          expiresAt: nil, expiration: nil, type: nil, lifetime: nil)
        }
        // Anti-crack: reject if binary integrity is broken
        guard verifyBinaryIntegrity() else {
            return FilzaValidationResult(valid: false, message: "Integrity check failed",
                                          detail: "App binary modified",
                                          expiresAt: nil, expiration: nil, type: nil, lifetime: nil)
        }
        do {
            let input: [String: Any] = ["key": trimmed, "deviceId": deviceHWID()]
            let inputData = try JSONSerialization.data(withJSONObject: input)
            let validationURL = patchHubBaseURL
                .appendingPathComponent("api")
                .appendingPathComponent("mobile")
                .appendingPathComponent("license")
                .appendingPathComponent("check")
            var req = URLRequest(url: validationURL)
            req.httpMethod = "POST"
            req.httpBody = inputData
            req.timeoutInterval = timeout
            req.setValue("application/json", forHTTPHeaderField: "Accept")
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")

            let session = hostBoundSession(allowedHost: patchHubBaseURL.host ?? "painel.proxysystem.org")
            defer { session.invalidateAndCancel() }
            let (data, response) = try await session.data(for: req)
            let http = (response as? HTTPURLResponse)?.statusCode ?? 0
            let parsed = parseMobileLicenseResponse(data)
            guard (200..<300).contains(http) else {
                return FilzaValidationResult(valid: false,
                                              message: parsed.message,
                                              detail: parsed.detail ?? "HTTP \(http)",
                                              expiresAt: parsed.expiresAt,
                                              expiration: parsed.expiration,
                                              type: parsed.type,
                                              lifetime: parsed.lifetime)
            }
            return parsed
        } catch {
            let nsError = error as NSError
            log("key validation request failed (domain=\(nsError.domain), code=\(nsError.code))")
            return FilzaValidationResult(valid: false, message: nil,
                                          detail: "License validation service unavailable",
                                          expiresAt: nil, expiration: nil, type: nil, lifetime: nil)
        }
    }

    // MARK: - Catalog (online file updates)

    struct CatalogItem: Identifiable, Sendable, Codable {
        let id: String
        let name: String
        let img: String?
        let url: String
        let file: String
        let cat: String?
        let game: String?
        let password: String?
        let extra: Bool?
        let rank: Int?
        let packageSize: Int?
        let packageSha256: String?
        let packageFormatVersion: Int?
        let isPasswordProtected: Bool?

        var remoteFilename: String {
            let name = file.isEmpty ? (URL(string: url)?.lastPathComponent ?? id) : file
            return URL(fileURLWithPath: name).lastPathComponent
        }

        // Stable opaque cache names prevent readable titles and server file
        // names from appearing in the local package directory.
        static func cacheFilename(catalogID: String, remoteFilename: String) -> String {
            let source = Data("patch-cache-v1|\(catalogID)|\(remoteFilename)".utf8)
            let digest = SHA256.hash(data: source)
            let opaque = digest.map { String(format: "%02x", $0) }.joined()
            return "\(opaque).r7v"
        }

        var localFilename: String {
            Self.cacheFilename(catalogID: id, remoteFilename: remoteFilename)
        }
    }

    struct Catalog: Sendable, Codable {
        let items: [CatalogItem]
        let enabledGames: [String]
        let enabledFeatures: [String]
        let maintenanceEnabled: Bool
        let maintenanceMessage: String

        init(items: [CatalogItem], enabledGames: [String] = SelectedGame.allCases.map(\.rawValue), enabledFeatures: [String] = PatchCatalog.Category.allCases.map(\.rawValue), maintenanceEnabled: Bool = false, maintenanceMessage: String = "O app está temporariamente em manutenção. Tente novamente mais tarde.") {
            self.items = items
            self.enabledGames = enabledGames
            self.enabledFeatures = enabledFeatures
            self.maintenanceEnabled = maintenanceEnabled
            self.maintenanceMessage = maintenanceMessage
        }

        private enum CodingKeys: String, CodingKey {
            case items, enabledGames, enabledFeatures, maintenanceEnabled, maintenanceMessage
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            items = try container.decode([CatalogItem].self, forKey: .items)
            enabledGames = try container.decodeIfPresent([String].self, forKey: .enabledGames)
                ?? SelectedGame.allCases.map(\.rawValue)
            enabledFeatures = try container.decodeIfPresent([String].self, forKey: .enabledFeatures)
                ?? PatchCatalog.Category.allCases.map(\.rawValue)
            maintenanceEnabled = try container.decodeIfPresent(Bool.self, forKey: .maintenanceEnabled) ?? false
            maintenanceMessage = try container.decodeIfPresent(String.self, forKey: .maintenanceMessage)
                ?? "O app está temporariamente em manutenção. Tente novamente mais tarde."
        }
    }

    private static func patchHubResolvedURL(_ rawURL: String?, baseURL: URL) -> String? {
        guard let rawURL = rawURL?.trimmingCharacters(in: .whitespacesAndNewlines),
              !rawURL.isEmpty,
              let resolved = URL(string: rawURL, relativeTo: baseURL)?.absoluteURL,
              resolved.scheme?.lowercased() == "https",
              resolved.host?.lowercased() == baseURL.host?.lowercased() else {
            return nil
        }
        return resolved.absoluteString
    }

    //     static func fetchCatalog() — legacy audit marker; the authenticated overload is used.
    static func fetchCatalog(clientKey: String, deviceID: String) async -> (catalog: Catalog?, failureMessage: String?) {
        do {
            let catalogURL = patchHubBaseURL
                .appendingPathComponent("api")
                .appendingPathComponent("mobile")
                .appendingPathComponent("catalog")
            var req = URLRequest(url: catalogURL)
            req.timeoutInterval = 30
            req.setValue("application/json", forHTTPHeaderField: "Accept")
            req.setValue("Bearer \(clientKey)", forHTTPHeaderField: "Authorization")
            req.setValue(deviceID, forHTTPHeaderField: "X-PatchHub-Device-Id")
            let session = hostBoundSession(allowedHost: patchHubBaseURL.host ?? "painel.proxysystem.org")
            defer { session.invalidateAndCancel() }
            let (data, response) = try await session.data(for: req)
            guard let http = response as? HTTPURLResponse else {
                return (nil, "Resposta inválida do servidor PatchHub.")
            }
            guard http.url?.scheme?.lowercased() == "https",
                  http.url?.host?.lowercased() == patchHubBaseURL.host?.lowercased() else {
                return (nil, "O feed PatchHub respondeu por um endereço HTTPS inesperado.")
            }
            guard (200..<300).contains(http.statusCode) else {
                let message: String
                switch http.statusCode {
                case 401, 403:
                    return (nil, "CLIENT_KEY_REJECTED")
                case 429:
                    message = "O PatchHub está temporariamente ocupado. Tente novamente em instantes."
                default:
                    message = "O PatchHub respondeu HTTP \(http.statusCode). Tente novamente mais tarde."
                }
                log("catalog request rejected with HTTP \(http.statusCode)")
                return (nil, message)
            }
            guard http.value(forHTTPHeaderField: "Content-Type")?.lowercased().contains("application/json") == true else {
                log("catalog endpoint returned a non-JSON content type")
                return (nil, "O servidor do PatchHub retornou uma página HTML em vez da lista JSON. Verifique a rota móvel /api/mobile/catalog.")
            }
            guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let arr = obj["patches"] as? [[String: Any]] else {
                return (nil, "O PatchHub enviou uma lista de patches inválida.")
            }
            let enabledGames = normalizedEnabledGames(obj["enabledGames"] as? [Any])
            let enabledFeatures = normalizedEnabledFeatures(obj["enabledFeatures"] as? [Any])
            let maintenanceEnabled = obj["maintenanceEnabled"] as? Bool ?? false
            let maintenanceMessage = normalizedMaintenanceMessage(obj["maintenanceMessage"] as? String)
            let activeObjects = arr.filter {
                guard ($0["maintenance"] as? Bool) != true else { return false }
                let game = normalizedGame($0["game"] as? String ?? SelectedGame.ffNormal.rawValue)
                let feature = PatchCatalog.Category(remoteFeature: $0["feature"] as? String)?.rawValue
                return enabledGames.contains(game) && feature.map(enabledFeatures.contains) == true
            }
            let items = activeObjects.compactMap { o -> CatalogItem? in
                guard
                      let id = o["id"] as? String,
                      let feature = o["feature"] as? String,
                      let category = PatchCatalog.Category(remoteFeature: feature),
                      let packageURL = patchHubResolvedURL(o["packageURL"] as? String, baseURL: patchHubBaseURL),
                      let file = o["packageFilename"] as? String,
                      !file.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                      let packageSize = o["packageSize"] as? Int,
                      packageSize > 0,
                      packageSize <= 25 * 1024 * 1024,
                      let packageSha256 = o["packageSha256"] as? String,
                      packageSha256.range(of: "^[a-fA-F0-9]{64}$", options: .regularExpression) != nil,
                      let packageFormatVersion = o["packageFormatVersion"] as? Int,
                      (1...3).contains(packageFormatVersion),
                      let isPasswordProtected = o["isPasswordProtected"] as? Bool else { return nil }
                let iconURL = patchHubResolvedURL(o["iconURL"] as? String, baseURL: patchHubBaseURL)
                return CatalogItem(
                    id: id,
                    name: o["name"] as? String ?? id,
                    img: iconURL,
                    url: packageURL,
                    file: file,
                    cat: category.rawValue,
                    game: o["game"] as? String ?? SelectedGame.ffNormal.rawValue,
                    // PatchHub publishes `password`; accept its storage name as
                    // a compatibility fallback so a VPS with the newer API
                    // cannot silently drop the automatic unlock credential.
                    password: (o["password"] as? String) ?? (o["packagePassword"] as? String),
                    extra: o["extra"] as? Bool,
                    rank: o["rank"] as? Int,
                    packageSize: packageSize,
                    packageSha256: packageSha256.lowercased(),
                    packageFormatVersion: packageFormatVersion,
                    isPasswordProtected: isPasswordProtected
                )
            }
            guard activeObjects.count == items.count else {
                return (nil, "O site listou patches, mas nenhum tem categoria, URL HTTPS e nome de arquivo compatíveis com o app.")
            }
            return (Catalog(items: items, enabledGames: Array(enabledGames).sorted(), enabledFeatures: Array(enabledFeatures).sorted(), maintenanceEnabled: maintenanceEnabled, maintenanceMessage: maintenanceMessage), nil)
        } catch {
            let nsError = error as NSError
            log("catalog request failed (domain=\(nsError.domain), code=\(nsError.code))")
            return (nil, "Não foi possível conectar ao PatchHub. Verifique a conexão e tente novamente.")
        }
    }

    private static func normalizedGame(_ raw: String) -> String {
        raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    private static func normalizedMaintenanceMessage(_ raw: String?) -> String {
        let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? "O app está temporariamente em manutenção. Tente novamente mais tarde." : trimmed
    }

    private static func normalizedEnabledGames(_ raw: [Any]?) -> Set<String> {
        guard let raw, !raw.isEmpty else { return Set(SelectedGame.allCases.map(\.rawValue)) }
        let values = Set(raw.compactMap { ($0 as? String).map(normalizedGame) }.filter { !$0.isEmpty })
        return values.isEmpty ? Set(SelectedGame.allCases.map(\.rawValue)) : values
    }

    private static func normalizedEnabledFeatures(_ raw: [Any]?) -> Set<String> {
        guard let raw, !raw.isEmpty else { return Set(PatchCatalog.Category.allCases.map(\.rawValue)) }
        let values = Set(raw.compactMap { PatchCatalog.Category(remoteFeature: $0 as? String)?.rawValue })
        return values.isEmpty ? Set(PatchCatalog.Category.allCases.map(\.rawValue)) : values
    }

    //     /// Download and validate one package from the public PatchHub feed.
    /// Download and validate a package from the authenticated PatchHub endpoint.
    @discardableResult
    static func downloadItem(_ item: CatalogItem, clientKey: String, deviceID: String) async -> PatchHubDownloadOutcome {
        guard let url = URL(string: item.url),
              url.scheme?.lowercased() == "https",
              url.host?.lowercased() == patchHubBaseURL.host?.lowercased() else {
            return .failure("O link do pacote não usa HTTPS no domínio autorizado do PatchHub.")
        }
        guard let expectedSize = item.packageSize,
              expectedSize > 0,
              expectedSize <= 25 * 1024 * 1024,
              let expectedHash = item.packageSha256?.lowercased(),
              expectedHash.range(of: "^[a-f0-9]{64}$", options: .regularExpression) != nil,
              let expectedFormat = item.packageFormatVersion,
              (1...3).contains(expectedFormat),
              let publishedProtection = item.isPasswordProtected else {
            return .failure("O catálogo não publicou metadados completos de integridade do pacote.")
        }
        guard let destDir = try? PatchProjectLibrary.packageRootURL() else {
            return .failure("Não foi possível abrir o cache protegido do app.")
        }
        let filename = item.localFilename
        let dest = destDir.appendingPathComponent(filename)
        var stage = "download request"
        do {
            let config = URLSessionConfiguration.ephemeral
            config.timeoutIntervalForRequest = 120
            config.timeoutIntervalForResource = 600
            let session = URLSession(
                configuration: config,
                delegate: HostBoundRedirectDelegate(allowedHost: patchHubBaseURL.host ?? "painel.proxysystem.org"),
                delegateQueue: nil
            )
            defer { session.invalidateAndCancel() }
            var request = URLRequest(url: url)
            request.setValue("application/octet-stream", forHTTPHeaderField: "Accept")
            request.setValue("Bearer \(clientKey)", forHTTPHeaderField: "Authorization")
            request.setValue(deviceID, forHTTPHeaderField: "X-PatchHub-Device-Id")
            let (tmp, response) = try await session.download(for: request)
            stage = "HTTP response validation"
            guard let http = response as? HTTPURLResponse else {
                return .failure("O PatchHub devolveu uma resposta HTTP inválida.")
            }
            guard http.url?.scheme?.lowercased() == "https",
                  http.url?.host?.lowercased() == patchHubBaseURL.host?.lowercased() else {
                return .failure("O download foi redirecionado para um domínio HTTPS não autorizado.")
            }
            guard (200..<300).contains(http.statusCode) else {
                return .failure("O servidor PatchHub respondeu HTTP \(http.statusCode).")
            }
            let data = try Data(contentsOf: tmp, options: .mappedIfSafe)
            stage = "package validation"
            if data.count != expectedSize {
                return .failure("O tamanho do pacote recebido não corresponde ao catálogo.")
            }
            let actualHash = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
            guard actualHash == expectedHash else {
                return .failure("A assinatura SHA-256 do pacote não corresponde ao catálogo.")
            }
            let summary = try PatchPackageCodec.inspect(data)
            guard summary.schemaVersion == expectedFormat else {
                return .failure("A versão do formato do pacote não corresponde ao catálogo.")
            }
            if publishedProtection != summary.isPasswordProtected {
                return .failure("O estado de proteção do pacote não corresponde ao catálogo.")
            }
            if summary.isPasswordProtected {
                guard let password = item.password?.trimmingCharacters(in: .whitespacesAndNewlines),
                      !password.isEmpty else {
                    return .failure("O PatchHub marcou este patch como protegido, mas não enviou uma senha válida.")
                }
                do {
                    let decoded = try PatchPackageCodec.decode(data, password: password)
                    try PatchKeyStore.store(decoded.contentKey, for: summary)
                } catch {
                    try? FileManager.default.removeItem(at: dest)
                    return .failure("A senha enviada pelo PatchHub não desbloqueou este patch. Verifique a senha publicada no site.")
                }
            }
            stage = "protected cache write"
            _ = try PatchProjectLibrary.save(
                data: data,
                projectName: filename,
                // Always use the catalog filename. Passing nil here makes the
                // generic importer append `.OGIOS`, so the catalog lookup can
                // never find the downloaded package on its first download.
                existingURL: dest
            )
            // Final read/inspect gate: never report success for a corrupt or empty package.
            stage = "cache verification"
            let published = try PatchProjectLibrary.readPackage(at: dest)
            let publishedSummary = try PatchPackageCodec.inspect(published)
            guard published.count == expectedSize,
                  SHA256.hash(data: published).map({ String(format: "%02x", $0) }).joined() == expectedHash,
                  publishedSummary.schemaVersion == expectedFormat,
                  publishedSummary.isPasswordProtected == publishedProtection else {
                throw PatchPackageError.invalidPasswordOrCorruptedPackage
            }
            return .success(dest)
        } catch {
            let nsError = error as NSError
            log("catalog download failed at \(stage) (domain=\(nsError.domain), code=\(nsError.code))")
            return .failure(downloadFailureMessage(error, stage: stage))
        }
    }

    // MARK: - Parsing (tolerant – fields are optional)
    private static func stringValue(_ value: Any?) -> String? {
        if let value = value as? String { return value }
        if let number = value as? NSNumber { return number.stringValue }
        return nil
    }

    private static func parseMobileLicenseResponse(_ data: Data) -> FilzaValidationResult {
        guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return FilzaValidationResult(valid: false, message: nil, detail: "Bad JSON",
                                         expiresAt: nil, expiration: nil, type: nil, lifetime: nil)
        }
        let result = obj["result"] as? [String: Any] ?? [:]
        let dataWrapper = result["data"] as? [String: Any] ?? [:]
        let payload = dataWrapper["json"] as? [String: Any] ?? obj
        let error = obj["error"] as? [String: Any] ?? [:]
        let errorJSON = error["json"] as? [String: Any] ?? [:]

        let status = stringValue(payload["status"])?.lowercased()
        let valid = (payload["success"] as? Bool) == true
            && (payload["active"] as? Bool) == true
            && status == "active"
        let serverMessage = stringValue(payload["message"])
            ?? stringValue(payload["reason"])
            ?? stringValue(errorJSON["message"])
        let message = valid ? serverMessage : (serverMessage ?? (status == "device_mismatch"
            ? "Esta chave já está vinculada a outro aparelho."
            : "Chave inválida ou expirada."))
        let expiresAt = stringValue(payload["expiresAt"] ?? payload["expires_at"])

        return FilzaValidationResult(valid: valid,
                                     message: message,
                                     detail: nil,
                                     expiresAt: expiresAt,
                                     expiration: nil,
                                     type: nil,
                                     lifetime: nil)
    }
}
