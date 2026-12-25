-- ╔══════════════════════════════════════════════════════════╗
-- ║  CODE4U · terminal de camiones nocturna              ║
-- ║  Hyprland 0.57 · config Lua                              ║
-- ║  Respaldo del original: ~/.config/code4u-backup-*/    ║
-- ╚══════════════════════════════════════════════════════════╝

-- Paleta (mismos hex en waybar, kitty, fuzzel, mako, hyprlock)
local C = {
    bg     = "0d0f24", pane  = "12153a", raise = "1b1f4a",
    line   = "6b79d6", dim   = "aab4f2", fg    = "f2ead8",
    accent = "e33a8e", neon  = "ff7cbd", warn  = "d8323c",
}
local function rgba(hex, a) return "rgba(" .. hex .. (a or "ff") .. ")" end

-- "Vidrio": qué tanto se ve el fondo a través de las ventanas. Se ajusta desde el
-- selector de fondos (SUPER + CTRL + W → VIDRIO) o con ~/.config/code4u/wall/vidrio.
-- opacidad 42 = lo diseñado para CODE4U; 100 = ventanas sólidas.
local V = { opacidad = 42, blur = "off" }
do
    local dir = os.getenv("XDG_STATE_HOME") or ((os.getenv("HOME") or "") .. "/.local/state")
    local f = io.open(dir .. "/code4u/vidrio", "r")
    if f then
        for line in f:lines() do
            local k, v = line:match("^(%w+)=(.*)$")
            if k then V[k] = v end
        end
        f:close()
    end
    V.opacidad = tonumber(V.opacidad) or 42
end
local vidrio_t = (1 - V.opacidad / 100) / 0.58          -- 1 = como se diseñó
local function glass(a, i)                               -- opacidad de ventana escalada
    local function s(x) return math.max(0.15, math.min(1, 1 - (1 - x) * vidrio_t)) end
    return string.format("%.2f %.2f", s(a), s(i))
end

------------------
---- MONITORS ----
------------------
-- Hz de cada pantalla: se eligen en Ajustes → Pantalla y se guardan en ~/.local/state/code4u/pantallas
-- (líneas NOMBRE=1920x1080@60). Sin nada guardado, la frecuencia más alta (highrr).
local MODOS = {}
do
    local dir = os.getenv("XDG_STATE_HOME") or ((os.getenv("HOME") or "") .. "/.local/state")
    local f = io.open(dir .. "/code4u/pantallas", "r")
    if f then
        for line in f:lines() do
            local k, v = line:match("^([%w%-]+)=(%d+x%d+@[%d%.]+)$")
            if k then MODOS[k] = v end
        end
        f:close()
    end
end

hl.monitor({
    output   = "",
    mode     = "highrr",   -- Victus 15: panel 144 Hz
    position = "auto",
    scale    = 1,      -- nativo (1.5 y 1.25 se veían gigantes)
})

-- HP Victus 15: la HDMI (cableada a la RTX 4050) es la principal, a la izquierda…
hl.monitor({
    output   = "HDMI-A-1",
    mode     = MODOS["HDMI-A-1"] or "highrr",   -- 1920x1080 @ 100 Hz
    position = "0x0",
    scale    = 1,
})

-- …y la pantalla de la laptop extendida a su derecha.
-- Sin la HDMI conectada, eDP-1 se queda sola y no importa la posición.
hl.monitor({
    output   = "eDP-1",
    mode     = MODOS["eDP-1"] or "highrr",
    position = "1920x0",
    scale    = 1,
})

-- Escritorios según las pantallas conectadas:
--   dos pantallas → 1-5 en la principal (la externa), 6-10 en la laptop
--   una sola      → 1-5 en ella; del 6 al 10 solo aparecen si tienen ventanas
-- «persistent» hace que la barra los muestre aunque estén vacíos.
local function pantallas()
    local externa, laptop = nil, nil
    for _, m in ipairs(hl.get_monitors()) do
        if m.enabled and not m.is_mirror then
            if m.name:match("^eDP") then laptop = m.name
            elseif m.name == "HDMI-A-1" or not externa then externa = m.name end
        end
    end
    return externa, laptop
end

