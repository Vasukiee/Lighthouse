"""Disegna il ballo del Relitto, a partire dal suo disegno di sempre, e lo scrive in game/art.
Uso: python3 tools/ballo_relitto.py, poi un import del progetto. Serve Pillow.

Arriva di poppa, con il passo che va avanti camminando all'indietro: un remo piatto scivola verso chi guarda, l'altro sta sulla
punta, e a ogni battito si danno il cambio. Lo scafo non si muove mai. Gli oblò restano dove sono nel disegno di sempre: la loro
fascia è ricopiata da lì. Il centro del fotogramma è il centro del disegno di sempre."""
import math
import os
from PIL import Image

ART = os.path.join(os.path.dirname(__file__), "..", "game", "art")
OLD = (108, 88)
FRAME = (136, 104)
AT = ((FRAME[0] - OLD[0]) // 2, (FRAME[1] - OLD[1]) // 2)
GREYS = {n: tuple(bytes.fromhex(h)) + (255,) for n, h in enumerate(
    ("0d1115", "2a333b", "46525b", "65737d", "84939d", "a5b1b9", "c6d0d5", "e8eef1"), 1)}
INK = GREYS[1]
CLEAR = (0, 0, 0, 0)
MID = 54
# La fascia degli oblò, uguale al disegno di sempre: prima e ultima riga, primo e ultimo quadretto.
BAND = (33, 41)
BAND_X = (15, 93)

# Un fotogramma ogni quarto di battito. Due battiti per un passo intero; le braccia ci mettono quattro battiti.
FRAMES = 16
STEPS = list(range(FRAMES)) * 2
GLIDE = 4  # quanti fotogrammi dura una scivolata

# Le gambe: l'anca, e dove poggia il tallone quando è più lontano e più vicino.
LEGS = [((36, 53), (35, 79), (45, 91)), ((75, 53), (74, 79), (84, 91))]
BONE = 16.0
FOOT = 19
# Gli altri remi: attacco, angolo dal basso in gradi (negativo a sinistra), lunghezza dell'asta.
ARMS = [((20, 44), -74, 13), ((22, 50), -47, 15), ((88, 44), 74, 13), ((86, 50), 47, 15)]
BROKEN_ARM = 3


def put(image, x, y, tone):
    x, y = x + AT[0], y + AT[1]
    if 0 <= x < FRAME[0] and 0 <= y < FRAME[1]:
        image.putpixel((x, y), GREYS[tone] if tone else CLEAR)


def get(image, x, y):
    x, y = x + AT[0], y + AT[1]
    return image.getpixel((x, y)) if 0 <= x < FRAME[0] and 0 <= y < FRAME[1] else CLEAR


def outlined(layer):
    """Un contorno d'inchiostro tutto attorno."""
    out = layer.copy()
    w, h = layer.size
    src, dst = layer.load(), out.load()
    for y in range(h):
        for x in range(w):
            if src[x, y][3] == 0 and any(0 <= x + i < w and 0 <= y + j < h and src[x + i, y + j][3] and src[x + i, y + j] != INK
                    for i, j in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                dst[x, y] = INK
    return out


def new():
    return Image.new("RGBA", FRAME, CLEAR)


def tone_at(lit, x, y, tones):
    """`lit` da -1 a 1. Tra un grigio e l'altro si alternano i quadretti."""
    lit += 0.1 if (x + y) % 2 else -0.1
    return tones[max(0, min(len(tones) - 1, int((lit + 1) / 2 * len(tones))))]


def shaft(image, a, b, tones, thick):
    """Un'asta: chiara a sinistra, scura a destra. `thick`: quanti quadretti è larga."""
    steps = max(1, math.ceil(max(abs(b[0] - a[0]), abs(b[1] - a[1]))))
    flat = abs(b[0] - a[0]) > abs(b[1] - a[1])
    for i in range(steps + 1):
        x = a[0] + (b[0] - a[0]) * i / steps
        y = a[1] + (b[1] - a[1]) * i / steps
        for j in range(thick):
            tone = tones[j * len(tones) // thick]
            if flat:
                put(image, round(x), round(y - thick / 2 + 0.5) + j, tone)
            else:
                put(image, round(x - thick / 2 + 0.5) + j, round(y), tone)


def blade(image, start, angle, long, wide, tones):
    """La pala di un remo da `start`, lungo `angle` (0 in giù, positivo a destra). Le scanalature vanno per il lungo."""
    ux, uy = math.sin(angle), math.cos(angle)
    vx, vy = uy, -ux  # di traverso
    if vx * -0.62 + vy * -0.78 < 0:
        vx, vy = -vx, -vy  # verso la luce
    cells = {}
    r = long + wide
    for y in range(math.floor(start[1] - r), math.ceil(start[1] + r) + 1):
        for x in range(math.floor(start[0] - r), math.ceil(start[0] + r) + 1):
            dx, dy = x - start[0], y - start[1]
            k, side = (dx * ux + dy * uy) / long, dx * vx + dy * vy
            if not -0.12 <= k <= 1.0:
                continue
            # Stretta all'attacco, larga a metà, tonda in fondo.
            half = wide / 2 * (min(1.0, 0.62 + 0.9 * max(0.0, k)) if k < 0.72 else math.sqrt(max(0.0, 1 - ((k - 0.72) / 0.29) ** 2)))
            if k < 0:
                half *= 0.8
            if abs(side) <= half:
                cells[x, y] = (side / (wide / 2), k)
    for (x, y), (side, k) in cells.items():
        n = len(tones)
        tone = tones[max(0, min(n - 1, int((side + 1) / 2 * n)))]
        if 0.18 < k < 0.86 and (abs(side - 0.3) < 1 / wide or abs(side + 0.45) < 1 / wide):
            tone = max(2, tone - 1)
        put(image, x, y, tone)


def oar(image, base, angle, long, tones, broken=False):
    a = math.radians(angle)
    end = (base[0] + math.sin(a) * long, base[1] + math.cos(a) * long)
    layer = new()
    shaft(layer, base, end, tones[-2:][::-1], 2)
    if broken:
        # Una scheggia, e niente pala.
        put(layer, round(end[0]) + 1, round(end[1]) + 1, tones[-1])
        put(layer, round(end[0]) + 1, round(end[1]) + 2, tones[-1])
        put(layer, round(end[0]) - 1, round(end[1]) + 1, tones[-2])
    else:
        blade(layer, end, a, 16, 9, tones)
    image.alpha_composite(outlined(layer))


def sole(image, heel, ground, tones):
    """La pala piatta a terra, come un piede: il tallone tondo a destra, la punta bassa a sinistra."""
    for i in range(FOOT + 1):
        k = i / FOOT
        tall = round(9 - 4.4 * k) - (2 if i == 0 else 1 if i in (1, FOOT - 1) else 3 if i == FOOT else 0)
        lift = 1 if i >= FOOT - 2 else 0
        for j in range(tall):
            x, y = heel - i, ground - lift - j
            tone = tones[-1] if j == tall - 1 else tones[0] if j == 0 else tones[-2] if j >= tall - 3 and k > 0.25 else tones[1 + (k > 0.5)]
            # Le scanalature del remo, per il lungo.
            if 3 < i < FOOT - 3 and j in (2, 5) and j < tall - 1:
                tone = max(2, tone - 1)
            put(image, x, y, tone)


def knee_of(hip, ankle):
    """Il ginocchio, piegato in avanti: a sinistra."""
    dx, dy = ankle[0] - hip[0], ankle[1] - hip[1]
    far = min(math.hypot(dx, dy), BONE * 2 - 0.01)
    up = math.sqrt(BONE * BONE - far * far / 4)
    long = math.hypot(dx, dy)
    return hip[0] + dx / 2 - dy / long * up, hip[1] + dy / 2 + dx / long * up


def leg(image, which, k, on_toe, tones):
    """`k`: 0 lontano, 1 vicino."""
    hip, far, near = LEGS[which]
    heel = (far[0] + (near[0] - far[0]) * k, far[1] + (near[1] - far[1]) * k)
    foot = new()
    if on_toe:
        # La punta sta ferma a terra e il tallone è in alto: si vede la pala in piedi.
        toe = (heel[0] - FOOT + 2, heel[1] - 1)
        a = math.radians(28)
        ankle = (toe[0] + math.sin(a) * (FOOT - 2), toe[1] - math.cos(a) * (FOOT - 2))
        blade(foot, ankle, -a, FOOT - 1, 10, tones)
    else:
        ankle = (heel[0] - 2, heel[1] - 4)
        sole(foot, round(heel[0]), round(heel[1]), tones)
    knee = knee_of(hip, ankle)
    bones = new()
    shaft(bones, hip, knee, (tones[-1], tones[-2], tones[1]), 4)
    shaft(bones, knee, ankle, (tones[-1], tones[-2], tones[1]), 4)
    # Il ginocchio: un nodo del legno.
    kx, ky = round(knee[0]), round(knee[1])
    for j in range(-2, 3):
        for i in range(-2, 3):
            if abs(i) + abs(j) < 4:
                put(bones, kx + i, ky + j, tones[-1] if i + j < -1 else tones[1] if i + j > 1 else tones[-2])
    image.alpha_composite(outlined(bones))
    image.alpha_composite(outlined(foot))


# --- Lo scafo, da dietro ---

def rail(x):
    """La riga del bordo di poppa."""
    return round(15 + abs(x - MID) ** 2 / 39 ** 2 * 9)


def cheek(x, y):
    """Dove si è su una delle due guance: (di lato, in giù), da -1 a 1; None fuori."""
    for cx in (MID - 18, MID + 18):
        if (x <= MID) == (cx < MID):
            u, v = (x - cx) / 21.5, (y - 43) / 20
            # In mezzo sono unite: la piega si vede solo in fondo.
            return (u, v) if u * u + v * v <= 1 or (abs(x - MID) < 9 and y < 60) else None


def plank(x, y, curve=0.0):
    """Le fessure del fasciame: 2 il giunto, 1 la riga, 0 niente."""
    row, rest = divmod(y - 2 - round(curve), 5)
    return 1 if rest == 0 else 2 if (x + row * 11) % 23 == 0 else 0


def hull(old, torn):
    image = new()
    behind = new()
    # Quello che spunta attorno è lo stesso di davanti, visto dall'altra parte.
    for y in range(0, 46):
        for x in range(OLD[0]):
            if y < 24 and 49 <= x <= 56:
                continue
            # Gli alberi spezzati stanno oltre il bordo, che qui è più alto.
            up = 4 if y < 24 and 27 <= x <= (68 if torn else 82) else 0
            colour = old.getpixel((x, y))
            tx = 2 * MID - x
            if colour[3] and 0 <= tx < OLD[0] + 2:
                behind.putpixel((tx + AT[0], y + AT[1] - up), colour)
    image.alpha_composite(outlined(behind))

    wood = new()
    for y in range(12, 66):
        for x in range(MID - 40, MID + 41):
            side = (x - MID) / 39
            if y <= BAND[1] + 1:
                top = rail(x)
                if y < top or abs(x - MID) > (39 if y < 36 else 38):
                    continue
                lit = 0.3 - side * 0.75
                tone = tone_at(lit, x, y, (2, 3, 4, 5))
                seam = plank(x, y)
                if y == top:
                    tone = 7 if x < MID + 12 else 6
                elif y == top + 1:
                    tone = 6 if x < MID else 5
                elif y == top + 2:
                    tone = 2
                elif seam:
                    tone = max(2, tone - 1)
            else:
                at = cheek(x, y)
                if at is None:
                    continue
                u, v = at
                # Tonde: la luce arriva da sinistra in alto.
                lit = (-0.62 * u - 0.55 * v) + 0.5 * math.sqrt(max(0.0, 1 - u * u - v * v)) - 0.12 - side * 0.25
                tone = tone_at(lit, x, y, (2, 3, 4, 5, 6))
                if plank(x, y, 2.5 * (1 - u * u)):
                    tone = max(2, tone - 1)
            put(wood, x, y, tone)
    gallery(wood)
    if torn:
        tear(wood)
    image.alpha_composite(outlined(wood))
    rudder(image)
    first, last = BAND
    for y in range(first, last + 1):
        for x in range(BAND_X[0], BAND_X[1] + 1):
            colour = old.getpixel((x, y))
            if colour[3]:
                image.putpixel((x + AT[0], y + AT[1]), colour)
    lantern(image, torn)
    return image


def gallery(image):
    """Le finestre della cabina, buie, e sotto il loro balcone."""
    for i in range(-2, 3):
        cx = MID + i * 13
        top = 19 + abs(i)
        for y in range(top, 30):
            for x in range(cx - 4, cx + 5):
                corner = abs(x - cx) + max(0, top + 2 - y)
                if corner > 5:
                    continue
                edge = y == top or abs(x - cx) == 4 or corner == 5
                lit = 7 if x < cx and i < 1 else 6 if i < 2 else 5
                put(image, x, y, lit if edge and x <= cx + 2 else 4 if edge else 1)
        for y in range(top + 1, 30):
            put(image, cx, y, 3)
        for x in range(cx - 3, cx + 4):
            put(image, x, top + 5, 3)
        put(image, cx - 2, top + 2, 4)
    for x in range(MID - 37, MID + 38):
        put(image, x, 30, 7 if x < MID else 6)
        put(image, x, 31, 4 if x < MID else 3)
        put(image, x, 32, 2)


def rudder(image):
    """Il dritto di poppa con il timone, visto di taglio: la stessa linea chiara che davanti fa la prua."""
    layer = new()
    for y in range(42, 65):
        for j, tone in enumerate((7, 6, 4)):
            put(layer, MID - 1 + j, y, tone)
    for y in (47, 54, 61):
        for x in range(MID - 3, MID + 4):
            put(layer, x, y, 3 if x > MID else 5)
    image.alpha_composite(outlined(layer))


def lantern(image, torn):
    """Il fanale di poppa, spento."""
    layer = new()
    lean = 2 if torn else 0
    for y in range(11, 17):
        for x in (MID - 1, MID):
            put(layer, x, y, 6 if x < MID else 3)
    rows = ("..66..", ".6654.", "766544", ".7114.", "711114", "711114", "711114", ".7114.", "766543")
    for j, row in enumerate(rows):
        for i, c in enumerate(row):
            if c != ".":
                put(layer, MID - 3 + i + (lean if j < 6 else lean // 2), 2 + j, int(c))
    if torn:
        put(layer, MID + 1, 7, 0)
    image.alpha_composite(outlined(layer))


# --- Gli squarci ---

HOLE = [(61, 46), (66, 44), (71, 46), (76, 44), (81, 47), (84, 51), (80, 55), (76, 60), (70, 57), (66, 60), (62, 54), (64, 50)]


def inside(points, x, y):
    found = False
    for (ax, ay), (bx, by) in zip(points, points[1:] + points[:1]):
        if (ay > y) != (by > y) and x < (bx - ax) * (y - ay) / (by - ay) + ax:
            found = not found
    return found


def tear(image):
    """Lo squarcio sul fianco che davanti sta a sinistra, e l'angolo del bordo che manca."""
    for y in range(12, 32):
        for x in range(MID - 40, MID - 20):
            edge = MID - 21 - (y - 14) * 0.9 + (0, 2, 1, 3, 0, -2)[y % 6]
            if x < edge:
                put(image, x, y, 0)
            elif x < edge + 1.5 and get(image, x, y)[3]:
                put(image, x, y, 6)
    for y in range(42, 64):
        for x in range(58, 90):
            if inside(HOLE, x, y):
                near = not inside(HOLE, x - 1, y) or not inside(HOLE, x, y - 1)
                put(image, x, y, 6 if near else 1)
    # Le coste della nave, dentro.
    for x0, lean in ((68, 0.15), (75, -0.1)):
        for y in range(46, 58):
            x = round(x0 + (y - 46) * lean)
            if inside(HOLE, x, y):
                put(image, x, y, 5)
                put(image, x + 1, y, 3)


def cables(image):
    """Le cime che pendono dallo squarcio."""
    for x, last in ((66, 71), (71, 67), (77, 74)):
        for y in range(58, last):
            put(image, x, y, 1)
        for i, j in ((-1, 0), (1, 0), (0, 1), (0, -1), (0, 0)):
            put(image, x + i, last + j, 2 if (i, j) == (0, 0) else 1)


def frame(stern, i, torn):
    image = new()
    sway = math.sin(2 * math.pi * i / FRAMES)
    for n, (base, angle, long) in enumerate(ARMS):
        move = sway * 8 * (1 if n % 2 else -1)
        oar(image, base, angle + move, long - (2 if torn and n == BROKEN_ARM else 0), (2, 3, 4, 5) if n < 2 else (2, 3, 3, 4),
                torn and n == BROKEN_ARM)
    if torn:
        cables(image)
    glide, rest = divmod(i, GLIDE)
    k = (rest + 0.5) / GLIDE
    for which in (0, 1):
        on_toe = glide % 2 != which
        leg(image, which, 1 - k if on_toe else k, on_toe, (3, 4, 5, 6, 7) if which == 0 else (3, 4, 5, 6))
    image.alpha_composite(stern)
    return image


def build():
    images = {}
    for id_ in ("relitto", "relitto_squarciato"):
        old = Image.open(os.path.join(ART, id_ + "_corpo.png")).convert("RGBA").crop((0, 0) + OLD)
        torn = id_ != "relitto"
        stern = hull(old, torn)
        out = Image.new("RGBA", (FRAME[0] * FRAMES, FRAME[1]), CLEAR)
        for i in range(FRAMES):
            out.paste(frame(stern, i, torn), (i * FRAME[0], 0))
        images["ballo_%s_corpo" % id_] = out
    return images


if __name__ == "__main__":
    for name, image in build().items():
        image.save(os.path.join(ART, name + ".png"))
        print(name, image.size)
