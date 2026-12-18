import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct OnDeviceInstallerView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var licenseManager: LicenseManager
    @State private var ipaURL: URL?
    @State private var p12URL: URL?
    @State private var provisionURL: URL?
    @State private var password = ""
    @State private var importing: ImportKind?
    @State private var isImporting = false
    @State private var isBusy = false
    @State private var status = "Baixe a IPA publicada pelo PatchHub para começar."
    @State private var errorMessage: String?
    @State private var showingError = false
    @State private var showingSuccess = false
    @State private var resultHash = ""
    private let service = OnDeviceSigningService()

    private enum ImportKind: Identifiable {
        case ipa, p12, provision
        var id: Self { self }
        var contentTypes: [UTType] {
            switch self {
            case .ipa: return [UTType(filenameExtension: "ipa") ?? .data]
            case .p12: return [UTType(filenameExtension: "p12") ?? .data]
            case .provision: return [UTType(filenameExtension: "mobileprovision") ?? .data]
            }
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
                    Text("A IPA e os arquivos do certificado ficam somente em uma área temporária. A senha nunca é registrada.")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.secondary)

                    actionRow(title: ipaURL == nil ? "Baixar IPA disponível" : "IPA baixada", detail: ipaURL?.lastPathComponent ?? "Toque para consultar o PatchHub", icon: "arrow.down.circle.fill", enabled: !isBusy) {
                        downloadLatest()
                    }
                    actionRow(title: "Selecionar certificado .p12", detail: p12URL?.lastPathComponent ?? "Obrigatório", icon: "key.fill", enabled: !isBusy) {
                        importing = .p12
                        isImporting = true
                    }
                    actionRow(title: "Selecionar .mobileprovision", detail: provisionURL?.lastPathComponent ?? "Obrigatório", icon: "doc.badge.gearshape.fill", enabled: !isBusy) {
                        importing = .provision
                        isImporting = true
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
        .fileImporter(isPresented: $isImporting, allowedContentTypes: importing?.contentTypes ?? [.data], allowsMultipleSelection: false) { result in
            switch result {
            case .success(let urls):
                guard let source = urls.first else { return }
                importFile(source, kind: importing ?? .ipa)
            case .failure(let error):
                status = "Seleção cancelada: \(error.localizedDescription)"
            }
            importing = nil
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
            case .p12: p12URL = destination
            case .provision: provisionURL = destination
            }
            status = "Arquivo selecionado: \(source.lastPathComponent)"
        } catch {
            status = "Não foi possível copiar o arquivo selecionado."
        }
    }

    private func downloadLatest() {
        isBusy = true
        status = "Consultando atualização no PatchHub…"
        Task {
            do {
                guard let offer = await AppUpdateChecker.check() else { throw OnDeviceSigningError.invalidIPA }
                let downloaded = try await service.downloadIPA(from: offer.url)
                await MainActor.run {
                    ipaURL = downloaded
                    isBusy = false
                    status = "IPA baixada: \(downloaded.lastPathComponent). Agora selecione os dois arquivos do certificado."
                }
            } catch {
                await MainActor.run { isBusy = false; present(error) }
            }
        }
    }

    private func signAndInstall() {
        guard let ipaURL, let p12URL, let provisionURL, let key = licenseManager.rememberedKey(), !key.isEmpty else { return }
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
