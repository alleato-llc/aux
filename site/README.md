# site

The landing page: a static Astro site.

```bash
npm ci
npm run dev        # http://localhost:4321
npm run build      # writes dist/
```

It shares its framework, palette, structure and class names with the sibling sites
(`loblolly`, `dorado`, `katydid`, `seize`). `global.css` carries their palette value for
value; if theirs changes, change it here too.

| Path | What it is |
|---|---|
| `src/pages/index.astro` | The page |
| `src/components/Terminal.astro` | A picture of aux |
| `src/components/Recordings.astro` | Plays the pictures that move, and the pause button |
| `src/captures/` | The pictures. Generated |
| `scripts/captures.py` | Makes them |
| `scripts/library.py` | The made-up library in them |

## The pictures

aux draws them itself. Make them again after a visible change:

```bash
site/scripts/captures.py      # needs ffmpeg
```

It runs `Tests/auxTests/SiteCaptures.swift`, which has the list of them and draws each
without a terminal. Nothing is heard. The library is made up, with a generated tune, so
nobody's music or covers are on the page. Don't use a real one.

What file mode prints is the exception, since it has to be played: mute your Mac, run
`swift build`, and then `site/scripts/captures.py --file` (needs tmux).

## Keeping it true

The keys repeat `KeyHandler.swift`, and the formats and panels the root README. Nothing checks
either, so update them here when they change.

## Deploying

A push to `main` that touches `site/` deploys it to <https://aux.alleato.dev>:
`.github/workflows/deploy-site.yml` runs `salpa deploy`, as set up in the root
`salpa.yaml`. The host is `projects/aux` in `nycjv321-infrastructure`.
