from pathlib import Path
import re
import wave

ROOT = Path(__file__).resolve().parents[1]
CONTENT = (ROOT / "ThreeOneOSFive/ContentView.swift").read_text()
DESIGN = (ROOT / "ThreeOneOSFive/views/DesignSystem.swift").read_text()
BACKGROUND = (ROOT / "ThreeOneOSFive/views/GameSelectionView.swift").read_text()
PROJECT = (ROOT / "ThreeOneOSFive.xcodeproj/project.pbxproj").read_text()
CATALOG = (ROOT / "ThreeOneOSFive/helpers/PatchCatalogStore.swift").read_text()

# Keep the constellation static, but make visible particles move on a continuous, user-requested loop.
assert "TimelineView" not in BACKGROUND
assert "drawConstellation(in: &context, size: size, phase: 0, motionScale: 0)" in BACKGROUND
assert "ForEach(0..<14, id: \\.self)" in BACKGROUND
assert "@State private var particlePhase = 0.0" in BACKGROUND
assert ".linear(duration: 14).repeatForever(autoreverses: false)" in BACKGROUND
assert "x: CGFloat(sin(orbit) * 28)" in BACKGROUND
assert "y: CGFloat(cos(orbit * 0.73) * 30)" in BACKGROUND
assert "accessibilityReduceMotion" not in BACKGROUND
assert "particlePhase = 1" in BACKGROUND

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

# No hard-coded saturated-red tab gradient remains in the feature palette.
assert "Color(red: 1.00, green: 0.02, blue: 0.04)" not in CONTENT
assert "Color(red: 0.55, green: 0.00, blue: 0.00)" not in CONTENT
assert re.search(r"static let rgbRed = Color\(red: 0\.59, green: 0\.64, blue: 0\.73\)", DESIGN)

print("UI smoothness, circular patch cards, infinite ruby-red border loop, prefetched icons, audio resources, and neutral palette checks passed.")
