#!/usr/bin/env bash
# Instala la animación de arranque VICTUS (Plymouth) y pone el logo del firmware
# como imagen inicial del UKI. Genera los cuadros con el logo de ESTA laptop.
#   bash ~/dotfiles/system/plymouth/victus/install.sh
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WORK="$(mktemp -d)"; trap 'rm -rf "$WORK"' EXIT

sudo cat /sys/firmware/acpi/bgrt/image > "$WORK/bgrt.bmp"
ffmpeg -v error -y -i "$WORK/bgrt.bmp" "$WORK/bgrt.png"
python3 -I "$HERE/gen.py" "$WORK/bgrt.png" "$WORK/frames" particulas_glitch

sudo rm -rf /usr/share/plymouth/themes/victus
sudo install -d /usr/share/plymouth/themes/victus
sudo install -m644 "$HERE/victus.plymouth" "$HERE/victus.script" "$WORK"/frames/particulas_glitch/*.png \
    /usr/share/plymouth/themes/victus/
sudo plymouth-set-default-theme victus

sudo install -Dm644 "$WORK/bgrt.bmp" /usr/share/systemd/bootctl/splash-victus.bmp
sudo sed -i -E '/^default_options=/ s#--splash [^" ]+#--splash /usr/share/systemd/bootctl/splash-victus.bmp#' \
    /etc/mkinitcpio.d/linux.preset
# color 0 de la consola (fondo de la tty) en negro puro, igual que el firmware y la animación
sudo sed -i -E 's/vt\.default_red=[0-9]+,/vt.default_red=0,/; s/vt\.default_grn=[0-9]+,/vt.default_grn=0,/; s/vt\.default_blu=[0-9]+,/vt.default_blu=0,/' \
    /etc/kernel/cmdline
sudo mkinitcpio -P
echo "Listo: tema $(plymouth-set-default-theme)"
