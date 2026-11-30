import AVFoundation
import UIKit

enum BellType: String, CaseIterable {
    case regular = "Regular Bell"
    case cow = "Cow Bell"
    case dingDong = "Ding Dong"
    
    var soundFileName: String {
        switch self {
        case .regular: return "bike_bell"
        case .cow: return "cowbell"
        case .dingDong: return "ding_dong"
        }
    }
    
    var fileExtension: String {
        return "m4a"
    }
}

enum SoundManagerError: Error, LocalizedError {
    case audioSessionSetupFailed
    case soundFileNotFound
    case playerCreationFailed
    case playbackFailed
    
    var errorDescription: String? {
        switch self {
        case .audioSessionSetupFailed:
            return "Failed to set up audio session"
        case .soundFileNotFound:
            return "Sound file not found"
        case .playerCreationFailed:
            return "Failed to create audio player"
        case .playbackFailed:
            return "Failed to play sound"
        }
    }
}

class SoundManager: NSObject, ObservableObject, AVAudioPlayerDelegate {
    static let shared = SoundManager()
    private let audioQueue = DispatchQueue(label: "BikeBell.AudioQueue", qos: .userInitiated)
    private var soundURLs: [BellType: URL] = [:]
    private var activePlayers: [AVAudioPlayer] = []
    private var completionHandler: (() -> Void)?
    private var isAudioSessionActive = false
    @Published var errorMessage: String?
    
    override init() {
        super.init()
        setupSoundURLs()
        NotificationCenter.default.addObserver(
            forName: UIApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.isAudioSessionActive = false
        }
        NotificationCenter.default.addObserver(
            forName: UIApplication.didEnterBackgroundNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.stopPlayback()
        }
        NotificationCenter.default.addObserver(
            forName: UIApplication.willResignActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.stopPlayback()
        }
    }
    
    
    private func setupSoundURLs() {
        for bellType in BellType.allCases {
            if let url = Bundle.main.url(forResource: bellType.soundFileName, withExtension: bellType.fileExtension) {
                soundURLs[bellType] = url
            } else {
                errorMessage = "Could not find sound file for \(bellType.rawValue)"
            }
        }
    }
    
    func playBell(intensity: Double) throws {
        audioQueue.async {
            self.playBellOnAudioQueue(intensity: intensity)
        }
    }
    
    func playFiniteBurst(duration: TimeInterval, intensity: Double) {
        audioQueue.async {
            self.isAudioSessionActive = false
            let ringInterval: TimeInterval = 0.2
            let rings = max(1, Int(duration / ringInterval))
            for index in 0..<rings {
                self.audioQueue.asyncAfter(deadline: .now() + (Double(index) * ringInterval)) {
                    self.playBellOnAudioQueue(intensity: intensity)
                }
            }
        }
    }
    
    nonisolated func stopPlayback() {
        DispatchQueue.main.async {
            self.activePlayers.forEach { $0.stop() }
            self.activePlayers.removeAll()
            self.isAudioSessionActive = false
            self.audioQueue.async {
                do {
                    try AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
                } catch {
                    print("BikeBell audio session deactivation failed: \(error.localizedDescription)")
                }
            }
        }
    }
    
    private func playBellOnAudioQueue(intensity: Double) {
        let selectedBellType = BellSettingsStore.shared.currentBellType
        guard let url = soundURLs[selectedBellType] else {
            print("BikeBell missing sound file for \(selectedBellType.rawValue)")
            return
        }
        
        do {
            let player = try AVAudioPlayer(contentsOf: url)
            player.volume = Float(min(intensity * 2, 1.0))
            player.delegate = self
            _ = player.prepareToPlay()
            DispatchQueue.main.async {
                self.cleanupFinishedPlayers()
                self.activePlayers.append(player)
            }
            if !player.play() {
                print("BikeBell playback skipped: player.play() returned false")
            }
        } catch {
            print("BikeBell player creation failed: \(error.localizedDescription)")
        }
    }
    
    private func cleanupFinishedPlayers() {
        activePlayers.removeAll { !$0.isPlaying }
    }
    
    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        cleanupFinishedPlayers()
    }
}
