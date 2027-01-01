"""I due brani disco del Relitto, in game/audio/musica/disco: relitto.ogg mentre cammina, relitto_oblo.ogg mentre è al largo.
Uso: python3 tools/disco_relitto.py BANCO.sf2 [cartella], come disco.py, da cui vengono strumenti, effetti e licenza del banco.

Pop elettronico dei primi anni 80, in re minore: batteria elettronica secca, basso sintetico che salta l'ottava, ottoni sintetici,
schiocchi di dita. Schiocchi, coda del rullante e gridolini sono fatti qui.
Quello che cammina sono otto parti da quattro battute, e la prima è il giro di prova approvato. Quello al largo è una salita."""
import os
import sys
import numpy as np
import disco
from disco import KICK, OPEN, RATE, SHUT, SNARE, cut, eq, level, moved, room

TOM_LOW, TOM_MID, TOM_HIGH = 41, 45, 48
ELECTRONIC, MACHINE = 24, 25


def top(x):
    return level(lambda: np.abs(x).max())


def hits_of(sound, notes, steps):
    """Un suono fatto qui, messo a ogni nota con la sua forza."""
    n = disco.length(disco.BPM, steps)
    out = np.zeros(n)
    for at, _, _, force in notes:
        where = (round(at * 15 / disco.BPM * RATE) + np.arange(len(sound))) % n
        np.add.at(out, where, sound * (force / 127) ** 1.6)
    return out


def snap():
    """Uno schiocco di dita: due scatti vicini e un soffio a mezza altezza."""
    rng = np.random.default_rng(11)
    t = np.arange(int(0.16 * RATE)) / RATE
    noise = rng.standard_normal(len(t))
    body = disco.eq(cut(noise, 900, 5200), (2100, 0.28, 16))
    burst = np.exp(-t / 0.004) * 0.5 + np.where(t > 0.011, np.exp(-(t - 0.011) / 0.016), 0)
    return body * burst


def gated():
    """La coda di un rullante grosso, tagliata di netto."""
    rng = np.random.default_rng(12)
    t = np.arange(int(0.24 * RATE)) / RATE
    noise = disco.eq(cut(rng.standard_normal(len(t)), 260, 6500), (900, 0.9, 3), (4000, 0.8, 5))
    shape = np.clip(t / 0.002, 0, 1) * (0.75 + 0.25 * np.exp(-t / 0.03)) * np.exp(-t / 0.35) * np.clip((0.17 - t) / 0.02, 0, 1)
    return noise * shape


def yelp(rise, vowel):
    """Una vocale finta, cortissima, che salta di altezza."""
    t = np.arange(int(0.15 * RATE)) / RATE
    f = 440 * 2 ** ((74 - 69 + rise * np.clip(t / 0.05, 0, 1) - 5 * np.clip((t - 0.09) / 0.06, 0, 1)) / 12)
    turn = 2 * np.pi * np.cumsum(f) / RATE
    x = np.zeros(len(t))
    for k in range(1, 14):
        mouth = sum(g * np.exp(-0.5 * (np.log2(k * f / c) / w) ** 2) for c, w, g in vowel) + 0.03
        x += mouth / k ** 0.9 * np.sin(k * turn + k * k)
    x += 0.12 * np.abs(x).max() * cut(np.random.default_rng(13).standard_normal(len(t)), 1800, 6000)
    return x * np.clip(t / 0.008, 0, 1) * np.clip((0.15 - t) / 0.04, 0, 1)


UH = ((620, 0.4, 1.0), (1200, 0.3, 0.8), (2600, 0.2, 0.4))
IH = ((420, 0.4, 0.9), (2100, 0.25, 0.9), (3000, 0.2, 0.7))


def machine(bank, steps, kick, snare, hat, loud):
    """La batteria elettronica, secca: cassa corta, rullante con la coda tagliata, charleston."""
    x = disco.play(bank, disco.BPM, steps, MACHINE, kick, drums=True)
    y = disco.play(bank, disco.BPM, steps, ELECTRONIC, kick, drums=True)
    k = 0.5 * x / top(x) + y / top(y)
    k = eq(disco.dry(cut(disco.squash(k, 3), 58), kick, 0.065), (95, 0.4, 2), (220, 0.5, -3), (3200, 0.9, 16))
    out = k / top(k) * loud["kick"]
    s = disco.play(bank, disco.BPM, steps, ELECTRONIC, snare, drums=True)
    s = eq(disco.dry(disco.squash(s, 3), snare, 0.15), (220, 0.5, 3), (4200, 0.9, 8))
    tail = hits_of(gated(), snare, steps)
    out = out + s / top(s) * loud["snare"] + tail / top(tail) * loud["tail"]
    h = cut(disco.play(bank, disco.BPM, steps, MACHINE, hat, drums=True), 5000)
    return out + h / top(h) * loud["hat"]


