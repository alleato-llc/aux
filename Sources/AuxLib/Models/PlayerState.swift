import Foundation
import LibAVKit

public enum Focus: Sendable {
    case sidebar
    case trackList
}

public enum VisualizerMode: Sendable {
    case oscilloscope
    case spectrum
    case spectrogram
    case disc
}

public enum PlaybackStatus: Sendable {
    case idle
    case playing
    case paused
}

public final class PlayerState: @unchecked Sendable {
    public let albums: [Album]
    public private(set) var selectedAlbumIndex: Int = 0
    public private(set) var selectedTrackIndex: Int = 0
    public private(set) var focus: Focus = .sidebar
    public private(set) var searchQuery: String = ""
    public private(set) var isSearching: Bool = false
    public private(set) var sidebarHScroll: Int = 0
    public private(set) var trackListHScroll: Int = 0
    public let layout: PanelLayout
    /// Choosing what to play, in the place of a layout that has no list for it.
    public private(set) var isBrowserOpen: Bool
    public private(set) var visualizerMode: VisualizerMode
    /// The visualizer has the whole window, but for what is playing.
    public private(set) var isVisualizerExpanded: Bool = false
    public private(set) var isShowingHelp: Bool = false
    public private(set) var playbackStatus: PlaybackStatus = .idle
    public private(set) var volume: Float = 1.0
    private static let volumeStep: Float = 0.05
    public static let skipStep: TimeInterval = 5
    public static let longSkipStep: TimeInterval = 30
    private static let musicIcons = ["♪", "♫", "♬", "♩", "◉", "⏵", "☊", "⊛"]
    private var musicIconIndex: Int = Int.random(in: 0..<musicIcons.count)

    public let sampleBuffer = SampleBuffer()
    public let player: AudioPlayer
    public let visualizer: VisualizerFeed
    public let artwork = Artwork()
    public private(set) var currentTrack: Track?
    /// Where `currentTrack` is in the library, which is not where the cursor is once
    /// you browse elsewhere.
    private var playing: (album: Int, track: Int)?

    public init(
        albums: [Album], player: AudioPlayer = AudioPlayer(), layout: PanelLayout = .standard,
        outputRate: @escaping () -> Double = { 44_100 }
    ) {
        self.albums = albums
        self.player = player
        self.layout = layout
        isBrowserOpen = !layout.hasList
        visualizerMode = layout.firstVisualizer ?? .spectrogram
        visualizer = VisualizerFeed(samples: sampleBuffer, outputRate: outputRate)
        self.volume = player.volume
        player.onStateChange = { [weak self] state in
            // Said on the decoding thread; everything here belongs to the main one.
            guard state == .completed else { return }
            DispatchQueue.main.async { self?.trackCompleted() }
        }
    }

    private func trackCompleted() {
        // Something else may have been started in the meantime.
        guard player.state == .completed else { return }
        if upNext != nil {
            nextTrack()
        } else {
            playbackStatus = .idle
        }
    }

    /// Called before each frame, so that drawing it changes nothing.
    public func prepareFrame(at now: TimeInterval) {
        visualizer.advance(to: now, volume: volume, isPlaying: playbackStatus == .playing)
        artwork.want(selectedAlbum)
        artwork.want(playingAlbum)
    }

    /// The colors of the album that is playing.
    public var theme: PlayerTheme {
        PlayerTheme(tint: artwork.cover(for: playingAlbum)?.tint)
    }

    public var selectedAlbum: Album? {
        guard selectedAlbumIndex < albums.count else { return nil }
        return albums[selectedAlbumIndex]
    }

    public var currentAlbumTracks: [Track] {
        selectedAlbum?.tracks ?? []
    }

    public var playingAlbumIndex: Int? { playing?.album }

    public var playingAlbum: Album? {
        playing.map { albums[$0.album] }
    }

    /// The track after the one playing, in its album.
    public var upNext: Track? {
        guard let playing else { return nil }
        let tracks = albums[playing.album].tracks
        return playing.track + 1 < tracks.count ? tracks[playing.track + 1] : nil
    }

    public var playbackProgress: Double {
        guard player.duration > 0 else { return 0 }
        return player.currentTime / player.duration
    }

    public var musicIcon: String {
        Self.musicIcons[musicIconIndex % Self.musicIcons.count]
    }

    // MARK: - Navigation

    public func moveUp() {
        switch focus {
        case .sidebar:
            let indices = filteredAlbumIndices
            guard let pos = indices.firstIndex(of: selectedAlbumIndex) else {
                if let first = indices.first {
                    selectedAlbumIndex = first
                    selectedTrackIndex = 0
                }
                return
            }
            if pos > 0 {
                selectedAlbumIndex = indices[pos - 1]
                selectedTrackIndex = 0
            }
        case .trackList:
            if selectedTrackIndex > 0 {
                selectedTrackIndex -= 1
            }
        }
    }

    public func moveDown() {
        switch focus {
        case .sidebar:
            let indices = filteredAlbumIndices
            guard let pos = indices.firstIndex(of: selectedAlbumIndex) else {
                if let first = indices.first {
                    selectedAlbumIndex = first
                    selectedTrackIndex = 0
                }
                return
            }
            if pos < indices.count - 1 {
                selectedAlbumIndex = indices[pos + 1]
                selectedTrackIndex = 0
            }
        case .trackList:
            if selectedTrackIndex < currentAlbumTracks.count - 1 {
                selectedTrackIndex += 1
            }
        }
    }

    public func focusLeft() {
        focus = .sidebar
    }

