import SwiftUI
import FirebaseFirestore

struct ControlPanelView: View {
    @EnvironmentObject var firebaseManager: FirebaseManager
    @State private var armingCountdown: Int?
    @State private var timer: Timer?
    
    var body: some View {
        VStack {
            // TOP SECTION
            Text("Guardian")
                .font(.largeTitle)
                .fontWeight(.black)
                .padding(.top, 20)
            
            Spacer()
            
            // MIDDLE SECTION
            SecurityStatusCircle(isArmed: firebaseManager.isArmed, armingCountdown: armingCountdown)
                .frame(width: 260, height: 260)
            
            Spacer()
            
            // BOTTOM SECTION
            VStack(spacing: 24) {
                Button(action: toggleArmed) {
                    Text(firebaseManager.isArmed || armingCountdown != nil ? "DISARM SYSTEM" : "ARM SYSTEM")
                        .font(.title2)
                        .fontWeight(.bold)
                        .padding(EdgeInsets(top: 18, leading: 20, bottom: 18, trailing: 20))
                        .background(firebaseManager.isArmed || armingCountdown != nil ? Color.red : Color.green)
                        .foregroundColor(.white)
                        .cornerRadius(20)
                        .shadow(radius: 8)
                }
                
                AlarmDelayStepper()
            }
            .padding(.horizontal, 30)
            .padding(.bottom, 30)
        }
    }
    
    private func toggleArmed() {
        if firebaseManager.isArmed || armingCountdown != nil {
            timer?.invalidate()
            timer = nil
            armingCountdown = nil
            
            let db = Firestore.firestore()
            db.collection("settings").document("system").setData(["isArmed": false], merge: true)
        } else {
            if firebaseManager.alarmDelaySeconds > 0 {
                armingCountdown = firebaseManager.alarmDelaySeconds
                timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { _ in
                    if let count = armingCountdown {
                        if count > 1 {
                            armingCountdown = count - 1
                        } else {
                            timer?.invalidate()
                            timer = nil
                            armingCountdown = nil
                            
                            let db = Firestore.firestore()
                            db.collection("settings").document("system").setData(["isArmed": true], merge: true)
                        }
                    }
                }
            } else {
                let db = Firestore.firestore()
                db.collection("settings").document("system").setData(["isArmed": true], merge: true)
            }
        }
    }
}
