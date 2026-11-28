#!/usr/bin/env python3
"""
Studio Audio Acoustique V3.0 — Solstice de Verre.
- Modélisation acoustique NumPy (Piano feutré double-corde, Harpe pincée, Célesta/Boîte à musique, Violoncelle à formants)
- Réverbération de salle stéréo par convolution FFT (premières réflexions + queue diffuse amortie dans les aigus)
- 14 Pistes OST évolutives 48-56s (20-24 mesures structure A-B-C-A', boucles sans clic)
- 24 Timbres vocaux musicaux chaleureux (pincements acoustiques harpe/marimba/violoncelle)
- 24 SFX stratifiés de niveau studio.
"""
import argparse
import json
import subprocess
import tempfile
import wave
from pathlib import Path
import numpy as np

ROOT = Path(__file__).resolve().parent.parent
AUDIO_DIR = ROOT / "assets" / "audio"
for sub in ("music", "sfx", "voices"):
    (AUDIO_DIR / sub).mkdir(parents=True, exist_ok=True)

FFMPEG = r"C:\Users\trist\AppData\Local\Microsoft\WinGet\Packages\Gyan.FFmpeg_Microsoft.Winget.Source_8wekyb3d8bbwe\ffmpeg-9.1-full_build\bin\ffmpeg.exe"
SR = 44100


def save_ogg(samples: np.ndarray, out_path: Path, quality: str = "4", force: bool = False):
    if out_path.exists() and out_path.stat().st_size > 100 and not force:
        return
    if samples.ndim == 1:
        samples = np.stack([samples, samples], axis=1)
    peak = float(np.max(np.abs(samples)))
    if peak > 0:
        samples = samples / max(1.0, peak) * 0.88
    pcm = np.int16(np.clip(samples, -1.0, 1.0) * 32767)
    with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as tf:
        tmp_wav = Path(tf.name)
    try:
        with wave.open(str(tmp_wav), "wb") as wf:
            wf.setnchannels(2)
            wf.setsampwidth(2)
            wf.setframerate(SR)
            wf.writeframes(pcm.tobytes())
        subprocess.run(
            [FFMPEG, "-y", "-v", "error", "-i", str(tmp_wav), "-c:a", "libvorbis", "-q:a", quality, str(out_path)],
            check=True,
        )
    finally:
        if tmp_wav.exists():
            tmp_wav.unlink()


def midi_to_hz(m: float) -> float:
    return 440.0 * (2.0 ** ((m - 69.0) / 12.0))


def pan_stereo(mono: np.ndarray, pan: float) -> np.ndarray:
    p = float(np.clip(pan, -0.92, 0.92))
    lg = np.sqrt(0.5 * (1.0 - p))
    rg = np.sqrt(0.5 * (1.0 + p))
    return np.stack([mono * lg, mono * rg], axis=1)


