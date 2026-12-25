#!/usr/bin/env bash
# ╔══════════════════════════════════════════╗
# ║  CODE4U dots · instalador                ║
# ╚══════════════════════════════════════════╝
# Uso:
#   ./install.sh              → enlaza configs, fuentes, plugin de zellij y tema GTK
#   ./install.sh --packages   → además instala paquetes (pacman + AUR con yay)
#   ./install.sh --system     → además copia greetd y prende servicios (pide sudo)
#   ./install.sh --all        → todo lo anterior
# Lo que ya exista se respalda como <nombre>.pre-code4u-<fecha> antes de enlazar.
set -euo pipefail

DOTS="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
STAMP="$(date +%Y%m%d-%H%M%S)"
PKGS=0; SYS=0
for a in "$@"; do
  case "$a" in
    --packages) PKGS=1 ;;
    --system)   SYS=1 ;;
    --all)      PKGS=1; SYS=1 ;;
    -h|--help)  sed -n 2,10p "$0"; exit 0 ;;
    *) echo "opción desconocida: $a"; exit 1 ;;
  esac
done

say(){ printf '\033[1;35m▸\033[0m %s\n' "$*"; }

link(){ # link <origen en el repo> <destino>
  local src="$1" dst="$2"
  mkdir -p "$(dirname "$dst")"
  if [ -L "$dst" ] && [ "$(readlink -f "$dst")" = "$(readlink -f "$src")" ]; then return; fi
  if [ -e "$dst" ] || [ -L "$dst" ]; then
    mv "$dst" "$dst.pre-code4u-$STAMP"; echo "   respaldo: $dst.pre-code4u-$STAMP"
  fi
  ln -s "$src" "$dst"; echo "   $dst → $src"
}

if [ $PKGS = 1 ]; then
  say "Paquetes (pacman + AUR)"
  command -v yay >/dev/null || { echo "Falta yay: https://github.com/Jguer/yay"; exit 1; }
  yay -S --needed - < "$DOTS/packages/pacman.txt"
  yay -S --needed - < "$DOTS/packages/aur.txt"
fi

