#!/usr/bin/python3 -I
"""Descriptor-bound backend helper for p0werj0int.mtg-theme-switcher.

Subcommands:
  scan          Scan built-in and user Omarchy themes + persisted plugin state.
  save-state    Persist bounded JSON state atomically (0600) from stdin.
  create-theme  Create a user theme in ~/.config/omarchy/themes/<slug> from stdin JSON.
  delete-theme  Delete a plugin-created theme (requires ownership marker) by slug.
  apply         Apply a validated theme slug (and optional wallpaper inside that theme).
"""

import colorsys
import json
import math
import os
import pwd
import re
import secrets
import shutil
import stat
import subprocess
import sys

MAX_CONFIG_BYTES = 65536
MAX_STATE_BYTES = 65536
MAX_THEMES = 256
MAX_WALLPAPERS_PER_THEME = 32
MAX_WALLPAPER_COPY_BYTES = 32 * 1024 * 1024
STATE_DIR_PARTS = (".local", "state", "mtg-theme-switcher")
STATE_FILENAME = "state.json"
CREATED_MARKER = ".mtg-theme-deck-created"

IMAGE_EXTS = (".png", ".jpg", ".jpeg", ".webp", ".bmp")
HEX_RE = re.compile(r"^#[0-9A-Fa-f]{6}$")
SLUG_RE = re.compile(r"^[A-Za-z0-9][A-Za-z0-9._-]{0,63}$")
DIR_COMPONENT_RE = re.compile(r"^[A-Za-z0-9._-]{1,64}$")
CREATE_SLUG_RE = re.compile(r"^[a-z0-9][a-z0-9-]{0,47}$")
TOML_HEX_RE = re.compile(
    r'^\s*([A-Za-z0-9_-]+)\s*=\s*(?:"(#[0-9A-Fa-f]{6})"|\'(#[0-9A-Fa-f]{6})\'|(#[0-9A-Fa-f]{6}))(?:\s*(?:#.*)?$)'
)
TOML_MODE_RE = re.compile(r'^\s*mode\s*=\s*["\'](dark|light)["\'](?:\s*(?:#.*)?$)', re.I)
ALACRITTY_HEX_RE = re.compile(
    r'^\s*(background|foreground|black|red|green|yellow|blue|magenta|cyan|white)\s*=\s*["\'](#[0-9A-Fa-f]{6}|0x[0-9A-Fa-f]{6})["\']',
    re.I,
)
GHOSTTY_KV_RE = re.compile(
    r"^\s*(background|foreground|palette)\s*=\s*(?:(\d+)\s*=\s*)?(#[0-9A-Fa-f]{6}|[0-9A-Fa-f]{6})\s*$",
    re.I,
)

DEFAULT_DARK_COLORS = {
    "background": "#161822",
    "surface": "#222638",
    "foreground": "#d4d8ec",
    "muted": "#5c6482",
    "accent": "#7aa2f7",
    "red": "#f7768e",
    "yellow": "#e0af68",
    "green": "#9ece6a",
    "cyan": "#449dab",
    "blue": "#7aa2f7",
    "magenta": "#ad8ee6",
}

DEFAULT_LIGHT_COLORS = {
    "background": "#f2efe9",
    "surface": "#e4dfd5",
    "foreground": "#2c2a29",
    "muted": "#7a746c",
    "accent": "#3b6ea5",
    "red": "#c0392b",
    "yellow": "#b57c16",
    "green": "#3a7d44",
    "cyan": "#1d7a8a",
    "blue": "#3b6ea5",
    "magenta": "#824b9e",
}

DEFAULT_STATE = {
    "favourites": [],
    "sortMode": "name_asc",
    "previewFit": "cover",
    "modeFilter": "all",
    "sourceTab": "all",
    "animateCard": True,
}

VALID_SORT_MODES = ("name_asc", "name_desc", "colour", "contrast", "newest", "oldest")
VALID_PREVIEW_FITS = ("cover", "contain", "stretch")
VALID_MODE_FILTERS = ("all", "dark", "light")
VALID_SOURCE_TABS = ("all", "builtin", "user", "favourites")


def get_home_dir():
    """Return user's home directory, preferring HOME when running inside omabox."""
    pw_dir = pwd.getpwuid(os.geteuid()).pw_dir
    env_home = os.environ.get("HOME", "")
    # Allow omabox / test HOME isolation when it points to an owned real directory.
    if env_home and os.path.isabs(env_home):
        try:
            st = os.stat(env_home)
            if stat.S_ISDIR(st.st_mode) and st.st_uid == os.geteuid():
                return env_home
        except OSError:
            pass
    return pw_dir


def get_omarchy_path():
    env_path = os.environ.get("OMARCHY_PATH", "/usr/share/omarchy")
    if env_path and os.path.isabs(env_path) and os.path.isdir(env_path):
        return env_path
    return "/usr/share/omarchy"


def ok_component(name):
    return bool(SLUG_RE.fullmatch(name)) and name not in (".", "..") and ".." not in name