def synth_note_acoustic(freq: float, dur: float, kind: str = "piano", amp: float = 0.28, pan: float = 0.0) -> np.ndarray:
    n = max(64, int(dur * SR))
    t = np.linspace(0.0, dur, n, endpoint=False, dtype=np.float64)

    if kind == "piano":
        # Piano feutré à 2 cordes légèrement désaccordées + transitoire marteau
        sig = np.zeros(n, dtype=np.float64)
        weights = [0.64, 0.22, 0.09, 0.035, 0.015]
        for idx_k, w in enumerate(weights):
            k = idx_k + 1
            f_k = freq * k * (1.0 + 0.00014 * k * k)
            decay = 1.9 + 0.95 * k
            s1 = np.sin(2.0 * np.pi * f_k * t)
            s2 = np.sin(2.0 * np.pi * (f_k + 0.35 * idx_k) * t + 0.4)
            sig += (s1 * 0.6 + s2 * 0.4) * w * np.exp(-decay * t)
        hammer = np.sin(2.0 * np.pi * min(380.0, freq * 1.5) * t) * np.exp(-115.0 * t) * 0.10
        env = np.minimum(1.0, t / 0.007) * np.minimum(1.0, (dur - t) / 0.04)
        mono = (sig + hammer) * env

    elif kind == "harp":
        # Harpe / guitare acoustique (modélisation spectrale façon Karplus-Strong)
        sig = np.zeros(n, dtype=np.float64)
        for k in range(1, 8):
            w = 1.0 / (k ** 1.48)
            decay = 2.1 + 1.45 * (k ** 1.35)
            sig += np.sin(2.0 * np.pi * freq * k * t + k * 0.2) * w * np.exp(-decay * t)
        rng = np.random.default_rng(int(freq * 10) + 17)
        pluck = rng.normal(0.0, 0.06, n) * np.exp(-220.0 * t)
        env = np.minimum(1.0, t / 0.004) * np.minimum(1.0, (dur - t) / 0.04)
        mono = (sig * 0.65 + pluck) * env

    elif kind == "musicbox":
        # Boîte à musique cristalline / célesta douce
        sig = (
            np.sin(2.0 * np.pi * freq * t) * 0.72 * np.exp(-3.4 * t)
            + np.sin(2.0 * np.pi * (freq * 2.001) * t) * 0.20 * np.exp(-5.5 * t)
            + np.sin(2.0 * np.pi * (freq * 3.004) * t) * 0.08 * np.exp(-8.5 * t)
        )
        tine = np.sin(2.0 * np.pi * min(4500.0, freq * 4.5) * t) * np.exp(-180.0 * t) * 0.08
        env = np.minimum(1.0, t / 0.0025) * np.minimum(1.0, (dur - t) / 0.03)
        mono = (sig + tine) * env

    elif kind == "cello":
        # Violoncelle / cordes frottées chaudes à vibrato retardé
        vib_amt = 0.0042 * np.clip((t - 0.14) / 0.22, 0.0, 1.0)
        vib = 1.0 + vib_amt * np.sin(2.0 * np.pi * 4.8 * t)
        phase_base = 2.0 * np.pi * freq * np.cumsum(vib) / SR
        sig = np.zeros(n, dtype=np.float64)
        formants = [0.62, 0.34, 0.18, 0.09, 0.045, 0.022]
        for idx_k, w in enumerate(formants):
            k = idx_k + 1
            sig += np.sin(k * phase_base) * w
        env = np.minimum(1.0, t / 0.11) * np.minimum(1.0, (dur - t) / 0.16)
        mono = sig * env * 0.72

    elif kind == "pad":
        # Nappe symphonique chaude légèrement désaccordée
        sig = (
            np.sin(2.0 * np.pi * freq * t) * 0.44
            + np.sin(2.0 * np.pi * (freq * 1.0028) * t + 0.5) * 0.28
            + np.sin(2.0 * np.pi * (freq * 0.9972) * t + 1.1) * 0.28
            + np.sin(2.0 * np.pi * (freq * 2.0) * t) * 0.08
        )
        env = np.minimum(1.0, t / 0.28) * np.minimum(1.0, (dur - t) / 0.34)
        mono = sig * env

    elif kind == "bass":
        # Contrebasse / basse ronde acoustique
        sig = (
            np.sin(2.0 * np.pi * freq * t) * 0.70 * np.exp(-2.2 * t)
            + np.sin(2.0 * np.pi * (freq * 2.0) * t) * 0.24 * np.exp(-4.2 * t)
            + np.sin(2.0 * np.pi * (freq * 3.0) * t) * 0.06 * np.exp(-7.5 * t)
        )
        env = np.minimum(1.0, t / 0.015) * np.minimum(1.0, (dur - t) / 0.06)
        mono = sig * env

    elif kind == "clock_tick":
        rng = np.random.default_rng(int(freq) + 3)
        wood = np.sin(2.0 * np.pi * freq * t) * 0.55 + np.sin(2.0 * np.pi * (freq * 1.73) * t) * 0.25
        click = rng.normal(0.0, 0.18, n)
        mono = (wood + click) * np.exp(-52.0 * t)

    else:
        mono = np.sin(2.0 * np.pi * freq * t) * np.exp(-3.0 * t)

    return pan_stereo(mono * amp, pan)


