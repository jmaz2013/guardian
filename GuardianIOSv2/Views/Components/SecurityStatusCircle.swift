import SwiftUI

struct SecurityStatusCircle: View {
    let isArmed: Bool
    let armingCountdown: Int?
    
    var body: some View {
        ZStack {
            Circle()
                .fill(isArmed ? Color.green : (armingCountdown != nil ? Color.orange : Color.red))
                .shadow(color: (isArmed ? Color.green : (armingCountdown != nil ? Color.orange : Color.red)).opacity(0.6), radius: 25, x: 0, y: 15)
            
            if let count = armingCountdown {
                Text("\(count)")
                    .font(.system(size: 100, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                    .minimumScaleFactor(0.5)
            } else {
                Text(isArmed ? "ARMED" : "DISARMED")
                    .font(.system(size: 40, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
            }
        }
    }
}