def ok_dir_component(name):
    return bool(DIR_COMPONENT_RE.fullmatch(name)) and name not in (".", "..") and ".." not in name


def open_dir_chain(base_dir, parts, create=False, mode_leaf=0o700, require_owner=True):
    """Walk from base_dir with held O_NOFOLLOW descriptors."""
    if not all(ok_dir_component(p) for p in parts):
        raise PermissionError("invalid directory component")
    fd = os.open(base_dir, os.O_RDONLY | os.O_DIRECTORY | os.O_CLOEXEC)
    try:
        for i, name in enumerate(parts):
            try:
                nfd = os.open(
                    name,
                    os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW | os.O_CLOEXEC,
                    dir_fd=fd,
                )
            except FileNotFoundError:
                if not create:
                    raise
                try:
                    os.mkdir(name, mode_leaf if i == len(parts) - 1 else 0o755, dir_fd=fd)
                except FileExistsError:
                    pass
                nfd = os.open(
                    name,
                    os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW | os.O_CLOEXEC,
                    dir_fd=fd,
                )
            os.close(fd)
            fd = nfd
            st = os.fstat(fd)
            if not stat.S_ISDIR(st.st_mode):
                raise PermissionError(f"not a directory: {name}")
            if require_owner and st.st_uid != os.geteuid():
                raise PermissionError(f"untrusted directory owner: {name}")
            if create and i == len(parts) - 1 and mode_leaf == 0o700 and (st.st_mode & 0o077):
                os.fchmod(fd, 0o700)
        return fd
    except BaseException:
        os.close(fd)
        raise


def read_bounded_fd(dirfd, name, max_bytes=MAX_CONFIG_BYTES, strict_private=False, follow_symlink=False):
    flags = os.O_RDONLY | os.O_NONBLOCK | os.O_CLOEXEC
    if not follow_symlink:
        flags |= os.O_NOFOLLOW
    try:
        fd = os.open(name, flags, dir_fd=dirfd)
    except FileNotFoundError:
        return None
    except OSError:
        return None
    try:
        st = os.fstat(fd)
        if not stat.S_ISREG(st.st_mode) or st.st_size > max_bytes:
            return None
        if strict_private:
            if st.st_uid != os.geteuid() or st.st_nlink != 1 or (st.st_mode & 0o077):
                raise PermissionError("refusing non-private state file")
        os.set_blocking(fd, True)
        chunks = []
        total = 0
        while total <= max_bytes:
            chunk = os.read(fd, min(16384, max_bytes + 1 - total))
            if not chunk:
                break
            chunks.append(chunk)
            total += len(chunk)
        if total > max_bytes:
            return None
        return b"".join(chunks)
    finally:
        os.close(fd)


def write_atomic_fd(dirfd, name, data, mode=0o600, max_bytes=MAX_STATE_BYTES):
    if len(data) > max_bytes:
        raise ValueError("payload exceeds size limit")
    tmp = f".{name}.{secrets.token_hex(8)}.tmp"
    fd = os.open(
        tmp,
        os.O_WRONLY | os.O_CREAT | os.O_EXCL | os.O_NOFOLLOW | os.O_CLOEXEC,
        mode,
        dir_fd=dirfd,
    )
    try:
        os.fchmod(fd, mode)
        view = memoryview(data)
        while view:
            n = os.write(fd, view)
            view = view[n:]
        os.fsync(fd)
        os.rename(tmp, name, src_dir_fd=dirfd, dst_dir_fd=dirfd)
        os.fsync(dirfd)
    except BaseException:
        try:
            os.unlink(tmp, dir_fd=dirfd)
        except OSError:
            pass
        raise
    finally:
        os.close(fd)


def hex_to_rgb(hex_str):
    h = hex_str.lstrip("#")
    return int(h[0:2], 16) / 255.0, int(h[2:4], 16) / 255.0, int(h[4:6], 16) / 255.0


def rgb_to_hex(r, g, b):
    ri = max(0, min(255, int(round(r * 255))))
    gi = max(0, min(255, int(round(g * 255))))
    bi = max(0, min(255, int(round(b * 255))))
    return f"#{ri:02x}{gi:02x}{bi:02x}"


def relative_luminance(hex_str):
    r, g, b = hex_to_rgb(hex_str)

    def lin(c):
        return c / 12.92 if c <= 0.03928 else ((c + 0.055) / 1.055) ** 2.4

    return 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b)


def contrast_ratio(hex_a, hex_b):
    la = relative_luminance(hex_a)
    lb = relative_luminance(hex_b)
    hi, lo = max(la, lb), min(la, lb)
    return round((hi + 0.05) / (lo + 0.05), 1)


def mix_hex(hex_a, hex_b, t):
    ra, ga, ba = hex_to_rgb(hex_a)
    rb, gb, bb = hex_to_rgb(hex_b)
    return rgb_to_hex(ra + (rb - ra) * t, ga + (gb - ga) * t, ba + (bb - ba) * t)


