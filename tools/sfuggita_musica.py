"""I tre temi dei duelli con lo strumento della Sfuggita: game/audio/musica/nemesi/tema_1_sfuggita.ogg, tema_2 e tema_3.
Uso: python3 tools/sfuggita_musica.py SORGENTI [cartella]. SORGENTI: la cartella con i programmi dei tre temi (tema-1, tema-2,
tema-3); stanno nelle cartelle di lavoro, non nel progetto. Con `cartella` scrive lì, anche il solista da solo. Servono numpy e ffmpeg.

Musica, accompagnamento e ripetizione restano quelli delle altre Nemesi. Cambia solo chi canta: una gola enorme che passa da
chiusa a spalancata a ogni nota, scivola da una nota all'altra, con un'ottava sotto che raschia e gli ami che le tintinnano in
bocca."""
import importlib.util
import os
import subprocess
import sys
import wave
import numpy as np

RATE = 22050
NAME = "sfuggita"
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "game", "audio", "musica", "nemesi")


def load(path):
    spec = importlib.util.spec_from_file_location(os.path.basename(path)[:-3], path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def smooth(u):
    return .5 - .5 * np.cos(np.pi * np.clip(u, 0, 1))


def throat(pitch, env, wide, rng, roof=3000):
    """Una gola: armonici pesati da due risonanze che salgono quando la bocca si apre. `wide`: da 0, chiusa, a 1."""
    out = np.zeros(len(pitch))
    phase = 2 * np.pi * np.cumsum(pitch) / RATE
    first, second = 330 * 2 ** (1.05 * wide), 760 * 2 ** (.72 * wide)
    # Gli armonici a metà strada sono il raschio: un'ottava sotto, più deboli.
    for half in range(1, int(2 * roof / pitch.min()) + 1):
        k = half / 2
        hz = k * pitch
        rough = half % 2
        level = k ** -.55 * (.30 if rough else 1.0)
        mouth = (1.0 * np.exp(-.5 * (np.log2(hz / first) / .38) ** 2) + .62 * np.exp(-.5 * (np.log2(hz / second) / .30) ** 2)
            + .10 * np.exp(-.5 * (np.log2(hz / 2350) / .25) ** 2) + .05)
        out += level * mouth * env ** (1 + .10 * min(k, 6)) * np.sin(k * phase + .9 * half * half) / (1 + (hz / roof) ** 6)
    return out


def hooks(n, rng, force):
    """Gli ami che si toccano, appena dopo l'attacco."""
    out = np.zeros(n)
    for late in (.03, .075, .14):
        at = int((late + rng.uniform(0, .02)) * RATE)
        m = min(int(.22 * RATE), n - at)
        if m < 300:
            break
        t = np.arange(m) / RATE
        hz = rng.uniform(900, 1300)
        out[at:at + m] += force * rng.uniform(.6, 1) * smooth(t / .004) * sum(a * np.exp(-t / d) * np.sin(2 * np.pi * hz * r * t) for r, d, a in ((1, .055, 1), (1.48, .04, .5), (2.2, .02, .2)))
    return out


def sung(f, dur, rng, scoop, fall):
    """Una nota sola: arriva da sotto, si spalanca, e si richiude lasciandola."""
    n = int((dur + fall) * RATE)
    t = np.arange(n) / RATE
    wobble = np.sin(2 * np.pi * 5.1 * t + rng.uniform(0, 6)) * smooth((t - .28) / .3)
    pitch = f * 2 ** ((-scoop * np.exp(-t / .05) + 14 * wobble) / 1200)
    env = smooth(t / .032) * (1 - smooth((t - dur) / fall)) * (.80 + .20 * smooth(t / max(.6 * dur, .12)))
    wide = (.22 + .78 * smooth(t / min(.20, .6 * dur))) * (1 - .55 * smooth((t - .8 * dur) / (.2 * dur + fall)))
    return throat(pitch, env, wide, rng) + hooks(n, rng, .10)


def theme_1(m):
    def gola(phrase, power, rng):
        pitch, env, t = m.tune(phrase, -12, .15, rng, scoop=190, wander=7, dip=.30, dip_s=.045, rise=.05, fall=.20, swell=.34, vibrato=(15, 5.1, .5))
        wide = np.zeros(len(t))
        for a, dur, _ in m.starts(phrase, phrase[0][0]):
            length = dur * m.BEAT / RATE
            b = min(len(t), a + int(length * RATE) + int(.2 * RATE))
            u = np.arange(b - a) / RATE
            wide[a:b] = (.18 + .82 * smooth(u / min(.34, .6 * length))) * (1 - .5 * smooth((u - .85 * length) / .2))
        out = throat(pitch, env, wide, rng)
        for a, _, _ in m.starts(phrase, phrase[0][0]):
            ring = hooks(min(int(.45 * RATE), len(out) - a), rng, .10)
            out[a:a + len(ring)] += ring
        return power * .6 * out
    m.SOLISTI[NAME] = (gola, .30)
    m.EARLY[NAME] = .03
    m.LEAD_LEVEL[NAME] = -18.9
    m.LEAD_POWER[NAME] = [1, 1, 1, 1, 1, 1, 1, 1, 1.1, 1.15, 1.25, 1.2]
    x, stems = m.render(NAME)
    return x, m.INTRO + m.AFTER, m.CYCLE, stems["solista"]


def theme_2(m):
    m.VOCI[NAME] = dict(voice=lambda f, dur, vel, rng: vel * sung(f, dur, rng, 170, .11), octave=-1, answer=1, wet=.20, echo=.10,
        gain=1.05, reply=1.35, iron=1.15, over=.80)
    x, parts = m.render(NAME)
    return x, m.LOOP_BEGIN, m.CYCLE, parts["lead"]


def theme_3(m):
    m.LEADS[NAME] = (lambda f, dur, rng: sung(f, dur, rng, 150, .12), -1, .30, .12, 1.0)
    m.OVER_HITS[NAME] = 1.2
    m.COMEBACK[NAME] = 2.0
    m.PLACE[NAME] = 620
    hits, bed = m.render_bed()
    x, parts = m.mix(NAME, hits, bed, m.render_lead(NAME))
    return x, m.BEGIN, m.LOOP * m.BAR, parts[2]


def save(path, x):
    data = np.round(np.clip(x, -1, 1) * 32767).astype("<i2").tobytes()
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-f", "s16le", "-ar", str(RATE), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "3",
        "-fflags", "+bitexact", "-flags:a", "+bitexact", path], input=data, check=True)


if __name__ == "__main__":
    sources = sys.argv[1]
    folder = sys.argv[2] if len(sys.argv) > 2 else OUT
    os.makedirs(folder, exist_ok=True)
    wanted = os.environ.get("SOLO", "123")
    for number, script, make in ((1, "tema-1/tema_caccia.py", theme_1), (2, "tema-2/tema_2.py", theme_2), (3, "tema-3/tema3.py", theme_3)):
        if str(number) not in wanted:
            continue
        x, begin, cycle, lead = make(load(os.path.join(sources, script)))
        save(os.path.join(folder, "tema_%d_%s.ogg" % (number, NAME)), x[:begin + cycle])
        if len(sys.argv) > 2:
            np.save(os.path.join(folder, "solista-%d.npy" % number), lead[:begin + cycle])
        print("tema %d: %.3f s, si torna a %.6f s, giunta %.5f" % (number, (begin + cycle) / RATE, begin / RATE, np.abs(x[begin:begin + 2000] - x[begin + cycle:begin + cycle + 2000]).max()))
