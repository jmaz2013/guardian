import OSLog
import Foundation

extension Logger {
    private static var subsystem = Bundle.main.bundleIdentifier ?? "com.guardian.mac"
    
    static let app = Logger(subsystem: subsystem, category: "App")
    static let ui = Logger(subsystem: subsystem, category: "UI")
    static let camera = Logger(subsystem: subsystem, category: "Camera")
    static let firebase = Logger(subsystem: subsystem, category: "Firebase")
    static let audio = Logger(subsystem: subsystem, category: "Audio")
    static let hue = Logger(subsystem: subsystem, category: "Hue")
}