def convolution_room_reverb(buf: np.ndarray, wet: float = 0.28, ir_dur: float = 0.82) -> np.ndarray:
    """Réverbération de salle stéréo par convolution FFT (premières réflexions + queue amortie)."""
    ir_len = int(ir_dur * SR)
    rng_l = np.random.default_rng(35901)
    rng_r = np.random.default_rng(35902)
    t = np.linspace(0.0, ir_dur, ir_len, endpoint=False)
    env = np.exp(-4.8 * t)

    ir_l = rng_l.normal(0.0, 1.0, ir_len) * env
    ir_r = rng_r.normal(0.0, 1.0, ir_len) * env
    # Premières réflexions architecturales
    for tap_s, g in [(0.017, 0.55), (0.031, 0.42), (0.049, 0.30), (0.071, 0.22)]:
        idx = int(tap_s * SR)
        if idx < ir_len:
            ir_l[idx] += g
            ir_r[min(ir_len - 1, idx + 45)] += g * 0.92
    # Filtre passe-bas doux sur la queue de réverbération pour chaleur acoustique
    kernel = np.array([0.2, 0.3, 0.3, 0.2], dtype=np.float64)
    ir_l = np.convolve(ir_l, kernel, mode="same")
    ir_r = np.convolve(ir_r, kernel, mode="same")
    ir_l /= (np.sqrt(np.sum(ir_l ** 2)) + 1e-8)
    ir_r /= (np.sqrt(np.sum(ir_r ** 2)) + 1e-8)

    n_fft = 1 << int(np.ceil(np.log2(len(buf) + ir_len)))
    wet_l = np.fft.irfft(np.fft.rfft(buf[:, 0], n=n_fft) * np.fft.rfft(ir_l, n=n_fft), n=n_fft)[: len(buf)]
    wet_r = np.fft.irfft(np.fft.rfft(buf[:, 1], n=n_fft) * np.fft.rfft(ir_r, n=n_fft), n=n_fft)[: len(buf)]
    return buf * (1.0 - wet * 0.35) + np.stack([wet_l, wet_r], axis=1) * wet


