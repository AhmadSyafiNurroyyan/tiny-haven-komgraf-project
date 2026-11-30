"""Membuat semua suara Tiny Haven secara prosedural (iterasi 7).

Tidak ada rekaman dari luar, jadi tidak ada masalah lisensi: setiap suara
disusun dari gelombang sinus dan noise yang disaring. Hasilnya file .wav
mono 16-bit di assets/audio/.

Jalankan dari folder proyek (perlu Python 3 dan numpy):
    python tools/generate_sounds.py

Seed acak tetap, jadi hasilnya selalu sama. Kalau nanti ingin memakai
rekaman CC0 sungguhan, cukup timpa file .wav dengan nama yang sama.

Suara yang dibuat:
    ambience_day.wav    angin lembut dan kicau burung (loop)
    ambience_night.wav  jangkrik (loop)
    rain.wav            hujan (loop)
    fire.wav            api unggun berderak (loop, diputar 3D)
    place.wav           "pop" umum (cadangan)
    rustle.wav          daun berdesir saat menaruh pohon
    plant.wav           "pop" kecil bernada tinggi untuk bunga dan jamur
    rock.wav            batu beradu saat menaruh batu
    wood.wav            ketukan kayu untuk pagar dan tenda
    ignite.wav          "wus" api menyala untuk api unggun
    ting.wav            denting kaca untuk lentera
    stone.wav           ketukan batu saat menambah titik tembok
    erase.wav           "puf" saat menghapus
    click.wav           klik saat memilih alat
"""

import os
import struct
import wave

import numpy as np

RATE = 22050
OUT_DIR = os.path.join(os.path.dirname(__file__), "..", "assets", "audio")
rng = np.random.default_rng(2026)


# --- Bahan dasar ------------------------------------------------------------

def seconds(n: float) -> int:
    return int(n * RATE)


def white(n: int) -> np.ndarray:
    return rng.uniform(-1.0, 1.0, n)


def lowpass(x: np.ndarray, cutoff: float) -> np.ndarray:
    """Filter low-pass satu kutub: y[i] = y[i-1] + a * (x[i] - y[i-1])."""
    a = 1.0 - np.exp(-2.0 * np.pi * cutoff / RATE)
    y = np.empty_like(x)
    acc = 0.0
    for i, v in enumerate(x):
        acc += a * (v - acc)
        y[i] = acc
    return y


def highpass(x: np.ndarray, cutoff: float) -> np.ndarray:
    return x - lowpass(x, cutoff)


def bandpass(x: np.ndarray, low: float, high: float) -> np.ndarray:
    return lowpass(highpass(x, low), high)


def smooth_noise(n: int, rate_hz: float) -> np.ndarray:
    """Kurva acak yang berubah pelan (0..1), untuk modulasi volume."""
    points = max(2, int(n / RATE * rate_hz) + 2)
    keys = rng.uniform(0.0, 1.0, points)
    t = np.linspace(0, points - 1, n)
    i = np.floor(t).astype(int)
    f = t - i
    f = f * f * (3 - 2 * f)  # smoothstep supaya tidak patah-patah
    i2 = np.minimum(i + 1, points - 1)
    return keys[i] * (1 - f) + keys[i2] * f


def envelope(n: int, attack: float, decay: float) -> np.ndarray:
    """Naik cepat lalu meluruh eksponensial."""
    t = np.arange(n) / RATE
    env = np.exp(-t / decay)
    a = seconds(attack)
    if a > 0:
        env[:a] *= np.linspace(0, 1, a)
    return env


def chirp(duration: float, f0: float, f1: float) -> np.ndarray:
    """Sinus yang nadanya bergeser dari f0 ke f1 (frekuensi diintegralkan jadi fase)."""
    n = seconds(duration)
    freq = np.linspace(f0, f1, n)
    phase = 2 * np.pi * np.cumsum(freq) / RATE
    return np.sin(phase)


def add_at(track: np.ndarray, sound: np.ndarray, start: int) -> None:
    """Tambahkan suara ke track; yang melewati ujung dibungkus ke awal (aman untuk loop)."""
    for k in range(0, len(sound)):
        track[(start + k) % len(track)] += sound[k]


def make_loop(x: np.ndarray, fade: float = 0.5) -> np.ndarray:
    """Sambung ujung ke awal dengan crossfade supaya loop tidak berbunyi 'klik'."""
    f = seconds(fade)
    body = x[:-f].copy()
    tail = x[-f:]
    ramp = np.linspace(0, 1, f)
    body[:f] = body[:f] * ramp + tail * (1 - ramp)
    return body


def normalize(x: np.ndarray, peak_db: float) -> np.ndarray:
    peak = np.max(np.abs(x))
    if peak == 0:
        return x
    return x / peak * (10 ** (peak_db / 20))


