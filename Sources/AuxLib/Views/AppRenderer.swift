import Tint

public struct AppRenderer {
    public static func render(
        state: PlayerState,
        area: Rect,
        theme: PlayerTheme,
        buffer: inout Buffer
    ) {
        if state.isVisualizerExpanded {
            let sections = split(area, bottom: min(5, area.height / 3))
            renderVisualizer(state: state, area: sections.top, theme: theme, buffer: &buffer)
            NowPlayingRenderer.render(state: state, area: sections.bottom, theme: theme, buffer: &buffer)
        } else {
            let playing = split(area, bottom: area.height >= 16 ? 5 : 3)
            NowPlayingRenderer.render(state: state, area: playing.bottom, theme: theme, buffer: &buffer)
            let main = split(playing.top, bottom: visualizerHeight(for: area.height))
            if !main.bottom.isEmpty {
                renderVisualizer(state: state, area: main.bottom, theme: theme, buffer: &buffer)
            }

            let art = coverWidth(in: main.top)
            if art > 0 {
                CoverRenderer.render(
                    state: state, area: main.top.inset(left: main.top.width - art), theme: theme, buffer: &buffer)
            }
            // The library and an album's tracks take turns: Enter opens, h goes back.
            let list = main.top.inset(right: art)
            if state.focus == .sidebar || state.isSearching {
                SidebarRenderer.render(state: state, area: list, theme: theme, buffer: &buffer)
            } else {
                TrackListRenderer.render(state: state, area: list, theme: theme, buffer: &buffer)
            }
            renderSearchBar(state: state, area: main.top, theme: theme, buffer: &buffer)
        }

        if state.isShowingHelp {
            HelpOverlayRenderer.render(area: area, theme: theme, buffer: &buffer)
        }
    }

    /// More of a taller window, and nothing of one with too few rows for the list.
    static func visualizerHeight(for height: Int) -> Int {
        height < 20 ? 0 : min(height * 3 / 10, 14)
    }

    /// How wide the cover's panel is, or 0 where the list needs the space. The cover is
    /// square, and a character is about twice as tall as it is wide.
    static func coverWidth(in area: Rect) -> Int {
        let width = min((area.height - 2) * 2 + 2, area.width / 2)
        return width >= 14 && area.width - width >= 34 ? width : 0
    }

    private static func split(_ area: Rect, bottom: Int) -> (top: Rect, bottom: Rect) {
        let bottom = min(bottom, area.height)
        return (area.inset(bottom: bottom), area.inset(top: area.height - bottom))
    }

    private static func renderVisualizer(
        state: PlayerState, area: Rect, theme: PlayerTheme, buffer: inout Buffer
    ) {
        let feed = state.visualizer
        switch state.visualizerMode {
        case .oscilloscope:
            OscilloscopeRenderer.render(feed: feed, area: area, theme: theme, buffer: &buffer)
        case .spectrum:
            SpectrumRenderer.render(feed: feed, area: area, theme: theme, buffer: &buffer)
        case .spectrogram:
            SpectrogramRenderer.render(feed: feed, area: area, theme: theme, buffer: &buffer)
        case .disc:
            DiscRenderer.render(state: state, area: area, theme: theme, buffer: &buffer)
        }
    }

    /// Over the last line of the lists, so that they and what is playing stay in view.
    private static func renderSearchBar(
        state: PlayerState, area: Rect, theme: PlayerTheme, buffer: inout Buffer
    ) {
        guard state.isSearching, !area.isEmpty else { return }
        let line = Rect(x: area.x, y: area.bottom - 1, width: area.width, height: 1)
        buffer.fill(line, cell: Cell(character: " ", style: theme.statusBar))
        let query = " / \(state.searchQuery)█"
        buffer.write(query.fitted(line.width), x: line.x, y: line.y, style: theme.statusBar.merging(Style(bold: true)))
        let hint = "Enter keeps, Esc clears "
        if line.width > query.count + hint.count {
            buffer.write(hint, x: line.right - hint.count, y: line.y, style: theme.statusBar.merging(theme.secondary))
        }
    }
}
