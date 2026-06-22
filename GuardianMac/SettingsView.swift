import SwiftUI
import AVFoundation

struct SettingsView: View {
    var body: some View {
        TabView {
            SystemSettingsView()
                .tabItem { Label("System", systemImage: "gearshape") }
                
            CameraSettingsView()
                .tabItem { Label("Camera", systemImage: "camera") }
            
            AlertSettingsView()
                .tabItem { Label("Alert", systemImage: "bell") }
            
            HueSettingsView()
                .tabItem { Label("Hue Lights", systemImage: "lightbulb") }
        }
        .padding()
        .frame(width: 600, height: 500)
    }
}

struct SystemSettingsView: View {
    @AppStorage("arm_delay_seconds") private var armDelay: Int = 0
    
    var body: some View {
        Form {
            Picker("Arm Delay", selection: $armDelay) {
                Text("None").tag(0)
                Text("15 Seconds").tag(15)
                Text("30 Seconds").tag(30)
                Text("60 Seconds").tag(60)
            }
            .pickerStyle(.menu)
            
            Text("The system will wait this amount of time before arming, giving you time to leave the area.")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding()
    }
}

struct CameraSettingsView: View {
    @EnvironmentObject var cameraManager: CameraManager
    
    var body: some View {
        VStack {
            Text("Camera Settings")
                .font(.title2)
            
            CameraPreviewView(session: cameraManager.captureSession)
                .aspectRatio(16/9, contentMode: .fit)
                .background(Color.black)
                .cornerRadius(8)
            
            // Camera selection dropdown
            HStack {
                Picker("Select Camera", selection: $cameraManager.selectedCamera) {
                    if cameraManager.availableCameras.isEmpty {
                        Text("No Cameras Found").tag(nil as AVCaptureDevice?)
                    } else {
                        ForEach(cameraManager.availableCameras, id: \.uniqueID) { camera in
                            Text(camera.localizedName).tag(camera as AVCaptureDevice?)
                        }
                    }
                }
                .pickerStyle(.menu)
                
                Button(action: {
                    cameraManager.discoverCameras()
                }) {
                    Image(systemName: "arrow.clockwise")
                }
                .help("Refresh camera list")
            }
            
            Spacer()
        }
        .padding()
        .onAppear {
            cameraManager.isPreviewActive = true
        }
        .onDisappear {
            cameraManager.isPreviewActive = false
        }
    }
}

class AudioRecorder: NSObject, ObservableObject, AVAudioRecorderDelegate {
    private var audioRecorder: AVAudioRecorder?
    @Published var isRecording = false
    
    func toggleRecording(completion: @escaping (URL?) -> Void) {
        if isRecording {
            audioRecorder?.stop()
            isRecording = false
            completion(audioRecorder?.url)
        } else {
            let tempDir = FileManager.default.temporaryDirectory
            let fileURL = tempDir.appendingPathComponent("recorded_alert.m4a")
            let settings: [String: Any] = [
                AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
                AVSampleRateKey: 12000,
                AVNumberOfChannelsKey: 1,
                AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue
            ]
            do {
                audioRecorder = try AVAudioRecorder(url: fileURL, settings: settings)
                audioRecorder?.delegate = self
                audioRecorder?.record()
                isRecording = true
            } catch {
                print("Failed to start recording: \(error.localizedDescription)")
            }
        }
    }
}

struct AlertSettingsView: View {
    @EnvironmentObject var audioManager: AudioAlertManager
    @AppStorage("alert_type") private var alertType: String = "TTS"
    @AppStorage("alert_tts_text") private var ttsText: String = "Intruder detected. Security has been notified."
    @AppStorage("alert_voice_identifier") private var voiceIdentifier: String = ""
    @AppStorage("alert_audio_file_path") private var customAudioPath: String = ""
    
    @StateObject private var recorder = AudioRecorder()
    
