#!/usr/bin/env python3
"""
Sintetiza los efectos de sonido del juego (no usa audio de ningún juego).
Uso:  python3 tools/make_sounds.py assets/sounds
Necesita numpy.
"""
import os
import sys
import wave

import numpy as np

SR = 44100
rng = np.random.default_rng(3)


def t_axis(dur):
    return np.arange(int(SR * dur)) / SR


def env_exp(dur, decay):
    return np.exp(-t_axis(dur) / decay)


def noise(dur):
    return rng.uniform(-1, 1, int(SR * dur))


def lowpass(x, cutoff):
    a = np.exp(-2 * np.pi * cutoff / SR)
    y = np.zeros_like(x)
    acc = 0.0
    for i, v in enumerate(x):
        acc = (1 - a) * v + a * acc
        y[i] = acc
    return y


def lowpass_fast(x, cutoff, passes=2):
    # filtro de un polo vectorizado aproximado con convolución exponencial
    a = np.exp(-2 * np.pi * cutoff / SR)
    n = int(min(len(x), max(32, 6 / (1 - a))))
    k = (1 - a) * a ** np.arange(n)
    y = x
    for _ in range(passes):
        y = np.convolve(y, k)[: len(x)]
    return y


def highpass(x, cutoff):
    return x - lowpass_fast(x, cutoff, 1)


def bandpass(x, lo, hi):
    return highpass(lowpass_fast(x, hi), lo)


def tone(freq, dur, shape="sin"):
    t = t_axis(dur)
    if callable(freq):
        ph = 2 * np.pi * np.cumsum(freq(t)) / SR
    else:
        ph = 2 * np.pi * freq * t
    if shape == "saw":
        return 2 * ((ph / (2 * np.pi)) % 1.0) - 1
    if shape == "square":
        return np.sign(np.sin(ph))
    return np.sin(ph)


def pad(x, dur):
    n = int(SR * dur)
    return np.concatenate([x, np.zeros(max(0, n - len(x)))])[:n] if n > len(x) else x


def mix(*parts):
    n = max(len(p) for p in parts)
    out = np.zeros(n)
    for p in parts:
        out[: len(p)] += p
    return out


def at(x, start, total):
    out = np.zeros(int(SR * total))
    s = int(SR * start)
    e = min(len(out), s + len(x))
    out[s:e] += x[: e - s]
    return out


def save(path, x, gain=0.9):
    x = np.asarray(x, dtype=np.float64)
    peak = np.max(np.abs(x)) or 1.0
    x = np.tanh(x / peak * 1.2) / np.tanh(1.2) * gain
    data = (x * 32767).astype(np.int16)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())


# ------------------------------------------------------------------ sonidos

def pistol_shot():
    d = 0.9
    crack = noise(d) * env_exp(d, 0.012)
    body = lowpass_fast(noise(d), 1800) * env_exp(d, 0.06) * 2.5
    thump = tone(lambda t: 110 * np.exp(-t * 8) + 45, d) * env_exp(d, 0.09) * 1.2
    tail = lowpass_fast(noise(d), 600) * env_exp(d, 0.35) * 0.9
    return mix(crack, body, thump, tail)


def click(freq=3200, dur=0.05, dec=0.004):
    return bandpass(noise(dur), freq * 0.5, freq) * env_exp(dur, dec) * 3


def dry_fire():
    return mix(click(2500), at(click(1800, 0.05, 0.006) * 0.6, 0.03, 0.1))


def reload():
    tot = 1.4
    return mix(
        at(click(1500, 0.08, 0.01), 0.05, tot),            # suelta cargador
        at(lowpass_fast(noise(0.15), 900) * env_exp(0.15, 0.03), 0.12, tot),
        at(click(2200, 0.08, 0.008) * 1.2, 0.75, tot),     # mete cargador
        at(click(1200, 0.1, 0.012) * 0.8, 0.8, tot),
        at(click(2800, 0.06, 0.005), 1.15, tot),           # corredera
        at(click(1600, 0.08, 0.01), 1.2, tot),
    )


def knife_swing():
    d = 0.35
    t = t_axis(d)
    e = np.sin(np.pi * np.clip(t / 0.25, 0, 1)) ** 2
    return bandpass(noise(d), 1500, 5000) * e * 0.8


def flesh_hit():
    d = 0.25
    return mix(lowpass_fast(noise(d), 700) * env_exp(d, 0.04) * 2,
               tone(lambda t: 90 - 40 * t, d) * env_exp(d, 0.05))


