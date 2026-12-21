# Punteros propios: convierte e instala lo que se descarga (lo usa puntero/puntero).
#   temas de Linux   → .tar.gz/.xz/.zst/.bz2, .zip, .7z, .rar o carpeta con cursors/
#   packs de Windows → lo mismo, con archivos .cur/.ani dentro
#   una sola figura  → .cur, .ani, .png o un cursor de Linux
# Lo que viene en un archivo descargado se trata como datos: nunca se ejecuta nada.
import io, itertools, os, re, shutil, stat, struct, subprocess, tarfile, tempfile, threading, unicodedata, zipfile

LIMITE = 1 << 30        # bytes ya descomprimidos
ARCHIVOS = 50000
HONDO = 12              # carpetas dentro de carpetas
SALIDA = 400 << 20      # bytes instalados por importación
TEMAS = 40
RESERVADOS = ("code4u", "propio", "default", "hicolor", "Papirus")
TAMANOS = (24, 36, 48, 72, 96, 144)
MARCA = "X-Code4u-Importado=1"

# figura exacta → (nombres del tema de Linux, claves de install.inf, palabras en el nombre del archivo)
WINDOWS = [
    ("nwse-resize size_fdiag nw-resize se-resize top_left_corner bottom_right_corner", "dgn1", r"dgn1|diag\w*[ _-]*(resize)?[ _-]*1|nwse|size1"),
    ("nesw-resize size_bdiag ne-resize sw-resize top_right_corner bottom_left_corner", "dgn2", r"dgn2|diag\w*[ _-]*(resize)?[ _-]*2|nesw|size2"),
    ("ew-resize size_hor h_double_arrow sb_h_double_arrow e-resize w-resize col-resize left_side right_side", "horz", r"horz|horiz|size3|(^|[^a-z])ew([^a-z]|$)|sizewe"),
    ("ns-resize size_ver v_double_arrow sb_v_double_arrow n-resize s-resize row-resize top_side bottom_side", "vert", r"vert|size4|(^|[^a-z])ns([^a-z]|$)|sizens"),
    ("not-allowed crossed_circle forbidden circle no-drop dnd-no-drop", "unavailiable unavailable", r"unavail|forbid|not?[ _-]*allow|(^|[^a-z])no([^a-z]|$)"),
    ("progress left_ptr_watch half-busy", "work", r"work|appstart|background|progress"),
    ("wait watch", "busy", r"busy|wait|loading"),
    ("help question_arrow whats_this left_ptr_help", "help", r"help"),
    ("crosshair cross tcross cell plus", "cross", r"cross|precis"),
    ("text xterm ibeam vertical-text", "text", r"text|beam"),
    ("pointer hand2 hand1 hand pointing_hand", "link", r"link|hand(?!w)"),
    ("grab openhand grabbing closedhand dnd-move move fleur all-scroll size_all", "move", r"move|sizeall|size[ _-]*all"),
    ("default left_ptr arrow top_left_arrow", "pointer", r"arrow|normal|pointer|default|cursor"),
]


class NoSirve(Exception):
    """El mensaje se le enseña al usuario."""


def leer(ruta, maximo, raiz=None):
    """Bytes de un archivo normal (no tuberías ni dispositivos), con tope; raiz = no salirse de ahí."""
    real = os.path.realpath(ruta)
    if raiz and not real.startswith(raiz + os.sep):
        raise OSError("apunta fuera de la carpeta")
    fd = os.open(real, os.O_RDONLY | os.O_NONBLOCK | os.O_CLOEXEC)
    with os.fdopen(fd, "rb") as f:
        st = os.fstat(fd)
        if not stat.S_ISREG(st.st_mode) or st.st_size > maximo:
            raise OSError("no es un archivo normal o es muy grande")
        return f.read(maximo)


# ---------------------------------------------------------------- .cur / .ani / .png → XCursor
def premultiplicar(im):
    """BGRA premultiplicado, como lo guarda XCursor."""
    r, g, b, a = im.convert("RGBa").split()
    from PIL import Image
    return Image.merge("CMYK", (b, g, r, a)).tobytes()


