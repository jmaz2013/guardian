import SwiftUI
import AVKit

struct EventHistoryView: View {
    @EnvironmentObject var firebaseManager: FirebaseManager
    
    var body: some View {
        NavigationStack {
            VStack {
                if firebaseManager.events.isEmpty {
                    VStack(spacing: 16) {
                        Image(systemName: "checkmark.shield.fill")
                            .font(.system(size: 60))
                            .foregroundColor(.green)
                        Text("No events recorded.")
                            .foregroundColor(.secondary)
                            .font(.headline)
                    }
                    .padding()
                } else {
                    List(firebaseManager.events) { event in
                        EventRow(event: event)
                            .environmentObject(firebaseManager)
                            .swipeActions {
                                Button(role: .destructive) {
                                    firebaseManager.deleteEvent(event)
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                            }
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle("Alert History")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    if !firebaseManager.events.isEmpty {
                        Button(role: .destructive) {
                            firebaseManager.clearAllEvents()
                        } label: {
                            Text("Clear All")
                                .foregroundColor(.red)
                        }
                    }
                }
            }
        }
    }
}

struct EventRow: View {
    let event: SecurityEvent
    @EnvironmentObject var firebaseManager: FirebaseManager
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(event.timestamp, style: .date)
                        .font(.headline)
                    Text(event.timestamp, style: .time)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                Spacer()
                Text(event.status.capitalized)
                    .font(.caption)
                    .fontWeight(.bold)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.red.opacity(0.15))
                    .foregroundColor(.red)
                    .cornerRadius(6)
            }
            
            if let url = event.videoURL {
                VStack(spacing: 8) {
                    EventVideoPlayerView(url: url)
                        .frame(height: 220)
                        .cornerRadius(12)
                    
                    Button {
                        firebaseManager.exportVideo(url: url)
                    } label: {
                        Label("Save to Camera Roll", systemImage: "square.and.arrow.down")
                            .font(.subheadline)
                            .fontWeight(.semibold)
                            .padding(.vertical, 10)
                            .frame(maxWidth: .infinity)
                            .background(Color.blue.opacity(0.1))
                            .foregroundColor(.blue)
                            .cornerRadius(10)
                    }
                }
            } else {
                VStack(spacing: 8) {
                    Image(systemName: "video.slash")
                        .font(.largeTitle)
                        .foregroundColor(.secondary)
                    Text("No Video Available")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, minHeight: 120)
                .background(Color.gray.opacity(0.1))
                .cornerRadius(12)
            }
        }
        .padding(.vertical, 12)
    }
}

struct EventVideoPlayerView: View {
    let url: URL
    @State private var player: AVPlayer?
    
    var body: some View {
        VideoPlayer(player: player)
            .onAppear {
                if player == nil {
                    player = AVPlayer(url: url)
                }
            }
            .onDisappear {
                player?.pause()
            }
    }
}
