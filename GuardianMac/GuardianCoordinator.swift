import Foundation
import Combine

class GuardianCoordinator: ObservableObject {
    private var cameraManager: CameraManager
    private var firebaseManager: FirebaseManager
    private var hueManager: HueManager
    private var audioManager: AudioAlertManager
    private var cancellables = Set<AnyCancellable>()
    
    init(cameraManager: CameraManager, firebaseManager: FirebaseManager, hueManager: HueManager, audioManager: AudioAlertManager) {
        self.cameraManager = cameraManager
        self.firebaseManager = firebaseManager
        self.hueManager = hueManager
        self.audioManager = audioManager
        
        setupObservers()
    }
    
    private func setupObservers() {
        firebaseManager.$isArmed
            .dropFirst()
            .receive(on: RunLoop.main)
            .sink { [weak self] armed in
                if armed {
                    self?.captureHueState()
                    self?.cameraManager.setArmedState(true)
                } else {
                    self?.restoreHueState()
                    self?.audioManager.stopAlert()
                    self?.cameraManager.setArmedState(false)
                }
            }
            .store(in: &cancellables)
            
        NotificationCenter.default.publisher(for: NSNotification.Name("HumanDetectedContinuously"))
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.handleContinuousDetection()
            }
            .store(in: &cancellables)
            
        NotificationCenter.default.publisher(for: NSNotification.Name("IntruderCleared"))
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.handleIntruderCleared()
            }
            .store(in: &cancellables)
            
        NotificationCenter.default.publisher(for: NSNotification.Name("IntruderDetected"))
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.handleIntruderDetected()
            }
            .store(in: &cancellables)
        
        NotificationCenter.default.publisher(for: NSNotification.Name("VideoRecorded"))
            .receive(on: RunLoop.main)
            .sink { [weak self] notification in
                if let videoURL = notification.object as? URL {
                    self?.handleVideoRecorded(url: videoURL)
                }
            }
            .store(in: &cancellables)
    }
    
    private func captureHueState() {
        let defaults = UserDefaults.standard
        if let selectedLightsData = defaults.data(forKey: "hue_selected_lights"),
           let selectedLights = try? JSONDecoder().decode(Set<String>.self, from: selectedLightsData) {
            hueManager.captureCurrentLightStates(lightIDs: Array(selectedLights))
        }
    }
    
    private func restoreHueState() {
        let defaults = UserDefaults.standard
        if let selectedLightsData = defaults.data(forKey: "hue_selected_lights"),
           let selectedLights = try? JSONDecoder().decode(Set<String>.self, from: selectedLightsData) {
            hueManager.restoreLightStates(lightIDs: Array(selectedLights))
        }
    }
    
    private func playAlertIfNeeded() {
        if audioManager.isPlaying { return }
        
        let defaults = UserDefaults.standard
        let alertType = defaults.string(forKey: "alert_type") ?? "TTS"
        
        if alertType == "TTS" {
            let message = defaults.string(forKey: "alert_tts_text") ?? "Intruder detected. Security has been notified."
            let voiceId = defaults.string(forKey: "alert_voice_identifier")
            audioManager.playTTS(text: message, voiceIdentifier: voiceId?.isEmpty == true ? nil : voiceId)
        } else {
            let audioPath = defaults.string(forKey: "alert_audio_file_path") ?? ""
            if !audioPath.isEmpty {
                audioManager.playAudioFile(url: URL(fileURLWithPath: audioPath))
            }
        }
    }
    
    private func handleContinuousDetection() {
        playAlertIfNeeded()
    }
    
    private func handleIntruderCleared() {
        audioManager.stopAlert()
        restoreHueState()
    }
    
    private func handleIntruderDetected() {
        playAlertIfNeeded()
        
        // 2. Trigger Hue Alarm
        let defaults = UserDefaults.standard
        if let selectedLightsData = defaults.data(forKey: "hue_selected_lights"),
           let selectedLights = try? JSONDecoder().decode(Set<String>.self, from: selectedLightsData) {
            hueManager.triggerAlarm(lightIDs: Array(selectedLights))
        }
        
        // 3. Report initial intrusion event to Firebase
        firebaseManager.reportIntrusion(videoURL: nil)
    }
    
    private func handleVideoRecorded(url: URL) {
        // Update Firebase with the recorded video
        firebaseManager.reportIntrusion(videoURL: url)
    }
}