local function reglas_escritorios(externa, laptop)
    -- al arrancar todavía no hay pantallas: se supone que están las dos y se corrige enseguida
    if not externa and not laptop then externa, laptop = "HDMI-A-1", "eDP-1" end
    local dos = externa and laptop
    for i = 1, 10 do
        hl.workspace_rule({
            workspace  = tostring(i),
            monitor    = (dos and i > 5) and laptop or externa or laptop,
            default    = i == 1 or (dos ~= nil and i == 6),
            persistent = i <= 5 or dos ~= nil,
        })
    end
end
reglas_escritorios(pantallas())

local function repartir_escritorios()
    local externa, laptop = pantallas()
    if not externa and not laptop then return end
    reglas_escritorios(externa, laptop)
    if externa and laptop then
        -- cada escritorio regresa a su pantalla, con sus ventanas
        for i = 1, 10 do
            local destino = i <= 5 and externa or laptop
            local w = hl.get_workspace(i)
            if w and w.monitor and w.monitor.name ~= destino then
                hl.dispatch(hl.dsp.workspace.move({ workspace = i, monitor = destino }))
            end
        end
        -- al reconectarse, Hyprland abre un escritorio nuevo (11): cambiarlo por uno de los suyos
        for nombre, primero in pairs({ [laptop] = 6, [externa] = 1 }) do
            local w = hl.get_active_workspace(nombre)
            if w and w.id and w.windows == 0 and (w.id < primero or w.id > primero + 4) then
                hl.dispatch(hl.dsp.focus({ workspace = primero }))
            end
        end
    else
        -- no quedarse en un escritorio vacío del 6 al 10
        local w = hl.get_active_workspace()
        if w and w.id and w.id > 5 and w.windows == 0 then
            hl.dispatch(hl.dsp.focus({ workspace = 1 }))
        end
    end
end

-- Monitor principal: si hay una pantalla externa conectada (la HDMI u otra),
-- el foco va a ella al arrancar y al conectarla, y lo que abras con atajos sale ahí.
-- En los demás casos (otra pantalla más, recargar) el foco se queda donde estaba.
-- Sin monitor externo todo se queda en la laptop (eDP-1).
local externa_anterior = pantallas()   -- nil al arrancar; al recargar, la que ya estaba
local function acomodar()
    local activo = hl.get_active_monitor()
    local foco = activo and activo.name
    repartir_escritorios()
    local externa, laptop = pantallas()
    if externa and externa ~= externa_anterior then foco = externa end
    externa_anterior = externa
    activo = hl.get_active_monitor()
    if foco and (foco == externa or foco == laptop) and not (activo and activo.name == foco) then
        hl.dispatch(hl.dsp.focus({ monitor = foco }))
    end
end

-- Con una pausa para que la pantalla termine de configurarse; si hay varios eventos
-- seguidos solo cuenta el último. Al recargar se repite porque se pierden los pendientes.
local acomodo = 0
local function acomodar_pronto()
    acomodo = acomodo + 1
    local mio = acomodo
    hl.timer(function()
        if mio == acomodo then acomodar() end
    end, { timeout = 700, type = "oneshot" })
end
for _, evento in ipairs({ "hyprland.start", "monitor.added", "monitor.removed", "config.reloaded" }) do
    hl.on(evento, acomodar_pronto)
end

-- Al conectar/desconectar un monitor, volver a poner el fondo para que cubra
-- las pantallas que haya (linux-wallpaperengine no lo hace solo).
-- Se ignoran los primeros segundos: al arrancar, el fondo lo pone AUTOSTART.
local fondo_listo, fondo_pendiente = false, 0
local function fondo_listo_pronto()
    hl.timer(function() fondo_listo = true end, { timeout = 8000, type = "oneshot" })
end
hl.on("hyprland.start", fondo_listo_pronto)
-- al recargar la config este archivo se vuelve a leer (fondo_listo regresa a false) y
-- hyprland.start ya no ocurre: sin esto el fondo dejaba de seguir a los monitores
hl.on("config.reloaded", fondo_listo_pronto)
local function refrescar_fondo()
    if not fondo_listo then return end
    fondo_pendiente = fondo_pendiente + 1
    local mio = fondo_pendiente
    hl.timer(function()
        if mio == fondo_pendiente then hl.exec_cmd("~/.config/code4u/wall/start") end
    end, { timeout = 2000, type = "oneshot" })
