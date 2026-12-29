# aux

[![Swift 6.2+](https://img.shields.io/badge/Swift-6.2%2B-orange.svg)](https://swift.org)
[![macOS 14.4+](https://img.shields.io/badge/macOS-14.4%2B-blue.svg)](https://www.apple.com/macos)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)
[![SPM Compatible](https://img.shields.io/badge/SPM-Compatible-brightgreen.svg)](https://swift.org/package-manager)
[![Built with Claude](https://img.shields.io/badge/Built%20with-Claude-blueviolet)](https://claude.ai)

A terminal music player built on [LibAVKit](https://github.com/aalleato/libav-kit), [Tint](https://github.com/aalleato/tint) and [Dotterel](https://github.com/alleato-llc/dotterel). Browse your library, play tracks, and watch them as a spectrum, a spectrogram, a spinning disc or a waveform — all from the terminal.

![aux playing a track: an album's tracks and its cover, a spectrogram, and the details of what is playing below](docs/screenshot.png)

## Requirements

- macOS 14.4+
- Swift 6.2+
- FFmpeg development libraries (`brew install ffmpeg`)

## Installation

```bash
git clone https://github.com/alleato-llc/aux.git
cd aux
swift build
```

The binary is at `$(swift build --show-bin-path)/aux`.

## Usage

### TUI mode

Point aux at a directory to launch the interactive browser:

```bash
aux ~/Music
```

The TUI scans for audio files recursively, groups them by album, and lists them by artist, beside the cover of the one selected. `Enter` opens an album's tracks in place of the list, and `h` goes back. Below are the visualizer and the details of what is playing, each across the whole window. A narrow window leaves out the cover, and a short one the visualizer.

The interface takes its color from the cover of the album that is playing. aux looks for a picture inside the album's first track, then for `cover`, `folder`, `front` or `album` (`.jpg`, `.jpeg` or `.png`) beside it. Covers need a terminal with 24-bit color.

`v` changes the visualizer and `f` gives it the whole window:

| Visualizer | Shows |
|------------|-------|
| Spectrum | Loudness by pitch, with marks where each bar has just been |
| Spectrogram | The spectrum over time, brighter where it is louder |
| Disc | A record turning at 33⅓ rpm, with the cover as its label |
| Scope | The waveform |

### File mode

Play a single file with metadata display and progress:

```bash
aux song.flac
aux --volume 0.5 song.mp3
```

### STDIN mode

Pipe audio through a decoder. Requires `--format` since the codec can't be detected from a pipe:

```bash
cat song.opus | aux --format opus -
ffmpeg -i input.wav -f flac - 2>/dev/null | aux --format flac -
```

### Options

| Option | Default | Description |
|--------|---------|-------------|
| `--volume` | 1.0 | Playback volume (0.0-1.0) |
| `--format` | - | Format hint for STDIN (`flac`, `mp3`, `opus`, etc.) |

## Keyboard Shortcuts

| Key | Action |
|-----|--------|
| `j` / `k` | Move down / up |
| `h` / `l` | Library / the album's tracks |
| `Tab` | Switch between them |
| `Enter` | Open album / play track |
| `Space` / `p` | Play / pause |
| `n` / `b` | Next / previous track |
| `,` / `.` | Back / forward 5 seconds |
| `<` / `>` | Back / forward 30 seconds |
| `-` / `+` | Volume down / up |
| `/` | Search albums |
| `c` | Clear filter |
| `v` | Cycle visualizer (spectrogram / disc / scope / spectrum) |
| `f` | Visualizer in the full window; `f` or `Esc` to leave |
| `Left` / `Right` | Scroll pane horizontally |
| `0` | Reset scroll |
| `?` | Toggle help overlay |
| `q` | Quit |

## Supported Formats

Lossless: FLAC, ALAC, WAV, AIFF, WavPack
Lossy: MP3, AAC, Opus, Vorbis

## Testing

aux uses [PickleKit](https://github.com/alleato-llc/pickle-kit) (a Swift-native Cucumber/BDD framework) to test the TUI through its state machine. Feature files live at the project root in `Features/`:

```gherkin
# Features/search.feature
Scenario: Search filters albums by name
  Given a library with 3 albums of 3 tracks each
  And I am in search mode
  When I type "Album 1"
  Then 1 album is visible
```

Tests drive `KeyHandler.handle()` with key events and assert on `PlayerState` properties. Renderers are pure functions of state, so scenarios need no terminal. What the screen looks like at different sizes is covered by `ScreenTests`.

```bash
swift test                        # run all tests
swift test --filter AuxBDDTests   # run only BDD scenarios
PICKLE_REPORT=1 swift test        # generate HTML report at pickle-report.html
```

See [docs/testing/BDD.md](docs/testing/BDD.md) for the full testing guide and [docs/testing/PHILOSOPHY.md](docs/testing/PHILOSOPHY.md) for design decisions.

## Architecture

See [docs/architecture.md](docs/architecture.md) for a detailed design overview covering the rendering pipeline, data flow, models, and visualizer internals.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md).

## License

MIT. See [LICENSE](LICENSE).

Note: This project links against FFmpeg via LibAVKit, which is licensed under LGPL 2.1+ (or GPL depending on configuration). Ensure your FFmpeg build and usage comply with its license terms.
