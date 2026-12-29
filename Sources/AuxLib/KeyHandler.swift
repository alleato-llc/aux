import Tint

public protocol AppControl {
    func quit()
}

extension Application: AppControl {}

public struct KeyHandler {
    public static func handle(key: Key, state: PlayerState, app: any AppControl) {
        // Help overlay captures all keys
        if state.isShowingHelp {
            if case .char("?") = key { state.toggleHelp() }
            else if case .escape = key { state.toggleHelp() }
            return
        }

        // Search mode captures all keys
        if state.isSearching {
            handleSearchKey(key: key, state: state)
            return
        }

        // The list cannot be seen, so the keys that move in it bring it up, or with the
        // visualizer in the whole window do nothing.
        if state.isListHidden {
            switch key {
            case .escape:
                if state.isVisualizerExpanded { state.toggleExpandedVisualizer() }
                return
            case .char("/") where !state.isVisualizerExpanded:
                state.openBrowser()
            case .char("j"), .char("k"), .char("h"), .char("l"), .char("H"), .char("L"), .char("0"),
                 .char("/"), .char("c"), .up, .down, .left, .right, .tab, .enter:
                if !state.isVisualizerExpanded { state.openBrowser() }
                return
            default:
                break
            }
        }

        switch key {
        case .escape:
            state.closeBrowser()

        case .char("q"), .ctrlC:
            state.player.stop()
            app.quit()

        case .char("?"):
            state.toggleHelp()

        case .char("c"):
            state.clearFilter()

        case .char("j"), .down:
            state.moveDown()

        case .char("k"), .up:
            state.moveUp()

        case .char("h"):
            state.focusLeft()

        case .char("l"):
            state.focusRight()

        case .tab:
            if state.focus == .sidebar {
                state.focusRight()
            } else {
                state.focusLeft()
            }

        case .left:
            state.scrollLeft()

        case .right:
            state.scrollRight()

        case .enter:
            if state.focus == .sidebar {
                state.focusRight()
            } else {
                state.playSelected()
            }

        case .char(" "), .char("p"):
            state.togglePlayPause()

        case .char("n"):
            state.nextTrack()

        case .char("b"):
            state.previousTrack()

        case .char("-"):
            state.volumeDown()

        case .char("+"), .char("="): // the same key, without shift
            state.volumeUp()

        case .char("H"):
            state.scrollLeft()

        case .char("L"):
            state.scrollRight()

        case .char("0"):
            state.resetHScroll()

        case .char("v"):
            state.cycleVisualizerMode()

        case .char("f"):
            state.toggleExpandedVisualizer()

        case .char(","):
            state.skip(by: -PlayerState.skipStep)

        case .char("."):
            state.skip(by: PlayerState.skipStep)

        case .char("<"):
            state.skip(by: -PlayerState.longSkipStep)

        case .char(">"):
            state.skip(by: PlayerState.longSkipStep)

        case .char("/"):
            state.startSearch()

        case .escape:
            break

        default:
            break
        }
    }

    private static func handleSearchKey(key: Key, state: PlayerState) {
        switch key {
        case .escape:
            state.cancelSearch()

        case .enter:
            state.commitSearch()

        case .tab:
            state.commitSearch()

        case .backspace:
            state.deleteSearchChar()

        case .char(let c):
            state.appendSearchChar(c)

        default:
            break
        }
    }
}