end
hl.on("monitor.added",   refrescar_fondo)
hl.on("monitor.removed", refrescar_fondo)

---------------------
---- MY PROGRAMS ----
---------------------
local sfx         = "~/.config/code4u/sfx/play"
local terminal    = "kitty"
local fileManager = "nemo"
local menu        = "fuzzel"
local browser     = "brave"

-------------------
---- AUTOSTART ----
-------------------
hl.on("hyprland.start", function()
    -- la compu entra sola (autologin): la sesión arranca bloqueada con el boarding pass; si no abre, se cierra
    hl.exec_cmd("~/.config/code4u/bloqueo-inicio")
    hl.exec_cmd("~/.config/code4u/wall/start")   -- fondo animado (mpvpaper) o estático (hyprpaper)
    hl.exec_cmd("~/.config/code4u/wall/pausa vigilar")   -- detiene el fondo detrás de ventanas sin transparencia
    hl.exec_cmd("~/.config/code4u/barra/tamano arrancar")   -- waybar con el tamaño de Ajustes → Apariencia
    hl.exec_cmd("~/.config/code4u/avisos arrancar")   -- avisos tipo boleto
    hl.exec_cmd("hypridle")
    hl.exec_cmd("~/.config/code4u/luz arrancar")   -- luz nocturna: horario en ~/.config/hypr/hyprsunset.conf, o apagada (Ajustes → Pantalla)
    hl.exec_cmd("~/.config/code4u/reloj/reloj servicio")   -- calendario y alarmas cargados para que abran al instante
    hl.exec_cmd("~/.config/code4u/red/red servicio")   -- panel de red cargado para que abra al instante
    hl.exec_cmd("~/.config/code4u/bt/bt servicio")   -- panel de Bluetooth cargado para que abra al instante
    hl.exec_cmd("~/.config/code4u/audio/audio servicio")   -- mezclador (clic derecho en VOL) cargado para que abra al instante
    hl.exec_cmd("kdeconnectd")   -- KDE Connect: notificaciones, archivos y batería del cel
    hl.exec_cmd("~/.config/code4u/cel/cel servicio")   -- panel CEL cargado para que abra al instante
    hl.exec_cmd("~/.config/code4u/puntero/puntero vigilar")   -- agranda el puntero al agitarlo (Ajustes → Puntero)
    hl.exec_cmd("~/.config/code4u/nvidia-boost")   -- Dynamic Boost de NVIDIA solo con MODO en MAX
    hl.exec_cmd("/usr/lib/polkit-gnome/polkit-gnome-authentication-agent-1")   -- pide la contraseña cuando una app necesita permisos
    hl.exec_cmd("udiskie --automount --notify --tray")   -- monta USBs solito
    -- blueman-applet ya no: el panel BT (bt servicio) acepta los emparejamientos y no pone ícono en la bandeja
    hl.exec_cmd("~/.config/code4u/sfx/usbwatch")
    hl.exec_cmd("command -v cliphist >/dev/null && wl-paste --type text --watch cliphist store")
    hl.exec_cmd("command -v cliphist >/dev/null && wl-paste --type image --watch cliphist store")
    hl.exec_cmd("sleep 1.5 && " .. sfx .. " depart")     -- salida del andén
end)

-- Sonidos ligados a eventos
-- (sin sonido al cambiar de escritorio; para volver a tenerlo, descomentar)
-- hl.on("workspace.active", function() hl.exec_cmd(sfx .. " ws") end)