def _old_zombie_moan(seed, dur=1.8, base=95.0):
    r = np.random.default_rng(seed)
    t = t_axis(dur)
    vib = 1 + 0.06 * np.sin(2 * np.pi * r.uniform(4, 7) * t) + 0.03 * lowpass_fast(r.uniform(-1, 1, len(t)), 8, 1) * 20
    glide = base * (1 + r.uniform(-0.25, 0.35) * np.sin(np.pi * t / dur))
    src = tone(lambda tt: glide[: len(tt)] * vib[: len(tt)], dur, "saw")
    src = src + 0.35 * noise(dur)
    # formantes aproximados (vocal "o"-"a") con filtros paso banda
    f1 = bandpass(src, 350, 750)
    f2 = bandpass(src, 900, 1400) * 0.5
    voice = f1 + f2
    env = np.clip(t / 0.15, 0, 1) * np.clip((dur - t) / 0.5, 0, 1)
    rasp = bandpass(noise(dur), 2000, 4500) * 0.12 * env
    return (voice * env + rasp)


def _old_zombie_attack(seed):
    r = np.random.default_rng(seed)
    d = 0.8
    t = t_axis(d)
    src = tone(lambda tt: 180 + 120 * np.sin(np.pi * tt / d) + r.uniform(-20, 20), d, "saw") + 0.6 * noise(d)
    v = bandpass(src, 500, 1800) + bandpass(src, 2000, 3500) * 0.4
    return v * np.clip(t / 0.03, 0, 1) * np.exp(-t / 0.35)


def board_break():
    d = 0.6
    snap = bandpass(noise(d), 800, 4000) * env_exp(d, 0.02) * 2
    wood = sum(tone(f, d) * env_exp(d, 0.07) * a for f, a in ((220, 1), (370, 0.6), (510, 0.4)))
    debris = mix(*(at(click(r_f, 0.05, 0.008) * 0.5, r_t, d)
                   for r_f, r_t in ((1800, 0.12), (1300, 0.2), (2100, 0.28), (900, 0.35))))
    return mix(snap, wood, debris)


def board_place():
    d = 0.4
    knock = lambda st: at(mix(tone(160, 0.15) * env_exp(0.15, 0.03) * 1.5,
                             lowpass_fast(noise(0.15), 1200) * env_exp(0.15, 0.015) * 2), st, d)
    return mix(knock(0.0), knock(0.12) * 0.7, knock(0.22) * 0.6)


def purchase():
    d = 0.9
    bell = sum(tone(f, d) * env_exp(d, 0.25) * a for f, a in ((1318, 0.6), (1975, 0.4), (2637, 0.25)))
    drawer = at(lowpass_fast(noise(0.25), 1200) * env_exp(0.25, 0.08), 0.0, d)
    coins = mix(*(at(click(4000 + i * 300, 0.04, 0.006) * 0.4, 0.05 + i * 0.04, d) for i in range(5)))
    return mix(at(bell, 0.12, d), drawer, coins)


def deny():
    d = 0.4
    return tone(110, d, "square") * env_exp(d, 0.12) * 0.4 + tone(104, d, "square") * env_exp(d, 0.12) * 0.4


def door_open():
    d = 2.2
    t = t_axis(d)
    creak_f = 300 + 180 * np.sin(2 * np.pi * 0.7 * t) + 60 * np.sin(2 * np.pi * 9 * t)
    creak = bandpass(tone(lambda tt: creak_f[: len(tt)], d, "saw"), 400, 2500) * np.clip(t / 0.2, 0, 1) * np.clip((1.6 - t) / 0.3, 0, 1)
    slam = at(mix(lowpass_fast(noise(0.6), 400) * env_exp(0.6, 0.12) * 3,
                  tone(55, 0.6) * env_exp(0.6, 0.15) * 2), 1.55, d)
    return mix(creak * 0.6, slam)


def jingle_notes(notes, step=0.16, wave_shape="square"):
    total = step * len(notes) + 0.6
    out = np.zeros(int(SR * total))
    for i, n in enumerate(notes):
        if n is None:
            continue
        f = 440 * 2 ** ((n - 69) / 12)
        x = tone(f, 0.5, wave_shape) * 0.25 + tone(f * 2, 0.5) * 0.15 + tone(f, 0.5) * 0.4
        x *= env_exp(0.5, 0.18)
        out += at(x, i * step, total)
    return out


