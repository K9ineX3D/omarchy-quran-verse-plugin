# Quran Verse of the Day

![Quran Verse of the Day popup](preview.png)

An [Omarchy](https://omarchy.org) (Quattro shell) bar-widget plugin that shows
one Quran ayah in English each day, with its surah name and verse reference.

A book icon sits in the bar; clicking it opens a popup with the day's surah,
verse number, translation name, and full ayah text. Longer ayahs scroll.

The widget walks all **6,236 ayahs** in a fixed rotation: one per day, no
repeats until the cycle completes after about 17 years. The selection is
deterministic — the same calendar date always resolves to the same ayah — and
the text is fetched from the free, keyless
[AlQuran Cloud API](https://alquran.cloud/api) and cached locally, so it only
hits the network once per day.

English only: this plugin does not display Arabic text.

## Installation

```sh
omarchy plugin add https://github.com/K9ineX3D/omarchy-quran-verse-plugin --enable
```

Or clone manually into your user plugins directory:

```sh
git clone https://github.com/K9ineX3D/omarchy-quran-verse-plugin \
  ~/.config/omarchy/plugins/io.github.k9inex3d.quran-verse-of-the-day
omarchy plugin enable io.github.k9inex3d.quran-verse-of-the-day
```

## Usage

- **Left-click** the bar icon: toggle the popup with today's ayah.
- **Middle-click**: force a refresh (ignores the daily cache).
- **Right-click**: send today's ayah as a desktop notification.
- With the popup open: `Esc` closes it, `r` refreshes, `Tab`/`Shift+Tab`
  switches to the neighboring bar panel, and the mouse wheel scrolls long
  ayahs.

## Configuration

The plugin has one setting, `translation` — any English
[AlQuran Cloud text edition](https://alquran.cloud/api) identifier. It defaults
to `en.sahih` (Saheeh International). Other English editions include
`en.asad`, `en.pickthall`, `en.yusufali`, and `en.arberry`; the API's edition
list has the full set if you want something else.

Set it through the plugin's settings form in the Omarchy settings panel, or
directly in `~/.config/omarchy/shell.json` next to the plugin's bar entry:

```json
{ "id": "io.github.k9inex3d.quran-verse-of-the-day", "translation": "en.pickthall" }
```

Changing the translation triggers an immediate refetch. To move the widget to a
different bar section:

```sh
omarchy bar move io.github.k9inex3d.quran-verse-of-the-day --section left
```

## Removal

```sh
omarchy plugin disable io.github.k9inex3d.quran-verse-of-the-day
omarchy plugin remove io.github.k9inex3d.quran-verse-of-the-day
```

This only removes the plugin's own directory under
`~/.config/omarchy/plugins/` and its entry in `shell.json`'s bar layout; it
does not touch any other Omarchy configuration. Its cache file at
`~/.local/state/omarchy/quran-verse-of-the-day.json` can be deleted manually if
you want to clear it too.

## How the daily ayah is chosen

`References.js` maps the local calendar date to one of the 6,236 ayahs with a
modular step that is coprime with the total, so every ayah is visited exactly
once per cycle. The day count uses the local date converted to a UTC day
number, which keeps the choice stable across daylight-saving changes.

## Dependencies

- Omarchy Quattro's shell plugin system (`omarchy-shell`).
- `curl`, invoked as a subprocess to fetch the ayah text.
- Network access to `api.alquran.cloud` (no API key required). If unreachable,
  the popup shows the last cached ayah (if any) with an error note.

The translation text is fetched at runtime and is not bundled with this
repository.

## Credits

Based on [SteveHNH/omarchy-bible-verse-plugin](https://github.com/SteveHNH/omarchy-bible-verse-plugin)
(MIT), reworked for the Quran.

## License

MIT — see [LICENSE](LICENSE).