    var body: some View {
        Form {
            Picker("Alert Type", selection: $alertType) {
                Text("Text to Speech").tag("TTS")
                Text("Audio File").tag("Audio")
            }
            .pickerStyle(.segmented)
            
            if alertType == "TTS" {
                TextField("Message", text: $ttsText)
                Picker("Voice", selection: $voiceIdentifier) {
                    Text("Default").tag("")
                    ForEach(audioManager.availableVoices, id: \.identifier) { voice in
                        Text(voice.name).tag(voice.identifier)
                    }
                }
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    if !customAudioPath.isEmpty {
                        Text("Current Audio: \(URL(fileURLWithPath: customAudioPath).lastPathComponent)")
                            .foregroundColor(.secondary)
                    } else {
                        Text("No custom audio selected.")
                            .foregroundColor(.secondary)
                    }
                    
                    HStack {
                        Button("Upload Audio File") {
                            selectAudioFile()
                        }
                        
                        Button(recorder.isRecording ? "Stop Recording" : "Record Audio") {
                            recorder.toggleRecording { url in
                                if let url = url {
                                    saveAudioFile(tempURL: url)
                                }
                            }
                        }
                        .foregroundColor(recorder.isRecording ? .red : .primary)
                    }
                }
            }
            
            Button(audioManager.isPlaying ? "Stop Preview" : "Preview Alert") {
                if audioManager.isPlaying {
                    audioManager.stopAlert()
                } else {
                    if alertType == "TTS" {
                        let voice = voiceIdentifier.isEmpty ? nil : voiceIdentifier
                        audioManager.playTTS(text: ttsText, voiceIdentifier: voice)
                    } else {
                        if !customAudioPath.isEmpty {
                            audioManager.playAudioFile(url: URL(fileURLWithPath: customAudioPath))
                        }
                    }
                }
            }
            .padding(.top)
        }
        .padding()
    }
    
    private func selectAudioFile() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.allowedContentTypes = [.audio]
        
        if panel.runModal() == .OK, let url = panel.url {
            saveAudioFile(tempURL: url)
        }
    }
    
    private func saveAudioFile(tempURL: URL) {
        do {
            let fileManager = FileManager.default
            let appSupportURL = try fileManager.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
            let guardianDir = appSupportURL.appendingPathComponent("Guardian", isDirectory: true)
            
            if !fileManager.fileExists(atPath: guardianDir.path) {
                try fileManager.createDirectory(at: guardianDir, withIntermediateDirectories: true, attributes: nil)
            }
            
            let destinationURL = guardianDir.appendingPathComponent(tempURL.lastPathComponent)
            
            if fileManager.fileExists(atPath: destinationURL.path) {
                try fileManager.removeItem(at: destinationURL)
            }
            
            try fileManager.copyItem(at: tempURL, to: destinationURL)
            customAudioPath = destinationURL.path
        } catch {
            print("Failed to save audio file: \(error)")
        }
    }
}

struct HueSettingsView: View {
    @EnvironmentObject var hueManager: HueManager
    @AppStorage("hue_selected_lights") private var selectedLightsData: Data = Data()
    
    // Helper to get/set selected light IDs from AppStorage
    var selectedLights: Set<String> {
        get {
            if let decoded = try? JSONDecoder().decode(Set<String>.self, from: selectedLightsData) {
                return decoded
            }
            return []
        }
        nonmutating set {
            if let encoded = try? JSONEncoder().encode(newValue) {
                selectedLightsData = encoded
            }
        }
    }
    
    var body: some View {
        VStack(spacing: 20) {
            Text("Philips Hue Integration")
                .font(.title2)
            
            if hueManager.isLinked {
                Text("Status: Connected")
                    .foregroundColor(.green)
                    .fontWeight(.bold)
                
                Text("Select Lights for Alarm:")
                    .font(.headline)
                
                List(hueManager.availableLights) { light in
                    HStack {
                        Text(light.name)
                        Spacer()
                        if selectedLights.contains(light.id) {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundColor(.blue)
                        } else {
                            Image(systemName: "circle")
                                .foregroundColor(.gray)
                        }
                    }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        var current = selectedLights
                        if current.contains(light.id) {
                            current.remove(light.id)
                        } else {
                            current.insert(light.id)
                        }
                        selectedLights = current
                    }
                }
                .frame(maxHeight: 200)
                
                Button("Test Alarm") {
                    hueManager.triggerAlarm(lightIDs: Array(selectedLights))
                }
                .disabled(selectedLights.isEmpty)
                
            } else if hueManager.bridgeIP != nil {
                Text("Status: Bridge Found")
                    .foregroundColor(.orange)
                
                Text("Please press the physical link button on your Hue Bridge, then click 'Link Bridge' below.")
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
                
                Button("Link Bridge") {
                    hueManager.linkBridge()
                }
                .buttonStyle(.borderedProminent)
            } else {
                Text("Status: Not Connected")
                    .foregroundColor(.red)
                
                Button("Find Hue Bridge") {
                    hueManager.discoverBridge()
                }
            }
            
            Spacer()
        }
        .padding()
    }
}