-- Steam y Discord abren primero una ventanita de carga y luego la principal. Hyprland solo
-- recuerda el escritorio de la primera; esto manda las siguientes ahí mismo, aunque ya te
-- hayas cambiado de escritorio. Pasados 3 minutos, las ventanas nuevas abren donde estés.
local APPS_CON_CARGA = { steam = true, vesktop = true, discord = true }
local origenes = {}
hl.on("window.open", function(w)
    if not w or not w.pid or w.pid <= 0 or not w.workspace then return end
    local f = io.open("/proc/" .. w.pid .. "/environ", "rb")
    local entorno = f and f:read("a") or ""
    if f then f:close() end
    -- mismo lanzamiento = misma ficha de Hyprland (o mismo proceso, si la app la borró)
    local clave = entorno:match("HL_INITIAL_WORKSPACE_TOKEN=([%w%-]+)") or ("pid" .. w.pid)
    local ahora = os.time()
    for k, o in pairs(origenes) do
        if ahora - o.hora > 180 then origenes[k] = nil end
    end
    local o = origenes[clave]
    if not o then
        origenes[clave] = { id = w.workspace.id, hora = ahora }
    elseif APPS_CON_CARGA[(w.class or ""):lower()] and o.id > 0 and w.workspace.id ~= o.id then
        hl.dispatch(hl.dsp.window.move({ workspace = o.id, window = "address:" .. w.address, follow = false }))
    end
end)

-------------------------------
---- ENVIRONMENT VARIABLES ----
-------------------------------
-- Puntero del mouse: se elige en Ajustes → Puntero y se guarda en ~/.local/state/code4u/puntero
do
    local P = { efectivo = "code4u", tamano = "24" }
    local dir = os.getenv("XDG_STATE_HOME") or ((os.getenv("HOME") or "") .. "/.local/state")
    local f = io.open(dir .. "/code4u/puntero", "r")
    if f then
        for line in f:lines() do
            local k, v = line:match("^(%w+)=(.+)$")
            if k then P[k] = v end
        end
        f:close()
    end
    hl.env("XCURSOR_THEME", P.efectivo)
    hl.env("XCURSOR_SIZE", P.tamano)
    hl.env("HYPRCURSOR_THEME", P.efectivo)
    hl.env("HYPRCURSOR_SIZE", P.tamano)
end
-- gsettings lo escribe `puntero aplicar`; así, al agrandarlo no se avisa a todas las apps
hl.config({ cursor = { sync_gsettings_theme = false } })
hl.env("QT_QPA_PLATFORMTHEME", "qt6ct")
hl.env("GTK_THEME", "adw-gtk3-dark")
hl.env("ADW_DEBUG_COLOR_SCHEME", "prefer-dark")   -- libadwaita en oscuro sin portal

-- Gráfica híbrida (HP Victus 15: Radeon 760M + RTX 4050)
-- Hyprland dibuja en la AMD (batería); la NVIDIA sólo con `prime-run <app>`.
-- Sólo se activa si la regla udev ya está instalada (./install.sh --system),
-- si no, Hyprland elige GPU solito.
pcall(function()
    local f = io.open("/etc/udev/rules.d/90-code4u-gpus.rules", "r")
    if f then
        f:close()
        hl.env("AQ_DRM_DEVICES", "/dev/dri/amd-igpu:/dev/dri/nvidia-dgpu")
    end
end)
hl.env("ELECTRON_OZONE_PLATFORM_HINT", "auto")    -- Vesktop/Electron nativo en Wayland

-----------------------
---- LOOK AND FEEL ----
-----------------------
hl.config({
    general = {
        gaps_in     = 4,
        gaps_out    = 10,
        border_size = 2,
        col = {
            active_border   = { colors = { rgba(C.accent, "ee"), rgba(C.neon, "ee") }, angle = 45 },
            inactive_border = rgba(C.line, "59"),
        },
        resize_on_border = true,
        allow_tearing    = false,
        layout           = "dwindle",
    },

    decoration = {
        rounding = 0,            -- señalética, no tarjetas
        active_opacity   = 1.0,
        inactive_opacity = 1.0,

        shadow = {
            enabled        = true,
            range          = 18,
            render_power   = 3,
            color          = rgba(C.accent, "33"),
            color_inactive = "rgba(00000000)",
        },

        -- desenfoque del fondo detrás de las ventanas (VIDRIO → desenfoque); ayuda a leer
        blur = {
            enabled           = V.blur == "on",
            size              = 8,
            passes            = 3,
            new_optimizations = true,
            xray              = false,
        },
    },

    animations = { enabled = true },
})

-- Curva "board": arranca rápido y frena suave, como el camión entrando al andén
hl.curve("board",  { type = "bezier", points = { {0.2, 0.8},  {0.25, 1} } })
hl.curve("linear", { type = "bezier", points = { {0, 0},      {1, 1}    } })

