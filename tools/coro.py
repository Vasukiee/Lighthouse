"""Il coro dei Naufraghi: game/audio/musica/coro/*.ogg, cinque tracce lunghe uguali che ricominciano senza stacco.
Uso: python3 tools/coro.py BANCO.sf2 [cartella]. Servono numpy, fluidsynth e ffmpeg; strumenti, effetti e licenza del banco come in
disco.py, da cui vengono solo la fisarmonica e i suoi attrezzi. Con la cartella ci scrive anche il coro che perde le voci una a una,
e non tocca il gioco.

Le voci sono calcolate qui da zero: un fiato, le risonanze di una gola, le sillabe. Nessuna registrazione di persone.
Le tracce: `ultimo`, la voce che resta ultima; `seconda`; `bassi`; `coro`; `passi`, con pugni, boccali e fisarmonica.
Il primo giro è quello della prova scelta, e i livelli si misurano su quello. Negli altri `ultimo` dimentica le parole, attacca
tardi, stecca e ha il singhiozzo, e deve reggere anche da solo; gli altri intanto sanno la canzone un po' meglio di lui.
La melodia è scritta da zero. Tempi in battiti, note in numeri midi."""
import os
import sys
import numpy as np
import disco
from disco import RATE, cut, eq, room

# Le risonanze di ogni vocale: (Hz, larghezza, forza).
VOWELS = {
    "a": ((690, 110, 1.0), (1130, 130, .62), (2480, 200, .22), (3300, 260, .10)),
    "o": ((440, 90, 1.0), (820, 110, .60), (2450, 220, .12), (3200, 260, .07)),
    "e": ((500, 90, 1.0), (1680, 150, .42), (2450, 200, .26), (3300, 260, .10)),
    "i": ((310, 70, 1.0), (2050, 160, .34), (2750, 220, .22), (3400, 260, .10)),
    "u": ((330, 80, 1.0), (760, 110, .40), (2300, 220, .07), (3200, 260, .04)),
    "l": ((340, 90, .8), (1050, 160, .20), (2500, 260, .08), (3300, 300, .03)),
    "m": ((260, 80, .8), (900, 220, .07), (2200, 300, .03), (3200, 300, .01)),
}


def smooth(u):
    return .5 - .5 * np.cos(np.pi * np.clip(u, 0, 1))


def wander(n, rate, rng):
    """Un numero tra -1 e 1 che cambia piano."""
    points = rng.uniform(-1, 1, int(n / RATE * rate) + 4)
    x = np.arange(n) / RATE * rate
    i = x.astype(int)
    u = smooth(x - i)
    return points[i] * (1 - u) + points[i + 1] * u


def mouth(hz, shape, size):
    """Quanto passa a una frequenza. `shape`: le risonanze, anche che cambiano nel tempo. `size`: gola grande meno di 1."""
    return sum(a / (1 + ((hz - f * size) / (b * size)) ** 2) for f, b, a in shape)


def blended(first, then, u):
    return [tuple(p + (q - p) * u for p, q in zip(x, y)) for x, y in zip(first, then)]


