"""Compose et synthétise la musique de Nova Bastion (numpy/scipy), puis les voix des unités (espeak-ng).
Usage : python compose.py OUT_DIR   -> music_home.ogg, music_battle.ogg, v_*.ogg"""
import os, sys, subprocess, tempfile
import numpy as np
from scipy import signal
from scipy.io import wavfile

SR = 44100
OUT = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else '.')
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(3)


def midi(n):
    return 440.0 * 2 ** ((n - 69) / 12)


NOTE = {'C': 0, 'C#': 1, 'Db': 1, 'D': 2, 'D#': 3, 'Eb': 3, 'E': 4, 'F': 5, 'F#': 6, 'Gb': 6, 'G': 7, 'G#': 8,
        'Ab': 8, 'A': 9, 'A#': 10, 'Bb': 10, 'B': 11}


def n(name):
    """'D4' -> numéro MIDI"""
    i = 2 if len(name) > 2 and name[1] in '#b' else 1
    return NOTE[name[:i]] + 12 * (int(name[i:]) + 1)


# ------------------------------------------------------------------ instruments
def env_adsr(L, a, d, s, r, sr=SR):
    t = np.arange(L) / sr
    e = np.ones(L) * s
    ai, di, ri = int(a * sr), int(d * sr), int(r * sr)
    e[:ai] = np.linspace(0, 1, max(ai, 1))[:ai]
    e[ai:ai + di] = np.linspace(1, s, max(di, 1))[:len(e[ai:ai + di])]
    if ri > 0:
        e[-ri:] *= np.linspace(1, 0, ri)
    return e


def osc(kind, f, L, detune=0.0, phase=0.0):
    t = np.arange(L) / SR
    ph = (f * (1 + detune) * t + phase) % 1.0
    if kind == 'sin':
        return np.sin(2 * np.pi * ph)
    if kind == 'saw':
        return 2 * ph - 1
    if kind == 'sq':
        return np.where(ph < 0.5, 1.0, -1.0)
    if kind == 'tri':
        return 4 * np.abs(ph - 0.5) - 1
    raise ValueError(kind)


def lowpass(x, fc, order=2):
    b, a = signal.butter(order, min(fc / (SR / 2), 0.99))
    return signal.lfilter(b, a, x)


def pad(f, dur):
    L = int(dur * SR)
    x = sum(osc('saw', f, L, d, rng.random()) for d in (-0.006, 0, 0.007)) / 3
    x += 0.5 * osc('saw', f / 2, L, 0.003)
    x = lowpass(x, 900, 2)
    return x * env_adsr(L, 0.6, 0.5, 0.8, 0.8)


def pluck(f, dur, bright=3000):
    L = int(dur * SR)
    x = osc('saw', f, L) * 0.6 + osc('sq', f * 2, L) * 0.15
    t = np.arange(L) / SR
    x = lowpass(x * np.exp(-t * 7), bright)
    return x * env_adsr(L, 0.003, 0.05, 1, 0.05)


def bass(f, dur, cutoff=400):
    L = int(dur * SR)
    x = osc('saw', f, L) * 0.7 + osc('sin', f / 2, L) * 0.5
    t = np.arange(L) / SR
    x = lowpass(x, cutoff * (1 + 2 * np.exp(-t * 12)).mean())
    return x * env_adsr(L, 0.005, 0.1, 0.7, 0.04)


def lead(f, dur, kind='tri'):
    L = int(dur * SR)
    t = np.arange(L) / SR
    vib = 1 + 0.006 * np.sin(2 * np.pi * 5.5 * t) * np.clip(t * 3, 0, 1)
    ph = np.cumsum(f * vib / SR)
    x = (4 * np.abs(ph % 1 - 0.5) - 1) if kind == 'tri' else (2 * (ph % 1) - 1)
    x = lowpass(x, 2600 if kind == 'tri' else 1800)
    return x * env_adsr(L, 0.02, 0.15, 0.75, 0.12)


