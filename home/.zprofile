#
# ~/.zprofile  (zsh lo lee al iniciar sesión, como .bash_profile en bash)
#

# Arrancar Hyprland automáticamente al iniciar sesión en tty1, sin mostrar nada en
# la consola: pantalla limpia, sin cursor, y la salida de start-hyprland a un log
# (Hyprland guarda su propio log en /run/user/1000/hypr/*/hyprland.log).
# Sin "exec": si Hyprland se cierra o falla, no entra en un ciclo de reinicios. Como la
# consola entra sola, vlock pide la contraseña antes de dejar usar la terminal; si vlock
# no puede, se cierra la sesión.
if [ -z "${WAYLAND_DISPLAY}" ] && [ "${XDG_VTNR}" = 1 ]; then
	trap ':' INT QUIT   # Ctrl+C no debe saltarse el bloqueo (los programas no heredan esto; TSTP aquí da error en zsh)
	printf '\e[?25l'   # sin "clear": así se queda la última imagen de la animación
	mkdir -p ~/.local/state/code4u
	start-hyprland >~/.local/state/code4u/start-hyprland.log 2>&1
	printf '\e[?25h'
	clear; printf '\n  El escritorio se cerró. Escribe tu contraseña para usar la terminal.\n\n'
	vlock || exit
	trap - INT QUIT
	clear; printf '\n  Sesión cerrada.\n\n  start      volver al escritorio\n  poweroff   apagar\n  reboot     reiniciar\n\n'
fi


# programas propios (start, etc.)
export PATH="$HOME/.local/bin:$PATH"
