"""Il brano disco del Banco: game/audio/musica/disco/banco.ogg. Svelto e leggero, in do minore: un basso suonato con il plettro,
chitarra stoppata, e pochi tintinnii come i riflessi di una palla a specchi.
Uso: python3 tools/disco_banco.py BANCO.sf2 [cartella], come disco.py, da cui vengono strumenti, effetti e licenza del banco.

Otto parti da quattro battute: due di do minore e due di fa minore."""
import sys
import numpy as np
import disco
from disco import CLAP, HIGH_CONGA, KICK, LOW_CONGA, MUTE_CONGA, OPEN, SHUT, SNARE, TAMB, cut, drive, eq, level, moved, room

disco.BPM = 120
SWING = 0.08

# Il basso: (posto, durata, nota, forza). Una frase è due battute di do minore o due di fa minore.
GROOVE = [(0, 0.8, 36, 122), (2, 0.5, 48, 100), (3, 0.9, 46, 112), (6, 1.5, 43, 116), (9, 0.5, 43, 82), (11, 0.9, 39, 110), (14, 0.6, 41, 104), (15, 0.6, 42, 92),
        (16, 1.6, 43, 118), (19, 0.6, 46, 106), (20, 0.6, 48, 114), (23, 0.6, 51, 116), (24, 0.5, 48, 90), (26, 1.2, 46, 110), (30, 0.6, 43, 104), (31, 0.6, 40, 94)]
AWAY = [(0, 0.8, 41, 122), (2, 0.5, 53, 100), (3, 0.9, 51, 112), (6, 1.5, 48, 116), (9, 0.5, 48, 82), (11, 0.9, 44, 110), (14, 0.6, 46, 104), (15, 0.6, 47, 92),
        (16, 1.6, 48, 118), (19, 0.6, 51, 106), (20, 0.6, 53, 114), (23, 0.6, 51, 104), (25, 0.5, 48, 100), (26, 0.5, 44, 104), (28, 0.8, 43, 116), (30, 0.6, 41, 104), (31, 0.6, 38, 98)]
SPARE = [(0, 0.8, 36, 122), (3, 0.9, 46, 110), (6, 1.5, 43, 114), (16, 1.6, 43, 118), (20, 0.6, 48, 110), (23, 0.6, 51, 112)]
SPARE_AWAY = [(0, 0.8, 41, 122), (3, 0.9, 51, 110), (6, 1.5, 48, 114), (16, 1.6, 48, 118), (28, 0.8, 43, 112), (30, 0.6, 41, 100), (31, 0.6, 38, 96)]
RUN = [(0, 0.8, 36, 122), (2, 0.5, 48, 104), (4, 0.5, 48, 80), (5, 0.9, 46, 110), (7, 0.5, 48, 96), (8, 0.5, 36, 108), (10, 0.5, 48, 104), (11, 0.9, 51, 114), (14, 0.9, 46, 108)] + GROOVE[8:]

CM, FM = (63, 67, 70), (63, 68, 72)
SCRATCH = ((0, 70, .3), (1, 52, .3), (2, 100, .5), (5, 94, .5), (6, 58, .3), (8, 76, .3), (9, 52, .3), (10, 104, .6), (13, 98, .5), (14, 60, .3), (15, 54, .3))
CHOPS = ((2, 100, .5), (5, 92, .5), (10, 104, .6))
HANDS = ((2, HIGH_CONGA, 84), (3, MUTE_CONGA, 60), (6, LOW_CONGA, 92), (7, LOW_CONGA, 74), (10, HIGH_CONGA, 90), (13, MUTE_CONGA, 62), (14, HIGH_CONGA, 80))
# I riflessi: tre o quattro note alte e poi più niente.
GLINT = [(at, 1.0, note, force) for at, note, force in ((20, 84, 92), (21, 91, 84), (22.5, 87, 96), (52, 84, 92), (53, 92, 84), (54.5, 89, 96))]
SHOWER = [(56 + i, 1.0, note, 100 - i * 4) for i, note in enumerate((96, 92, 89, 87, 84, 80, 77, 75))]
LIFT = [(56 + i, 1.05, note, 82 + i * 5) for i, note in enumerate((65, 67, 68, 70, 72, 74, 75, 79))]
HALO = [(32, 20, note, 84) for note in (72, 80)]
ROLL = [(62, 0.8, SNARE, 88), (63, 0.8, SNARE, 104)]
BIG_ROLL = [(56 + i, 0.8, SNARE, force) for i, force in enumerate((60, 48, 70, 54, 84, 72, 100, 112))]


def horns(*hits):
    return [(at, long, note, force) for at, long, notes, force in hits for note in notes]