def hex_to_hsl(hex_str):
    r, g, b = hex_to_rgb(hex_str)
    h, l, s = colorsys.rgb_to_hls(r, g, b)
    return int(round(h * 360)) % 360, round(s, 3), round(l, 3)


def slug_to_display_name(slug):
    parts = [p for p in re.split(r"[-_]+", slug) if p]
    return " ".join(p[:1].upper() + p[1:] for p in parts) if parts else slug


def parse_colors_toml(text):
    named = {}
    explicit_mode = None
    for line in text.splitlines():
        mm = TOML_MODE_RE.match(line)
        if mm:
            explicit_mode = mm.group(1).lower()
            continue
        m = TOML_HEX_RE.match(line)
        if m:
            key = m.group(1).lower()
            val = (m.group(2) or m.group(3) or m.group(4)).lower()
            named[key] = val
    return named, explicit_mode


def parse_alacritty_fallback(text):
    named = {}
    for line in text.splitlines():
        m = ALACRITTY_HEX_RE.match(line)
        if m:
            key = m.group(1).lower()
            val = m.group(2).lower()
            if val.startswith("0x"):
                val = "#" + val[2:]
            if key not in named:
                named[key] = val
    return named


def parse_ghostty_fallback(text):
    named = {}
    idx_map = {
        "0": "color0",
        "1": "red",
        "2": "green",
        "3": "yellow",
        "4": "blue",
        "5": "magenta",
        "6": "cyan",
        "7": "color7",
        "8": "muted",
    }
    for line in text.splitlines():
        m = GHOSTTY_KV_RE.match(line)
        if not m:
            continue
        key = m.group(1).lower()
        idx = m.group(2)
        val = m.group(3).lower()
        if not val.startswith("#"):
            val = "#" + val
        if key in ("background", "foreground"):
            named[key] = val
        elif key == "palette" and idx in idx_map:
            named[idx_map[idx]] = val
    return named


def normalize_palette(raw_named, explicit_mode, has_light_file):
    def pick(*keys):
        for k in keys:
            v = raw_named.get(k)
            if v and HEX_RE.fullmatch(v):
                return v.lower()
        return None

    bg = pick("background", "bg", "base00", "color0")
    fg = pick("foreground", "fg", "base05", "color7", "white")

    if explicit_mode in ("dark", "light"):
        mode = explicit_mode
    elif has_light_file:
        mode = "light"
    elif bg is not None:
        mode = "light" if relative_luminance(bg) > 0.38 else "dark"
    else:
        mode = "dark"

    defaults = DEFAULT_LIGHT_COLORS if mode == "light" else DEFAULT_DARK_COLORS
    bg = bg or defaults["background"]
    fg = fg or defaults["foreground"]
    surface = pick("lighter_background", "lighter_bg", "selection", "selection_background", "base01", "base02")
    if not surface:
        surface = mix_hex(bg, fg, 0.11 if mode == "dark" else 0.08)

    muted = pick("muted", "dark_foreground", "dark_fg", "base03", "color8")
    if not muted:
        muted = mix_hex(bg, fg, 0.45)

    red = pick("red", "color1", "base08", "bright_red", "color9") or defaults["red"]
    yellow = pick("yellow", "orange", "color3", "base0a", "base09", "bright_yellow") or defaults["yellow"]
    green = pick("green", "color2", "base0b", "bright_green", "color10") or defaults["green"]
    cyan = pick("cyan", "color6", "base0c", "bright_cyan", "color14") or defaults["cyan"]
    blue = pick("blue", "color4", "base0d", "bright_blue", "color12") or defaults["blue"]
    magenta = pick("magenta", "purple", "color5", "base0e", "bright_magenta", "color13") or defaults["magenta"]
    accent = pick("accent", "active_border_color", "hyprland_active_border", "splash_accent", "blue", "color4", "base0d") or blue

    return mode, {
        "background": bg,
        "surface": surface,
        "foreground": fg,
        "muted": muted,
        "accent": accent,
        "red": red,
        "yellow": yellow,
        "green": green,
        "cyan": cyan,
        "blue": blue,
        "magenta": magenta,
    }


def classify_hue_to_mana(h, s, l, mode="dark"):
    if s < 0.14:
        return "W" if l >= 0.62 else ("B" if l <= 0.28 else "C")
    if h < 24 or h >= 330:
        return "R"
    if 24 <= h < 66:
        if mode == "light":
            return "W"
        return "M" if l > 0.56 else "R"
    if 66 <= h < 178:
        return "G"
    if 178 <= h < 258:
        return "U"
    return "B"


