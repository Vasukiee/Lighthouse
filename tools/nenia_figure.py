"""Le figure della Nenia per il gioco: dalle rese di Blender ai fogli in game/art/nenia.
Uso: python3 tools/nenia_figure.py CARTELLA_DELLE_RESE [ALTRE...]. Servono numpy e Pillow. Le rese le fanno definitive.py e velati.py,
in tools/nenia. Di ogni movimento si tengono solo i disegni scritti in TAKEN: sta ferma, scatta e sta ferma, e dove manca
una figura il gioco lascia quella prima.

Per ogni figura due pezzi: il corpo, che si vede dove arriva la luce del faro, e la luce sua, occhi e crepe, che si vede sempre.
Nella luce il rosso è un numero: 8 gli occhi, da 1 a 6 le crepe, così il gioco ne accende quante vuole senza altre figure.
Un quadretto del gioco sono POINTS punti: lei è l'unica che non è a quadretti."""
import glob
import json
import os
import sys
import numpy as np
from PIL import Image, ImageFilter

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "game", "art", "nenia")
POINTS = 3
# Lei e chi è sotto il velo: quanto è larga una resa intera, in punti e in metri, e a quanti metri da terra ha il centro.
HER, VEILED = (487, 2.30 * 1.16, 0.885), (240, 2.5, 0.42)
TILT = 80.0  # da quanti gradi è guardata
TAKEN = {
    "lei": [0, 8, 9, 10, 16, 17, 18, 20, 21, 22, 27, 28, 31, 32, 33, 37, 38, 40, 41, 44, 45, 46, 50, 51,
            69, 70, 71, 72, 73, 74, 75, 78, 79, 80, 83, 84, 85, 86, 90, 91, 92, 96, 99, 100, 101, 105, 114, 117, 118, 119, 120, 121, 123],
    "fine": [*range(14), 16, 19, 20, 21],
    "cammina": [18, 19, 20, 22, 24, 26, 27, 28, 29, 31, 33, 35],
    "cade": [0, 1, 2, 3, 4, 5, 6, 8, 10, 12, 14, 16],
}
SHEET = 2048
GAP = 2
CODES = (1, 2, 3, 4, 5, 6, 8)


