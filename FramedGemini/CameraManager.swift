import AVFoundation
import UIKit
import Photos

final class CameraManager: NSObject, ObservableObject {
    let session = AVCaptureSession()
    private let photoOutput = AVCapturePhotoOutput()
    private let videoDataOutput = AVCaptureVideoDataOutput()
    private var videoInput: AVCaptureDeviceInput?

    @Published var previewLayer: AVCaptureVideoPreviewLayer?
    @Published var zoomFactor: CGFloat = 1.0
    @Published var flashOn: Bool = false
    @Published var isReady: Bool = false
    @Published var permissionDenied: Bool = false
    @Published var permissionGranted: Bool = false

    @Published var arrow: String = "PERFECT"
    @Published var tip: String = ""
    @Published var score: Double = 0
    @Published var isAnalyzing: Bool = false

    var onPhotoSaved: ((Bool) -> Void)?

    private let stateLock = NSLock()
    private var coachActive: Bool = false
    private var demoMode: Bool = false
    private var apiKey: String = ""
    private var lastFrameTime: Date = .distantPast
    private var coachBusy: Bool = false
    private let frameInterval: TimeInterval = 3.0

    private var isConfigured: Bool = false

    private let processingQueue = DispatchQueue(label: "com.framedgemini.processing")

    private var demoTimer: Timer?

    func configure() {
        guard !isConfigured else { return }
        isConfigured = true

        session.beginConfiguration()
        session.sessionPreset = .photo

        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back) else {
            session.commitConfiguration()
            return
        }

        do {
            let input = try AVCaptureDeviceInput(device: device)
            if session.canAddInput(input) {
                session.addInput(input)
                videoInput = input
            }
        } catch {
            print("Camera input error: \(error)")
        }

        if session.canAddOutput(photoOutput) {
            session.addOutput(photoOutput)
        }

        videoDataOutput.setSampleBufferDelegate(self, queue: processingQueue)
        videoDataOutput.alwaysDiscardsLateVideoFrames = true
        if session.canAddOutput(videoDataOutput) {
            session.addOutput(videoDataOutput)
        }

        session.commitConfiguration()

        DispatchQueue.global(qos: .userInitiated).async {
            self.session.startRunning()
            DispatchQueue.main.async { self.isReady = true }
        }
    }

    func requestAccessAndConfigure() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            permissionGranted = true
            configure()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { granted in
                DispatchQueue.main.async {
                    if granted {
                        self.permissionGranted = true
                        self.configure()
                    } else {
                        self.permissionDenied = true
                    }
                }
            }
        case .denied, .restricted:
            DispatchQueue.main.async { self.permissionDenied = true }
        @unknown default:
            DispatchQueue.main.async { self.permissionDenied = true }
        }
    }

    func startSession() {
        guard isConfigured else { return }
        if !session.isRunning {
            DispatchQueue.global(qos: .userInitiated).async {
                self.session.startRunning()
            }
        }
    }

    func stopSession() {
        if session.isRunning {
            session.stopRunning()
        }
    }

    func stop() {
        session.stopRunning()
    }

    func makePreviewLayer() -> AVCaptureVideoPreviewLayer {
        if let existing = previewLayer { return existing }
        let layer = AVCaptureVideoPreviewLayer(session: session)
        layer.videoGravity = .resizeAspectFill
        previewLayer = layer
        return layer
    }

    func setZoom(_ factor: CGFloat) {
        guard let device = videoInput?.device else { return }
        do {
            try device.lockForConfiguration()
            let clamped = min(max(factor, 1.0), device.activeFormat.videoMaxZoomFactor)
            device.videoZoomFactor = clamped
            device.unlockForConfiguration()
            DispatchQueue.main.async { self.zoomFactor = factor }
        } catch {
            print("Zoom error: \(error)")
        }
    }

    func capturePhoto() {
        let settings = AVCapturePhotoSettings()
        settings.flashMode = flashOn ? .on : .off
        photoOutput.capturePhoto(with: settings, delegate: self)
    }

    func setCoach(active: Bool, demo: Bool, apiKey: String) {
        stateLock.lock()
        coachActive = active
        demoMode = demo
        self.apiKey = apiKey
        stateLock.unlock()

        if active && demo {
            startDemoLoop()
        } else {
            stopDemoLoop()
        }
        if !active {
            DispatchQueue.main.async {
                self.isAnalyzing = false
            }
        }
    }

    func readCoachState() -> (active: Bool, demo: Bool, apiKey: String) {
        stateLock.lock()
        let s = (coachActive, demoMode, apiKey)
        stateLock.unlock()
        return s
    }

    private func startDemoLoop() {
        stopDemoLoop()
        demoTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            let arrows = ["LEFT", "RIGHT", "UP", "DOWN", "ZOOM_IN", "ZOOM_OUT", "PERFECT"]
            self.arrow = arrows.randomElement() ?? "PERFECT"
            self.tip = "זוז slightly left"
            self.score = 9.2
            self.fireHapticIfNeeded()
        }
    }

    private func stopDemoLoop() {
        demoTimer?.invalidate()
        demoTimer = nil
    }

    func fireHapticIfNeeded() {
        if score >= 8 {
            let gen = UINotificationFeedbackGenerator()
            gen.notificationOccurred(.success)
        }
    }

    private func handleCoachFrame(_ imageData: Data) {
        let state = readCoachState()
        guard state.active, !state.demo else { return }
        guard !state.apiKey.isEmpty else { return }

        stateLock.lock()
        let now = Date()
        guard now.timeIntervalSince(lastFrameTime) >= frameInterval else {
            stateLock.unlock()
            return
        }
        guard !coachBusy else {
            stateLock.unlock()
            return
        }
        lastFrameTime = now
        coachBusy = true
        stateLock.unlock()

        DispatchQueue.main.async { self.isAnalyzing = true }

        Task {
            do {
                let result = try await GeminiService.analyze(imageData: imageData, apiKey: state.apiKey)
                await MainActor.run {
                    self.arrow = result.arrow
                    self.tip = result.tip
                    self.score = result.score
                    self.isAnalyzing = false
                    self.fireHapticIfNeeded()
                }
            } catch {
                await MainActor.run { self.isAnalyzing = false }
            }
            self.clearCoachBusy()
        }
    }

    private func clearCoachBusy() {
        stateLock.lock()
        coachBusy = false
        stateLock.unlock()
    }
}

extension CameraManager: AVCapturePhotoCaptureDelegate {
    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        guard error == nil, let data = photo.fileDataRepresentation() else {
            DispatchQueue.main.async { self.onPhotoSaved?(false) }
            return
        }
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
            guard status == .authorized || status == .limited else {
                DispatchQueue.main.async { self.onPhotoSaved?(false) }
                return
            }
            PHPhotoLibrary.shared().performChanges({
                PHAssetCreationRequest.forAsset().addResource(with: .photo, data: data, options: nil)
            }) { success, _ in
                DispatchQueue.main.async { self.onPhotoSaved?(success) }
            }
        }
    }
}

extension CameraManager: AVCaptureVideoDataOutputSampleBufferDelegate {
    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        let state = readCoachState()
        guard state.active, !state.demo else { return }
        guard !state.apiKey.isEmpty else { return }
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }

        let ciImage = CIImage(cvPixelBuffer: pixelBuffer)
        let context = CIContext()
        guard let cgImage = context.createCGImage(ciImage, from: ciImage.extent) else { return }
        let uiImage = UIImage(cgImage: cgImage)
        guard let jpeg = uiImage.jpegData(compressionQuality: 0.4) else { return }

        handleCoachFrame(jpeg)
    }
}