def brass(f, dur):
    L = int(dur * SR)
    t = np.arange(L) / SR
    x = sum(osc('saw', f, L, d) for d in (-0.004, 0.004)) / 2
    fc = 600 + 2200 * np.exp(-t * 6)
    out = np.zeros(L)
    # filtre variable par blocs
    blk = 512
    for i in range(0, L, blk):
        out[i:i + blk] = lowpass(x[i:i + blk], fc[i])
    return out * env_adsr(L, 0.02, 0.2, 0.6, 0.08)


def kick(L=0.35):
    N = int(L * SR)
    t = np.arange(N) / SR
    f = 50 + 120 * np.exp(-t * 30)
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 9)


def snare(L=0.25):
    N = int(L * SR)
    t = np.arange(N) / SR
    nz = signal.lfilter(*signal.butter(2, [1200 / (SR / 2), 8000 / (SR / 2)], 'band'), rng.standard_normal(N))
    return (nz * 0.8 + 0.4 * np.sin(2 * np.pi * 190 * t)) * np.exp(-t * 18)


def hat(L=0.06, open_=False):
    N = int((0.25 if open_ else L) * SR)
    t = np.arange(N) / SR
    nz = signal.lfilter(*signal.butter(2, 7000 / (SR / 2), 'high'), rng.standard_normal(N))
    return nz * np.exp(-t * (12 if open_ else 60)) * 0.5


def reverb(x, sec=2.2, mix=0.25):
    N = int(sec * SR)
    t = np.arange(N) / SR
    ir = rng.standard_normal(N) * np.exp(-t * 3.0 / sec)
    ir = lowpass(ir, 5000)
    ir /= np.sqrt(np.sum(ir ** 2))
    wet = signal.fftconvolve(x, ir)[:len(x)]
    return x * (1 - mix) + wet * mix


class Track:
    def __init__(self, bpm, bars, beats=4):
        self.bpm = bpm
        self.beat = 60 / bpm
        self.L = int(bars * beats * self.beat * SR)
        self.bus = {}

    def add(self, bus, x, at_beat, gain=1.0, pan=0.0):
        a = self.bus.setdefault(bus, np.zeros((self.L + SR * 3, 2)))
        i = int(at_beat * self.beat * SR)
        x = x[: max(0, a.shape[0] - i)]
        lg, rg = np.cos((pan + 1) * np.pi / 4), np.sin((pan + 1) * np.pi / 4)
        a[i:i + len(x), 0] += x * gain * lg * 1.414
        a[i:i + len(x), 1] += x * gain * rg * 1.414

    def mix(self, rev):
        out = np.zeros((self.L + SR * 3, 2))
        for k, a in self.bus.items():
            if rev.get(k):
                a = np.stack([reverb(a[:, 0], *rev[k]), reverb(a[:, 1], *rev[k])], 1)
            out += a
        # boucle sans couture : la queue de réverbération revient au début
        tail = out[self.L:]
        out = out[:self.L].copy()
        out[:len(tail)] += tail
        out = np.tanh(out * 1.2) / np.tanh(1.2)
        return out / max(1e-6, np.max(np.abs(out))) * 0.89


def write_ogg(name, x, q=5):
    with tempfile.NamedTemporaryFile(suffix='.wav', delete=False) as f:
        wavfile.write(f.name, SR, (x * 32767).astype(np.int16))
        subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', f.name, '-c:a', 'libvorbis', '-q:a', str(q),
                        os.path.join(OUT, name)], check=True)
        os.unlink(f.name)
    print('écrit', name, round(len(x) / SR, 1), 's')