def leer_cur(d):
    """(imagen RGBA, x, y) del tamaño más grande de un .cur/.ico."""
    from PIL import Image
    _, _, n = struct.unpack_from("<HHH", d)
    ents = [struct.unpack_from("<BBBBHHII", d, 6 + 16 * i) for i in range(n)]
    w, _, _, _, x, y, largo, pos = max(ents, key=lambda e: (e[0] or 256, e[6]))
    # medidas de adentro, antes de decodificar: la tabla puede decir otra cosa
    dentro = d[pos:pos + 24]
    if dentro[:8] == b"\x89PNG\r\n\x1a\n":
        aw, ah = struct.unpack_from(">II", dentro, 16)
    else:
        aw, ah = struct.unpack_from("<ii", dentro, 4)
        ah = abs(ah) // 2   # el BMP trae dibujo + máscara
    if not (0 < aw <= 512 and 0 < ah <= 512):
        raise ValueError("cuadro demasiado grande")
    if dentro[:4] == b"\x89PNG":
        im = Image.open(io.BytesIO(d[pos:pos + largo]), formats=["PNG"])
    else:   # como ícono de una sola imagen: Pillow ya sabe leer el BMP y su máscara
        bits = struct.unpack_from("<H", dentro, 14)[0]
        ico = struct.pack("<HHH", 0, 1, 1) + struct.pack("<BBBBHHII", aw % 256, ah % 256, 0, 0, 1, bits, largo, 22)
        im = Image.open(io.BytesIO(ico + d[pos:pos + largo]), formats=["ICO"])
    if max(im.size) > 512:   # lo que Pillow va a decodificar, por si el archivo trae dos medidas
        raise ValueError("cuadro demasiado grande")
    im = im.convert("RGBA")
    if im.width > 128:       # de sobra para el tamaño más grande que se usa, y no llena la memoria
        f = 128 / im.width
        im, x, y = im.resize((128, max(1, round(im.height * f)))), round(x * f), round(y * f)
    return im, x, y


def leer_ani(d):
    """[(imagen, x, y, ms)] de un .ani."""
    iconos, ritmos, orden, jif = [], [], [], 6

    def trozos(ini, fin):
        while ini + 8 <= fin:
            ident, largo = struct.unpack_from("<4sI", d, ini)
            yield ident, ini + 8, min(ini + 8 + largo, fin)
            ini += 8 + largo + (largo & 1)
    for ident, a, b in trozos(12, len(d)):
        if ident == b"anih":
            jif = struct.unpack_from("<9I", d, a)[7] or 6
        elif ident == b"rate":
            ritmos = struct.unpack_from(f"<{min((b - a) // 4, 200)}I", d, a)
        elif ident == b"seq ":
            orden = struct.unpack_from(f"<{min((b - a) // 4, 200)}I", d, a)
        elif ident == b"LIST" and d[a:a + 4] == b"fram":
            iconos += [leer_cur(d[x:y]) for i, x, y in itertools.islice(trozos(a + 4, b), max(0, 200 - len(iconos))) if i == b"icon"]
    orden = [i for i in (orden or range(len(iconos))) if i < len(iconos)]
    return [(*iconos[k], min(60000, round((ritmos[i] if i < len(ritmos) else jif) * 1000 / 60))) for i, k in enumerate(orden)]


def convertir(ruta, punta, xcursor, cuadros_x):
    """Bytes XCursor de un .cur/.ani/.png/cursor de Linux. punta: dónde está el clic si es una imagen."""
    from PIL import Image
    try:
        d = leer(ruta, 64 << 20)
        if d[:4] == b"Xcur":
            return xcursor(cuadros_x(d))   # se vuelve a armar: a Hyprland solo le llega algo bien formado
        if d[:4] == b"RIFF" and d[8:12] == b"ACON":
            cuadros = leer_ani(d)
        elif d[:4] in (b"\0\0\2\0", b"\0\0\1\0"):
            cuadros = [(*leer_cur(d), 0)]
        else:
            im = Image.open(io.BytesIO(d))
            if im.width > 2048 or im.height > 2048:
                raise NoSirve("Esa imagen es muy grande; usa una de 256×256 o menos.")
            im = im.convert("RGBA")
            cuadros = [(im, round(im.width * punta[0]), round(im.height * punta[1]), 0)]
        if not cuadros:
            raise ValueError("sin imágenes")
        out = []
        # con muchos cuadros, menos tamaños: el archivo no se dispara
        for nominal in TAMANOS if len(cuadros) <= 60 else TAMANOS[:4]:   # nominal 24 = dibujo de 32 px, igual que en Windows y los demás temas
            for im, x, y, ms in cuadros:
                f = nominal * 4 / 3 / max(im.size)
                w, h = max(1, round(im.width * f)), max(1, round(im.height * f))
                out.append((nominal, w, h, round(x * f), round(y * f), ms,
                            premultiplicar(im.convert("RGBa").resize((w, h), Image.LANCZOS))))
        return xcursor(out)
    except NoSirve:
        raise
    except Exception as ex:
        raise NoSirve(f"No pude leer «{os.path.basename(ruta)}» como puntero.") from ex


