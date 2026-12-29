# CLAUDE.md — aux

## What This Is

A terminal music player (TUI) built on LibAVKit and Tint. Supports three modes: interactive library browser (directory), single-file playback, and STDIN piping.

## Build & Test

```bash
# Prerequisites
brew install ffmpeg

# Build
swift build

# Run
$(swift build --show-bin-path)/aux ~/Music

# Test
swift test
swift test --filter AuxBDDTests
```

## Project Structure

```
Features/                      Gherkin feature files (project root)
├── library_browsing.feature
├── playback.feature
├── search.feature
├── help_overlay.feature
├── layout.feature
└── visualizer.feature

Sources/
├── AuxLib/                    Library target — all logic
│   ├── TUIMode.swift          TUI mode entry point
│   ├── FilePlayer.swift       File mode playback (AudioPlayer + MetadataReader)
│   ├── StdinPlayer.swift      STDIN mode playback (AudioPlayer with pipe support)
│   ├── ConsoleOutput.swift    Shared console helpers (printHeader, writeProgress, formatTime)
│   ├── KeyHandler.swift       Key → state mutation dispatch table + AppControl protocol
│   ├── PlayerTheme.swift      Tint Theme conformance, in the cover's color (purple without one)
│   ├── Models/
│   │   ├── Album.swift        Immutable album grouping with computed metadata
│   │   ├── LibraryIndex.swift Directory scanner — MetadataReader → [Album]
│   │   ├── PlayerState.swift  Central mutable state (selection, playback, search, UI)
│   │   ├── PanelLayout.swift  Which panels are on the screen, from text
│   │   ├── SampleBuffer.swift Thread-safe circular buffer for audio visualization
│   │   ├── SpectrumAnalyzer.swift  Samples → loudness by pitch (Accelerate FFT)
│   │   ├── VisualizerFeed.swift    What the visualizers draw, advanced once a frame
│   │   ├── Artwork.swift           Finds and decodes covers off the main thread
│   │   └── Track.swift        Single track with metadata from LibAVKit
│   └── Views/
│       ├── AppRenderer.swift          Top-level layout coordinator
│       ├── PanelPlacer.swift          A layout → rectangles
│       ├── SidebarRenderer.swift      Album list (left pane)
│       ├── TrackListRenderer.swift    The selected album: details, tracks
│       ├── CoverRenderer.swift        The selected album's cover
│       ├── NowPlayingRenderer.swift   Playback status bar
│       ├── HelpOverlayRenderer.swift  Centered keyboard shortcut modal
│       ├── OscilloscopeRenderer.swift Braille waveform visualizer
│       ├── SpectrumRenderer.swift     Bars of loudness by pitch, with peaks
│       ├── SpectrogramRenderer.swift  The spectrum over time
│       ├── DiscRenderer.swift         A turning record with the cover as its label
│       └── TextFitting.swift          Cutting text to a width; which rows to show
└── AuxCLI/
    └── Aux.swift              Entry point — @main ParsableCommand, mode dispatch

Tests/auxTests/
├── Steps/                     BDD step definitions
│   ├── AuxTestContext.swift
│   ├── CommonSetupSteps.swift
│   ├── CommonActionSteps.swift
│   ├── BrowsingVerificationSteps.swift
│   ├── PlaybackVerificationSteps.swift
│   ├── SearchVerificationSteps.swift
│   ├── HelpVerificationSteps.swift
│   └── VisualizerVerificationSteps.swift
├── Support/                   Test helpers
│   ├── TemporaryDirectory.swift   Auto-cleaning temp dir
│   └── FixtureGenerator.swift     Real audio fixture creation (LibAVKit)
├── TestData.swift             Fake test data factories
├── AuxBDDTests.swift          BDD test runner
├── SampleBufferTests.swift    Circular buffer unit tests
├── FormatTimeTests.swift      Time formatting unit tests
├── AlbumTests.swift           Album computed properties
├── TrackTests.swift           Track init/metadata mapping
├── KeyHandlerTests.swift      Key dispatch coverage
├── PlayerStateEdgeCaseTests.swift      Filtered navigation, scroll, track edges
├── PlayerStatePlaybackTests.swift      Playback state, search, visualizer, icons
├── OscilloscopeComputationTests.swift  Waveform computation math
├── SpectrumAnalyzerTests.swift  Pitch and loudness of known tones
├── VisualizerFeedTests.swift    Motion between deliveries, falloff, history
├── ArtworkTests.swift           Finding covers, tint, legibility
├── PanelLayoutTests.swift       Reading and placing layouts
├── ScreenTests.swift            The whole screen at many sizes
├── LibraryIndexTests.swift    Album grouping/sorting logic
├── LibraryScanTests.swift     Integration: scan real audio files
└── PlaybackIntegrationTests.swift     Integration: playback with real files
```

## Key Conventions

- **Swift 6.2+, macOS 14.4+**
- **Renderers are pure functions**: `(state, area, theme, &buffer) -> Void` — no side effects, no state mutation
- **All state lives in `PlayerState`** — single source of truth, mutated only on the main thread: by `KeyHandler`, and by `prepareFrame(at:)` before each frame
- **Two types cross threads**: `SampleBuffer` (`NSLock`-guarded, audio tap → main) and `Artwork` (decodes on a queue, hands covers back on main)
- **Dependencies**: LibAVKit (decoding, playback, metadata), Tint (TUI framework), Dotterel (pictures as text), ArgumentParser (CLI), PickleKit (BDD testing)
- **BDD tests** exercise the state machine via `KeyHandler.handle()` — see [docs/testing/BDD.md](docs/testing/BDD.md)

## Architecture

- **Data flow**: Key event → KeyHandler → PlayerState mutation → next render frame reads updated state
- **Rendering**: AppRenderer coordinates layout, delegates to SidebarRenderer, TrackListRenderer, NowPlayingRenderer, and visualizers
- **Visualizers**: OscilloscopeRenderer uses Braille Unicode (4x vertical resolution); the rest draw from `VisualizerFeed`, which plays the samples back at the rate they are heard, since the tap delivers them a tenth of a second at a time
- **Playback**: AudioPlayer (LibAVKit) + AVAudioEngineOutput; `onSamples` tap feeds SampleBuffer; `onStateChange(.completed)` auto-advances tracks
- **Testability**: `AppControl` protocol abstracts `Application.quit()` for test doubles; `PlaybackStatus` enum tracks user-requested playback state for BDD assertions

## Documentation

| Document | Purpose |
|----------|---------|
| [docs/architecture.md](docs/architecture.md) | Full design document |
| [docs/testing/BDD.md](docs/testing/BDD.md) | BDD testing guide |
| [docs/testing/PHILOSOPHY.md](docs/testing/PHILOSOPHY.md) | Testing philosophy and layers |
| [docs/testing/CONVENTIONS.md](docs/testing/CONVENTIONS.md) | Testing conventions |
| [docs/testing/CI.md](docs/testing/CI.md) | CI configuration |
| [.claude/rules/bdd-conventions.md](.claude/rules/bdd-conventions.md) | BDD conventions for AI development |