def perk_jingle():
    # melodía propia, alegre y un poco siniestra (estilo máquina de feria)
    notes = [72, 76, 79, 76, 77, 74, 71, 74, 72, None, 67, 72, 76, 79, 84]
    mel = jingle_notes(notes, 0.15)
    bass = jingle_notes([48, None, 55, None, 50, None, 55, None, 48, None, 43, None, 48, None, 48], 0.15, "sin")
    return mix(mel, bass * 0.7)


def perk_drink():
    d = 2.4
    cap = at(click(3000, 0.06, 0.01), 0.1, d)
    gulps = mix(*(at(lowpass_fast(noise(0.18), 500) * np.sin(np.pi * t_axis(0.18) / 0.18) * 2
                     + tone(140 - i * 8, 0.18) * np.sin(np.pi * t_axis(0.18) / 0.18), 0.6 + i * 0.33, d) for i in range(4)))
    bottle = at(tone(880, 0.3) * env_exp(0.3, 0.05) * 0.4 + tone(1320, 0.3) * env_exp(0.3, 0.04) * 0.2, 2.0, d)
    return mix(cap, gulps, bottle)


def round_start():
    d = 5.0
    t = t_axis(d)
    env = np.clip(t / 1.2, 0, 1) * np.clip((d - t) / 2.0, 0, 1)
    chord = sum(tone(f * (1 + 0.003 * k), d, "saw") for k, f in enumerate((55, 65.4, 82.4, 110)))
    low = lowpass_fast(chord, 500) * env
    bell = sum(tone(f, d) * env_exp(d, 1.2) * a for f, a in ((220, 0.5), (329.6, 0.3), (440, 0.2)))
    return mix(low * 0.8, bell * 0.6)


def round_end():
    d = 4.0
    notes = [(0.0, 659.3), (0.35, 587.3), (0.7, 523.3), (1.2, 392.0)]
    out = np.zeros(int(SR * d))
    for st, f in notes:
        x = (tone(f, 2.5) * 0.5 + tone(f * 2.01, 2.5) * 0.2 + tone(f * 3.0, 2.5) * 0.1) * env_exp(2.5, 0.6)
        out += at(x, st, d)
    return out


def hurt():
    d = 0.35
    return mix(lowpass_fast(noise(d), 300) * env_exp(d, 0.06) * 3, tone(70, d) * env_exp(d, 0.08) * 1.5)


def heartbeat():
    d = 0.9
    beat = lambda st, a: at(tone(lambda t: 60 - 20 * t, 0.15) * env_exp(0.15, 0.04) * a, st, d)
    return mix(beat(0.0, 1.0), beat(0.22, 0.7))


def wind_loop():
    d = 8.0
    x = lowpass_fast(noise(d), 350) * 4
    t = t_axis(d)
    swell = 0.6 + 0.4 * np.sin(2 * np.pi * t / d) * np.sin(2 * np.pi * 3 * t / d)
    howl = bandpass(noise(d), 500, 900) * (0.5 + 0.5 * np.sin(2 * np.pi * 2 * t / d)) * 0.6
    y = (x + howl) * swell
    fade = int(SR * 0.5)
    y[:fade] = y[:fade] * np.linspace(0, 1, fade) + y[-fade:] * np.linspace(1, 0, fade)
    return y[: len(y) - fade]


def machine_hum():
    d = 4.0
    t = t_axis(d)
    return (tone(60, d) * 0.5 + tone(120, d) * 0.3 + tone(180, d, "saw") * 0.05) * (1 + 0.05 * np.sin(2 * np.pi * 0.5 * t))


def low_ammo_ping():
    d = 0.3
    return tone(1400, d) * env_exp(d, 0.05) * 0.5


def powerup_spawn():
    d = 1.2
    out = np.zeros(int(SR * d))
    for i, f in enumerate((1568, 2093, 2637, 3136, 2637, 3136)):
        out += at(tone(f, 0.4) * env_exp(0.4, 0.08) * 0.5, i * 0.08, d)
    return out


def powerup_grab():
    d = 1.6
    out = np.zeros(int(SR * d))
    for i, n in enumerate((60, 64, 67, 72, 76, 79, 84)):
        f = 440 * 2 ** ((n - 69) / 12)
        out += at((tone(f, 0.6, "square") * 0.2 + tone(f, 0.6) * 0.5) * env_exp(0.6, 0.15), i * 0.07, d)
    voice = bandpass(tone(lambda t: 90 + 10 * np.sin(t * 5), 1.0, "saw") + 0.3 * noise(1.0), 200, 900) * env_exp(1.0, 0.4)
    return mix(out, at(voice * 0.6, 0.45, d))