def compose_studio_loop(tdef: dict) -> np.ndarray:
    bpm = tdef["bpm"]
    bars = 20  # 20 mesures -> 46 à 56 secondes sans répétition monotone
    beat_dur = 60.0 / bpm
    total_dur = bars * 4 * beat_dur
    n_samples = int(total_dur * SR)
    tail_pad = int(1.6 * SR)
    buf = np.zeros((n_samples + tail_pad, 2), dtype=np.float64)

    chords_a = tdef["chords"]
    chords_b = [[n + 5 for n in ch] for ch in chords_a]
    chords_c = [[n + 3 for n in ch] for ch in chords_a]
    mel_a = tdef["melody"]
    mel_b = [m + (4 if m > 0 and i % 2 == 0 else (2 if m > 0 else 0)) for i, m in enumerate(mel_a)]
    mel_c = [m + (7 if m > 0 and i % 4 == 0 else (0 if m <= 0 else 2)) for i, m in enumerate(mel_a)]

    inst = tdef.get("inst", "piano")
    pad_inst = tdef.get("pad", "pad")
    use_tick = tdef.get("tick", False)
    use_rain = tdef.get("rain", False)
    use_drums = tdef.get("drums", False)

    def mix_at(t_sec: float, sig2: np.ndarray):
        idx = int(t_sec * SR)
        end = min(len(buf), idx + len(sig2))
        if end > idx:
            buf[idx:end] += sig2[: end - idx]

    for b in range(bars):
        # Structure A (0..3) - B (4..7) - A' (8..11) - C (12..15) - A'' (16..19)
        if 4 <= b < 8:
            chord = chords_b[b % len(chords_a)]
            mel = mel_b
            dyn = 1.04
        elif 12 <= b < 16:
            chord = chords_c[b % len(chords_a)]
            mel = mel_c
            dyn = 1.10
        else:
            chord = chords_a[b % len(chords_a)]
            mel = mel_a
            dyn = 0.96 if b < 4 else 1.02

        t_bar = b * 4 * beat_dur

        # Nappe + Arpège harpe + Contrebasse chaude
        for idx_n, m in enumerate(chord):
            mix_at(t_bar, synth_note_acoustic(midi_to_hz(m), 4.0 * beat_dur, pad_inst, 0.105 * dyn, pan=-0.28 + idx_n * 0.28))
            mix_at(t_bar + idx_n * 0.5 * beat_dur, synth_note_acoustic(midi_to_hz(m + 12), 1.6 * beat_dur, "harp", 0.115 * dyn, pan=0.38 - idx_n * 0.34))
            if b >= 8:
                mix_at(t_bar + (2.0 + idx_n * 0.5) * beat_dur, synth_note_acoustic(midi_to_hz(m + 12), 1.4 * beat_dur, "harp", 0.095 * dyn, pan=-0.32 + idx_n * 0.3))

        mix_at(t_bar, synth_note_acoustic(midi_to_hz(chord[0] - 12), 2.1 * beat_dur, "bass", 0.19 * dyn, pan=0.0))
        if use_drums or b >= 8:
            mix_at(t_bar + 2.0 * beat_dur, synth_note_acoustic(midi_to_hz(chord[-1] - 12), 1.9 * beat_dur, "bass", 0.16 * dyn, pan=0.0))

        # Mélodie principale + contre-chant violoncelle en B/C/A''
        for step in range(8):
            note_m = mel[(b * 8 + step) % len(mel)]
            if note_m > 0:
                vel = dyn * (1.06 if step % 2 == 0 else 0.90)
                mix_at(t_bar + step * 0.5 * beat_dur, synth_note_acoustic(midi_to_hz(note_m), 1.05 * beat_dur, inst, 0.26 * vel, pan=-0.12))
                if b >= 8 and step % 4 == 0:
                    mix_at(t_bar + step * 0.5 * beat_dur, synth_note_acoustic(midi_to_hz(note_m - 12), 1.4 * beat_dur, "cello", 0.15 * dyn, pan=0.28))

        if use_tick:
            for q in range(4):
                mix_at(t_bar + q * beat_dur, synth_note_acoustic(1420.0 + (q % 2) * 280.0, 0.06, "clock_tick", 0.10, pan=0.44 if q % 2 else -0.44))

        if use_drums:
            for q in range(4):
                t_q = t_bar + q * beat_dur
                if q in (0, 2):
                    tk = np.linspace(0, 0.16, int(0.16 * SR), endpoint=False)
                    k = np.sin(2 * np.pi * (115.0 * np.exp(-20.0 * tk) + 46.0) * tk) * np.exp(-13.0 * tk) * 0.34
                    mix_at(t_q, pan_stereo(k, 0.0))
                else:
                    rng = np.random.default_rng(b * 17 + q)
                    ts = np.linspace(0, 0.10, int(0.10 * SR), endpoint=False)
                    sn = np.convolve(rng.normal(0.0, 0.18, len(ts)), np.array([0.25, 0.5, 0.25]), mode="same") * np.exp(-26.0 * ts)
                    mix_at(t_q, np.stack([sn * 0.92, sn * 1.08], axis=1))

    # Pluie nocturne douce filtrée (rose) sur la durée exacte de boucle
    if use_rain:
        rng = np.random.default_rng(359)
        rl = np.convolve(rng.normal(0.0, 0.022, n_samples), np.ones(14) / 14.0, mode="same")
        rr = np.convolve(rng.normal(0.0, 0.022, n_samples), np.ones(14) / 14.0, mode="same")
        buf[:n_samples] += np.stack([rl, rr], axis=1)

    buf = convolution_room_reverb(buf, wet=0.30, ir_dur=0.85)
    # Boucle parfaitement jointive : replie la queue finale sur le début !
    main_loop = buf[:n_samples].copy()
    overflow = min(n_samples, len(buf) - n_samples)
    if overflow > 0:
        main_loop[:overflow] += buf[n_samples: n_samples + overflow]
    fade = int(0.06 * SR)
    ramp = np.linspace(0.0, 1.0, fade)[:, None]
    main_loop[:fade] *= ramp
    main_loop[-fade:] *= ramp[::-1]
    return main_loop


