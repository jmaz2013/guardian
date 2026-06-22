import SwiftUI
import FirebaseCore
import OSLog

class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        Logger.app.info("Application did finish launching.")
    }
}

@main
struct GuardianMacApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var delegate
    
    @StateObject private var cameraManager: CameraManager
    @StateObject private var firebaseManager: FirebaseManager
    @StateObject private var hueManager: HueManager
    @StateObject private var audioManager: AudioAlertManager
    private let coordinator: GuardianCoordinator
    
    init() {
        FirebaseApp.configure()
        Logger.firebase.info("Firebase configured.")
        
        let cam = CameraManager()
        let fb = FirebaseManager()
        let hue = HueManager()
        let audio = AudioAlertManager()
        
        _cameraManager = StateObject(wrappedValue: cam)
        _firebaseManager = StateObject(wrappedValue: fb)
        _hueManager = StateObject(wrappedValue: hue)
        _audioManager = StateObject(wrappedValue: audio)
        
        self.coordinator = GuardianCoordinator(
            cameraManager: cam,
            firebaseManager: fb,
            hueManager: hue,
            audioManager: audio
        )
    }
    
    var body: some Scene {
        MenuBarExtra("Guardian", systemImage: "shield") {
            ContentView()
                .environmentObject(cameraManager)
                .environmentObject(firebaseManager)
                .environmentObject(hueManager)
                .environmentObject(audioManager)
        }
        .menuBarExtraStyle(.window)
        
        Settings {
            SettingsView()
                .environmentObject(cameraManager)
                .environmentObject(firebaseManager)
                .environmentObject(hueManager)
                .environmentObject(audioManager)
        }
        
        WindowGroup("Alert History", id: "history") {
            EventHistoryView()
                .environmentObject(firebaseManager)
        }
    }
}