def zurraspa_shot():
    d = 0.9
    t = t_axis(d)
    # "bloop" húmedo + zumbido eléctrico de tele vieja
    blop = tone(lambda tt: 420 * np.exp(-tt * 9) + 70, d) * env_exp(d, 0.12) * 1.2
    wet = bandpass(noise(d), 300, 1500) * env_exp(d, 0.08) * 1.5
    zap = tone(lambda tt: 1800 - 1400 * np.clip(tt / 0.3, 0, 1), d, "saw") * env_exp(d, 0.1) * 0.25
    hum = tone(15734, d) * env_exp(d, 0.15) * 0.05 + tone(60, d, "square") * env_exp(d, 0.2) * 0.15
    return mix(blop, wet, zap, hum)


def splat():
    d = 0.8
    body = lowpass_fast(noise(d), 900) * env_exp(d, 0.09) * 3
    drops = mix(*(at(bandpass(noise(0.08), 600, 2500) * env_exp(0.08, 0.02), 0.08 + i * 0.07 + rng.uniform(0, 0.04), d) for i in range(6)))
    thud = tone(lambda tt: 110 - 60 * tt, d) * env_exp(d, 0.07)
    return mix(body, drops, thud)


def part_pickup():
    d = 1.0
    out = np.zeros(int(SR * d))
    for i, f in enumerate((784, 988, 1175, 1568)):
        out += at(tone(f, 0.5) * env_exp(0.5, 0.15) * 0.5, i * 0.08, d)
    return out


def zurraspa_spray():
    # chorro corto y húmedo (el arma es automática: tiene que sonar bien repetido)
    d = 0.22
    squirt = bandpass(noise(d), 250, 1800) * env_exp(d, 0.05) * 1.8
    gurgle = tone(lambda tt: 160 + 60 * np.sin(tt * 90), d) * env_exp(d, 0.06) * 0.7
    zap = tone(lambda tt: 900 - 500 * tt / d, d, "saw") * env_exp(d, 0.03) * 0.12
    return mix(squirt, gurgle, zap)


def avalanche():
    # ola de zurraspa: rugido grave que crece y se aleja
    d = 1.6
    t = t_axis(d)
    swell = np.clip(t / 0.25, 0, 1) * np.exp(-np.maximum(t - 0.25, 0) * 2.2)
    roar = lowpass_fast(noise(d), 500) * swell * 3.0
    slosh = bandpass(noise(d), 300, 1400) * swell * (0.6 + 0.4 * np.sin(t * 23)) * 1.2
    sub = tone(lambda tt: 55 + 20 * np.exp(-tt * 3), d) * swell * 0.8
    return mix(roar, slosh, sub)


def nuclear():
    # Defecación Nuclear: pedorreta gigante + explosión
    d = 3.2
    t = t_axis(d)
    brr = tone(lambda tt: 70 + 25 * np.sin(tt * 31) - 15 * tt, 1.2, "saw")
    brr = lowpass_fast(brr, 700) * env_exp(1.2, 0.6) * 1.2
    boom = lowpass_fast(noise(d), 300) * np.exp(-np.maximum(t - 0.9, 0) * 1.6) * (t > 0.9) * 4.0
    sub = tone(lambda tt: 45 * np.exp(-tt * 0.5) + 20, d) * np.exp(-np.maximum(t - 0.9, 0) * 1.2) * (t > 0.9) * 1.2
    return mix(at(brr, 0.0, d), boom, sub)


def portal():
    # zumbido que sube y "fuuum" del vórtice
    d = 1.4
    t = t_axis(d)
    sweep = tone(lambda tt: 120 + 900 * (tt / d) ** 2, d, "saw") * np.sin(np.pi * t / d) * 0.25
    swirl = bandpass(noise(d), 400, 3000) * np.sin(np.pi * t / d) * (0.6 + 0.4 * np.sin(t * 40)) * 0.9
    sub = tone(55, d) * np.sin(np.pi * t / d) * 0.6
    return mix(lowpass_fast(sweep, 3000), swirl, sub)


def bus_horn():
    # bocina de autobús: dos notas graves algo desafinadas
    d = 0.9
    t = t_axis(d)
    env = np.clip(t / 0.03, 0, 1) * np.clip((d - t) / 0.1, 0, 1)
    x = tone(311, d, "saw") * 0.5 + tone(370, d, "saw") * 0.4 + tone(155, d, "square") * 0.2
    return lowpass_fast(x, 2200) * env


