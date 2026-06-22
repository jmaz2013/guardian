import FirebaseFirestore
import FirebaseStorage
import OSLog
import UniformTypeIdentifiers

#if os(macOS)
import AppKit
#else
import UIKit
#endif

struct SecurityEvent: Identifiable {
    let id: String
    let timestamp: Date
    let status: String
    let videoURL: URL?
}

class FirebaseManager: ObservableObject {
    @Published var isArmed: Bool = false
    @Published var alarmDelaySeconds: Int = 0
    @Published var events: [SecurityEvent] = []
    
    private var db = Firestore.firestore()
    private var storage = Storage.storage()
    private var currentEventId: String?
    
    init() {
        listenForSystemState()
        fetchEvents()
    }
    
    private func listenForSystemState() {
        Logger.firebase.debug("Starting to listen for system state changes.")
        db.collection("settings").document("system").addSnapshotListener { documentSnapshot, error in
            guard let document = documentSnapshot else {
                Logger.firebase.error("Error fetching system document: \(error?.localizedDescription ?? "Unknown error", privacy: .public)")
                return
            }
            guard let data = document.data() else {
                Logger.firebase.info("System document was empty.")
                return
            }
            
            DispatchQueue.main.async {
                self.isArmed = data["isArmed"] as? Bool ?? false
                self.alarmDelaySeconds = data["alarmDelaySeconds"] as? Int ?? 0
                Logger.firebase.info("System state updated. isArmed: \(self.isArmed, privacy: .public), delay: \(self.alarmDelaySeconds, privacy: .public)")
            }
        }
    }
    
    func fetchEvents() {
        Logger.firebase.debug("Fetching security events...")
        db.collection("events")
            .order(by: "timestamp", descending: true)
            .limit(to: 50)
            .addSnapshotListener { [weak self] querySnapshot, error in
                if let error = error {
                    Logger.firebase.error("Error fetching events: \(error.localizedDescription, privacy: .public)")
                    return
                }
                
                guard let documents = querySnapshot?.documents else { return }
                
                let fetchedEvents = documents.compactMap { doc -> SecurityEvent? in
                    let data = doc.data()
                    guard let ts = data["timestamp"] as? TimeInterval,
                          let status = data["status"] as? String else { return nil }
                    
                    let date = Date(timeIntervalSince1970: ts)
                    var url: URL? = nil
                    if let urlString = data["videoURL"] as? String {
                        url = URL(string: urlString)
                    }
                    
                    return SecurityEvent(id: doc.documentID, timestamp: date, status: status, videoURL: url)
                }
                
                DispatchQueue.main.async {
                    self?.events = fetchedEvents
                }
            }
    }
    
    func reportIntrusion(videoURL: URL?) {
        let timestamp = Date().timeIntervalSince1970
        let eventId = currentEventId ?? UUID().uuidString
        currentEventId = eventId
        
        var eventData: [String: Any] = [
            "timestamp": timestamp,
            "status": "triggered"
        ]
        
        if let videoURL = videoURL {
            Logger.firebase.info("Uploading video from \(videoURL.path, privacy: .public) to Firebase Storage.")
            let storageRef = storage.reference().child("intrusions/\(eventId).mp4")
            storageRef.putFile(from: videoURL, metadata: nil) { metadata, error in
                if let error = error {
                    Logger.firebase.error("Error uploading video: \(error.localizedDescription, privacy: .public)")
                    return
                }
                storageRef.downloadURL { url, error in
                    if let downloadURL = url {
                        Logger.firebase.info("Video uploaded successfully. URL: \(downloadURL.absoluteString, privacy: .public)")
                        eventData["videoURL"] = downloadURL.absoluteString
                        self.db.collection("events").document(eventId).setData(eventData, merge: true) { error in
                            if let error = error {
                                Logger.firebase.error("Failed to log intrusion event: \(error.localizedDescription, privacy: .public)")
                            } else {
                                Logger.firebase.notice("Intrusion event logged successfully.")
                            }
                        }
                    }
                }
            }
            self.currentEventId = nil
        } else {
            Logger.firebase.warning("Reporting intrusion without video.")
            self.db.collection("events").document(eventId).setData(eventData, merge: true) { error in
                if let error = error {
                    Logger.firebase.error("Failed to log intrusion event: \(error.localizedDescription, privacy: .public)")
                } else {
                    Logger.firebase.notice("Intrusion event logged successfully.")
                }
            }
        }
    }
    
    func deleteEvent(_ event: SecurityEvent) {
        db.collection("events").document(event.id).delete { error in
            if let error = error {
                Logger.firebase.error("Failed to delete event document: \(error.localizedDescription, privacy: .public)")
            } else {
                Logger.firebase.notice("Event document deleted.")
            }
        }
        
        if event.videoURL != nil {
            let storageRef = storage.reference().child("intrusions/\(event.id).mp4")
            storageRef.delete { error in
                if let error = error {
                    Logger.firebase.error("Failed to delete video file: \(error.localizedDescription, privacy: .public)")
                } else {
                    Logger.firebase.notice("Video file deleted.")
                }
            }
        }
    }
    
    func clearAllEvents() {
        for event in events {
            deleteEvent(event)
        }
    }
    
    func exportVideo(url: URL) {
        #if os(macOS)
        DispatchQueue.main.async {
            let panel = NSSavePanel()
            panel.title = "Save Video"
            panel.nameFieldStringValue = "IntruderAlert.mp4"
            panel.allowedContentTypes = [.mpeg4Movie]
            
            if panel.runModal() == .OK, let saveURL = panel.url {
                Task {
                    do {
                        let (tempURL, _) = try await URLSession.shared.download(from: url)
                        if FileManager.default.fileExists(atPath: saveURL.path) {
                            try FileManager.default.removeItem(at: saveURL)
                        }
                        try FileManager.default.moveItem(at: tempURL, to: saveURL)
                        Logger.firebase.notice("Video saved successfully to \(saveURL.path)")
                    } catch {
                        Logger.firebase.error("Failed to download or save video: \(error.localizedDescription)")
                    }
                }
            }
        }
        #else
        Task {
            do {
                let (tempURL, _) = try await URLSession.shared.download(from: url)
                let documentsUrl = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
                let destinationUrl = documentsUrl.appendingPathComponent("IntruderAlert.mp4")
                if FileManager.default.fileExists(atPath: destinationUrl.path) {
                    try FileManager.default.removeItem(at: destinationUrl)
                }
                try FileManager.default.moveItem(at: tempURL, to: destinationUrl)
                
                DispatchQueue.main.async {
                    let activityVC = UIActivityViewController(activityItems: [destinationUrl], applicationActivities: nil)
                    if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
                       let window = windowScene.windows.first,
                       let rootVC = window.rootViewController {
                        
                        // For iPad popover presentation
                        if let popover = activityVC.popoverPresentationController {
                            popover.sourceView = rootVC.view
                            popover.sourceRect = CGRect(x: rootVC.view.bounds.midX, y: rootVC.view.bounds.midY, width: 0, height: 0)
                            popover.permittedArrowDirections = []
                        }
                        
                        rootVC.present(activityVC, animated: true)
                    }
                }
            } catch {
                Logger.firebase.error("Failed to download or save video: \(error.localizedDescription)")
            }
        }
        #endif
    }
}
