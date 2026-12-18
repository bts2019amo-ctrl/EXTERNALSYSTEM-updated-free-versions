import SwiftUI
import UIKit
import UniformTypeIdentifiers
import Security

struct OnDeviceInstallerView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var licenseManager: LicenseManager
    @State private var ipaURL: URL?
    @State private var p12URL: URL?
    @State private var provisionURL: URL?
    @State private var password = ""
    @State private var importing: ImportKind?
    @State private var showingDocumentPicker = false
    @State private var isBusy = false
    @State private var status = "Selecione a IPA no app Arquivos para começar."
    @State private var errorMessage: String?
    @State private var showingError = false
    @State private var showingSuccess = false
    @State private var resultHash = ""
    @State private var hasSavedCredentials = false
    private let service = OnDeviceSigningService()

    private enum ImportKind: Identifiable {
        case ipa, p12, provision
        var id: Self { self }
        var contentTypes: [UTType] {
            // O app Arquivos pode marcar extensões customizadas como não selecionáveis.
            // Aceitamos dados e validamos a extensão em importFile(_:kind:).
            return [.data, .item]
        }
    }

    var body: some View {
        ZStack {
            ParticleFieldBackground()
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    Text("ASSINATURA LOCAL")
                        .font(.system(size: 11, weight: .black, design: .monospaced))
                        .foregroundStyle(AppTheme.accent)
                    Text("Instalar IPA dentro do app")
                        .font(.system(size: 25, weight: .black, design: .rounded))
                    Text("A IPA fica temporária. O certificado e a senha são protegidos no Keychain deste aparelho.")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.secondary)

                    if hasSavedCredentials {
                        Label("Certificado salvo neste aparelho e pronto para reutilização", systemImage: "checkmark.shield.fill")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(AppTheme.rgbGreen)
                    }

                    actionRow(title: ipaURL == nil ? "Selecionar IPA disponível" : "IPA selecionada", detail: ipaURL?.lastPathComponent ?? "Escolha a IPA nos arquivos do iPhone", icon: "arrow.down.circle.fill", enabled: !isBusy) {
                        importing = .ipa
                        showingDocumentPicker = true
                    }
                    actionRow(title: "Selecionar certificado .p12", detail: p12URL?.lastPathComponent ?? "Obrigatório", icon: "key.fill", enabled: !isBusy) {
                        importing = .p12
                        showingDocumentPicker = true
                    }
                    actionRow(title: "Selecionar .mobileprovision", detail: provisionURL?.lastPathComponent ?? "Obrigatório", icon: "doc.badge.gearshape.fill", enabled: !isBusy) {
                        importing = .provision
                        showingDocumentPicker = true
                    }

                    SecureField("Senha do certificado (se houver)", text: $password)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .padding(14)
                        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 14))
                        .disabled(isBusy)

                    Button {
                        signAndInstall()
                    } label: {
                        HStack {
                            if isBusy { ProgressView().tint(.white) }
                            Text(isBusy ? "Processando…" : "Assinar e instalar")
                                .fontWeight(.black)
                            Spacer()
                            Image(systemName: "checkmark.shield.fill")
                        }
                        .foregroundStyle(.white)
                        .padding(16)
                        .background((canSign ? AppTheme.rgbGreen : Color.gray).gradient, in: RoundedRectangle(cornerRadius: 16))
                    }
                    .disabled(!canSign || isBusy)

                    Text(status)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(18)
            }
        }
        .navigationTitle("Instalação OTA")
        .navigationBarTitleDisplayMode(.inline)
        .task { restoreSavedCredentials() }
        .sheet(isPresented: $showingDocumentPicker) {
            DocumentPicker { result in
                showingDocumentPicker = false
                defer { importing = nil }
                switch result {
                case .success(let source):
                    status = "Arquivo recebido: \(source.lastPathComponent)"
                    importFile(source, kind: importing ?? .ipa)
                case .failure(let error): status = "Seleção cancelada: \(error.localizedDescription)"
                }
            }
        }
        .alert("Não foi possível concluir", isPresented: $showingError) {
            Button("OK", role: .cancel) { }
        } message: { Text(errorMessage ?? "Erro desconhecido") }
        .alert("Instalação iniciada", isPresented: $showingSuccess) {
            Button("OK", role: .cancel) { dismiss() }
        } message: { Text("O iOS abriu o instalador OTA. Hash SHA-256: \(resultHash)") }
    }

    private var canSign: Bool { ipaURL != nil && p12URL != nil && provisionURL != nil }

    private func actionRow(title: String, detail: String, icon: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon).foregroundStyle(AppTheme.secondaryAccent).frame(width: 25)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(.system(size: 14, weight: .bold))
                    Text(detail).font(.system(size: 11, weight: .medium)).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(.secondary)
            }
            .padding(14)
            .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }

    private func importFile(_ source: URL, kind: ImportKind) {
        let expectedExtension: String
        switch kind {
        case .ipa: expectedExtension = "ipa"
        case .p12: expectedExtension = "p12"
        case .provision: expectedExtension = "mobileprovision"
        }
        let selectedExtension = (source.lastPathComponent as NSString).pathExtension.lowercased()
        guard selectedExtension == expectedExtension else {
            status = "Selecione um arquivo .\(expectedExtension)."
            return
        }
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("patchhub-selected", isDirectory: true)
        try? FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let destination = root.appendingPathComponent("\(UUID().uuidString)-\(source.lastPathComponent)")
        let secured = source.startAccessingSecurityScopedResource()
        defer { if secured { source.stopAccessingSecurityScopedResource() } }
        do {
            try? FileManager.default.removeItem(at: destination)
            try FileManager.default.copyItem(at: source, to: destination)
            switch kind {
            case .ipa: ipaURL = destination
            case .p12:
                p12URL = destination
                saveKeychainItem(try? Data(contentsOf: destination), account: KeychainAccount.p12)
                hasSavedCredentials = provisionURL != nil
            case .provision:
                provisionURL = destination
                saveKeychainItem(try? Data(contentsOf: destination), account: KeychainAccount.provision)
                hasSavedCredentials = p12URL != nil
            }
            status = "Arquivo copiado para o app: \(source.lastPathComponent)"
        } catch {
            status = "Não foi possível copiar o arquivo selecionado."
        }
    }

    private func signAndInstall() {
        guard let ipaURL, let p12URL, let provisionURL, let key = licenseManager.rememberedKey(), !key.isEmpty else { return }
        saveKeychainItem(password.data(using: .utf8), account: KeychainAccount.password)
        isBusy = true
        status = "Extraindo, validando e assinando com Zsign…"
        Task {
            do {
                let result = try await service.signAndCreateOTA(ipaURL: ipaURL, p12URL: p12URL, provisionURL: provisionURL, password: password, clientKey: key)
                await MainActor.run {
                    isBusy = false
                    resultHash = result.sha256
                    status = "IPA assinada e link OTA temporário criado."
                    UIApplication.shared.open(result.installURL)
                    cleanupSelectedFiles()
                    showingSuccess = true
                }
            } catch {
                await MainActor.run {
                    isBusy = false
                    cleanupSelectedFiles()
                    present(error)
                }
            }
        }
    }

    private enum KeychainAccount {
        static let p12 = "certificate.p12"
        static let provision = "profile.mobileprovision"
        static let password = "certificate.password"
    }

    private let keychainService = "com.patchhub.external-system.signing"

    private func restoreSavedCredentials() {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("patchhub-selected", isDirectory: true)
        try? FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        if let data = readKeychainItem(account: KeychainAccount.p12) {
            let url = root.appendingPathComponent("saved-certificate.p12")
            try? data.write(to: url, options: [.atomic])
            p12URL = url
        }
        if let data = readKeychainItem(account: KeychainAccount.provision) {
            let url = root.appendingPathComponent("saved-profile.mobileprovision")
            try? data.write(to: url, options: [.atomic])
            provisionURL = url
        }
        if let data = readKeychainItem(account: KeychainAccount.password), let saved = String(data: data, encoding: .utf8) {
            password = saved
        }
        hasSavedCredentials = p12URL != nil && provisionURL != nil
    }

    private func saveKeychainItem(_ data: Data?, account: String) {
        guard let data else { return }
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
        var item = query
        item[kSecValueData as String] = data
        SecItemAdd(item as CFDictionary, nil)
    }

    private func readKeychainItem(account: String) -> Data? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess else { return nil }
        return result as? Data
    }

    private func cleanupSelectedFiles() {
        for url in [ipaURL, p12URL, provisionURL].compactMap({ $0 }) { try? FileManager.default.removeItem(at: url) }
        password.removeAll()
        ipaURL = nil; p12URL = nil; provisionURL = nil
    }

    private func present(_ error: Error) {
        errorMessage = error.localizedDescription
        status = errorMessage ?? "Falha"
        showingError = true
    }
}

private struct DocumentPicker: UIViewControllerRepresentable {
    let completion: (Result<URL, Error>) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(completion: completion) }

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.data], asCopy: true)
        picker.delegate = context.coordinator
        picker.allowsMultipleSelection = false
        return picker
    }

    func updateUIViewController(_ uiViewController: UIDocumentPickerViewController, context: Context) {}

    final class Coordinator: NSObject, UIDocumentPickerDelegate {
        let completion: (Result<URL, Error>) -> Void

        init(completion: @escaping (Result<URL, Error>) -> Void) { self.completion = completion }

        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            guard let url = urls.first else { return }
            completion(.success(url))
        }

        func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
            completion(.failure(CocoaError(.userCancelled)))
        }
    }
}