TOOT = horns((28, 0.6, (67, 70, 75), 106), (30, 1.0, (67, 70, 74), 112))
TOOT_2 = TOOT + horns((60, 0.6, (68, 72, 77), 108), (61.5, 1.6, (67, 71, 77), 116))


def part(bass, strum=SCRATCH, strum_from=0, hands=HANDS, glint=(), brass=(), bow=(), roll=ROLL, kick=range(16), snare=True, hats=True):
    """Quattro battute."""
    return dict(bass=bass, glint=list(glint), brass=list(brass), bow=list(bow),
            guitar=[(bar * 16 + at + i * 0.03, long, note, force) for bar in range(strum_from, 4) for at, force, long in strum for i, note in enumerate(CM if bar < 2 else FM)],
            hands=[(bar * 16 + at, 0.8, which, force) for bar in range(4) for at, which, force in hands]
                + [(b * 4, 0.8, TAMB, 72) for b in range(16) if b % 2],
            kick=[(b * 4, 1, KICK, 118 if b % 2 == 0 else 110) for b in kick],
            snare=[(b * 4, 1, SNARE, 110) for b in range(16) if b % 2 and snare] + list(roll),
            clap=[(b * 4, 1, CLAP, 105) for b in range(16) if b % 2],
            hat=[(bar * 16 + at, 1.4 if at % 4 == 2 else 0.5, OPEN if at % 4 == 2 else SHUT, (80, 50, 94, 62)[at % 4])
                for bar in range(4) for at in range(0, 16, 1 if hats else 2)])


WHOLE = GROOVE + moved(AWAY, 32)
SONG = [
    part(WHOLE, glint=GLINT, brass=TOOT, bow=HALO),
    part(WHOLE, brass=TOOT_2),
    part(RUN + moved(AWAY, 32), glint=GLINT + SHOWER[2:], brass=TOOT),
    # Basso, batteria e riflessi; la chitarra rientra a metà.
    part(SPARE + moved(SPARE_AWAY, 32), strum=CHOPS, strum_from=2, glint=GLINT, hands=(), hats=False, roll=()),
    # Via la cassa, e poi si risale.
    part(SPARE + moved(AWAY, 32), strum=CHOPS, glint=GLINT[:3], kick=range(8, 16), snare=False, bow=LIFT, roll=BIG_ROLL),
    # Il pieno.
    part(WHOLE, glint=GLINT, brass=TOOT_2, bow=HALO),
    part(RUN + moved(AWAY, 32), glint=SHOWER, brass=TOOT),
    part(WHOLE, glint=GLINT, brass=TOOT, bow=LIFT, roll=BIG_ROLL),
]


def render(bank, parts):
    steps = disco.PART * len(parts)

    def notes(name):
        return disco.swing([note for i, one in enumerate(parts) for note in moved(one[name], i * disco.PART)], SWING)

    def sound(program, name, **more):
        return disco.play(bank, disco.BPM, steps, program, notes(name), **more)

    drums = 0
    for name, loud in (("kick", 1.0), ("snare", 0.52), ("clap", 0.42), ("hat", 0.18)):
        x = sound(0, name, drums=True)
        if name == "kick":
            x = eq(disco.dry(cut(disco.squash(x, 3), 48), notes(name), 0.1), (75, 0.4, 2), (180, 0.5, -3), (2800, 0.8, 10))
        elif name == "snare":
            x = eq(disco.dry(disco.squash(x, 3), notes(name), 0.11), (4000, 0.9, 5))
        elif name == "hat":
            x = cut(x, 4000)
        drums = drums + x / level(lambda: np.abs(x).max()) * loud
    bass = eq(disco.small_box(disco.squash(sound(34, "bass"), 3.5), 0.5), (1400, 0.7, 4))
    guitar = eq(drive(cut(sound(27, "guitar"), 350), 1.3), (2400, 0.8, 4))
    hands = sound(0, "hands", drums=True)
    glint = room(sound(9, "glint"), 0.45, 0.35)
    strings = room(eq(cut(sound(48, "bow", controls=((73, 30),)), 300), (2600, 0.9, 4)), 0.4)
    brass = room(cut(sound(61, "brass"), 220), 0.25)
    stems = dict(batteria=(drums, 0), basso=(bass, -1.0), chitarra=(guitar, -8.0), mani=(hands, -12.0), riflessi=(glint, -10.0), archi=(strings, -9.0), ottoni=(brass, -8.0))
    return {name: disco.at_level(cut(disco.few_bits(x), 40 if name in ("batteria", "basso") else 160), db) for name, (x, db) in stems.items()}


if __name__ == "__main__":
    disco.write(sys.argv[1], render, SONG, "banco", *sys.argv[2:])