def derive_mana_profile(mode, colors):
    accent = colors["accent"]
    ah, asat, alit = hex_to_hsl(accent)
    bg_lum = relative_luminance(colors["background"])

    # Determine dominant hue for chromatic sorting and spectrum ribbon
    if asat >= 0.14:
        dom_hue, dom_sat, dom_lit = ah, asat, alit
    else:
        best = None
        for key in ("blue", "red", "green", "cyan", "magenta", "yellow"):
            ch, cs, cl = hex_to_hsl(colors[key])
            if best is None or cs > best[1]:
                best = (ch, cs, cl)
        if best and best[1] >= 0.18:
            dom_hue, dom_sat, dom_lit = best
        else:
            dom_hue, dom_sat, dom_lit = -1, asat, alit

    # Classify primary MTG mana identity
    if dom_hue == -1:
        if mode == "light":
            identity = "W"
        elif bg_lum < 0.04:
            identity = "B"
        else:
            identity = "C"
    else:
        accent_mana = classify_hue_to_mana(ah, asat, alit, mode)
        if mode == "light" and asat < 0.48:
            identity = "W"
        elif mode == "dark" and bg_lum < 0.015 and asat < 0.45:
            identity = "B"
        elif asat < 0.20:
            identity = "C"
        else:
            distinct_strong = set()
            for key in ("accent", "red", "yellow", "green", "cyan", "blue", "magenta"):
                ch, cs, cl = hex_to_hsl(colors[key])
                if cs >= 0.45 and 0.25 <= cl <= 0.80:
                    distinct_strong.add(classify_hue_to_mana(ch, cs, cl))
            if len(distinct_strong) >= 4 and (ah >= 275 or (32 <= ah <= 68)):
                identity = "M"
            else:
                identity = accent_mana

    mana_labels = {
        "W": ("Plains · Ivory", "Radiant parchment and crisp daylight clarity."),
        "U": ("Island · Arcane", "Deep tides, luminous indigo, and focused thought."),
        "B": ("Swamp · Obsidian", "Shadowed lacquer etched with midnight ink."),
        "R": ("Mountain · Ember", "Forged warmth, volcanic glow, and bold sparks."),
        "G": ("Forest · Canopy", "Mossy timber, organic calm, and wild verdant tones."),
        "M": ("Prism · Multicolor", "Chromatic guilds woven into a vivid spectrum."),
        "C": ("Relic · Monochrome", "Precision steel, neutral contrast, pure signal."),
    }
    label, flavor = mana_labels[identity]

    # Build 3-4 signature mana pips from the theme's most distinct palette roles
    pip_order = ["accent", "red", "green", "blue", "yellow", "magenta", "cyan"]
    pips = []
    pip_colors = []
    seen_hex = set()
    for key in pip_order:
        hx = colors[key]
        if hx in seen_hex:
            continue
        seen_hex.add(hx)
        ch, cs, cl = hex_to_hsl(hx)
        sym = classify_hue_to_mana(ch, cs, cl)
        pips.append(sym)
        pip_colors.append(hx)
        if len(pip_colors) >= 4:
            break

    return dom_hue, dom_sat, dom_lit, {
        "identity": identity,
        "pips": pips,
        "pipColors": pip_colors,
        "label": label,
        "flavor": flavor,
    }


def list_theme_images(theme_dir_fd, theme_path):
    wallpapers = []
    fallback_logo = []
    preview = ""

    # Check top-level preview.*
    try:
        entries = sorted(os.listdir(theme_dir_fd))
    except OSError:
        entries = []

    for entry in entries:
        low = entry.lower()
        if low.startswith("preview.") and low.endswith(IMAGE_EXTS):
            try:
                st = os.stat(entry, dir_fd=theme_dir_fd, follow_symlinks=False)
                if stat.S_ISREG(st.st_mode) and st.st_size > 0:
                    preview = os.path.join(theme_path, entry)
                    break
            except OSError:
                pass

    # Check backgrounds/
    bg_fd = None
    try:
        bg_fd = os.open(
            "backgrounds",
            os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW | os.O_CLOEXEC,
            dir_fd=theme_dir_fd,
        )
        bg_entries = sorted(os.listdir(bg_fd))
        for entry in bg_entries:
            if len(wallpapers) + len(fallback_logo) >= MAX_WALLPAPERS_PER_THEME:
                break
            low = entry.lower()
            if not low.endswith(IMAGE_EXTS):
                continue
            try:
                st = os.stat(entry, dir_fd=bg_fd, follow_symlinks=False)
                if not stat.S_ISREG(st.st_mode) or st.st_size <= 0:
                    continue
            except OSError:
                continue
            full_path = os.path.join(theme_path, "backgrounds", entry)
            if low == "omarchy.webp" or st.st_size < 4096:
                fallback_logo.append(full_path)
            else:
                wallpapers.append(full_path)
    except OSError:
        pass
    finally:
        if bg_fd is not None:
            os.close(bg_fd)

    wallpapers.extend(fallback_logo)
    if not wallpapers and preview:
        wallpapers.append(preview)
    if not preview and wallpapers:
        preview = wallpapers[0]

    return wallpapers, preview


