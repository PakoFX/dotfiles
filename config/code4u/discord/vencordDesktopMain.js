// Discord inactivo según TODA la compu, no solo su ventana.
// hypridle crea $XDG_RUNTIME_DIR/code4u-fuera tras 5 min sin mouse ni teclado y lo borra al volver
// (ese tiempo se cambia solo en hypridle.conf).
// Vesktop carga esta carpeta con su opción oficial "vencordDir" (la pone ./instalar); aquí solo se agrega
// eso y se sigue con el Vencord de siempre, que se actualiza solo en sessionData/vencordFiles.
// Necesita el plugin CustomIdle encendido. Si algo falla, Discord abre igual y se queda «En línea».
const fs = require("fs"), path = require("path");
const real = path.join(__dirname, "../sessionData/vencordFiles/vencordDesktopMain.js");
try {
    const { app } = require("electron");
    const FUERA = path.join(process.env.XDG_RUNTIME_DIR || "/tmp", "code4u-fuera");
    const MS = Number(process.env.CODE4U_INACTIVO_MS) || 60000;   // ya con el aviso puesto, basta 1 min sin usar Discord
    // en la página: devuelve "ok" cuando ya quedó puesto
    const poner = fuera => `(() => { try {
        const p = window.Vencord?.Plugins?.plugins?.CustomIdle;
        if (!p || !Vencord.Settings.plugins.CustomIdle.enabled) return "espera";
        window.__code4uFuera = ${fuera};
        p.getIdleTimeout = () => window.__code4uFuera ? ${MS} : Infinity;
        if (!${fuera} && Vencord.Webpack.findStore("IdleStore")?.isIdle())
            Vencord.Webpack.Common.FluxDispatcher.dispatch({ type: "IDLE", idle: false });
        return "ok";
    } catch (e) { return "error " + e.message } })()`;
    app.on("web-contents-created", (_e, wc) => {
        let puesto = null;
        wc.on("did-finish-load", () => puesto = null);
        const reloj = setInterval(async () => {
            if (wc.isDestroyed()) return clearInterval(reloj);
            if (!/^https:\/\/((ptb|canary)\.)?discord\.com\//.test(wc.getURL())) return;
            const fuera = fs.existsSync(FUERA);
            if (fuera === puesto) return;
            try { if (await wc.executeJavaScript(poner(fuera)) === "ok") puesto = fuera; } catch {}
        }, 5000);
        wc.on("destroyed", () => clearInterval(reloj));
    });
} catch (e) { console.error("code4u discord:", e); }
try {
    module.exports = require(real);
} catch (e) {
    if (fs.existsSync(real)) throw e;   // un error del propio Vencord: que lo maneje Vesktop
    // Falta el Vencord normal. Con vencordDir puesto Vesktop no lo repone: se quita y se reinicia,
    // y él lo descarga otra vez. (Para volver a tener esto: ./instalar)
    const estado = path.join(__dirname, "../state.json");
    const s = JSON.parse(fs.readFileSync(estado, "utf8"));
    delete s.vencordDir;
    fs.writeFileSync(estado + ".tmp", JSON.stringify(s, null, 4));
    fs.renameSync(estado + ".tmp", estado);
    const { app } = require("electron");
    app.relaunch();
    app.exit(0);
}