def small(raw, width):
    """Una resa e la sua mappa, rimpicciolite. Di ogni numero si conta quanto copre: così non se ne inventano in mezzo."""
    body = Image.open(raw).convert("RGBA")
    size = (width, round(body.height * width / body.width))
    # Con il colore già moltiplicato per quanto si vede, il bordo non prende scuro da fuori.
    a = np.asarray(body).astype(np.float32) / 255
    flat = [Image.fromarray(a[..., i] * (a[..., 3] if i < 3 else 1)).resize(size, Image.LANCZOS) for i in range(4)]
    flat = np.stack([np.asarray(f) for f in flat], -1).clip(0, 1)
    flat[..., :3] = np.where(flat[..., 3:] > 0.004, flat[..., :3] / np.maximum(flat[..., 3:], 0.004), 0)
    figure = Image.fromarray((flat.clip(0, 1) * 255).round().astype(np.uint8), "RGBA")
    if not os.path.exists(raw[:-4] + "_luce.png"):
        return figure, None
    code = np.rint(np.asarray(Image.open(raw[:-4] + "_luce.png").convert("RGB"))[..., 0] / 25.5).astype(int)
    # Una crepa è più stretta di un punto: la si allarga, o sul telefono sparisce.
    wide = [Image.fromarray(((code == c) * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(5)) for c in CODES]
    cover = np.stack([np.asarray(w.resize(size, Image.BOX)).astype(np.float32) / 255 for w in wide], -1)
    light = np.zeros(size[::-1] + (4,), np.uint8)
    light[..., 0] = np.array(CODES)[cover.argmax(-1)] * 30
    light[..., 3] = ((cover.max(-1) * 1.25).clip(0, 1) * 255).round()
    light[light[..., 3] < 12] = 0
    return figure, Image.fromarray(light, "RGBA")


class Sheets:
    """Riempie i fogli a righe, dalla figura più alta."""

    def __init__(self):
        self.pages, self.at = [], None

    def add(self, image):
        w, h = image.size
        x, y, row = self.at if self.at else (0, SHEET + 1, 0)
        if x + w > SHEET:
            x, y, row = 0, y + row + GAP, 0
        if y + h > SHEET:
            self.pages.append(Image.new("RGBA", (SHEET, SHEET)))
            x, y, row = 0, 0, 0
        self.pages[-1].paste(image, (x, y))
        self.at = (x + w + GAP, y, max(row, h))
        return [len(self.pages) - 1, x, y, w, h]


def onto(figure, x, y, inside=9):
    """Gli occhi devono stare sulla stoffa: se il velo è scivolato indietro li si riporta dentro, verso il mezzo della sagoma."""
    alpha = np.asarray(figure)[..., 3] > 150
    ys, xs = np.nonzero(alpha)
    way = np.array([xs.mean() - x, ys.mean() - y])
    way /= max(1.0, np.hypot(*way))
    at, kept = np.array([x, y]), 0
    for _ in range(80):
        px, py = np.rint(at).astype(int)
        covered = [alpha[min(max(py + b, 0), alpha.shape[0] - 1), min(max(px + a, 0), alpha.shape[1] - 1)] for a in (-inside, 0, inside) for b in (-4, 4)]
        if all(covered):
            break
        at = at + way
    return at


def portrait(raw):
    """Il mezzo busto per il bestiario e la scheda: viso e mani, nel posto che avrebbe un disegno a quadretti di 62 per 58."""
    body, light = small(raw, 760)
    left, top = 380 - 93, 205
    box = (left, top, left + 186, top + 174)
    body.crop(box).save(OUT + "/ritratto_corpo.webp", quality=92, method=6)
    code = np.asarray(light.crop(box))
    eyes = np.zeros(code.shape, np.uint8)
    eyes[code[..., 0] > 200] = (184, 72, 246, 0)
    eyes[..., 3] = np.where(code[..., 0] > 200, code[..., 3], 0)
    Image.fromarray(eyes, "RGBA").save(OUT + "/ritratto_occhi.webp", lossless=True)


def wanted(name):
    return any(name.startswith(move + "_") or f"_{move}_" in name for move in TAKEN) and int(name[-3:].strip("_")) in TAKEN[
        name.split("_")[-2]]


def main(*folders):
    made, foot, eyes = {}, {}, {}
    for raw in sorted(f for folder in folders for f in glob.glob(folder + "/*.png") if not f.endswith("_luce.png")):
        name = os.path.basename(raw)[:-4]
        if not wanted(name):
            continue
        her = name.split("_")[0] in ("lei", "fine")
        if her and not os.path.exists(raw[:-4] + "_luce.png"):
            continue
        width, metres, centre = HER if her else VEILED
        number = "%s_%03d" % (name.rsplit("_", 1)[0], int(name.rsplit("_", 1)[1]))
        made[number] = small(raw, width)
        if number == "lei_000":
            portrait(raw)
        # Il punto che il gioco muove sta a terra, in mezzo a lei.
        height = made[number][0].height
        foot[number] = (width / 2, height / 2 + centre * np.sin(np.radians(TILT)) / metres * width)
        if not her:
            table = json.load(open(os.path.join(os.path.dirname(raw), name.split("_")[0] + ".json")))
            at = np.mean(table[str(int(name[-2:])) if "cammina" in name else "0"], 0)
            x, y = onto(made[number][0], at[0] * width, at[1] * height)
            eyes[number] = [round(x - foot[number][0], 1), round(y - foot[number][1], 1)]
    table = {}
    for part, sheets, name in ((0, Sheets(), "corpo"), (1, Sheets(), "luce")):
        boxes = {n: pair[part].getbbox() or (0, 0, 1, 1) for n, pair in made.items() if pair[part] is not None}
        for n in sorted(boxes, key=lambda n: boxes[n][1] - boxes[n][3]):
            b = boxes[n]
            table.setdefault(n, {})[name] = sheets.add(made[n][part].crop(b)) + [round(b[0] - foot[n][0], 1), round(b[1] - foot[n][1], 1)]
        for old in glob.glob(f"{OUT}/{name}_*.webp"):
            os.remove(old)
        for i, page in enumerate(sheets.pages):
            used = page.getbbox()
            page = page.crop((0, 0, SHEET, min(SHEET, -(-used[3] // 4) * 4)))
            page.save(f"{OUT}/{name}_{i}.webp", lossless=part == 1, quality=90, exact=part == 1, method=6)
            print(name, i, page.size, os.path.getsize(f"{OUT}/{name}_{i}.webp") // 1024, "KB,", page.width * page.height * 4 >> 20, "MB di memoria")
    json.dump({"punti": POINTS, "figure": table, "occhi": eyes}, open(OUT + "/figure.json", "w"), indent=None, separators=(",", ":"))
    print(len(table), "figure")


if __name__ == "__main__":
    main(*sys.argv[1:])