def synth_bass(bank, steps, line, much, bright=1800):
    """Due bassi sintetici sovrapposti, corti e asciutti."""
    a = disco.play(bank, disco.BPM, steps, 38, line, variation=1)
    b = disco.play(bank, disco.BPM, steps, 38, line)
    x = a / top(a) + 0.6 * b / top(b)
    return eq(disco.small_box(disco.squash(cut(x, 55, bright * 2), 3.5), much), (700, 0.7, 3), (bright, 0.6, 2))


def at_levels(stems):
    return {name: disco.at_level(cut(disco.few_bits(x, 28000), 40 if name in ("batteria", "basso") else 160), db) for name, (x, db) in stems.items()}


# --- Mentre cammina ---

# Il basso: (posto, durata, nota, forza), una o due battute per volta.
JUMP = [(0, 0.9, 38, 120), (2, 0.6, 50, 100), (3, 0.9, 38, 108), (6, 0.8, 48, 112), (8, 0.9, 38, 112), (11, 0.6, 50, 106), (12, 0.8, 41, 108), (14, 1.2, 43, 112)]
RISE = [(0, 0.9, 34, 120), (2, 0.6, 46, 100), (3, 0.9, 34, 108), (6, 0.8, 46, 110), (8, 0.9, 36, 118), (10, 0.6, 48, 100), (11, 0.9, 36, 108), (14, 1.2, 48, 112)]
CLOSE = [(0, 0.9, 38, 120), (2, 0.6, 50, 100), (3, 0.9, 38, 108), (6, 0.8, 53, 114), (8, 0.8, 50, 106), (11, 0.6, 48, 104), (12, 0.8, 45, 110), (14, 1.2, 36, 110)]
# Più vuoto: tre colpi, e poi si aspetta.
BARE = [(0, 0.9, 38, 120), (3, 0.9, 38, 104), (6, 0.8, 48, 112), (14, 1.2, 43, 108)]
BARE_2 = [(0, 0.9, 38, 120), (3, 0.9, 38, 104), (6, 0.8, 53, 112), (11, 0.6, 50, 98), (14, 1.2, 36, 110)]


def hop(root, last):
    """Lo stesso salto su un'altra nota. `last`: la nota che porta alla battuta dopo."""
    return [(0, 0.9, root, 120), (2, 0.6, root + 12, 100), (3, 0.9, root, 108), (6, 0.8, root + 7, 110), (8, 0.9, root, 114), (11, 0.6, root + 12, 104), (14, 1.2, last, 110)]


def chords(*hits):
    return [(at, long, note, force) for at, long, notes, force in hits for note in notes]


DM, HIGH, FLAT, SUB = (62, 65, 69, 74), (65, 69, 74, 77), (62, 65, 70, 74), (64, 67, 72, 76)
CALL = chords((20, 0.6, DM, 108), (21, 0.6, DM, 100), (23, 1.6, HIGH, 120))
LIFT = chords((34, 1.0, FLAT, 110), (37, 1.0, FLAT, 104), (42, 1.0, SUB, 112), (45, 2.0, SUB, 118))
REPLY = chords((52, 0.6, DM, 108), (53, 0.6, DM, 100), (55, 1.0, HIGH, 118), (58, 1.6, DM, 112))
# In levare, corti e più piano.
PUSH = chords(*((bar * 16 + at, 0.6, DM if bar != 2 else FLAT if at < 8 else SUB, force) for bar in range(4) for at, force in ((2, 84), (10, 92))))
# Quando si apre: accordi che durano.
WIDE = chords((0, 5.0, (62, 65, 70, 74), 104), (10, 4.0, (62, 65, 70, 77), 110), (16, 5.0, (62, 67, 70, 74), 104), (26, 4.0, (62, 67, 70, 79), 110),
        (32, 5.0, (64, 67, 72, 76), 106), (42, 4.0, (64, 67, 72, 79), 112), (48, 6.0, (64, 69, 74, 76), 110), (58, 0.7, (64, 69, 73, 76), 112), (60, 2.4, (64, 69, 73, 81), 120))
ROLL = [(60, 1, SNARE, 78), (62, 1, SNARE, 92), (63, 1, SNARE, 108)]
BIG_ROLL = [(at, 1, SNARE, force) for at, force in ((56, 64), (58, 74), (59, 66), (61, 84), (62, 92), (63, 108))]
BUSY = [(at, {0: 92, 1: 44, 2: 78, 3: 50}[at % 4]) for at in range(16)]
EIGHTHS = [(at, 92 if at % 4 == 0 else 78) for at in range(0, 16, 2)]