hl.animation({ leaf = "global",     enabled = true, speed = 8,   bezier = "board" })
hl.animation({ leaf = "border",     enabled = true, speed = 5,   bezier = "board" })
hl.animation({ leaf = "windows",    enabled = true, speed = 5,   bezier = "board", style = "slide" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 3,   bezier = "board", style = "slide" })
hl.animation({ leaf = "fade",       enabled = true, speed = 3,   bezier = "board" })
hl.animation({ leaf = "layers",     enabled = true, speed = 4,   bezier = "board", style = "slide" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 4,   bezier = "board", style = "slide" })
-- sin giro del borde: con style = "loop" Hyprland redibuja todo el tiempo aunque nada se mueva (gasta batería)
hl.animation({ leaf = "borderangle",enabled = false })

hl.config({
    dwindle = { preserve_split = true },
    master  = { new_status = "master" },
})

----------------
----  MISC  ----
----------------
hl.config({
    misc = {
        force_default_wallpaper  = 0,
        disable_hyprland_logo    = true,
        disable_splash_rendering = true,
        focus_on_activate        = true,
    },
    layers = {
        allow_new_top_layers_over_existing_fullscreen = true,
    },
})

---------------
---- INPUT ----
---------------
-- Teclado, mouse y touchpad: se cambian desde la app Ajustes (~/.config/code4u/ajustes/ajustes),
-- que los guarda en ~/.local/state/code4u/entrada (clave=valor). Aquí van los valores por defecto.
local E = {
    repeat_delay = 250,   -- ms antes de empezar a repetir (default 600, se sentía lento)
    repeat_rate  = 40,    -- repeticiones por segundo (default 25)
    sensitivity  = 0,     -- velocidad del mouse, -1 a 1
    natural_scroll = true,   -- touchpad: deslizar como en el celular
    tap_to_click   = true,   -- touchpad: tocar = clic
    disable_while_typing = true,
}
do
    local dir = os.getenv("XDG_STATE_HOME") or ((os.getenv("HOME") or "") .. "/.local/state")
    local f = io.open(dir .. "/code4u/entrada", "r")
    if f then
        for line in f:lines() do
            local k, v = line:match("^([%w_]+)=(.*)$")
            if k and E[k] ~= nil then
                if type(E[k]) == "boolean" then E[k] = (v == "true") else E[k] = tonumber(v) or E[k] end
            end
        end
        f:close()
    end
end

hl.config({
    input = {
        kb_layout    = "latam,us",   -- SUPER + Espacio cambia entre español (con ñ) e inglés
        kb_options   = "",
        repeat_delay = E.repeat_delay,
        repeat_rate  = E.repeat_rate,
        follow_mouse = 1,
        sensitivity  = E.sensitivity,
        touchpad = {
            natural_scroll       = E.natural_scroll,
            tap_to_click         = E.tap_to_click,
            disable_while_typing = E.disable_while_typing,
        },
    },
})

-- Teclado USB externo (HCT): no tiene Alt derecho, así que su Alt izquierdo
-- hace de AltGr (Alt izq + Q = @). El de la laptop queda igual.
for _, name in ipairs({ "hengchangtong--hct-usb-entry-keyboard", "hengchangtong--hct-usb-entry-keyboard-1" }) do
    hl.device({
        name       = name,
        kb_layout  = "latam,us",
        kb_options = "lv3:lalt_switch",
    })
end

hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })

---------------------
---- KEYBINDINGS ----
---------------------
local mainMod = "SUPER"

