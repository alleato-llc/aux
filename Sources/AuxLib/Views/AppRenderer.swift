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
            renderVisualizer(state.visualizerMode, state: state, area: sections.top, theme: theme, buffer: &buffer)
            NowPlayingRenderer.render(state: state, area: sections.bottom, theme: theme, buffer: &buffer)
        } else {
            let layout = state.isBrowserOpen ? PanelLayout.browsing : state.layout
            let places = PanelPlacer.place(layout, in: area)
            for (panel, area) in places {
                render(panel, in: layout, state: state, area: area, theme: theme, buffer: &buffer)
            }
            let list = places.first { $0.panel == .library } ?? places.first { $0.panel == .tracks }
            renderSearchBar(state: state, area: list?.area ?? area, theme: theme, buffer: &buffer)
        }

        if state.isShowingHelp {
            HelpOverlayRenderer.render(area: area, theme: theme, buffer: &buffer)
        }
    }

    private static func render(
        _ panel: Panel, in layout: PanelLayout,
        state: PlayerState, area: Rect, theme: PlayerTheme, buffer: inout Buffer
    ) {
        switch panel {
        case .library, .tracks:
            // With only one of the two in the layout they share it: Enter opens an
            // album, h goes back.
            let isShared = !(layout.panels.contains(.library) && layout.panels.contains(.tracks))
            let isLibrary = isShared ? state.focus == .sidebar || state.isSearching : panel == .library
            if isLibrary {
                SidebarRenderer.render(state: state, area: area, theme: theme, buffer: &buffer)
            } else {
                TrackListRenderer.render(state: state, area: area, theme: theme, buffer: &buffer)
            }
        case .cover:
            CoverRenderer.render(state: state, area: area, theme: theme, buffer: &buffer)
        case .visualizer(let mode):
            // Keys change the first one. Any others are always what the layout says.
            renderVisualizer(
                mode == layout.firstVisualizer ? state.visualizerMode : mode,
                state: state, area: area, theme: theme, buffer: &buffer)
        case .player:
            NowPlayingRenderer.render(state: state, area: area, theme: theme, buffer: &buffer)
        case .nowPlaying:
            NowPlayingRenderer.renderDetails(state: state, area: area, theme: theme, buffer: &buffer)
        case .progress:
            NowPlayingRenderer.renderProgress(state: state, area: area, theme: theme, buffer: &buffer)
        case .volume:
            NowPlayingRenderer.renderVolume(state: state, area: area, theme: theme, buffer: &buffer)
        }
    }

    private static func split(_ area: Rect, bottom: Int) -> (top: Rect, bottom: Rect) {
        let bottom = min(bottom, area.height)
        return (area.inset(bottom: bottom), area.inset(top: area.height - bottom))
    }

    private static func renderVisualizer(
        _ mode: VisualizerMode, state: PlayerState, area: Rect, theme: PlayerTheme, buffer: inout Buffer
    ) {
        let feed = state.visualizer
        switch mode {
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

    /// Over the last line of the list, so that the rest stays in view.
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