class Singer:
    """Chi canta. `size`: la gola. `drunk`: quanto sbanda, in centesimi di semitono. `late`: ritardo medio, in secondi.
    `shake`: il tremolio delle note lunghe. `breathy`: quanta aria."""

    def __init__(self, seed, size=1.0, drunk=12, late=0.0, loose=.012, shake=18, breathy=.05, tune=0, tilt=1.0):
        self.rng = np.random.default_rng(seed)
        self.size, self.drunk, self.late, self.loose, self.shake, self.breathy, self.tune, self.tilt = size, drunk, late, loose, shake, breathy, tune, tilt

    def sing(self, notes, beat_s, total):
        """`notes`: (battito, durata, nota, sillaba, forza). Una sillaba: consonante e vocale; con "!" finale la nota si spezza,
        con "~" cede alla fine."""
        out = np.zeros(total)
        rng = self.rng
        before = None
        for at, long, note, word, force in notes:
            start = at * beat_s + self.late + rng.normal(0, self.loose)
            hold = long * beat_s
            n = int((hold + .09) * RATE)
            t = np.arange(n) / RATE
            cracks, sags = "!" in word, "~" in word
            word = word.strip("!~")
            vowel, lead = VOWELS[word[-1]], word[0] if len(word) > 1 else ""
            joined = before is not None and abs(before[0] - at) < .03
            slide = (before[1] - note) * 100 * np.exp(-t / .028) if joined else -rng.uniform(90, 200) * np.exp(-t / .045)
            cents = self.tune + slide + self.drunk * wander(n, 2.2, rng) + 6 * wander(n, 19, rng)
            cents += self.shake * np.sin(2 * np.pi * rng.uniform(4.8, 5.8) * t + rng.uniform(0, 6)) * smooth((t - .22) / .3)
            if cracks:
                k = np.exp(-.5 * ((t - .42 * hold) / .035) ** 2)
                cents += 520 * k
            if sags:
                cents -= 170 * smooth((t - .45 * hold) / (.6 * hold))
            pitch = 440 * 2 ** ((note - 69 + cents / 100) / 12)
            env = smooth(t / .03) * (1 - smooth((t - hold + .03) / .11)) * (1 - .22 * smooth(t / max(hold, .2))) * (1 + .07 * wander(n, 7, rng))
            if lead in "lm" and lead:
                shape = blended(VOWELS[lead], vowel, smooth((t - .035) / .05))
                env *= .55 + .45 * smooth((t - .03) / .04)
            else:
                shape = vowel
            phase = 2 * np.pi * np.cumsum(pitch) / RATE
            x = np.zeros(n)
            for k in range(1, int(4200 / pitch.min()) + 1):
                hz = k * pitch
                x += k ** -self.tilt * mouth(hz, shape, self.size) * np.sin(k * phase + .6 * k * k * .07) / (1 + (hz / 4000) ** 8)
            air = rng.standard_normal(n)
            spec = np.fft.rfft(air)
            f = np.fft.rfftfreq(n, 1 / RATE)
            air = np.fft.irfft(spec * mouth(f, vowel, self.size), n)
            air /= np.sqrt((air ** 2).mean()) + 1e-9
            x = (x + self.breathy * air) * env
            if lead == "h":
                puff = int(.07 * RATE)
                x[:puff] += .22 * air[:puff] * np.sin(np.pi * np.arange(puff) / puff) ** 2
            first = int(start * RATE)
            where = (first + np.arange(n)) % total
            np.add.at(out, where, force * x)
            before = (at + long, note)
        return out

    def hiccup(self, at, beat_s, total, note=64, force=.8):
        """Un singhiozzo: la gola scatta all'insù e si chiude."""
        n = int(.17 * RATE)
        t = np.arange(n) / RATE
        pitch = 440 * 2 ** ((note - 69 + 9 * smooth(t / .07)) / 12)
        phase = 2 * np.pi * np.cumsum(pitch) / RATE
        shape = blended(VOWELS["u"], VOWELS["i"], smooth(t / .09))
        x = sum(k ** -1.0 * mouth(k * pitch, shape, self.size) * np.sin(k * phase) for k in range(1, 9))
        x *= smooth(t / .006) * (1 - smooth((t - .085) / .02))
        out = np.zeros(total)
        out[(int(at * beat_s * RATE) + np.arange(n)) % total] = force * x
        return out


def scaled(x, rms):
    return x * rms / (np.sqrt((x ** 2).mean()) + 1e-9)


def crowd(seed, count, notes, beat_s, total, low=0, **more):
    """Un gruppo: gole diverse, ognuno con il suo ritardo e la sua intonazione."""
    rng = np.random.default_rng(seed)
    out = np.zeros(total)
    for i in range(count):
        one = Singer(seed * 100 + i, size=rng.uniform(.90, 1.10) - .04 * (low < 0), drunk=rng.uniform(8, 20), late=rng.uniform(-.012, .034),
            loose=.014, shake=rng.uniform(8, 26), breathy=rng.uniform(.04, .10), tune=rng.uniform(-14, 14), tilt=rng.uniform(.9, 1.15), **more)
        out += one.sing([(at, long, note + low, word, force) for at, long, note, word, force in notes], beat_s, total)
    return out


# --- Il tavolo e il pavimento ---

