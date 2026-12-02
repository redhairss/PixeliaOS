# PixeliaOS

A retro pixel-art gaming and game-dev OS for one PC, built on [Bazzite](https://bazzite.gg) (NVIDIA, `bazzite-nvidia-open`) with Universal Blue's [image-template](https://github.com/ublue-os/image-template).

- Design doc: https://claude.ai/artifact/457aMDauxuwGs4WxnfNLhh
- Mockups: https://claude.ai/artifact/5h8TSv5WY2it6o7LcGnSQG

## What's in the image so far

| Piece | Where |
| --- | --- |
| Pixel crystal boot splash (Plymouth) | `system_files/usr/share/plymouth/themes/pixelia/` |
| Pixelify Sans and VT323 fonts (SIL Open Font License) | `system_files/usr/share/fonts/pixelia/` |
| One-time setup script (opens by itself on first login) | `system_files/usr/bin/pixelia-setup`, `system_files/usr/libexec/pixelia/` |
| One-line installer from stock Bazzite | `install.sh` |
| Windows PC-day setup script | `windows/setup.ps1` |
| GitHub CLI and Git LFS | `build_files/build.sh` |
| Google Chrome (for Claude in Chrome) and Opera GX | `build_files/build.sh` |

Every build runs two automatic checks (see `build_files/build.sh`):

1. **Splash check (must pass):** the pixelia theme is inside the initramfs, or the build fails.
2. **Session check (warning only):** whether `gamescope-session-plus` exists, needed later for the PixeliaOS login session.

The image builds unsigned until a `SIGNING_SECRET` repo secret is added (see below).

## PC day

**Windows (night 1).** In PowerShell:

```
irm https://raw.githubusercontent.com/redhairss/pixeliaos/main/windows/setup.ps1 | iex
```

Makes `C:\GameDev\Projects`, `Vaults` and `Tools`, then installs Claude, Claude Code, Git, GitHub CLI, Git LFS, Node.js LTS, Python, uv, ffmpeg, Chrome, Steam, Discord, OBS, Obsidian, Blender, Krita, the itch.io app, Bitwarden and Fedora Media Writer with winget. Godot (match your projects' version), Aseprite and the NVIDIA app stay manual.

**PixeliaOS (night 2).**

1. Install stock Bazzite (Desktop, NVIDIA, KDE) on the old 500 GB M.2. See the design doc's install guide.
2. In the terminal:
   ```
   curl -fsSL https://raw.githubusercontent.com/redhairss/pixeliaos/main/install.sh | bash
   ```
   This switches to `ghcr.io/redhairss/pixeliaos:latest` and offers to reboot.
3. Log in. `pixelia-setup` opens by itself and installs the apps, signs in to GitHub, downloads the three projects, sets up OBS remote control and installs Claude Code.

Something broke? `sudo bootc rollback`, then reboot. Run setup again any time with `pixelia-setup`.

## Later: turn on image signing

On the PC, from this repo folder:

```
cosign generate-key-pair          # press Enter twice for no password
gh secret set SIGNING_SECRET < cosign.key
git add cosign.pub && git commit -m "Add signing key" && git push
```

Never commit `cosign.key` (it's already in `.gitignore`).
