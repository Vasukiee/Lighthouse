"""Il brano disco del Palombaro: game/audio/musica/disco/palombaro.ogg.
Uso: python3 tools/disco.py BANCO.sf2 [cartella]. Servono numpy, fluidsynth e ffmpeg. Con la cartella ci scrive anche gli strumenti
da soli, per controllarli, e non tocca il gioco.

Il brano è scritto da zero. Gli strumenti vengono da GeneralUser GS 2.0.3 di S. Christian Collins (schristiancollins.com), un
banco di suoni gratuito. La sua licenza (v2.0) permette di usarlo senza limiti per la propria musica, privata o in vendita, e non
chiede di citarlo; avverte che di alcuni campioni, presi da altri banchi gratuiti, la provenienza non è sicura. Il banco qui
non c'è: si scarica da quel sito.

Ogni strumento si suona da solo, poi passa nei suoi effetti, diventa a pochi bit e si mescola.
Un posto è un sedicesimo: 16 per battuta. Il brano sono otto parti da quattro battute. La prima è il giro approvato, e i livelli
di tutto il brano si misurano su quello: così il resto gli sta accanto senza salti."""
import os
import struct
import subprocess
import sys
import tempfile
import numpy as np

RATE = 44100
PPQ = 480
LUFS = -26.0
BPM = 114  # i brani degli altri boss, in disco_*.py, usano questi strumenti e mettono qui il loro
PART = 64
SWING = 0.14  # i sedicesimi dispari arrivano un poco tardi
TIMES = 3  # si suona tre volte e si tiene quella di mezzo: le code rientrano da sole
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "game", "audio", "musica", "disco")

# I livelli misurati sul giro approvato, e poi usati in ordine per tutto il brano.
_levels: list[float] = []
_known = None


def level(measure):
    """Un livello: misurato sul giro approvato, ripreso uguale quando si fa il brano intero."""
    if _known is not None:
        return _known.pop(0)
    _levels.append(float(measure()))
    return _levels[-1]


# --- Suonare ---

def varlen(n):
    out = [n & 127]
    while n := n >> 7:
        out.append(n & 127 | 128)
    return bytes(reversed(out))


def play(bank, bpm, steps, program, notes, drums=False, bends=(), controls=(), variation=0):
    """Suona `notes`: (posto, durata in posti, nota, forza). `bends`: (posto, semitoni). `variation`:
    il banco degli strumenti meno comuni. Rende una sola ripetizione."""
    channel = 9 if drums else 0
    tick = PPQ / 4
    events = [(0, -1, bytes((0xB0 | channel, 0, variation))), (0, 0, bytes((0xC0 | channel, program)))]
    if not drums:
        for number, value in ((101, 0), (100, 0), (6, 12), (38, 0)):  # la leva arriva a un'ottava
            events.append((0, 1, bytes((0xB0, number, value))))
    for number, value in controls:
        events.append((0, 1, bytes((0xB0 | channel, number, value))))
    for turn in range(TIMES):
        base = turn * steps
        for at, long, note, force in notes:
            on = max(0, round((base + at) * tick))
            events.append((on, 3, bytes((0x90 | channel, note, min(127, max(1, round(force)))))))
            events.append((max(on + 20, round((base + at + long) * tick)), 2, bytes((0x80 | channel, note, 0))))
        for at, semitones in bends:
            value = min(16383, max(0, round(8192 + semitones / 12 * 8192)))
            events.append((max(0, round((base + at) * tick)), 1, bytes((0xE0, value & 127, value >> 7))))
    events.sort(key=lambda e: (e[0], e[1]))
    track = b"\x00\xff\x51\x03" + round(60e6 / bpm).to_bytes(3, "big")
    now = 0
    for when, _, data in events:
        track += varlen(when - now) + data
        now = when
    track += varlen(PPQ * 4) + b"\xff\x2f\x00"
    with tempfile.TemporaryDirectory() as folder:
        midi, wav = os.path.join(folder, "a.mid"), os.path.join(folder, "a.raw")
        with open(midi, "wb") as f:
            f.write(b"MThd" + struct.pack(">IHHH", 6, 0, 1, PPQ) + b"MTrk" + struct.pack(">I", len(track)) + track)
        subprocess.run(["fluidsynth", "-ni", "-q", "-R0", "-C0", "-g", "0.5", "-r", str(RATE), "-T", "raw", "-O", "s16", "-F", wav, bank, midi],
                check=True, capture_output=True)
        sound = np.fromfile(wav, "<i2").reshape(-1, 2).mean(1) / 32768
    return middle(sound, bpm, steps)


