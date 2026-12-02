#!/bin/bash
# PixeliaOS image build. Runs inside the Containerfile on top of bazzite-nvidia-open.

set -ouex pipefail

### 1. Copy PixeliaOS files (splash theme, fonts, setup script) into the image
cp -avf "/ctx/system_files"/. /
chmod 0755 /usr/bin/pixelia-setup /usr/libexec/pixelia/*

### 2. Packages
# gh: sign in to GitHub and download Kyle's projects during pixelia-setup
# git-lfs: in case a game project stores big art or audio files with Git LFS
# plymouth-plugin-script: the splash engine the pixelia theme runs on (not in Bazzite by default)
dnf5 install -y gh git-lfs plymouth-plugin-script

### 3. Fonts
fc-cache -f /usr/share/fonts/pixelia

### 4. Boot splash: select the pixelia theme and rebuild the initramfs so it ships in the image
# The theme is set in /etc/plymouth/plymouthd.conf (from system_files); also run the
# helper when it exists so any distro default gets overridden the standard way.
if command -v plymouth-set-default-theme >/dev/null; then
    plymouth-set-default-theme pixelia
fi

KVER="$(ls /usr/lib/modules | sort -V | tail -n 1)"
export DRACUT_NO_XATTR=1
dracut --no-hostonly --kver "${KVER}" --reproducible --zstd -v --add ostree \
    -f "/usr/lib/modules/${KVER}/initramfs.img"
chmod 0600 "/usr/lib/modules/${KVER}/initramfs.img"

### 5. Automatic checks (these replace the virtual machine test)
REPORT=/usr/share/pixelia/build-report.txt
mkdir -p /usr/share/pixelia
echo "PixeliaOS build report ($(date -u +%Y-%m-%d)), kernel ${KVER}" > "${REPORT}"

# Check 1: the pixel splash must be inside the initramfs, or the build fails.
lsinitrd "/usr/lib/modules/${KVER}/initramfs.img" > /tmp/initramfs-contents.txt
if grep -q "plymouth/themes/pixelia/pixelia.script" /tmp/initramfs-contents.txt; then
    echo "CHECK 1 PASS: pixelia splash theme is in the initramfs" | tee -a "${REPORT}"
else
    echo "::error::CHECK 1 FAIL: pixelia splash theme is NOT in the initramfs" | tee -a "${REPORT}"
    exit 1
fi

# Check 2: the Gaming Mode session launcher (needed for Phase 3). Warning only for now.
if [ -x /usr/bin/gamescope-session-plus ]; then
    echo "CHECK 2 PASS: gamescope-session-plus is in this image" | tee -a "${REPORT}"
else
    echo "::warning::CHECK 2: gamescope-session-plus is missing; Phase 3 must add it or switch to bazzite-deck-nvidia" | tee -a "${REPORT}"
fi

### Services
systemctl enable podman.socket