def write_wav(name: str, x: np.ndarray, loop: bool) -> None:
    path = os.path.join(OUT_DIR, name)
    data = (np.clip(x, -1, 1) * 32767).astype("<i2")
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(data.tobytes())
    if loop:
        _append_loop_chunk(path, len(data))
    print(f"{name:20s} {len(data) / RATE:5.2f} s{'  (loop)' if loop else ''}")


def _append_loop_chunk(path: str, frames: int) -> None:
    """Chunk 'smpl' berisi titik loop. Importer WAV Godot membacanya
    (Loop Mode: Detect From WAV), jadi suara langsung berulang."""
    loop = struct.pack("<6I", 0, 0, 0, frames - 1, 0, 0)
    body = struct.pack("<9I", 0, 0, 0, 60, 0, 0, 0, 1, 0) + loop
    chunk = b"smpl" + struct.pack("<I", len(body)) + body
    with open(path, "r+b") as f:
        f.seek(0, 2)
        f.write(chunk)
        size = f.tell() - 8
        f.seek(4)
        f.write(struct.pack("<I", size))


# --- Suasana ----------------------------------------------------------------

def ambience_day() -> np.ndarray:
    n = seconds(14.5)
    # Angin: noise rendah yang volumenya naik-turun pelan.
    wind = bandpass(white(n), 120, 700) * (0.35 + 0.65 * smooth_noise(n, 0.4))
    track = wind * 0.6
    # Burung: beberapa kicau pendek dengan nada yang meluncur.
    for _ in range(9):
        start = rng.integers(0, n)
        base = rng.uniform(2400, 3600)
        for k in range(rng.integers(2, 5)):
            d = rng.uniform(0.06, 0.12)
            tweet = chirp(d, base * rng.uniform(1.0, 1.15), base * rng.uniform(1.25, 1.5))
            tweet *= np.sin(np.linspace(0, np.pi, len(tweet)))  # naik-turun halus
            add_at(track, tweet * rng.uniform(0.12, 0.22), start + seconds(k * 0.16))
    return normalize(make_loop(track), -10)


def ambience_night() -> np.ndarray:
    n = seconds(12.5)
    track = bandpass(white(n), 80, 400) * 0.25 * (0.5 + 0.5 * smooth_noise(n, 0.3))
    # Jangkrik: getaran sinus nada tinggi, berbunyi dalam kelompok "krik-krik-krik".
    crickets = [(4300, 0.72, 0.35), (4700, 0.95, 0.22), (3900, 1.3, 0.16)]
    for freq, period, gain in crickets:
        pulse_len = seconds(0.018)
        pulse = np.sin(2 * np.pi * freq * np.arange(pulse_len) / RATE)
        pulse *= np.hanning(pulse_len)
        t = rng.uniform(0, period)
        while t < n / RATE:
            for k in range(rng.integers(2, 4)):  # 2-3 denyut per kelompok
                add_at(track, pulse * gain, seconds(t + k * 0.035))
            t += period * rng.uniform(0.9, 1.1)
    return normalize(make_loop(track), -11)


def rain() -> np.ndarray:
    n = seconds(10.5)
    # Desis hujan: noise yang disaring, sedikit bergelombang.
    hiss = bandpass(white(n), 400, 5000) * (0.75 + 0.25 * smooth_noise(n, 1.5))
    rumble = lowpass(white(n), 180) * 2.0
    track = hiss * 0.5 + rumble * 0.5
    # Tetes besar: ketukan pendek yang meluruh cepat.
    drop = bandpass(white(seconds(0.03)), 1200, 4000) * envelope(seconds(0.03), 0.001, 0.006)
    for _ in range(260):
        add_at(track, drop * rng.uniform(0.2, 0.6), rng.integers(0, n))
    return normalize(make_loop(track), -9)


def fire() -> np.ndarray:
    n = seconds(8.5)
    # Gemuruh api: noise sangat rendah (mirip brown noise).
    roar = lowpass(white(n), 90) * 6.0 * (0.6 + 0.4 * smooth_noise(n, 2.0))
    track = roar
    # Derak kayu: letupan noise singkat dengan volume acak.
    for _ in range(140):
        d = rng.uniform(0.004, 0.02)
        crack = highpass(white(seconds(d)), 1500) * envelope(seconds(d), 0.0005, d / 4)
        add_at(track, crack * rng.uniform(0.15, 1.0) ** 2, rng.integers(0, n))
    return normalize(make_loop(track, 0.3), -6)


# --- Efek -------------------------------------------------------------------

def place() -> np.ndarray:
    # "Pop" lembut: sinus yang nadanya turun cepat + sedikit noise di awal.
    tone = chirp(0.14, 520, 210) * envelope(seconds(0.14), 0.002, 0.04)
    click = lowpass(white(seconds(0.14)), 2500) * envelope(seconds(0.14), 0.0005, 0.006)
    return normalize(tone + click * 0.4, -3)


def stone() -> np.ndarray:
    # Ketukan batu: dentum rendah + noise yang cepat hilang.
    n = seconds(0.16)
    thud = chirp(0.16, 180, 110) * envelope(n, 0.001, 0.03)
    grit = bandpass(white(n), 600, 3500) * envelope(n, 0.0005, 0.015)
    return normalize(thud + grit * 0.6, -3)