def middle(sound, bpm, steps):
    n = length(bpm, steps)
    sound = np.pad(sound, (0, max(0, n * 2 + 1000 - len(sound))))
    out = sound[n:2 * n].copy()
    k = 400
    fade = np.linspace(0, 1, k)
    out[-k:] = out[-k:] * (1 - fade) + sound[n - k:n] * fade
    return out


def length(bpm, steps):
    return round(steps * 15 / bpm * RATE)


# --- Effetti, tutti ad anello ---

def eq(x, *bands):
    """Campane: (Hz, larghezza in ottave, dB)."""
    f = np.maximum(np.fft.rfftfreq(len(x), 1 / RATE), 1)
    gain = sum(db * np.exp(-0.5 * (np.log2(f / hz) / wide) ** 2) for hz, wide, db in bands)
    return np.fft.irfft(np.fft.rfft(x) * 10 ** (gain / 20), len(x))


def cut(x, low=None, high=None, order=2):
    f = np.maximum(np.fft.rfftfreq(len(x), 1 / RATE), 1)
    gain = np.ones(len(f))
    if low:
        gain /= np.sqrt(1 + (low / f) ** (2 * order))
    if high:
        gain /= np.sqrt(1 + (f / high) ** (2 * order))
    return np.fft.irfft(np.fft.rfft(x) * gain, len(x))


def drive(x, much):
    """Scalda: nascono le armoniche che si sentono anche da un telefono."""
    x = x / level(lambda: np.abs(x).max())
    return np.tanh(x * much + 0.12 * much * x * x) / np.tanh(much)


def small_box(x, much):
    """Il basso come lo rende una cassa piccola: dal fondo si ricavano armoniche tra 300 e 1600 Hz, e del fondo ne resta meno.
    `much`: quanto pesano le armoniche rispetto al resto."""
    above = cut(drive(cut(x, 60, 600), 6), 330, 1600)
    x = cut(x, 62)
    return x / level(lambda: np.sqrt((x ** 2).mean())) + much * above / level(lambda: np.sqrt((above ** 2).mean()))


def dry(x, hits, seconds):
    """Spegne i tamburi poco dopo il colpo."""
    gate = np.zeros(len(x))
    since = (np.arange(int(0.6 * RATE)) - 200) / RATE
    shape = np.where(since < seconds, 1, np.exp(-(since - seconds) / 0.03))
    for at, *_ in hits:
        where = (round(at * 15 / BPM * RATE) - 200 + np.arange(len(shape))) % len(x)
        gate[where] = np.maximum(gate[where], shape)
    return x * gate


def swing(notes, much):
    """I sedicesimi dispari un poco in ritardo."""
    return [(at + much if int(at + 0.1) % 2 else at, *rest) for at, *rest in notes]


def squash(x, ratio=3.0, over=0.25, fast=0.004, slow=0.09):
    """Un compressore."""
    loud = np.abs(x) / level(lambda: np.abs(x).max())
    step = 32
    peaks = np.array([loud[i:i + step].max() for i in range(0, len(x), step)])
    up, down = np.exp(-step / RATE / fast), np.exp(-step / RATE / slow)
    env, out = 0.0, np.zeros(len(peaks))
    for _ in range(2):
        for i, p in enumerate(peaks):
            k = up if p > env else down
            env = env * k + p * (1 - k)
            out[i] = env
    gain = np.where(out > over, (np.maximum(out, 1e-6) / over) ** (1 / ratio - 1), 1.0)
    return x * np.interp(np.arange(len(x)), np.arange(len(gain)) * step, gain)


