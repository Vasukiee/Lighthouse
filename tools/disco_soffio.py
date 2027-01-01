"""Il brano disco del Soffio: game/audio/musica/disco/soffio.ogg. Funk elettronico su un solo accordo, re minore settima: un basso
che schiocca e scivola, mani sul 2 e sul 4, ottoni, e un robot che fa da ritornello.
Uso: python3 tools/disco_soffio.py BANCO.sf2 [cartella], come disco.py, da cui vengono strumenti, effetti e licenza del banco.
Serve anche espeak-ng: la voce del robot parte da lì.

Come nel primo, otto parti da quattro battute, e la prima è il giro di prova approvato."""
import os
import struct
import subprocess
import sys
import tempfile
import numpy as np
import disco
from disco import CLAP, KICK, OPEN, RATE, SHUT, SNARE, cut, drive, eq, level, moved, room

disco.BPM = 124


def talk(words, steps, chords):
    """Il robot: una voce finta che dice le sillabe, e un accordo di sintetizzatore che ne prende la bocca.
    `words`: (posto, durata in posti, sillaba). `chords`: (posto, durata, note)."""
    n = disco.length(disco.BPM, steps)
    step = 15 / disco.BPM * RATE
    mouth = np.zeros(n)
    for at, long, word in words:
        with tempfile.TemporaryDirectory() as folder:
            path = os.path.join(folder, "a.wav")
            subprocess.run(["espeak-ng", "-v", "it", "-s", "130", "-p", "40", "-w", path, word], check=True, capture_output=True)
            raw = open(path, "rb").read()
            own = struct.unpack("<I", raw[24:28])[0]
            x = np.frombuffer(raw[44:len(raw) - len(raw) % 2], "<i2") / 32768
        loud = np.flatnonzero(np.abs(x) > 0.02)
        x = x[loud[0]:loud[-1]]
        want = int(long * step)
        # La si allunga o accorcia a finestre, senza cambiarne l'altezza.
        size, hop = int(0.03 * own) * 2, int(0.0075 * own) * 2
        total = int(want * own / RATE)
        out, window = np.zeros(total + size), np.hanning(size)
        for i in range(0, total, hop):
            a = int(i / total * max(1, len(x) - size))
            piece = x[a:a + size]
            out[i:i + len(piece)] += piece * window[:len(piece)]
        x = np.interp(np.arange(want) * own / RATE, np.arange(total), out[:total])
        x *= np.clip(np.arange(want) / 200, 0, 1) * np.clip((want - np.arange(want)) / 900, 0, 1) / np.abs(x).max()
        where = (int(at * step) + np.arange(want)) % n
        np.add.at(mouth, where, x)
    carrier = np.zeros(n)
    for at, long, notes in chords:
        want = int(long * step)
        t = np.arange(want) / RATE
        for note in notes:
            for cents in (-6, 5):
                f = 440 * 2 ** ((note - 69 + cents / 100) / 12)
                top = int(9000 / f)
                # Arriva alla nota da sotto, come una voce.
                turn = 2 * np.pi * np.cumsum(f * 2 ** (-1.2 / 12 * np.exp(-t / 0.035))) / RATE
                x = sum(np.sin(k * turn) / k for k in range(1, top + 1))
                x *= np.clip(t / 0.006, 0, 1) * np.clip((want / RATE - t) / 0.02, 0, 1)
                np.add.at(carrier, (int(at * step) + np.arange(want)) % n, x)
    edges = np.geomspace(110, 7800, 23)
    f = np.fft.rfftfreq(1024, 1 / RATE)
    bands = [(f >= a) & (f < b) for a, b in zip(edges, edges[1:])]
    hop, window = 256, np.hanning(1025)[:-1]

    def mouthed(spec, t):
        start = int(t * RATE) - 512
        voice = np.abs(np.fft.rfft(mouth[(start + np.arange(1024)) % n] * window))
        out = np.zeros_like(spec)
        for band in bands:
            if band.any():
                own = np.sqrt((np.abs(spec[band]) ** 2).mean()) + 1e-3
                out[band] = spec[band] / own * np.sqrt((voice[band] ** 2).mean())
        return out
    return disco.frames(carrier, mouthed)


def echo(x, seconds, gain, high=3000):
    return x + gain * cut(np.roll(x, round(seconds * RATE)), 300, high)


LOW, UP = (50, 57, 60, 65), (53, 60, 65, 69)
CHORD, HIGH = (65, 69, 72, 76), (69, 72, 77, 81)