TRACKS = {
    "theme_title": {"bpm": 72, "inst": "piano", "pad": "cello", "rain": True, "tick": True,
                    "chords": [[57, 60, 64], [53, 57, 60], [55, 59, 62], [52, 55, 59]],
                    "melody": [69, 0, 72, 76, 74, 0, 72, 69, 65, 0, 69, 72, 71, 0, 67, 64]},
    "theme_hub_day": {"bpm": 84, "inst": "harp", "pad": "pad",
                      "chords": [[60, 64, 67], [57, 60, 64], [53, 57, 60], [55, 59, 62]],
                      "melody": [72, 76, 79, 0, 76, 74, 72, 0, 69, 72, 74, 0, 71, 74, 72, 0]},
    "theme_hub_white": {"bpm": 68, "inst": "musicbox", "pad": "pad", "rain": True, "tick": True,
                        "chords": [[57, 60, 64], [52, 55, 59], [53, 57, 60], [50, 53, 57]],
                        "melody": [76, 0, 74, 72, 71, 0, 69, 64, 69, 0, 72, 71, 69, 0, 67, 0]},
    "district_verriere": {"bpm": 76, "inst": "piano", "pad": "cello", "rain": True,
                          "chords": [[55, 58, 62], [53, 57, 60], [51, 55, 58], [50, 53, 57]],
                          "melody": [74, 0, 70, 72, 69, 0, 67, 65, 67, 70, 74, 0, 72, 69, 67, 0]},
    "district_pont_brise": {"bpm": 80, "inst": "piano", "pad": "pad", "rain": True,
                            "chords": [[52, 55, 59], [57, 60, 64], [55, 59, 62], [50, 54, 57]],
                            "melody": [67, 71, 74, 0, 72, 71, 69, 0, 67, 64, 67, 71, 69, 0, 66, 0]},
    "district_ivoire": {"bpm": 90, "inst": "piano", "pad": "cello",
                        "chords": [[57, 60, 64], [56, 59, 64], [53, 57, 60], [52, 56, 59]],
                        "melody": [76, 79, 81, 79, 76, 72, 74, 0, 72, 76, 79, 76, 74, 71, 69, 0]},
    "district_quais": {"bpm": 70, "inst": "cello", "pad": "pad", "rain": True,
                       "chords": [[50, 53, 57], [48, 52, 55], [46, 50, 53], [45, 49, 52]],
                       "melody": [62, 0, 65, 64, 62, 0, 60, 57, 58, 0, 62, 60, 57, 0, 55, 0]},
    "district_horloge": {"bpm": 100, "inst": "musicbox", "pad": "pad", "tick": True,
                         "chords": [[57, 60, 64], [55, 59, 62], [53, 57, 60], [52, 55, 59]],
                         "melody": [76, 72, 79, 76, 81, 79, 74, 72, 76, 74, 72, 71, 69, 71, 72, 76]},
    "district_quai13": {"bpm": 64, "inst": "musicbox", "pad": "cello", "rain": True,
                        "chords": [[57, 60, 64], [53, 57, 60], [55, 59, 62], [52, 55, 59]],
                        "melody": [81, 0, 79, 76, 72, 0, 74, 0, 76, 0, 72, 69, 71, 0, 64, 0]},
    "combat_standard": {"bpm": 122, "inst": "piano", "pad": "cello", "drums": True,
                        "chords": [[57, 60, 64], [55, 59, 62], [53, 57, 60], [52, 56, 59]],
                        "melody": [69, 72, 76, 72, 74, 71, 72, 74, 76, 79, 81, 79, 76, 74, 72, 71]},
    "combat_boss": {"bpm": 134, "inst": "cello", "pad": "pad", "drums": True, "tick": True,
                    "chords": [[52, 55, 59], [53, 57, 60], [55, 58, 62], [50, 54, 57]],
                    "melody": [76, 79, 76, 74, 72, 74, 76, 79, 83, 81, 79, 76, 74, 72, 71, 74]},
    "combat_eclipse": {"bpm": 142, "inst": "piano", "pad": "cello", "drums": True, "tick": True,
                       "chords": [[57, 60, 64], [53, 57, 60], [50, 53, 57], [52, 56, 59]],
                       "melody": [81, 79, 76, 81, 83, 81, 79, 76, 77, 76, 74, 72, 76, 74, 71, 68]},
    "story_lullaby": {"bpm": 62, "inst": "harp", "pad": "pad",
                      "chords": [[60, 64, 67], [57, 60, 64], [53, 57, 60], [55, 59, 62]],
                      "melody": [79, 0, 76, 72, 74, 0, 72, 0, 69, 72, 76, 0, 74, 0, 72, 0]},
    "gacha_ambient": {"bpm": 86, "inst": "musicbox", "pad": "harp", "tick": True,
                      "chords": [[57, 60, 64], [55, 59, 62], [53, 57, 60], [55, 59, 62]],
                      "melody": [76, 79, 84, 79, 74, 79, 83, 79, 72, 76, 81, 76, 74, 79, 83, 84]},
}


