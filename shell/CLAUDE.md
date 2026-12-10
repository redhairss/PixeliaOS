# PixeliaOS Shell

The front end of PixeliaOS: a fullscreen, controller-first Godot app that makes Kyle's PC feel like a 16-bit console. It boots to a title screen, then puts his three game projects, his games and his stream one button away.

PixeliaOS itself is a custom Bazzite (Fedora Atomic) image built from the parent folder of this repo (`../`). This `shell/` folder is only the Godot project. Don't touch the image files outside `shell/` unless Kyle asks.

## Who you're working with

Kyle Zimmer: indie 2D game dev (Godot), streamer as **ADHDGamerzzz**, new to Linux. Explain in plain words, keep steps short, and tell him what to look at when you hand something over ("press F5, use the D-pad, check X").

## Keywords

When Kyle types one of these keywords (alone or at the start of a message), do exactly what it says. They work every session.

| Keyword | Do this |
| --- | --- |
| **catch up** | Read `docs/PROGRESS.md`, the last 10 commits (`git log --oneline -10`) and `git status`. Then tell Kyle in a few lines: where we left off, anything unfinished or uncommitted, and the next step. Ask if he wants to continue with it. |
| **checkpoint** | Update `docs/PROGRESS.md`: today's date, what got done, decisions made, bugs or open questions, and the next steps. Save anything worth knowing long-term to memory. Commit and push (`[skip ci]` if only `shell/` changed). |
| **wrap up** | Do a **checkpoint**. Make sure nothing is left uncommitted or unpushed. If any change touched the OS image (files outside `shell/`), say whether a rebuild and `sudo bootc upgrade` are needed. End with a short list: what to test next time, and the first thing to do next session. |
| **remember: …** | Save that to memory so you know it in future sessions. Confirm in one line. |
| **rule: …** | Add it to this CLAUDE.md as a permanent rule in the right section, then commit and push. Confirm in one line. |
| **status** | One short report: current phase and step, what works now, what's broken or unfinished. No changes. |

Keep `docs/PROGRESS.md` short: newest session at the top, and older sessions squeezed to a line or two each.

## Tech rules

