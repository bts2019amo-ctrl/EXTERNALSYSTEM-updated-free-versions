import SwiftUI
import UIKit
import CryptoKit

enum AppTheme {
    // Superfícies neutras em grafite com acentos frios azul-acinzentados, sem vermelho.
    static let accent = Color(red: 0.36, green: 0.43, blue: 0.54)
    static let secondaryAccent = Color(red: 0.66, green: 0.68, blue: 0.72)
    static let cyberBlue = Color(red: 0.48, green: 0.56, blue: 0.68)
    static let rgbRed = Color(red: 0.59, green: 0.64, blue: 0.73)
    // Mantido pelo nome legado; estados positivos usam azul, sem verde na UI.
    static let rgbGreen = Color(red: 0.30, green: 0.64, blue: 1.00)
    static let pageBackground = Color(red: 0.008, green: 0.009, blue: 0.011)
    static let consoleBackground = Color(red: 0.020, green: 0.021, blue: 0.024)
    static let referenceCard = Color(red: 0.040, green: 0.041, blue: 0.045)
    static let controlSurface = Color(red: 0.068, green: 0.070, blue: 0.075)
    static let rgbGradient = LinearGradient(colors: [Color(red: 0.18, green: 0.19, blue: 0.21), Color(red: 0.085, green: 0.088, blue: 0.095)], startPoint: .leading, endPoint: .trailing)
    static let panelGradient = LinearGradient(colors: [referenceCard, consoleBackground], startPoint: .topLeading, endPoint: .bottomTrailing)
    static let signalEdge = LinearGradient(colors: [Color.white.opacity(0.16), Color.white.opacity(0.04), Color.white.opacity(0.12)], startPoint: .leading, endPoint: .trailing)
    static let pageInset: CGFloat = 16
    static let rowIconSize: CGFloat = 17
    static let rowIconFrame: CGFloat = 28
    static let fileRowIconSize: CGFloat = 17
    static let fileRowIconFrame: CGFloat = 30
    static let fileRowHeight: CGFloat = 60
    static let appIconSize: CGFloat = 32
    static let emptyIconSize: CGFloat = 30
    static let selectionIconSize: CGFloat = 18
}

struct AppRowIcon: View {
    let systemName: String
    var tint: Color = AppTheme.accent
    var symbolSize: CGFloat = AppTheme.rowIconSize
    var frameSize: CGFloat = AppTheme.rowIconFrame

    var body: some View {
        ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(tint.opacity(0.14))
            Image(systemName: systemName)
                .font(.system(size: symbolSize, weight: .medium))
                .foregroundStyle(tint)
        }
        .frame(width: frameSize, height: frameSize)
        .accessibilityHidden(true)
    }
}

struct AppSearchField: View {
    @Binding var text: String
    let prompt: String
    let clearLabel: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            TextField(prompt, text: $text)
                .font(.body)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)
            if !text.isEmpty {
                Button { text = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(clearLabel)
            }
        }
        .padding(.horizontal, 11)
        .frame(minHeight: 38)
        .background(AppTheme.controlSurface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .padding(.horizontal, AppTheme.pageInset)
        .padding(.vertical, 8)
        .background(AppTheme.pageBackground)
    }
}

struct AppLogo: View {
    var size: CGFloat = 44

    var body: some View {
        Group {
            if let icon = Bundle.main.path(forResource: "ProxySystem", ofType: "png")
                .flatMap(UIImage.init(contentsOfFile:)) {
                Image(uiImage: icon)
                    .resizable()
                    .scaledToFill()
            } else {
                Image(systemName: "slider.horizontal.3")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(AppTheme.accent)
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.22, style: .continuous))
        .accessibilityHidden(true)
    }
}

struct FilzaBrandMark: View {
    var size: CGFloat = 44

    var body: some View {
        Group {
            if let image = UIImage(named: "ProxySystem") {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                AppLogo(size: size)
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.22, style: .continuous))
        .accessibilityLabel("EXTERNALSYSTEM")
    }
}