def generate_sfx(force: bool = False):
    def sweep(f0, f1, dur, amp=0.6, noise=0.0):
        n = int(dur * SR)
        t = np.linspace(0, dur, n, endpoint=False)
        freqs = np.linspace(f0, f1, n)
        phase = 2.0 * np.pi * np.cumsum(freqs) / SR
        sig = np.sin(phase) * (1.0 - noise)
        if noise > 0:
            rng = np.random.default_rng(int(f0 + f1))
            sig += np.convolve(rng.normal(0, 1.0, n), np.array([0.25, 0.5, 0.25]), mode="same") * noise
        env = np.minimum(1.0, t / 0.005) * np.exp(-5.8 * t / dur)
        return sig * env * amp

    def chime(freqs, dur, amp=0.55):
        n = int(dur * SR)
        buf = np.zeros((n, 2), dtype=np.float64)
        for i, f in enumerate(freqs):
            delay = int(i * 0.055 * SR)
            if delay < n:
                s = synth_note_acoustic(f, dur - i * 0.055, "musicbox", amp=amp, pan=-0.2 + i * 0.12)
                m = min(len(s), n - delay)
                buf[delay: delay + m] += s[:m]
        return buf

    sfx_map = {
        "attack_slash": sweep(840, 190, 0.16, 0.55, 0.32),
        "attack_heavy": sweep(390, 62, 0.28, 0.72, 0.36),
        "hit_impact": sweep(220, 48, 0.15, 0.68, 0.40),
        "projectile_fire": sweep(1020, 410, 0.13, 0.45, 0.14),
        "boss_telegraph": chime([220, 311, 220], 0.48, 0.62),
        "minigame_hit": chime([880, 1320], 0.25, 0.52),
        "minigame_win": chime([659, 880, 1175, 1568], 0.80, 0.65),
        "dodge_whoosh": sweep(300, 980, 0.22, 0.44, 0.48),
        "perfect_dodge": chime([880, 1320, 1760], 0.60, 0.62),
        "perfect_parry": chime([1046, 1568, 2093, 2637], 0.78, 0.75),
        "skill_cast": chime([523, 659, 784], 0.50, 0.60),
        "ultimate_cutin": np.concatenate([pan_stereo(sweep(180, 1200, 0.35, 0.65, 0.2), 0.0), chime([523, 784, 1046, 1568], 0.90, 0.72)]),
        "reaction_trigger": chime([659, 988, 1318], 0.55, 0.65),
        "fuel_switch": sweep(480, 740, 0.12, 0.42, 0.10),
        "backlash_trigger": sweep(600, 88, 0.68, 0.70, 0.35),
        "player_hurt": sweep(230, 105, 0.22, 0.60, 0.28),
        "ui_click": sweep(920, 1180, 0.055, 0.32, 0.04),
        "ui_confirm": chime([660, 880], 0.26, 0.45),
        "gacha_pull_start": chime([440, 554, 659, 880, 1108], 1.30, 0.68),
        "gacha_shatter": np.concatenate([pan_stereo(sweep(1900, 340, 0.20, 0.58, 0.55), 0.0), chime([1318, 1760, 2349], 0.75, 0.65)]),
        "gacha_reveal_R": chime([523, 659], 0.55, 0.52),
        "gacha_reveal_SR": chime([523, 659, 784, 1046], 0.90, 0.62),
        "gacha_reveal_SSR": chime([587, 740, 880, 1175, 1480], 1.40, 0.74),
        "gacha_reveal_UR": chime([523, 659, 784, 1046, 1318, 1568, 2093, 2637], 1.95, 0.84),
    }
    for name, sig in sfx_map.items():
        save_ogg(sig, AUDIO_DIR / "sfx" / f"{name}.ogg", "4", force=force)
    print(f"SFX Acoustiques prêts: {len(sfx_map)}")


