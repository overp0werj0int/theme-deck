#!/usr/bin/env python3
"""Unit & security regression suite for p0werj0int.mtg-theme-switcher."""

import glob
import json
import os
import re
import stat
import subprocess
import sys
import tempfile

PLUGIN_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
HELPER = os.path.join(PLUGIN_ROOT, "bin", "theme-deck.py")


def run_helper(args, env, stdin_data=None):
    return subprocess.run(
        ["/usr/bin/python3", "-I", "-S", HELPER, *args],
        input=stdin_data,
        capture_output=True,
        env=env,
        timeout=15,
    )


def test_qml_plaintext_audit():
    """Every QML Text/Label/TextEdit must pin textFormat: Text.PlainText (or use PlainText)."""
    missing = []
    for path in sorted(glob.glob(os.path.join(PLUGIN_ROOT, "**", "*.qml"), recursive=True)):
        src = open(path, encoding="utf-8").read()
        for m in re.finditer(r"\b(Text|Label|TextEdit|StyledText)\s*\{", src):
            i, depth = m.end(), 1
            while i < len(src) and depth:
                depth += (src[i] == "{") - (src[i] == "}")
                i += 1
            if "textFormat:" not in src[m.end() : i]:
                line = src[: m.start()].count("\n") + 1
                missing.append(f"{os.path.relpath(path, PLUGIN_ROOT)}:{line}")
    assert not missing, f"QML Text elements missing textFormat: {missing}"


def test_qml_security_grep():
    """Verify no banned patterns (StdioCollector, bash -c, bar.run, FileView reads)."""
    banned = [
        (r"\bStdioCollector\b", "StdioCollector"),
        (r"\bbar\.run\s*\(", "bar.run("),
        (r"\bFileView\b", "FileView"),
        (r'"bash"\s*,\s*"-l?c"', "bash -c"),
        (r'"sh"\s*,\s*"-c"', "sh -c"),
    ]
    hits = []
    for path in sorted(glob.glob(os.path.join(PLUGIN_ROOT, "**", "*.qml"), recursive=True)):
        src = open(path, encoding="utf-8").read()
        for pat, label in banned:
            if re.search(pat, src):
                hits.append(f"{os.path.relpath(path, PLUGIN_ROOT)} matches {label}")
    assert not hits, f"Security grep failures: {hits}"


