import AVFoundation
import Foundation
import PuzzleCore

/// Ambient mixes with other apps and obeys Silent mode. Neither sound service deactivates the shared session.
@MainActor
func prepareAmbientAudio() throws {
    let session = AVAudioSession.sharedInstance()
    if session.category != .ambient || session.mode != .default {
        try session.setCategory(.ambient, mode: .default, options: [])
    }
}

@MainActor
protocol GameMusicPlaying: AnyObject {
    func crossfade(to data: Data, volume: Float) -> Bool
    func setVolume(_ volume: Float)
    /// A player preference is a hard ceiling, including any in-flight crossfade.
    func limitVolume(_ ceiling: Float)
    func stop()
}

extension GameMusicPlaying {
    func limitVolume(_ ceiling: Float) {}
}

@MainActor
private final class SystemGameMusicPlayer: GameMusicPlaying {
    private var current: AVAudioPlayer?
    private var retiring: AVAudioPlayer?
    private var retirement: Task<Void, Never>?
    private let fadeDuration: TimeInterval = 0.6

    func crossfade(to data: Data, volume: Float) -> Bool {
        do {
            try prepareAmbientAudio()
            let next = try AVAudioPlayer(data: data)
            next.numberOfLoops = -1
            next.volume = 0
            next.prepareToPlay()
            retirement?.cancel()
            retiring?.stop()
            retiring = nil
            guard next.play() else { return false }
            retiring = current
            current = next
            retiring?.setVolume(0, fadeDuration: fadeDuration)
            next.setVolume(volume, fadeDuration: fadeDuration)
            retirement = Task { [weak self] in
                try? await Task.sleep(for: .seconds(0.65))
                guard !Task.isCancelled, let self else { return }
                self.retiring?.stop()
                self.retiring = nil
                self.retirement = nil
            }
            return true
        } catch { return false }
    }

    func setVolume(_ volume: Float) { current?.setVolume(volume, fadeDuration: 0.14) }

    func limitVolume(_ ceiling: Float) {
        retirement?.cancel()
        retirement = nil
        retiring?.stop()
        retiring = nil
        if let current { current.volume = min(current.volume, ceiling) }
    }

    func stop() {
        retirement?.cancel()
        retirement = nil
        current?.stop()
        retiring?.stop()
        current = nil
        retiring = nil
    }
}

/// Owns ambient playback independently of haptics, effects and the game clock.
@MainActor
final class GameMusic {
    static let shared = GameMusic()
    typealias Renderer = @Sendable (SoundTheme) async -> Data
    private let player: any GameMusicPlaying
    private let renderer: Renderer
    private let filmRenderer: @Sendable (LeagueFilmCue) async -> Data
    private enum Program: Hashable {
        case ambient(SoundTheme), film(LeagueFilmCue)
    }
    private var enabled = false
    private var volume: Float = 0.25
    private var active = false
    private var interrupted = false
    private var resumeBlocked = false
    private var routeBlocked = false
    private var suppressions: Set<UUID> = []
    private var theme: SoundTheme = .cosmic
    /// One presentation at a time. Its token prevents a stale completion from restoring
    /// volume over a newer film or completion; existing theme and track remain unchanged.
    private var anticipation: (id: UUID, grandeur: FlightGrandeur, approaching: Bool, cue: LeagueFilmCue?)?
    private var playbackVolume: Float {
        volume * Float(anticipation.map { $0.grandeur.musicGain(approaching: $0.approaching) } ?? 1)
    }

    func beginAnticipation(_ id: UUID, grandeur: FlightGrandeur, approaching: Bool = false,
                           cue: LeagueFilmCue? = nil) {
        guard eligible else { return }
        anticipation = (id, grandeur, approaching, cue)
        if playingProgram != nil { player.setVolume(playbackVolume) }
        refresh()
    }

    func approach(_ id: UUID) {
        guard anticipation?.id == id else { return }
        anticipation?.approaching = true
        if playingProgram != nil { player.setVolume(playbackVolume) }
    }

    func filmPhase(_ id: UUID, _ phase: LeagueFilmCue.Phase) {
        guard anticipation?.id == id, var cue = anticipation?.cue else { return }
        cue.phase = phase
        anticipation?.cue = cue
        refresh()
    }

    func endAnticipation(_ id: UUID) {
        guard anticipation?.id == id else { return }
        anticipation = nil
        if playingProgram != nil { player.setVolume(playbackVolume) }
        refresh()
    }
    private var route: GameRoute?
    private var playingProgram: Program?
    private var pendingProgram: Program?
    var playingTheme: SoundTheme? {
        if case .some(.ambient(let theme)) = playingProgram { return theme }
        return nil
    }
    var playingFilm: LeagueFilmCue? {
        if case .some(.film(let cue)) = playingProgram { return cue }
        return nil
    }
    private var wantedProgram: Program {
        if let cue = anticipation?.cue { return .film(cue) }
        return .ambient(theme)
    }
    private var renderTask: Task<Void, Never>?
    private var generation = UUID()
    private var cache: [Program: Data] = [:]
    private var cacheOrder: [Program] = []

