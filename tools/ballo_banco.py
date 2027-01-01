"""Disegna il ballo del Banco: i pesci si stringono in una palla a specchi, che gira e rimbalza.
Uso: python3 tools/ballo_banco.py [cartella], poi un import del progetto. Serve Pillow.

ballo_banco_corpo.png, e gli stessi per ballo_banco_meta e ballo_banco_quarto: fotogrammi in fila. Il centro del fotogramma è il
centro del disegno di sempre. Gli occhi restano quelli di sempre: l'anello dove nuotano qui è in ombra, e si sposta con la bocca e
con tutta la palla di MOVES quadretti.
Ogni tessera è un pesce. I paralleli girano tutti dello stesso angolo; alla fine ogni tessera è al posto di una uguale."""
import math
import os
import sys
import zlib
from PIL import Image
from ballo import ART, CLEAR, GREYS, INK, outlined

FRAMES = 16
# Che fotogramma si vede a ogni quarto di battito, per otto battiti.
STEPS = list(range(FRAMES)) * 2
# Di quanto si sposta tutta la palla, a ogni fotogramma: sul battere è in basso, e dondola.
MOVES = [(round(2.4 * math.sin(2 * math.pi * i / FRAMES)), (2, -1, -3, -1)[i % 4]) for i in range(FRAMES)]
# Quanto si schiaccia quando tocca, su ventisei quadretti di raggio.
SQUASH = (1.5, 0, 0, 0)
TURN = math.tau / 5
MARGIN = 10

# Ogni aspetto: disegno di sempre, raggio della palla, righe e colonne di tessere da un capo all'altro, raggi della bocca,
# pinne (lunghezza), larghezza dell'attacco.
BALLS = {
    "banco": dict(old=(64, 56), middle=(31.5, 27.5), radius=(27.5, 26.5), rows=11, columns=15, mouth=(10.5, 8.5), fin=7, hook=4),
    "banco_meta": dict(old=(46, 40), middle=(22.5, 19.5), radius=(18.5, 17.5), rows=8, columns=10, mouth=(7.6, 7.0), fin=5, hook=3),
    "banco_quarto": dict(old=(32, 28), middle=(16.0, 14.0), radius=(13.0, 11.6), rows=6, columns=10, mouth=(5.0, 4.6), fin=4, hook=2),
}


def chance(*what):
    """Un numero tra 0 e 1, sempre lo stesso per la stessa tessera."""
    return zlib.crc32(repr(what).encode()) % 1009 / 1009


def columns_of(ball, row):
    """Meno tessere verso i poli. Sempre un multiplo di cinque: dopo un quinto di giro tutto torna uguale."""
    lat = (row + 0.5) / ball["rows"] * math.pi
    return max(5, round(ball["columns"] * math.sin(lat) / 5 + 0.15) * 5)


