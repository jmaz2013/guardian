import AVFoundation
import OSLog

class AudioAlertManager: NSObject, ObservableObject, AVSpeechSynthesizerDelegate, AVAudioPlayerDelegate, @unchecked Sendable {
    private let speechSynthesizer = AVSpeechSynthesizer()
    private var audioPlayer: AVAudioPlayer?
    private let audioQueue = DispatchQueue(label: "com.guardian.audioQueue", qos: .userInitiated)
    
    @Published var availableVoices: [AVSpeechSynthesisVoice] = []
    @Published var isPlaying: Bool = false
    
    override init() {
        super.init()
        speechSynthesizer.delegate = self
        fetchVoices()
    }
    
    private func fetchVoices() {
        // Fetch top 5 high quality english voices
        let voices = AVSpeechSynthesisVoice.speechVoices()
            .filter { $0.language.starts(with: "en-") && $0.quality == .enhanced }
        
        availableVoices = Array(voices.prefix(5))
        if availableVoices.isEmpty {
            Logger.audio.warning("No enhanced English voices found. Falling back to default.")
            if let defaultVoice = AVSpeechSynthesisVoice(language: "en-US") {
                availableVoices.append(defaultVoice)
            }
        } else {
            Logger.audio.debug("Fetched \(self.availableVoices.count) enhanced English voices.")
        }
    }
    
    func playTTS(text: String, voiceIdentifier: String?) {
        stopAlert()
        let utterance = AVSpeechUtterance(string: text)
        
        if let identifier = voiceIdentifier,
           let voice = AVSpeechSynthesisVoice(identifier: identifier) {
            utterance.voice = voice
        } else {
            utterance.voice = availableVoices.first
        }
        
        utterance.rate = 0.5
        utterance.pitchMultiplier = 1.0
        utterance.volume = 1.0
        
        Logger.audio.info("Playing TTS: '\(text, privacy: .public)' with voice: \(utterance.voice?.name ?? "Default", privacy: .public)")
        audioQueue.async { [weak self] in
            self?.speechSynthesizer.speak(utterance)
        }
    }
    
    func playAudioFile(url: URL) {
        stopAlert()
        audioQueue.async { [weak self] in
            do {
                Logger.audio.info("Playing audio file from \(url.path, privacy: .public)")
                self?.audioPlayer = try AVAudioPlayer(contentsOf: url)
                self?.audioPlayer?.delegate = self
                self?.audioPlayer?.play()
                DispatchQueue.main.async { self?.isPlaying = true }
            } catch {
                Logger.audio.error("Failed to play audio file: \(error.localizedDescription, privacy: .public)")
            }
        }
    }
    
    func stopAlert() {
        audioQueue.async { [weak self] in
            if self?.speechSynthesizer.isSpeaking == true {
                Logger.audio.debug("Stopping TTS.")
                self?.speechSynthesizer.stopSpeaking(at: .immediate)
            }
            if self?.audioPlayer?.isPlaying == true {
                Logger.audio.debug("Stopping audio file.")
                self?.audioPlayer?.stop()
            }
            DispatchQueue.main.async { self?.isPlaying = false }
        }
    }
    
    // MARK: - Delegates
    
    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didStart utterance: AVSpeechUtterance) {
        DispatchQueue.main.async { self.isPlaying = true }
    }
    
    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        DispatchQueue.main.async { self.isPlaying = false }
    }
    
    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        DispatchQueue.main.async { self.isPlaying = false }
    }
    
    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        DispatchQueue.main.async { self.isPlaying = false }
    }
}
