"""Disegna il ballo del Soffio, un robot, a partire dal suo disegno di sempre, e lo scrive in game/art/ballo_soffio_corpo.png.
Uso: python3 tools/ballo_soffio.py, poi un import del progetto. Serve Pillow.

Fotogrammi in fila, tutti di FRAME quadretti; il centro del fotogramma è il centro del disegno di sempre. Le maniche di sempre
si tolgono e si ridisegnano ad angolo retto. La testa, cappuccio e volto nero, è quella di sempre e si sposta tutta d'un pezzo:
di quanto lo dice `head` nelle pose, e gli occhi si spostano uguale. La veste si muove a tre blocchi, e l'orlo arriva un passo
dopo."""
import math
import os
from PIL import Image
from ballo import ART, CLEAR, FRAME, GREYS, INK, LIGHT, outlined, strip

OLD = (44, 64)
AT = ((FRAME[0] - OLD[0]) // 2, (FRAME[1] - OLD[1]) // 2)
# La testa nel disegno di sempre: fin dove arrivano il cappuccio, e sotto il volto con il suo bordo.
HOOD_LAST = 11
FACE_LAST = 31
# Dove finisce la veste, tolte le maniche: riga, primo e ultimo quadretto.
SIDES = [(13, 15, 28), (16, 13, 30), (40, 13, 31), (46, 10, 34), (47, 9, 35), (63, 9, 35)]
# Le righe dove la veste si spezza nei suoi tre blocchi: petto, vita, orlo.
WAIST = 36
HEM = 46
SHOULDERS = ((11, 16), (32, 16))

# Le pose. Spostamenti in quadretti: testa (di lato e in giù), petto, vita, orlo, quanto si alza ogni spalla.
# Braccia: gomito e mano. Il lato è quello di chi guarda.
POSES = [
    dict(name="su e giù", head=(-3, 0), chest=-1, waist=1, hem=0, up=(0, 0), left=((-4, 16), (-4, -1)), right=((47, 16), (47, 34))),
    dict(name="su e giù, rinculo", head=(-3, 0), chest=-1, waist=1, hem=1, up=(0, 0), left=((-4, 17), (-6, 1)), right=((47, 17), (50, 33))),
    dict(name="giù e su", head=(3, 0), chest=1, waist=-1, hem=1, up=(0, 0), left=((-4, 16), (-4, 34)), right=((47, 16), (47, -1))),
    dict(name="giù e su, rinculo", head=(3, 0), chest=1, waist=-1, hem=-1, up=(0, 0), left=((-4, 17), (-7, 33)), right=((47, 17), (49, 1))),
    dict(name="spento", head=(0, 4), chest=0, waist=0, hem=0, up=(-1, -1), left=((-3, 15), (-3, 33)), right=((46, 15), (46, 33))),
    dict(name="penzola a destra", head=(2, 4), chest=0, waist=0, hem=1, up=(-1, -1), left=((-3, 15), (6, 31)), right=((46, 15), (55, 31))),
    dict(name="penzola a sinistra", head=(-2, 4), chest=0, waist=0, hem=-1, up=(-1, -1), left=((-3, 15), (-12, 31)), right=((46, 15), (37, 31))),
    dict(name="girato a destra", head=(5, 0), chest=3, waist=1, hem=-1, up=(0, 0), left=((8, 38), (25, 38)), right=((39, 31), (57, 31))),
    dict(name="girato a sinistra", head=(-5, 0), chest=-3, waist=-1, hem=1, up=(0, 0), left=((4, 31), (-14, 31)), right=((35, 38), (18, 38))),
    dict(name="spalla sinistra", head=(4, 1), chest=0, waist=-2, hem=-1, up=(6, -2), left=((3, 27), (-13, 27)), right=((41, 36), (56, 36))),
    dict(name="spalla destra", head=(-4, 1), chest=0, waist=2, hem=-2, up=(-2, 6), left=((2, 36), (-13, 36)), right=((40, 27), (56, 27))),
    dict(name="mani in alto", head=(0, -3), chest=0, waist=0, hem=2, up=(1, 1), left=((-4, 15), (-4, -2)), right=((47, 15), (47, -2))),
]
# Che fotogramma si vede a ogni mezzo battito, per otto battiti.
STEPS = [0, 1, 2, 3, 4, 5, 4, 6, 7, 7, 8, 8, 9, 10, 11, 11]


def put(image, x, y, colour):
    x, y = x + AT[0], y + AT[1]
    if 0 <= x < FRAME[0] and 0 <= y < FRAME[1]:
        image.putpixel((x, y), colour)


def get(image, x, y):
    x, y = x + AT[0], y + AT[1]
    return image.getpixel((x, y)) if 0 <= x < FRAME[0] and 0 <= y < FRAME[1] else CLEAR


def layer():
    return Image.new("RGBA", FRAME, CLEAR)


def between(y):
    for (a, *v), (b, *w) in zip(SIDES, SIDES[1:]):
        if y <= b:
            k = max(0.0, (y - a) / (b - a))
            return [round(p + (q - p) * k) for p, q in zip(v, w)]
    return SIDES[-1][1:]


def tube(image, a, b, ra, rb, tones):
    """Stoffa attorno a un osso da `a` a `b`, in ombra dalla parte opposta alla luce, con le pieghe per il lungo."""
    dx, dy = b[0] - a[0], b[1] - a[1]
    long2 = dx * dx + dy * dy or 1
    r = max(ra, rb)
    for y in range(math.floor(min(a[1], b[1]) - r), math.ceil(max(a[1], b[1]) + r) + 1):
        for x in range(math.floor(min(a[0], b[0]) - r), math.ceil(max(a[0], b[0]) + r) + 1):
            k = max(0.0, min(1.0, ((x - a[0]) * dx + (y - a[1]) * dy) / long2))
            nx, ny = x - a[0] - dx * k, y - a[1] - dy * k
            radius = ra + (rb - ra) * k
            if nx * nx + ny * ny > radius * radius:
                continue
            lit = (nx * LIGHT[0] + ny * LIGHT[1]) / radius
            put(image, x, y, GREYS[tones[max(0, min(len(tones) - 1, int((lit + 1) / 2 * len(tones))))]])


def wrinkles(image, a, b, tones):
    """Le pieghe di traverso, storte: stoffa vecchia, non un tubo."""
    dx, dy = b[0] - a[0], b[1] - a[1]
    far = math.hypot(dx, dy)
    ux, uy = dx / far, dy / far
    for n, along in enumerate(range(4, int(far) - 2, 4)):
        for i in range(-3 + n % 2, 3 - (n + 1) % 2):
            j = along + i * (0.6 if n % 2 else -0.5)
            x, y = round(a[0] + ux * j - uy * i), round(a[1] + uy * j + ux * i)
            if get(image, x, y)[3]:
                put(image, x, y, GREYS[2])
                if get(image, x + 1, y)[3]:
                    put(image, x + 1, y, GREYS[tones[3]])


def curtain(image, shoulder, elbow, side, more=9):
    """La manica che pende dal braccio teso: a strisce, strappata in fondo, più lunga di `more` verso il corpo."""
    first, last = sorted((round(shoulder[0]), round(elbow[0])))
    wide = last - first
    if wide < 8:
        return
    drops = (9, 11, 8, 12, 15, 13, 7, 9, 14, 11, 6, 8, 13, 10, 7, 11)
    folds = (3, 3, 4, 3, 2, 3, 4, 3, 3, 2, 4, 3, 3, 2)
    for x in range(first, last + 1):
        away = (x - first if side > 0 else last - x)
        top = round(shoulder[1] + (elbow[1] - shoulder[1]) * away / wide)
        drop = drops[away % len(drops)] + round(more * (1 - away / wide))
        for y in range(top, top + drop):
            tone = folds[away % len(folds)]
            put(image, x, y, GREYS[2 if y > top + drop - 4 or (x * 5 + y * 3) % 23 == 0 else tone])


def hand(image, wrist, way):
    """Quattro dita d'osso aperte a rastrello, e il pollice."""
    bones = layer()
    ux, uy = way
    px, py = -uy, ux

    def dot(along, across, tone):
        put(bones, round(wrist[0] + ux * along + px * across), round(wrist[1] + uy * along + py * across), GREYS[tone])
    for i in range(0, 8):  # l'osso del braccio che esce dalla manica
        dot(i / 2 - 1, 0, 7)
        dot(i / 2 - 1, 1, 5)
    for i in range(0, 5):
        for j in range(-6, 7):
            dot(3 + i / 2, j / 2, 7 if j < 4 else 5)
    for finger, far in ((-3, 4.5), (-1, 6), (1, 6), (3, 5)):
        for i in range(0, int(far * 2)):
            dot(5 + i / 2, finger, 8 if i < 3 or i > 6 else 6)
    image.alpha_composite(outlined(bones))


def arm(image, shoulder, elbow, palm, side):
    """Dalla spalla al gomito, e ad angolo retto fino alla mano."""
    cloth = layer()
    tones = (2, 3, 4, 5, 6) if side < 0 else (2, 3, 3, 4, 5)
    curtain(cloth, shoulder, elbow, side)
    far = math.hypot(palm[0] - elbow[0], palm[1] - elbow[1])
    ux, uy = (palm[0] - elbow[0]) / far, (palm[1] - elbow[1]) / far
    cuff = (elbow[0] + ux * (far - 7), elbow[1] + uy * (far - 7))
    if abs(ux) > 0.9:
        curtain(cloth, cuff, elbow, -1 if ux > 0 else 1, 3)
    image.alpha_composite(outlined(cloth))
    hand(image, (cuff[0] + ux * 2, cuff[1] + uy * 2), (ux, uy))
    sleeve = layer()
    tube(sleeve, elbow, cuff, 3.6, 4.8, tones)
    wrinkles(sleeve, elbow, cuff, tones)
    # La bocca della manica: buia, e sfrangiata.
    for i in range(-5, 6):
        for j in range(0, 7):
            x, y = round(cuff[0] + ux * j - uy * i), round(cuff[1] + uy * j + ux * i)
            if j > 2 + (i * 7 % 3):
                put(sleeve, x, y, CLEAR)
            elif get(sleeve, x, y)[3] and j > (i * 7 % 3):
                put(sleeve, x, y, GREYS[2])
    image.alpha_composite(outlined(sleeve))
    upper = layer()
    tube(upper, shoulder, elbow, 4.4, 3.8, tones)
    wrinkles(upper, shoulder, elbow, tones)
    # Il gomito: una piega netta, come uno snodo.
    for x, y, tone in ((0, 0, 1), (1, 0, 1), (0, 1, 1), (1, 1, 1), (-1, -1, 7), (0, -1, 7), (-1, 0, 7)):
        put(upper, round(elbow[0]) + x, round(elbow[1]) + y, GREYS[tone])
    image.alpha_composite(outlined(upper))


def robe(old, pose):
    body = layer()
    for y in range(13, OLD[1]):
        first, last = between(y)
        dx = pose["chest"] if y < WAIST else pose["waist"] if y < HEM else pose["hem"]
        for x in range(first, last + 1):
            # Sopra, dietro al volto, la veste non c'era: si ripete il petto.
            colour = old.getpixel((x, y if y > 32 else 33 + y % 3))
            if colour[3] == 0:
                if y >= HEM:
                    continue
                colour = GREYS[3]
            elif colour == INK and y < HEM and x in (first, first + 1, last - 1, last):
                colour = GREYS[3]
            if y in (WAIST - 1, HEM - 1) and colour != INK:
                colour = GREYS[2]  # dove i blocchi si separano
            put(body, x + dx, y, colour)
    return outlined(body)


def head(old, eyes):
    """I quadretti della testa: il cappuccio, e il volto con il suo bordo chiaro. Sotto `eyes`, aperti quanto possono, è nero."""
    found = {}
    for y in range(0, FACE_LAST + 1):
        row = [x for x in range(OLD[0]) if old.getpixel((x, y))[3]]
        if y > HOOD_LAST:
            black = [x for x in range(14, 30) if old.getpixel((x, y)) == INK]
            row = range(min(black) - 2, max(black) + 3)
        for x in row:
            if 10 < x < 32:
                found[x, y] = old.getpixel((x, y))
    for y in range(OLD[1]):
        for x in range(eyes.width):
            if eyes.getpixel((x, y))[3]:
                found[x % OLD[0], y] = INK
    return found


def frame(old, eyes, pose):
    image = layer()
    image.alpha_composite(robe(old, pose))
    chest = pose["chest"]
    arms = [(SHOULDERS[i], pose[side], pose["up"][i], sign) for i, (side, sign) in enumerate((("left", -1), ("right", 1)))]
    if pose["chest"] < 0:
        arms.reverse()
    # Il braccio che passa davanti al petto per ultimo.
    arms.sort(key=lambda a: 8 < a[1][1][0] < 36)
    for (x, y), (elbow, palm), up, sign in arms:
        arm(image, (x + chest, y - up), elbow, palm, sign)
    top = layer()
    for (x, y), colour in head(old, eyes).items():
        put(top, x + pose["head"][0], y + pose["head"][1], colour)
    image.alpha_composite(outlined(top))
    return image


def build():
    old = Image.open(os.path.join(ART, "soffio_corpo.png")).convert("RGBA").crop((0, 0) + OLD)
    eyes = Image.open(os.path.join(ART, "soffio_occhi.png")).convert("RGBA")
    return strip([frame(old, eyes, pose) for pose in POSES])


if __name__ == "__main__":
    image = build()
    image.save(os.path.join(ART, "ballo_soffio_corpo.png"))
    print(image.size, "occhi:", [list(pose["head"]) for pose in POSES])
