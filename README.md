# PixeliaOS

A retro pixel-art gaming and game-dev OS for one PC, built on [Bazzite](https://bazzite.gg) (NVIDIA, `bazzite-nvidia-open`) with Universal Blue's [image-template](https://github.com/ublue-os/image-template).

- Design doc: https://claude.ai/artifact/457aMDauxuwGs4WxnfNLhh
- Mockups: https://claude.ai/artifact/5h8TSv5WY2it6o7LcGnSQG

## What's in the image so far

| Piece | Where |
| --- | --- |
| Pixel crystal boot splash (Plymouth) | `system_files/usr/share/plymouth/themes/pixelia/` |
| Pixelify Sans and VT323 fonts (SIL Open Font License) | `system_files/usr/share/fonts/pixelia/` |
| One-time setup script | `system_files/usr/bin/pixelia-setup` |
| GitHub CLI and Git LFS | `build_files/build.sh` |

Every build runs two automatic checks (see `build_files/build.sh`):

1. **Splash check (must pass):** the pixelia theme is inside the initramfs, or the build fails.
2. **Session check (warning only):** whether `gamescope-session-plus` exists, needed later for the PixeliaOS login session.

The image builds unsigned until a `SIGNING_SECRET` repo secret is added (see below).

## Install (new PC)

1. Install stock Bazzite (Desktop, NVIDIA, KDE) on the spare SSD. Follow the design doc's install guide.
2. Switch to PixeliaOS and reboot:
   ```
   sudo bootc switch ghcr.io/redhairss/pixeliaos:latest
   systemctl reboot
   ```
3. Run the one-time setup: `pixelia-setup`
4. Something broke? `sudo bootc rollback`, then reboot.

## Later: turn on image signing

On the PC, from this repo folder:

```
cosign generate-key-pair          # press Enter twice for no password
gh secret set SIGNING_SECRET < cosign.key
git add cosign.pub && git commit -m "Add signing key" && git push
```

Never commit `cosign.key` (it's already in `.gitignore`).
