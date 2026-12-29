import Tint

/// The selected album: what it is and its tracks.
public struct TrackListRenderer {
    public static func render(
        state: PlayerState,
        area: Rect,
        theme: PlayerTheme,
        buffer: inout Buffer
    ) {
        guard let album = state.selectedAlbum else { return }
        let isFocused = state.focus == .trackList
        Block(
            title: state.currentTrack == nil ? "Tracks" : "Tracks \(state.musicIcon)",
            titleStyle: isFocused ? theme.accent : theme.title,
            borderStyle: .rounded,
            style: isFocused ? theme.accent : theme.border
        ).render(area: area, buffer: &buffer)

        let inner = area.inner.inset(right: 1, left: 1)
        guard inner.width > 0, inner.height > 0 else { return }

        let details = album.details
        var heading = [(album.name, theme.title), (album.artist, theme.primary),
                       (details.joined(separator: " · "), theme.secondary)]
        if inner.height < 9 { heading.removeLast(inner.height < 6 ? 3 : 1) }
        for (line, (text, style)) in heading.enumerated() {
            buffer.write(text.fitted(inner.width), x: inner.x, y: inner.y + line, style: style)
        }
        let used = heading.isEmpty ? 0 : heading.count + 1
        renderTracks(
            of: album, state: state, area: inner.inset(top: used), theme: theme, buffer: &buffer)
    }

    private static func renderTracks(
        of album: Album, state: PlayerState, area: Rect, theme: PlayerTheme, buffer: inout Buffer
    ) {
        guard area.height > 0, area.width >= 12 else { return }
        let isFocused = state.focus == .trackList
        let first = firstVisibleRow(
            selected: state.selectedTrackIndex, total: album.trackCount, visible: area.height)
        for index in first..<min(first + area.height, album.trackCount) {
            let track = album.tracks[index]
            let y = area.y + index - first
            let isPlaying = state.currentTrack?.url == track.url
            var style = isPlaying ? theme.accent : theme.primary
            var quiet = isPlaying ? theme.accent : theme.secondary
            if isFocused, index == state.selectedTrackIndex {
                style = theme.highlight
                quiet = theme.highlight
                buffer.fill(Rect(x: area.x, y: y, width: area.width, height: 1), cell: Cell(style: style))
            }
            let number = isPlaying ? "▶" : String(track.trackNumber)
            buffer.write(number, x: area.x + max(3 - number.count, 0), y: y, style: quiet)
            let duration = track.formattedDuration
            let title = track.title.fitted(
                area.width - 7 - duration.count, scrolledBy: state.trackListHScroll)
            buffer.write(title, x: area.x + 5, y: y, style: style)
            buffer.write(duration, x: area.right - 1 - duration.count, y: y, style: quiet)
        }
    }
}
