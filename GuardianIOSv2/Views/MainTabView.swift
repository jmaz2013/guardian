import SwiftUI

struct MainTabView: View {
    @StateObject private var firebaseManager = FirebaseManager()
    
    var body: some View {
        TabView {
            ControlPanelView()
                .environmentObject(firebaseManager)
                .tabItem {
                    Label("Control", systemImage: "shield")
                }
            
            EventHistoryView()
                .environmentObject(firebaseManager)
                .tabItem {
                    Label("History", systemImage: "clock")
                }
        }
    }
}