def knock(modes, seconds, noise=(0, 1000, .5), seed=1):
    rng = np.random.default_rng(seed)
    n = int(seconds * RATE)
    t = np.arange(n) / RATE
    x = sum(a * np.exp(-t / d) * np.sin(2 * np.pi * f * t) for f, d, a in modes)
    if noise[0]:
        air = eq(rng.standard_normal(n), (noise[1], noise[2], 24))
        x = x + noise[0] * air / np.abs(air).max() * np.exp(-t / .012)
    return x * smooth(t / .002) * (1 - smooth((t - seconds + .03) / .03))


STEP = knock([(68, .09, 1.0), (117, .07, .7), (196, .05, .8), (340, .035, .6), (560, .02, .35)], .35, (.8, 620, .8), 2)
FIST = knock([(152, .06, .8), (238, .05, 1.0), (391, .045, 1.1), (610, .03, .7)], .28, (.8, 1000, .8), 3)
MUG = knock([(1180, .05, .5), (1790, .04, .4), (2630, .02, .2), (420, .03, .5)], .22, (.2, 2000, .6), 4)


def hits(sound, at, beat_s, total):
    out = np.zeros(total)
    rng = np.random.default_rng(len(at) + len(sound))
    for when, force in at:
        for who in range(3):
            first = int((when * beat_s + rng.normal(.004, .007)) * RATE)
            np.add.at(out, (first + np.arange(len(sound))) % total, force * rng.uniform(.25, .45) * sound)
    return out


def squeeze(bank, bpm, beats, notes):
    """La fisarmonica piccola. `notes`: (battito, durata, nota, forza)."""
    return disco.play(bank, bpm, beats * 4, 21, [(at * 4, long * 4, note, force) for at, long, note, force in notes])


def below(note, scale):
    """Due gradi sotto, nella scala: la seconda voce."""
    while True:
        note -= 1
        if note % 12 in scale:
            break
    while True:
        note -= 1
        if note % 12 in scale:
            return note


# --- La canzone: cinque giri da sedici battiti ---

BPM, LAP = 138, 16
SCALE = (5, 7, 9, 10, 0, 2, 4)
CALL = [(0, .45, 57, "la", .95), (.5, .45, 60, "la", .95), (1, .45, 57, "la", .9), (1.5, .45, 60, "la", .95), (2, .9, 62, "lo", 1.05), (3, .8, 60, "lo", .95)]
ANSWER = [(4, .45, 58, "li", .9), (4.5, .45, 55, "li", .9), (5, .45, 58, "li", .9), (5.5, .45, 55, "li", .9), (6, .8, 57, "lo", 1.0)]
AGAIN = [(8, .45, 57, "la", .95), (8.5, .45, 60, "la", .95), (9, .45, 57, "la", .9), (9.5, .45, 60, "la", .95), (10, .9, 65, "he!", 1.15), (11, .8, 62, "lo", 1.0)]
HOME = [(12, .45, 60, "li", .95), (12.5, .45, 58, "li", .9), (13, .45, 55, "li", .9), (13.5, .45, 52, "li", .9), (14, 1.3, 53, "lo~", 1.0)]
TUNE = CALL + ANSWER + AGAIN + HOME

# La voce che resta ultima.
FORGETS = CALL + [
    # Non si ricorda le parole: a bocca chiusa, un singhiozzo, e riprende di corsa.
    (4, .45, 58, "mu", .7), (4.5, .45, 55, "mu", .7), (5, 1.0, 57, "mu", .65), (6.5, .22, 55, "li", .9), (6.75, .22, 55, "li", .9), (7, .7, 57, "lo", 1.05),
] + [(8, .45, 57, "la", .95), (8.5, .45, 60, "la", .95), (9, .45, 57, "la", .9), (9.5, .45, 60, "la", .95), (10, 1.8, 65, "he~", 1.15)] + HOME
LATE = [
    # Attacca un battito tardi e rincorre; poi la nota alta la prende troppo alta, e scende a cercarla.
    (1, .3, 57, "la", 1.0), (1.33, .3, 60, "la", 1.0), (1.66, .3, 57, "la", .95), (2, .9, 62, "lo", 1.05), (3, .8, 60, "lo", .95),
] + ANSWER + AGAIN[:4] + [(10, .42, 68, "he!", 1.15), (10.42, .25, 67, "e", 1.0), (10.67, .6, 65, "e", 1.0), (11.4, .5, 62, "lo", .9)] + HOME
PROUD = [
    # Ci crede: note lunghe, da tenore. Alla fine gli manca il fiato.
    (0, .9, 60, "la", 1.05), (1, .9, 57, "la", 1.0), (2, 1.9, 65, "lo", 1.15), (4, .9, 62, "li", 1.05), (5, .9, 58, "li", 1.0), (6, 1.5, 60, "lo!", 1.1),
    (8, .9, 60, "la", 1.05), (9, .9, 57, "la", 1.0), (10, 2.9, 65, "ha~", 1.2), (13.5, .4, 52, "li", .6), (14, 1.0, 53, "lo~", .8)]