# Il basso: (posto, durata, nota, forza), due battute per volta.
GROOVE = [(0, 1.6, 38, 120), (3, 0.6, 50, 122), (6, 0.9, 48, 104), (7, 0.9, 50, 112), (10, 1.7, 45, 116), (13, 0.7, 41, 100), (14, 1.6, 43, 114)]
ANSWER = [(16, 1.6, 38, 120), (19, 0.6, 50, 122), (21, 0.7, 48, 98), (22, 1.5, 50, 114), (26, 0.7, 53, 118), (27, 0.7, 50, 98), (28, 0.8, 48, 110), (30, 1.7, 36, 112)]
DIVE = ANSWER[:4] + [(26, 0.7, 53, 118), (27, 0.7, 53, 96), (28, 3.4, 50, 120)]
# Più schiocchi, meno fondo.
POPS = [(0, 0.9, 38, 122), (2, 0.5, 50, 108), (3, 0.5, 50, 120), (6, 0.6, 48, 112), (7, 0.9, 50, 104), (10, 1.7, 45, 116), (13, 0.5, 57, 118), (14, 0.5, 55, 104), (15, 0.5, 53, 96),
        (16, 0.9, 38, 122), (19, 0.6, 50, 122), (22, 0.6, 53, 118), (23, 0.6, 50, 100), (25, 0.5, 48, 104), (26, 0.9, 50, 112), (29, 0.6, 41, 104), (30, 1.7, 43, 114)]
# Quasi niente: il primo colpo e la risposta.
SPARE = [(0, 1.6, 38, 122), (3, 0.6, 50, 122), (14, 1.6, 43, 112), (16, 1.6, 38, 122), (19, 0.6, 50, 122), (22, 1.5, 50, 112)]


def up_from(at):
    """Una nota che arriva da due semitoni sotto."""
    return [(at + i / 8, -2.0 * (1 - i / 6)) for i in range(7)] + [(at + 2.5, 0)]


DOWN = [(61 + i / 8, -i / 2) for i in range(20)] + [(64, 0)]

GRIP = ((2, 84), (5, 70), (6, 96), (10, 84), (13, 66), (14, 90))
HOOK = [((20, 1.8, "oh"), (20, 2, LOW)), ((22.5, 1.3, "ah"), (22.5, 1.5, UP)), ((24, 3.6, "uà"), (24, 3.8, LOW))]
REPLY = [((52, 1.8, "oh"), (52, 2, LOW)), ((54.5, 1.3, "ah"), (54.5, 1.5, UP))]
STUTTER = [((56, 0.8, "uà"), (56, 0.9, UP)), ((57.5, 0.8, "uà"), (57.5, 0.9, UP)), ((59, 2.6, "uà"), (59, 2.8, LOW))]
ROLL = [(61, 0.8, SNARE, 70), (62, 0.8, SNARE, 90), (63, 0.8, SNARE, 100)]
BIG_ROLL = [(56, 0.8, SNARE, 66), (58, 0.8, SNARE, 76), (59, 0.8, SNARE, 62)] + [(61, 0.8, SNARE, 84), (62, 0.8, SNARE, 98), (63, 0.8, SNARE, 110)]


def horns(*hits):
    return [(at, long, note, force) for at, long, notes, force in hits for note in notes]


CALL = horns((12, 0.8, CHORD, 112), (13.5, 1.2, HIGH, 122))
CALL_2 = horns((44, 0.8, CHORD, 112), (45.5, 1.2, HIGH, 122))
LAST = horns((56, 0.7, CHORD, 110), (57, 0.7, CHORD, 104), (58, 3.0, HIGH, 124))