    init(player: (any GameMusicPlaying)? = nil,
         renderer: @escaping Renderer = { theme in
             let task = Task.detached(priority: .utility) { AmbientMusic.wav(for: theme) }
             return await withTaskCancellationHandler {
                 await task.value
             } onCancel: {
                 task.cancel()
             }
         }, filmRenderer: @escaping @Sendable (LeagueFilmCue) async -> Data = { cue in
             let task = Task.detached(priority: .utility) { cue.wav() }
             return await withTaskCancellationHandler { await task.value } onCancel: { task.cancel() }
         }) {
        self.player = player ?? SystemGameMusicPlayer()
        self.renderer = renderer
        self.filmRenderer = filmRenderer
    }

    private var eligible: Bool {
        enabled && volume > 0 && active && !interrupted && !resumeBlocked && !routeBlocked && suppressions.isEmpty
    }

    func preferences(enabled: Bool, volume: Double) {
        if enabled && !self.enabled {
            // Deliberately enabling music again counts as consent to play on the current route.
            routeBlocked = false
            resumeBlocked = false
        }
        self.enabled = enabled
        if !enabled { anticipation = nil }
        let ceiling = Float(min(1, max(0, volume.isFinite ? volume : 0.25)))
        if ceiling < self.volume { player.limitVolume(ceiling) }
        self.volume = ceiling
        if playingProgram != nil { player.setVolume(playbackVolume) }
        refresh()
    }

    /// Resolve a route on entry; a completed resumed puzzle may delete its saved session
    /// before the completion screen closes, but its music should not change until leaving.
    func setRoute(_ route: GameRoute?, in store: ProgressStore) {
        guard self.route != route else { return }
        self.route = route
        setTheme(route?.soundTheme(in: store) ?? .cosmic)
    }

    func setTheme(_ theme: SoundTheme) {
        self.theme = theme
        refresh()
    }

    func setActive(_ active: Bool) {
        if active && !self.active && interrupted {
            // A suspended app may miss the end notification. Do not auto-play on that basis.
            interrupted = false
            resumeBlocked = true
        }
        self.active = active
        if !active { anticipation = nil }
        refresh()
    }

    func interruption(began: Bool, shouldResume: Bool = false) {
        if began { interrupted = true; anticipation = nil }
        else {
            guard interrupted || resumeBlocked else { return }
            interrupted = false
            resumeBlocked = !shouldResume
        }
        refresh()
    }

    func routeLost() { routeBlocked = true; anticipation = nil; refresh() }
    func routeConnected() { routeBlocked = false; refresh() }

    func suppress(_ token: UUID, _ suppressed: Bool) {
        if suppressed { suppressions.insert(token); anticipation = nil } else { suppressions.remove(token) }
        refresh()
    }

    private func cancelRender() {
        generation = UUID()
        renderTask?.cancel()
        renderTask = nil
        pendingProgram = nil
    }

    private func stop() {
        cancelRender()
        player.stop()
        playingProgram = nil
    }

    private func refresh() {
        guard eligible else { stop(); return }
        let wanted = wantedProgram
        guard playingProgram != wanted else { cancelRender(); return }
        guard pendingProgram != wanted else { return }
        cancelRender()
        if let data = cache[wanted] {
            if player.crossfade(to: data, volume: playbackVolume) { playingProgram = wanted }
            return
        }
        let token = generation
        pendingProgram = wanted
        let render = renderer, renderFilm = filmRenderer
        renderTask = Task { [weak self] in
            // Skip fleeting ambient route changes, but begin short film phases immediately.
            if case .ambient = wanted { try? await Task.sleep(for: .milliseconds(120)) }
            guard !Task.isCancelled else { return }
            let data: Data
            switch wanted {
            case .ambient(let theme): data = await render(theme)
            case .film(let cue): data = await renderFilm(cue)
            }
            guard !Task.isCancelled, let self, self.generation == token,
                  self.eligible, self.wantedProgram == wanted else { return }
            self.pendingProgram = nil
            self.renderTask = nil
            guard !data.isEmpty else { return }
            self.cache[wanted] = data
            self.cacheOrder.removeAll { $0 == wanted }
            self.cacheOrder.append(wanted)
            if self.cacheOrder.count > 3 { self.cache.removeValue(forKey: self.cacheOrder.removeFirst()) }
            if self.player.crossfade(to: data, volume: self.playbackVolume) { self.playingProgram = wanted }
        }
    }
}