def bus_engine():
    # motor diésel al ralentí (bucle de 2 s): golpes graves de los cilindros + traqueteo
    d = 2.0
    t = t_axis(d)
    fire = 0.5 + 0.5 * np.sin(2 * np.pi * 26 * t)
    rumble = lowpass_fast(noise(d), 180) * (0.6 + 0.6 * fire ** 4) * 2.5
    tone_ = tone(52, d, "saw") * 0.25 + tone(104, d) * 0.15
    rattle = bandpass(noise(d), 900, 2500) * 0.08
    return mix(rumble, lowpass_fast(tone_, 400), rattle)


def bus_doors():
    # puertas neumáticas: soplido + golpe
    d = 1.0
    t = t_axis(d)
    hiss = highpass(noise(d), 2500) * np.exp(-t * 4.0) * 0.8
    thump = lowpass_fast(noise(d), 200) * np.exp(-np.maximum(t - 0.55, 0) * 18) * (t > 0.55) * 2.0
    return mix(hiss, thump)


def bus_chime():
    # "ding-dong" de parada solicitada
    d = 1.4
    out = np.zeros(int(SR * d))
    for i, f in enumerate((988, 784)):
        out += at((tone(f, 1.0) + 0.3 * tone(f * 2, 1.0)) * env_exp(1.0, 0.35) * 0.5, i * 0.35, d)
    return out



def phone_ring():
    # teléfono antiguo: dos ráfagas de timbre (bucle de 3 s)
    d = 3.0
    t = t_axis(d)
    bell = (tone(950, d) + 0.6 * tone(1180, d)) * (0.5 + 0.5 * np.sign(np.sin(2 * np.pi * 20 * t)))
    gate = ((t % 1.0) < 0.4) * (t < 2.0)
    return bell * gate * 0.45


def splash():
    # cartón de leche reventando: chof + gotas
    d = 0.9
    t = t_axis(d)
    chof = lowpass_fast(noise(d), 1800) * np.exp(-t * 9) * 1.6
    drops = bandpass(noise(d), 1500, 4500) * np.exp(-t * 4) * (rng.uniform(0, 1, len(t)) > 0.997) * 6.0
    return mix(chof, drops)


def scream():
    # grito ronco ("¡no toques mi coche!")
    d = 1.6
    t = t_axis(d)
    f = lambda tt: 210 + 90 * np.sin(tt * 5) + 40 * np.sin(tt * 37)
    v = tone(f, d, "saw") * (0.6 + 0.4 * np.sin(t * 23))
    v = bandpass(v, 300, 2600) * np.clip(t / 0.05, 0, 1) * np.clip((d - t) / 0.3, 0, 1)
    return v * 1.4 + bandpass(noise(d), 800, 3000) * 0.1 * np.exp(-t)


def boss_roar():
    # rugido gigante de Salva
    d = 2.4
    t = t_axis(d)
    f = lambda tt: 70 + 30 * np.sin(tt * 3) + 12 * np.sin(tt * 41)
    v = tone(f, d, "saw") * (0.7 + 0.3 * np.sin(t * 17))
    v = lowpass_fast(v, 900) * np.clip(t / 0.15, 0, 1) * np.clip((d - t) / 0.6, 0, 1) * 1.4
    grit = bandpass(noise(d), 200, 1500) * 0.5 * np.clip(t / 0.15, 0, 1) * np.clip((d - t) / 0.6, 0, 1)
    return mix(v, grit)


def whistle_fall():
    # silbido de algo que cae del cielo
    d = 1.8
    t = t_axis(d)
    return tone(lambda tt: 1800 - 1100 * (tt / d), d) * np.clip(t / 0.2, 0, 1) * 0.35


def stomp():
    # pisotón / culetazo: golpe muy grave
    d = 1.2
    t = t_axis(d)
    thump = lowpass_fast(noise(d), 160) * np.exp(-t * 5) * 4.0
    sub = tone(lambda tt: 50 * np.exp(-tt * 2) + 25, d) * np.exp(-t * 3) * 1.4
    debris = bandpass(noise(d), 600, 3000) * np.exp(-t * 6) * 0.3
    return mix(thump, sub, debris)


def throw_whoosh():
    d = 0.4
    t = t_axis(d)
    return bandpass(noise(d), 500, 2500) * np.sin(np.pi * t / d) * 0.7