# ---------------------------------------------------------------- descomprimir
def descomprimir(ruta, destino):
    """Solo archivos normales dentro de destino, con límite de tamaño y de cantidad."""
    def revisar(cuantos, total):
        if cuantos > ARCHIVOS or total > LIMITE:
            raise NoSirve("Ese archivo descomprimido es demasiado grande para ser un tema de punteros.")

    def hondura(ruta_interna):
        if ruta_interna.replace("\\", "/").count("/") > HONDO:
            raise NoSirve("Ese archivo tiene demasiadas carpetas para ser un tema de punteros.")

    def filtro(m, d):
        try:
            return tarfile.data_filter(m, d)
        except tarfile.FilterError:   # rutas o enlaces que salen de la carpeta: se saltan
            return None
    if tarfile.is_tarfile(ruta):
        with tarfile.open(ruta) as t:
            cuantos = total = 0
            for m in t:
                cuantos, total = cuantos + 1, total + m.size
                revisar(cuantos, total)
                hondura(m.name)
            t.extractall(destino, filter=filtro)
    elif zipfile.is_zipfile(ruta):
        with zipfile.ZipFile(ruta) as z:
            infos = z.infolist()
            revisar(len(infos), sum(i.file_size for i in infos))
            for i in infos:
                hondura(i.filename)
            z.extractall(destino)
    elif shutil.which("7z"):
        cuantos = total = 0
        with subprocess.Popen(["7z", "l", "-slt", "-p", "--", ruta], stdin=subprocess.DEVNULL, text=True,
                              errors="replace", stdout=subprocess.PIPE, stderr=subprocess.DEVNULL) as pr:
            reloj = threading.Timer(60, pr.kill)
            reloj.start()
            try:
                dentro = False   # antes de la línea de guiones habla del archivo mismo
                while l := pr.stdout.readline(65536):
                    dentro = dentro or l.startswith("----------")
                    if dentro and l.startswith("Path = "):
                        cuantos += 1
                        hondura(l[7:])
                    elif dentro and l.startswith("Size = ") and l[7:].strip().isdigit():
                        total += int(l[7:])
                    revisar(cuantos, total)
            except BaseException:
                pr.kill()
                raise
            finally:
                reloj.cancel()
        if pr.returncode or not cuantos:
            raise NoSirve("No pude abrir ese archivo. Usa .tar.gz, .tar.xz, .zip, .7z, .cur o .ani.")
        if subprocess.run(["7z", "x", "-y", "-p", f"-o{destino}", "--", ruta], capture_output=True, timeout=300).returncode:
            raise NoSirve("No pude descomprimir ese archivo (¿está dañado o tiene contraseña?).")
    else:
        raise NoSirve("No pude abrir ese archivo.")


# ---------------------------------------------------------------- instalar
def ident(nombre, iconos, prefijo=""):
    """Nombre de carpeta seguro y que no exista."""
    base = unicodedata.normalize("NFKD", nombre).encode("ascii", "ignore").decode()
    base = prefijo + (re.sub(r"[^\w+-]+", "-", base).strip("-_+")[:60] or "puntero")
    if not prefijo and base.startswith(RESERVADOS):
        base = "tema-" + base
    n, i = base, 2
    while os.path.lexists(os.path.join(iconos, n)) or os.path.lexists(os.path.join("/usr/share/icons", n)):
        n, i = f"{base}-{i}", i + 1
    return n