def part(bass, brass=(), uh=(), ih=(), roll=ROLL, kick=range(16), snare=range(4), hats=BUSY, opens=(30, 46), snaps=(6, 14)):
    """Quattro battute. `bass`: una frase per battuta. `kick`: i battiti della cassa. `snare`: le battute con il rullante sul 2 e sul 4.
    `uh` e `ih`: i gridolini, (posto, forza)."""
    return dict(bass=[note for bar, phrase in enumerate(bass) for note in moved(phrase, bar * 16)], brass=list(brass),
            uh=[(at, 1, 0, force) for at, force in uh], ih=[(at, 1, 0, force) for at, force in ih],
            kick=[(b * 4, 1, KICK, 104 if b % 2 else 120 if b % 4 == 0 else 118) for b in kick],
            snare=[(bar * 16 + at, 1, SNARE, 116) for bar in snare for at in (4, 12)] + list(roll),
            hat=[(bar * 16 + at, 0.4, SHUT, force) for bar in range(4) for at, force in hats if bar * 16 + at not in opens] + [(at, 1.5, OPEN, 96) for at in opens],
            snaps=[(bar * 16 + at, 1, 0, 100) for bar in range(4) for at in snaps])


GROOVE = (JUMP, JUMP, RISE, CLOSE)
SONG = [
    part(GROOVE, CALL + LIFT + REPLY, uh=((14, 110), (62, 118)), ih=((30, 110), (31, 84))),
    # Gli ottoni lasciano spazio, e spingono solo in levare.
    part(GROOVE, PUSH),
    # Si apre: accordi lunghi, e il basso si sposta.
    part((hop(34, 41), hop(31, 38), hop(36, 43), hop(33, 36)), WIDE, uh=((31, 104),), opens=(14, 30, 46)),
    part(GROOVE, CALL + LIFT + REPLY),
    # Quasi solo basso e schiocchi.
    part((BARE, BARE_2, BARE, BARE_2), kick=(0, 2, 4, 6, 8, 10, 12, 14), snare=(), roll=(), hats=EIGHTHS, opens=(), snaps=(4, 12, 14)),
    # La cassa torna in quattro, gli ottoni da lontano, e si risale.
    part((BARE, BARE_2, RISE, CLOSE), PUSH[16:], ih=((31, 96),), snare=(2,), roll=BIG_ROLL, opens=(46,)),
    # Il pieno.
    part(GROOVE, CALL + LIFT + REPLY + PUSH[:8], uh=((14, 104),), opens=(14, 30, 46)),
    part(GROOVE, CALL + LIFT + REPLY, uh=((62, 118),), roll=BIG_ROLL),
]


def render(bank, parts):
    steps = disco.PART * len(parts)

    def notes(name):
        return [note for i, one in enumerate(parts) for note in moved(one[name], i * disco.PART)]

    drums = machine(bank, steps, notes("kick"), notes("snare"), notes("hat"), dict(kick=1.0, snare=0.95, tail=0.75, hat=0.5))
    bass = synth_bass(bank, steps, notes("bass"), 0.55, 2400)
    a, b = disco.play(bank, disco.BPM, steps, 62, notes("brass")), disco.play(bank, disco.BPM, steps, 61, notes("brass"))
    brass = room(eq(cut(a / top(a) + 0.5 * b / top(b), 240), (2400, 0.8, 5)), 0.25, 0.15)
    cries = room(hits_of(yelp(5, UH), notes("uh"), steps) + hits_of(yelp(7, IH), notes("ih"), steps), 0.35, 0.2)
    snaps = room(hits_of(snap(), notes("snaps"), steps), 0.3, 0.12)
    return at_levels(dict(batteria=(drums, 0), basso=(bass, -3.0), ottoni=(brass, -5.0), gridolini=(cries, -8.0), schiocchi=(snaps, -10.0)))


# --- Mentre è al largo ---