PROUD = [(at, long, note, word, .8 * force) for at, long, note, word, force in PROUD]
BIG_END = CALL + [(4, .45, 58, "li", .9), (4.5, .45, 55, "li", .9), (5, .45, 58, "li", .9), (5.5, .45, 55, "li", .9), (6, .8, 57, "lo!", 1.0)] + AGAIN[:4] + [
    (10, .9, 65, "he!", 1.15), (11, .8, 62, "lo", 1.0), (12, .45, 60, "li", .95), (12.5, .45, 58, "li", .9), (13, .45, 55, "li", .9), (13.5, .45, 52, "li", .9), (14, .45, 53, "lo", 1.0), (14.75, .6, 53, "lo~", .85)]
LAST = [TUNE, FORGETS, LATE, PROUD, BIG_END]
# (battito, nota, forza)
LAST_HICCUPS = [[(7.05, 62, 1.0)], [(6.05, 65, 1.1)], [(.5, 60, .8), (7.3, 62, .9)], [(13.05, 67, 1.1)], [(7.05, 62, .9), (15.45, 66, 1.0)]]

# Il coro entra mezzo battito tardi, se ne accorge e rincorre.
MESSY = [(4.5, .4, 58, "li", .9), (5, .3, 55, "li", .8), (5.33, .3, 58, "li", .8), (5.66, .3, 55, "li", .8), (6, .8, 57, "lo", 1.0), (3.5, .4, 57, "ho", .55)]
CHOIR_HOME = [(at, long, note, word, force) for (at, long, note, _, force), word in zip(HOME, ("li", "li", "li", "li", "lo"))]
SHOUTS = [(7.5, .35, 60, "he", .9), (15.4, .35, 65, "he", .8)]
CHOIR = [
    MESSY + CHOIR_HOME + SHOUTS,
    ANSWER + [(10, 1.8, 65, "ho", .6)] + CHOIR_HOME + SHOUTS,
    [(0, .4, 57, "la", .8), (.5, .4, 60, "la", .8)] + MESSY[:5] + CHOIR_HOME + [(15.4, .35, 65, "he", .8)],
    [(2, 1.7, 57, "o", .5), (6, 1.4, 57, "o", .5), (10, 1.8, 62, "a", .7)] + CHOIR_HOME[3:] + SHOUTS[:1],
    MESSY + AGAIN[:4] + [(10, .9, 65, "he", 1.0), (11, .8, 62, "lo", .9)] + CHOIR_HOME[:4] + [(14, .45, 53, "lo", 1.0), (14.75, .5, 65, "he", 1.0)]]
# Uno del coro parte da solo mentre gli altri tacciono, si sente, e si vergogna.
ALONE = [(2 * LAP + 7.5, .4, 57, "la", 1.0), (2 * LAP + 8, .4, 60, "la", .95), (2 * LAP + 8.5, .4, 57, "la", .55), (2 * LAP + 9, .6, 56, "mu~", .22)]
CHOIR_HICCUPS = [(11.9, 57, 1.1, 1.0), (3.55, 66, .92, 1.0), (LAP + 7.1, 57, 1.1, 1.0), (2 * LAP + 11.9, 66, .92, 1.0), (3 * LAP + 7.6, 57, 1.1, 1.0),
    (4 * LAP + 3.55, 66, .92, 1.0), (4 * LAP + 7.1, 57, 1.1, .9), (4 * LAP + 7.6, 66, .92, 1.0)]