def read_current_theme_slug(home_dir):
    try:
        dirfd = open_dir_chain(home_dir, [".local", "state", "omarchy", "current"], create=False, require_owner=True)
    except OSError:
        return ""
    try:
        raw = read_bounded_fd(dirfd, "theme.name", max_bytes=256, strict_private=False, follow_symlink=False)
        if not raw:
            return ""
        slug = raw.decode("utf-8", "replace").strip()
        return slug if ok_component(slug) else ""
    finally:
        os.close(dirfd)


def sanitize_state(raw_obj):
    if not isinstance(raw_obj, dict):
        return dict(DEFAULT_STATE)
    favs = []
    if isinstance(raw_obj.get("favourites"), list):
        for item in raw_obj["favourites"][:MAX_THEMES]:
            if isinstance(item, str) and ok_component(item) and item not in favs:
                favs.append(item)
    sort_mode = raw_obj.get("sortMode", "name_asc")
    if sort_mode not in VALID_SORT_MODES:
        sort_mode = "name_asc"
    preview_fit = raw_obj.get("previewFit", "cover")
    if preview_fit not in VALID_PREVIEW_FITS:
        preview_fit = "cover"
    mode_filter = raw_obj.get("modeFilter", "all")
    if mode_filter not in VALID_MODE_FILTERS:
        mode_filter = "all"
    source_tab = raw_obj.get("sourceTab", "all")
    if source_tab not in VALID_SOURCE_TABS:
        source_tab = "all"
    animate_card = bool(raw_obj.get("animateCard", True))
    return {
        "favourites": favs,
        "sortMode": sort_mode,
        "previewFit": preview_fit,
        "modeFilter": mode_filter,
        "sourceTab": source_tab,
        "animateCard": animate_card,
    }


def load_plugin_state(home_dir):
    try:
        dirfd = open_dir_chain(home_dir, STATE_DIR_PARTS, create=False, require_owner=True)
    except FileNotFoundError:
        return dict(DEFAULT_STATE)
    except OSError:
        return dict(DEFAULT_STATE)
    try:
        raw = read_bounded_fd(dirfd, STATE_FILENAME, max_bytes=MAX_STATE_BYTES, strict_private=True)
        if not raw:
            return dict(DEFAULT_STATE)
        return sanitize_state(json.loads(raw.decode("utf-8", "strict")))
    except (OSError, ValueError, PermissionError):
        return dict(DEFAULT_STATE)
    finally:
        os.close(dirfd)


def scan_theme_dir(base_dir, source_kind, seen_slugs, out_themes, require_owner=False):
    if not os.path.isdir(base_dir):
        return
    try:
        base_fd = os.open(base_dir, os.O_RDONLY | os.O_DIRECTORY | os.O_CLOEXEC)
    except OSError:
        return
    try:
        names = sorted(os.listdir(base_fd))
        for slug in names:
            if len(out_themes) >= MAX_THEMES:
                break
            if slug in seen_slugs or not ok_component(slug):
                continue
            theme_fd = None
            try:
                # Allow symlinked theme folders in ~/.config/omarchy/themes only if they resolve to a real directory
                flags = os.O_RDONLY | os.O_DIRECTORY | os.O_CLOEXEC
                if source_kind == "builtin":
                    flags |= os.O_NOFOLLOW
                theme_fd = os.open(slug, flags, dir_fd=base_fd)
                st = os.fstat(theme_fd)
                if not stat.S_ISDIR(st.st_mode):
                    continue
                if require_owner and st.st_uid != os.geteuid():
                    continue
                # Skip hardware-restricted built-in themes if hardware marker exists
                if source_kind == "builtin":
                    try:
                        os.stat("hardware", dir_fd=theme_fd, follow_symlinks=False)
                        continue
                    except FileNotFoundError:
                        pass

                theme_path = os.path.join(base_dir, slug)
                raw_named = {}
                explicit_mode = None
                ct = read_bounded_fd(theme_fd, "colors.toml", MAX_CONFIG_BYTES)
                if ct:
                    raw_named, explicit_mode = parse_colors_toml(ct.decode("utf-8", "replace"))
                else:
                    ala = read_bounded_fd(theme_fd, "alacritty.toml", MAX_CONFIG_BYTES)
                    if ala:
                        raw_named = parse_alacritty_fallback(ala.decode("utf-8", "replace"))
                    else:
                        gho = read_bounded_fd(theme_fd, "ghostty.conf", MAX_CONFIG_BYTES)
                        if gho:
                            raw_named = parse_ghostty_fallback(gho.decode("utf-8", "replace"))

                has_light_file = False
                try:
                    os.stat("light.mode", dir_fd=theme_fd, follow_symlinks=False)
                    has_light_file = True
                except FileNotFoundError:
                    pass

                is_plugin_created = False
                if source_kind == "user":
                    try:
                        mst = os.stat(CREATED_MARKER, dir_fd=theme_fd, follow_symlinks=False)
                        if stat.S_ISREG(mst.st_mode) and mst.st_uid == os.geteuid():
                            is_plugin_created = True
                    except FileNotFoundError:
                        pass

                mode, colors = normalize_palette(raw_named, explicit_mode, has_light_file)
                dom_hue, dom_sat, dom_lit, mana = derive_mana_profile(mode, colors)
                ratio = contrast_ratio(colors["foreground"], colors["background"])
                wallpapers, preview = list_theme_images(theme_fd, theme_path)

                seen_slugs.add(slug)
                out_themes.append({
                    "slug": slug,
                    "name": slug_to_display_name(slug),
                    "source": "custom" if is_plugin_created else source_kind,
                    "deletable": is_plugin_created,
                    "mode": mode,
                    "mtime": int(st.st_mtime),
                    "colors": colors,
                    "mana": mana,
                    "hue": dom_hue,
                    "saturation": dom_sat,
                    "lightness": dom_lit,
                    "contrast": ratio,
                    "wallpapers": wallpapers,
                    "preview": preview,
                })
            except OSError:
                continue
            finally:
                if theme_fd is not None:
                    os.close(theme_fd)
    finally:
        os.close(base_fd)