def part(bass, robot=(), brass=(), slides=(10, 42), dive=True, fall=False, grip=GRIP, grip_from=0, kick=range(16), snare=True, hats=True, roll=ROLL):
    """Quattro battute. `slides`: quali note del basso arrivano da sotto. `dive`: in fondo il basso precipita. `fall`: l'ultimo
    colpo degli ottoni cade."""
    return dict(bass=bass, slides=[b for at in slides for b in up_from(at)] + (DOWN if dive else []),
            brass=list(brass), fall=[(59.8 + i / 8, -i * 0.55) for i in range(10)] + [(72, 0)] if fall else [],
            words=[w for w, _ in robot], chords=[c for _, c in robot],
            guitar=[(bar * 16 + at, 0.4, note, force) for bar in range(grip_from, 4) for at, force in grip for note in (60, 65, 69)],
            kick=[(b * 4, 1, KICK, 118 if b % 2 == 0 else 110) for b in kick] + [(at, 1, KICK, 84) for at in (27, 59) if at // 4 in kick],
            snare=[(b * 4, 1, SNARE, 112) for b in range(16) if b % 2 and snare] + list(roll),
            clap=[(b * 4, 1, CLAP, 105) for b in range(16) if b % 2],
            hat=[(bar * 16 + at, 1.6 if at % 4 == 2 else 0.5, OPEN if at % 4 == 2 else SHUT, (82, 46, 92, 58)[at % 4])
                for bar in range(4) for at in range(0, 16, 1 if hats else 2)])


TWICE = GROOVE + ANSWER + moved(GROOVE, 32)
SONG = [
    part(TWICE + moved(DIVE, 32), HOOK + REPLY, CALL + CALL_2 + LAST, fall=True),
    # Il robot tace, gli ottoni rispondono tra loro.
    part(TWICE + moved(ANSWER, 32), (), CALL + horns((28, 0.7, CHORD, 108), (29.5, 1.0, CHORD, 100)) + CALL_2, dive=False),
    part(POPS + moved(POPS, 32), HOOK + REPLY + STUTTER, CALL + CALL_2, dive=False),
    # Basso e batteria da soli; la chitarra rientra a metà.
    part(SPARE + moved(SPARE[:4] + DIVE[3:], 32), (), grip=((6, 92), (14, 90)), grip_from=2, slides=(), hats=False, roll=()),
    # Via la cassa: il robot, le mani, e poi si risale.
    part(SPARE + moved(GROOVE + DIVE, 32), HOOK + REPLY + STUTTER, slides=(42,), kick=range(8, 16), snare=False, roll=BIG_ROLL),
    # Il pieno.
    part(TWICE + moved(DIVE, 32), HOOK + REPLY, CALL + CALL_2 + LAST, fall=True),
    part(POPS + moved(POPS, 32), HOOK[:2] + REPLY + STUTTER, CALL + horns((28, 0.7, CHORD, 108), (29.5, 1.0, CHORD, 100)) + CALL_2, dive=False),
    part(TWICE + moved(DIVE, 32), HOOK + REPLY, CALL + CALL_2 + LAST, fall=True, roll=BIG_ROLL[3:]),
]


def render(bank, parts):
    steps = disco.PART * len(parts)

    def notes(name):
        return [note for i, one in enumerate(parts) for note in moved(one[name], i * disco.PART)]

    def sound(program, name, **more):
        return disco.play(bank, disco.BPM, steps, program, notes(name), **more)

    drums = 0
    for name, loud in (("kick", 1.0), ("snare", 0.55), ("clap", 0.5), ("hat", 0.17)):
        x = sound(0, name, drums=True)
        if name == "kick":
            x = eq(disco.dry(cut(disco.squash(x, 3), 48), notes(name), 0.11), (75, 0.4, 2), (180, 0.5, -3), (2800, 0.8, 10))
        elif name == "snare":
            x = eq(disco.dry(disco.squash(x, 3), notes(name), 0.13), (4000, 0.9, 5))
        elif name == "hat":
            x = cut(x, 4000)
        drums = drums + x / level(lambda: np.abs(x).max()) * loud
    slap, synth = sound(36, "bass", bends=notes("slides")), sound(38, "bass", bends=notes("slides"))
    bass = slap / level(lambda: np.abs(slap).max()) + 0.75 * cut(synth, None, 1800) / level(lambda: np.abs(synth).max())
    bass = eq(disco.small_box(disco.squash(bass, 3.5), 0.6), (2000, 0.7, 5))
    brass = room(eq(drive(cut(sound(61, "brass", bends=notes("fall")), 220), 1.6), (1600, 0.8, 4)), 0.25)
    guitar = cut(sound(28, "guitar"), 400)
    robot = talk(notes("words"), steps, notes("chords"))
    robot = echo(eq(drive(robot, 1.5), (1800, 0.9, 3)), 15 / disco.BPM * 3, 0.15)
    stems = dict(batteria=(drums, 0), basso=(bass, -1.5), ottoni=(brass, -6.0), chitarra=(guitar, -12.0), robot=(robot, -4.0))
    return {name: disco.at_level(cut(disco.few_bits(x), 40 if name in ("batteria", "basso") else 160), db) for name, (x, db) in stems.items()}


if __name__ == "__main__":
    disco.write(sys.argv[1], render, SONG, "soffio", *sys.argv[2:])
