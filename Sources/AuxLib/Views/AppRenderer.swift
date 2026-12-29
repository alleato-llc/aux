import Tint

public struct AppRenderer {
    /// Narrower than this, the library and the tracks take turns.
    static let twoPaneWidth = 72

    public static func render(
        state: PlayerState,
        area: Rect,
        theme: PlayerTheme,
        buffer: inout Buffer
    ) {
        let isWide = area.width >= twoPaneWidth
        if state.isVisualizerExpanded {
            let sections = split(area, bottom: min(5, area.height / 3))
            renderVisualizer(state: state, area: sections.top, theme: theme, buffer: &buffer)
            NowPlayingRenderer.render(state: state, area: sections.bottom, theme: theme, buffer: &buffer)
        } else if isWide {
            let sections = split(area, bottom: panelHeight(for: area.height))
            let columns = Layout(direction: .horizontal, constraints: [
                .fixed(min(max(area.width / 4, 24), 40)), .fill,
            ]).split(sections.top)
            SidebarRenderer.render(state: state, area: columns[0], theme: theme, buffer: &buffer)
            TrackListRenderer.render(state: state, area: columns[1], theme: theme, buffer: &buffer)

            let panels = Layout(direction: .horizontal, constraints: [
                .percentage(40), .fill,
            ]).split(sections.bottom)
            renderVisualizer(state: state, area: panels[0], theme: theme, buffer: &buffer)
            NowPlayingRenderer.render(state: state, area: panels[1], theme: theme, buffer: &buffer)
            renderSearchBar(state: state, area: sections.top, theme: theme, buffer: &buffer)
        } else {
            let playing = split(area, bottom: area.height >= 16 ? 5 : 3)
            NowPlayingRenderer.render(state: state, area: playing.bottom, theme: theme, buffer: &buffer)
            // The visualizer only where the list keeps a dozen rows.
            let lists = split(playing.top, bottom: playing.top.height >= 20 ? 7 : 0)
            if !lists.bottom.isEmpty {
                renderVisualizer(state: state, area: lists.bottom, theme: theme, buffer: &buffer)
            }
            if state.focus == .sidebar || state.isSearching {
                SidebarRenderer.render(state: state, area: lists.top, theme: theme, buffer: &buffer)
            } else {
                TrackListRenderer.render(state: state, area: lists.top, theme: theme, buffer: &buffer)
            }
            renderSearchBar(state: state, area: lists.top, theme: theme, buffer: &buffer)
        }

        if state.isShowingHelp {
            HelpOverlayRenderer.render(area: area, theme: theme, buffer: &buffer)
        }
    }

    /// The visualizer and what is playing get more of a taller window.
    static func panelHeight(for height: Int) -> Int {
        min(max(height * 3 / 10, 5), 14)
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