def frames(x, work, size=1024):
    """Lavora a finestre: `work(spettro, quando in secondi)`."""
    hop = size // 4
    window = np.hanning(size + 1)[:-1]
    n = len(x)
    out, weight = np.zeros(n), np.zeros(n)
    for start in range(0, n, hop):
        at = (start + np.arange(size)) % n
        piece = np.fft.irfft(work(np.fft.rfft(x[at] * window), (start + size / 2) / RATE), size) * window
        np.add.at(out, at, piece)
        np.add.at(weight, at, window ** 2)
    return out / weight


def wah(x, where):
    """Il pedale: una campana stretta che si sposta. `where(secondi)` dà gli Hz."""
    f = np.maximum(np.fft.rfftfreq(1024, 1 / RATE), 1)
    return frames(x, lambda spec, t: spec * (0.12 + 2.6 * np.exp(-0.5 * (np.log2(f / where(t)) / 0.33) ** 2)))


def room(x, wet, long=0.25):
    rng = np.random.default_rng(5)
    n = int(long * 3 * RATE)
    t = np.arange(n) / RATE
    tail = rng.standard_normal(n) * np.exp(-t / long * 2.3) * np.clip(t / 0.004, 0, 1)
    tail /= np.sqrt((tail ** 2).sum())
    tail = np.pad(tail, (0, max(0, len(x) - n)))[:len(x)]
    return x + wet * cut(np.fft.irfft(np.fft.rfft(x) * np.fft.rfft(tail), len(x)), 250, 5000)


def few_bits(x, rate=24000, bits=8):
    """Il suono di una cartuccia: meno campioni, e gradini che seguono la forza del suono."""
    x = cut(x, None, rate * 0.42, 5)
    n = round(len(x) / RATE * rate)
    at = np.arange(n) * len(x) / n
    small = np.interp(at, np.arange(len(x) + 1), np.append(x, x[0]))
    block = 16
    for i in range(0, n, block):
        part = small[i:i + block]
        top = np.abs(part).max() + 1e-6
        half = 2 ** (bits - 1) / 4
        small[i:i + block] = np.round(part / top * half) / half * top
    back = np.interp(np.arange(len(x)) * n / len(x), np.arange(n + 1), np.append(small, small[0]))
    return cut(back, None, rate * 0.45, 4)


def loudness(x):
    text = subprocess.run(["ffmpeg", "-hide_banner", "-f", "f32le", "-ar", str(RATE), "-ac", "1", "-i", "-", "-af", "ebur128", "-f", "null", "-"],
            input=np.tile(x, 2).astype("<f4").tobytes(), capture_output=True).stderr.decode()
    return float(text[text.rindex("I:") + 2:].split()[0])


def at_level(x, db):
    """`db`: la forza, rispetto alla batteria."""
    return x * level(lambda: 0.1 / np.abs(x).max() * 10 ** ((-26 + db - loudness(x * 0.1 / np.abs(x).max())) / 20))


# --- Il brano ---

KICK, SNARE, CLAP, SHUT, OPEN, TAMB, HIGH_CONGA, LOW_CONGA, MUTE_CONGA = 36, 38, 39, 42, 46, 54, 63, 64, 62
EM, C = (59, 62, 67), (59, 64, 67)

