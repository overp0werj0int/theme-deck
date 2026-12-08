# MTG Theme Deck (`p0werj0int.mtg-theme-switcher`)

A Magic: The Gathering Arena style 3D card-deck theme switcher plugin for the Omarchy shell (`omarchy-shell`), inspired by Noctalia's Wallpaper Deck.

![MTG Theme Deck Preview](preview.png)

## Features

- **Magic: The Gathering Theme Cards**: Every installed built-in and user Omarchy theme is rendered as an MTG-style card with a tinted frame border, mana-identity gradient (`W` Plains, `U` Island, `B` Swamp, `R` Mountain, `G` Forest, `M` Multicolor Gold, `C` Relic Monochrome), accent pinline, serif title bar, mana cost pips, rounded wallpaper art window, type line with rarity set emblem, palette swatch matrix + italic flavor box, collector number, and a beveled Power/Toughness box (`contrast / wallpapers`).
- **3D MTG Arena Tabletop**: Angled GPU-accelerated playing table with symmetric opponent/player halves, library deck stacks, landscape wallpaper card wings that unstack on hover, orbiting mana orb rings at the midline borders, and an animated cast arc that dissolves the active opponent card in starlight.
- **Deck Box Selector & Filtering**: Click the library stack or press `Tab` to open the Deck Box overlay (`All Themes`, `User Themes`, `Favourites`), search by name/mana/hex (`/`), filter by hue with the Color Search popover (`C`), switch `All`/`Dark`/`Light` mode, or sort by `A-Z`, `Z-A`, `Colour`, `Contrast`, `Newest`, or `Oldest` (`S`).
- **Live Fullscreen Wallpaper Preview & Peek Mode**: Double-buffered crossfading fullscreen wallpaper preview behind the table, fit-mode cycling (`Cover`, `Contain`, `Stretch`), per-card wallpaper selection (click or `W` / `[` / `]`), and `Space` Peek mode to inspect the wallpaper unobstructed.
- **Bar Widget & IPC**: Includes an Omarchy bar widget (`󰘸`) and parameterless IPC target `p0werj0int.mtg-theme-switcher` (`open`, `close`, `toggle`, `rescan`).

## Installation

Install directly from GitHub or a local checkout:

```bash
omarchy plugin add https://github.com/overp0werj0int/theme-deck --enable
# or from a local clone:
omarchy plugin add /path/to/theme-deck --enable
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
| `C` | Open Deck Box overlay with Search by Color popover |
| `Tab` or Click Deck Stack | Open Deck Box selector overlay |
| `/` | Open Deck Box overlay and focus search input |
| `Esc` | Close overlay/popover/peek or close deck |
| Left Click (Card) | Focus flanking card, or cast centered card |
| Hover / Click (Wallpaper Wing) | Unstack and select a theme wallpaper |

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
- **Theme switching**: Casting a theme invokes Omarchy's own `omarchy-theme-set` (and `omarchy-theme-bg-set` when a non-default wallpaper is selected on the card).

## Removing

Remove the plugin cleanly with Omarchy's plugin manager:

```bash
omarchy plugin remove p0werj0int.mtg-theme-switcher
```

What persists after removal:
- `~/.local/state/mtg-theme-switcher/state.json` (your saved favourites and preferences; delete manually if you no longer want it).

## Tests

```bash
python3 tests/run_tests.py
node tests/test_deck_model.mjs
omarchy plugin validate .
```