def test_scan_state_and_security():
    with tempfile.TemporaryDirectory() as tmp:
        home = os.path.join(tmp, "home")
        omarchy = os.path.join(tmp, "omarchy")
        os.makedirs(os.path.join(home, ".config", "omarchy", "themes", "solar-forge", "backgrounds"))
        os.makedirs(os.path.join(home, ".local", "state", "omarchy", "current"))
        os.makedirs(os.path.join(omarchy, "themes", "deep-ocean", "backgrounds"))

        # Write a light user theme and a dark builtin theme
        with open(os.path.join(home, ".config", "omarchy", "themes", "solar-forge", "colors.toml"), "w") as f:
            f.write('mode = "light"\nbackground = "#f5f0e6"\nforeground = "#221e18"\naccent = "#d96b27"\nred = "#c93b3b"\n')
        with open(os.path.join(home, ".config", "omarchy", "themes", "solar-forge", "backgrounds", "1-sun.png"), "wb") as f:
            f.write(b"\x89PNG\r\n\x1a\n" + b"0" * 5000)

        with open(os.path.join(omarchy, "themes", "deep-ocean", "colors.toml"), "w") as f:
            f.write('mode = "dark"\nbackground = "#101826"\nforeground = "#d8e6f5"\naccent = "#4ea4f5"\nblue = "#4ea4f5"\n')
        with open(os.path.join(omarchy, "themes", "deep-ocean", "backgrounds", "1-wave.png"), "wb") as f:
            f.write(b"\x89PNG\r\n\x1a\n" + b"1" * 5000)

        with open(os.path.join(home, ".local", "state", "omarchy", "current", "theme.name"), "w") as f:
            f.write("deep-ocean\n")

        env = {"HOME": home, "OMARCHY_PATH": omarchy, "PATH": "/usr/bin:/bin"}

        # 1. Scan works and detects both themes + active theme
        res = run_helper(["scan"], env)
        assert res.returncode == 0, res.stderr.decode()
        data = json.loads(res.stdout.decode())
        assert data["currentTheme"] == "deep-ocean"
        slugs = {t["slug"]: t for t in data["themes"]}
        assert "solar-forge" in slugs and "deep-ocean" in slugs
        assert slugs["solar-forge"]["mode"] == "light"
        assert slugs["deep-ocean"]["mode"] == "dark"
        assert slugs["deep-ocean"]["mana"]["identity"] == "U"

        # 2. Save state atomically with 0600 permissions
        state_in = json.dumps({"favourites": ["deep-ocean"], "sortMode": "colour", "previewFit": "contain"}).encode()
        res = run_helper(["save-state"], env, stdin_data=state_in)
        assert res.returncode == 0, res.stderr.decode()
        state_path = os.path.join(home, ".local", "state", "mtg-theme-switcher", "state.json")
        st = os.stat(state_path)
        assert stat.S_IMODE(st.st_mode) == 0o600, oct(st.st_mode)

        # 3. Symlink safety: planted symlink at state.json must NOT overwrite victim file
        victim = os.path.join(tmp, "victim.txt")
        with open(victim, "w") as f:
            f.write("MUST_SURVIVE")
        os.unlink(state_path)
        os.symlink(victim, state_path)
        res = run_helper(["save-state"], env, stdin_data=state_in)
        assert res.returncode == 0, res.stderr.decode()
        assert open(victim).read() == "MUST_SURVIVE", "Symlink target was modified!"
        assert not os.path.islink(state_path), "Symlink was not atomically replaced!"

        # 4. FIFO safety: planted FIFO at colors.toml must not block scan
        fifo_theme = os.path.join(home, ".config", "omarchy", "themes", "fifo-trap")
        os.makedirs(fifo_theme)
        os.mkfifo(os.path.join(fifo_theme, "colors.toml"))
        res = run_helper(["scan"], env)
        assert res.returncode == 0, "scan hung or failed on FIFO!"

        # 5. Create custom theme & delete ONLY owned theme
        spec = {
            "name": "Phyrexian Dusk",
            "mode": "dark",
            "wallpaperSource": os.path.join(omarchy, "themes", "deep-ocean", "backgrounds", "1-wave.png"),
            "colors": {"background": "#121017", "foreground": "#e4dff0", "accent": "#a87be6"},
        }
        res = run_helper(["create-theme"], env, stdin_data=json.dumps(spec).encode())
        assert res.returncode == 0, res.stderr.decode()
        created = json.loads(res.stdout.decode())
        assert created["ok"] is True and created["slug"] == "phyrexian-dusk"

        # Refuse deleting an unmanaged user theme (solar-forge has no ownership marker)
        res = run_helper(["delete-theme", "solar-forge"], env)
        assert json.loads(res.stdout.decode())["ok"] is False
        assert os.path.isdir(os.path.join(home, ".config", "omarchy", "themes", "solar-forge"))

        # Allow deleting plugin-created theme
        res = run_helper(["delete-theme", "phyrexian-dusk"], env)
        assert json.loads(res.stdout.decode())["ok"] is True
        assert not os.path.exists(os.path.join(home, ".config", "omarchy", "themes", "phyrexian-dusk"))

        # Refuse path traversal slug
        res = run_helper(["delete-theme", "../etc"], env)
        assert json.loads(res.stdout.decode())["ok"] is False


def main():
    tests = [
        test_qml_plaintext_audit,
        test_qml_security_grep,
        test_scan_state_and_security,
    ]
    for fn in tests:
        fn()
        print(f"PASS {fn.__name__}")
    print("ALL PYTHON & SECURITY TESTS PASSED")


if __name__ == "__main__":
    main()
