# PixeliaOS shell: progress

Newest first. Update with the **checkpoint** / **wrap up** keywords (see CLAUDE.md).

## 2026-12-10: Phase 3 done + polish

**Stream screen v2 (Kyle approved the mockup)**
- Live preview of the program scene (GetSourceScreenshot, 640×360 JPG, ~10/s, paused while another window is in front), scene strip, IN THIS SCENE source switches, RECORD button (button only; X stays devlog clip), STREAM HEALTH while live (bitrate, drops, OBS FPS/CPU, 5-block meter). Devlog clip list dropped from the screen.
- OBS always runs hidden: the shell starts it with `--minimize-to-tray` (once per shell start); `pixelia-launch flatpak` now passes extra args.
- Config > Display > PIXELIAOS SCREEN: LEFT / RIGHT (default right, saved). Kyle sets the left monitor as KDE's main so games open there.
- Not yet tested live: RECORD, stream health.

**Chat panel (Stream screen)**
- Right column swaps AUDIO ⇄ CHAT (View button / F2, or the tabs); going live brings chat up. `Twitch` autoload reads #adhdgamerzzz over Twitch IRC (anonymous, read only) from startup; names in Twitch colours, HOST/MOD/VIP/SUB tags, subs/raids as accent lines, `idea:` and @mentions highlighted, deleted/timed-out messages removed.
- SIGN IN TO CHAT: Twitch device code (twitch.tv/activate), then a SAY SOMETHING box sends. Needs a Twitch app (Public client) Client ID in `~/.config/pixelia/twitch-client-id`; token in `~/.config/pixelia/twitch-token.json` (0600). Public-client refresh tokens last 30 days, then sign in again.
- Kyle registered the Twitch app (Public); Client ID saved. Tested from the editor: sign-in and sending work ("it works"). Image needs a rebuild to get it outside the editor.

**Done**
- Step 1 tested from the image by Kyle: PixeliaOS app shortcut works.
- Phase 3 step 2: `/etc/xdg/autostart/pixelia-shell.desktop` opens the shell fullscreen after KDE login; Config > BOOT ON/OFF (KDE's per-user `Hidden=true` override). Build CHECK 2 checks the autostart entry.
- **+ NEW PROJECT** (Home + Projects): name + kind (2D pixel / 2D-3D) → `pixelia-dev new` makes `~/Projects/<name>` (project.godot, .gitignore, git + first commit), saved as a custom project, opens in Godot. Home's + ADD GAME opens Library's add list.
- **Config sections**: Display (brightness, screens), Audio (volume, mute, output + mic pickers), Network (Wi-Fi/Bluetooth, connection, IP), Controller (pads, battery, button tester), System (hardware, rerun setup). KDE settings buttons on each. Shared `SysMeter` with the Quick menu.
- **PERF OVERLAY** switch: MangoHud in games from the next login (Right Shift+F12 hides it).
- **Push to itch** asks for the itch page once and saves it. butler installed (`~/.local/share/butler`, official build, checksum checked) and Kyle signed in; `pixelia-setup` step 7 does this on a fresh install.

- Later polish: favorites on Home + first in Library; EDIT INFO (next milestone, online page, itch page, pitch; remove + NEW PROJECT ones); Projects list and Library grid scroll; FOLDER NOT FOUND; LAST PLAYED for non-Steam games; update check 20s after startup (failed check no longer says "available"); P1 dot follows the controller; Library rereads Steam each visit; clip lengths on Stream (`pixelia-dev clips`).

**Decisions**
- Login mode: **KDE + autostart, not a gamescope session.** Gamescope only shows windows tagged `STEAM_GAME`, one at a time, which breaks Dev and Stream mode. A play-only gamescope session could come later.
- No GitHub repo is created for new projects (public-facing; do it from Claude Code in the project).

**Open**
- Stream screen shows up to 6 OBS scenes (shorter tiles, 3 rows of 2, past 4). Kyle's collection "Lanternbearers Stream" has 5: Starting Soon, Game, Desktop, BRB, Ending.
- Fixed: controller presses in a game also clicked things in the shell behind it. `project.godot` now sets `input_devices/joypads/ignore_joypad_on_unfocused_application=true`, so the shell ignores the pad whenever another window is in front. Needs the next image build + `sudo bootc upgrade` to test.
- Sound added and installed (Kyle: "it works"): boot chime, button blips, calm menu music loop that pauses when another window is in front or while live; MUSIC switch in the Quick menu, MENU MUSIC + BUTTON SOUNDS in Config > Audio. Sounds come from `shell/tools/make_sounds.py` (run it again after tweaking).
- Still to try on the installed build: + NEW PROJECT, EDIT INFO, favorites, Config sections, PERF OVERLAY, Push to itch.
- Perf overlay covers native Steam games only; Flatpak games would need the MangoHud Vulkan layer extension.

**Next**
- After the upgrade: log in (shell opens by itself), try Config > BOOT OFF, + NEW PROJECT, each Config section, PERF OVERLAY after a re-login, Push to itch on a project with an `export/` folder.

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
