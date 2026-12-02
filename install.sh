#!/bin/bash
# PixeliaOS one-line installer. Run on a fresh stock Bazzite install:
#   curl -fsSL https://raw.githubusercontent.com/redhairss/pixeliaos/main/install.sh | bash
# Switches the system to the PixeliaOS image. After the reboot, setup starts by itself.

set -euo pipefail
IMAGE="ghcr.io/redhairss/pixeliaos:latest"
TEAL=$'\e[38;2;61;242;208m'; ORANGE=$'\e[38;2;255;163;61m'; RESET=$'\e[0m'

echo "${TEAL}PIXELIA${RESET}OS installer"

if ! command -v bootc >/dev/null; then
    echo "${ORANGE}This needs Bazzite (or another bootc system). Install Bazzite first.${RESET}"
    exit 1
fi

echo "Switching to ${IMAGE}. This downloads the full system image, so it can take 10-20 minutes."
echo "You'll be asked for your password."
sudo bootc switch "${IMAGE}"

echo
echo "${TEAL}Switch complete.${RESET} On the next boot you'll see the pixel crystal splash,"
echo "and PixeliaOS setup opens by itself after you log in."
echo "If anything goes wrong later: sudo bootc rollback, then reboot."
echo
read -rp "Reboot now? [Y/n] " answer </dev/tty
case "${answer:-Y}" in
    [Nn]*) echo "OK. Reboot whenever you're ready: systemctl reboot" ;;
    *) systemctl reboot ;;
esac