struct GlassPanel<Content: View>: View {
    let title: String
    let icon: String
    let accentColor: Color
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                AppRowIcon(systemName: icon, tint: accentColor, symbolSize: 15, frameSize: 32)
                Text(title)
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Spacer()
            }
            content
        }
        .padding(16)
        .background(AppTheme.referenceCard, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Color.white.opacity(0.07), lineWidth: 1))
    }
}

struct SectionDivider: View {
    let label: String

    var body: some View {
        HStack(spacing: 12) {
            Rectangle().fill(AppTheme.accent.opacity(0.24)).frame(height: 1)
            Text(label)
                .font(.system(size: 9, weight: .bold, design: .rounded))
                .tracking(1.4)
                .foregroundStyle(.white.opacity(0.48))
            Rectangle().fill(AppTheme.accent.opacity(0.24)).frame(height: 1)
        }
        .padding(.horizontal, 8)
    }
}

struct StatusDot: View {
    let color: Color
    var size: CGFloat = 8

    var body: some View {
        Circle().fill(color).frame(width: size, height: size)
    }
}

struct PremiumCard<Content: View>: View {
    let title: String
    let icon: String
    let accentColor: Color
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            HStack(spacing: 10) {
                AppRowIcon(systemName: icon, tint: accentColor, symbolSize: 15, frameSize: 34)
                Text(title)
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .tracking(0.5)
                    .foregroundStyle(.white)
                Spacer(minLength: 0)
                RoundedRectangle(cornerRadius: 1).fill(accentColor).frame(width: 3, height: 18)
            }
            content
        }
        .padding(16)
        .background(AppTheme.panelGradient, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(AppTheme.signalEdge, lineWidth: 1))
        .overlay(alignment: .topLeading) {
            HStack(spacing: 4) {
                Capsule().fill(accentColor).frame(width: 24, height: 3)
                Capsule().fill(AppTheme.secondaryAccent.opacity(0.85)).frame(width: 10, height: 3)
            }
            .padding(.leading, 16)
        }
    }
}

struct HeroStatusRow: View {
    let icon: String
    let title: String
    let value: String
    let color: Color

    var body: some View {
        HStack(spacing: 11) {
            AppRowIcon(systemName: icon, tint: color, symbolSize: 13, frameSize: 30)
            Text(title)
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .foregroundStyle(.white.opacity(0.58))
            Spacer(minLength: 8)
            Text(value)
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .padding(.vertical, 4)
    }
}

struct PremiumLaunchButton: View {
    let title: String
    let subtitle: String
    let color: Color
    let assetName: String?
    let action: () -> Void

    init(title: String, subtitle: String, color: Color, assetName: String? = nil, action: @escaping () -> Void) {
        self.title = title
        self.subtitle = subtitle
        self.color = color
        self.assetName = assetName
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 9) {
                if let assetName {
                    ZStack(alignment: .bottomTrailing) {
                        Image(assetName)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 58, height: 58)
                            .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 15, style: .continuous).stroke(Color.white.opacity(0.16), lineWidth: 1))
                        Circle()
                            .fill(color)
                            .frame(width: 12, height: 12)
                            .overlay(Circle().stroke(AppTheme.pageBackground, lineWidth: 2))
                            .offset(x: 3, y: 3)
                    }
                    .accessibilityHidden(true)
                } else {
                    Image(systemName: "play.fill")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(color)
                        .frame(width: 58, height: 58)
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text(subtitle.uppercased())
                        .font(.system(size: 9, weight: .black, design: .monospaced))
                        .tracking(1.0)
                        .foregroundStyle(color)
                    Text(title)
                        .font(.system(size: 13, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Text("ABRIR")
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .tracking(0.7)
                        .foregroundStyle(.white.opacity(0.54))
                }
                Spacer(minLength: 0)
                Image(systemName: "arrow.up.right")
                    .font(.system(size: 10, weight: .black))
                    .foregroundStyle(.white)
                    .frame(width: 25, height: 25)
                    .background(color.opacity(0.78), in: Circle())
            }
            .frame(maxWidth: .infinity, minHeight: 82)
            .padding(.horizontal, 9)
            .padding(.vertical, 7)
            .background(AppTheme.panelGradient, in: RoundedRectangle(cornerRadius: 19, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 19, style: .continuous).stroke(color.opacity(0.62), lineWidth: 1))
            .overlay(alignment: .topLeading) { Capsule().fill(color).frame(width: 34, height: 3).padding(.leading, 14) }
        }
        .buttonStyle(.plain)
    }
}

