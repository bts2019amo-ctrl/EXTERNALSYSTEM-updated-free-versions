import Foundation
import CryptoKit
import ZsignSwift

struct OnDeviceSigningResult: Sendable {
    let installURL: URL
    let sha256: String
}

enum OnDeviceSigningError: LocalizedError {
    case invalidIPA
    case invalidCertificate
    case signingFailed(String)
    case uploadFailed(String)
    case invalidServerResponse

    var errorDescription: String? {
        switch self {
        case .invalidIPA: return "A IPA baixada não tem uma estrutura Payload/*.app válida."
        case .invalidCertificate: return "Selecione um .p12, um .mobileprovision e confira a senha."
        case .signingFailed(let message): return "A assinatura falhou: \(message)"
        case .uploadFailed(let message): return "Não foi possível criar o link OTA: \(message)"
        case .invalidServerResponse: return "O PatchHub retornou uma resposta inválida."
        }
    }
}

/// Fluxo Feather-like, reduzido ao necessário: IPA -> extração -> Zsign -> IPA -> OTA.
/// Todos os artefatos intermediários vivem em um diretório temporário e são removidos ao sair.
final class OnDeviceSigningService {
    private let fileManager = FileManager.default
    private let maximumIPABytes: Int64 = 350 * 1024 * 1024