def instalar(archivos, nombre, iconos, prefijo=""):
    """archivos: {nombre de figura: bytes, o str = enlace a otra figura}. Regresa el id del tema."""
    ide = ident(nombre, iconos, prefijo)
    os.makedirs(iconos, exist_ok=True)
    tmp = tempfile.mkdtemp(prefix=".code4u-importar-", dir=iconos)
    try:
        os.chmod(tmp, 0o755)
        c = os.path.join(tmp, "cursors")
        os.mkdir(c)
        for n, d in archivos.items():
            if isinstance(d, str):
                os.symlink(d, os.path.join(c, n))
            else:
                with open(os.path.join(c, n), "wb") as f:
                    f.write(d)
        limpio = re.sub(r"[\x00-\x1f]+", " ", nombre).strip()[:60]
        with open(os.path.join(tmp, "index.theme"), "w") as f:
            f.write(f"[Icon Theme]\nName={limpio}\nInherits=Adwaita\n{MARCA}\n")
        os.rename(tmp, os.path.join(iconos, ide))
    except BaseException:
        shutil.rmtree(tmp, ignore_errors=True)
        raise
    return ide


def tema_linux(c, raiz, xcursor, cuadros_x):
    """{nombre: bytes|enlace} de una carpeta cursors/, sin nada que apunte fuera de raiz."""
    out, vistos = {}, {}
    for n in sorted(os.listdir(c)):
        try:
            st = os.stat(os.path.join(c, n))
            clave = (st.st_dev, st.st_ino)   # enlaces simbólicos y duros: se guarda una sola vez
            if clave in vistos:
                out[n] = vistos[clave]
                continue
            out[n] = xcursor(cuadros_x(leer(os.path.join(c, n), 64 << 20, raiz)))
            vistos[clave] = n
            if sum(len(d) for d in out.values() if isinstance(d, bytes)) > SALIDA:
                raise NoSirve("Ese tema es demasiado grande.")
        except (OSError, ValueError):   # roto, dañado o no es un cursor
            continue
    return out


def heredar(clave, hallados):
    """Figuras de un tema más las que le faltan y toma de otros temas del mismo paquete (Inherits)."""
    juntas, vistos, cola = {}, set(), [clave]
    while cola:   # en orden de prioridad y cada tema una sola vez
        c = cola.pop(0)
        if c in vistos or c not in hallados:
            continue
        vistos.add(c)
        figs, _, padres = hallados[c]
        for n, d in figs.items():   # cada enlace se resuelve en su propio tema, antes de mezclar
            juntas.setdefault(n, figs[d] if isinstance(d, str) else d)
        cola = padres + cola
    out, primero = {}, {}
    for n, d in juntas.items():   # lo repetido vuelve a ser enlace
        out[n] = primero.get(id(d), d)
        primero.setdefault(id(d), n)
    return out


def padres_tema(carpeta, raiz):
    for f in ("index.theme", "cursor.theme"):
        try:
            m = re.search(r"(?m)^Inherits\s*=\s*(.+)$", leer(os.path.join(carpeta, f), 1 << 20, raiz).decode(errors="replace"))
            if m:
                return [x for x in re.split(r"[,;\s]+", m[1].strip().strip('"')) if x][:5]
        except OSError:
            pass
    return []


def nombre_tema(carpeta, defecto, raiz):
    for f in ("index.theme", "cursor.theme"):
        try:
            m = re.search(r"(?m)^Name\s*=\s*(.+)$", leer(os.path.join(carpeta, f), 1 << 20, raiz).decode(errors="replace"))
            if m:
                return m[1].strip()
        except OSError:
            pass
    return defecto


def pack_windows(carpeta, archivos, raiz, xcursor, cuadros_x):
    """{nombre: bytes|enlace} de una carpeta con .cur/.ani; usa install.inf si viene y si no, los nombres."""
    por_nombre = {a.lower(): a for a in archivos}
    inf = {}
    for a in os.listdir(carpeta):
        if a.lower().endswith(".inf"):
            try:
                crudo = leer(os.path.join(carpeta, a), 1 << 20, raiz)
            except OSError:
                continue
            t = crudo.decode("utf-16" if crudo[:2] in (b"\xff\xfe", b"\xfe\xff") else "latin-1", errors="replace")
            for k, v in re.findall(r'(?m)^\s*(\w+)\s*=\s*"?([^"\r\n]+?)"?\s*$', t):
                if v.lower() in por_nombre:
                    inf[k.lower()] = por_nombre[v.lower()]
    out, usados = {}, set()
    for nombres, claves, patron in WINDOWS:
        a = next((inf[k] for k in claves.split() if k in inf), None) or next(
            (x for x in sorted(archivos) if x not in usados and x not in inf.values()
             and re.search(patron, os.path.splitext(x)[0].lower())), None)
        if not a:
            continue
        usados.add(a)
        try:
            d = convertir(os.path.join(carpeta, a), (0, 0), xcursor, cuadros_x)
        except NoSirve:
            continue
        nombres = nombres.split()
        out[nombres[0]] = d
        out.update((n, nombres[0]) for n in nombres[1:])
    return out


