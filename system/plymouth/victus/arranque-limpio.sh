#!/usr/bin/env bash
# Quita las dos "terminales" que se ven al arrancar:
#  1) antes de la animación: el fsck del initramfs escribe en pantalla ("clean, … files").
#     → se quita el hook fsck y la raíz se monta en solo lectura (ro); systemd-fsck la revisa
#       con la animación ya puesta y luego la vuelve a montar rw (según /etc/fstab).
#  2) después de la animación: plymouth se cierra y se ve la tty hasta que Hyprland dibuja.
#     → plymouth sale dejando la última imagen (--retain-splash) y agetty no limpia la pantalla.
# Uso: sudo bash arranque-limpio.sh      (respaldos *.pre-limpio; el UKI se regenera y firma)
set -euo pipefail
[ "$(id -u)" = 0 ] || { echo "Córrelo con: sudo bash $0"; exit 1; }

for f in /etc/mkinitcpio.conf /etc/kernel/cmdline /etc/systemd/system/getty@tty1.service.d/override.conf; do
  [ -e "$f.pre-limpio" ] || cp "$f" "$f.pre-limpio"
done

# 1) sin hook fsck, raíz en ro
sed -i -E '/^HOOKS=/ s/ fsck\)/)/' /etc/mkinitcpio.conf
sed -i -E 's/(^| )rw( |$)/\1ro\2/' /etc/kernel/cmdline
grep -q 'rw,' /etc/fstab || echo "OJO: /etc/fstab no monta la raíz en rw"

# 2) plymouth deja la imagen; agetty sin limpiar
mkdir -p /etc/systemd/system/plymouth-quit.service.d
cat > /etc/systemd/system/plymouth-quit.service.d/retain-splash.conf <<'CONF'
[Service]
ExecStart=
ExecStart=-/usr/bin/plymouth quit --retain-splash
CONF
sed -i 's/--noreset --autologin/--noreset --noclear --autologin/' /etc/systemd/system/getty@tty1.service.d/override.conf

systemctl daemon-reload
mkinitcpio -P

echo
echo "HOOKS:   $(grep '^HOOKS=' /etc/mkinitcpio.conf)"
echo "cmdline: $(cut -c1-90 /etc/kernel/cmdline)…"
echo "getty:   $(grep autologin /etc/systemd/system/getty@tty1.service.d/override.conf)"
sbctl verify 2>/dev/null | grep -i "arch-linux.efi" || true
echo "Listo. Reinicia para probar."