say "Configs en ~/.config"
for d in "$DOTS"/config/*; do
  name="$(basename "$d")"
  case "$name" in
    gtk-3.0|gtk-4.0|vesktop)   # sólo archivos sueltos: esas carpetas también guardan cosas de la app
      for f in $(cd "$d" && find . -type f); do link "$d/${f#./}" "$HOME/.config/$name/${f#./}"; done ;;
    *) link "$d" "$HOME/.config/$name" ;;
  esac
done
link "$DOTS/home/.zshrc" "$HOME/.zshrc"
link "$DOTS/home/.zprofile" "$HOME/.zprofile"   # abre Hyprland en tty1 y pide contraseña si se cierra
link "$DOTS/home/.local/bin/start" "$HOME/.local/bin/start"   # volver al escritorio desde la terminal

say "Extras según tu hardware (hardware/README.md)"
if command -v vainfo >/dev/null && vainfo >/dev/null 2>&1; then   # video por hardware
  link "$DOTS/hardware/vaapi/vesktop-flags.conf" "$HOME/.config/vesktop-flags.conf"
  command -v brave >/dev/null && link "$DOTS/hardware/vaapi/brave-flags.conf" "$HOME/.config/brave-flags.conf"
fi
for f in "$DOTS"/home/.local/share/applications/*.desktop; do   # lanzadores (Fondos de pantalla)
  link "$f" "$HOME/.local/share/applications/$(basename "$f")"
done
for f in "$DOTS"/home/.local/share/dbus-1/services/*.service; do   # avisos: siempre swaync (no mako)
  link "$f" "$HOME/.local/share/dbus-1/services/$(basename "$f")"
done
for f in "$DOTS"/home/.local/share/nemo/actions/*.nemo_action; do   # clic derecho en Nemo: enviar por Bluetooth / al cel
  link "$f" "$HOME/.local/share/nemo/actions/$(basename "$f")"
done
"$DOTS/config/code4u/thunar-acciones" || true   # lo mismo en Thunar

say "Alarmas y aviso de batería (timers de systemd del usuario)"
for u in "$DOTS"/config/code4u/systemd/*; do
  link "$u" "$HOME/.config/systemd/user/$(basename "$u")"
done
systemctl --user daemon-reload 2>/dev/null && \
  systemctl --user enable --now code4u-alarmas.timer code4u-bateria.timer 2>/dev/null || \
  echo "   (sin sesión de systemd: los timers se activan al volver a correr ./install.sh dentro de Hyprland)"

say "Fuentes (Anton, Courier Prime, Martian Mono)"
mkdir -p "$HOME/.local/share/fonts/code4u"
cp -u "$DOTS"/fonts/*.ttf "$HOME/.local/share/fonts/code4u/"
fc-cache -f >/dev/null

say "Plugin de la barra de zellij (zjstatus)"
mkdir -p "$HOME/.config/zellij/plugins"
[ -f "$HOME/.config/zellij/plugins/zjstatus.wasm" ] || \
  curl -sSfL -o "$HOME/.config/zellij/plugins/zjstatus.wasm" \
       https://github.com/dj95/zjstatus/releases/latest/download/zjstatus.wasm

say "Tema GTK, íconos y cursor (code4u = capitaine recoloreado)"
python3 "$DOTS/code4u-tools/make-cursor.py" >/dev/null
python3 "$DOTS/code4u-tools/make-icons.py" >/dev/null
if command -v gsettings >/dev/null; then
  gsettings set org.gnome.desktop.interface gtk-theme adw-gtk3-dark
  gsettings set org.gnome.desktop.interface color-scheme prefer-dark
  gsettings set org.gnome.desktop.interface icon-theme Papirus-code4u
  gsettings set org.gnome.desktop.interface cursor-theme code4u
  gsettings set org.gnome.desktop.interface cursor-size 24
  # si ya elegiste otro puntero en Ajustes → Puntero, se respeta
  [ -f "$HOME/.local/state/code4u/puntero" ] && "$DOTS/config/code4u/puntero/puntero" aplicar || true
  gsettings set org.gnome.desktop.interface font-name 'Noto Sans 10'
  gsettings set org.gnome.desktop.interface monospace-font-name 'MartianMono Nerd Font 10'
fi
mkdir -p "$HOME/.icons/default"
printf '[Icon Theme]\nInherits=code4u\n' > "$HOME/.icons/default/index.theme"

# el fondo animado viene incluido; si falta, se renderiza (≈3 min)
if [ ! -f "$HOME/.config/hypr/wall/code4u-loop.mp4" ] && command -v uv >/dev/null; then
  say "Renderizando fondo animado"
  (cd "$HOME/.config/code4u/wall" && uv run --with numpy --with pillow python render.py "$HOME/.config/hypr/wall/code4u-loop.mp4")
fi

if [ $SYS = 1 ]; then
  # laptops: systemd ignora la tapa y lo que pasa al cerrarla se elige en Ajustes → Energía (config/code4u/tapa)
  if [ -d /proc/acpi/button/lid ]; then
    sudo install -Dm644 "$DOTS/system/logind/50-tapa.conf" /etc/systemd/logind.conf.d/50-tapa.conf
    sudo systemctl reload systemd-logind
  fi
  # laptops HP (hp-wmi): FAN sin sudo
  if grep -qx hp /sys/class/hwmon/hwmon*/name 2>/dev/null; then
    sudo install -Dm644 "$DOTS/hardware/hp/91-code4u-fans.rules" /etc/udev/rules.d/91-code4u-fans.rules
    sudo udevadm control --reload && sudo udevadm trigger --subsystem-match=hwmon
  fi
  # NVIDIA con Dynamic Boost: nvidia-powerd solo con MODO en MAX (config/code4u/nvidia-boost)
  if systemctl cat nvidia-powerd.service >/dev/null 2>&1; then
    sudo install -Dm644 "$DOTS/hardware/nvidia/50-code4u-nvidia-powerd.rules" /etc/polkit-1/rules.d/50-code4u-nvidia-powerd.rules
    sudo systemctl disable --now nvidia-powerd
  fi
  say "Sistema (sudo): greetd, servicios, teclado latam"
  sudo install -m644 "$DOTS/system/greetd/config.toml" /etc/greetd/config.toml
  sudo systemctl enable greetd
  sudo systemctl enable --now fstrim.timer paccache.timer power-profiles-daemon docker bluetooth NetworkManager
  sudo usermod -aG docker "$USER"
  sudo localectl set-keymap la-latin1
  sudo localectl set-x11-keymap latam
  [ "$(basename "$SHELL")" = zsh ] || chsh -s /usr/bin/zsh
fi

say "Listo. Cierra sesión (o reinicia) para que todo cargue."