- **Godot 4.7.2, standard build, GDScript only.** No C#. Don't use features from newer versions. Godot is the Flatpak `org.godotengine.Godot`, pinned to 4.7.2.
- **Renderer:** GL Compatibility (it's a 2D UI app).
- **Base resolution 1920×1080**, stretch mode `canvas_items`, aspect `expand`.
- **Pixel art stays sharp:** default texture filter is Nearest (already set in project.godot). Scale art by whole numbers only. Turn off antialiasing on the font imports (`antialiasing = None`, hinting off) so the pixel fonts stay crisp.
- **Static typing** in GDScript (`var x: int`, typed function signatures). One scene + script per screen. Small, readable scripts.
- **No addons or plugins** without asking Kyle first. (Phase 2 will add obs-websocket-gd for OBS.)
- **Audio files are `.ogg`.** Kyle's standard for every game project. The boot chime too.
- Run it with F5 from the editor. Keep it windowed while building. Fullscreen comes in Phase 3, when it becomes a login session.

## The design: match the mockups

The mockups in `docs/mockups/` are the **standard art**. Build every screen to match them: same layout, colors, fonts, text, menu boxes, art and cursors. Read `docs/mockups/README.md` first. It explains the file format and maps each mockup image to the file in `assets/`.

**Sizing:** the mockups are 1440×900; the shell is 1920×1080. Scale mockup positions and font sizes by about 4/3 and round to whole pixels. Keep the style rules below exactly as stated (4px borders, 6px shadows).

### Palette

| Name | Hex | Use |
| --- | --- | --- |
| NIGHT | `#0B0A1A` | Screen ground |
| PANEL | `#12102A` | Menu box fill |
| EMPTY | `#2A2550` | Empty meter blocks |
| EDGE | `#4A4380` | Tile borders (unselected) |
| TEXT | `#EDE9FF` | Text, box borders |
| MUTED | `#A9A3D1` | Secondary text (system text `#8C86B8`) |
| CRYSTAL | `#3DF2D0` | Accent, selection, focus (default accent) |
| LANTERN | `#FFA33D` | Only for Go Live, tips and warnings |

Accent options in Config: `#3DF2D0` (crystal), `#FFA33D`, `#B48CFF`, `#7CE35A`. Store the accent in one place (an autoload) so every screen updates when it changes.

### Type

- **Pixelify Sans** (`assets/fonts/PixelifySans.ttf`, variable weight): UI. Titles 700 weight with a 4–6px hard text shadow (`#05040D`); headings and nav 700; body and labels 400–600 at 16–22px (mockup scale).
- **VT323** (`assets/fonts/VT323-Regular.ttf`): clock, button hints, system text.

### The four style rules (from the Standard art board)

1. **Pixels stay sharp.** Whole-number scaling, nearest-neighbor, never smooth.
2. **One accent at a time.** Crystal teal by default; Config can swap it. Lantern orange is only for Go Live, tips and warnings.
3. **Square everything.** 4px borders, 6px hard drop shadows, no rounded corners, no gradients.
4. **Controller first.** Every screen has a visible focus state and a hint bar along the bottom. The mouse cursor hides while a controller is in use and comes back when the mouse moves.

### Components to build once and reuse

- **Menu box:** `PANEL` fill, 4px `TEXT` border, 6px hard shadow (offset down-right, no blur), square corners. Use a `StyleBoxFlat` with `shadow_size`/`shadow_offset` and zero corner radius, or a NinePatch. Make it a reusable scene or a Theme type variation.
- **Buttons:** primary (accent fill, dark text), secondary (outlined), and **GO LIVE** (lantern orange, with a ● dot).
- **Nav tabs:** HOME · LIBRARY · PROJECTS · STREAM · CONFIG, active and idle states. LB/RB (or Q/E) switch tabs.
- **Tiles:** game/project tiles with an `EDGE` border, accent border when selected.
- **Block meters:** a row of square blocks (accent when filled, `EMPTY` when not) for loading, volume, brightness.
- **Top bar:** PIXELIA**OS** wordmark (OS in accent), nav tabs, `P1 ●` controller dot, date and clock (VT323).
- **Hint bar:** `Ⓐ SELECT  Ⓑ BACK  Ⓨ SEARCH  ☰ QUICK MENU`, plus `CPU -- · GPU -- · RAM --` on the right (mock values in Phase 1).
- **Cursors:** set with `Input.set_custom_mouse_cursor()`. Art is 1x in `assets/cursors/`; scale it 2x with nearest-neighbor at load. Hotspots at 1x: arrow 0,0 · hand 5,0 · text 3,8 · loading 6,6 (animate the 4 loading frames).

Put colors, fonts and styleboxes in **one Theme resource** (`res://theme/pixelia_theme.tres`) so screens don't hard-code styles.

## Screens

| # | Screen | Mockup | What it shows |
| --- | --- | --- | --- |
| 1 | Boot intro | `Boot.dc.html` | Crystal logo, PIXELIA**OS** wordmark, 20-block loading bar, "Loading save data_", TIP line in lantern orange, joke BIOS check bottom-left (CONTROLLER OK, LANTERNBEARERS SAVE FOUND, STREAM SCENES OK, SNACKS LOW), "PixeliaOS v0.1" bottom-right. Any button skips. |
| 2 | Press Start | `Title.dc.html` | Lantern-cliff title scene, blinking PRESS START, then SELECT MODE: **Play** (→ Library), **Dev** (→ Projects), **Stream** (→ Stream). Ⓐ confirm, ↑↓ choose. |
| 3 | Home | `Home.dc.html` | CONTINUE card (last project: Lanternbearers, Open in Godot / Claude Code / Playtest), STREAM card (offline, Go Live, Record devlog clip), PROJECTS row (3 projects + New project), LIBRARY row (Steam, CatsEyeXI, OSRS, City of Heroes, Emulators + Add game). |
| 4 | Library | `Library.dc.html` | Filters (All, Steam, RetroDECK, Added; LB/RB), search, cover grid, selected-game panel (last played, play time, Play, Favorite, Options). |
| 5 | Projects | `Projects.dc.html` | Project list with icons; detail: folder, engine, repo, branch, online page, next milestone; Open in Godot, Claude Code, Open folder, Playtest, Push to itch. |
| 6 | Stream | `Stream.dc.html` | Go Live with on-air timer, Record devlog clip, Save replay (last 30s), scene picker, devlog clips list, audio mixer. |
| 7 | Config | `Config.dc.html` | Sections (Appearance, Boot, Display, Audio, Network, Controller, System); accent color, wallpaper, cursor set and size; version, Check for update, Rollback, Return to desktop. |
| 8 | Quick menu | `Quick.dc.html` | Overlay on any screen (☰/Start or Esc): volume and brightness meters, toggles, screenshot, perf overlay, controller battery, Return to desktop / Sleep / Restart / Power off. ☰ or Ⓑ closes. |

The three projects: **Lanternbearers** (2.5D action RPG, `~/Projects/Lanternbearers`), **Grind Fest MMO** (2D MMO, `~/Projects/Grind Fest MMO`), **The Drift** (monster-part crafting, `~/Projects/The Drift`). GitHub repos: `redhairss/lanternbearers`, `redhairss/grindfestmmo`, `redhairss/the-drift`.

## Input

Every action works on controller **and** keyboard/mouse. Add these to the Input Map (keep Godot's built-in `ui_*` actions for focus movement):

| Action | Controller | Keyboard |
| --- | --- | --- |
| `ui_accept` (select) | A | Enter / Space |
| `ui_cancel` (back) | B | Esc / Backspace |
| `search` | Y | Ctrl+F |
| `alt_action` (favorite, clip…) | X | F |
| `tab_prev` / `tab_next` | LB / RB | Q / E |
| `quick_menu` | Start (☰) | F1 |

Use Godot's focus system (`grab_focus()`, focus neighbors) so the D-pad moves between controls. Always have something focused on every screen.

## Build order: Phase 1 (UI with mock data)

Do these in order. After each step, stop and tell Kyle exactly what to try.

1. **Foundation:** set up the font imports (no antialiasing), the Theme resource with the palette and styleboxes, an `App` autoload (accent color, current screen, mock data), the Input Map above, and a `Main` scene that swaps screens. Set it as the main scene.
2. **Menu box + components:** the reusable menu box, buttons, nav tabs, tiles, block meter, top bar and hint bar. A small test scene showing them all, compared against `Style.dc.html`.
3. **Boot intro → Press Start → mode menu** (`Boot`, `Title`). Skippable intro, blinking PRESS START, mode menu routes to Library / Projects / Stream.
4. **Home** with mock data, full controller navigation.
5. **Library** and **Projects** with mock data.
6. **Stream**, **Config** and the **Quick menu** overlay (UI only).
7. **Cursors and polish:** crystal cursors, cursor hides on controller input, accent swap from Config updates everything, screen transitions (quick, pixel-style, not smooth fades).

**Phase 1 rule:** mock data only, and no system commands. Buttons that will launch things just print what they would do (`print("would run: godot --editor --path ...")`).

## Later phases (don't build yet)

- **Phase 2, wire it up:** helper scripts in `/usr/libexec/pixelia/` (`pixelia-launch`, `pixelia-steam-list` → JSON, `pixelia-dev`, `pixelia-stats`, `pixelia-sys`), called with `OS.create_process()` / `OS.execute()`. Steam games come from `libraryfolders.vdf` + `appmanifest_*.acf`, launched with `steam steam://rungameid/<appid>`. OBS is controlled over obs-websocket on port 4455 (password written by pixelia-setup). **Gotcha:** while the shell runs inside the Godot Flatpak editor it's sandboxed, so host commands need `flatpak-spawn --host <cmd>`. Detect the sandbox with `FileAccess.file_exists("/.flatpak-info")`. The exported build runs natively and doesn't need it.
- **Phase 3, make it the session:** the image build packs `shell/` with the official Godot 4.7.2 program into `/usr/share/pixelia/shell/` (done, step 1). **Login mode (Kyle's decision, 2026-12-10): KDE + autostart, not gamescope.** Kyle logs in to the normal KDE desktop and `/etc/xdg/autostart/pixelia-shell.desktop` opens the shell fullscreen, so Godot, Claude Code, OBS and Discord still open as normal windows. Config > Boot switches it off with KDE's per-user override (`~/.config/autostart/pixelia-shell.desktop`, `Hidden=true`). Gamescope was dropped because it only shows windows tagged `STEAM_GAME` and one at a time, which breaks Dev and Stream mode. A play-only gamescope session could come later if Kyle asks.
  - **PixeliaOS app shortcut (Kyle asked for this):** also ship a desktop entry (`/usr/share/applications/pixelia-shell.desktop`, name "PixeliaOS", the crystal logo as its icon) that opens the shell fullscreen on top of the KDE desktop. Then Kyle can reopen it from the app menu or a pinned taskbar icon after "Return to desktop" without logging out. If the shell is already running, bring it to the front instead of starting a second copy. "Return to desktop" closes the shell (done, step 1).

## Repo notes

- This folder lives in `redhairss/PixeliaOS`. Pushing to `main` rebuilds the OS image (about 18 min). For commits that only touch `shell/`, add `[skip ci]` to the commit message so you don't trigger a rebuild.
- Commit in small steps with clear messages. Push when a step works.
- Design doc (for Kyle; you can't open it): https://claude.ai/artifact/457aMDauxuwGs4WxnfNLhh