def rustle() -> np.ndarray:
    # Daun berdesir: noise tinggi yang volumenya bergetar cepat, lalu reda.
    n = seconds(0.45)
    leaves = bandpass(white(n), 2000, 7000)
    flutter = 0.5 + 0.5 * smooth_noise(n, 40.0)
    env = np.sin(np.linspace(0, np.pi, n)) ** 0.7
    thump = chirp(0.45, 140, 90) * envelope(n, 0.002, 0.05)
    return normalize(leaves * flutter * env + thump * 0.5, -5)


def plant() -> np.ndarray:
    # "Pop" kecil yang lebih tinggi dan lebih singkat dari place.
    n = seconds(0.1)
    tone = chirp(0.1, 950, 600) * envelope(n, 0.001, 0.025)
    return normalize(tone, -5)


def rock() -> np.ndarray:
    # Dua batu beradu: dua ketukan berderak yang berdekatan.
    n = seconds(0.28)
    out = np.zeros(n)
    for start, gain in [(0.0, 1.0), (0.07, 0.55)]:
        k = seconds(0.12)
        hit = bandpass(white(k), 300, 2500) * envelope(k, 0.0005, 0.02)
        hit += chirp(0.12, 260, 160) * envelope(k, 0.001, 0.025) * 0.8
        s = seconds(start)
        out[s:s + k] += hit * gain
    return normalize(out, -3)


def wood() -> np.ndarray:
    # Ketukan kayu: nada tengah yang berbunyi singkat dan "hangat".
    n = seconds(0.2)
    t = np.arange(n) / RATE
    tone = (np.sin(2 * np.pi * 420 * t) + 0.5 * np.sin(2 * np.pi * 1130 * t)) * envelope(n, 0.001, 0.035)
    knock = lowpass(white(n), 3000) * envelope(n, 0.0005, 0.005)
    return normalize(tone + knock * 0.5, -4)


def ignite() -> np.ndarray:
    # Api menyala: desis yang membesar lalu mengecil, ditambah sedikit derak.
    n = seconds(0.7)
    x = white(n)
    out = np.zeros(n)
    acc = 0.0
    for i in range(n):
        cutoff = 300 + 2500 * np.sin(np.pi * i / n)
        a = 1.0 - np.exp(-2.0 * np.pi * cutoff / RATE)
        acc += a * (x[i] - acc)
        out[i] = acc
    out *= np.sin(np.linspace(0, np.pi, n)) ** 1.5
    for _ in range(8):
        d = rng.uniform(0.004, 0.012)
        crack = highpass(white(seconds(d)), 1500) * envelope(seconds(d), 0.0005, d / 4)
        add_at(out, crack * rng.uniform(0.2, 0.5), rng.integers(seconds(0.2), n - seconds(0.02)))
    return normalize(out, -5)


def ting() -> np.ndarray:
    # Denting kaca: beberapa sinus bernada tinggi yang meluruh pelan.
    n = seconds(0.6)
    t = np.arange(n) / RATE
    tone = (np.sin(2 * np.pi * 1760 * t) + 0.4 * np.sin(2 * np.pi * 2640 * t) + 0.2 * np.sin(2 * np.pi * 4400 * t))
    return normalize(tone * envelope(n, 0.001, 0.15), -9)


def erase() -> np.ndarray:
    # "Puf": noise yang filternya menutup pelan, terdengar seperti debu.
    n = seconds(0.3)
    x = white(n)
    out = np.zeros(n)
    acc = 0.0
    for i in range(n):
        cutoff = 3000 * (1 - i / n) + 200
        a = 1.0 - np.exp(-2.0 * np.pi * cutoff / RATE)
        acc += a * (x[i] - acc)
        out[i] = acc
    return normalize(out * envelope(n, 0.01, 0.08), -5)


def click() -> np.ndarray:
    n = seconds(0.05)
    tone = np.sin(2 * np.pi * 1400 * np.arange(n) / RATE) * envelope(n, 0.0005, 0.01)
    return normalize(tone, -8)


def main() -> None:
    os.makedirs(OUT_DIR, exist_ok=True)
    write_wav("ambience_day.wav", ambience_day(), True)
    write_wav("ambience_night.wav", ambience_night(), True)
    write_wav("rain.wav", rain(), True)
    write_wav("fire.wav", fire(), True)
    write_wav("place.wav", place(), False)
    write_wav("rustle.wav", rustle(), False)
    write_wav("plant.wav", plant(), False)
    write_wav("rock.wav", rock(), False)
    write_wav("wood.wav", wood(), False)
    write_wav("ignite.wav", ignite(), False)
    write_wav("ting.wav", ting(), False)
    write_wav("stone.wav", stone(), False)
    write_wav("erase.wav", erase(), False)
    write_wav("click.wav", click(), False)


if __name__ == "__main__":
    main()
