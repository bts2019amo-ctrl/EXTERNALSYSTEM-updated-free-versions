from pathlib import Path
import re
import wave

ROOT = Path(__file__).resolve().parents[1]
CONTENT = (ROOT / "ThreeOneOSFive/ContentView.swift").read_text()
DESIGN = (ROOT / "ThreeOneOSFive/views/DesignSystem.swift").read_text()
BACKGROUND = (ROOT / "ThreeOneOSFive/views/GameSelectionView.swift").read_text()
PROJECT = (ROOT / "ThreeOneOSFive.xcodeproj/project.pbxproj").read_text()
LOGIN = (ROOT / "ThreeOneOSFive/helpers/LicenseActivationView.swift").read_text()
CATALOG = (ROOT / "ThreeOneOSFive/helpers/PatchCatalogStore.swift").read_text()

# Keep the constellation static; a low-cost Canvas timeline explicitly redraws moving particles.
assert "TimelineView(.animation(minimumInterval: 1.0 / 24.0, paused: false))" in BACKGROUND
assert "drawConstellation(in: &context, size: size, phase: 0, motionScale: 0)" in BACKGROUND
assert "timeline.date.timeIntervalSinceReferenceDate" in BACKGROUND
assert "private static func drawMovingParticles" in BACKGROUND
assert "let period = 14.0" in BACKGROUND
assert "for index in 0..<18" in BACKGROUND
assert "@State private var particlePhase" not in BACKGROUND
assert "accessibilityReduceMotion" not in BACKGROUND

# The whole dark card toggles on tap and uses a circular selection indicator instead of a slider.
assert "private struct DraggablePatchSwitch" not in DESIGN
card = DESIGN.split("struct PremiumPatchCard: View {", 1)[1].split("private struct CachedPatchIcon", 1)[0]
assert "Button(action: action)" in card
assert "private var isInteractive: Bool { !isBusy && !isOperationLocked && canStartAction }" in card
assert "private var selectionIndicator: some View" in card
assert ".frame(width: 29, height: 29)" in card
assert "Image(systemName: \"checkmark\")" in card
assert ".accessibilityAction(.default)" in card
assert "Toque para desativar este patch" in card
assert "Toque para ativar este patch" in card
assert "RoundedRectangle(cornerRadius: 21, style: .continuous)" in card
assert "AngularGradient(" in card and "repeatForever(autoreverses: false)" in card
assert ".linear(duration: 4).repeatForever(autoreverses: false)" in card
assert "borderPhase = 1" in card
assert "startAngle: .degrees(-90 + borderPhase * 360)" in card
assert "Color(red: 0.44, green: 0.008, blue: 0.035).opacity(0.92)" in card
assert "Color(red: 1.0, green: 0.18, blue: 0.25)" in card
assert "rotatingGlow" in card and "rotatingBorder" in card
assert "accessibilityReduceMotion" not in card

# Category controls live in a compact left drawer; loading is an overlay and cannot shift the list.
assert "private var drawerHandle: some View" in CONTENT
assert "private var categoryDrawer: some View" in CONTENT
assert "Puxe para abrir as categorias" in CONTENT
assert "width: min(280, max(220, geometry.size.width - 64))" in CONTENT
assert "PATCH CONTROL CENTER" not in CONTENT and "ExternalSystemHeaderAvatar" not in CONTENT
assert 'Image(systemName: "gearshape.fill")' not in CONTENT
dashboard = CONTENT.split("private var dashboardPage: some View", 1)[1].split("private var manualRestorePrompt", 1)[0]
assert "if patchStore.isLoading" in dashboard
assert ".overlay(alignment: .topTrailing)" in dashboard
assert "Carregando patches" in dashboard
assert "if patchStore.isLoading {\n                        HStack" not in dashboard

# A running operation shows progress only on its own card; other cards stay stable and locked.
assert "let isOperationLocked: Bool" in DESIGN
assert ".disabled(!isInteractive)" in card
assert ".opacity(isBusy ? 0.72 : (isOperationLocked || !canStartAction) ? 0.76 : 1)" in card
assert "isBusy: onlineCatalog.activeID == remote.id" in CONTENT
assert "let busy = patchOperationBusy && activePatchID == item.uniqueID" in CONTENT
assert "let locked = (patchOperationBusy || onlineCatalog.activeID != nil) && !busy" in CONTENT

# Patch icons are warmed from cached and fresh catalogs, deduplicated, and resized off the UI thread.
assert "prefetchIcons(for: items)" in CATALOG
assert "prefetchIcons(for: incoming)" in CATALOG
assert "PatchIconLoader.prefetch(urls: urls)" in CATALOG
assert "static func prefetch(urls: [URL]) async" in DESIGN
assert '($0.img ?? "")' in CATALOG
assert 'request.cachePolicy = .useProtocolCachePolicy' in DESIGN
assert ".reloadIgnoringLocalCacheData" not in DESIGN
assert "preparingThumbnail(of: CGSize(width: 192, height: 192))" in DESIGN
assert "private static var inFlight: [URL: Task<Data?, Never>]" in DESIGN

# The old variable-rate speech synthesizer is replaced by cached WAV players in the app bundle.
assert "AVSpeechSynthesizer" not in CONTENT
assert "private static var activationPlayer: AVAudioPlayer?" in CONTENT
assert "private static var deactivationPlayer: AVAudioPlayer?" in CONTENT
assert 'forResource: resource, withExtension: "wav", subdirectory: "Audio"' in CONTENT
assert "PatchAudioFeedback.prepare()" in CONTENT
assert '"patch_activated"' in CONTENT and '"patch_deactivated"' in CONTENT

# Resource folder is part of the Xcode Copy Bundle Resources build phase.
assert "A0D100000000000000000001 /* Audio */" in PROJECT
assert "A0D200000000000000000001 /* Audio folder in Resources */" in PROJECT
assert "A0D200000000000000000001," in PROJECT

# The login uses only a looping ruby key icon (not a portrait/photo), and the game picker carries the same red accent.
assert "AnimatedRubyKeyIcon(size: 90)" in LOGIN
assert 'Image(systemName: "key.fill")' in LOGIN
assert ".linear(duration: 5).repeatForever(autoreverses: false)" in LOGIN
assert "private let accent = AppTheme.accent" in LOGIN
assert ".foregroundStyle(AppTheme.accent.opacity(0.9))" in BACKGROUND
assert "AppTheme.accent.opacity(0.78)" in BACKGROUND

# Keep bundled audio small and valid (mono, 24 kHz PCM, under five seconds per cue).
audio_dir = ROOT / "ThreeOneOSFive/Audio"
expected = {"patch_activated.wav", "patch_deactivated.wav"}
assert {path.name for path in audio_dir.iterdir()} == expected
for name in sorted(expected):
    with wave.open(str(audio_dir / name), "rb") as stream:
        duration = stream.getnframes() / stream.getframerate()
        assert stream.getnchannels() == 1, (name, stream.getnchannels())
        assert stream.getframerate() == 24000, (name, stream.getframerate())
        assert 0.5 <= duration <= 5.0, (name, duration)
        assert stream.getsampwidth() == 2, (name, stream.getsampwidth())

# The global accent palette is ruby red over near-black surfaces.
assert re.search(r"static let rgbRed = Color\(red: 0\.94, green: 0\.035, blue: 0\.12\)", DESIGN)
assert re.search(r"static let accent = Color\(red: 0\.72, green: 0\.025, blue: 0\.085\)", DESIGN)

print("UI smoothness, 24 FPS particle loop, side drawer, fixed loading overlay, circular cards, ruby border, animated ruby-key login icon and red-black palette checks passed.")