hl.bind(mainMod .. " + RETURN", hl.dsp.exec_cmd(terminal))
hl.bind(mainMod .. " + Q",      hl.dsp.window.close())   -- cerrar ventana
hl.bind(mainMod .. " + C",      hl.dsp.window.close())
hl.bind(mainMod .. " + T",      hl.dsp.exec_cmd(terminal))
hl.bind(mainMod .. " + SHIFT + RETURN", hl.dsp.exec_cmd("kitty -e zellij attach -c code4u"))   -- terminal con zellij
hl.bind(mainMod .. " + M",      hl.dsp.exec_cmd("command -v hyprshutdown >/dev/null 2>&1 && hyprshutdown || hyprctl dispatch 'hl.dsp.exit()'"))
hl.bind(mainMod .. " + E",      hl.dsp.exec_cmd(fileManager))
hl.bind(mainMod .. " + B",      hl.dsp.exec_cmd(browser))
hl.bind(mainMod .. " + V",      hl.dsp.exec_cmd("~/.config/code4u/clip"))          -- historial del portapapeles
hl.bind(mainMod .. " + I",      hl.dsp.exec_cmd("~/.config/code4u/ajustes/ajustes"))   -- app de Ajustes
hl.bind(mainMod .. " + CTRL + W", hl.dsp.exec_cmd("~/.config/code4u/wall/pick"))     -- selector de fondos (también como app "Fondos de pantalla")
hl.bind(mainMod .. " + SHIFT + V", hl.dsp.window.float({ action = "toggle" }))  -- ventana flotante
hl.bind(mainMod .. " + F",      hl.dsp.window.fullscreen())
hl.bind(mainMod .. " + SPACE",  hl.dsp.exec_cmd("~/.config/code4u/teclado/teclado cambiar"))   -- idioma del teclado: español ↔ inglés (como en Windows); las apps se abren tocando SUPER
hl.bind(mainMod .. " + R",      hl.dsp.exec_cmd(menu))
hl.bind(mainMod .. " + L",      hl.dsp.exec_cmd("pidof hyprlock || (" .. sfx .. " lock & hyprlock)")) -- boleto

-- SUPER solo (soltar) = launcher rofi (Ctrl+Tab cambia a ARCHIVOS / VENTANAS)
hl.bind("SUPER + SUPER_L", hl.dsp.exec_cmd("pkill -x rofi || (" .. sfx .. " launch & rofi -show drun)"), { release = true })
-- SUPER+SHIFT+M = silenciar/activar efectos de sonido
hl.bind(mainMod .. " + SHIFT + M", hl.dsp.exec_cmd("~/.config/code4u/sfx/toggle"))
hl.bind(mainMod .. " + P",      hl.dsp.window.pseudo())
hl.bind(mainMod .. " + J",      hl.dsp.layout("togglesplit"))
hl.bind(mainMod .. " + SHIFT + R", hl.dsp.exec_cmd("~/.config/code4u/barra/tamano arrancar"))
hl.bind(mainMod .. " + N",      hl.dsp.exec_cmd("~/.config/code4u/solo_uno.py; swaync-client -t -sw"))   -- centro de avisos
hl.bind(mainMod .. " + SHIFT + N", hl.dsp.exec_cmd("swaync-client -d -sw"))  -- no molestar

-- Capturas (~/.config/code4u/shot): guardan en ~/Imágenes/Capturas + portapapeles
hl.bind("Print",                     hl.dsp.exec_cmd("~/.config/code4u/shot region"))
hl.bind("SHIFT + Print",             hl.dsp.exec_cmd("~/.config/code4u/shot screen"))
hl.bind("ALT + Print",               hl.dsp.exec_cmd("~/.config/code4u/shot window"))
hl.bind(mainMod .. " + SHIFT + S",   hl.dsp.exec_cmd("~/.config/code4u/shot region"))   -- como en Windows
hl.bind(mainMod .. " + SHIFT + W",   hl.dsp.exec_cmd("~/.config/code4u/shot window"))
hl.bind(mainMod .. " + SHIFT + A",   hl.dsp.exec_cmd("~/.config/code4u/shot edit"))     -- capturar y anotar

-- Grabar pantalla, color, emojis, luz nocturna, calculadora
hl.bind(mainMod .. " + SHIFT + G",   hl.dsp.exec_cmd("~/.config/code4u/grabar"))        -- grabar (otra vez = detener)
hl.bind(mainMod .. " + ALT + G",     hl.dsp.exec_cmd("~/.config/code4u/grabar mic"))    -- grabar con micrófono
hl.bind(mainMod .. " + SHIFT + C",   hl.dsp.exec_cmd("~/.config/code4u/color"))         -- copiar un color de la pantalla
hl.bind(mainMod .. " + period",      hl.dsp.exec_cmd("~/.config/code4u/emoji"))         -- emojis, como en Windows
hl.bind(mainMod .. " + SHIFT + L",   hl.dsp.exec_cmd("~/.config/code4u/luz"))           -- luz nocturna
hl.bind("XF86Calculator",            hl.dsp.exec_cmd("gnome-calculator"))
hl.bind("switch:on:Lid Switch",      hl.dsp.exec_cmd("~/.config/code4u/tapa cerrada"), { locked = true })   -- al cerrar la tapa (Ajustes → Energía)

