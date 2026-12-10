#!/bin/bash
# PixeliaOS image build. Runs inside the Containerfile on top of bazzite-nvidia-open.

set -ouex pipefail

### 1. Copy PixeliaOS files (splash theme, fonts, setup script) into the image
cp -avf "/ctx/system_files"/. /
chmod 0755 /usr/bin/pixelia-setup /usr/bin/pixelia-shell /usr/libexec/pixelia/*

### 2. Packages
# gh: sign in to GitHub and download Kyle's projects during pixelia-setup
# git-lfs: in case a game project stores big art or audio files with Git LFS
# plymouth-plugin-script: the splash engine the pixelia theme runs on (not in Bazzite by default)
dnf5 install -y gh git-lfs plymouth-plugin-script

### 2b. Browsers: Google Chrome (for Claude in Chrome) and Opera GX
# Chrome installs into /opt. On image-based Fedora /opt points at /var/opt, which the
# image can't ship files in, so make /opt a real directory inside the image first.
if [ -L /opt ]; then
    rm /opt
    mkdir /opt
fi

cat > /etc/yum.repos.d/google-chrome.repo <<'REPO'
[google-chrome]
name=google-chrome
baseurl=https://dl.google.com/linux/chrome/rpm/stable/x86_64
enabled=1
gpgcheck=1
gpgkey=https://dl.google.com/linux/linux_signing_key.pub
REPO

cat > /etc/yum.repos.d/opera.repo <<'REPO'
[opera]
name=Opera packages
type=rpm-md
baseurl=https://rpm.opera.com/rpm
enabled=1
gpgcheck=1
gpgkey=https://rpm.opera.com/rpmrepo.key
REPO

dnf5 install -y google-chrome-stable opera-gx-stable

# Leave the repos switched off in the finished image. Browser updates arrive with
# the image itself, which GitHub rebuilds every day.
sed -i 's/^enabled=1/enabled=0/' /etc/yum.repos.d/google-chrome.repo /etc/yum.repos.d/opera.repo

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

### 4b. PixeliaOS shell (Phase 3): the official Godot 4.7.2 program plus the shell
# packed from shell/ in this repo, so every image build ships the latest shell.
# Godot is checked against its published SHA-512 (pinned here, not downloaded).
GODOT_VERSION=4.7.2
GODOT_ZIP="Godot_v${GODOT_VERSION}-stable_linux.x86_64.zip"
GODOT_SHA512=9aa00f7a605200940bce3027a567b782f49bd8e940dd06ae9e987bd65aee1b1467edd56ed84fcdcbdd44354bf613bdbb4e5d2913e925850368e150c59ed54c65
SHELL_DIR=/usr/share/pixelia/shell
mkdir -p "${SHELL_DIR}" /tmp/godot /tmp/godot-home
curl -fsSL --retry 3 -o "/tmp/godot/${GODOT_ZIP}" \
    "https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}-stable/${GODOT_ZIP}"
echo "${GODOT_SHA512}  /tmp/godot/${GODOT_ZIP}" | sha512sum -c -
python3 -m zipfile -e "/tmp/godot/${GODOT_ZIP}" /tmp/godot/
install -m 0755 "/tmp/godot/Godot_v${GODOT_VERSION}-stable_linux.x86_64" "${SHELL_DIR}/godot"
# /ctx is read-only and Godot writes its import cache next to the project.
cp -a /ctx/shell /tmp/shell-src
rm -rf /tmp/shell-src/.godot /tmp/shell-src/build
HOME=/tmp/godot-home "${SHELL_DIR}/godot" --headless --path /tmp/shell-src --import
HOME=/tmp/godot-home "${SHELL_DIR}/godot" --headless --path /tmp/shell-src \
    --export-pack Linux "${SHELL_DIR}/pixelia-shell.pck"
gtk-update-icon-cache -f /usr/share/icons/hicolor || true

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

# Browsers must be installed, or the build fails.
for bin in /usr/bin/google-chrome-stable /usr/bin/opera-gx; do
    if [ -e "${bin}" ]; then
        echo "BROWSER PASS: ${bin}" | tee -a "${REPORT}"
    else
        echo "::error::BROWSER FAIL: ${bin} is missing" | tee -a "${REPORT}"
        exit 1
    fi
done

# Check 2: the shell opens at login (KDE autostart; Kyle chose this over a gamescope
# session on 2026-12-10, so gamescope-session-plus isn't needed).
if [ -f /etc/xdg/autostart/pixelia-shell.desktop ] && [ -x /usr/bin/pixelia-shell ]; then
    echo "CHECK 2 PASS: PixeliaOS opens at login (autostart entry + pixelia-shell)" | tee -a "${REPORT}"
else
    echo "::error::CHECK 2 FAIL: the PixeliaOS autostart entry or pixelia-shell is missing" | tee -a "${REPORT}"
    exit 1
fi

# Check 3: the shell must be packed, or the build fails.
if [ -x "${SHELL_DIR}/godot" ] && [ "$(stat -c %s "${SHELL_DIR}/pixelia-shell.pck")" -gt 1000000 ]; then
    echo "CHECK 3 PASS: PixeliaOS shell packed ($(du -h "${SHELL_DIR}/pixelia-shell.pck" | cut -f1))" | tee -a "${REPORT}"
else
    echo "::error::CHECK 3 FAIL: the PixeliaOS shell is missing or empty" | tee -a "${REPORT}"
    exit 1
fi

### Services
systemctl enable podman.socket
