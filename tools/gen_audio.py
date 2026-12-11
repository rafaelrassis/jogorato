"""Gera sons placeholder (mordida 'nhac', dente batendo, ambiente). Rodar: python3 tools/gen_audio.py"""
import numpy as np, wave, os
SR = 44100
OUT = os.path.join(os.path.dirname(__file__), "..", "audio")

def save(name, x):
    x = x / (np.max(np.abs(x)) + 1e-9) * 0.9
    with wave.open(os.path.join(OUT, name), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype(np.int16).tobytes())

def lowpass(x, a):
    y = np.zeros_like(x); acc = 0.0
    for i, v in enumerate(x):
        acc += a * (v - acc); y[i] = acc
    return y

def env(n, att, dec):
    t = np.arange(n) / SR
    return np.minimum(t / att, 1.0) * np.exp(-t / dec)

def nhac(seed):
    rng = np.random.default_rng(seed)
    n = int(SR * 0.28); t = np.arange(n) / SR
    # "nh": dente entrando no requeijão (ruído abafado, cremoso)
    squish = lowpass(rng.normal(size=n), 0.08 + 0.03 * rng.random()) * env(n, 0.004, 0.06)
    # bolhinhas úmidas
    wet = np.zeros(n)
    for _ in range(4):
        s = rng.integers(int(0.01*SR), int(0.12*SR)); f = rng.uniform(600, 1400); L = int(0.03*SR)
        tt = np.arange(L) / SR
        wet[s:s+L] += np.sin(2*np.pi*(f + 4000*tt)*tt) * np.exp(-tt/0.008) * 0.25
    # "ac": mandíbula fechando, tum grave com queda de pitch
    f0 = rng.uniform(110, 150)
    thump = np.sin(2*np.pi*np.cumsum(f0*np.exp(-t*12))/SR) * env(n, 0.002, 0.05)
    d = int(0.03*SR); thump = np.concatenate([np.zeros(d), thump[:-d]])
    return squish * 1.0 + wet + thump * 0.9

def clack():
    rng = np.random.default_rng(9); n = int(SR*0.12); t = np.arange(n)/SR
    x = np.sin(2*np.pi*2300*t) * np.exp(-t/0.006) + np.sin(2*np.pi*3400*t) * np.exp(-t/0.004)*0.5
    x += rng.normal(size=n) * np.exp(-t/0.003) * 0.4
    d = int(0.05*SR); x2 = np.concatenate([np.zeros(d), x[:-d]]) * 0.6  # tec-tec
    return x + x2

def ambient():
    n = SR * 8; t = np.arange(n) / SR
    x = sum(np.sin(2*np.pi*f*t + p) * a for f, p, a in [(110,0,1),(164.81,1,.6),(220.5,2,.4),(329.6,3,.2)])
    x *= 0.6 + 0.4*np.sin(2*np.pi*t/8)  # respira e fecha o loop em 8 s
    return x

def glup():
    n = int(SR * 0.32); t = np.arange(n) / SR
    # bolha descendo a garganta: senoide caindo de tom + bolhinha no fim
    f = 420 * np.exp(-t * 7) + 90
    x = np.sin(2 * np.pi * np.cumsum(f) / SR) * env(n, 0.01, 0.12)
    b0 = int(0.12 * SR); L = int(0.06 * SR); tt = np.arange(L) / SR
    x[b0:b0+L] += np.sin(2*np.pi*(300 + 2500*tt)*tt) * np.exp(-tt/0.02) * 0.5
    return lowpass(x, 0.25)

def upgrade():
    # arpejo brilhante subindo: dente novo!
    out = np.zeros(int(SR * 0.7))
    for i, f in enumerate([523.25, 659.25, 783.99, 1046.5]):
        n = int(SR * 0.35); t = np.arange(n) / SR
        tone = (np.sin(2*np.pi*f*t) + 0.3*np.sin(4*np.pi*f*t)) * env(n, 0.005, 0.12)
        s0 = int(i * 0.08 * SR); out[s0:s0+n] += tone
    return out

def news():
    # vinheta de telejornal: dois blips + nota longa
    out = np.zeros(int(SR * 1.2))
    for st, f, d in [(0.0, 880, 0.09), (0.12, 1174.7, 0.09), (0.26, 1318.5, 0.5)]:
        n = int(SR * d * 1.6); t = np.arange(n) / SR
        tone = (np.sin(2*np.pi*f*t) + 0.25*np.sin(2*np.pi*f*2*t) + 0.1*np.sin(2*np.pi*f*3*t)) * env(n, 0.004, d * 0.6)
        s0 = int(st * SR); out[s0:s0+n] += tone
    return out

def crunch(seed):
    # casquinha: estalinhos secos e agudos
    rng = np.random.default_rng(100 + seed); n = int(SR * 0.16); x = np.zeros(n)
    for _ in range(9):
        s0 = rng.integers(0, int(0.1 * SR)); L = int(0.006 * SR); tt = np.arange(L) / SR
        x[s0:s0+L] += rng.normal(size=L) * np.exp(-tt / 0.0015) * rng.uniform(0.4, 1.0)
    hp = x - lowpass(x, 0.3)  # tira o grave: fica crocante
    return hp

def cream(seed):
    # recheio: squish molhado e grave, com sucção
    rng = np.random.default_rng(200 + seed); n = int(SR * 0.3); t = np.arange(n) / SR
    x = lowpass(rng.normal(size=n), 0.03) * env(n, 0.02, 0.09)
    f = 250 + 300 * np.sin(2*np.pi*6*t)
    x += np.sin(2*np.pi*np.cumsum(f)/SR) * env(n, 0.03, 0.07) * 0.25
    return x

def step(seed):
    # passinho macio no requeijão
    rng = np.random.default_rng(300 + seed); n = int(SR * 0.07); t = np.arange(n) / SR
    return lowpass(rng.normal(size=n), 0.12) * env(n, 0.003, 0.015)

os.makedirs(OUT, exist_ok=True)
for i in range(4): save(f"nhac_{i+1}.wav", nhac(i + 1))
save("clack.wav", clack())
save("glup.wav", glup())
save("upgrade.wav", upgrade())
save("news.wav", news())
for i in range(2):
    save(f"crunch_{i+1}.wav", crunch(i))
    save(f"cream_{i+1}.wav", cream(i))
    save(f"step_{i+1}.wav", step(i))
save("ambient.wav", ambient() * 0.5)
print("ok")