def victory():
    # fanfarria final
    return jingle_notes([72, 76, 79, 84, None, 79, 84, 88], step=0.2, wave_shape="square")


# ---------------------------------------------------------------- voz de zombie
# Modelo fuente-filtro: pulsos glotales irregulares (con "vocal fry" y
# subarmónicos) que pasan por resonadores de formantes, más aire y gorgoteo.
def _resonator(x, f, bw):
    from scipy.signal import lfilter
    r = np.exp(-np.pi * bw / SR)
    th = 2 * np.pi * f / SR
    return lfilter([1 - r], [1, -2 * r * np.cos(th), r * r], x)


def _glottal(f0, r, jitter=0.04, fry=0.3):
    n = len(f0)
    out = np.zeros(n)
    ph = 0.0
    i = 0
    while i < n:
        period = SR / max(f0[int(i)] * (1 + r.normal(0, jitter)), 20.0)
        if r.random() < fry:
            period *= r.uniform(1.6, 2.4)      # pulso saltado: carraspeo
        j = int(i)
        if j < n:
            w = min(int(period * 0.6), n - j)
            k = np.arange(w)
            out[j:j + w] += np.sin(np.pi * k / max(w, 1)) ** 2 * r.uniform(0.6, 1.0)
        i += period
    return np.diff(out, prepend=0.0)


def zombie_voice(seed, dur, base, formants, breath=0.25, fry=0.3, attack=0.12, release=0.4, rise=0.0):
    r = np.random.default_rng(seed)
    t = t_axis(dur)
    wob = lowpass_fast(r.uniform(-1, 1, len(t)), 6, 1) * 30
    f0 = base * (1 + rise * t / dur + 0.12 * np.sin(np.pi * t / dur) + 0.05 * wob)
    src = _glottal(f0, r, fry=fry) * 6.0
    air = noise(dur) * breath
    v = np.zeros(len(t))
    for f, bw, g in formants:
        drift = 1 + 0.06 * np.sin(2 * np.pi * r.uniform(0.3, 1.0) * t)
        v += _resonator(src + air * 0.5, f * drift.mean(), bw) * g
    gurgle = 1 + 0.5 * np.sin(2 * np.pi * r.uniform(18, 32) * t) * (lowpass_fast(r.uniform(-1, 1, len(t)), 3, 1) * 40 > 0.1)
    env = np.clip(t / attack, 0, 1) * np.clip((dur - t) / release, 0, 1)
    rasp = bandpass(noise(dur), 1800, 5000) * breath * 0.6
    x = (v * gurgle + rasp) * env
    return x / (np.max(np.abs(x)) + 1e-9)


VOWELS = {
    "o": [(450, 90, 1.0), (850, 120, 0.6), (2500, 200, 0.12)],
    "a": [(700, 110, 1.0), (1150, 130, 0.6), (2600, 220, 0.15)],
    "u": [(330, 80, 1.0), (750, 110, 0.4), (2300, 200, 0.08)],
    "e": [(520, 90, 0.9), (1700, 160, 0.5), (2600, 220, 0.15)],
}


def zombie_moan(seed, dur=1.8, base=95.0):
    v = ["o", "a", "u", "o", "a", "u"][seed % 6]
    return zombie_voice(seed, dur, base * 0.9, VOWELS[v], breath=0.3, fry=0.35, attack=0.2, release=0.6)


def zombie_attack(seed):
    v = ["a", "e", "a"][seed % 3]
    x = zombie_voice(seed, 0.75, 150, VOWELS[v], breath=0.55, fry=0.15, attack=0.03, release=0.35, rise=0.5)
    return x * np.exp(-t_axis(0.75) / 0.45)


def zombie_growl(seed):
    # gruñido grave y corto cuando te tienen cerca
    x = zombie_voice(seed, 0.9, 62, VOWELS["u"], breath=0.4, fry=0.6, attack=0.05, release=0.3)
    return x


def zombie_death(seed):
    r = np.random.default_rng(seed)
    d = 1.1
    x = zombie_voice(seed, d, 120, VOWELS["a"], breath=0.5, fry=0.5, attack=0.02, release=0.8, rise=-0.6)
    gurg = bandpass(noise(d), 150, 600) * np.exp(-t_axis(d) / 0.5) * 0.4
    return x * np.exp(-t_axis(d) / 0.6) + gurg


