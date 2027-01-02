"""Il verso con cui la Nenia arriva: qualcuno carica una giostra nel buio, il carillon accenna il tema, lei lo riprende a bocca chiusa, e si
ferma tutto prima dell'ultima nota. Uso: python3 verso.py CARTELLA_GAME_AUDIO. Mono a 22050."""
import sys
import wave
import numpy as np
import canto as V
import canto_giostra as G
import musica as M
from musica import R

LONG, OUT_RATE = 3.1, 22050
STEP = .21


def click(rng, force):
    """Un dente della molla: legno e un filo di metallo."""
    t = np.arange(int(.09 * R)) / R
    x = sum(a * np.exp(-t / d) * np.sin(2 * np.pi * f * t) for f, a, d in ((430 * rng.uniform(.96, 1.04), 1., .014), (1130, .5, .009), (2350, .16, .005)))
    return x * np.minimum(1, t / .003) * force


def make():
    out = np.zeros(int(LONG * R))
    rng = V.rng_of("verso nenia")
    # Tre giri di chiave, ognuno un po' più in fretta.
    for turn, (start, teeth, gap) in enumerate(((.10, 4, .062), (.45, 5, .050), (.77, 5, .043))):
        for i in range(teeth):
            M.put(out, start + i * gap, click(rng, .62 + .16 * turn + .05 * i))
    at, notes = 1.08, [(0, 3, 71), (3, 1, 76), (4, 1, 75), (5, 1, 76), (6, 2.6, 79)]
    box = M.wobble(M.play(10, [(at + s * STEP, d * STEP + .2, m + 12, 92 - 3 * i) for i, (s, d, m) in enumerate(notes)], LONG), .006, .8)
    out += .30 * (box + .7 * M.hall(box, 2.)) / M.rms(box)
    # Lei sotto, un'ottava più giù del carillon e appena in ritardo, sempre più vicina.
    hum = [(at + .05 + s * STEP, d * STEP, m, .35 + .16 * i, "u" if i < 4 else "o") for i, (s, d, m) in enumerate(notes)]
    p, a, w = G.line(hum, LONG)
    voice = V.sing(p, a, w, rng, .22, .30, 1.02, .0)
    voice = np.interp(np.arange(len(out)) / R, np.arange(len(voice)) / V.R, voice)
    out += .27 * (voice + .5 * M.hall(voice, 2.)) / M.rms(voice)
    # La molla finisce di colpo.
    t = np.arange(len(out)) / R
    stop = at + 8.3 * STEP
    return out * np.minimum(1, t / .02) * (1 - V.smooth((t - stop) / .16))


def main(folder):
    x = M.filt(make(), lambda f: M.hi(150)(f) * M.lo(6000)(f))
    used = np.nonzero(np.abs(x) > 1e-3 * np.abs(x).max())[0][-1] + 400
    x = x[:used // 2 * 2]
    X = np.fft.rfft(np.concatenate([x, np.zeros(len(x))]))
    n = len(x)
    y = np.fft.irfft(X[:n // 2 + 1] * (np.fft.rfftfreq(n, 1 / OUT_RATE) < 10400), n)[:n // 2] / 2
    k = int(.05 * OUT_RATE)
    y *= min(10 ** (-16.5 / 20) / np.sqrt(np.convolve(y * y, np.ones(k) / k, "same").max()), .45 / np.abs(y).max())
    y[:60] *= np.linspace(0, 1, 60)
    y[-400:] *= np.linspace(1, 0, 400)
    with wave.open(folder + "/verso_nenia.wav", "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(OUT_RATE)
        f.writeframes(np.round(y * 32767).astype("<i2").tobytes())
    print("verso", round(len(y) / OUT_RATE, 2), "s, picco", round(float(np.abs(y).max()), 2), [round(20 * np.log10(np.sqrt(np.mean(y[i * 2205:(i + 1) * 2205] ** 2)) + 1e-6)) for i in range(len(y) // 2205)])


if __name__ == "__main__":
    main(sys.argv[1])