def climb(bank, folder):
    """La salita: otto battute, una per oblò. A ogni battuta entra qualcosa. Niente terza, solo re e la: il suono degli oblò sale
    un poco ogni volta, e così non stona. Nell'ultimo mezzo battito non c'è niente: lì ricomincia il moonwalk."""
    disco.BPM, steps = 96, 128  # otto battute da 2,5 s, quanto ci mette ogni oblò
    at_bar = lambda bar, spots: [(bar * 16 + at, *rest) for at, *rest in spots]
    kick, snare, hat, snaps, bass, push, toms = [], [], [], [], [], [], []
    for bar in range(8):
        kick.append((bar * 16, 1, KICK, 104 + bar * 3))
        if bar >= 1:
            kick += at_bar(bar, [(8, 1, KICK, 78 + bar * 4)])
        if bar in (4, 5, 6):
            kick += at_bar(bar, [(4, 1, KICK, 96), (12, 1, KICK, 96)])
        if bar >= 2:
            snaps += at_bar(bar, [(4, 1, 0, 84 + bar * 4), (12, 1, 0, 84 + bar * 4)])
        gap = 4 if bar < 2 else 2 if bar < 5 else 1
        hat += at_bar(bar, [(at, 0.4, SHUT, (46 + bar * 7) * (1.0 if at % 4 == 0 else 0.74 if at % 2 == 0 else 0.5)) for at in range(0, 14 if bar == 7 else 16, gap) if bar or at])
        # Il basso: un colpo, poi pulsa sempre più fitto.
        bass.append((bar * 16, 2.0 if bar < 3 else 1.1, 38, 116))
        spots = {1: (), 2: (8,), 3: (4, 8, 12), 4: (4, 6, 8, 12, 14), 5: tuple(range(2, 16, 2)), 6: tuple(range(2, 16, 2)), 7: tuple(range(2, 14, 2))}.get(bar, ())
        bass += at_bar(bar, [(at, 1.0, 38 if bar < 7 or at < 8 else {8: 41, 10: 43, 12: 45}[at], 92 + bar * 2) for at in spots])
        if bar >= 5:
            push += at_bar(bar, [(at, 0.8, note, 84 + bar * 4) for at in ((6, 14) if bar == 5 else (2, 6, 10, 14) if bar == 6 else (2, 6)) for note in (62, 69, 74)])
        if bar in (5, 6):
            snare += at_bar(bar, [(4, 1, SNARE, 80 + bar * 4), (12, 1, SNARE, 80 + bar * 4)])
    # La rullata: ottavi, sedicesimi, e i tamburi che scendono. Poi il vuoto.
    roll = [0, 2, 4, 6, 8, 9, 10, 11, 12, 12.5, 13, 13.5]
    snare += at_bar(7, [(at, 0.5, SNARE, 62 + i * 5.2) for i, at in enumerate(roll)])
    toms = at_bar(7, [(8, 0.8, TOM_HIGH, 92), (9, 0.8, TOM_HIGH, 84), (10, 0.8, TOM_MID, 100), (11, 0.8, TOM_MID, 90), (12, 0.8, TOM_LOW, 112), (13, 0.8, TOM_LOW, 118)])
    drums = machine(bank, steps, kick, snare, hat, dict(kick=1.0, snare=0.75, tail=0.5, hat=0.5))
    x = disco.play(bank, disco.BPM, steps, ELECTRONIC, toms, drums=True)
    drums = drums + 0.6 * disco.dry(x / top(x), toms, 0.16)
    n = disco.length(disco.BPM, steps)
    t = np.arange(n) / n * 8
    # Il vento che monta nelle ultime tre battute, a finestre sempre più acute.
    f = np.maximum(np.fft.rfftfreq(1024, 1 / RATE), 1)
    wind = disco.frames(np.random.default_rng(14).standard_normal(n), lambda spec, s: spec * np.exp(-0.5 * (np.log2(f / (500 * 2 ** (3.2 * np.clip((s / 2.5 - 5) / 2.9, 0, 1)))) / 0.45) ** 2))
    wind *= np.clip((t - 5) / 2.87, 0, 1) ** 2 * (t < 7.875)
    push = room(eq(cut(disco.play(bank, disco.BPM, steps, 90, push), 260), (2200, 0.8, 4)), 0.2, 0.1)
    snaps = room(hits_of(snap(), snaps, steps), 0.3, 0.12)
    bass = synth_bass(bank, steps, bass, 0.6)
    song = disco.mixed(at_levels(dict(batteria=(drums, 0), basso=(bass, -3.5), schiocchi=(snaps, -7.0), accordi=(push, -7.0), vento=(wind, -11.0))))
    # Gli ultimi istanti tacciono davvero, e il volume si misura dove la salita è piena.
    step = 15 / disco.BPM * RATE
    song[int(126.2 * step):] *= np.linspace(1, 0, len(song) - int(126.2 * step)) ** 3
    song *= 10 ** ((disco.LUFS + 1 - disco.loudness(song[int(80 * step):int(112 * step)])) / 20)
    disco.write_ogg(song, os.path.join(folder, "relitto_oblo.ogg"))
    print("relitto_oblo: %d battiti da %.6f s, %.4f s in tutto" % (steps // 4, 60 / disco.BPM, len(song) / RATE))


if __name__ == "__main__":
    climb(sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else disco.OUT)
    disco.BPM = 118
    disco.write(sys.argv[1], render, SONG, "relitto", *sys.argv[2:])