# Il basso: (posto, durata, nota, forza), due battute per volta: mi minore e do.
GROOVE = [(0, 1.8, 40, 122), (2.98, 0.5, 52, 112), (4, 0.5, 40, 70), (6, 0.6, 50, 118), (7, 1.0, 52, 102), (10, 0.9, 43, 112), (11, 0.9, 44, 96), (12, 1.6, 45, 116), (15, 0.7, 47, 98)]
ANSWER = [(16, 1.8, 48, 122), (19, 0.5, 60, 112), (22, 0.6, 59, 116), (23, 0.9, 60, 100), (26, 1.0, 52, 110), (28, 0.7, 50, 110), (29, 0.7, 48, 96), (30, 1.4, 47, 114)]
CLOSE = ANSWER[:4] + [(25, 0.6, 52, 108), (26, 0.6, 55, 112), (27, 0.6, 57, 100), (28, 0.7, 59, 118), (30, 0.7, 50, 112), (31, 0.7, 51, 100)]
# Più vuoto, per quando gli altri tacciono.
SPARE = [(0, 1.8, 40, 122), (6, 0.6, 50, 116), (7, 1.0, 52, 104), (14, 0.6, 47, 104), (15, 0.7, 50, 96),
        (16, 1.8, 48, 122), (22, 0.6, 59, 114), (23, 0.9, 60, 102), (30, 1.4, 47, 112)]
# Più saltellante: le stesse note, con l'ottava che risponde.
HOPS = [(0, 0.9, 40, 122), (2, 0.5, 52, 108), (3, 0.5, 52, 88), (6, 0.6, 50, 118), (7, 0.6, 52, 102), (9, 0.5, 40, 84), (10, 0.9, 43, 114), (12, 0.6, 45, 112), (14, 0.5, 57, 116), (15, 0.5, 55, 94),
        (16, 0.9, 48, 122), (18, 0.5, 60, 108), (19, 0.5, 60, 88), (22, 0.6, 59, 116), (23, 0.6, 60, 100), (25, 0.5, 48, 84), (26, 0.9, 52, 112), (28, 0.7, 50, 110), (30, 1.4, 47, 114)]

STRUM = ((0, 60, .3), (2, 104, .9), (3, 62, .3), (5, 66, .3), (6, 110, 1.1), (8, 54, .3), (9, 62, .3), (10, 104, .9), (11, 58, .3), (13, 66, .3), (14, 112, 1.2), (15, 54, .3))
CHOPS = ((2, 104, .7), (6, 108, .7), (7, 62, .3), (10, 104, .7), (14, 110, .9))
HANDS = ((3, MUTE_CONGA, 70), (6, HIGH_CONGA, 96), (7, HIGH_CONGA, 84), (11, MUTE_CONGA, 66), (14, LOW_CONGA, 100), (15, LOW_CONGA, 78))
BUSY_HANDS = HANDS + ((1, MUTE_CONGA, 54), (4, LOW_CONGA, 74), (9, HIGH_CONGA, 78), (12, HIGH_CONGA, 86))

STAB, STAB_C = (67, 71, 74, 78), (67, 71, 74, 76)
FALL = [(28 + i * 0.5, 0.6, note + o, 112 - i * 5) for i, note in enumerate((83, 81, 79, 78, 76, 74, 72, 71)) for o in (0, -12)]
FALL += [(24, 3.9, note, 104) for note in (83, 71)]
RISE = [(56 + i, 1.05, note + o, 84 + i * 5) for i, note in enumerate((64, 66, 67, 69, 71, 72, 74, 76)) for o in (0, 12)]
HIT = [(0, 1.4, note, 118) for note in (76, 88, 83)]
ROLL = [(62, 0.8, SNARE, 84), (63, 0.8, SNARE, 104)]
BIG_ROLL = [(56 + i, 0.8, SNARE, force) for i, force in enumerate((62, 50, 74, 60, 88, 78, 104, 112)) if i != 4]


def horns(*hits):
    return [(at, long, note, force) for at, long, chord, force in hits for note in chord]


def moved(notes, by):
    return [(at + by, *rest) for at, *rest in notes]


