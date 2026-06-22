import SwiftUI
import FirebaseFirestore

struct AlarmDelayStepper: View {
    @EnvironmentObject var firebaseManager: FirebaseManager
    
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Alarm Delay")
                .font(.headline)
                .foregroundColor(.secondary)
            Stepper(value: Binding(
                get: { firebaseManager.alarmDelaySeconds },
                set: { newValue in
                    firebaseManager.alarmDelaySeconds = newValue
                    let db = Firestore.firestore()
                    db.collection("settings").document("system").setData(["alarmDelaySeconds": newValue], merge: true)
                }
            ), in: 0...60, step: 5) {
                Text("\(firebaseManager.alarmDelaySeconds) seconds")
                    .font(.title3)
                    .fontWeight(.bold)
            }
            .padding(16)
            .background(Color(.secondarySystemBackground))
            .cornerRadius(16)
        }
    }
}
