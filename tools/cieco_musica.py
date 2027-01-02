"""Il brano del Cieco, «Il bastone»: game/audio/musica/bastone.ogg, che ricomincia senza stacco.
Uso: python3 tools/cieco_musica.py [file.ogg]. Servono numpy e ffmpeg, nessun suono preso da fuori.

Un bastone batte sulla pietra e ascolta l'eco: presto e chiara se il muro è vicino, tardi e scura se è lontano, niente se
davanti è vuoto. Poi gli echi diventano note, e le note una melodia. Sei ottavi per battuta come i sei punti di una lettera
Braille: la melodia cade sui punti di LUCE, e nella parte in mezzo su quelli di BUIO.
Code, stanza ed echi dell'ultima battuta rientrano dall'inizio."""
import os
import subprocess
import sys
import zlib
import numpy as np

RATE = 22050
TARGET_LUFS = -26.0
EIGHTH = .30
BAR = 6 * EIGHTH
CYCLE = 4 * BAR
CYCLES = 16
# Prima del primo colpo: la musica entra sfumando, e i primi colpi si devono sentire.
LEAD = 1.5
TOTAL = round(CYCLES * CYCLE * RATE)
LUCE = ((0, 1, 2), (0, 2, 5), (0, 3), (0, 4))
BUIO = ((0, 1), (0, 2, 5), (1, 3), (0, 2, 4))
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../game/audio/musica/bastone.ogg")


# --- attrezzi ---
def hz(m): return 440.0 * 2.0 ** ((np.asarray(m, float) - 69) / 12)
def rng_of(*key): return np.random.default_rng(zlib.crc32(repr(key).encode()))
def secs(n): return np.arange(n) / RATE
def smooth(u): return .5 - .5 * np.cos(np.pi * np.clip(u, 0, 1))
def rms(x): return np.sqrt(np.mean(x * x)) + 1e-12
def low(f0, o=2): return lambda f: 1 / np.sqrt(1 + (f / f0) ** (2 * o))
def high(f0, o=2): return lambda f: 1 / np.sqrt(1 + (f0 / np.maximum(f, 1e-3)) ** (2 * o))
def bell(f0, w): return lambda f: np.exp(-.5 * (np.log2(np.maximum(f, 1) / f0) / w) ** 2)
def ring(x, g): return np.fft.irfft(np.fft.rfft(x) * g(np.fft.rfftfreq(len(x), 1 / RATE)), len(x))


def drift(n, rate, rng):
    p = rng.uniform(-1, 1, int(n / RATE * rate) + 4)
    x = secs(n) * rate
    i = x.astype(int)
    u = smooth(x - i)
    return p[i] * (1 - u) + p[i + 1] * u


def put(out, at, x):
    """Mette x nel giro: ciò che passa la fine rientra dall'inizio."""
    np.add.at(out, (round(at * RATE) + np.arange(len(x))) % len(out), x)


def room(length=4.5):
    rng = rng_of("stanza", "scala")
    n = int(length * RATE)
    t = secs(n)
    o = np.zeros(n)
    for f0, w, rt, l in ((190, .5, 2.4, .4), (420, .6, 3.2, 1.), (950, .6, 2.5, .7), (2000, .5, 1.2, .18)):
        x = ring(rng.standard_normal(n), bell(f0, w))
        o += l * x / rms(x) * np.exp(-6.9 * t / rt)
    o *= smooth(t / .045) * (1 - smooth((t - length + .8) / .8))
    o = np.concatenate([np.zeros(int(.03 * RATE)), o])
    f = np.fft.rfftfreq(len(o), 1 / RATE)
    return o / np.sqrt(np.mean(np.abs(np.fft.rfft(o))[(f > 200) & (f < 900)] ** 2))


def line(notes, n, glide):
    """(attesa, durata, altezza, forza) → altezza e forza in ogni istante, legate."""
    t = secs(n)
    p = np.full(n, float(notes[0][2]))
    a = np.zeros(n)
    for i, (at, dur, m, v) in enumerate(notes):
        if i:
            p += (m - notes[i - 1][2]) * smooth((t - at + glide / 2) / glide)
        a = np.maximum(a, v * smooth((t - at + .03) / .16) * (1 - smooth((t - at - dur + .02) / .22)))
    return p, a


