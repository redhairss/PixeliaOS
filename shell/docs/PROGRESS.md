# PixeliaOS shell: progress

Newest first. Update with the **checkpoint** / **wrap up** keywords (see CLAUDE.md).

## 2026-12-09 (late): Phase 2 loose ends + Phase 3 step 1

**Done**
- Rebooted into the Phase 2 image: all 7 helpers in `/usr/libexec/pixelia`; `pixelia-sys` status, version, update-check and DND tested OK.
- Phase 2 loose ends (`0978167`): settings saved to `~/.config/pixelia/shell.cfg` (accent, wallpaper, cursor size, favorites, last project, added games); Library **+** adds a Lutris game or Flatpak app (`pixelia-launch list`); **Options** menu (favorite, Steam page, verify files, remove); Projects shows real branch, repo and uncommitted changes (`pixelia-dev git`). New reusable `ChoiceMenu` pop-up and `Host.run_async`.
- Phase 3 step 1 (`8a8a632`, image built OK in 15 min): the build downloads official Godot 4.7.2 (SHA-512 pinned in `build.sh`), packs `shell/` to `/usr/share/pixelia/shell/pixelia-shell.pck` (CHECK 3). `pixelia-shell` opens it fullscreen or raises the running window through a KWin script. "PixeliaOS" app menu entry + crystal icons (48–512 px).

**Decisions**
- No Godot binaries in git: CI downloads and packs on every build. The image runs the shell with the standard Godot program (a debug build), so the shell sets its window title to "PixeliaOS" itself.

**Open**
- Not yet seen running from the image: Kyle to test after `sudo bootc upgrade` + reboot (open PixeliaOS from the app menu; reopen it while open, it should come to the front; settings survive Return to desktop).
- CHECK 2 warning: `gamescope-session-plus` isn't in the image. Needed for the login session: add it, or switch the base to `bazzite-deck-nvidia`.
- Projects "+ NEW PROJECT" still only prints.

**Next**
- Test step 1 from the image. Then Phase 3 step 2: the Gaming Mode login session with KDE fallback (decide gamescope-session-plus first). "Return to desktop" then ends the session in that mode.

## 2026-12-09: first night on PixeliaOS

Installed PixeliaOS on the new PC (RTX 5060, open NVIDIA driver). Phase 1 (steps 1–7) and Phase 2 steps 1–5 done (`pixelia-dev`, Steam library, live stats, OBS, `pixelia-sys`). Decisions: shell lives in `shell/`; Kyle wants a PixeliaOS app shortcut; no Discord button for now.