def cmd_scan():
    home_dir = get_home_dir()
    omarchy_path = get_omarchy_path()
    user_themes_dir = os.path.join(home_dir, ".config", "omarchy", "themes")
    builtin_themes_dir = os.path.join(omarchy_path, "themes")

    seen = set()
    themes = []
    # User themes take precedence over built-ins with the same slug, matching omarchy-theme-set
    scan_theme_dir(user_themes_dir, "user", seen, themes, require_owner=False)
    scan_theme_dir(builtin_themes_dir, "builtin", seen, themes, require_owner=False)
    themes.sort(key=lambda t: t["name"].lower())

    payload = {
        "version": 1,
        "currentTheme": read_current_theme_slug(home_dir),
        "state": load_plugin_state(home_dir),
        "themes": themes,
    }
    sys.stdout.write(json.dumps(payload, separators=(",", ":")))
    return 0


def cmd_save_state():
    home_dir = get_home_dir()
    raw = sys.stdin.buffer.read(MAX_STATE_BYTES + 1)
    if len(raw) > MAX_STATE_BYTES:
        sys.stderr.write("state payload too large\n")
        return 3
    try:
        parsed = json.loads(raw.decode("utf-8", "strict"))
    except (UnicodeDecodeError, ValueError):
        sys.stderr.write("invalid state json\n")
        return 2
    cleaned = sanitize_state(parsed)
    encoded = (json.dumps(cleaned, indent=2) + "\n").encode("utf-8")
    dirfd = open_dir_chain(home_dir, STATE_DIR_PARTS, create=True, mode_leaf=0o700, require_owner=True)
    try:
        write_atomic_fd(dirfd, STATE_FILENAME, encoded, mode=0o600, max_bytes=MAX_STATE_BYTES)
    finally:
        os.close(dirfd)
    sys.stdout.write('{"ok":true}')
    return 0


def build_colors_toml(mode, colors):
    bg = colors["background"]
    fg = colors["foreground"]
    accent = colors["accent"]
    dark_bg = mix_hex(bg, "#000000", 0.25 if mode == "dark" else 0.08)
    darker_bg = mix_hex(bg, "#000000", 0.42 if mode == "dark" else 0.14)
    lighter_bg = mix_hex(bg, fg, 0.12 if mode == "dark" else 0.07)
    selection = mix_hex(bg, accent, 0.28)
    muted = mix_hex(bg, fg, 0.42)
    dark_fg = mix_hex(bg, fg, 0.58)
    light_fg = mix_hex(fg, "#ffffff" if mode == "dark" else "#000000", 0.12)
    bright_fg = mix_hex(fg, "#ffffff" if mode == "dark" else "#000000", 0.24)

    def brighten(hx):
        return mix_hex(hx, "#ffffff" if mode == "dark" else "#000000", 0.18)

    lines = [
        f'mode = "{mode}"',
        "",
        f'accent = "{accent}"',
        f'selection = "{selection}"',
        f'muted = "{muted}"',
        "",
        f'splash_accent = "{accent}"',
        f'splash_foreground = "{bright_fg}"',
        "",
        f'background = "{bg}"',
        f'dark_background = "{dark_bg}"',
        f'darker_background = "{darker_bg}"',
        f'lighter_background = "{lighter_bg}"',
        "",
        f'foreground = "{fg}"',
        f'dark_foreground = "{dark_fg}"',
        f'light_foreground = "{light_fg}"',
        f'bright_foreground = "{bright_fg}"',
        "",
        f'red = "{colors["red"]}"',
        f'yellow = "{colors["yellow"]}"',
        f'orange = "{mix_hex(colors["red"], colors["yellow"], 0.5)}"',
        f'green = "{colors["green"]}"',
        f'cyan = "{colors["cyan"]}"',
        f'blue = "{colors["blue"]}"',
        f'magenta = "{colors["magenta"]}"',
        f'brown = "{mix_hex(colors["red"], colors["background"], 0.45)}"',
        "",
        f'bright_red = "{brighten(colors["red"])}"',
        f'bright_yellow = "{brighten(colors["yellow"])}"',
        f'bright_green = "{brighten(colors["green"])}"',
        f'bright_cyan = "{brighten(colors["cyan"])}"',
        f'bright_blue = "{brighten(colors["blue"])}"',
        f'bright_magenta = "{brighten(colors["magenta"])}"',
        "",
    ]
    return "\n".join(lines)


