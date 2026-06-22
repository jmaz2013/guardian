import SwiftUI
import AVKit

struct EventHistoryView: View {
    @EnvironmentObject var firebaseManager: FirebaseManager
    
    var body: some View {
        VStack {
            HStack {
                Text("Alert History")
                    .font(.largeTitle)
                Spacer()
                if !firebaseManager.events.isEmpty {
                    Button(role: .destructive) {
                        firebaseManager.clearAllEvents()
                    } label: {
                        Text("Clear All")
                    }
                }
            }
            .padding()
            
            if firebaseManager.events.isEmpty {
                Text("No events recorded.")
                    .foregroundColor(.secondary)
                    .padding()
                Spacer()
            } else {
                List(firebaseManager.events) { event in
                    HStack(spacing: 16) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(event.timestamp, style: .date)
                                .font(.headline)
                            Text(event.timestamp, style: .time)
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                            Text("Status: \(event.status.capitalized)")
                                .font(.caption)
                                .padding(4)
                                .background(Color.red.opacity(0.2))
                                .foregroundColor(.red)
                                .cornerRadius(4)
                        }
                        
                        Spacer()
                        
                        if let url = event.videoURL {
                            VStack(spacing: 8) {
                                EventVideoPlayerView(url: url)
                                    .frame(width: 200, height: 112)
                                    .cornerRadius(8)
                                
                                HStack {
                                    Button {
                                        firebaseManager.exportVideo(url: url)
                                    } label: {
                                        Label("Save", systemImage: "square.and.arrow.down")
                                            .font(.caption)
                                    }
                                    
                                    Button(role: .destructive) {
                                        firebaseManager.deleteEvent(event)
                                    } label: {
                                        Label("Delete", systemImage: "trash")
                                            .font(.caption)
                                    }
                                }
                            }
                        } else {
                            VStack(spacing: 8) {
                                VStack {
                                    Image(systemName: "video.slash")
                                        .font(.largeTitle)
                                        .foregroundColor(.secondary)
                                    Text("No Video")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                                .frame(width: 200, height: 112)
                                .background(Color.gray.opacity(0.1))
                                .cornerRadius(8)
                                
                                Button(role: .destructive) {
                                    firebaseManager.deleteEvent(event)
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                        .font(.caption)
                                }
                            }
                        }
                    }
                    .padding(.vertical, 8)
                    .contextMenu {
                        Button(role: .destructive) {
                            firebaseManager.deleteEvent(event)
                        } label: {
                            Label("Delete Event", systemImage: "trash")
                        }
                    }
                }
            }
        }
        .frame(minWidth: 500, minHeight: 400)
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
