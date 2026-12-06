# MTG Theme Deck (`p0werj0int.mtg-theme-switcher`)

A Magic: The Gathering style 3D card-deck theme switcher plugin for the Omarchy shell (`omarchy-shell`), inspired by Noctalia's Wallpaper Deck.

![MTG Theme Deck Preview](preview.png)

## Features

- **Magic: The Gathering Theme Cards**: Every installed built-in, user, and forged Omarchy theme is rendered as an MTG-style card with a black border, mana-identity gradient frame (`W` Plains, `U` Island, `B` Swamp, `R` Mountain, `G` Forest, `M` Multicolor Gold, `C` Relic Monochrome), accent pinline, serif title bar, mana cost pips, framed wallpaper art window, type line with rarity set emblem, palette swatch matrix + italic flavor box, holofoil oval stamp on active/favourited themes, collector number, and a beveled Power/Toughness box (`contrast / wallpapers`).
- **Tiered 3D Coverflow Deck**: Smooth GPU-accelerated layered fan using a fixed 15-slot ring buffer, floating center card animation (respects `omarchy toggle animations`), mouse wheel scrolling, and keyboard navigation.
- **Live Fullscreen Wallpaper Preview & Peek Mode**: Double-buffered crossfading fullscreen preview behind the deck, fit-mode cycling (`Cover`, `Contain`, `Stretch`), per-card wallpaper cycling (`W` / `[` / `]`), and `Space` Peek mode to inspect the wallpaper unobstructed.
- **Interactive Chromatic Hue Spectrum**: Edge-to-edge spectrum ribbon below the top bar showing where themes sit by hue; click or drag anywhere along the ribbon to jump directly to matching themes.
- **Search by Color & Text Filter**: Filter by name, slug, mana identity, or hex via `/`, or open the Color Search popover (`C`) to match themes against a target swatch or hex color with configurable hue tolerance (`Strict`, `Balanced`, `Broad`).
- **Tabs, Mode Filter, Sorting, Favourites & Shuffle**: Switch between `All`, `Built-In`, `User`, and `Favourites` (`Tab`), filter `All`/`Dark`/`Light`, sort by `A-Z`, `Z-A`, `Colour`, `Contrast`, `Newest`, or `Oldest` (`S`), favourite cards (`F`), or draw a random card (`R`).
- **Forge Custom Theme Creator (`N`)**: Design a new Omarchy theme with a live MTG card preview, quick W/U/B/R/G mana presets, editable 9-color palette, and card artwork selector. Saved to `~/.config/omarchy/themes/<slug>/` and deletable only when owned by this plugin.
- **Bar Widget & IPC**: Includes an Omarchy bar widget (`󰘸`) and parameterless IPC target `p0werj0int.mtg-theme-switcher` (`open`, `close`, `toggle`, `rescan`).

## Installation

Install directly from a local checkout or repository:

```bash
omarchy plugin add /path/to/mtg-theme-switcher --enable
```

Optional Hyprland keybinding (add to `~/.config/hypr/bindings.lua` or your keybinds config):

```bash
omarchy-shell shell toggle p0werj0int.mtg-theme-switcher
```

## Controls & Keybindings

| Key / Gesture | Action |
|---|---|
| `←` / `→` or `h` / `l` | Browse cards left / right |
| Mouse Wheel | Step through the deck smoothly |
| `↑` / `↓` or `j` / `k` or `u` / `d` or `Page_Up` / `Page_Down` | Jump 5 cards backward / forward |
| `Home` / `End` | Jump to first / last card |
| `Enter` / `Return` | Cast (apply) selected theme (and chosen card wallpaper) |
| `Space` or `P` | Toggle Peek mode |
| `V` | Cycle preview fit (`cover` → `contain` → `stretch`) |
| `W` or `[` / `]` | Cycle wallpapers within the focused theme |
| `F` or Right-Click Card | Toggle Favourite on focused theme |
| `S` | Cycle sort mode (`A-Z`, `Z-A`, `Colour`, `Contrast`, `Newest`, `Oldest`) |
| `R` | Jump to a random theme card |
| `C` | Toggle Search by Color popover |
| `N` | Open Forge Custom Theme creator modal |
| `Tab` | Cycle source tab (`All` → `Built-In` → `User` → `Favourites`) |
| `/` | Focus search input |
| `Esc` | Close modal/popover/peek, clear active filter, or close deck |
| Left Click (Card) | Focus flanking card, or cast centered card |
| Click / Drag (Spectrum Ribbon) | Jump directly to themes at that hue |

## IPC Interface

```bash
omarchy-shell shell toggle p0werj0int.mtg-theme-switcher
omarchy-shell shell summon p0werj0int.mtg-theme-switcher
omarchy-shell shell hide p0werj0int.mtg-theme-switcher
omarchy-shell p0werj0int.mtg-theme-switcher rescan
```

## Privacy, Network & Files Written

- **Network**: None. This plugin makes zero network requests and loads only local files from Omarchy's theme directories.
- **State file**: `~/.local/state/mtg-theme-switcher/state.json` (mode `0600` in a `0700` directory) stores favourites, sort order, preview fit, mode filter, and tab preference.
- **Forged themes**: Themes created via the Forge modal are written to `~/.config/omarchy/themes/<slug>/` (`colors.toml`, `backgrounds/`, and `.mtg-theme-deck-created`).
- **Theme switching**: Casting a theme invokes Omarchy's own `omarchy-theme-set` (and `omarchy-theme-bg-set` when a non-default wallpaper is selected on the card).

## Removing

Remove the plugin cleanly with Omarchy's plugin manager:

```bash
omarchy plugin remove p0werj0int.mtg-theme-switcher
```

What persists after removal:
- `~/.local/state/mtg-theme-switcher/state.json` (your saved favourites and preferences; delete manually if you no longer want it).
- Any custom themes you forged in `~/.config/omarchy/themes/<slug>/` remain installed as standard Omarchy themes so your desktop theme is not disrupted.

## Tests

```bash
python3 tests/run_tests.py
node tests/test_deck_model.mjs
omarchy plugin validate .
```