-- Foco con flechas
hl.bind(mainMod .. " + left",  hl.dsp.focus({ direction = "left" }))
hl.bind(mainMod .. " + right", hl.dsp.focus({ direction = "right" }))
hl.bind(mainMod .. " + up",    hl.dsp.focus({ direction = "up" }))
hl.bind(mainMod .. " + down",  hl.dsp.focus({ direction = "down" }))

-- SUPER + TAB: pasar a la siguiente ventana del escritorio (y ponerla al frente)
hl.bind(mainMod .. " + TAB", function()
    hl.dispatch(hl.dsp.window.cycle_next())
    hl.dispatch(hl.dsp.window.bring_to_top())
end)

-- Mover la ventana activa; en la orilla brinca a la otra pantalla
for _, dir in ipairs({ "left", "right", "up", "down" }) do
    hl.bind(mainMod .. " + SHIFT + " .. dir, hl.dsp.window.move({ direction = dir }))
end

-- Paradas (workspaces) 1-10
for i = 1, 10 do
    local key = i % 10
    hl.bind(mainMod .. " + " .. key,         hl.dsp.focus({ workspace = i }))
    hl.bind(mainMod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = i }))
end

hl.bind(mainMod .. " + S",         hl.dsp.workspace.toggle_special("magic"))
hl.bind(mainMod .. " + ALT + S",   hl.dsp.window.move({ workspace = "special:magic" }))

hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mainMod .. " + mouse_up",   hl.dsp.focus({ workspace = "e-1" }))

hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- Teclas multimedia
local MULTI = {
    XF86AudioRaiseVolume  = { "~/.config/code4u/osd vol up",   true },   -- true = se repite al dejarla presionada
    XF86AudioLowerVolume  = { "~/.config/code4u/osd vol down", true },
    XF86AudioMute         = { "~/.config/code4u/osd vol mute", false },
    XF86AudioMicMute      = { "~/.config/code4u/osd mic mute", false },
    XF86MonBrightnessUp   = { "~/.config/code4u/osd bri up",   true },
    XF86MonBrightnessDown = { "~/.config/code4u/osd bri down", true },
    XF86AudioNext  = { "playerctl next",       false },
    XF86AudioPause = { "playerctl play-pause", false },
    XF86AudioPlay  = { "playerctl play-pause", false },
    XF86AudioPrev  = { "playerctl previous",   false },
}