def copy_validated_wallpaper(src_path, dst_bg_fd):
    if not src_path or not isinstance(src_path, str):
        return False
    low = src_path.lower()
    ext = os.path.splitext(low)[1]
    if ext not in IMAGE_EXTS:
        return False
    real_src = os.path.realpath(src_path)
    home_dir = get_home_dir()
    omarchy_path = get_omarchy_path()
    allowed_roots = (
        os.path.realpath(os.path.join(home_dir, ".config", "omarchy", "themes")) + os.sep,
        os.path.realpath(os.path.join(omarchy_path, "themes")) + os.sep,
    )
    if not any(real_src.startswith(root) for root in allowed_roots):
        return False
    try:
        sfd = os.open(real_src, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK | os.O_CLOEXEC)
    except OSError:
        return False
    try:
        st = os.fstat(sfd)
        if not stat.S_ISREG(st.st_mode) or st.st_size <= 0 or st.st_size > MAX_WALLPAPER_COPY_BYTES:
            return False
        os.set_blocking(sfd, True)
        dst_name = "1-background" + ext
        tmp_name = f".bg.{secrets.token_hex(8)}.tmp"
        dfd = os.open(
            tmp_name,
            os.O_WRONLY | os.O_CREAT | os.O_EXCL | os.O_NOFOLLOW | os.O_CLOEXEC,
            0o644,
            dir_fd=dst_bg_fd,
        )
        try:
            total = 0
            while True:
                buf = os.read(sfd, 65536)
                if not buf:
                    break
                total += len(buf)
                if total > MAX_WALLPAPER_COPY_BYTES:
                    raise ValueError("wallpaper too large")
                view = memoryview(buf)
                while view:
                    n = os.write(dfd, view)
                    view = view[n:]
            os.fsync(dfd)
            os.rename(tmp_name, dst_name, src_dir_fd=dst_bg_fd, dst_dir_fd=dst_bg_fd)
            os.fsync(dst_bg_fd)
            return True
        except BaseException:
            try:
                os.unlink(tmp_name, dir_fd=dst_bg_fd)
            except OSError:
                pass
            return False
        finally:
            os.close(dfd)
    finally:
        os.close(sfd)


def cmd_create_theme():
    home_dir = get_home_dir()
    raw = sys.stdin.buffer.read(MAX_STATE_BYTES + 1)
    if len(raw) > MAX_STATE_BYTES:
        sys.stderr.write("theme payload too large\n")
        return 3
    try:
        spec = json.loads(raw.decode("utf-8", "strict"))
    except (UnicodeDecodeError, ValueError):
        sys.stderr.write("invalid theme json\n")
        return 2
    if not isinstance(spec, dict):
        return 2

    raw_name = str(spec.get("name", "")).strip()
    slug = re.sub(r"[^a-z0-9]+", "-", raw_name.lower()).strip("-")
    if not CREATE_SLUG_RE.fullmatch(slug) or len(slug) < 2:
        sys.stdout.write(json.dumps({"ok": False, "error": "invalid_name"}))
        return 0

    mode = str(spec.get("mode", "dark")).lower()
    if mode not in ("dark", "light"):
        mode = "dark"

    defaults = DEFAULT_LIGHT_COLORS if mode == "light" else DEFAULT_DARK_COLORS
    in_colors = spec.get("colors") if isinstance(spec.get("colors"), dict) else {}
    colors = {}
    for key in ("background", "foreground", "accent", "red", "yellow", "green", "cyan", "blue", "magenta"):
        val = str(in_colors.get(key, defaults[key])).strip().lower()
        if not HEX_RE.fullmatch(val):
            val = defaults[key]
        colors[key] = val

    themes_fd = open_dir_chain(home_dir, [".config", "omarchy", "themes"], create=True, mode_leaf=0o755, require_owner=True)
    try:
        try:
            os.mkdir(slug, 0o755, dir_fd=themes_fd)
        except FileExistsError:
            sys.stdout.write(json.dumps({"ok": False, "error": "exists"}))
            return 0

        theme_fd = os.open(slug, os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW | os.O_CLOEXEC, dir_fd=themes_fd)
        try:
            toml_bytes = build_colors_toml(mode, colors).encode("utf-8")
            write_atomic_fd(theme_fd, "colors.toml", toml_bytes, mode=0o644)
            write_atomic_fd(theme_fd, CREATED_MARKER, b"p0werj0int.mtg-theme-switcher\n", mode=0o644)
            os.mkdir("backgrounds", 0o755, dir_fd=theme_fd)
            bg_fd = os.open("backgrounds", os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW | os.O_CLOEXEC, dir_fd=theme_fd)
            try:
                wallpaper_src = spec.get("wallpaperSource", "")
                if wallpaper_src:
                    copy_validated_wallpaper(wallpaper_src, bg_fd)
            finally:
                os.close(bg_fd)
        finally:
            os.close(theme_fd)
    finally:
        os.close(themes_fd)

    sys.stdout.write(json.dumps({"ok": True, "slug": slug}))
    return 0