def zombie_scream(seed):
    x = zombie_voice(seed, 1.2, 260, VOWELS["a"], breath=0.7, fry=0.1, attack=0.05, release=0.5, rise=0.25)
    return x


# ---------------------------------------------------------------- explosiones y MOAB
def explosion(seed=0, dur=1.6, big=False):
    r = np.random.default_rng(seed)
    t = t_axis(dur)
    body = lowpass_fast(r.uniform(-1, 1, len(t)), 900 if not big else 500) * np.exp(-t / (0.35 if not big else 1.2))
    thump = np.sin(2 * np.pi * (55 - 25 * t / dur) * t) * np.exp(-t / (0.25 if not big else 0.8)) * 1.5
    crack = bandpass(noise(dur), 1500, 6000) * np.exp(-t / 0.05) * 0.6
    rumble = lowpass_fast(r.uniform(-1, 1, len(t)), 120) * 6 * np.clip(t / 0.2, 0, 1) * np.exp(-t / (0.9 if not big else 2.5))
    return body * 3 + thump + crack + rumble


def launcher_shot():
    d = 0.9
    t = t_axis(d)
    whoosh = bandpass(noise(d), 300, 3000) * np.exp(-t / 0.35)
    pop = np.sin(2 * np.pi * 90 * t) * np.exp(-t / 0.06)
    return whoosh + pop * 1.2


def radio_call():
    # radio con estática, pitidos de confirmación y un tono de "llamada aceptada" (original)
    d = 2.4
    t = t_axis(d)
    stat = bandpass(noise(d), 800, 4000) * 0.35 * (0.6 + 0.4 * np.sin(2 * np.pi * 7 * t))
    beeps = sum(at(tone(1200, 0.09) * 0.7, s, d) for s in (0.25, 0.4, 0.55))
    chirp = at(tone(lambda tt: 600 + 900 * tt, 0.35, "square") * 0.25, 1.6, d)
    return stat * np.clip((d - t) / 0.3, 0, 1) + beeps + chirp


def moab_beep():
    return tone(1000, 0.12, "square") * 0.5 * np.exp(-t_axis(0.12) / 0.08)


def moab_whistle():
    d = 2.2
    f = lambda tt: 1600 - 1100 * (tt / d)
    return tone(f, d) * np.clip(t_axis(d) / 0.3, 0, 1) * 0.5 + bandpass(noise(d), 400, 2500) * 0.2 * t_axis(d) / d


# ---------------------------------------------------------------- charanga (melodía original)
def _brass(f, d, vel=1.0):
    t = t_axis(d)
    env = np.clip(t / 0.03, 0, 1) * np.clip((d - t) / 0.05, 0, 1) * (0.85 + 0.15 * np.exp(-t / 0.1))
    vib = 1 + 0.006 * np.sin(2 * np.pi * 5.5 * t) * np.clip(t / 0.2, 0, 1)
    x = tone(lambda tt: f * (1 + 0.006 * np.sin(2 * np.pi * 5.5 * tt)), d, "saw")
    return lowpass_fast(x, min(4000, f * 5)) * env * vel


