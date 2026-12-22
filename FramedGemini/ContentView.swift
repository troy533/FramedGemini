import SwiftUI
import UIKit
import AVFoundation

struct ContentView: View {
    @StateObject private var camera = CameraManager()
    @AppStorage("geminiApiKey") private var apiKey: String = ""
    @AppStorage("demoMode") private var demoMode: Bool = false
    @AppStorage("coachEnabled") private var coachEnabled: Bool = false

    @Environment(\.scenePhase) private var scenePhase
    @State private var showSettings = false
    @State private var photoSavedToast: String? = nil

    var body: some View {
        ZStack {
            if let layer = camera.previewLayer {
                PreviewView(layer: layer)
                    .ignoresSafeArea()
            } else {
                Color.black.ignoresSafeArea()
            }

            // Permission denied
            if camera.permissionDenied {
                VStack(spacing: 12) {
                    Image(systemName: "camera.fill")
                        .font(.system(size: 40))
                        .foregroundColor(.white)
                    Text("Camera access is required")
                        .foregroundColor(.white)
                    Text("Enable camera permission in Settings")
                        .font(.caption)
                        .foregroundColor(.white.opacity(0.7))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.black.opacity(0.8))
            }

            // Reticle
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.white.opacity(0.25), lineWidth: 1)
                .frame(width: 220, height: 220)
                .allowsHitTesting(false)

            // HUD
            VStack {
                HStack {
                    Spacer()
                    Button {
                        showSettings = true
                    } label: {
                        Image(systemName: "gearshape.fill")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundColor(.white)
                            .padding(10)
                            .background(.ultraThinMaterial)
                            .clipShape(Circle())
                            .overlay(Circle().stroke(Color.white.opacity(0.15), lineWidth: 1))
                    }
                    .padding(.trailing, 16)
                    .padding(.top, 12)
                }
                Spacer()

                // Arrow
                ArrowView(arrow: camera.arrow)
                    .frame(width: 60, height: 60)
                    .padding(.bottom, 8)

                // Tip pill
                if !camera.tip.isEmpty {
                    Text(camera.tip)
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                        .foregroundColor(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(.ultraThinMaterial)
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(Color.white.opacity(0.15), lineWidth: 1))
                        .environment(\.layoutDirection, .rightToLeft)
                        .padding(.bottom, 8)
                }

                // Score badge
                ScoreBadge(score: camera.score)
                    .padding(.bottom, 16)

                Spacer()

                // Bottom controls
                VStack(spacing: 12) {
                    HStack(spacing: 10) {
                        ZoomChip(label: "1x", active: camera.zoomFactor == 1) { camera.setZoom(1) }
                        ZoomChip(label: "2x", active: camera.zoomFactor == 2) { camera.setZoom(2) }
                        FlashChip(on: camera.flashOn) { camera.flashOn.toggle() }
                        CoachChip(on: coachEnabled) { coachEnabled.toggle() }
                    }
                    ShutterButton {
                        camera.capturePhoto()
                    }
                }
                .padding(.bottom, 30)
            }

            if let toast = photoSavedToast {
                Text(toast)
                    .font(.caption)
                    .padding(8)
                    .background(.ultraThinMaterial)
                    .clipShape(Capsule())
                    .padding(.top, 60)
                    .transition(.opacity)
            }
        }
        .onAppear {
            _ = camera.makePreviewLayer()
            camera.requestAccessAndConfigure()
            camera.onPhotoSaved = { success in
                photoSavedToast = success ? "Saved" : "Save failed"
                DispatchQueue.main.asyncAfter(deadline: .now() + 2) { photoSavedToast = nil }
            }
        }
        .onChange(of: scenePhase) { phase in
            if phase == .active {
                camera.startSession()
            } else {
                camera.stopSession()
            }
        }
        .onChange(of: coachEnabled) { _ in syncCoach() }
        .onChange(of: demoMode) { _ in syncCoach() }
        .onChange(of: apiKey) { _ in syncCoach() }
        .onAppear { syncCoach() }
        .sheet(isPresented: $showSettings) {
            SettingsView()
        }
    }

    private func syncCoach() {
        camera.setCoach(active: coachEnabled, demo: demoMode, apiKey: apiKey)
    }
}


struct ArrowView: View {
    let arrow: String
    @State private var scale: CGFloat = 1.0

    var body: some View {
        Image(systemName: iconName)
            .font(.system(size: 40, weight: .bold))
            .foregroundColor(color)
            .scaleEffect(scale)
            .onChange(of: arrow) { _ in
                withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) { scale = 1.2 }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) { scale = 1.0 }
                }
            }
    }

    var iconName: String {
        switch arrow {
        case "LEFT": return "arrow.left"
        case "RIGHT": return "arrow.right"
        case "UP": return "arrow.up"
        case "DOWN": return "arrow.down"
        case "ZOOM_IN": return "plus.magnifyingglass"
        case "ZOOM_OUT": return "minus.magnifyingglass"
        default: return "checkmark.circle.fill"
        }
    }

    var color: Color {
        arrow == "PERFECT" ? .green : .orange
    }
}

struct ScoreBadge: View {
    let score: Double
    var body: some View {
        Text(String(format: "%.1f", score))
            .font(.system(size: 22, weight: .bold, design: .rounded))
            .foregroundColor(score >= 8 ? .green : .white)
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
            .background(.ultraThinMaterial)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(score >= 8 ? Color.green.opacity(0.6) : Color.white.opacity(0.15), lineWidth: 1))
            .shadow(color: score >= 8 ? .green.opacity(0.4) : .clear, radius: 8)
    }
}

struct ZoomChip: View {
    let label: String
    let active: Bool
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(label)
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(active ? Color.white.opacity(0.25) : Color.black.opacity(0.35))
                .background(.ultraThinMaterial)
                .clipShape(Capsule())
                .overlay(Capsule().stroke(Color.white.opacity(0.15), lineWidth: 1))
        }
    }
}

struct FlashChip: View {
    let on: Bool
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: on ? "bolt.fill" : "bolt.slash")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(.ultraThinMaterial)
                .clipShape(Capsule())
                .overlay(Capsule().stroke(Color.white.opacity(0.15), lineWidth: 1))
        }
    }
}

struct CoachChip: View {
    let on: Bool
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: on ? "sparkles" : "sparkles")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(on ? .green : .white)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(.ultraThinMaterial)
                .clipShape(Capsule())
                .overlay(Capsule().stroke(Color.white.opacity(0.15), lineWidth: 1))
        }
    }
}

struct ShutterButton: View {
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Circle()
                .fill(Color.white)
                .frame(width: 70, height: 70)
                .overlay(Circle().stroke(Color.black.opacity(0.2), lineWidth: 4))
        }
    }
}