# --- strumenti ---
def tap(v, rng, dark=1.):
    """Punta di legno sulla pietra: schiocco, le risonanze del legno, un colpo sordo sotto."""
    n = int(.25 * RATE)
    t = secs(n)
    j = rng.uniform(.985, 1.015)
    o = ring(rng.standard_normal(n) * np.exp(-t / .004), low(4200 * dark, 1.2)) * .9
    for f, l, d in ((620, .9, .022), (1180, 1., .016), (2050, .55, .010), (3050, .25, .007), (190, .5, .03)):
        o += l * np.exp(-t / d) * np.sin(2 * np.pi * f * j * t + .3)
    return v * ring(o * smooth(t / .0008), low(5200 * dark, 1.5))


def walk(out, at, v, gap, rng):
    """Un colpo e la sua eco, `gap` secondi dopo. Zero: nessuna risposta."""
    put(out, at, tap(v, rng))
    if gap:
        far = np.clip(gap / .5, 0, 1)
        put(out, at + gap, tap(v * (.50 - .18 * far), rng, .75 - .45 * far))
        put(out, at + 2.05 * gap, tap(v * (.22 - .08 * far), rng, .5 - .28 * far))


def pluck(m, v, rng, ring_s):
    """Corda di budello presa piano."""
    f = hz(m)
    n = int(ring_s * RATE)
    t = secs(n)
    o = np.zeros(n)
    base = 2.2 * (220 / f) ** .4
    for k in range(1, 16):
        fk = f * k * np.sqrt(1 + 6e-5 * k * k)
        if fk > 4200:
            break
        o += np.sin(np.pi * k * .31) / k ** 1.15 * low(900 + 600 * v, 1.4)(fk) * np.exp(-t / (base / (1 + .3 * (k - 1)))) \
            * np.sin(2 * np.pi * fk * t + (0 if k == 1 else rng.uniform(-.8, .8)))
    return v * o * smooth(t / .012) * (1 - smooth((t - ring_s + .5) / .5))


def reed(notes, rng, dark):
    """Un'ancia grave suonata piano: quasi solo armoniche dispari, e il fiato prima della nota."""
    n = int((max(a + d for a, d, _, _ in notes) + 1.) * RATE)
    p, a = line(notes, n, .07)
    t = secs(n)
    o = np.zeros(n)
    p = p + .05 * drift(n, 1.5, rng) \
        + .07 * np.sin(2 * np.pi * 4.4 * t) * smooth(np.convolve(a, np.ones(RATE) / RATE, "same") * 1.6 - .5)
    f = hz(p)
    turn = 2 * np.pi * np.cumsum(f) / RATE
    for h in range(1, 16):
        fh = f * h
        odd = 1. if h % 2 else .13 + .02 * h
        o += odd * np.sin(turn * h + .4 * h) / h ** 1.05 * low(1500 * dark, 1.3)(fh) * (fh < 5000) * a ** (1 + .12 * h)
    air = ring(rng.standard_normal(n), bell(1700, .7))
    return o + .055 * air / rms(air) * np.maximum(a, np.roll(a, -int(.06 * RATE))) * dark


def bowed(m, dur, v, rng):
    """Corde basse tenute, appena toccate."""
    n = int(dur * RATE)
    t = secs(n)
    turn = 2 * np.pi * np.cumsum(hz(m + .05 * drift(n, .7, rng))) / RATE
    o = np.zeros(n)
    for h in range(1, 14):
        o += np.sin(turn * h + h) / h ** .75 * low(1100, 1.2)(hz(m) * h) * (.7 + .3 * drift(n, .9, rng))
    return v * o * smooth(t / 1.8) * (1 - smooth((t - dur + 2.2) / 2.2))


# --- brano ---
T1 = ((62, 64, 65), (69, 67, 65), (64, 60), (62, 57))
T2 = ((62, 64, 65), (69, 72, 70), (69, 67), (69, 76))
T3 = ((65, 64, 62), (65, 64, 60), (62, 57), (62, 62))
T1_UNDER = ((57, 60, 62), (65, 64, 62), (60, 55), (57, 50))
B1 = ((67, 69), (70, 74, 72), (72, 69), (67, 65, 64))
B2 = ((65, 67), (69, 72, 69), (69, 65), (64, 62, 61))
B3 = ((65, 67), (70, 74, 70), (69, 65), (64, 61, 62))
B1_UNDER = ((60, 65), (62, 65, 65), (65, 60), (60, 57, 60))