struct TimerRing: View {
    let progress: Double
    let seconds: Double
    let color: Color

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle().stroke(color.opacity(0.16), lineWidth: 3).frame(width: 36, height: 36)
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(color, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .frame(width: 36, height: 36)
                    .rotationEffect(.degrees(-90))
                Text(String(format: "%.1f", seconds))
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundStyle(color)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text("PATCH ATIVO")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundStyle(color)
                Text("Auto-restore em \(Int(seconds))s")
                    .font(.system(size: 9, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.55))
            }
            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(AppTheme.controlSurface, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
    }
}

private struct CutCornerPlate: Shape {
    var cut: CGFloat = 7

    func path(in rect: CGRect) -> Path {
        let c = min(cut, min(rect.width, rect.height) / 3)
        return Path { path in
            path.move(to: CGPoint(x: rect.minX + c, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX - c, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + c))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - c))
            path.addLine(to: CGPoint(x: rect.maxX - c, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX + c, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY - c))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + c))
            path.closeSubpath()
        }
    }
}

private struct DraggablePatchSwitch: View {
    let name: String
    let isEnabled: Bool
    let isPending: Bool
    let isBusy: Bool
    let isOperationLocked: Bool
    let isAvailable: Bool
    let isDownloadable: Bool
    let isSpanish: Bool
    let color: Color
    let action: () -> Void
    @State private var dragOffset: CGFloat = 0

    private var displayedEnabled: Bool { isEnabled || isPending }
    private var isInteractive: Bool { !isBusy && !isOperationLocked && isAvailable }
    private var stateTint: Color {
        if isPending { return AppTheme.secondaryAccent }
        if displayedEnabled { return color }
        return isAvailable ? color.opacity(0.78) : Color.white.opacity(0.40)
    }
    private var accessibilityState: String {
        if isPending { return isSpanish ? "En espera" : "Aguardando" }
        return displayedEnabled
            ? (isSpanish ? "Activado" : "Ativado")
            : (isSpanish ? "Desactivado" : "Desativado")
    }
    private var gestureHint: String {
        displayedEnabled
            ? (isSpanish ? "Desliza a la izquierda para desactivar" : "Arraste para a esquerda para desativar")
            : (isSpanish ? "Desliza a la derecha para activar" : "Arraste para a direita para ativar")
    }