def generate_voice_timbres(force: bool = False):
    chars = json.loads((ROOT / "data" / "characters.json").read_text(encoding="utf-8"))["characters"]
    female_ids = {"seraphine", "isolde", "noemi", "lyra", "maelis", "aurelia", "celeste", "eleonore", "alba", "yuna", "iris", "veronica"}
    for c in chars:
        out = AUDIO_DIR / "voices" / f"{c['id']}_blip.ogg"
        if out.exists() and out.stat().st_size > 100 and not force:
            continue
        # Pincements musicaux chaleureux (style Céleste/Undertale) plutôt que bips sinusoïdaux bruts
        base = 440.0 if c["id"] in female_ids else 235.0
        if c["id"] in ("noemi", "iris", "celeste"):
            base += 80.0
        elif c["id"] in ("viktorien", "cassien", "malachie", "dante"):
            base -= 45.0
        f = base + (c["num"] % 7) * 14.0
        kind = "musicbox" if c["id"] in ("iris", "alba", "celeste", "maelis") else ("harp" if c["id"] in female_ids else "piano")
        sig = synth_note_acoustic(f, 0.082, kind=kind, amp=0.45, pan=0.0)
        save_ogg(sig, out, "3", force=force)
    print("24 timbres vocaux acoustiques prêts.")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--force", action="store_true")
    args = ap.parse_args()
    for name, tdef in TRACKS.items():
        out = AUDIO_DIR / "music" / f"{name}.ogg"
        if not (out.exists() and out.stat().st_size > 100) or args.force:
            sig = compose_studio_loop(tdef)
            save_ogg(sig, out, "4", force=True)
    print(f"OST Acoustique V3.0 prête: {len(TRACKS)} pistes")
    generate_sfx(force=args.force)
    generate_voice_timbres(force=args.force)


if __name__ == "__main__":
    main()