-- Ajustes → Teclas especiales (~/.local/state/code4u/teclas; el formato está en code4u/teclas/teclas)
do
    local propias, pares, invertir = {}, {}, false
    local dir = os.getenv("XDG_STATE_HOME") or ((os.getenv("HOME") or "") .. "/.local/state")
    local f = io.open(dir .. "/code4u/teclas", "r")
    if f then
        for line in f:lines() do
            local c = {}
            for campo in (line .. "\t"):gmatch("([^\t]*)\t") do c[#c + 1] = campo end
            if c[1] == "tecla" and c[2] and c[2] ~= "" then propias[c[2]] = c[3] or ""
            elseif c[1] == "fn" then invertir = (c[2] == "invertir")
            elseif c[1] == "par" and c[2] and c[3] then pares[c[2]] = c[3] end
        end
        f:close()
    end

    -- modo Fn al revés: F6 hace lo multimedia y Fn+F6 manda F6. Solo sin SHIFT/CTRL/ALT/SUPER (ALT+F4 sigue igual).
    -- En una laptop solo cambia su teclado; uno externo se queda como viene.
    local internos = { "at-translated-set-2-keyboard", "hp-wmi-hotkeys", "video-bus", "video-bus-1",
                       "asus-wmi-hotkeys", "ideapad-extra-buttons", "thinkpad-extra-buttons", "acer-wmi-hotkeys",
                       "dell-wmi-hotkeys", "intel-hid-events" }
    local laptop = false
    local bat = io.open("/sys/class/power_supply/BAT0/capacity") or io.open("/sys/class/power_supply/BAT1/capacity")
    if bat then laptop = true; bat:close() end
    local function solo(dentro) return laptop and { inclusive = dentro, list = internos } or nil end

    local volteadas = {}
    if invertir then
        for tecla, multi in pairs(pares) do
            local m = MULTI[multi]
            if m and not propias[multi] and not propias[tecla] then
                volteadas[multi] = true
                hl.bind(tecla, hl.dsp.exec_cmd(m[1]), { locked = true, repeating = m[2], device = solo(true) })
                hl.bind(multi, hl.dsp.send_shortcut({ mods = "", key = tecla, window = "activewindow" }),
                        { repeating = true, device = solo(true) })
            end
        end
    end
    for tecla, m in pairs(MULTI) do
        if not propias[tecla] and (laptop or not volteadas[tecla]) then
            hl.bind(tecla, hl.dsp.exec_cmd(m[1]),
                    { locked = true, repeating = m[2], device = volteadas[tecla] and solo(false) or nil })
        end
    end
    for combo, orden in pairs(propias) do
        pcall(hl.unbind, combo)   -- lo que tú elegiste gana
        hl.bind(combo, orden ~= "" and hl.dsp.exec_cmd(orden) or hl.dsp.no_op())   -- vacío = no hace nada
    end
end

--------------------------------
---- WINDOWS AND WORKSPACES ----
--------------------------------
hl.window_rule({
    name  = "suppress-maximize-events",
    match = { class = ".*" },
    suppress_event = "maximize",
})

hl.window_rule({
    name  = "fix-xwayland-drags",
    match = { class = "^$", title = "^$", xwayland = true, float = true, fullscreen = false, pin = false },
    no_focus = true,
})

-- Ventanitas utilitarias flotando al centro
hl.window_rule({
    name  = "ajustes",
    match = { class = "^(org.code4u.ajustes)$" },
    float = true,
    center = true,
    size  = "1000 700",
})

hl.window_rule({
    name  = "float-utils",
    match = { class = "^(pavucontrol|org.pulseaudio.pavucontrol|nm-connection-editor|blueman-manager)$" },
    float = true,
    center = true,
    size  = "900 560",
})

-- Capas: launcher y notifs entran deslizando, como letrero de andén
hl.layer_rule({ name = "nl-launcher", match = { namespace = "^launcher$" },      animation = "popin 92%", dim_around = true })
hl.layer_rule({ name = "nl-notifs",   match = { namespace = "^notifications$" }, animation = "slide right" })
hl.layer_rule({ name = "nl-swaync",   match = { namespace = "^swaync-control-center$" }, animation = "slide right" })
-- slurp (selección de capturas): sin animación al cerrar, si no el borde magenta sale en la foto
hl.layer_rule({ name = "nl-slurp",    match = { namespace = "^selection$" },     no_anim = true })
hl.layer_rule({ name = "nl-captura",  match = { namespace = "^code4u-captura$" }, no_anim = true })   -- capturas: la pausa aparece de golpe
hl.layer_rule({ name = "nl-bar",      match = { namespace = "^waybar$" },        animation = "slide top" })
hl.layer_rule({ name = "nl-paneles",  match = { namespace = "^code4u-(reloj|red|bt|cel|audio)$" }, animation = "slide top" }) -- calendario, alarmas, red, Bluetooth, CEL y mezclador bajan desde la barra

-- Explorador (Nemo, Thunar) translúcido como kitty / Vesktop (GTK3 no respeta rgba en CSS)
hl.window_rule({
    name    = "thunar-glass",
    match   = { class = "^([Tt]hunar|[Nn]emo)$" },
    opacity = glass(0.72, 0.65),
})

-- Spotify translúcido como Thunar (CEF no deja fondo rgba: opacidad de ventana)
hl.window_rule({
    name    = "spotify-glass",
    match   = { class = "^([Ss]potify)$" },
    opacity = glass(0.75, 0.68),
})

-- Discord: sin opacidad de ventana, para que fotos y transmisiones se vean sólidas.
-- El vidrio de los fondos lo pone solo el CSS (vesktop/settings/quickCss.css).
