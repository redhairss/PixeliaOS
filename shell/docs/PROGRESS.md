# PixeliaOS shell: progress

Newest first. Update with the **checkpoint** / **wrap up** keywords (see CLAUDE.md).

## 2026-12-09: first night on PixeliaOS

**Done**
- PixeliaOS installed on the new PC (RTX 5060, open NVIDIA driver working, Pixelia boot splash showing).
- Phase 1 complete (steps 1–7): foundation, shared components, boot intro + Press Start, Home, Library + Projects, Stream + Config + Quick menu, cursors and transitions.
- Phase 2 steps 1–5: host bridge + `pixelia-dev`, real Steam library and launching, live CPU/GPU/RAM in the hint bar, OBS control over obs-websocket, system controls with `pixelia-sys`.
- Small fixes: first click selects a tile and the second launches; Grind Fest playtest runs its launcher; `pixelia-launch` explains why a Lutris game can't start.
- Image rebuild started (manual run) to ship the Phase 2 helper scripts. After it finishes: `sudo bootc upgrade`, then reboot.

**Decisions**
- The shell lives in `shell/` inside the PixeliaOS repo (not a separate repo).
- Kyle wants a "PixeliaOS" app shortcut so the shell can be reopened from the KDE app menu or taskbar without logging out (added to Phase 3 in CLAUDE.md).
- Discord: no shell button for now. Kyle opens Discord from the taskbar. Maybe add an "Open Discord" button on Stream / Quick menu later.

**Next**
- Phase 3: export the Linux build, ship it in the image at `/usr/share/pixelia/shell/`, gamescope-session-plus login session with KDE fallback, plus the PixeliaOS app shortcut. This one changes the image, so no `[skip ci]` on that commit.