def importar(ruta, iconos, xcursor, cuadros_x):
    """Instala todos los temas que haya en un archivo o carpeta. Regresa sus ids."""
    defecto = re.sub(r"(\.tar)?\.\w{1,4}$", "", os.path.basename(ruta.rstrip("/"))) or "Mis punteros"
    with tempfile.TemporaryDirectory(prefix=".puntero-", dir=os.path.expanduser("~/.cache")) as tmp:
        if os.path.isdir(ruta):
            raiz = os.path.realpath(ruta)
            if raiz in (os.path.expanduser("~"), "/"):
                raise NoSirve("Elige la carpeta del tema, no toda tu carpeta personal.")
        else:
            if not os.path.isfile(ruta):
                raise NoSirve("Eso no es un archivo que se pueda abrir.")
            raiz = os.path.realpath(tmp)
            descomprimir(ruta, raiz)
        ids, vistos, hypr, salida, hallados = [], 0, False, 0, {}
        for d, subs, archivos in os.walk(raiz):
            vistos += 1 + len(archivos)
            if vistos > ARCHIVOS:
                raise NoSirve("Esa carpeta tiene demasiadas cosas; elige solo la del tema.")
            subs.sort()
            if d[len(raiz):].count(os.sep) >= HONDO:
                subs.clear()
            hypr = hypr or "manifest.hl" in archivos or "manifest.toml" in archivos
            nombre = defecto if d == raiz else os.path.basename(d)
            clave, padres = d, []
            if os.path.basename(d) == "cursors":
                figs = tema_linux(d, raiz, xcursor, cuadros_x)
                padre = os.path.dirname(d)
                nombre = nombre_tema(padre, defecto if d == raiz or padre == raiz else os.path.basename(padre), raiz)
                padres = padres_tema(padre, raiz)
                clave = os.path.basename(padre) if os.path.basename(padre) not in hallados else d
            else:
                win = [a for a in archivos if a.lower().endswith((".cur", ".ani")) and not os.path.islink(os.path.join(d, a))]
                figs = pack_windows(d, win, raiz, xcursor, cuadros_x) if win else {}
            salida += sum(len(x) for x in figs.values() if isinstance(x, bytes))
            if salida > SALIDA and not hallados:
                raise NoSirve("Ese tema es demasiado grande.")
            if len(hallados) >= TEMAS or salida > SALIDA:
                break   # con los que ya se leyeron basta
            if figs:
                hallados[clave] = (figs, nombre, padres)
        salida = 0
        for clave, (_, nombre, _) in hallados.items():
            figs = heredar(clave, hallados)
            if not ("default" in figs or "left_ptr" in figs or "arrow" in figs):
                continue
            salida += sum(len(x) for x in figs.values() if isinstance(x, bytes))   # ya con lo heredado
            if salida > SALIDA:
                if ids:
                    break
                raise NoSirve("Ese tema es demasiado grande.")
            ids.append(instalar(figs, nombre, iconos))
        if not ids:
            raise NoSirve("Ese tema solo trae el formato «hyprcursor»; busca su versión XCursor." if hypr else
                          "Ahí no encontré un tema de punteros. Si es un .cur o .ani suelto, ponlo en la figura que quieras.")
        return ids


def importar_figura(ruta, figura, nombres, iconos, xcursor, cuadros_x):
    """Un archivo suelto para una figura. Regresa el id que se guarda para esa figura."""
    punta = {"flecha": (0, 0), "ayuda": (0, 0), "mano": (0.4, 0)}.get(figura, (0.5, 0.5))
    d = convertir(ruta, punta, xcursor, cuadros_x)
    return instalar({nombres[0]: d, **{n: nombres[0] for n in nombres[1:]}},
                    os.path.splitext(os.path.basename(ruta))[0], iconos, f"propio-{figura}-")