def part(bass, strum=STRUM, hands=HANDS, brass=(), bow=(), roll=(), kick=range(16), snare=True, hats=True, tamb=True, strum_from=0):
    """Quattro battute. `kick`: su quali dei 16 battiti batte la cassa. `strum_from`: da quale battuta suona la chitarra.
    Senza `hats` i piatti vanno la metà."""
    return dict(bass=bass, brass=list(brass), bow=list(bow),
            guitar=[(bar * 16 + at + i * 0.04, long, note, force - i * 4) for bar in range(strum_from, 4) for at, force, long in strum
                for i, note in enumerate(EM if bar % 2 == 0 else C)],
            hands=[(bar * 16 + at, 0.8, which, force) for bar in range(4) for at, which, force in hands]
                + [(bar * 16 + at, 0.8, TAMB, 64 if at % 4 else 40) for bar in range(4) for at in range(0, 16, 2) if tamb],
            kick=[(b * 4, 1, KICK, 118 if b % 2 == 0 else 110) for b in kick],
            snare=[(b * 4, 1, SNARE, 112) for b in range(16) if b % 2 and snare] + list(roll),
            clap=[(b * 4, 1, CLAP, 105) for b in range(16) if b % 2],
            hat=[(bar * 16 + at, 1.6 if at % 4 == 2 else 0.5, OPEN if at % 4 == 2 else SHUT, (78, 42, 96, 56)[at % 4])
                for bar in range(4) for at in range(0, 16, 1 if hats else 2)])


APPROVED = part(GROOVE + ANSWER + moved(GROOVE + CLOSE, 32), brass=horns((38, 0.7, STAB, 110), (39.5, 1.2, STAB, 110)), bow=FALL + RISE + HIT, roll=ROLL)
SONG = [
    APPROVED,
    # Gli archi tacciono, rispondono gli ottoni.
    part(GROOVE + ANSWER + moved(GROOVE + CLOSE, 32), roll=ROLL, bow=HIT,
        brass=horns((26, 0.7, STAB_C, 104), (27.5, 1.2, STAB_C, 110), (38, 0.7, STAB, 110), (39.5, 1.2, STAB, 110), (58, 0.7, STAB_C, 106), (59.5, 2.0, STAB_C, 116))),
    # Il basso saltella.
    part(HOPS + moved(HOPS[:10] + CLOSE, 32), hands=BUSY_HANDS, roll=ROLL, bow=HIT + FALL,
        brass=horns((38, 0.7, STAB, 110), (39.5, 1.2, STAB, 110))),
    # Restano basso, batteria e mani; la chitarra torna a metà, a colpi secchi.
    part(SPARE + moved(SPARE[:5] + ANSWER, 32), strum=CHOPS, strum_from=2, hats=False, tamb=False, roll=ROLL),
    # Il vuoto: via la cassa. Poi rientra, e si risale.
    part(SPARE + moved(GROOVE + CLOSE, 32), strum=CHOPS, hands=BUSY_HANDS, kick=range(8, 16), snare=False, bow=RISE, roll=BIG_ROLL),
    # Il pieno.
    part(GROOVE + ANSWER + moved(GROOVE + CLOSE, 32), hands=BUSY_HANDS, roll=ROLL, bow=HIT + FALL + moved(HIT, 32),
        brass=horns((6, 0.7, STAB, 108), (7.5, 1.2, STAB, 112), (38, 0.7, STAB, 110), (39.5, 1.2, STAB, 110), (58, 0.7, STAB_C, 106), (59.5, 2.0, STAB_C, 116))),
    part(HOPS + moved(HOPS[:10] + CLOSE, 32), hands=BUSY_HANDS, roll=ROLL, bow=HIT,
        brass=horns((26, 0.7, STAB_C, 104), (27.5, 1.2, STAB_C, 110), (54, 0.7, STAB_C, 106), (55.5, 1.2, STAB_C, 112))),
    # Come la prima, con la rullata che riporta all'inizio.
    part(GROOVE + ANSWER + moved(GROOVE + CLOSE, 32), brass=horns((38, 0.7, STAB, 110), (39.5, 1.2, STAB, 110)), bow=HIT + FALL + RISE, roll=BIG_ROLL),
]


