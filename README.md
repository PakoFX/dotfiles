# CODE4U · dots

> Arch + Hyprland con estética de terminal de autobuses nocturna: mapa topográfico animado, neón rosa, boletos crema y tipografía de tablero de salidas.

![fondo animado](assets/wallpaper.gif)

| Lock screen | Barra |
|---|---|
| ![lock](assets/lockscreen.png) | ![waybar](assets/waybar.png) |

## Qué trae

| Pieza | Programa | Dónde |
|---|---|---|
| WM | Hyprland (config en **Lua**) | `config/hypr/hyprland.lua` |
| Fondo animado | mpvpaper + loop renderizado con numpy | `config/code4u/wall/` |
| Lock | hyprlock: "boarding pass" | `config/hypr/hyprlock.conf` |
| Login | greetd + tuigreet | `system/greetd/config.toml` |
| Barra | waybar (paradas de la ruta) | `config/waybar/` |
| Notificaciones | swaync: avisos tipo boleto | `config/swaync/` |
| Terminal | kitty + zsh + starship | `config/kitty/`, `home/.zshrc`, `config/starship.toml` |
| Multiplexor | zellij + zjstatus | `config/zellij/` |
| Launcher | rofi / fuzzel | `config/rofi/`, `config/fuzzel/` |
| Editor | Neovim (LazyVim) | `config/nvim/` |
| Discord | Vencord (Vesktop) quickCss | `config/vesktop/settings/quickCss.css` |
| Discord inactivo | según toda la compu (opcional: ciérralo y corre `instalar`) | `config/code4u/discord/` |
| Sonido | clic derecho en VOL: volumen, silencio y salida de cada app | `config/code4u/audio/` |
| Teclas especiales | OMEN, Copilot, calculadora… y F1–F12 al revés | `config/code4u/teclas/` (Ajustes → Teclas especiales) |
| Puntero | estilo, tamaño, figuras propias y «agrandar al agitarlo» | `config/code4u/puntero/` (Ajustes → Puntero) |
| Apps GTK / Qt | adw-gtk3-dark + colores CODE4U · qt6ct Fusion | `config/gtk-*/`, `config/qt6ct/` |
| Extras | sonidos, OSD de volumen/brillo, capturas, portapapeles | `config/code4u/` |

### Paleta

| | | | | |
|---|---|---|---|---|
| `#0d0f24` noche | `#1b1f4a` andén | `#6b79d6` ruta | `#e33a8e` neón | `#f2ead8` boleto |

Fuentes: **Anton** (títulos), **MartianMono Nerd Font** (texto, código e íconos), **Courier Prime** (detalles de boleto).

## Instalar

```bash
git clone https://github.com/WanderTheWeeb/dotfiles ~/dotfiles
cd ~/dotfiles
./install.sh --all      # paquetes + configs + greetd/servicios
```

- `./install.sh` solo enlaza configs (symlinks al repo), fuentes, el plugin de zellij y el tema GTK.
- `--packages` instala `packages/pacman.txt` y `packages/aur.txt` con `yay`.
- `--system` copia el login de greetd, prende servicios (docker, fstrim, paccache, power-profiles) y pone el teclado **latam**.
- Lo que ya tengas se respalda como `*.pre-code4u-<fecha>`.

Como todo queda enlazado, lo que edites en `~/.config` ya está en el repo: `git add -A && git commit`.

### Actualizar

```bash
cd ~/dotfiles
git pull
./install.sh --packages   # enlaza lo nuevo e instala los paquetes que falten
```

Después **cierra sesión y vuelve a entrar**: los paneles de la barra y los avisos arrancan con la sesión.
En laptops agrega `--system` (pide sudo): permite elegir qué pasa al cerrar la tapa (Ajustes → Energía) y, en HP o
con NVIDIA, da los permisos de `hardware/README.md`.

## Atajos

