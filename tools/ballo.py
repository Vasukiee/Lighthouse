"""Disegna il ballo del Palombaro, a partire dal suo disegno di sempre, e lo scrive in game/art.
Uso: python3 tools/ballo.py, poi un import del progetto. Serve Pillow.

ballo_palombaro_corpo.png e _occhi.png, e gli stessi per ballo_palombaro_rotto: fotogrammi in fila, tutti di FRAME quadretti.
Il centro del fotogramma è il centro del disegno di sempre, e gli scarponi stanno dove stanno lì.
Le braccia di sempre si tolgono e si ridisegnano; il resto si sposta a righe intere: i piedi fermi, le anche, le spalle e il
casco ognuno per conto suo."""
import math
import os
from PIL import Image

ART = os.path.join(os.path.dirname(__file__), "..", "game", "art")
OLD = (54, 64)
FRAME = (96, 88)
AT = ((FRAME[0] - OLD[0]) // 2, (FRAME[1] - OLD[1]) // 2)
GREYS = {n: tuple(bytes.fromhex(h)) + (255,) for n, h in enumerate(
    ("0d1115", "2a333b", "46525b", "65737d", "84939d", "a5b1b9", "c6d0d5", "e8eef1"), 1)}
INK = GREYS[1]
CLEAR = (0, 0, 0, 0)
LIGHT = (-0.62, -0.78)

# Dove finisce il busto, tolte le braccia: riga, primo e ultimo quadretto. In mezzo si va per gradi.
SIDES = [(24, 14, 40), (27, 12, 42), (31, 12, 42), (35, 14, 40), (42, 15, 39), (47, 13, 40), (54, 12, 41), (56, 12, 41)]
HEAD_LAST = 23
HIPS = 46
LEGS_LAST = 55
HOSE_FROM = 42
# Gli scarponi: dove comincia la suola, quanto è larga, la riga della suola.
BOOTS = [(5, 18, 61), (30, 18, 63)]

# Le pose. Spostamenti in quadretti: anche, spalle, casco (di lato e in giù), quanto si piegano le ginocchia, quanto è alzato
# ogni scarpone. Braccia: gomito, mano, punta del dito (None se è un pugno). `look`: dove guarda l'occhio.
POSES = [
    dict(name="dito al cielo", hips=-4, chest=0, head=(3, -2), knees=0, boots=(0, 0), right=((53, 17), (61, 4), (67, -7)), left=((0, 40), (11, 46), None), look=(2, -2)),
    dict(name="dito al cielo, molleggio", hips=-3, chest=0, head=(2, 1), knees=2, boots=(0, 0), right=((54, 20), (61, 7), (67, -3)), left=((1, 42), (11, 47), None), look=(2, -2)),
    dict(name="dito a terra", hips=4, chest=-1, head=(-4, 2), knees=1, boots=(0, 0), right=((30, 42), (10, 50), (-3, 56)), left=((-1, 37), (9, 41), None), look=(-2, 2)),
    dict(name="dito a terra, molleggio", hips=3, chest=-1, head=(-3, 4), knees=3, boots=(0, 0), right=((31, 44), (12, 51), (0, 56)), left=((0, 39), (9, 43), None), look=(-2, 2)),
    dict(name="anca a destra", hips=7, chest=-2, head=(-5, 0), knees=0, boots=(2, 0), right=((55, 38), (46, 46), None), left=((-1, 40), (14, 46), None), look=(2, 0)),
    dict(name="anca a destra, molleggio", hips=4, chest=-1, head=(-3, 2), knees=2, boots=(0, 0), right=((54, 40), (44, 47), None), left=((0, 41), (13, 47), None), look=(2, 0)),
    dict(name="anca a sinistra", hips=-7, chest=2, head=(5, 0), knees=0, boots=(0, 2), right=((55, 40), (39, 46), None), left=((-2, 38), (6, 46), None), look=(-2, 0)),
    dict(name="anca a sinistra, molleggio", hips=-4, chest=1, head=(3, 2), knees=2, boots=(0, 0), right=((54, 41), (41, 47), None), left=((-1, 40), (8, 47), None), look=(-2, 0)),
    dict(name="carica", hips=-2, chest=0, head=(0, 4), knees=4, boots=(0, 0), right=((53, 43), (47, 31), None), left=((0, 43), (10, 48), None), look=(0, 2)),
]
# Che fotogramma si vede a ogni mezzo battito, per otto battiti.
STEPS = [0, 1, 2, 3, 0, 1, 2, 3, 4, 5, 6, 7, 4, 6, 4, 8]


def between(table, y):
    for (a, *v), (b, *w) in zip(table, table[1:]):
        if y <= b:
            k = max(0.0, (y - a) / (b - a))
            return [round(p + (q - p) * k) for p, q in zip(v, w)]
    return table[-1][1:]


def put(image, x, y, colour):
    x, y = x + AT[0], y + AT[1]
    if 0 <= x < FRAME[0] and 0 <= y < FRAME[1]:
        image.putpixel((x, y), colour)


def put_over(image, x, y, colour):
    """Solo dove c'è già qualcosa."""
    if get(image, x, y)[3]:
        put(image, x, y, colour)


def get(image, x, y):
    x, y = x + AT[0], y + AT[1]
    return image.getpixel((x, y)) if 0 <= x < FRAME[0] and 0 <= y < FRAME[1] else CLEAR


def outlined(layer):
    """Un contorno d'inchiostro tutto attorno."""
    out = layer.copy()
    w, h = layer.size
    for y in range(h):
        for x in range(w):
            if layer.getpixel((x, y))[3] == 0 and any(0 <= x + i < w and 0 <= y + j < h and layer.getpixel((x + i, y + j))[3] and
                    layer.getpixel((x + i, y + j)) != INK for i, j in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                out.putpixel((x, y), INK)
    return out


def limb(image, a, b, ra, rb, tones):
    """Un tubo da `a` a `b`, in ombra dalla parte opposta alla luce. `tones`: i grigi, dal più scuro al più chiaro."""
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
            lit += 0.09 if (x + y) % 2 else -0.09
            put(image, x, y, GREYS[tones[max(0, min(len(tones) - 1, int((lit + 1) / 2 * len(tones))))]])


def arm(image, shoulder, elbow, hand, tip, tones):
    layer = Image.new("RGBA", FRAME, CLEAR)
    limb(layer, elbow, hand, 5.2, 4.6, tones)
    limb(layer, shoulder, elbow, 6.2, 5.2, tones)
    # Le pieghe della gomma al gomito.
    vx, vy = elbow[0] - shoulder[0], elbow[1] - shoulder[1]
    long = math.hypot(vx, vy)
    vx, vy = vx / long, vy / long
    for along, half in ((-4, 2), (-1, 4), (2, 2)):
        for i in range(-half, half + 1):
            put_over(layer, round(elbow[0] + vx * along - vy * i), round(elbow[1] + vy * along + vx * i), GREYS[max(1, tones[0] - 1)])
    sx, sy = round(shoulder[0] + vx * 7), round(shoulder[1] + vy * 7) - 2
    put_over(layer, sx, sy, GREYS[8])
    put_over(layer, sx + 1, sy, GREYS[7])
    put_over(layer, sx, sy + 1, GREYS[tones[0]])
    image.alpha_composite(outlined(layer))
    glove = Image.new("RGBA", FRAME, CLEAR)
    dx, dy = hand[0] - elbow[0], hand[1] - elbow[1]
    far = math.hypot(dx, dy)
    ux, uy = dx / far, dy / far
    limb(glove, hand, (hand[0] + ux * 2, hand[1] + uy * 2), 5.0, 5.2, (3, 4, 5, 6, 7))
    if tip:
        # Le dita chiuse, di traverso, e sopra quello che indica.
        for i in (-3, 0, 3):
            for j in (3, 4, 5):
                put_over(glove, round(hand[0] + ux * j - uy * i), round(hand[1] + uy * j + ux * i), GREYS[2])
        limb(glove, (hand[0] + ux * 3, hand[1] + uy * 3), tip, 1.8, 1.8, (4, 6, 7, 8))
    else:
        for i in (-2, 0, 2):
            put(glove, round(hand[0] + ux * 5 - uy * i), round(hand[1] + uy * 5 + ux * i), GREYS[3])
            put(glove, round(hand[0] + ux * 4 - uy * i), round(hand[1] + uy * 4 + ux * i), GREYS[3])
    image.alpha_composite(outlined(glove))
    # Il polsino, con la sua fascia scura e due borchie.
    cuff = Image.new("RGBA", FRAME, CLEAR)
    for i in range(-5, 6):
        for j, tone in ((-3, 2), (-2, 5 if i < 2 else 4)):
            x, y = round(hand[0] + ux * j - uy * i), round(hand[1] + uy * j + ux * i)
            put(cuff, x, y, GREYS[tone])
    image.alpha_composite(outlined(cuff))


def boot(image, left, wide, sole, up):
    layer = Image.new("RGBA", FRAME, CLEAR)
    for row in range(7):
        y = sole - 6 + row - up
        inset = max(0, 4 - row)
        for x in range(left + inset + 1, left + wide - inset // 2 - 1):
            tone = 6 if row == 0 else 2 if row == 5 else 1 if row == 6 else 4 if x < left + wide * 0.55 else 3
            put(layer, x, y, GREYS[tone])
    for i in (6, 10, 14):
        put(layer, left + i, sole - 3 - up, GREYS[7 if i < 14 else 5])
    image.alpha_composite(outlined(layer))


def shifts(pose, y):
    """Di quanto va di lato e in giù una riga del disegno di sempre."""
    hips, chest, knees = pose["hips"], pose["chest"], pose["knees"]
    if y > HIPS:
        k = (LEGS_LAST - y) / (LEGS_LAST - HIPS)
        return round(hips * max(0.0, k)), round(knees * max(0.0, k))
    k = max(0.0, min(1.0, (y - 28) / (HIPS - 28)))
    k = k * k * (3 - 2 * k)
    return round(chest + (hips - chest) * k), knees


def frame(old, pose):
    image = Image.new("RGBA", FRAME, CLEAR)
    knees = pose["knees"]
    for (left, wide, sole), up in zip(BOOTS, pose["boots"]):
        boot(image, left, wide, sole, up)
    # Gambe e busto, dal basso: dove le ginocchia si piegano le righe di sopra coprono quelle di sotto.
    body = Image.new("RGBA", FRAME, CLEAR)
    for y in range(LEGS_LAST + 1, HEAD_LAST, -1):
        first, last = between(SIDES, y)
        dx, dy = shifts(pose, y)
        for x in range(first, last + 1):
            colour = old.getpixel((x, y))
            # Tra le gambe si vede il mare; dove c'era un braccio o il suo contorno, la gomma in ombra.
            if y > 50 and 24 <= x <= 32 and (colour[3] == 0 or y > 54):
                continue
            if colour[3] == 0 or (colour == INK and (x < first + 4 or x > last - 5)):
                colour = GREYS[4] if x < 20 else GREYS[2] if x > last - 3 else GREYS[3]
            put(body, x + dx, y + dy, colour)
    image.alpha_composite(outlined(body))
    chest = pose["chest"]
    right = lambda: arm(image, (41 + chest, 31 + knees), *pose["right"], (2, 3, 3, 4, 5))
    left = lambda: arm(image, (13 + chest, 31 + knees), *pose["left"], (3, 4, 5, 5, 6))
    left()
    if not (pose["right"][2] and pose["right"][2][1] < 20):
        right()
    hx, hy = pose["head"]
    for y in range(0, 32):
        for x in range(11, OLD[0]):
            if (y <= HEAD_LAST and x < HOSE_FROM) or (x >= HOSE_FROM and y < (32 if x > 47 else HEAD_LAST)):
                colour = old.getpixel((x, y))
                if colour[3]:
                    put(image, x + hx, y + hy, colour)
    if pose["right"][2] and pose["right"][2][1] < 20:
        right()
    return image


def eye(old, pose):
    """L'occhio va con il casco, e la pupilla guarda dove va il ballo."""
    image = Image.new("RGBA", FRAME, CLEAR)
    box = old.getbbox()
    colour = old.getpixel((box[0] + 2, (box[1] + box[3]) // 2))
    cx, cy = (box[0] + box[2] - 1) / 2, (box[1] + box[3] - 1) / 2
    lx, ly = pose["look"]
    hx, hy = pose["head"]
    hole = [(x, y) for y in range(box[1], box[3]) for x in range(box[0], box[2]) if max(abs(x - cx), abs(y - cy)) <= 2.5 and
            old.getpixel((x, y)) != colour]
    for y in range(box[1], box[3]):
        for x in range(box[0], box[2]):
            c = old.getpixel((x, y))
            if (x, y) in hole:
                c = colour
            if (x - lx, y - ly) in hole:
                c = old.getpixel((x - lx, y - ly))
            put(image, x + hx + lx // 2, y + hy + ly // 2, c)
    return image


def strip(frames):
    out = Image.new("RGBA", (FRAME[0] * len(frames), FRAME[1]), CLEAR)
    for i, one in enumerate(frames):
        out.paste(one, (i * FRAME[0], 0))
    return out


def build():
    images = {}
    for id_ in ("palombaro", "palombaro_rotto"):
        body = Image.open(os.path.join(ART, id_ + "_corpo.png")).convert("RGBA").crop((0, 0) + OLD)
        eyes = Image.open(os.path.join(ART, id_ + "_occhi.png")).convert("RGBA")
        images["ballo_%s_corpo" % id_] = strip([frame(body, pose) for pose in POSES])
        images["ballo_%s_occhi" % id_] = strip([eye(eyes, pose) for pose in POSES])
    return images


if __name__ == "__main__":
    for name, image in build().items():
        image.save(os.path.join(ART, name + ".png"))
        print(name, image.size)