def song():
    stick, strings, ghosts, song_, under = (np.zeros(TOTAL) for _ in range(5))
    rng = rng_of("bastone", "intero")

    def each(cycle, dots, do):
        for b, ds in enumerate(dots):
            for i, d in enumerate(ds):
                do(b, i, LEAD + cycle * CYCLE + (b * 6 + d) * EIGHTH)

    def sung(cycle, dots, tune, v, last, dark=.9, who="canto", shift=0):
        notes = []
        for b, ds in enumerate(dots):
            for i, d in enumerate(ds):
                # Ogni nota arriva fino alla prossima, anche oltre la battuta se la lettera dopo comincia più tardi.
                end = ds[i + 1] if i + 1 < len(ds) else 6 + (dots[b + 1][0] if b < 3 else 0)
                dur = last if b == 3 and i == len(ds) - 1 else (end - d) * EIGHTH
                notes.append(((b * 6 + d) * EIGHTH, dur * .97, tune[b][i] + shift, v * (1 if i == 0 else .88)))
        put(song_, LEAD + cycle * CYCLE, reed(notes, rng_of(who, cycle), dark))

    def strum(cycle, dots, tune, v, last=1.7):
        each(cycle, dots, lambda b, i, t: put(strings, t + rng.uniform(0, .012),
            pluck(tune[b][i], v * (1 if i == 0 else .83) * rng.uniform(.94, 1.05), rng, last if b == 3 and i else 1.7)))

    def reply(cycle, dots, tune, v, late, up=12):
        each(cycle, dots, lambda b, i, t: put(ghosts, t + late, pluck(tune[b][i] + up, v, rng, 1.5)))

    def steps(cycle, dots, v, gaps, only_first=False):
        each(cycle, dots, lambda b, i, t: None if only_first and i else walk(stick, t, v * (1 if i == 0 else .9), gaps[b], rng))

    def floor(cycle, notes):
        """Le corde sotto: (battuta, altezza, battute, forza)."""
        for i, (b, m, bars, v) in enumerate(notes):
            put(under, LEAD + cycle * CYCLE + b * BAR - .35, bowed(m, bars * BAR + 1.5, v, rng_of("sotto", cycle, i)))

    near = (.15,) * 4
    half = EIGHTH / 2
    # I. Il bastone, poi le note che tornano al posto dell'eco, poi la melodia.
    steps(0, LUCE, 1., (.11, .20, .42, 0))
    steps(1, LUCE, .9, (0,) * 4); reply(1, LUCE, T1, .8, half)
    steps(2, LUCE, .5, near); strum(2, LUCE, T1, .9); reply(2, LUCE, T1, .38, half); sung(2, LUCE, T1, .55, 1.1)
    floor(2, ((0, 50, 2, .7), (2, 48, 1, .6), (3, 50, 1, .6)))
    steps(3, LUCE, .38, near); strum(3, LUCE, T2, .9); sung(3, LUCE, T2, .85, 1.)
    floor(3, ((0, 50, 1, .8), (1, 53, 1, .85), (2, 48, 1, .85), (3, 45, 1, .8)))
    steps(4, LUCE, .42, near); strum(4, LUCE, T3, .8, 3.5); sung(4, LUCE, T3, .72, 2.0)
    floor(4, ((0, 46, 1, .7), (1, 48, 1, .7), (2, 50, 2, .7)))
    # Da solo in un posto più grande: lo spazio risponde più tardi, un'ottava sopra.
    steps(5, LUCE, .8, (.42, .42, .20, 0)); reply(5, LUCE, T2, .62, EIGHTH)
    # II. BUIO: il bastone quasi si ferma, e la melodia si apre.
    wide = (.42,) * 4
    low_song = ((0, 53, 1, .8), (1, 46, 1, .85), (2, 53, 1, .8), (3, 48, 1, .8))
    steps(6, BUIO, .55, wide, True); strum(6, BUIO, B1, .7); sung(6, BUIO, B1, .72, .55); floor(6, low_song)
    steps(7, BUIO, .55, wide, True); strum(7, BUIO, B2, .7); sung(7, BUIO, B2, .78, .55)
    floor(7, ((0, 43, 1, .8), (1, 53, 1, .8), (2, 50, 1, .8), (3, 45, 1, .85)))
    steps(8, BUIO, .55, wide, True); strum(8, BUIO, B1, .75); reply(8, BUIO, B1, .34, EIGHTH); sung(8, BUIO, B1, .92, .55)
    sung(8, BUIO, B1_UNDER, .50, .55, .6, "sotto voce"); floor(8, low_song)
    steps(9, BUIO, .55, wide, True); strum(9, BUIO, B3, .75, 3.); sung(9, BUIO, B3, .85, 1.5)
    floor(9, ((0, 43, 2, .85), (2, 50, 1, .8), (3, 45, .6, .8)))
    # Si è perso: un colpo nel vuoto, silenzio, poi cerca, e l'eco torna sempre più presto finché la parete è lì.
    at = LEAD + 10 * CYCLE
    walk(stick, at + 2 * EIGHTH, 1., 0, rng)
    for k, gap in ((8, .50), (11, .40), (14, .30), (17, .22), (19, .16), (21, .11), (22, .11), (23, .11)):
        walk(stick, at + k * EIGHTH, .8 if k < 22 else .9, gap, rng)
    # III. La strada adesso la sa.
    steps(11, LUCE, .5, near); strum(11, LUCE, T1, .9); reply(11, LUCE, T1, .42, half); sung(11, LUCE, T1, .75, 1.1)
    floor(11, ((0, 50, 2, .8), (2, 48, 1, .75), (3, 50, 1, .75)))
    steps(12, LUCE, .42, near); strum(12, LUCE, T2, .95); sung(12, LUCE, T2, .95, 1.)
    floor(12, ((0, 50, 1, .85), (1, 53, 1, .9), (2, 48, 1, .9), (3, 45, 1, .85)))
    steps(13, LUCE, .42, near); strum(13, LUCE, T1, .9); sung(13, LUCE, T1, .88, 1.1)
    sung(13, LUCE, T1_UNDER, .55, 1.1, .6, "sotto voce"); floor(13, ((0, 50, 2, .85), (2, 48, 1, .8), (3, 50, 1, .8)))
    steps(14, LUCE, .5, near); strum(14, LUCE, T3, .75, 3.5); sung(14, LUCE, T3, .68, 2.2)
    floor(14, ((0, 46, 1, .7), (1, 48, 1, .65), (2, 50, 2, .7)))
    # Restano le note dell'eco, e i passi che si allontanano.
    each(15, LUCE, lambda b, i, t: walk(stick, t, .7 - .12 * b, (.20, .30, .42, .5)[b], rng)); reply(15, LUCE, T3, .5, half)
    # Strumento, forza, quanta stanza: l'equilibrio è quello della prova approvata.
    hall = np.fft.rfft(room(), TOTAL)
    mix = np.zeros(TOTAL)
    stems = []
    for x, level, wet in ((stick, .10276, .04), (strings, .08392, .5), (ghosts, .05038, 1.5), (song_, .07178, .35), (under, .04481, .5)):
        y = level * ring(x + wet * np.fft.irfft(np.fft.rfft(x) * hall, TOTAL), lambda f: high(75)(f) * low(6500)(f))
        stems.append(y)
        mix += y
    return mix, stems