def tile(ball, row, column):
    """Di che tessera si tratta: quella dopo un quinto di giro è la stessa."""
    return row, column % (columns_of(ball, row) // 5)


def eye_path(name, old):
    """Dove passano gli occhi di sempre, in tutti i loro fotogrammi."""
    eyes = Image.open(os.path.join(ART, name + "_occhi.png")).convert("RGBA")
    return {(x % old[0], y) for x in range(eyes.width) for y in range(eyes.height) if eyes.getpixel((x, y))[3]}


def teeth(name, ball):
    """I dentini di sempre: sono simmetrici, e i pesci lì attorno no."""
    body = Image.open(os.path.join(ART, name + "_corpo.png")).convert("RGBA")
    (cx, cy), (mx, my) = ball["middle"], ball["mouth"]
    found = {(x, y) for x in range(ball["old"][0]) for y in range(ball["old"][1]) if body.getpixel((x, y)) == GREYS[7] and
            ((x - cx) / (mx + 0.5)) ** 2 + ((y - cy) / (my + 0.5)) ** 2 <= 1}
    return {(x, y) for x, y in found if any((2 * cx + i - x, 2 * cy + j - y) in found for i in (-1, 0, 1) for j in (-1, 0, 1))}


def place(ball, turn, x, y, rx, ry):
    """Che tessera c'è in un punto della palla, e dove dentro la tessera. x e y dal centro."""
    lat = math.acos(max(-1.0, min(1.0, -y / ry)))
    across = math.sin(lat) * rx
    lon = math.asin(max(-1.0, min(1.0, x / across if across else 0)))
    v = lat / math.pi * ball["rows"]
    row = min(ball["rows"] - 1, int(v))
    u = (lon - turn) / math.tau * columns_of(ball, row)
    column = math.floor(u)
    return row, column, u - column, v - row


def sparkle(ball, turn, row, column):
    """Quanto luccica una tessera: ognuna si accende una volta sola mentre passa, in un punto suo."""
    lon = (column + 0.5) / columns_of(ball, row) * math.tau + turn
    lon = (lon + math.pi) % math.tau - math.pi
    where = (chance("dove", tile(ball, row, column)) - 0.5) * 2.4
    return abs(lon - where) < TURN / FRAMES * 0.75, lon


def frame(name, ball, index):
    w, h = ball["old"]
    size = (w + 2 * MARGIN, h + 2 * MARGIN)
    dx, dy = MOVES[index]
    flat = SQUASH[index % 4]
    cx, cy = ball["middle"][0] + MARGIN + dx, ball["middle"][1] + MARGIN + dy
    rx, ry = ball["radius"][0] + flat * ball["radius"][0] / 26 * 0.7, ball["radius"][1] - flat * ball["radius"][1] / 26
    turn = TURN * index / FRAMES
    path = {(x + MARGIN + dx, y + MARGIN + dy) for x, y in eye_path(name, ball["old"])}
    image = Image.new("RGBA", size, CLEAR)
    image.alpha_composite(fins(ball, size, cx, cy, rx, ry, turn))
    image.alpha_composite(hook(ball, size, cx, cy - ry))
    globe = Image.new("RGBA", size, CLEAR)
    stars = []
    for y in range(size[1]):
        for x in range(size[0]):
            px, py = (x - cx) / rx, (y - cy) / ry
            far = px * px + py * py
            if far > 1:
                continue
            mx, my = (x - cx) / ball["mouth"][0], (y - cy) / ball["mouth"][1]
            if mx * mx + my * my <= 1:
                globe.putpixel((x, y), INK)
                continue
            row, column, u, v = place(ball, turn, x - cx, y - cy, rx, ry)
            kind = tile(ball, row, column)
            lit = -0.45 * px - 0.6 * py + 0.65 * math.sqrt(1 - far)
            tone = 3.2 + 2.2 * lit + (chance("tono", kind) - 0.5) * 3.4 + fish(u, v)
            if (x, y) in path:
                tone = min(3, 1.4 + (tone - 1) * 0.4)
            tone = max(2, min(7, round(tone)))
            if seam(ball, turn, x - cx, y - cy, rx, ry) or pupil(ball, turn, x - cx, y - cy, rx, ry):
                tone = 1
            globe.putpixel((x, y), GREYS[tone])
    for y in range(size[1]):
        for x in range(size[0]):
            if globe.getpixel((x, y))[3] == 0:
                continue
            row, column, u, v = place(ball, turn, x - cx, y - cy, rx, ry)
            on, lon = sparkle(ball, turn, row, column)
            if on and (x, y) not in path and globe.getpixel((x, y)) != INK:
                stars.append((abs(u - 0.45) + abs(v - 0.45), row, column, x, y))
    image.alpha_composite(outlined(globe))
    dark = path | {(x, y) for x in range(size[0]) for y in range(size[1]) if
            ((x - cx) / ball["mouth"][0]) ** 2 + ((y - cy) / ball["mouth"][1]) ** 2 <= 1}
    shine(image, stars, index, dark)
    for x, y in teeth(name, ball):
        image.putpixel((x + MARGIN + dx, y + MARGIN + dy), GREYS[7])
    return image


def seam(ball, turn, x, y, rx, ry):
    """Il filo scuro tra una tessera e l'altra: un quadretto, dove comincia quella dopo."""
    here = place(ball, turn, x, y, rx, ry)[:2]
    return any((x + i) ** 2 / rx ** 2 + (y + j) ** 2 / ry ** 2 <= 1 and place(ball, turn, x + i, y + j, rx, ry)[:2] > here and
            (i == 0 or place(ball, turn, x + i, y + j, rx, ry)[0] == here[0]) for i, j in ((1, 0), (0, 1)))


def pupil(ball, turn, x, y, rx, ry):
    """L'occhio del pesce, un quadretto, se la tessera è abbastanza larga da mostrarlo."""
    row, column, u, v = place(ball, turn, x, y, rx, ry)
    lon = (column + 0.2) / columns_of(ball, row) * math.tau + turn
    lat = (row + 0.42) / ball["rows"] * math.pi
    if ball["fin"] < 5 or math.cos(lon) < 0.45 or math.sin(lat) < 0.6:
        return False
    return round(rx * math.sin(lat) * math.sin(lon) - x) == 0 and round(-ry * math.cos(lat) - y) == 0


def fish(u, v):
    """Ogni tessera è un pesce che guarda a sinistra: il dorso in luce, la pancia in ombra, la strozzatura prima della coda."""
    if 0.62 < u < 0.8 and abs(v - 0.45) > 0.22:
        return -2.5
    return 0.9 if v < 0.4 else -1.0 if v > 0.7 else 0.0


def shine(image, stars, index, dark):
    """Pochi quadretti chiari nel mezzo delle tessere che luccicano, e una stellina su una sola, lontano da occhi e bocca."""
    seen = {}
    for near, row, column, x, y in sorted(stars):
        seen.setdefault((row, column), []).append((x, y))
    for spots in seen.values():
        for i, (x, y) in enumerate(spots[:4]):
            image.putpixel((x, y), GREYS[8 if i < 2 else 7])
    big = sorted((chance("stella", index, one), spots[0]) for one, spots in seen.items() if len(spots) >= 4 and
            not any((spots[0][0] + i, spots[0][1] + j) in dark for i, j in ((0, 0), (2, 0), (-2, 0), (0, 2), (0, -2))))
    for _, (x, y) in big[:1]:
        for i, j, tone in ((0, 0, 8), (1, 0, 8), (-1, 0, 8), (0, 1, 8), (0, -1, 8), (2, 0, 6), (-2, 0, 6), (0, 2, 6), (0, -2, 6)):
            if 0 <= x + i < image.width and 0 <= y + j < image.height:
                image.putpixel((x + i, y + j), GREYS[tone])


def fins(ball, size, cx, cy, rx, ry, turn):
    """Le pinne e le code che sporgono dal contorno: girano con la palla, e si vedono quando passano di lato."""
    layer = Image.new("RGBA", size, CLEAR)
    for row in range(ball["rows"]):
        lat = (row + 0.5) / ball["rows"] * math.pi
        many = columns_of(ball, row)
        for column in range(many):
            kind = tile(ball, row, column)
            if chance("pinna", kind) > 0.36 or math.sin(lat) < 0.4:
                continue
            lon = (column + 0.5) / many * math.tau + turn
            if math.cos(lon) < -0.75 and math.sin(lat) > 0.5:
                continue
            long = ball["fin"] * (0.65 + 0.35 * chance("lunga", kind))
            ux, uy = math.sin(lat) * math.sin(lon), -math.cos(lat)
            tone = 3 if math.cos(lon) < 0 else 5 if ux < 0 else 4
            bend = (chance("piega", kind) - 0.5) * 0.9
            # Il corpo che esce, la strozzatura, e la coda che si apre a forbice.
            wide = 2.2 if ball["fin"] > 5 else 1.4
            for i in range(-4, int(long * 2) + 1):
                k = i / 2
                x, y = cx + ux * (rx + k) - uy * bend * max(0, k), cy + uy * (ry + k) + ux * bend * max(0, k)
                part = k / long
                spread = wide * (1 - part / 0.55) if part < 0.5 else wide * (part - 0.45) / 0.55 * 1.25
                for half in range(round(-spread * 2), round(spread * 2) + 1):
                    s = half / 2
                    if part > 0.8 and abs(s) < spread * 0.45:
                        continue
                    qx, qy = round(x - uy * s), round(y + ux * s)
                    if 0 <= qx < size[0] and 0 <= qy < size[1]:
                        layer.putpixel((qx, qy), GREYS[tone + 1 if s < -0.5 else tone if s < 0.8 else tone - 1])
    return outlined(layer)


def hook(ball, size, cx, top):
    """L'attacco in cima, con il suo anello."""
    layer = Image.new("RGBA", size, CLEAR)
    half = ball["hook"]
    left, top = round(cx) - half, round(top)
    for y in range(top - 2, top + 3):
        for x in range(left, left + 2 * half):
            layer.putpixel((x, y), GREYS[7 if x == left + 1 else 5 if x < left + half else 3])
    for x, y, tone in ((-1, -3, 6), (-2, -4, 7), (-2, -5, 6), (-1, -6, 6), (0, -6, 5), (1, -5, 4), (1, -4, 4), (0, -3, 4)):
        layer.putpixel((left + half + x, top + y), GREYS[tone])
    return outlined(layer)


def build():
    images = {}
    for name, ball in BALLS.items():
        frames = [frame(name, ball, i) for i in range(FRAMES)]
        out = Image.new("RGBA", (frames[0].width * FRAMES, frames[0].height), CLEAR)
        for i, one in enumerate(frames):
            out.paste(one, (i * one.width, 0))
        images["ballo_%s_corpo" % name] = out
    return images


if __name__ == "__main__":
    folder = sys.argv[1] if len(sys.argv) > 1 else ART
    for name, image in build().items():
        image.save(os.path.join(folder, name + ".png"))
        print(name, image.size)
    print("spostamenti", MOVES)