    var body: some View {
        GeometryReader { proxy in
            let travel = max(4, proxy.size.width - 28)
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(AppTheme.controlSurface)
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(stateTint.opacity(displayedEnabled ? 0.82 : 0.38), lineWidth: 1)
                HStack {
                    if displayedEnabled {
                        Text(isSpanish ? "SÍ" : "SIM")
                        Spacer(minLength: 0)
                    } else {
                        Spacer(minLength: 0)
                        Text("NO")
                    }
                }
                .font(.system(size: 7, weight: .black, design: .monospaced))
                .foregroundStyle(stateTint.opacity(0.82))
                .padding(.horizontal, 8)
                .allowsHitTesting(false)
                Circle()
                    .fill(stateTint)
                    .frame(width: 22, height: 22)
                    .overlay {
                        Image(systemName: displayedEnabled ? "checkmark" : "chevron.right")
                            .font(.system(size: 9, weight: .black))
                            .foregroundStyle(AppTheme.pageBackground)
                    }
                    .offset(x: min(travel, max(3, (displayedEnabled ? travel : 3) + dragOffset)))
                    .allowsHitTesting(false)
            }
            .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        guard isInteractive,
                              abs(value.translation.width) > 4,
                              abs(value.translation.width) > abs(value.translation.height) else { return }
                        dragOffset = min(travel, max(-travel, value.translation.width))
                    }
                    .onEnded { value in
                        let dx = value.translation.width
                        let dy = value.translation.height
                        withAnimation(.easeOut(duration: 0.10)) { dragOffset = 0 }
                        guard isInteractive else { return }
                        if abs(dx) < 10 && abs(dy) < 10 {
                            requestEnabled(!displayedEnabled)
                            return
                        }
                        guard isInteractive, abs(dx) >= 15, abs(dx) > abs(dy) * 1.2 else { return }
                        requestEnabled(dx > 0)
                }
            )
            .animation(.easeInOut(duration: 0.10), value: displayedEnabled)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(name)
            .accessibilityValue(accessibilityState)
            .accessibilityHint(gestureHint)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction(.default) { requestEnabled(!displayedEnabled) }
        }
        .frame(width: 74, height: 32)
        .opacity(isInteractive ? 1 : 0.58)
    }

    private func requestEnabled(_ requested: Bool) {
        guard isInteractive, requested != displayedEnabled else { return }
        action()
    }
}

struct PremiumPatchCard: View {
    let name: String
    let target: String
    let color: Color
    let isEnabled: Bool
    let isPending: Bool
    let isBusy: Bool
    let isOperationLocked: Bool
    let isAvailable: Bool
    let isDownloadable: Bool
	let isSpanish: Bool
	let previewURL: String?
	let metadata: String?
	let detailsAction: (() -> Void)?
	let action: () -> Void

    private var canStartAction: Bool { isAvailable || isDownloadable || isEnabled || isPending }
    private var displayName: String {
        name.split(separator: " ").map { part in
            let word = String(part)
            let keepUppercase: Set<String> = ["FF", "FFTH", "AP", "HS", "MAX", "FPS", "MVP"]
            if keepUppercase.contains(word.uppercased()) { return word.uppercased() }
            return word.prefix(1).uppercased() + String(word.dropFirst()).lowercased()
        }.joined(separator: " ")
    }
    private var displayTarget: String {
        switch target.uppercased() {
        case "FF NORMAL": return isSpanish ? "FREE FIRE · NORMAL" : "FREE FIRE · NORMAL"
        case "FF MAX": return "FREE FIRE · MAX"
        case "CACHE": return isSpanish ? "CACHÉ" : "CACHÊ"
        case "AVATAR": return "AVATAR"
        case "SKIN": return "SKIN"
        case "EXTERNAL": return "EXTERNAL"
        case "HOLOGRAM", "HOLOGRAMA": return "HOLOGRAMA"
        default: return target.uppercased()
        }
    }
    private var monogram: String {
        let letters = name.split(separator: " ").prefix(2).compactMap { $0.first }
        return letters.isEmpty ? "•" : String(letters).uppercased()
    }
    private var stateTint: Color {
        if isBusy { return AppTheme.secondaryAccent }
        if isPending { return AppTheme.secondaryAccent }
        if isEnabled { return color }
        if isDownloadable { return AppTheme.cyberBlue }
        return isAvailable ? color : Color.white.opacity(0.42)
    }
    private var stateLabel: String {
        if isBusy { return isSpanish ? "PROCESANDO" : "PROCESSANDO" }
        if isPending { return isSpanish ? "EN ESPERA" : "AGUARDANDO" }
        if isEnabled { return isSpanish ? "ACTIVO" : "ATIVO" }
        if isDownloadable { return "REMOTO" }
        if !isAvailable { return isSpanish ? "NO DISPONIBLE" : "INDISPONÍVEL" }
        return isSpanish ? "LISTO" : "PRONTO"
    }
    private var iconSize: CGFloat { previewURL == nil ? 38 : 40 }