def cmd_delete_theme(slug):
    if not CREATE_SLUG_RE.fullmatch(slug):
        sys.stdout.write(json.dumps({"ok": False, "error": "invalid_slug"}))
        return 0
    home_dir = get_home_dir()
    try:
        themes_fd = open_dir_chain(home_dir, [".config", "omarchy", "themes"], create=False, require_owner=True)
    except OSError:
        sys.stdout.write(json.dumps({"ok": False, "error": "not_found"}))
        return 0
    try:
        theme_fd = os.open(slug, os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW | os.O_CLOEXEC, dir_fd=themes_fd)
        try:
            marker = read_bounded_fd(theme_fd, CREATED_MARKER, max_bytes=128)
            if not marker or b"p0werj0int.mtg-theme-switcher" not in marker:
                sys.stdout.write(json.dumps({"ok": False, "error": "not_owned"}))
                return 0
            # Remove only known regular files we created inside backgrounds/ and theme root
            try:
                bg_fd = os.open("backgrounds", os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW | os.O_CLOEXEC, dir_fd=theme_fd)
                try:
                    for entry in os.listdir(bg_fd):
                        st = os.stat(entry, dir_fd=bg_fd, follow_symlinks=False)
                        if stat.S_ISREG(st.st_mode):
                            os.unlink(entry, dir_fd=bg_fd)
                finally:
                    os.close(bg_fd)
                os.rmdir("backgrounds", dir_fd=theme_fd)
            except OSError:
                pass
            for fname in ("colors.toml", CREATED_MARKER):
                try:
                    os.unlink(fname, dir_fd=theme_fd)
                except FileNotFoundError:
                    pass
        finally:
            os.close(theme_fd)
        os.rmdir(slug, dir_fd=themes_fd)
    except OSError:
        sys.stdout.write(json.dumps({"ok": False, "error": "delete_failed"}))
        return 0
    finally:
        os.close(themes_fd)

    sys.stdout.write(json.dumps({"ok": True, "slug": slug}))
    return 0


def cmd_apply(slug, wallpaper_path=""):
    if not ok_component(slug):
        sys.stderr.write("invalid theme slug\n")
        return 2
    home_dir = get_home_dir()
    omarchy_path = get_omarchy_path()
    candidates = [
        os.path.join(home_dir, ".config", "omarchy", "themes", slug),
        os.path.join(omarchy_path, "themes", slug),
    ]
    theme_dir = next((p for p in candidates if os.path.isdir(p)), None)
    if not theme_dir:
        sys.stderr.write("theme not found\n")
        return 1

    theme_set_bin = os.path.join(omarchy_path, "bin", "omarchy-theme-set")
    if not os.path.isfile(theme_set_bin):
        theme_set_bin = shutil.which("omarchy-theme-set") or "/usr/share/omarchy/bin/omarchy-theme-set"

    res = subprocess.run([theme_set_bin, slug], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=30)
    if res.returncode != 0:
        sys.stderr.write("omarchy-theme-set failed\n")
        return res.returncode

    if wallpaper_path:
        real_theme = os.path.realpath(theme_dir) + os.sep
        real_wp = os.path.realpath(wallpaper_path)
        ext = os.path.splitext(real_wp.lower())[1]
        if real_wp.startswith(real_theme) and ext in IMAGE_EXTS and os.path.isfile(real_wp):
            bg_set_bin = os.path.join(omarchy_path, "bin", "omarchy-theme-bg-set")
            if not os.path.isfile(bg_set_bin):
                bg_set_bin = shutil.which("omarchy-theme-bg-set") or "/usr/share/omarchy/bin/omarchy-theme-bg-set"
            if os.path.isfile(bg_set_bin):
                subprocess.run([bg_set_bin, real_wp], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=15)

    sys.stdout.write(json.dumps({"ok": True, "slug": slug}))
    return 0


def main():
    if len(sys.argv) < 2:
        sys.stderr.write("usage: theme-deck.py <scan|save-state|create-theme|delete-theme|apply>\n")
        return 2
    op = sys.argv[1]
    if op == "scan":
        return cmd_scan()
    if op == "save-state":
        return cmd_save_state()
    if op == "create-theme":
        return cmd_create_theme()
    if op == "delete-theme" and len(sys.argv) >= 3:
        return cmd_delete_theme(sys.argv[2])
    if op == "apply" and len(sys.argv) >= 3:
        return cmd_apply(sys.argv[2], sys.argv[3] if len(sys.argv) >= 4 else "")
    sys.stderr.write("unknown command\n")
    return 2


if __name__ == "__main__":
    sys.exit(main())
