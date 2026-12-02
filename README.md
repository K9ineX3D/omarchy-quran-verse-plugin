# Quran Verse

![Quran Verse popup](preview.png)

An [Omarchy](https://omarchy.org) (Quattro shell) bar-widget plugin that shows
a Quran ayah in English, with its surah name and verse reference. Below the
ayah, after a divider, it shows a short motivational quote and the name of the
person who said it. Both change every hour, a passive preview appears on screen
when the new pair arrives, and a **New verse** button in the popup moves to the
next ayah immediately.

A book icon sits in the bar; clicking it opens a popup with the surah, verse
number, translation name, full ayah text, the quote and its author, and the
refresh button. Longer ayahs scroll.

The widget walks all **6,236 ayahs** in a fixed rotation: one per hour, no
repeats until the cycle completes after about 8.5 months. The text is fetched
from the free, keyless [AlQuran Cloud API](https://alquran.cloud/api) and
cached locally, so it only hits the network when the ayah changes.

The quote is bundled locally in `Quotes.js` — 180 short motivational quotes
from historical figures, writers, scientists, athletes and leaders. It changes
on the same hourly boundary as the ayah, stays stable across restarts, and
needs no second network request. The **New quote** button (or `q`) moves to the
next quote on its own; that manual offset is saved with the cache, so the quote
you picked survives a shell restart.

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

- **Left-click** the bar icon: toggle the popup with the current ayah and quote.
- **Middle-click**: show the next ayah.
- **New verse** button in the popup header: show the next ayah.
- **New quote** button below the quote: show the next quote without changing the ayah.
- **Right-click**: send the current ayah and quote as a desktop notification.
- With the popup open: `Esc` closes it, `r` shows the next ayah, `q` shows
  the next quote, `Tab`/`Shift+Tab` switches to the neighboring bar panel, and
  the mouse wheel scrolls long ayahs.

The ayah advances automatically within a minute of every clock hour, and its
quote changes with it. If the computer was asleep or the shell was not running,
it advances once when it comes back rather than skipping through the missed
hours.

When a live hour change brings a new ayah and quote, a passive preview card
appears next to the bar for 25 seconds. It never takes keyboard focus and never
blocks clicks, so it will not interrupt typing or swallow input in the
application underneath. Click the bar icon to open the full, scrollable popup.
The preview is skipped while the popup is already open, and on the other
monitors of a multi-monitor bar when they are not focused.

## Configuration

The plugin has two settings:

- `translation` — any English
  [AlQuran Cloud text edition](https://alquran.cloud/api) identifier. It
  defaults to `en.sahih` (Saheeh International). Other English editions include
  `en.asad`, `en.pickthall`, `en.yusufali`, and `en.arberry`; the API's edition
  list has the full set if you want something else.
- `autoShow` — show the passive hourly preview. Defaults to `true`; set it to
  `false` if you only want the bar reference and the popup.

Set them through the plugin's settings form in the Omarchy settings panel, or
directly in `~/.config/omarchy/shell.json` next to the plugin's bar entry:

```json
{ "id": "io.github.k9inex3d.quran-verse-of-the-day", "translation": "en.pickthall", "autoShow": true }
```

Changing the translation refetches the same ayah in the new edition. To move
the widget to a different bar section:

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

## How the next ayah is chosen

The cache stores a cursor — a 0-based index into the 6,236 ayahs. The widget
advances the cursor by a modular step that is coprime with the total, so every
ayah is visited exactly once per cycle. The step is taken once per observed
hour boundary and once per **New verse** click, and the cursor is saved with
the ayah text, so a restart resumes where the rotation left off.

A fresh install seeds the cursor from the current clock hour, so two installs
start at different places instead of always at Al-Faatiha 1:1.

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