	init(name: String, target: String, color: Color, isEnabled: Bool, isPending: Bool, isBusy: Bool, isOperationLocked: Bool = false, isAvailable: Bool = true, isDownloadable: Bool = false, previewURL: String? = nil, isSpanish: Bool = false, metadata: String? = nil, detailsAction: (() -> Void)? = nil, action: @escaping () -> Void) {
        self.name = name
        self.target = target
        self.color = color
        self.isEnabled = isEnabled
        self.isPending = isPending
        self.isBusy = isBusy
        self.isOperationLocked = isOperationLocked
        self.isAvailable = isAvailable
        self.isDownloadable = isDownloadable
		self.previewURL = previewURL
		self.isSpanish = isSpanish
		self.metadata = metadata
		self.detailsAction = detailsAction
		self.action = action
    }

    var body: some View {
        HStack(spacing: 9) {
            Button(action: action) {
                HStack(spacing: 9) {
                    ZStack {
                        CutCornerPlate(cut: 10).fill(stateTint.opacity(0.14))
                        if isBusy {
                            ProgressView().tint(stateTint)
                        } else if let previewURL, let url = URL(string: previewURL) {
                            CachedPatchIcon(url: url) {
                                fallbackIcon
                            }
                            .frame(width: iconSize, height: iconSize)
                            .clipShape(CutCornerPlate(cut: 10))
                        } else {
                            fallbackIcon
                        }
                        CutCornerPlate(cut: 10).stroke(stateTint.opacity(0.42), lineWidth: 1)
                    }
                    .frame(width: iconSize, height: iconSize)
                    .accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: 3) {
                        Text(displayTarget)
                            .font(.system(size: 7, weight: .black, design: .monospaced))
                            .tracking(0.55)
                            .foregroundStyle(color)
                            .lineLimit(1)
                        Text(displayName)
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                            .minimumScaleFactor(0.75)
	                        Text(isPending
                             ? (isSpanish ? "SELECCIÓN PREPARADA" : "SELEÇÃO PREPARADA")
                             : (isDownloadable && !isEnabled ? (isSpanish ? "PAQUETE REMOTO" : "PACOTE REMOTO") : (isSpanish ? "MÓDULO DE JUEGO" : "MÓDULO DE JOGO")))
                            .font(.system(size: 7, weight: .bold, design: .monospaced))
                            .tracking(0.2)
                            .foregroundStyle(.white.opacity(0.45))
                            .lineLimit(1)
						if let metadata, !metadata.isEmpty {
							Text(metadata)
								.font(.system(size: 8, weight: .medium, design: .monospaced))
								.foregroundStyle(.white.opacity(0.38))
								.lineLimit(1)
						}
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)
            .disabled(isBusy || isOperationLocked || !canStartAction)

            Spacer(minLength: 0)

			VStack(alignment: .trailing, spacing: 4) {
				if let detailsAction {
					Button(action: detailsAction) {
						Image(systemName: "info.circle")
							.font(.system(size: 13, weight: .semibold))
							.foregroundStyle(.white.opacity(0.62))
					}
					.buttonStyle(.plain)
					.accessibilityLabel("Ver detalhes de \(displayName)")
				}
				Text(stateLabel)
                    .font(.system(size: 7, weight: .black, design: .monospaced))
                    .tracking(0.25)
                    .foregroundStyle(stateTint)
                    .lineLimit(1)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .background(stateTint.opacity(0.12), in: Capsule())
                Text(isDownloadable && !isEnabled ? (isSpanish ? "DESCARGAR" : "BAIXAR") : ((isEnabled || isPending) ? "DESATIVAR" : "ATIVAR"))
                    .font(.system(size: 7, weight: .black, design: .monospaced))
                    .tracking(0.2)
                    .foregroundStyle(.white.opacity(0.58))
                    .lineLimit(1)
                DraggablePatchSwitch(
                    name: displayName,
                    isEnabled: isEnabled,
                    isPending: isPending,
                    isBusy: isBusy,
                    isOperationLocked: isOperationLocked,
                    isAvailable: canStartAction,
                    isDownloadable: isDownloadable && !isEnabled,
                    isSpanish: isSpanish,
                    color: color,
                    action: action
                )
            }
            .frame(width: 74)
        }
        .padding(10)
        .background(AppTheme.panelGradient, in: CutCornerPlate(cut: 18))
        .overlay(CutCornerPlate(cut: 18).stroke(stateTint.opacity(isEnabled || isPending ? 0.68 : 0.24), lineWidth: 1))
        .overlay(alignment: .leading) {
            CutCornerPlate(cut: 3).fill(stateTint).frame(width: 3, height: 34).padding(.leading, 0.5)
        }
        .opacity(isBusy ? 0.66 : (isOperationLocked || !canStartAction) ? 0.80 : 1)
    }

    private var fallbackIcon: some View {
        Group {
            if isEnabled {
                Image(systemName: "checkmark.seal.fill")
                    .font(.system(size: 19, weight: .bold))
            } else if isPending {
                Image(systemName: "clock.arrow.circlepath")
                    .font(.system(size: 19, weight: .bold))
            } else if isAvailable || isDownloadable {
                Text(monogram)
                    .font(.system(size: 14, weight: .black, design: .monospaced))
                    .tracking(0.4)
            } else {
                Image(systemName: "lock.fill")
                    .font(.system(size: 17, weight: .bold))
            }
        }
        .foregroundStyle(stateTint)
        .frame(width: iconSize, height: iconSize)
    }
}

private struct CachedPatchIcon<Placeholder: View>: View {
    let url: URL
    let placeholder: () -> Placeholder
    @StateObject private var loader = PatchIconLoader()

