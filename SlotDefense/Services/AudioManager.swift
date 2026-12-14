import AVFoundation

/// 효과음(프리로드한 플레이어 풀)과 배경음악
@MainActor
final class AudioManager {
    static let shared = AudioManager()

    enum Sound: String, CaseIterable {
        case spin, reel_stop, summon, merge, jackpot, coin, hit, explosion, enemy_die, boss, win, lose, button, error
    }

    enum Music: String {
        case lobby = "bgm_lobby"
        case battle = "bgm_battle"
    }

    var soundEnabled = true
    var musicEnabled = true {
        didSet { musicEnabled ? resumeMusic() : musicPlayer?.pause() }
    }

    private var pools: [Sound: [AVAudioPlayer]] = [:]
    private var lastPlayed: [Sound: TimeInterval] = [:]
    private var musicPlayer: AVAudioPlayer?
    private var currentMusic: Music?

    private init() {
        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
        for sound in Sound.allCases {
            guard let url = Bundle.main.url(forResource: sound.rawValue, withExtension: "wav") else { continue }
            let count = (sound == .hit || sound == .enemy_die) ? 4 : 2
            pools[sound] = (0..<count).compactMap { _ in
                let player = try? AVAudioPlayer(contentsOf: url)
                player?.prepareToPlay()
                return player
            }
        }
    }

    func play(_ sound: Sound, volume: Float = 1) {
        guard soundEnabled, let pool = pools[sound] else { return }
        // 너무 자주 겹치는 소리는 간격을 둔다
        let now = ProcessInfo.processInfo.systemUptime
        let minimumGap: TimeInterval = (sound == .hit || sound == .enemy_die) ? 0.06 : 0.02
        if let last = lastPlayed[sound], now - last < minimumGap { return }
        lastPlayed[sound] = now
        guard let player = pool.first(where: { !$0.isPlaying }) ?? pool.first else { return }
        player.volume = volume
        player.currentTime = 0
        player.play()
    }

    func playMusic(_ music: Music) {
        guard currentMusic != music || musicPlayer?.isPlaying != true else { return }
        currentMusic = music
        musicPlayer?.stop()
        guard let url = Bundle.main.url(forResource: music.rawValue, withExtension: "wav"),
              let player = try? AVAudioPlayer(contentsOf: url) else { return }
        player.numberOfLoops = -1
        player.volume = 0.45
        musicPlayer = player
        if musicEnabled { player.play() }
    }

    func resumeMusic() {
        if musicEnabled { musicPlayer?.play() }
    }

    func pauseMusic() {
        musicPlayer?.pause()
    }

    func stopMusic() {
        musicPlayer?.stop()
        currentMusic = nil
    }
}
