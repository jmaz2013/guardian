import Foundation
import OSLog

class HueManager: ObservableObject {
    @Published var bridgeIP: String?
    @Published var username: String?
    @Published var isLinked: Bool = false
    @Published var availableLights: [Light] = []
    
    struct Light: Identifiable, Codable {
        let id: String
        let name: String
    }
    
    private var savedLightStates: [String: [String: Any]] = [:]
    
    init() {
        // Load saved config if any
        self.bridgeIP = UserDefaults.standard.string(forKey: "hue_bridgeIP")
        self.username = UserDefaults.standard.string(forKey: "hue_username")
        if self.username != nil {
            self.isLinked = true
            fetchLights()
        }
    }
    
    func discoverBridge() {
        guard let url = URL(string: "https://discovery.meethue.com/") else { return }
        
        Logger.hue.debug("Discovering Hue bridge...")
        URLSession.shared.dataTask(with: url) { data, response, error in
            guard let data = data, error == nil else {
                Logger.hue.error("Failed to discover Hue bridge: \(error?.localizedDescription ?? "Unknown error", privacy: .public)")
                return
            }
            
            do {
                if let json = try JSONSerialization.jsonObject(with: data, options: []) as? [[String: Any]],
                   let ip = json.first?["internalipaddress"] as? String {
                    DispatchQueue.main.async {
                        self.bridgeIP = ip
                        UserDefaults.standard.set(ip, forKey: "hue_bridgeIP")
                        Logger.hue.info("Found bridge at IP: \(ip, privacy: .public)")
                    }
                } else {
                    Logger.hue.warning("No bridge found in discovery response.")
                }
            } catch {
                Logger.hue.error("Error parsing discovery response: \(error.localizedDescription, privacy: .public)")
            }
        }.resume()
    }
    
    func linkBridge() {
        guard let ip = bridgeIP else { return }
        guard let url = URL(string: "http://\(ip)/api") else { return }
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let body: [String: String] = ["devicetype": "guardian_mac#user"]
        request.httpBody = try? JSONEncoder().encode(body)
        
        URLSession.shared.dataTask(with: request) { data, response, error in
            guard let data = data else {
                Logger.hue.error("Failed to link bridge: no data returned.")
                return
            }
            
            do {
                if let json = try JSONSerialization.jsonObject(with: data, options: []) as? [[String: Any]],
                   let success = json.first?["success"] as? [String: String],
                   let username = success["username"] {
                    DispatchQueue.main.async {
                        self.username = username
                        self.isLinked = true
                        UserDefaults.standard.set(username, forKey: "hue_username")
                        Logger.hue.notice("Successfully linked to bridge with user.")
                        self.fetchLights()
                    }
                } else if let json = try JSONSerialization.jsonObject(with: data, options: []) as? [[String: Any]],
                          let errorNode = json.first?["error"] as? [String: Any],
                          let description = errorNode["description"] as? String {
                    Logger.hue.warning("Error linking bridge: \(description, privacy: .public). Press the link button on the bridge.")
                }
            } catch {
                Logger.hue.error("Error parsing link response: \(error.localizedDescription, privacy: .public)")
            }
        }.resume()
    }
    
    func fetchLights() {
        guard let ip = bridgeIP, let username = username else { return }
        guard let url = URL(string: "http://\(ip)/api/\(username)/lights") else { return }
        
        Logger.hue.debug("Fetching lights...")
        URLSession.shared.dataTask(with: url) { data, response, error in
            guard let data = data else {
                Logger.hue.error("Failed to fetch lights: no data returned.")
                return
            }
            
            do {
                if let json = try JSONSerialization.jsonObject(with: data, options: []) as? [String: [String: Any]] {
                    var lights: [Light] = []
                    for (id, dict) in json {
                        if let name = dict["name"] as? String {
                            lights.append(Light(id: id, name: name))
                        }
                    }
                    DispatchQueue.main.async {
                        self.availableLights = lights.sorted(by: { $0.id < $1.id })
                        Logger.hue.info("Fetched \(self.availableLights.count) lights.")
                    }
                }
            } catch {
                Logger.hue.error("Error parsing lights: \(error.localizedDescription, privacy: .public)")
            }
        }.resume()
    }
    
    func triggerAlarm(lightIDs: [String]) {
        guard let ip = bridgeIP, let username = username else { return }
        
        Logger.hue.notice("Triggering alarm on \(lightIDs.count) lights.")
        for id in lightIDs {
            guard let url = URL(string: "http://\(ip)/api/\(username)/lights/\(id)/state") else { continue }
            var request = URLRequest(url: url)
            request.httpMethod = "PUT"
            
            // Set to red, max brightness, alert lselect (flashing)
            let body: [String: Any] = [
                "on": true,
                "bri": 254,
                "hue": 0, // Red
                "sat": 254,
                "alert": "lselect" // Flash for 15 seconds
            ]
            request.httpBody = try? JSONSerialization.data(withJSONObject: body, options: [])
            
            URLSession.shared.dataTask(with: request).resume()
        }
    }
    
    func captureCurrentLightStates(lightIDs: [String]) {
        guard let ip = bridgeIP, let username = username else { return }
        guard let url = URL(string: "http://\(ip)/api/\(username)/lights") else { return }
        
        URLSession.shared.dataTask(with: url) { [weak self] data, response, error in
            guard let data = data, let json = try? JSONSerialization.jsonObject(with: data, options: []) as? [String: [String: Any]] else { return }
            
            var states: [String: [String: Any]] = [:]
            for id in lightIDs {
                if let lightDict = json[id], let state = lightDict["state"] as? [String: Any] {
                    var savedState: [String: Any] = [:]
                    if let on = state["on"] { savedState["on"] = on }
                    if let bri = state["bri"] { savedState["bri"] = bri }
                    if let hue = state["hue"] { savedState["hue"] = hue }
                    if let sat = state["sat"] { savedState["sat"] = sat }
                    if let ct = state["ct"] { savedState["ct"] = ct }
                    if let xy = state["xy"] { savedState["xy"] = xy }
                    
                    states[id] = savedState
                }
            }
            
            DispatchQueue.main.async {
                self?.savedLightStates = states
                Logger.hue.info("Captured states for \(states.count) lights.")
            }
        }.resume()
    }
    
    func restoreLightStates(lightIDs: [String]) {
        guard let ip = bridgeIP, let username = username else { return }
        
        for id in lightIDs {
            guard let savedState = savedLightStates[id] else { continue }
            guard let url = URL(string: "http://\(ip)/api/\(username)/lights/\(id)/state") else { continue }
            
            var request = URLRequest(url: url)
            request.httpMethod = "PUT"
            
            var body = savedState
            body["alert"] = "none"
            
            request.httpBody = try? JSONSerialization.data(withJSONObject: body, options: [])
            URLSession.shared.dataTask(with: request).resume()
        }
        Logger.hue.notice("Restored alarm states for \(lightIDs.count) lights.")
    }
}
