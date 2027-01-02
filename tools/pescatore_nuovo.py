"""Il ritratto del Pescatore con l'aspetto nuovo, quello che si ha battendo la Sfuggita: il cappuccio è la bocca di lei.
Uso: python3 tools/pescatore_nuovo.py, poi un import del progetto. Serve Pillow. Le pose piccole stanno con quelle degli altri
eroi, in game/tools/finale_looks_art.gd.
Una lettera per quadretto: i grigi di sempre, e T è il turchese degli occhi della Sfuggita."""
import os
from PIL import Image

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "game", "art", "pescatore_nuovo.png")
COLOURS = dict(zip("12345678T", ("0d1115", "2a333b", "46525b", "65737d", "84939d", "a5b1b9", "c6d0d5", "e8eef1", "3fd0c8")))
ROWS = [
    "..................1...",
    "....111...111....181..",
    "...1TTT1.1TTT1..17871.",
    "...1T1T111T1T1..17671.",
    "..15TTT555TTT51.165616",
    "..1556655555541..151.6",
    ".155665555554431.151.6",
    ".155555555444331.151.7",
    "15666666666666431151.7",
    "1471717171717133115177",
    "13171117111711231151..",
    ".112225545222111.151..",
    ".171125555421171.151..",
    ".171717442171717.141..",
    ".156666666666651.151..",
    ".156544222443331.151..",
    ".1565544334334335511..",
    "156544433433333347761.",
    "177775433433323336761.",
    "16666643343332222151..",
    "17777743343332111151..",
    "1666664334333221.151..",
    ".1777543343332221141..",
    ".135544334333221.151..",
    "..15544334333221.151..",
    "..15444334333221.151..",
    "..15443333332221.151..",
    "...144331133221..151..",
    "..14443311332221.141..",
    "...11111..11111...1...",
]


def build():
    image = Image.new("RGBA", (22, 30), (0, 0, 0, 0))
    for y, row in enumerate(ROWS):
        for x, sign in enumerate(row):
            if sign != ".":
                image.putpixel((x, y), tuple(bytes.fromhex(COLOURS[sign])) + (255,))
    return image


if __name__ == "__main__":
    build().save(OUT)