    func downloadIPA(from url: URL) async throws -> URL {
        guard url.scheme?.lowercased() == "https",
              let host = url.host?.lowercased(),
              host == "mediafire.com" || host.hasSuffix(".mediafire.com") else {
            throw OnDeviceSigningError.uploadFailed("A origem da IPA não é um endereço HTTPS permitido.")
        }
        let (temporaryURL, response) = try await URLSession.shared.download(from: url)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw OnDeviceSigningError.invalidIPA
        }
        let values = try temporaryURL.resourceValues(forKeys: [.fileSizeKey])
        guard let fileSize = values.fileSize, fileSize > 0, Int64(fileSize) <= maximumIPABytes else {
            throw OnDeviceSigningError.invalidIPA
        }
        let destination = temporaryRoot().appendingPathComponent("download.ipa")
        try fileManager.moveItem(at: temporaryURL, to: destination)
        return destination
    }

    func signAndCreateOTA(
        ipaURL: URL,
        p12URL: URL,
        provisionURL: URL,
        password: String,
        clientKey: String
    ) async throws -> OnDeviceSigningResult {
        guard fileManager.fileExists(atPath: ipaURL.path),
              p12URL.pathExtension.lowercased() == "p12",
              provisionURL.pathExtension.lowercased() == "mobileprovision" else {
            throw OnDeviceSigningError.invalidCertificate
        }
        let root = temporaryRoot()
        defer { try? fileManager.removeItem(at: root) }

        let workspace = root.appendingPathComponent("workspace", isDirectory: true)
        try fileManager.createDirectory(at: workspace, withIntermediateDirectories: true)
        let extraction = try ZIPArchiveExtractor.extract(archiveURL: ipaURL, into: workspace)
        let payload = extraction.destinationURL.appendingPathComponent("Payload", isDirectory: true)
        let appURL = try findApp(in: payload)

        let p12Copy = root.appendingPathComponent("certificate.p12")
        let provisionCopy = root.appendingPathComponent("profile.mobileprovision")
        try fileManager.copyItem(at: p12URL, to: p12Copy)
        try fileManager.copyItem(at: provisionURL, to: provisionCopy)

        let signed = try await sign(appURL: appURL, p12: p12Copy, provision: provisionCopy, password: password)
        let signedIPA = root.appendingPathComponent("signed.ipa")
        _ = try ZIPArchiveWriter.write(items: [payload], to: signedIPA)
        let bytes = try Data(contentsOf: signedIPA, options: [.mappedIfSafe])
        let hash = SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined()
        let metadata = try readAppMetadata(appURL)
        let upload = try await uploadToPatchHub(
            ipa: bytes,
            bundleIdentifier: metadata.identifier,
            bundleVersion: metadata.version,
            appName: metadata.name,
            clientKey: clientKey
        )
        _ = signed
        return OnDeviceSigningResult(installURL: upload, sha256: hash)
    }

    private func temporaryRoot() -> URL {
        let root = fileManager.temporaryDirectory.appendingPathComponent("patchhub-sign-\(UUID().uuidString)", isDirectory: true)
        try? fileManager.createDirectory(at: root, withIntermediateDirectories: true)
        return root
    }

    private func findApp(in payload: URL) throws -> URL {
        let entries = try fileManager.contentsOfDirectory(at: payload, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles])
        guard let app = entries.first(where: { $0.pathExtension == "app" }) else { throw OnDeviceSigningError.invalidIPA }
        return app
    }

    private struct AppMetadata { let identifier: String; let version: String; let name: String }
    private func readAppMetadata(_ app: URL) throws -> AppMetadata {
        let plistURL = app.appendingPathComponent("Info.plist")
        guard let plist = NSDictionary(contentsOf: plistURL),
              let identifier = plist["CFBundleIdentifier"] as? String,
              let version = plist["CFBundleShortVersionString"] as? String else { throw OnDeviceSigningError.invalidIPA }
        return AppMetadata(identifier: identifier, version: version, name: (plist["CFBundleDisplayName"] as? String) ?? (plist["CFBundleName"] as? String) ?? "Aplicativo")
    }

    private func sign(appURL: URL, p12: URL, provision: URL, password: String) async throws -> Bool {
        try await withCheckedThrowingContinuation { continuation in
            var finished = false
            let complete: (Bool, Error?) -> Void = { success, error in
                guard !finished else { return }
                finished = true
                if success { continuation.resume(returning: true) }
                else { continuation.resume(throwing: OnDeviceSigningError.signingFailed(error?.localizedDescription ?? "Zsign rejeitou os arquivos.")) }
            }
            let accepted = Zsign.sign(appPath: appURL.path, provisionPath: provision.path, p12Path: p12.path, p12Password: password, removeProvision: false, completion: complete)
            if !accepted && !finished {
                finished = true
                continuation.resume(throwing: OnDeviceSigningError.signingFailed("não foi possível iniciar o Zsign."))
            }
        }
    }

    private struct OTAResponse: Decodable {
        let installURL: String?
        let installUrl: String?
        let url: String?

        enum CodingKeys: String, CodingKey {
            case installURL, installUrl, url
        }
    }
    private func uploadToPatchHub(ipa: Data, bundleIdentifier: String, bundleVersion: String, appName: String, clientKey: String) async throws -> URL {
        let endpoint = FilzaLicense.patchHubBaseURL.appendingPathComponent("api/mobile/ota/upload")
        let body: [String: Any] = [
            "ipaBase64": ipa.base64EncodedString(),
            "bundleIdentifier": bundleIdentifier,
            "bundleVersion": bundleVersion,
            "appName": appName,
            "deviceId": FilzaLicense.deviceHWID()
        ]
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.timeoutInterval = 120
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(clientKey)", forHTTPHeaderField: "Authorization")
        request.setValue(FilzaLicense.deviceHWID(), forHTTPHeaderField: "X-PatchHub-Device-Id")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            let serverMessage = String(data: data, encoding: .utf8)?.prefix(240) ?? ""
            throw OnDeviceSigningError.uploadFailed("HTTP \(httpStatus(response)): \(serverMessage)")
        }
        guard let decoded = try? JSONDecoder().decode(OTAResponse.self, from: data),
              let rawURL = decoded.installURL ?? decoded.installUrl ?? decoded.url,
              let url = URL(string: rawURL), url.scheme?.lowercased() == "itms-services" else {
            let body = String(data: data, encoding: .utf8)?.prefix(240) ?? "(vazio)"
            throw OnDeviceSigningError.uploadFailed("resposta OTA inválida: \(body)")
        }
        return url
    }

    private func httpStatus(_ response: URLResponse) -> Int {
        (response as? HTTPURLResponse)?.statusCode ?? 0
    }
}