# ------------------------------------------------------------------ thème de la colonie (Ré mineur, 92 BPM)
def home_theme():
    T = Track(92, 32)
    prog = [('D3', ['D4', 'F4', 'A4', 'C5']), ('Bb2', ['D4', 'F4', 'Bb4', 'C5']),
            ('F2', ['C4', 'F4', 'A4', 'E5']), ('C3', ['C4', 'E4', 'G4', 'D5'])]
    mel_a = [('A4', 0, 1.5), ('C5', 1.5, .5), ('D5', 2, 2), ('F5', 4, 1), ('E5', 5, 1), ('D5', 6, 1), ('C5', 7, 1),
             ('D5', 8, 3), ('A4', 11, 1), ('Bb4', 12, 1.5), ('A4', 13.5, .5), ('G4', 14, 2)]
    mel_b = [('F5', 0, 1.5), ('E5', 1.5, .5), ('D5', 2, 1), ('E5', 3, 1), ('F5', 4, 2), ('G5', 6, 1), ('A5', 7, 1),
             ('G5', 8, 2), ('F5', 10, 1), ('E5', 11, 1), ('C5', 12, 2), ('D5', 14, 2)]
    for bar in range(32):
        root, ch = prog[bar % 4]
        b0 = bar * 4
        sec = bar // 8          # 0 intro, 1 A, 2 B, 3 A'
        for k, note in enumerate(ch):
            T.add('pad', pad(midi(n(note)), 4 * T.beat + 0.3), b0, 0.10, pan=(k - 1.5) * 0.35)
        if sec >= 1:
            for i in range(4):
                T.add('bass', bass(midi(n(root)), T.beat * 0.9), b0 + i, 0.32)
        # arpège
        arp = ch + ch[::-1][1:3]
        for i in range(8 if sec >= 1 else 4):
            note = arp[i % len(arp)]
            T.add('arp', pluck(midi(n(note) + 12), T.beat * 0.45, 2500 + 500 * sec), b0 + i * (0.5 if sec >= 1 else 1), 0.12,
                  pan=0.4 if i % 2 else -0.4)
        # percussions légères
        if sec >= 1:
            for i in range(4):
                if i in (0, 2):
                    T.add('drums', kick(), b0 + i, 0.45)
                if i in (1, 3) and sec >= 2:
                    T.add('drums', snare(), b0 + i, 0.18)
                for h in (0, 0.5):
                    T.add('drums', hat(), b0 + i + h, 0.10 if h else 0.06, pan=0.3)
        # mélodie (sections A, B, A')
        if sec in (1, 2, 3) and bar % 4 == 0:
            mel = mel_b if sec == 2 else mel_a
            for note, st, du in mel:
                T.add('lead', lead(midi(n(note)), du * T.beat), b0 + st, 0.16 if sec != 3 else 0.2, pan=0.1)
                if sec == 3:
                    T.add('lead', lead(midi(n(note) - 12), du * T.beat, 'saw'), b0 + st, 0.05, pan=-0.2)
    return T.mix({'pad': (3.0, 0.35), 'arp': (2.2, 0.35), 'lead': (2.5, 0.3), 'drums': (1.2, 0.12), 'bass': None})


# ------------------------------------------------------------------ thème de combat (La mineur, 138 BPM)
def battle_theme():
    T = Track(138, 32)
    prog = [('A2', ['A3', 'C4', 'E4']), ('F2', ['F3', 'A3', 'C4']), ('G2', ['G3', 'B3', 'D4']), ('E2', ['E3', 'G#3', 'B3'])]
    riff = [0, 0, 12, 0, 0, 10, 0, 7]
    mel = [('E5', 0, 1), ('D5', 1, .5), ('C5', 1.5, .5), ('B4', 2, 1), ('C5', 3, 1), ('A4', 4, 2), ('E5', 6, 1), ('G5', 7, 1),
           ('F5', 8, 1.5), ('E5', 9.5, .5), ('D5', 10, 1), ('C5', 11, 1), ('B4', 12, 1), ('C5', 13, .5), ('D5', 13.5, .5), ('E5', 14, 2)]
    for bar in range(32):
        root, ch = prog[bar % 4]
        b0 = bar * 4
        sec = bar // 8
        for i in range(8):
            T.add('bass', bass(midi(n(root) + (riff[i] if sec >= 1 else 0)), T.beat * 0.45, 700), b0 + i * 0.5, 0.3)
        if sec >= 1:
            for k, note in enumerate(ch):
                for st in (0, 1.5, 3):
                    T.add('brass', brass(midi(n(note) + 12), T.beat * (0.9 if st < 3 else 0.7)), b0 + st, 0.07, pan=(k - 1) * 0.4)
        else:
            for k, note in enumerate(ch):
                T.add('brass', pad(midi(n(note) + 12), 4 * T.beat), b0, 0.09, pan=(k - 1) * 0.4)
        for i in range(4):
            T.add('drums', kick(), b0 + i, 0.6)
            if sec >= 1 and i in (1, 3):
                T.add('drums', snare(), b0 + i, 0.35)
            if sec >= 2 and i == 3:
                T.add('drums', kick(), b0 + i + 0.5, 0.4)
            for h in (0, 0.25, 0.5, 0.75):
                T.add('drums', hat(open_=(h == 0.5 and sec == 3)), b0 + i + h, 0.08 if h else 0.12, pan=-0.3)
        if sec in (2, 3) and bar % 4 == 0:
            for note, st, du in mel:
                T.add('lead', lead(midi(n(note)), du * T.beat, 'saw'), b0 + st, 0.12, pan=0.15)
                T.add('lead', lead(midi(n(note) + 7), du * T.beat, 'tri'), b0 + st, 0.05 if sec == 3 else 0, pan=-0.15)
    return T.mix({'brass': (1.6, 0.25), 'lead': (1.8, 0.25), 'drums': (0.8, 0.1), 'bass': None})