ROOTS = (41, 41, 43, 41, 41, 46, 48, 41)
BASS = [(bar * 2, .45, root, "mo", 1.0) for bar, root in enumerate(ROOTS)] + [(bar * 2 + 1, .45, root - 5, "mo", .7) for bar, root in enumerate(ROOTS)]
BASSES = [
    BASS, BASS,
    # Si addormentano su una nota, e si svegliano.
    [n for n in BASS if not 8 <= n[0] < 12] + [(8, 3.2, 41, "mo~", .8), (11.5, .35, 43, "ho", .9)],
    [(bar * 2, 1.7, root, "mo", .9) for bar, root in enumerate(ROOTS[:7])] + [(14, .45, 41, "mo", 1.0), (15, .45, 36, "mo", .7)],
    [n for n in BASS if n[0] < 14] + [(14, .45, 41, "mo", 1.0), (14.75, .5, 41, "ho", 1.0)]]
CHORDS = ((53, 57, 60), (53, 57, 60), (55, 58, 62), (53, 57, 60), (53, 57, 60), (53, 58, 62), (55, 58, 60), (53, 57, 60))


def box_lap(lap):
    """La fisarmonica in levare. Nel quarto giro tiene gli accordi; alla fine dell'ultimo si ferma con gli altri."""
    if lap == 3:
        return [(bar * 2, 1.8, note + 12, 62) for bar, chord in enumerate(CHORDS[:7]) for note in chord] + [(b, .3, note + 12, 74) for b in (14.5, 15.5) for note in CHORDS[7]]
    out = [(bar * 2 + b + .5, .3, note + 12, 74) for bar, chord in enumerate(CHORDS) for b in (0, 1) for note in chord]
    if lap == 4:
        out = [n for n in out if n[0] < 14] + [(at, .4, note + 12, 84) for at in (14, 14.75) for note in CHORDS[7]]
    return out


TABLE = dict(passi=[(b, 1.0) for b in range(0, 16, 2)], pugni=[(b, .8) for b in range(1, 16, 2)] + [(7.5, .5), (15.5, .6)], boccali=[(3.5, .5), (7, .8), (11.5, .5), (15, .9)])
TABLES = [
    TABLE,
    dict(TABLE, boccali=[(3.5, .5), (6.5, .7), (11, .8), (15, .9)]),
    # Un pestone in ritardo, da solo.
    dict(TABLE, pugni=TABLE["pugni"][:-1] + [(12.5, .4), (15.5, .6)], passi=TABLE["passi"] + [(10.5, .6)]),
    dict(passi=[(b, .8) for b in range(0, 16, 4)], pugni=[(b, .45) for b in range(2, 14, 4)] + [(13, .6), (15, .9), (15.5, .7)], boccali=[(7.5, .8), (13.5, .4)]),
    dict(passi=[(b, 1.0) for b in range(0, 14, 2)] + [(14, 1.1), (14.75, 1.1)], pugni=[(b, .8) for b in range(1, 14, 2)] + [(7.5, .5), (14, .7), (14.75, .8)], boccali=[(3.5, .5), (7, .8), (11.5, .5), (14.8, 1.1)])]

NAMES = ("ultimo", "seconda", "bassi", "coro", "passi")
# Quanto si sente ogni traccia rispetto alla prima, in dB: come nella prova.
LEVELS = (0, -2.5, -2.0, 1.5, -1.5)
LOWS = (110, 110, 70, 110, 55)
SEED = 43


def laid(laps):
    return [(lap * LAP + note[0],) + tuple(note[1:]) for lap, notes in enumerate(laps) for note in notes]


def like_first(x, rms, first):
    """Porta a `rms` il primo giro, e il resto di conseguenza."""
    return x * rms / (np.sqrt((x[:first] ** 2).mean()) + 1e-9)