    public func focusRight() {
        focus = .trackList
    }

    // MARK: - Horizontal Scroll

    private static let hScrollStep = 4

    public var activeHScroll: Int {
        switch focus {
        case .sidebar: return sidebarHScroll
        case .trackList: return trackListHScroll
        }
    }

    public func scrollRight() {
        switch focus {
        case .sidebar: sidebarHScroll += Self.hScrollStep
        case .trackList: trackListHScroll += Self.hScrollStep
        }
    }

    public func scrollLeft() {
        switch focus {
        case .sidebar: sidebarHScroll = max(0, sidebarHScroll - Self.hScrollStep)
        case .trackList: trackListHScroll = max(0, trackListHScroll - Self.hScrollStep)
        }
    }

    public func resetHScroll() {
        switch focus {
        case .sidebar: sidebarHScroll = 0
        case .trackList: trackListHScroll = 0
        }
    }

    // MARK: - Visualizer

    public func cycleVisualizerMode() {
        switch visualizerMode {
        case .oscilloscope: visualizerMode = .spectrum
        case .spectrum: visualizerMode = .spectrogram
        case .spectrogram: visualizerMode = .disc
        case .disc: visualizerMode = .oscilloscope
        }
    }

    /// Whether the list that keys move in is out of sight.
    public var isListHidden: Bool { isVisualizerExpanded || !(layout.hasList || isBrowserOpen) }

    public func openBrowser() {
        isBrowserOpen = !layout.hasList
    }

    /// Only once something plays: until then the layout has nothing to show.
    public func closeBrowser() {
        if currentTrack != nil { isBrowserOpen = false }
    }

    public func toggleExpandedVisualizer() {
        isVisualizerExpanded.toggle()
    }

    // MARK: - Playback

    public func playSelected() {
        let tracks = currentAlbumTracks
        guard selectedTrackIndex < tracks.count else { return }
        play(album: selectedAlbumIndex, track: selectedTrackIndex)
        isBrowserOpen = false
    }

    private var lastPlayedAlbum: String?

    private func play(album: Int, track: Int) {
        playing = (album, track)
        playTrack(albums[album].tracks[track])
    }

    private func playTrack(_ track: Track) {
        player.stop()
        currentTrack = track
        playbackStatus = .playing
        // Cycle icon when a different album starts playing
        let albumKey = "\(track.artist) - \(track.album)"
        if albumKey != lastPlayedAlbum {
            lastPlayedAlbum = albumKey
            musicIconIndex = (musicIconIndex + 1) % Self.musicIcons.count
        }
        do {
            try player.open(url: track.url)
            visualizer.restart()
            player.play()
        } catch {
            // Silently skip unplayable tracks
        }
    }

    public func togglePlayPause() {
        switch playbackStatus {
        case .playing:
            player.pause()
            playbackStatus = .paused
        case .paused:
            player.play()
            playbackStatus = .playing
        case .idle:
            playSelected()
        }
    }

    public func nextTrack() {
        step(by: 1)
    }

    public func previousTrack() {
        // If more than 3 seconds in, restart current track
        if player.currentTime > 3.0, currentTrack != nil, playbackStatus != .idle {
            player.seek(to: 0)
            player.play()
            playbackStatus = .playing
            return
        }
        step(by: -1)
    }

    /// Plays the track before or after the one playing, or the one under the cursor
    /// if none is. The cursor goes along if it was there.
    private func step(by offset: Int) {
        let from = playing ?? (selectedAlbumIndex, selectedTrackIndex)
        guard albums.indices.contains(from.album),
              albums[from.album].tracks.indices.contains(from.track + offset) else { return }
        if from == (selectedAlbumIndex, selectedTrackIndex) { selectedTrackIndex += offset }
        play(album: from.album, track: from.track + offset)
    }

    /// Moves within the track. Going past the end stops just short of it, so that it
    /// ends as it would have.
    public func skip(by seconds: TimeInterval) {
        guard playbackStatus != .idle, player.duration > 0 else { return }
        let end = max(player.duration - 0.5, 0)
        player.seek(to: min(max(player.currentTime + seconds, 0), end))
    }

    // MARK: - Volume

    public func volumeUp() {
        volume = min(1.0, volume + Self.volumeStep)
        player.volume = volume
    }

    public func volumeDown() {
        volume = max(0.0, volume - Self.volumeStep)
        player.volume = volume
    }

    // MARK: - Search

    public func startSearch() {
        isSearching = true
        searchQuery = ""
    }

    public func commitSearch() {
        isSearching = false
    }

    public func cancelSearch() {
        isSearching = false
        searchQuery = ""
    }

    public func clearFilter() {
        searchQuery = ""
    }

    // MARK: - Help

    public func toggleHelp() {
        isShowingHelp.toggle()
    }

    public func appendSearchChar(_ char: Character) {
        searchQuery.append(char)
        snapSelectionToFilter()
    }

    public func deleteSearchChar() {
        _ = searchQuery.popLast()
        snapSelectionToFilter()
    }

    private func snapSelectionToFilter() {
        let indices = filteredAlbumIndices
        if !indices.contains(selectedAlbumIndex), let first = indices.first {
            selectedAlbumIndex = first
            selectedTrackIndex = 0
        }
    }

    public var filteredAlbumIndices: [Int] {
        guard !searchQuery.isEmpty else {
            return Array(0..<albums.count)
        }
        let query = searchQuery.lowercased()
        return albums.indices.filter {
            albums[$0].displayName.lowercased().contains(query)
        }
    }
}
