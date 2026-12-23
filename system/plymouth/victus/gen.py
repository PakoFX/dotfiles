#!/usr/bin/env python3
# Genera los cuadros de las animaciones de arranque "victus" a partir del logo del firmware.
#   gen.py LOGO.png SALIDA/ [variante ...]
# LOGO.png: la imagen BGRT de la laptop (1920x1080, logo VICTUS al centro), sacada de
#   /sys/firmware/acpi/bgrt/image. Cada variante queda en SALIDA/<variante>/frame-N.png:
#   un recuadro de 480x360 centrado en el logo, sobre negro, que Plymouth pone en el
#   mismo lugar donde lo dibuja el firmware (así no "brinca" al pasar del logo de HP).
import math, os, sys
from PIL import Image, ImageChops, ImageDraw, ImageFilter

W, H = 480, 360                 # tamaño del recuadro animado
FRAMES = 60                     # 2 s a 30 cuadros por segundo
LOGO_BOX = (888, 488, 1032, 616)  # dónde está el logo en la imagen del firmware


def load_logo(path):
    full = Image.open(path).convert("L")
    cx, cy = (LOGO_BOX[0] + LOGO_BOX[2]) // 2, (LOGO_BOX[1] + LOGO_BOX[3]) // 2
    box = (cx - W // 2, cy - H // 2, cx + W // 2, cy + H // 2)
    return full.crop(box)       # logo blanco sobre negro, ya centrado en el recuadro


def lx(v):  # coordenadas del logo dentro del recuadro
    return v


L0, T0 = W // 2 - 72, H // 2 - 64        # esquina sup. izq. del logo en el recuadro
L1, T1 = W // 2 + 72, H // 2 + 64        # esquina inf. der.


def to_rgba(gray):
    """Blanco sobre negro → blanco con transparencia (Plymouth lo pone sobre negro)."""
    img = Image.new("RGBA", gray.size, (255, 255, 255, 0))
    img.putalpha(gray)
    return img


def respira(logo, i):
    """Halo suave que crece y se apaga detrás del logo."""
    t = (1 - math.cos(2 * math.pi * i / FRAMES)) / 2
    halo = logo.filter(ImageFilter.GaussianBlur(14)).point(lambda v: int(v * (0.25 + 0.9 * t)))
    return ImageChops.lighter(halo, logo)


def linea(logo, i):
    """Línea fina bajo VICTUS que sale del centro hacia los lados y se desvanece."""
    t = i / FRAMES
    img = logo.copy()
    d = ImageDraw.Draw(img)
    half = int(150 * min(1, t / 0.6))
    alpha = int(255 * (1 if t < 0.6 else 1 - (t - 0.6) / 0.4))
    y = T1 + 26
    d.line((W // 2 - half, y, W // 2 + half, y), fill=alpha, width=2)
    return img


def puntos(logo, i):
    """Tres puntos que se encienden en secuencia."""
    img = logo.copy()
    d = ImageDraw.Draw(img)
    y = T1 + 34
    for k in range(3):
        phase = (i / FRAMES - k * 0.18) % 1
        b = max(0.18, math.sin(math.pi * min(1, phase / 0.5))) if phase < 0.5 else 0.18
        x = W // 2 + (k - 1) * 22
        r = 3 + int(1.5 * b)
        d.ellipse((x - r, y - r, x + r, y + r), fill=int(255 * b))
    return img


def anillo(logo, i):
    """Arco fino girando bajo el logo."""
    img = logo.copy()
    d = ImageDraw.Draw(img)
    cx, cy, r = W // 2, T1 + 48, 14
    start = 360 * i / FRAMES
    d.ellipse((cx - r, cy - r, cx + r, cy + r), outline=45, width=2)
    d.arc((cx - r, cy - r, cx + r, cy + r), start, start + 90, fill=255, width=2)
    return img


def escaneo(logo, i):
    """Logo atenuado con una franja de luz que lo recorre de arriba abajo."""
    t = i / FRAMES
    y0 = T0 - 30 + (T1 - T0 + 60) * t
    mask = Image.new("L", (W, H), 0)
    md = ImageDraw.Draw(mask)
    for dy in range(-22, 23):
        md.line((0, y0 + dy, W, y0 + dy), fill=int(255 * (1 - abs(dy) / 22)))
    base = logo.point(lambda v: int(v * 0.45))
    lit = ImageChops.multiply(logo, mask)
    return ImageChops.lighter(base, lit)


def barra(logo, i):
    """Barra de progreso (en el arranque real avanza con el progreso de verdad)."""
    t = i / (FRAMES - 1)
    img = logo.copy()
    d = ImageDraw.Draw(img)
    y, half = T1 + 34, 90
    d.rectangle((W // 2 - half, y, W // 2 + half, y + 2), fill=40)
    d.rectangle((W // 2 - half, y, W // 2 - half + int(2 * half * t), y + 2), fill=255)
    return img


# ---------------------------------------------------------------------------
# Variantes con más animación: una INTRO que se ve una vez (el logo "se arma")
# y luego un LOOP. Devuelven gris (blanco sobre negro) o RGBA (con color).
# ---------------------------------------------------------------------------
import random

INTRO = 45                       # 1.5 s de intro


def ease(t):                     # entrada suave
    t = max(0.0, min(1.0, t))
    return 1 - (1 - t) ** 3


def fade(img, a):
    return img.point(lambda v: int(v * max(0.0, min(1.0, a))))


def halo(logo, k, radius=14):
    return fade(logo.filter(ImageFilter.GaussianBlur(radius)), k)


def split_logo(logo):
    """(la V, el texto VICTUS) por separado."""
    v, txt = logo.copy(), logo.copy()
    ImageDraw.Draw(v).rectangle((0, T0 + 80, W, H), fill=0)
    ImageDraw.Draw(txt).rectangle((0, 0, W, T0 + 80), fill=0)
    return v, txt


def shift(img, dx=0, dy=0):
    return ImageChops.offset(img, int(dx), int(dy))


# 1) ENSAMBLE: las dos mitades de la V entran desde los lados, el texto aparece
#    letra a letra con un destello, y luego respira con un brillo que la cruza.
def ensamble_intro(logo, i):
    v, txt = split_logo(logo)
    t = i / (INTRO - 1)
    left, right = v.copy(), v.copy()
    ImageDraw.Draw(left).rectangle((W // 2, 0, W, H), fill=0)
    ImageDraw.Draw(right).rectangle((0, 0, W // 2, H), fill=0)
    e = ease(t / 0.6)
    img = ImageChops.lighter(shift(left, -160 * (1 - e)), shift(right, 160 * (1 - e)))
    img = fade(img, e)
    # texto: se descubre de izquierda a derecha
    k = max(0.0, (t - 0.45) / 0.55)
    mask = Image.new("L", (W, H), 0)
    edge = L0 + (L1 - L0 + 40) * ease(k)
    ImageDraw.Draw(mask).rectangle((0, 0, edge, H), fill=255)
    img = ImageChops.lighter(img, ImageChops.multiply(txt, mask))
    if 0.55 < t:
        flash = 1 - abs((t - 0.78) / 0.22)
        img = ImageChops.lighter(img, halo(v, max(0, flash) * 1.4, 18))
    return img


def ensamble(logo, i):
    return brillo(logo, i)


# 2) PARTÍCULAS: cientos de puntos vuelan y forman el logo; luego titilan.
_PTS = None


def _particles(logo):
    global _PTS
    if _PTS is None:
        rnd = random.Random(7)
        px = [(x, y) for y in range(H) for x in range(W) if logo.getpixel((x, y)) > 180]
        rnd.shuffle(px)
        pts = []
        for (x, y) in px[:1400]:
            a = rnd.uniform(0, 2 * math.pi)
            r = rnd.uniform(180, 320)
            pts.append((x, y, W / 2 + r * math.cos(a), H / 2 + r * math.sin(a), rnd.uniform(0, 0.35), rnd.random()))
        _PTS = pts
    return _PTS


def particulas_intro(logo, i):
    t = i / (INTRO - 1)
    img = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(img)
    for (x, y, sx, sy, delay, _) in _particles(logo):
        e = ease((t - delay) / (1 - delay))
        px, py = sx + (x - sx) * e, sy + (y - sy) * e
        d.point((px, py), fill=int(255 * min(1, 0.3 + e)))
    if t > 0.75:
        img = ImageChops.lighter(img, fade(logo, (t - 0.75) / 0.25))
    return img


def particulas(logo, i):
    img = logo.copy()
    d = ImageDraw.Draw(img)
    rnd = random.Random(i // 3)
    # chispas que se desprenden del logo y suben
    for (x, y, _, _, _, ph) in _particles(logo)[::9]:
        k = ((i / FRAMES) + ph) % 1
        if k < 0.5:
            d.point((x + 6 * math.sin(ph * 9 + k * 6), y - 60 * k), fill=int(255 * (1 - 2 * k)))
    t = (1 - math.cos(2 * math.pi * i / FRAMES)) / 2
    return ImageChops.lighter(img, halo(logo, 0.2 + 0.5 * t))


# 3) BRILLO: destello diagonal que cruza el logo + halo que respira.
def brillo(logo, i):
    t = i / FRAMES
    base = ImageChops.lighter(logo.point(lambda v: int(v * 0.82)),
                              halo(logo, 0.25 + 0.35 * (1 - math.cos(2 * math.pi * t)) / 2))
    mask = Image.new("L", (W, H), 0)
    md = ImageDraw.Draw(mask)
    pos = -120 + (W + 240) * ((t * 1.6) % 1.6) / 1.0
    for dx in range(-26, 27):
        a = int(255 * (1 - abs(dx) / 26) ** 1.5)
        md.line((pos + dx - 120, 0, pos + dx + 120, H), fill=a)
    shine = ImageChops.multiply(logo, mask)
    return ImageChops.lighter(base, ImageChops.lighter(shine, halo(shine, 0.9, 8)))


def brillo_intro(logo, i):
    t = i / (INTRO - 1)
    return ImageChops.lighter(fade(logo, ease(t)), halo(logo, 1.2 * math.sin(math.pi * t), 22))


# 4) GLITCH: el logo con cortes y separación roja/cian en ráfagas.
def _glitch(logo, i, strength):
    rnd = random.Random(i * 31)
    r, g, b = logo.copy(), logo.copy(), logo.copy()
    if strength > 0:
        r = shift(r, -int(6 * strength), 0)
        b = shift(b, int(6 * strength), 0)
        for _ in range(int(6 * strength) + 1):
            y = rnd.randint(T0 - 10, T1 + 10)
            h = rnd.randint(2, 10)
            dx = rnd.randint(-25, 25) * strength
            for ch in (r, g, b):
                band = ch.crop((0, y, W, y + h))
                ch.paste(shift(band, dx), (0, y))
    img = Image.merge("RGB", (r, g, b))
    # líneas de barrido
    sc = Image.new("L", (W, H), 255)
    sd = ImageDraw.Draw(sc)
    for y in range(0, H, 3):
        sd.line((0, y, W, y), fill=200)
    img = ImageChops.multiply(img, Image.merge("RGB", (sc, sc, sc)))
    a = img.convert("L").point(lambda v: min(255, v * 2))
    out = img.convert("RGBA")
    out.putalpha(a)
    return out


def glitch(logo, i):
    bursts = {5, 6, 7, 31, 32, 47, 48, 49}
    return _glitch(logo, i, 1.0 if i in bursts else 0.15)


def glitch_intro(logo, i):
    t = i / (INTRO - 1)
    return _glitch(fade(logo, ease(t / 0.5)), i, 1.6 * (1 - t))


# 5) ÓRBITA: dos luces con estela girando alrededor del logo.
def orbita(logo, i):
    img = ImageChops.lighter(logo, halo(logo, 0.35))
    trail = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(trail)
    for k in range(2):
        for s in range(26):
            a = 2 * math.pi * ((i - s * 0.45) / FRAMES + k / 2)
            x, y = W / 2 + 150 * math.cos(a), H / 2 + 6 + 62 * math.sin(a)
            r = 3.2 - s * 0.1
            d.ellipse((x - r, y - r, x + r, y + r), fill=int(255 * (1 - s / 26) ** 2))
    trail = ImageChops.lighter(trail, trail.filter(ImageFilter.GaussianBlur(4)))
    return ImageChops.lighter(img, trail)


def orbita_intro(logo, i):
    t = i / (INTRO - 1)
    return ImageChops.lighter(fade(logo, ease(t)), fade(orbita(logo, i), ease(t) * 0.6))


# 6) ONDAS: anillos de luz que salen de la V como sonar.
def ondas(logo, i):
    img = logo.copy()
    ring = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(ring)
    cx, cy = W / 2, T0 + 40
    for k in range(3):
        t = ((i / FRAMES) + k / 3) % 1
        r = 40 + 200 * t
        d.ellipse((cx - r, cy - r * 0.55, cx + r, cy + r * 0.55), outline=int(200 * (1 - t) ** 1.5), width=2)
    ring = ImageChops.lighter(ring, ring.filter(ImageFilter.GaussianBlur(3)))
    return ImageChops.lighter(img, ring)


def ondas_intro(logo, i):
    return brillo_intro(logo, i)


# 7) ELÉCTRICO: una luz que corre por el contorno de la V y del texto.
_EDGE = None


def eletrico_edge(logo):
    global _EDGE
    if _EDGE is None:
        _EDGE = logo.filter(ImageFilter.FIND_EDGES).point(lambda v: 255 if v > 60 else 0)
    return _EDGE


def electrico(logo, i):
    edge = eletrico_edge(logo)
    t = i / FRAMES
    ang = Image.new("L", (W, H), 0)
    px = ang.load()
    cx, cy = W / 2, H / 2
    a0 = 2 * math.pi * t
    for y in range(T0 - 4, T1 + 4):
        for x in range(L0 - 4, L1 + 4):
            a = math.atan2(y - cy, x - cx)
            dd = (a - a0) % (2 * math.pi)
            if dd < 2.4:
                px[x, y] = int(255 * (1 - dd / 2.4) ** 0.7)
    run = ImageChops.multiply(edge, ang)
    thick = run.filter(ImageFilter.MaxFilter(3))
    run = ImageChops.lighter(thick, thick.filter(ImageFilter.GaussianBlur(5)).point(lambda v: min(255, v * 4)))
    base = logo.point(lambda v: int(v * 0.45))
    return ImageChops.lighter(base, run)


def electrico_intro(logo, i):
    t = i / (INTRO - 1)
    edge = eletrico_edge(logo)
    return ImageChops.lighter(fade(edge, ease(t / 0.5)), fade(logo, ease((t - 0.4) / 0.6) * 0.7))


VARIANTS = {f.__name__: f for f in (respira, linea, puntos, anillo, escaneo, barra,
                                    ensamble, particulas, brillo, glitch, orbita, ondas, electrico)}
INTROS = {"ensamble": ensamble_intro, "particulas": particulas_intro, "brillo": brillo_intro,
          "glitch": glitch_intro, "orbita": orbita_intro, "ondas": ondas_intro,
          "electrico": electrico_intro}


# 8) PARTÍCULAS + GLITCH: los puntos forman el logo y al encajar hay una ráfaga de
#    glitch; en el loop, glitch rojo/cian con chispas que suben.
def _sparks(logo, i):
    img = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(img)
    for (x, y, _, _, _, ph) in _particles(logo)[::9]:
        k = ((i / FRAMES) + ph) % 1
        if k < 0.5:
            d.point((x + 6 * math.sin(ph * 9 + k * 6), y - 60 * k), fill=int(255 * (1 - 2 * k)))
    return to_rgba(img)


def particulas_glitch_intro(logo, i):
    split_at = 34
    if i < split_at:
        return particulas_intro(logo, int(i * (INTRO - 1) / split_at))
    t = (i - split_at) / (INTRO - 1 - split_at)
    return _glitch(logo, i, 1.6 * (1 - t) + 0.15)


def particulas_glitch(logo, i):
    out = glitch(logo, i)
    out.alpha_composite(_sparks(logo, i))
    return out


VARIANTS["particulas_glitch"] = particulas_glitch
INTROS["particulas_glitch"] = particulas_glitch_intro


_FEATHER = None


def feather():
    """Máscara que se desvanece hacia los bordes del recuadro, para que las partículas que
    entran o salen no se corten en línea recta (se notaba un "recuadro" sobre el negro)."""
    global _FEATHER
    if _FEATHER is None:
        m = Image.new("L", (W, H), 0)
        px = m.load()
        for y in range(H):
            for x in range(W):
                d = min(x, W - 1 - x, y, H - 1 - y)
                px[x, y] = 255 if d >= 40 else int(255 * (d / 40) ** 1.5)
        _FEATHER = m
    return _FEATHER


def save(img, path):
    img = img if img.mode == "RGBA" else to_rgba(img)
    r, g, b, a = img.split()
    # píxeles casi negros con algo de opacidad pintaban una "neblina" gris sobre el fondo
    lum = Image.merge("RGB", (r, g, b)).convert("L").point(lambda v: 0 if v < 10 else 255)
    a = ImageChops.multiply(ImageChops.multiply(a, lum), feather())
    img.putalpha(a)
    img.save(path)


def main():
    logo_path, out = sys.argv[1], sys.argv[2]
    names = sys.argv[3:] or list(VARIANTS)
    logo = load_logo(logo_path)
    for name in names:
        d = os.path.join(out, name)
        os.makedirs(d, exist_ok=True)
        if name in INTROS:
            for i in range(INTRO):
                save(INTROS[name](logo, i), os.path.join(d, f"intro-{i}.png"))
        for i in range(FRAMES):
            save(VARIANTS[name](logo, i), os.path.join(d, f"frame-{i}.png"))
        print(name)


if __name__ == "__main__":
    main()