def charanga():
    bpm = 132.0
    beat = 60.0 / bpm
    bars = 24
    dur = bars * 4 * beat + 1.0
    out = np.zeros(int(SR * dur))
    m = lambda n: 440.0 * 2 ** ((n - 69) / 12)
    # acordes por compás (I IV V I en Sol mayor, y una vuelta en Mi menor)
    prog = [55, 55, 60, 62, 55, 55, 62, 55, 52, 52, 60, 62, 55, 60, 62, 55]
    # melodía original de trompeta: figuras saltarinas de charanga
    motif_a = [(67, 1), (71, 0.5), (74, 0.5), (76, 1), (74, 1), (71, 0.5), (69, 0.5), (67, 1), (0, 1), (69, 1), (71, 1)]
    motif_b = [(72, 0.5), (74, 0.5), (76, 1), (79, 1), (76, 0.5), (74, 0.5), (72, 1), (71, 1), (69, 1), (67, 1)]
    melody = (motif_a + motif_b) * 6
    tpos = 0.0
    for n, ln in melody:
        if tpos > dur - 1.5:
            break
        if n:
            out += at(_brass(m(n), ln * beat * 0.92, 0.55), tpos, dur)
            out += at(_brass(m(n - 4 if n % 2 else n - 3), ln * beat * 0.92, 0.25), tpos, dur)   # segunda voz
        tpos += ln * beat
    for b in range(bars * 4):
        root = prog[(b // 4) % len(prog)]
        tb = b * beat
        # tuba: tónica en 1 y 3, quinta en 2 y 4
        bn = root - 24 + (7 if b % 2 else 0)
        out += at(_brass(m(bn), beat * 0.6, 0.6), tb, dur)
        # bombo y platillo de charanga
        if b % 2 == 0:
            k = t_axis(0.25)
            out += at(np.sin(2 * np.pi * (70 - 30 * k / 0.25) * k) * np.exp(-k / 0.12) * 0.9, tb, dur)
        else:
            out += at(bandpass(noise(0.3), 3000, 9000) * np.exp(-t_axis(0.3) / 0.15) * 0.35, tb, dur)
        # caja en contratiempo
        out += at(bandpass(noise(0.12), 800, 5000) * np.exp(-t_axis(0.12) / 0.04) * 0.25, tb + beat * 0.5, dur)
    return out


def zombie_lolo(seed):
    # zombies cantando "lo-lo-lo-lo" (sílabas sueltas con la voz de zombie)
    r = np.random.default_rng(seed)
    d = 2.2
    out = np.zeros(int(SR * d))
    for k in range(7):
        syl = zombie_voice(seed * 10 + k, 0.24, 110 + 15 * ((k + seed) % 4), VOWELS["o"], breath=0.2, fry=0.2, attack=0.04, release=0.1)
        out += at(syl, 0.05 + k * 0.29, d)
    return out


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else "assets/sounds"
    os.makedirs(out, exist_ok=True)
    sounds = {
        "pistol_shot": pistol_shot(),
        "dry_fire": dry_fire(),
        "reload": reload(),
        "knife": knife_swing(),
        "flesh_hit": flesh_hit(),
        "board_break": board_break(),
        "board_place": board_place(),
        "purchase": purchase(),
        "deny": deny(),
        "door_open": door_open(),
        "perk_jingle": perk_jingle(),
        "perk_drink": perk_drink(),
        "round_start": round_start(),
        "round_end": round_end(),
        "hurt": hurt(),
        "heartbeat": heartbeat(),
        "wind_loop": wind_loop(),
        "machine_hum": machine_hum(),
        "low_ammo": low_ammo_ping(),
        "powerup_spawn": powerup_spawn(),
        "powerup_grab": powerup_grab(),
        "zurraspa_shot": zurraspa_shot(),
        "splat": splat(),
        "part_pickup": part_pickup(),
        "zurraspa_spray": zurraspa_spray(),
        "avalanche": avalanche(),
        "nuclear": nuclear(),
        "portal": portal(),
        "bus_horn": bus_horn(),
        "bus_engine": bus_engine(),
        "bus_doors": bus_doors(),
        "bus_chime": bus_chime(),
        "phone_ring": phone_ring(),
        "splash": splash(),
        "scream": scream(),
        "boss_roar": boss_roar(),
        "whistle_fall": whistle_fall(),
        "stomp": stomp(),
        "throw": throw_whoosh(),
        "victory": victory(),
    }
    for i in range(6):
        sounds[f"zombie_moan_{i}"] = zombie_moan(10 + i, dur=1.4 + 0.3 * (i % 3), base=80 + 12 * i)
    for i in range(3):
        sounds[f"zombie_attack_{i}"] = zombie_attack(40 + i)
    for i in range(4):
        sounds[f"zombie_growl_{i}"] = zombie_growl(60 + i)
        sounds[f"zombie_death_{i}"] = zombie_death(70 + i)
    for i in range(2):
        sounds[f"zombie_scream_{i}"] = zombie_scream(80 + i)
    sounds["explosion"] = explosion(1)
    sounds["launcher"] = launcher_shot()
    sounds["moab_blast"] = explosion(7, 5.0, True)
    sounds["radio_call"] = radio_call()
    sounds["moab_beep"] = moab_beep()
    sounds["moab_whistle"] = moab_whistle()
    sounds["charanga"] = charanga()
    for i in range(3):
        sounds[f"zombie_lolo_{i}"] = zombie_lolo(90 + i)
    gains = {"wind_loop": 0.5, "machine_hum": 0.4, "round_start": 0.8}
    only = set(sys.argv[2:])   # opcional: generar solo estos sonidos
    for name, x in sounds.items():
        if only and name not in only:
            continue
        save(os.path.join(out, name + ".wav"), x, gains.get(name, 0.9))
    print(f"{len(sounds)} sonidos en {out}")


if __name__ == "__main__":
    main()
