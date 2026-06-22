import AVFoundation
import Vision
import OSLog

class CameraManager: NSObject, ObservableObject, AVCaptureVideoDataOutputSampleBufferDelegate, AVCaptureFileOutputRecordingDelegate {
    @Published var isIntruderDetected: Bool = false
    @Published var availableCameras: [AVCaptureDevice] = []
    @Published var selectedCamera: AVCaptureDevice? {
        didSet {
            if oldValue != selectedCamera {
                setupCaptureSession()
            }
        }
    }
    @Published var isPreviewActive: Bool = false {
        didSet {
            updateCameraState()
        }
    }
    
    let captureSession = AVCaptureSession()
    private let videoDataOutput = AVCaptureVideoDataOutput()
    private let movieFileOutput = AVCaptureMovieFileOutput()
    private var sequenceRequestHandler = VNSequenceRequestHandler()
    private var isArmed: Bool = false
    private var currentVideoURL: URL?
    private var discoverySession: AVCaptureDevice.DiscoverySession?
    private var devicesObservation: NSKeyValueObservation?
    private let sessionQueue = DispatchQueue(label: "com.guardian.sessionQueue")
    private var lastDetectionTime: Date?
    private var detectionTimer: Timer?
    
    override init() {
        super.init()
        AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
            if granted {
                DispatchQueue.main.async {
                    self?.discoverCameras()
                    self?.setupCaptureSession()
                }
            } else {
                Logger.camera.error("Camera access denied by user.")
            }
        }
    }
    
    func discoverCameras() {
        discoverySession = AVCaptureDevice.DiscoverySession(
            deviceTypes: [.builtInWideAngleCamera, .external, .continuityCamera],
            mediaType: .video,
            position: .unspecified
        )
        
        // Start KVO observing the devices array so it updates automatically
        devicesObservation = discoverySession?.observe(\.devices, options: [.initial, .new]) { [weak self] session, change in
            DispatchQueue.main.async {
                self?.availableCameras = session.devices
                if self?.selectedCamera == nil || !(self?.availableCameras.contains(where: { $0.uniqueID == self?.selectedCamera?.uniqueID }) ?? true) {
                    self?.selectedCamera = self?.availableCameras.first
                }
            }
        }
    }
    
    func setArmedState(_ armed: Bool) {
        self.isArmed = armed
        if !armed {
            isIntruderDetected = false
            detectionTimer?.invalidate()
            detectionTimer = nil
            stopRecording()
        }
        updateCameraState()
    }
    
    private func updateCameraState() {
        if isArmed || isPreviewActive {
            startCamera()
        } else {
            stopCamera()
        }
    }
    
    func startCamera() {
        sessionQueue.async {
            guard !self.captureSession.isRunning else { return }
            self.captureSession.startRunning()
            Logger.camera.info("Camera session started.")
        }
    }
    
    func stopCamera() {
        sessionQueue.async {
            guard self.captureSession.isRunning else { return }
            self.captureSession.stopRunning()
            Logger.camera.info("Camera session stopped.")
        }
    }
    
    private func setupCaptureSession() {
        guard let camera = selectedCamera else { return }
        
        sessionQueue.async { [weak self] in
            guard let self = self else { return }
            
            self.captureSession.beginConfiguration()
            defer { self.captureSession.commitConfiguration() }
            
            Logger.camera.info("Setting up capture session with camera: \(camera.localizedName, privacy: .public)")
            
            // Remove existing inputs
            for input in self.captureSession.inputs {
                self.captureSession.removeInput(input)
            }
            
            do {
                let input = try AVCaptureDeviceInput(device: camera)
                if self.captureSession.canAddInput(input) {
                    self.captureSession.addInput(input)
                } else {
                    Logger.camera.error("Could not add camera input to session.")
                }
            } catch {
                Logger.camera.error("Failed to setup camera input: \(error.localizedDescription, privacy: .public)")
            }
            
            if !self.captureSession.outputs.contains(self.videoDataOutput) {
                self.videoDataOutput.setSampleBufferDelegate(self, queue: DispatchQueue(label: "videoQueue"))
                if self.captureSession.canAddOutput(self.videoDataOutput) {
                    self.captureSession.addOutput(self.videoDataOutput)
                } else {
                    Logger.camera.error("Could not add video data output to session.")
                }
            }
            
            if !self.captureSession.outputs.contains(self.movieFileOutput) {
                if self.captureSession.canAddOutput(self.movieFileOutput) {
                    self.captureSession.addOutput(self.movieFileOutput)
                } else {
                    Logger.camera.error("Could not add movie file output to session.")
                }
            }
        }
    }
    
    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard isArmed, let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        
        let request = VNDetectHumanRectanglesRequest { [weak self] request, error in
            guard let results = request.results as? [VNHumanObservation], error == nil else { return }
            
            if !results.isEmpty {
                DispatchQueue.main.async {
                    self?.lastDetectionTime = Date()
                    NotificationCenter.default.post(name: NSNotification.Name("HumanDetectedContinuously"), object: nil)
                    
                    if self?.isIntruderDetected == false {
                        self?.isIntruderDetected = true
                        Logger.camera.notice("Intruder detected! Triggering alarm and recording.")
                        NotificationCenter.default.post(name: NSNotification.Name("IntruderDetected"), object: nil)
                        self?.startRecording()
                        self?.startDetectionTimer()
                    }
                }
            }
        }
        
        do {
            try sequenceRequestHandler.perform([request], on: pixelBuffer, orientation: .up)
        } catch {
            Logger.camera.error("Failed to perform Vision request: \(error.localizedDescription, privacy: .public)")
        }
    }
    
    private func startDetectionTimer() {
        detectionTimer?.invalidate()
        detectionTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            guard let self = self, let lastTime = self.lastDetectionTime else { return }
            if Date().timeIntervalSince(lastTime) > 5.0 {
                self.isIntruderDetected = false
                self.detectionTimer?.invalidate()
                self.detectionTimer = nil
                self.stopRecording()
                NotificationCenter.default.post(name: NSNotification.Name("IntruderCleared"), object: nil)
                Logger.camera.notice("Intruder cleared. Stopping recording and alarm.")
            }
        }
    }
    
    private func startRecording() {
        let tempDir = FileManager.default.temporaryDirectory
        let fileURL = tempDir.appendingPathComponent(UUID().uuidString).appendingPathExtension("mp4")
        self.currentVideoURL = fileURL
        
        Logger.camera.info("Starting video recording to \(fileURL.path, privacy: .public)")
        movieFileOutput.startRecording(to: fileURL, recordingDelegate: self)
    }
    
    private func stopRecording() {
        if movieFileOutput.isRecording {
            Logger.camera.info("Stopping video recording.")
            movieFileOutput.stopRecording()
        }
    }
    
    func fileOutput(_ output: AVCaptureFileOutput, didFinishRecordingTo outputFileURL: URL, from connections: [AVCaptureConnection], error: Error?) {
        if let error = error {
            Logger.camera.error("Video recording failed: \(error.localizedDescription, privacy: .public)")
        } else {
            Logger.camera.info("Video recorded successfully to \(outputFileURL.path, privacy: .public)")
            // Here we should pass the URL to FirebaseManager to upload
            NotificationCenter.default.post(name: NSNotification.Name("VideoRecorded"), object: outputFileURL)
        }
    }
}
