#!/usr/bin/env bash
# Deja lista la impresión: CUPS, búsqueda de impresoras en la red (Avahi + mDNS),
# drivers de Epson (escpr y escpr2, compilados del AUR) e "Imprimir a PDF".
# Correr con: sudo bash configurar.sh
set -euo pipefail
[ "$(id -u)" = 0 ] || { echo "Córrelo con sudo"; exit 1; }
AUR="/home/${SUDO_USER:-pakofx}/.cache/aur-build"

pacman -S --needed --noconfirm cups-pdf nss-mdns
pacman -U --needed --noconfirm \
  "$AUR"/epson-inkjet-printer-escpr/epson-inkjet-printer-escpr-1.8.10-1-x86_64.pkg.tar.zst \
  "$AUR"/epson-inkjet-printer-escpr2/epson-inkjet-printer-escpr2-1.2.44-1-x86_64.pkg.tar.zst
echo "✓ Drivers de Epson e Imprimir a PDF instalados"

# Que los nombres .local (impresoras de la red) se resuelvan
if ! grep -q mdns_minimal /etc/nsswitch.conf; then
  cp /etc/nsswitch.conf /etc/nsswitch.conf.pre-impresora
  sed -i 's/^hosts: mymachines resolve/hosts: mymachines mdns_minimal [NOTFOUND=return] resolve/' /etc/nsswitch.conf
fi
grep '^hosts' /etc/nsswitch.conf

systemctl enable --now avahi-daemon.service
systemctl enable --now cups.socket
echo "✓ Avahi y CUPS activos"


# Impresora "Imprimir a PDF" (guarda en ~/PDF)
sleep 1
lpstat -p PDF >/dev/null 2>&1 || lpadmin -p PDF -E -v cups-pdf:/ -m lsb/usr/cups-pdf/CUPS-PDF_opt.ppd -D "Imprimir a PDF" 2>/dev/null \
  || lpadmin -p PDF -E -v cups-pdf:/ -m CUPS-PDF_opt.ppd -D "Imprimir a PDF"
lpstat -p
echo "✓ Listo. Para agregar la Epson cuando la tengas: abre 'Configuración de impresión'."