    var body: some View {
        Group {
            if let image = loader.image {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                placeholder()
            }
        }
        .task(id: url) {
            await loader.load(url: url)
        }
    }
}

@MainActor
final class PatchIconLoader: ObservableObject {
    @Published var image: UIImage?
    private static let memory: NSCache<NSURL, UIImage> = {
        let cache = NSCache<NSURL, UIImage>()
        cache.countLimit = 96
        cache.totalCostLimit = 16 * 1024 * 1024
        return cache
    }()
    private static var inFlight: [URL: Task<Data?, Never>] = [:]
    private var loadedURL: URL?

    func load(url: URL) async {
        guard loadedURL != url else { return }
        loadedURL = url
        image = await Self.loadImage(url: url, priority: .userInitiated)
    }

    static func prefetch(urls: [URL]) async {
        var seen = Set<URL>()
        let uniqueURLs = urls.filter { seen.insert($0).inserted }
        guard !uniqueURLs.isEmpty else { return }

        let batchSize = 4
        for start in stride(from: 0, to: uniqueURLs.count, by: batchSize) {
            let end = min(start + batchSize, uniqueURLs.count)
            let tasks = uniqueURLs[start..<end].map { url in
                Task(priority: .utility) {
                    _ = await loadImage(url: url, priority: .utility)
                }
            }
            for task in tasks { await task.value }
        }
    }

    private static func loadImage(url: URL, priority: TaskPriority) async -> UIImage? {
        if let cached = memory.object(forKey: url as NSURL) { return cached }

        let diskURL = Self.diskURL(for: url)
        let dataTask: Task<Data?, Never>
        if let existing = inFlight[url] {
            dataTask = existing
        } else {
            let task = Task.detached(priority: priority) {
                await readOrFetchData(for: url, diskURL: diskURL)
            }
            inFlight[url] = task
            dataTask = task
        }

        let data = await dataTask.value
        inFlight[url] = nil
        guard let data, let decoded = UIImage(data: data) else { return nil }
        memory.setObject(decoded, forKey: url as NSURL, cost: data.count)
        return decoded
    }

