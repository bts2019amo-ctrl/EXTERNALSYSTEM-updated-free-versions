import Foundation

/// ExtendedVersionUnlock — camada de desbloqueio de versões estendidas.
///
/// Libera somente versões cobertas pelo caminho nativo e builds estendidos
/// explicitamente verificados. iOS 16 não tem offsets nativos; AirLift só pode
/// reconectar um pareamento existente, pois o setup inicial não está integrado.
enum ExtendedVersionUnlock {
    static let extendedIOS18Range = "18.0–18.7.10"
    static let extendedIOS26Range = "26.0–26.7.2"
    static let extendedIOS27Range = "27.0 builds verificados + 27.3 beta 1"

    /// Retorna true apenas se o backend nativo deve ser liberado.
    static func isUnlocked(major: Int, minor: Int, patch: Int, build: String) -> Bool {
        guard minor >= 0, patch >= 0 else { return false }

        // iOS 17: até 17.7.x, conforme offsets do exploit nativo.
        if major == 17 { return minor <= 7 }

        // iOS 18: até 18.7.10 (3105 tinha 18.7.1, estendido aqui).
        if major == 18 {
            return minor < 7 || (minor == 7 && patch <= 10)
        }

        // iOS 26: até 26.7.2; iOS 26.1+ usa worse_query.
        if major == 26 {
            return minor < 7 || (minor == 7 && patch <= 2)
        }

        // iOS 27: somente builds beta listados e o beta 1 exato de 27.3.
        if major == 27 {
            if minor == 0 && patch == 0 {
                return ExploitSupportPolicy.iOS27BetaNumber(for: build) != nil
            }
            return ExploitSupportPolicy.isIOS273Beta1(
                major: major, minor: minor, patch: patch, build: build
            )
        }

        return false
    }

    static func displaySummary() -> String {
        return "iOS 17.0–18.7.10 · 26.0–26.7.2 · 27.0 builds verificados · 27.3β1 exato (free path)"
    }
}
