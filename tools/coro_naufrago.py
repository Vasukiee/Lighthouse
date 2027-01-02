"""Disegna il Naufrago che canta con il boccale e lo scrive in game/art/uovo_coro.png.
Uso: python3 tools/coro_naufrago.py, poi un import del progetto. Serve Pillow.

Otto riquadri da 32×44: quattro colonne (boccale basso e bocca chiusa, a mezz'aria e bocca aperta, in alto e bocca aperta, beve) per
i due passi della camminata. Il corpo è quello di game/art/naufrago_corpo.png, al centro del riquadro: cambiano solo la bocca e il
braccio che pende. Gli occhi li disegna il gioco, e qui non li copre niente."""
import os
from PIL import Image

ART = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "game", "art")
CELL, BODY, AT = (32, 44), (20, 28), (6, 8)
COLOURS = {"a": "0d1115", "g": "2a333b", "e": "46525b", "b": "65737d", "c": "84939d", "d": "a5b1b9", "f": "c6d0d5", "h": "e8eef1",
    "n": "4a3a22", "K": "7a5530", "k": "b98a54", "o": "d9a860"}
# Il boccale dritto e quello inclinato verso la bocca: il manico sta dalla parte del corpo.
MUG = """
..aaaa...
.ahhhhaa.
ahhhfhhha
ahfhhfhfa
aokkKhKaaa
aokkKKnaka
annnnnnaka
aokkKKnaka
aokkKKnaaa
.aaaaaaa.
"""
TIPPED = """
..aaaaaa..
.ankkknkha
aKnKkKnkhh
aKnKKKnKhh
aKnKKKnKhf
annKnKnnha
.aaaaaaaa.
"""
# Dalla spalla alla mano, e dove stanno il braccio e il boccale: misure dal corpo, in quadretti.
ARMS = [
    (MUG, (-5, 9), (1, 11), """
...afb
..afdba
..afdba
afffdba
affdcba
affdba.
.aaaa..
"""),
    (MUG, (-6, 1), (1, 5), """
.aa....
afda...
afdca..
afcdaa.
.afdcba
.afddcb
.afddcba
..afdcba
...aaaa.
"""),
    (MUG, (-3, -8), (1, -3), """
...aa...
..afda..
..afdca.
..afda..
..afda..
.afdca..
.afdca..
.afdca..
.afdca..
.afdca..
.afdcba.
.afddcba
..afddcb
..afddcb
...afdcb
....aaab
"""),
    (TIPPED, (0, 8), (0, 12), """
.....ab
...aaffa
..affdfa
.afddcaa
.afdcba.
..afddba
...aaaa.
"""),
]
SHUT = {(9, 8): "c", (10, 8): "b", (11, 8): "b", (8, 9): "b", (12, 9): "b", (9, 10): "d", (10, 10): "c", (11, 10): "c"}
OPEN = {(x, y): "a" for y in (9, 10, 11) for x in range(8, 13)} | {(9, 11): "e", (10, 11): "b", (11, 11): "e", (8, 11): "c", (12, 11): "b",
    (9, 12): "a", (10, 12): "a", (11, 12): "a"}
MOUTHS = [SHUT, OPEN, OPEN, {}]


def colour(letter):
    return tuple(int(COLOURS[letter][i:i + 2], 16) for i in (0, 2, 4)) + (255,)


def stamp(image, rows, at):
    for y, row in enumerate(rows.strip("\n").split("\n")):
        for x, letter in enumerate(row):
            if letter != ".":
                image.putpixel((AT[0] + at[0] + x, AT[1] + at[1] + y), colour(letter))


def armless(body, step):
    """Il corpo senza il braccio che pende, con il contorno richiuso."""
    out = body.copy()
    for y in range(13, 26):
        edge = (6 if y < 22 else 5) if step == 0 else (6 if y < 18 else 7)
        for x in range(edge):
            out.putpixel((x, y), (0, 0, 0, 0))
        if out.getpixel((edge, y))[3] and out.getpixel((edge, y)) != colour("a"):
            out.putpixel((edge - 1, y), colour("a"))
    return out


def main():
    sheet = Image.new("RGBA", (CELL[0] * 4, CELL[1] * 2), (0, 0, 0, 0))
    walk = Image.open(os.path.join(ART, "naufrago_corpo.png")).convert("RGBA")
    for step in range(2):
        body = armless(walk.crop((step * BODY[0], 0, (step + 1) * BODY[0], BODY[1])), step)
        for pose, (mug, mug_at, arm_at, arm) in enumerate(ARMS):
            cell = Image.new("RGBA", CELL, (0, 0, 0, 0))
            cell.paste(body, AT)
            for (x, y), letter in MOUTHS[pose].items():
                cell.putpixel((AT[0] + x, AT[1] + y), colour(letter))
            stamp(cell, arm, arm_at)
            stamp(cell, mug, mug_at)
            sheet.paste(cell, (pose * CELL[0], step * CELL[1]))
    sheet.save(os.path.join(ART, "uovo_coro.png"))


if __name__ == "__main__":
    main()
