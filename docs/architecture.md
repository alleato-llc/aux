# Architecture

## Overview

aux is a terminal music player with three operational modes:

- **TUI mode** — interactive library browser launched when given a directory
- **File mode** — single-file playback with progress display
- **STDIN mode** — pipe audio from another process with a format hint

The TUI is where the bulk of the architecture lives. It follows a unidirectional data flow: keyboard events mutate a central state object, which renderers read on each frame to produce terminal output.

## Dependencies

| Package | Role |
|---------|------|
| [LibAVKit](https://github.com/aalleato/libav-kit) | Audio decoding, playback, and metadata reading |
| [Tint](https://github.com/aalleato/tint) | Terminal UI framework — event loop, layout, widgets, styling |
| [Dotterel](https://github.com/alleato-llc/dotterel) | Decodes album covers and draws them as text |
| [ArgumentParser](https://github.com/apple/swift-argument-parser) | CLI argument parsing |
| [Accelerate](https://developer.apple.com/documentation/accelerate) | FFT for the spectrum and spectrogram (system framework) |

**LibAVKit types used:** `AudioPlayer`, `AVAudioEngineOutput`, `MetadataReader`, `AudioMetadata`

**Tint types used:** `Application`, `Theme`, `Rect`, `Buffer`, `Cell`, `Style`, `Layout`, `Block`, `Key`

### FFmpeg boundary

aux does **not** import or interact with FFmpeg directly. All audio operations go through LibAVKit's Swift API, which internally wraps FFmpeg's C libraries (`libavcodec`, `libavformat`, `libavutil`, `libswresample`) via its `CFFmpeg` system library target. The dependency chain is:

```
aux → LibAVKit → CFFmpeg → FFmpeg
```

This means aux has no `import CFFmpeg` statements, no C interop code, and no direct knowledge of FFmpeg data structures. The FFmpeg dependency is a transitive build-time requirement (FFmpeg must be installed for LibAVKit to compile) but is entirely encapsulated behind LibAVKit's public Swift types. If LibAVKit were reimplemented on a different audio backend, aux would require no source changes.

## Module Structure

```
Sources/aux/
├── Aux.swift                  @main entry point, mode dispatch
├── FilePlayer.swift           File mode playback (AudioPlayer + MetadataReader)
├── StdinPlayer.swift          STDIN mode playback (AudioPlayer with pipe support)
├── ConsoleOutput.swift        Shared console helpers (printHeader, writeProgress, formatTime)
├── KeyHandler.swift           Key → state mutation dispatch table
├── PlayerTheme.swift          Tint Theme conformance, in the cover's color
├── Models/
│   ├── Album.swift            Immutable album grouping
│   ├── Track.swift            Immutable track with metadata
│   ├── LibraryIndex.swift     Directory scanner → [Album]
│   ├── PlayerState.swift      Mutable UI + playback state
│   ├── SampleBuffer.swift     Thread-safe circular buffer
│   ├── SpectrumAnalyzer.swift Samples → loudness by pitch
│   ├── VisualizerFeed.swift   What the visualizers draw, once a frame
│   └── Artwork.swift          Finds and decodes album covers
└── Views/
    ├── AppRenderer.swift      Top-level layout coordinator
    ├── SidebarRenderer.swift  Album list 
    ├── TrackListRenderer.swift The selected album 
    ├── CoverRenderer.swift    Album covers as text
    ├── NowPlayingRenderer.swift Playback status bar
    ├── HelpOverlayRenderer.swift Help modal overlay
    ├── OscilloscopeRenderer.swift Braille waveform
    ├── SpectrumRenderer.swift Bars of loudness by pitch
    ├── SpectrogramRenderer.swift The spectrum over time
    ├── DiscRenderer.swift     A turning record
    └── TextFitting.swift      Cutting text to a width
```

## Data Flow

aux interacts exclusively with LibAVKit's Swift API. Every diagram below shows the boundary between aux code and LibAVKit — nothing in aux reaches past LibAVKit into FFmpeg.

### Initialization (TUI mode)

```
Directory path
  │
  ▼
LibraryIndex.scan()                          ┄┄┄ aux
  │
  │  MetadataReader.read(url:) per file      ┄┄┄ LibAVKit (FFmpeg reads tags internally)
  │         │
  │         ▼
  │  AudioMetadata  ──→  Track  ──→  Album
  ▼
[Album]  (immutable library)
  │
  ▼
PlayerState(albums:, player:)                ┄┄┄ aux
  │  Holds all mutable state
  │  Wires player.onStateChange → auto-advance on track completion
  │
  ▼
AVAudioEngineOutput.onSamples                ┄┄┄ LibAVKit (decoded PCM samples)
  │  → SampleBuffer.write()                  ┄┄┄ aux (circular buffer for visualizers)
  │
  ▼
Application(theme:).run(render:, onKey:)     ┄┄┄ Tint event loop starts
```

### Render Loop

Thirty times a second, Tint calls the render closure with an area and buffer. `PlayerState.prepareFrame(at:)` runs first: it advances the visualizers and asks for the covers the frame needs. Rendering is entirely within aux — no LibAVKit calls are made except reading `player.currentTime` and `player.duration` for the progress bar.

```
state.prepareFrame(at: now)
AppRenderer.render(state, area, theme, &buffer)
  │
  ├─ Layout: PanelPlacer, here for the standard one
  │   ├─ Lists (fill)
  │   │   ├─ SidebarRenderer or TrackListRenderer, by focus
  │   │   └─ CoverRenderer         — square
  │   ├─ Visualizer (a third of the rest)
  │   │   ├─ SpectrumRenderer, SpectrogramRenderer, OscilloscopeRenderer — read VisualizerFeed
  │   │   └─ DiscRenderer          — reads player.currentTime and the cover
  │   └─ NowPlayingRenderer (5 rows) — reads player.currentTime (LibAVKit)
  │
  ├─ Search overlay (if state.isSearching) — one row over the end of the lists
  └─ Help overlay (if state.isShowingHelp) — centered modal
```

Renderers are pure functions. They read from `PlayerState` and write into `Buffer`. No state mutation occurs during rendering. The visualizers work from samples that LibAVKit already decoded — they never touch FFmpeg or LibAVKit's decoding API themselves.

### Interaction Loop

Key handling is entirely within aux. LibAVKit is only called when a playback action is triggered (play, pause, stop, seek).

```
Key event                                    ┄┄┄ Tint
  │
  ▼
KeyHandler.handle(key, state, app)           ┄┄┄ aux
  │
  ├─ Help active?  → only ? and Escape handled
  ├─ Search active? → Escape/Enter/Tab/Backspace/char handled
  └─ Normal mode   → navigation, playback, visualizer, search, quit
  │
  ├─ UI actions (moveUp, focusLeft, ...)     ┄┄┄ aux (PlayerState only)
  └─ Playback actions (play, pause, ...)     ┄┄┄ aux → LibAVKit
  │
  ▼
Next frame renders updated state
```

### Playback Loop

When a track is played, aux calls LibAVKit's `AudioPlayer` API. From that point, decoding and audio output happen entirely within LibAVKit. The only data that flows back into aux is the `onSamples` callback (raw PCM for visualizers) and `onStateChange` (track completion). All three modes (TUI, file, STDIN) use `AudioPlayer` for playback — STDIN mode uses `AudioPlayer.open(path:inputFormat:)` with `"pipe:0"` as the path.

```
PlayerState.playTrack(track)                 ┄┄┄ aux
  │
  ├─ player.stop()                           ┄┄┄ LibAVKit
  ├─ player.open(url:)                       ┄┄┄ LibAVKit (FFmpeg opens file, reads headers)
  │  — or player.open(path:inputFormat:)     ┄┄┄ LibAVKit (FFmpeg opens pipe/path)
  ├─ player.play()                           ┄┄┄ LibAVKit (FFmpeg decodes on background thread)
  │
  ▼
AudioPlayer decode loop (background thread)  ┄┄┄ LibAVKit internals
  │
  ├─ FFmpeg decodes frames                   ┄┄┄ LibAVKit (CFFmpeg, not visible to aux)
  ├─ AVAudioEngineOutput schedules audio     ┄┄┄ LibAVKit → AVFoundation → speakers
  ├─ onSamples callback → SampleBuffer       ┄┄┄ LibAVKit → aux (raw PCM floats)
  └─ onStateChange(.completed)               ┄┄┄ LibAVKit → aux, on the main queue → next track
```

Metadata is read separately by callers when needed: file mode uses `MetadataReader().read(url:)` for header display, TUI mode reads metadata during library scanning via `LibraryIndex`. STDIN mode has no metadata (pipes don't carry tags).

## Models

### Album

Immutable value type. Groups tracks by artist and album name.

- `displayName` — `"Artist - Album"`, used for sidebar labels and search filtering
- `formatDescription` — codec/bit-depth/sample-rate from the first track (e.g. `"FLAC 16-bit/44.1kHz"`)
- `totalDuration` — sum of all track durations

### Track

Immutable value type. Built from a file URL and `AudioMetadata` (LibAVKit). Falls back to filename for title, "Unknown Artist" / "Unknown Album" when metadata is missing.

### LibraryIndex

Static utility. Scans a directory tree for files matching audio extensions (`flac`, `alac`, `wav`, `aiff`, `aif`, `wv`, `mp3`, `m4a`, `aac`, `opus`, `ogg`), reads metadata with `MetadataReader`, groups into albums sorted alphabetically.

### PlayerState

Central mutable state object for the TUI. Holds:

- **Selection**: `selectedAlbumIndex`, `selectedTrackIndex`, `focus` (`.sidebar` / `.trackList`)
- **Search**: `searchQuery`, `isSearching`, `filteredAlbumIndices`
- **Scroll**: `sidebarHScroll`, `trackListHScroll`
- **Playback**: `player` (AudioPlayer), `currentTrack`, `playingAlbum`, `upNext`, `playbackProgress`
- **Visualizer**: `visualizerMode` (`.spectrum` / `.spectrogram` / `.disc` / `.oscilloscope`), `isVisualizerExpanded`, `visualizer`, `sampleBuffer`
- **Artwork**: `artwork`, and `theme`, which takes its color from the cover of what is playing
- **UI**: `isShowingHelp`, `musicIconIndex` (animated icon cycling)

Navigation methods (`moveUp`, `moveDown`, `focusLeft`, `focusRight`) respect the current search filter. Playback methods (`playSelected`, `togglePlayPause`, `nextTrack`, `previousTrack`) delegate to `AudioPlayer`. Next and previous follow the album that is playing, not the one being looked at, and move the selection only if it was on the playing track. On completion the next track starts by itself.

### SampleBuffer

Thread-safe circular buffer (`NSLock`-guarded). The audio output tap writes samples at decode rate; `VisualizerFeed` reads from any point in it that has not been overwritten.

### VisualizerFeed

The tap hands over a tenth of a second of audio at a time, which drawn as it comes would move ten times a second. `VisualizerFeed` keeps its own place in the samples, moves it on by the time since the last frame, and stays a little behind the newest. From there it takes the waveform, the spectrum with its falloff and peaks, and fifteen spectrogram columns a second. The volume control is undone first, so that turning down does not flatten the picture.

The rate it moves at is that of the output device (`AVAudioEngineOutput.sampleRate`), not of the file.

### Artwork

Finds an album's cover (inside its first track, or a picture beside it), and decodes and measures it on a background queue. Until then, and where there is none, the album is drawn without.

## Rendering

### Layout

`PanelLayout` is the rows of panels, read from `--layout`, `~/.config/aux/layout` or the standard one. `PanelPlacer` turns it into rectangles: panels that are a few lines of text get just those, and the rest share what is left, two parts for lists and covers to one for visualizers. A cover takes only a square and gives the rest to its neighbor. The standard layout:

```
┌───────────────────────────┬─────────────┐
│  Library, or the selected │  Cover      │
│  album's tracks           │             │
├───────────────────────────┴─────────────┤
│  Visualizer (a third of the rest)       │
├─────────────────────────────────────────┤
│  Now playing (5 rows)                   │
└─────────────────────────────────────────┘
```

The library and the tracks share a pane, and the focus decides which is shown. The cover is left out where the list would get under 34 columns, and visualizers, then covers, in too few rows. A layout with no list has `PanelLayout.browsing` in its place while `isBrowserOpen`. With the visualizer expanded, it takes everything but five rows of now playing.

### SidebarRenderer

Each artist once, with their albums beneath, scrolled so that the selected album can be seen. The playing album has a music note. Respects horizontal scroll and the search filter.

### TrackListRenderer

The album, the artist, a line of details, and the tracks. The playing track has `▶` in place of its number.

### CoverRenderer

The selected album's cover, as large as fits. Each character shows two by four pixels in braille: the lighter ones are its dots, and the darker ones the color behind them. A note stands in for one that is missing or still being decoded.

### NowPlayingRenderer

Title; artist, album, year, genre and format; progress to an eighth of a character, times and volume, and the next track. In fewer rows it keeps the title, the progress and the times. Falls back to "No track playing" when idle.

### HelpOverlayRenderer

Centered modal listing all keyboard shortcuts. Rendered on top of existing content when `state.isShowingHelp` is true.

## Visualizers

### Oscilloscope (OscilloscopeRenderer)

Draws a real-time waveform using **Unicode Braille characters**. Each Braille cell encodes a 2x4 dot grid, giving 4x vertical resolution compared to one character per row.

Algorithm:
1. Take the waveform from `VisualizerFeed`
2. Downsample to display width using signed peak per column
3. Auto-normalize (scale so loudest peak fills ~80% of half-height, gain capped at 20x)
4. Map each peak to a vertical level across `height * 4` sub-positions
5. Set Braille dot bits for each column; fill gaps between adjacent columns for smooth lines

### Spectrum (SpectrumAnalyzer, SpectrumRenderer)

`SpectrumAnalyzer` turns a window of samples into 256 bands, evenly spaced by pitch from 40 Hz to 16 kHz:

1. Apply a Hann window and a forward FFT (Accelerate)
2. Take each band's loudest bin, or between two bins where the band is narrower than one
3. Convert to decibels, raised by 3 dB an octave, since music has less in the treble
4. Place it on a fixed 72 dB scale, so that quiet music looks quiet

`VisualizerFeed` lets bars rise at once and fall at a steady rate, and holds a peak for a moment before it falls. `SpectrumRenderer` draws both with partial blocks (`▁▂▃▄▅▆▇█`), and in a large area leaves gaps between bars and labels the pitches.

### Spectrogram (SpectrogramRenderer)

The same bands over time, a column for each fifteenth of a second, newest on the right. Each character is a half block, so it holds two pitches. The colors run from black through purple and orange to pale yellow, getting lighter all the way, so that lighter always means louder.

### Disc (DiscRenderer)

A record in Braille dots, turned by the position in the track at 33⅓ rpm, with a glint to show it turning. The label is the cover in half blocks, turned with it.

## Key Handling

`KeyHandler.handle` is a static dispatch function with three priority layers:

1. **Help overlay active** — only `?` and `Escape` pass through
2. **Search mode active** — captures all input for the search query
3. **Normal mode** — full keybinding table (vim-style navigation, playback controls, visualizer, search entry). While the visualizer has the whole window, keys for the lists do nothing

All key handlers call methods on `PlayerState` or `Application`. No rendering logic lives in the key handler.

## Theme

`PlayerTheme` conforms to Tint's `Theme` protocol. These are its colors without a cover. With one, they take the cover's hue and part of its saturation, and keep their lightness, so that text stays readable whatever the cover:

| Role | Color |
|------|-------|
| Primary text | `rgb(220, 210, 240)` — pale lavender |
| Secondary text | `rgb(150, 130, 180)` — muted purple |
| Accent | `rgb(180, 120, 255)` bold — bright purple |
| Highlight | white on `rgb(90, 40, 150)` bold — deep purple background |
| Border | `rgb(120, 90, 170)` |
| Status bar | `rgb(220, 210, 240)` on `rgb(40, 20, 60)` |
| Visualizer | `rgb(230, 180, 60)` — gold/amber |
| Error | `rgb(255, 100, 100)` bold — red |

## Threading

- **Main thread**: Tint event loop (rendering + key handling)
- **Audio decode thread**: LibAVKit's internal decode loop runs on a background queue
- **Audio tap**: `AVAudioEngineOutput.onSamples` fires on the audio thread; writes to `SampleBuffer` (NSLock-guarded)
- **Artwork queue**: finds and decodes covers, and hands them back on the main queue
- **Rendering reads** `SampleBuffer` and `PlayerState` — `PlayerState` is `@unchecked Sendable` (mutations happen only on the main thread, and LibAVKit's callbacks hop to it; reads during rendering are on the same thread)