def render(bank, parts):
    """Gli strumenti del brano, ognuno già al suo livello."""
    steps = PART * len(parts)

    def notes(name, late=True):
        found = [note for i, one in enumerate(parts) for note in moved(one[name], i * PART)]
        return swing(found, SWING) if late else found

    def sound(program, name, late=True, **more):
        return play(bank, BPM, steps, program, notes(name, late), **more)

    drums = 0
    for name, loud in (("kick", 1.0), ("snare", 0.6), ("clap", 0.3), ("hat", 0.18)):
        x = sound(0, name, drums=True)
        if name == "kick":
            x = eq(dry(cut(squash(x, 3), 48), notes(name), 0.11), (75, 0.4, 2), (180, 0.5, -3), (2800, 0.8, 10))
        elif name == "snare":
            x = eq(dry(squash(x, 3), notes(name), 0.13), (4000, 0.9, 5))
        elif name == "hat":
            x = cut(x, 4000)
        drums = drums + x / level(lambda: np.abs(x).max()) * loud
    bass = eq(small_box(squash(sound(37, "bass"), 3.5), 0.35), (2200, 0.6, 3))
    # Il pedale si apre e si chiude a ogni battito.
    guitar = wah(drive(sound(27, "guitar"), 1.5), lambda t: 620 * 2 ** (1.75 * (0.5 - 0.5 * np.cos(2 * np.pi * t * BPM / 60 - 0.5))))
    hands = sound(0, "hands", drums=True)
    strings = room(eq(cut(sound(48, "bow", False, controls=((73, 30),)), 300), (2600, 0.9, 4)), 0.4)
    brass = room(cut(sound(61, "brass", False), 220), 0.25)
    stems = dict(batteria=(drums, 0), basso=(bass, -1.5), chitarra=(guitar, -7.0), mani=(hands, -12.0), archi=(strings, -5.0), ottoni=(brass, -9.0))
    return {name: at_level(cut(few_bits(x), 40 if name in ("batteria", "basso") else 160), db) for name, (x, db) in stems.items()}


def mixed(stems):
    total = sum(stems.values())
    return np.tanh(total / level(lambda: np.abs(total).max()) * 1.35)


def write_ogg(x, path):
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-f", "f32le", "-ar", str(RATE), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "5",
            "-fflags", "+bitexact", "-flags:a", "+bitexact", path], input=x.astype("<f4").tobytes(), check=True)


def save(x, path):
    x = x * 0.25
    x = x * 10 ** ((LUFS - loudness(x)) / 20)
    write_ogg(x, path)


def opened(song, first):
    """Mette in testa il giro approvato, proprio quel suono: a ogni giro il sintetizzatore sposta le note di un millesimo.
    Si passa dall'uno all'altro appena prima del battere, dove non si nota."""
    n, k = len(first), 300
    fade = np.linspace(0, 1, k)
    song = song.copy()
    song[:n - k] = first[:n - k]
    song[n - k:n] = first[n - k:] * (1 - fade) + song[n - k:n] * fade
    song[-k:] = song[-k:] * (1 - fade) + first[-k:] * fade
    return song


def write(bank, render, parts, name, folder=None):
    """Fa il brano e lo scrive nel gioco, oppure in `folder` con gli strumenti da soli. `render`: come `render` qui sopra."""
    global _known
    _levels.clear()
    _known = None
    first = mixed(render(bank, parts[:1]))
    _known = list(_levels)
    stems = render(bank, parts)
    song = opened(mixed(stems), first)
    path = os.path.join(OUT, name + ".ogg")
    if folder:
        os.makedirs(folder, exist_ok=True)
        np.save(os.path.join(folder, name + "-strumenti.npy"), stems)
        path = os.path.join(folder, name + ".ogg")
        save(first, os.path.join(folder, name + "-giro.ogg"))
    save(song, path)
    beats = PART // 4 * len(parts)
    print("%s: %d battiti da %.6f s, %.3f s in tutto" % (name, beats, 60 / BPM, len(song) / RATE))


if __name__ == "__main__":
    write(sys.argv[1], render, SONG, "palombaro", *sys.argv[2:])