def tracks(bank):
    beat_s = 60 / BPM
    first = round(LAP * beat_s * RATE)
    total = round(LAP * len(LAST) * beat_s * RATE)
    last = Singer(SEED, size=1.03, drunk=30, late=.014, loose=.022, shake=30, breathy=.09, tune=-6)
    one = last.sing(laid(LAST), beat_s, total)
    for at, note, force in laid(LAST_HICCUPS):
        one += last.hiccup(at, beat_s, total, note, force * 1.2)
    # La seconda voce sa la canzone: tiene la melodia giusta anche quando l'altro sbaglia, tranne dove lui fa il tenore.
    under = [(at, long, below(note, SCALE), word.strip("!~"), force) for at, long, note, word, force in laid([TUNE, TUNE, TUNE, PROUD, BIG_END])]
    two = Singer(SEED + 1, size=.94, drunk=16, late=.01, loose=.014, shake=16, breathy=.06, tune=5).sing(under, beat_s, total)
    three = crowd(SEED + 2, 3, laid(BASSES), beat_s, total)
    four = like_first(crowd(SEED + 3, 7, laid(CHOIR), beat_s, total), .1, first)
    gulps = sum(Singer(SEED + 9, size=size).hiccup(at, beat_s, total, note, .8 * force) for at, note, size, force in CHOIR_HICCUPS)
    four += like_first(gulps, .02, first)
    shy = Singer(SEED + 20, size=1.07, drunk=22, late=.01, shake=24, breathy=.08, tune=9).sing(ALONE, beat_s, total)
    four += shy * .22 / np.abs(shy).max()
    at = {id: laid([table[id] for table in TABLES]) for id in TABLE}
    five = like_first(hits(STEP, at["passi"], beat_s, total), .1, first) + .8 * like_first(hits(FIST, at["pugni"], beat_s, total), .1, first)
    five += .25 * like_first(hits(MUG, at["boccali"], beat_s, total), .1, first)
    music = squeeze(bank, BPM, LAP * len(LAST), laid([box_lap(lap) for lap in range(len(LAST))]))
    music = music[:total] if len(music) >= total else np.pad(music, (0, total - len(music)))
    five += .55 * like_first(eq(cut(music, 220, 4200), (1200, .8, 3)), .1, first)
    out = []
    for x, level, low in zip((one, two, three, four, five), LEVELS, LOWS):
        x = eq(cut(x, low), (2400, .7, 3), (300, .6, -1))
        # Il pavimento di legno di una taverna, e la grana a pochi bit.
        x = disco.few_bits(room(like_first(x, .1, first), .22, .16), 20000, 7)
        out.append(like_first(x, .1, first) * 10 ** (level / 20))
    return total, first, out


def main(bank, folder=None):
    total, first, parts = tracks(bank)
    gain = 10 ** ((disco.LUFS + 2 - disco.loudness(sum(parts)[:first] * .2)) / 20) * .2
    to = folder or os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "game", "audio", "musica", "coro")
    os.makedirs(to, exist_ok=True)
    for name, x in zip(NAMES, parts):
        disco.write_ogg(x * gain, os.path.join(to, name + ".ogg"))
        y = x * gain
        print("%-8s LUFS %.1f, picco %.2f, giri in dB %s, giunta %.4f" % (name, disco.loudness(y), np.abs(y).max(),
            [round(float(20 * np.log10(np.sqrt((y[i * first:(i + 1) * first] ** 2).mean()) + 1e-9)), 1) for i in range(len(LAST))], abs(y[0] - y[-1])))
    print("insieme: picco %.2f" % np.abs(sum(parts) * gain).max())
    if folder:
        fade = int(.14 * RATE)
        story = np.zeros(total * 2)
        # Quando, in giri, tace una traccia.
        until = {4: 3, 3: 4, 5: 5, 2: 6, 1: 10}
        for k, x in enumerate(parts, 1):
            shape = np.ones(total * 2)
            end = min(until[k] * first, total * 2)
            shape[end:] = 0
            shape[max(0, end - fade):end] = np.linspace(1, 0, min(fade, end)) ** 2 if end < total * 2 else 1
            story += np.tile(x, 2) * shape
        disco.write_ogg(story * gain, os.path.join(to, "perde-le-voci.ogg"))
        disco.write_ogg(sum(parts) * gain, os.path.join(to, "tutti.ogg"))
    print("%d al minuto, %d battiti, %.3f s" % (BPM, LAP * len(LAST), total / RATE))


if __name__ == "__main__":
    main(*sys.argv[1:])