# ------------------------------------------------------------------ voix (espeak-ng + effet radio)
VOICES = {
    'v_marine': ('À vos ordres !', 'fr+m3', 55, 170),
    'v_looter': ('Au butin !', 'fr+m5', 65, 190),
    'v_sapper': ('Charge armée !', 'fr+m4', 60, 180),
    'v_titan': ('Titan, en marche.', 'fr+m1', 25, 140),
    'v_fighter': ('Chasseur en vol !', 'fr+f2', 60, 185),
    'v_cruiser': ('Croiseur, feu à volonté.', 'fr+m7', 30, 150),
    'v_hero': ('Vega, au combat !', 'fr+f3', 55, 165),
    'v_hero_power': ('Onde nova !', 'fr+f3', 70, 175),
    'v_alert': ('Alerte ! Flotte pirate en approche !', 'fr+m2', 45, 175),
    'v_victory': ('Victoire !', 'fr+m3', 50, 160),
    'v_defeat': ('Retraite !', 'fr+m3', 35, 160),
    'v_build': ('Chantier lancé.', 'fr+f2', 50, 175),
    'v_welcome': ('Bienvenue, commandant.', 'fr+f2', 45, 160),
}


def voice(name, text, v, pitch, speed):
    with tempfile.NamedTemporaryFile(suffix='.wav', delete=False) as f:
        subprocess.run(['espeak-ng', '-v', v, '-p', str(pitch), '-s', str(speed), '-a', '160', '-w', f.name, text], check=True)
        sr, x = wavfile.read(f.name)
        os.unlink(f.name)
    x = x.astype(np.float64) / 32768
    x = signal.resample_poly(x, SR, sr)
    robot = name in ('v_titan', 'v_cruiser', 'v_alert')
    if robot:
        t = np.arange(len(x)) / SR
        x = 0.6 * x + 0.4 * x * np.sin(2 * np.pi * 55 * t)
    x = signal.lfilter(*signal.butter(2, [320 / (SR / 2), 3400 / (SR / 2)], 'band'), x)
    x = np.tanh(x * 3.0) * 0.8
    click = lambda L: signal.lfilter(*signal.butter(2, 3000 / (SR / 2), 'high'), rng.standard_normal(int(L * SR))) * 0.08
    x = np.concatenate([click(0.05), np.zeros(int(0.02 * SR)), x, click(0.08) * np.linspace(1, 0, int(0.08 * SR))])
    x = reverb(x, 0.4, 0.12)
    x = x / np.max(np.abs(x)) * 0.9
    with tempfile.NamedTemporaryFile(suffix='.wav', delete=False) as f:
        wavfile.write(f.name, SR, (x * 32767).astype(np.int16))
        subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', f.name, '-ac', '1', '-c:a', 'libvorbis', '-q:a', '4',
                        os.path.join(OUT, name + '.ogg')], check=True)
        os.unlink(f.name)


if __name__ == '__main__':
    what = sys.argv[2:] or ['home', 'battle', 'voices']
    if 'voices' in what:
        for k, (txt, v, p, s) in VOICES.items():
            voice(k, txt, v, p, s)
        print('voix ok', len(VOICES))
    if 'home' in what:
        write_ogg('music_home.ogg', home_theme())
    if 'battle' in what:
        write_ogg('music_battle.ogg', battle_theme())