    private nonisolated static func readOrFetchData(for url: URL, diskURL: URL) async -> Data? {
        if let data = try? Data(contentsOf: diskURL),
           let thumbnail = thumbnailData(from: data) {
            if thumbnail != data { try? thumbnail.write(to: diskURL, options: .atomic) }
            return thumbnail
        }

        do {
            var request = URLRequest(url: url)
            request.cachePolicy = .useProtocolCachePolicy
            request.timeoutInterval = 12
            request.setValue("image/*", forHTTPHeaderField: "Accept")
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse,
                  (200..<300).contains(http.statusCode),
                  let thumbnail = thumbnailData(from: data) else { return nil }
            try? FileManager.default.createDirectory(
                at: diskURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            try? thumbnail.write(to: diskURL, options: .atomic)
            return thumbnail
        } catch {
            // The card keeps its immediate placeholder and a later refresh can retry.
            return nil
        }
    }

    private nonisolated static func thumbnailData(from data: Data) -> Data? {
        guard let source = UIImage(data: data),
              let thumbnail = source.preparingThumbnail(of: CGSize(width: 192, height: 192)) else {
            return nil
        }
        return thumbnail.pngData()
    }

    private static func diskURL(for url: URL) -> URL {
        let digest = SHA256.hash(data: Data(url.absoluteString.utf8))
            .map { String(format: "%02x", $0) }.joined()
        return FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("PatchHubIcons", isDirectory: true)
            .appendingPathComponent(digest)
    }
}

struct StatusMessageBar: View {
    let message: String
    let isSuccess: Bool
    let isBusy: Bool

    var body: some View {
        HStack(spacing: 10) {
            if isBusy {
                ProgressView().tint(AppTheme.accent).controlSize(.small)
            } else {
                Image(systemName: isSuccess ? "checkmark.circle.fill" : "info.circle.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(isSuccess ? AppTheme.rgbGreen : AppTheme.secondaryAccent)
            }
            Text(isBusy ? "PROCESSANDO…" : message)
                .font(.system(size: 12, weight: .regular))
                .foregroundStyle(.white.opacity(0.74))
                .lineLimit(2)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 2)
        .padding(.vertical, 9)
        .overlay(alignment: .top) {
            Rectangle().fill(Color.white.opacity(0.08)).frame(height: 0.5)
        }
    }
}

struct PatchDetailsView: View {
    let name: String
    let target: String
    let status: String
    let metadata: String
    let packageName: String
    let source: String
    let isProtected: Bool
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(target.uppercased())
                            .font(.system(size: 10, weight: .black, design: .monospaced))
                            .foregroundStyle(AppTheme.secondaryAccent)
                        Text(name)
                            .font(.system(size: 25, weight: .black, design: .rounded))
                            .foregroundStyle(.primary)
                        Text("Informações do pacote e estado da validação")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }

                    VStack(spacing: 0) {
                        PatchDetailRow(title: "Estado", value: status, icon: "circle.lefthalf.filled")
                        PatchDetailRow(title: "Metadados", value: metadata, icon: "tag.fill")
                        PatchDetailRow(title: "Pacote", value: packageName, icon: "doc.zipper")
                        PatchDetailRow(title: "Origem", value: source, icon: "network")
                        PatchDetailRow(title: "Proteção", value: isProtected ? "Autenticado e protegido" : "Validação pendente", icon: "checkmark.shield.fill")
                    }
                    .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
                .padding(20)
            }
            .navigationTitle("Detalhes")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Fechar") { dismiss() }
                }
            }
        }
    }
}

private struct PatchDetailRow: View {
    let title: String
    let value: String
    let icon: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .frame(width: 22)
                .foregroundStyle(AppTheme.accent)
            Text(title)
                .foregroundStyle(.secondary)
            Spacer(minLength: 8)
            Text(value)
                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                .multilineTextAlignment(.trailing)
                .lineLimit(3)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .overlay(alignment: .bottom) { Rectangle().fill(Color.primary.opacity(0.08)).frame(height: 0.5) }
    }
}
