import SwiftUI

struct ContentView: View {
    @EnvironmentObject var firebaseManager: FirebaseManager
    @EnvironmentObject var cameraManager: CameraManager
    @AppStorage("arm_delay_seconds") private var armDelay: Int = 0
    @State private var armingCountdown: Int? = nil
    @State private var armingTask: Task<Void, Never>? = nil
    
    @State private var showingHistory = false
    
    @Environment(\.openWindow) private var openWindow
    
    var body: some View {
        VStack(spacing: 16) {
            Text("Guardian Status")
                .font(.headline)
            
            HStack {
                Circle()
                    .fill(firebaseManager.isArmed ? Color.green : (armingCountdown != nil ? Color.yellow : Color.red))
                    .frame(width: 10, height: 10)
                
                if let countdown = armingCountdown {
                    Text("Arming in \(countdown)s...")
                        .fontWeight(.semibold)
                        .foregroundColor(.yellow)
                } else {
                    Text(firebaseManager.isArmed ? "Armed" : "Disarmed")
                        .fontWeight(.semibold)
                }
            }
            
            Toggle("Arm System", isOn: Binding(
                get: { firebaseManager.isArmed || armingCountdown != nil },
                set: { newValue in
                    if newValue {
                        if armDelay > 0 {
                            startCountdown()
                        } else {
                            firebaseManager.isArmed = true
                            cameraManager.setArmedState(true)
                        }
                    } else {
                        cancelCountdown()
                        firebaseManager.isArmed = false
                        cameraManager.setArmedState(false)
                    }
                }
            ))
            .toggleStyle(.switch)
            
            if #available(macOS 13.0, *) {
                Button("View Alert History") {
                    openWindow(id: "history")
                    NSApp.activate(ignoringOtherApps: true)
                }
            } else {
                Button("View Alert History") {
                    showingHistory = true
                    NSApp.activate(ignoringOtherApps: true)
                }
                .sheet(isPresented: $showingHistory) {
                    EventHistoryView()
                        .environmentObject(firebaseManager)
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) {
                                Button("Close") {
                                    showingHistory = false
                                }
                            }
                        }
                }
            }
            
            Divider()
            
            if #available(macOS 14.0, *) {
                SettingsLink {
                    Text("Settings...")
                }
                // When SettingsLink is clicked, the settings window opens. 
                // A menu bar app often needs to activate itself to bring that window forward.
                .simultaneousGesture(TapGesture().onEnded {
                    NSApp.activate(ignoringOtherApps: true)
                })
            } else {
                Button("Settings...") {
                    NSApp.activate(ignoringOtherApps: true)
                    NSApp.sendAction(Selector(("showPreferencesWindow:")), to: nil, from: nil)
                }
            }
            
            Button("Quit") {
                NSApplication.shared.terminate(nil)
            }
        }
        .padding()
        .frame(width: 250)
    }
    
    private func startCountdown() {
        armingTask?.cancel()
        armingCountdown = armDelay
        armingTask = Task {
            while let current = armingCountdown, current > 0 {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                if Task.isCancelled { return }
                armingCountdown = current - 1
            }
            if !Task.isCancelled {
                armingCountdown = nil
                firebaseManager.isArmed = true
                cameraManager.setArmedState(true)
            }
        }
    }
    
    private func cancelCountdown() {
        armingTask?.cancel()
        armingTask = nil
        armingCountdown = nil
    }
}
