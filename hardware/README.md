# Extras según el hardware

`install.sh` revisa la computadora y solo activa lo que coincide; en las demás no hace nada.

| Carpeta | Se activa si… | Qué hace |
|---|---|---|
| `hp/` | hay el driver `hp-wmi` con `pwm1_enable` (laptops HP Victus/Omen) | Regla udev para que **FAN** en la barra cambie AUTO → SILENCIO → MAX sin sudo (`--system`). |
| `nvidia/` | existe `nvidia-powerd` (laptops con RTX y Dynamic Boost) | Regla polkit y `nvidia-powerd` deja de arrancar solo: lo prende `config/code4u/nvidia-boost` únicamente con MODO en MAX (`--system`). |
| `vaapi/` | `vainfo` funciona (gráfica con video por hardware) | `brave-flags.conf` (si Brave está instalado) y `vesktop-flags.conf`: YouTube y Discord decodifican el video en la gráfica, no en el procesador. |

Los scripts `config/code4u/fan` y `config/code4u/nvidia-boost` también se apagan solos si no encuentran su hardware.