# --- livello e file ---
def lufs(x):
    f = np.fft.rfftfreq(len(x), 1 / RATE)
    shelf = 10 ** (4 / 20 * (1 / (1 + (1682 / np.maximum(f, 1)) ** 4)))
    y = np.fft.irfft(np.fft.rfft(x) * shelf * high(38)(f), len(x))
    part, hop = int(.4 * RATE), int(.1 * RATE)
    c = np.concatenate([[0], np.cumsum(y * y)])
    p = (c[part:] - c[:-part])[::hop] / part
    p = p[-.691 + 10 * np.log10(p + 1e-12) > -70]
    p = p[p > p.mean() * .1]
    return -.691 + 10 * np.log10(p.mean())


def soft(x, knee=.19, top=.315):
    over = np.maximum(np.abs(x) - knee, 0)
    r = top - knee
    return np.sign(x) * (np.minimum(np.abs(x), knee) + r * np.tanh(over / r))


def make():
    mix, stems = song()
    gain = 1.
    for _ in range(5):
        gain *= 10 ** ((TARGET_LUFS - lufs(soft(gain * mix))) / 20)
    return soft(gain * mix), [gain * s for s in stems]


def main(path=OUT):
    y, _ = make()
    pcm = np.clip(np.round(y * 32767 + rng_of("retino").uniform(-.5, .5, TOTAL)), -32768, 32767).astype("<i2")
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-f", "s16le", "-ar", str(RATE), "-ac", "1", "-i", "-", "-map_metadata", "-1",
        "-fflags", "+bitexact", "-flags:a", "+bitexact", "-c:a", "libvorbis", "-q:a", "3", path], input=pcm.tobytes(), check=True)
    print("%s: %.1f s, %d campioni, %.1f LUFS, picco %.3f" % (os.path.basename(path), TOTAL / RATE, TOTAL, lufs(y), np.abs(y).max()))


if __name__ == "__main__":
    main(*sys.argv[1:])
