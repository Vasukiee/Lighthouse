"""I suoni del Cieco: game/audio/colpo_cieco.wav, lampada_spenta.wav e lampada_accesa.wav.
Uso: python3 tools/cieco_suoni.py [cartella]. Serve numpy. Gli altri suoni li fa game/tools/make_sounds.gd: questi stanno a
parte perché sono stati scelti così, e rifatti là non sarebbero più gli stessi."""
import os
import sys
import wave
import zlib
import numpy as np

RATE = 22050
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../game/audio")


def rng_of(*key): return np.random.default_rng(zlib.crc32(repr(key).encode()))
def secs(n): return np.arange(n) / RATE
def smooth(u): return .5 - .5 * np.cos(np.pi * np.clip(u, 0, 1))
def low(f0, o=2): return lambda f: 1 / np.sqrt(1 + (f / f0) ** (2 * o))
def high(f0, o=2): return lambda f: 1 / np.sqrt(1 + (f0 / np.maximum(f, 1e-3)) ** (2 * o))
def bell(f0, w): return lambda f: np.exp(-.5 * (np.log2(np.maximum(f, 1) / f0) / w) ** 2)
def ring(x, g): return np.fft.irfft(np.fft.rfft(x) * g(np.fft.rfftfreq(len(x), 1 / RATE)), len(x))
def blank(s): return np.zeros(int(s * RATE))


def drift(n, rate, rng):
    p = rng.uniform(-1, 1, int(n / RATE * rate) + 4)
    x = secs(n) * rate
    i = x.astype(int)
    u = smooth(x - i)
    return p[i] * (1 - u) + p[i + 1] * u


def put(out, at, x):
    i = int(at * RATE)
    k = min(len(x), len(out) - i)
    out[i:i + k] += x[:k]


def noise(s, key, f0, w):
    x = ring(rng_of(key).standard_normal(int(s * RATE)), bell(f0, w))
    return x / (np.sqrt(np.mean(x * x)) + 1e-12)


def modes(s, fs, bend=0.):
    t = secs(int(s * RATE))
    return sum(l * np.exp(-t / d) * np.sin(2 * np.pi * f * (t + bend * d * (1 - np.exp(-t / d))) + .2) for f, l, d in fs) \
        * smooth(t / .0012)


def sweep(s, key, a, b, w, peak):
    """Aria che passa: un fruscio che sale da `a` a `b`, più forte a `peak` della sua durata."""
    n = int(s * RATE)
    t = secs(n) / s
    o = np.zeros(n)
    for i, u in enumerate(np.linspace(0, 1, 9)):
        o += noise(s, (key, i), a * (b / a) ** u, w) * np.exp(-.5 * ((t - u) / .09) ** 2)
    return o * np.where(t < peak, smooth(t / peak), smooth((1 - t) / (1 - peak)))


def thump(f): return modes(.3, ((f, 1., .05), (f * 1.9, .55, .03), (f * 3.3, .35, .018)), .5)


def colpo_cieco():
    """L'aria che si apre nel buio, e in fondo un colpo sordo."""
    o = blank(.42)
    put(o, 0, .55 * sweep(.17, "fend", 420, 1900, .45, .72))
    put(o, .13, 1.5 * thump(150))
    put(o, .13, .5 * noise(.06, "fend2", 700, .7) * np.exp(-secs(int(.06 * RATE)) / .015))
    return o


def lampada_spenta():
    """Il cono di ferro scende sulla fiamma: un tocco di metallo, la fiamma che soffoca, e il fumo."""
    o = blank(1.1)
    put(o, .03, .8 * modes(.6, ((1240, .7, .10), (2030, .5, .07), (3170, .35, .045), (620, .5, .06))))
    put(o, .03, .6 * thump(170))
    t = secs(int(.9 * RATE))
    put(o, .05, .55 * noise(.9, "soff", 520, .7) * np.exp(-t / .13) * smooth(t / .012))
    u = secs(int(.8 * RATE))
    put(o, .18, .16 * noise(.8, "fumo", 2600, .5) * smooth(u / .15) * np.exp(-u / .2))
    return o


def lampada_accesa():
    """Il cono si alza, e la fiamma riprende con un tonfo d'aria."""
    o = blank(1.2)
    put(o, 0, .45 * modes(.4, ((1390, .7, .08), (2280, .5, .05), (3400, .3, .03))))
    t = secs(int(1. * RATE))
    put(o, .10, .8 * noise(1., "fiam", 260, .7) * smooth(t / .09) * np.exp(-t / .22))
    put(o, .12, .28 * noise(1., "fiam2", 900, .7) * smooth(t / .12) * np.exp(-t / .28) * (1 + .6 * drift(len(t), 14, rng_of("trem"))))
    return o


def finished(x, db):
    """Si spegne in silenzio, e i 50 ms più forti stanno a `db`, mai oltre -7 di picco."""
    n = len(x)
    x = ring(x, lambda f: high(70)(f) * low(8000)(f)) * (1 - smooth((secs(n) - n / RATE + .05) / .05))
    k = int(.05 * RATE)
    gain = 10 ** (db / 20) / np.sqrt(np.convolve(x * x, np.ones(k) / k, "same").max())
    return x * min(gain, 10 ** (-7 / 20) / np.abs(x).max())


def main(folder=OUT):
    for make, db in ((colpo_cieco, -16.5), (lampada_spenta, -16.5), (lampada_accesa, -17.5)):
        pcm = np.clip(np.round(finished(make(), db) * 32767), -32768, 32767).astype("<i2")
        with wave.open(os.path.join(folder, make.__name__ + ".wav"), "wb") as out:
            out.setnchannels(1)
            out.setsampwidth(2)
            out.setframerate(RATE)
            out.writeframes(pcm.tobytes())


if __name__ == "__main__":
    main(*sys.argv[1:])
