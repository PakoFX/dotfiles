#!/usr/bin/env python3
# Un solo panel de la barra abierto a la vez (red, Bluetooth, CEL, mezclador, calendario/alarmas y avisos).
#   cerrar_otros("red")  → lo llama cada panel justo antes de abrirse: cierra los demás y el centro de avisos
#   solo_uno.py          → cierra todos los paneles (lo usan el botón de avisos, SUPER+N y el de apagado)
# La señal es SIGWINCH: solo cierra (no alterna como SIGUSR1) y, si un proceso no la maneja, no le hace nada.
import os, signal, subprocess, threading

PANELES = ("red", "bt", "cel", "audio", "reloj")
RUN = os.environ.get("XDG_RUNTIME_DIR", "/tmp")
SENAL = signal.SIGWINCH


def cerrar_paneles(menos=None):
    for p in PANELES:
        if p == menos:
            continue
        try:
            with open(os.path.join(RUN, f"code4u-{p}-servicio.pid")) as f:
                pid = int(f.read())
            if pid > 1:
                os.kill(pid, SENAL)
        except (OSError, ValueError):
            pass   # ese panel no está corriendo


def cerrar_otros(yo):
    cerrar_paneles(yo)
    env = {k: v for k, v in os.environ.items() if k != "LD_PRELOAD"}   # sin gtk4-layer-shell
    try:
        p = subprocess.Popen(["swaync-client", "-cp", "-sw"], env=env, stdin=subprocess.DEVNULL,
                             stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    except OSError:
        return
    threading.Thread(target=p.wait, daemon=True).start()   # sin procesos zombi


if __name__ == "__main__":
    cerrar_paneles()