| Tecla | Acción |
|---|---|
| `SUPER + T` / `SUPER + RETURN` | terminal |
| `SUPER + SHIFT + RETURN` | terminal con zellij (sesión `code4u`) |
| `SUPER + Q` | cerrar ventana |
| `SUPER` (soltar) / `SUPER + R` | buscar y abrir apps |
| `SUPER + Espacio` | teclado español ↔ inglés (antes abría las apps) |
| `SUPER + I` | Ajustes |
| `SUPER + TAB` | siguiente ventana del escritorio |
| `SUPER + SHIFT + M` | sonidos on/off |
| `Alt + 1..4` | parada (tab) de zellij |
| `Alt + h` / `Alt + l` | tab anterior / siguiente |
| `Alt + n` | pane a la derecha |
| `Alt + \|` | pane abajo (tecla a la izquierda del 1 en teclado latino) |
| `SUPER + CTRL + W` | selector de fondos (también como app "Fondos de pantalla") |
| `SUPER + SHIFT + G` | grabar pantalla con el audio de la compu (otra vez = detener) · `SUPER + ALT + G` con micrófono |
| `SUPER + SHIFT + C` | copiar el color HEX de cualquier punto de la pantalla |
| `SUPER + .` | emojis (se copian; pegar con `Ctrl + V`) |
| `SUPER + SHIFT + L` | luz nocturna on/off (sola de 20:00 a 7:00) |
| clic / clic derecho en la hora de la barra | calendario / alarmas |
| clic / clic derecho en VOL | barrita de volumen / mezclador por app (clic de la rueda: silenciar) |
| botones extra (OMEN, Copilot…) y F1–F12 | se configuran en Ajustes → Teclas especiales |

## Fondo animado

`config/code4u/wall/render.py` genera un loop perfecto de 12 s (curvas que se mecen + cometas de neón).
Cambia `K` (densidad), `AMP` (cuánto se mecen) o `lit` (cuántas curvas llevan neón) y vuelve a renderizar:

```bash
cd ~/.config/code4u/wall
uv run --with numpy --with pillow python render.py ~/.config/hypr/wall/code4u-loop.mp4
~/.config/code4u/wall/start          # recarga el fondo
~/.config/code4u/wall/start static   # fondo fijo (ahorra batería)
~/.config/code4u/wall/pausa          # pausa / reanuda la animación a mano
```

El fondo se pausa solo en cada pantalla donde haya una ventana sin transparencia (navegador,
juego…) y vuelve a moverse al cerrarla o cambiar de escritorio (`wall/pausa vigilar`, en el autostart).

Con `intel-media-driver` (VA-API) consume ~6 % de un núcleo.

## Fondos de Wallpaper Engine

`SUPER + CTRL + W` abre el selector: un fondo distinto por pantalla (o el mismo en todas),
el de CODE4U o cualquiera del Workshop de Wallpaper Engine (video, escena o web), con el
volumen del fondo, **VIDRIO** (qué tanto se ve el fondo a través de las ventanas y
desenfoque) y un atajo al Workshop de Steam. Lo que suscribas en Steam aparece solo.

- Video → `mpvpaper` · escena → `linux-wallpaperengine` · web → `wall/web` (WebKitGTK).
- Hace falta Wallpaper Engine comprado e instalado en Steam (los fondos vienen de ahí).
- **Colores según el fondo** (opcional, apagado por defecto): desde el mismo selector, o
  `~/.config/code4u/wall/theme on|off`. Saca la paleta del fondo con `matugen` y recolorea
  los archivos que usan la paleta de CODE4U tomando su versión de git como plantilla.
  Con los colores activados esos archivos salen como modificados en `git status`;
  `theme off` los regresa a como están en el repo. Los que tengan cambios propios no se tocan.

## Calendario, alarmas y extras

- **Calendario** (clic en la hora): meses, días con alarma y número de semana.
- **Alarmas** (clic derecho en la hora): una vez o por días de la semana, con nombre.
  Suenan aunque el panel esté cerrado (`code4u-alarmas.timer`), con notificación de
  *Posponer 5 min* / *Detener*. Se guardan en `~/.local/state/code4u/alarmas.json`.
- **Batería baja** (`code4u-bateria.timer`): aviso al 20 % y 10 %; al 5 % suspende si no se conecta el cargador.
- **Luz nocturna**: `hyprsunset` con horario en `config/hypr/hyprsunset.conf`.
- Los paneles usan los colores del tema GTK (`config/gtk-4.0/gtk.css`), sin estilo propio.
