#!/usr/bin/env python3
"""
Studio Audio V2.0 — Solstice de Verre.
Synthèse stéréo 44.1 kHz avec réverbération par délai multi-tap, structure A-B-A'-C (32-42s/piste),
24 timbres vocaux distincts et 24 SFX enrichis (dont projectiles, télégraphes, mini-jeux, bris de verre).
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
    # Accepte mono (N,) ou stéréo (N, 2)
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


def midi_to_hz(m):
    return 440.0 * (2.0 ** ((m - 69) / 12.0))


def synth_note_stereo(freq, dur, kind="piano", amp=0.30, pan=0.0):
    n = int(dur * SR)
    t = np.linspace(0, dur, n, endpoint=False)
    if kind == "piano":
        sig = (np.sin(2 * np.pi * freq * t) * 0.62
               + np.sin(4 * np.pi * freq * t) * 0.24
               + np.sin(6 * np.pi * freq * t) * 0.09
               + np.sin(8 * np.pi * freq * t) * 0.05)
        env = np.minimum(1.0, t / 0.010) * np.exp(-2.8 * t)
    elif kind == "musicbox":
        sig = np.sin(2 * np.pi * freq * t) * 0.72 + np.sin(6 * np.pi * freq * t) * 0.22 + np.sin(10 * np.pi * freq * t) * 0.06
        env = np.minimum(1.0, t / 0.003) * np.exp(-5.0 * t)
    elif kind == "cello":
        vib = 1.0 + 0.004 * np.sin(2 * np.pi * 5.2 * t)
        sig = sum(((-1) ** (k + 1)) * np.sin(2 * np.pi * k * freq * vib * t) / k for k in range(1, 7)) * 0.50
        env = np.minimum(1.0, t / 0.09) * np.minimum(1.0, (dur - t) / 0.14)
    elif kind == "pad":
        sig = (np.sin(2 * np.pi * freq * t) * 0.45
               + np.sin(2 * np.pi * (freq * 1.003) * t) * 0.35
               + np.sin(2 * np.pi * (freq * 0.997) * t) * 0.20)
        env = np.minimum(1.0, t / 0.25) * np.minimum(1.0, (dur - t) / 0.28)
    elif kind == "bass":
        sig = np.sin(2 * np.pi * freq * t) * 0.68 + np.tanh(1.8 * np.sin(2 * np.pi * freq * t)) * 0.32
        env = np.minimum(1.0, t / 0.012) * np.exp(-3.4 * t)
    elif kind == "clock_tick":
        rng = np.random.default_rng(int(freq))
        sig = np.sin(2 * np.pi * freq * t) * 0.45 + rng.normal(0, 0.22, n)
        env = np.exp(-42.0 * t)
    else:
        sig = np.sin(2 * np.pi * freq * t)
        env = np.exp(-3.0 * t)

    mono = sig * env * amp
    l_gain = np.sqrt(0.5 * (1.0 - np.clip(pan, -0.9, 0.9)))
    r_gain = np.sqrt(0.5 * (1.0 + np.clip(pan, -0.9, 0.9)))
    return np.stack([mono * l_gain, mono * r_gain], axis=1)


def apply_stereo_reverb(buf: np.ndarray, wet: float = 0.24) -> np.ndarray:
    out = buf.copy()
    taps = [(0.057, 0.42, -0.4), (0.091, 0.32, 0.4), (0.143, 0.22, -0.25), (0.211, 0.14, 0.25)]
    for delay_s, gain, _ in taps:
        d = int(delay_s * SR)
        if d < len(buf):
            # Ping-pong léger entre canaux
            out[d:, 0] += buf[:-d, 1] * gain * wet
            out[d:, 1] += buf[:-d, 0] * gain * wet
    return out


def compose_long_loop(tdef: dict) -> np.ndarray:
    bpm = tdef["bpm"]
    bars = 16 # 16 mesures = ~32-44 secondes pour ne jamais se lasser
    beat_dur = 60.0 / bpm
    total_dur = bars * 4 * beat_dur
    buf = np.zeros((int(total_dur * SR), 2), dtype=np.float64)

    chords_a = tdef["chords"]
    # Section B module d'une quinte/tierce pour briser la répétition
    chords_b = [[n + 5 for n in ch] for ch in chords_a]
    mel_a = tdef["melody"]
    mel_b = [m + (4 if m > 0 and i % 2 == 0 else (2 if m > 0 else 0)) for i, m in enumerate(mel_a)]

    inst = tdef.get("inst", "piano")
    pad_inst = tdef.get("pad", "pad")
    use_tick = tdef.get("tick", False)
    use_rain = tdef.get("rain", False)
    use_drums = tdef.get("drums", False)

    def mix_at(t_sec, sig2):
        idx = int(t_sec * SR)
        end = min(len(buf), idx + len(sig2))
        if end > idx:
            buf[idx:end] += sig2[: end - idx]

    for b in range(bars):
        # Structure A (0..3) - B (4..7) - A' (8..11) - C (12..15)
        section_b = 4 <= b < 8
        section_c = b >= 12
        chord = (chords_b if section_b else chords_a)[b % len(chords_a)]
        mel = mel_b if section_b else mel_a
        t_bar = b * 4 * beat_dur

        # Accords arpégés + Pad + Basse
        for idx_n, m in enumerate(chord):
            mix_at(t_bar, synth_note_stereo(midi_to_hz(m), 4 * beat_dur, pad_inst, 0.12, pan=-0.25 + idx_n * 0.25))
            mix_at(t_bar + idx_n * 0.25 * beat_dur, synth_note_stereo(midi_to_hz(m + 12), 1.4 * beat_dur, "piano", 0.11, pan=0.35 - idx_n * 0.3))
        mix_at(t_bar, synth_note_stereo(midi_to_hz(chord[0] - 12), 2.0 * beat_dur, "bass", 0.18, pan=0.0))
        if use_drums or section_c:
            mix_at(t_bar + 2.0 * beat_dur, synth_note_stereo(midi_to_hz(chord[-1] - 12), 1.8 * beat_dur, "bass", 0.15, pan=0.0))

        # Mélodie principale + contre-chant section C
        for step in range(8):
            note_m = mel[(b * 8 + step) % len(mel)]
            if note_m > 0:
                mix_at(t_bar + step * 0.5 * beat_dur, synth_note_stereo(midi_to_hz(note_m), 0.95 * beat_dur, inst, 0.26, pan=-0.15))
                if section_c and step % 2 == 0:
                    mix_at(t_bar + step * 0.5 * beat_dur, synth_note_stereo(midi_to_hz(note_m - 5), 1.1 * beat_dur, "cello", 0.14, pan=0.3))

        if use_tick:
            for q in range(4):
                mix_at(t_bar + q * beat_dur, synth_note_stereo(1350 + (q % 2) * 250, 0.06, "clock_tick", 0.13, pan=0.45 if q % 2 else -0.45))

        if use_drums:
            for q in range(4):
                t_q = t_bar + q * beat_dur
                if q in (0, 2):
                    tk = np.linspace(0, 0.14, int(0.14 * SR), endpoint=False)
                    k = np.sin(2 * np.pi * (125 * np.exp(-18 * tk) + 42) * tk) * np.exp(-14 * tk) * 0.34
                    mix_at(t_q, np.stack([k, k], axis=1))
                else:
                    rng = np.random.default_rng(b * 10 + q)
                    sn = rng.normal(0, 0.20, int(0.09 * SR)) * np.exp(-25 * np.linspace(0, 0.09, int(0.09 * SR)))
                    mix_at(t_q, np.stack([sn * 0.9, sn * 1.1], axis=1))

    if use_rain:
        rng = np.random.default_rng(359)
        rain_l = np.convolve(rng.normal(0, 0.028, len(buf)), np.ones(6) / 6.0, mode="same")
        rain_r = np.convolve(rng.normal(0, 0.028, len(buf)), np.ones(6) / 6.0, mode="same")
        buf += np.stack([rain_l, rain_r], axis=1)

    buf = apply_stereo_reverb(buf, wet=0.25)
    fade = int(0.12 * SR)
    ramp = np.linspace(0, 1, fade)[:, None]
    buf[:fade] *= ramp
    buf[-fade:] *= ramp[::-1]
    return buf


TRACKS = {
    "theme_title": {"bpm": 76, "inst": "piano", "pad": "cello", "rain": True, "tick": True,
                    "chords": [[57, 60, 64], [53, 57, 60], [55, 59, 62], [52, 55, 59]],
                    "melody": [69, 0, 72, 76, 74, 0, 72, 69, 65, 0, 69, 72, 71, 0, 67, 64]},
    "theme_hub_day": {"bpm": 88, "inst": "piano", "pad": "pad",
                      "chords": [[60, 64, 67], [57, 60, 64], [53, 57, 60], [55, 59, 62]],
                      "melody": [72, 76, 79, 0, 76, 74, 72, 0, 69, 72, 74, 0, 71, 74, 72, 0]},
    "theme_hub_white": {"bpm": 72, "inst": "musicbox", "pad": "pad", "rain": True, "tick": True,
                        "chords": [[57, 60, 64], [52, 55, 59], [53, 57, 60], [50, 53, 57]],
                        "melody": [76, 0, 74, 72, 71, 0, 69, 64, 69, 0, 72, 71, 69, 0, 67, 0]},
    "district_verriere": {"bpm": 80, "inst": "piano", "pad": "cello", "rain": True,
                          "chords": [[55, 58, 62], [53, 57, 60], [51, 55, 58], [50, 53, 57]],
                          "melody": [74, 0, 70, 72, 69, 0, 67, 65, 67, 70, 74, 0, 72, 69, 67, 0]},
    "district_pont_brise": {"bpm": 84, "inst": "piano", "pad": "pad", "rain": True,
                            "chords": [[52, 55, 59], [57, 60, 64], [55, 59, 62], [50, 54, 57]],
                            "melody": [67, 71, 74, 0, 72, 71, 69, 0, 67, 64, 67, 71, 69, 0, 66, 0]},
    "district_ivoire": {"bpm": 96, "inst": "piano", "pad": "cello",
                        "chords": [[57, 60, 64], [56, 59, 64], [53, 57, 60], [52, 56, 59]],
                        "melody": [76, 79, 81, 79, 76, 72, 74, 0, 72, 76, 79, 76, 74, 71, 69, 0]},
    "district_quais": {"bpm": 74, "inst": "cello", "pad": "pad", "rain": True,
                       "chords": [[50, 53, 57], [48, 52, 55], [46, 50, 53], [45, 49, 52]],
                       "melody": [62, 0, 65, 64, 62, 0, 60, 57, 58, 0, 62, 60, 57, 0, 55, 0]},
    "district_horloge": {"bpm": 108, "inst": "musicbox", "pad": "pad", "tick": True,
                         "chords": [[57, 60, 64], [55, 59, 62], [53, 57, 60], [52, 55, 59]],
                         "melody": [76, 72, 79, 76, 81, 79, 74, 72, 76, 74, 72, 71, 69, 71, 72, 76]},
    "district_quai13": {"bpm": 68, "inst": "musicbox", "pad": "cello", "rain": True,
                        "chords": [[57, 60, 64], [53, 57, 60], [55, 59, 62], [52, 55, 59]],
                        "melody": [81, 0, 79, 76, 72, 0, 74, 0, 76, 0, 72, 69, 71, 0, 64, 0]},
    "combat_standard": {"bpm": 128, "inst": "piano", "pad": "cello", "drums": True,
                        "chords": [[57, 60, 64], [55, 59, 62], [53, 57, 60], [52, 56, 59]],
                        "melody": [69, 72, 76, 72, 74, 71, 72, 74, 76, 79, 81, 79, 76, 74, 72, 71]},
    "combat_boss": {"bpm": 140, "inst": "cello", "pad": "pad", "drums": True, "tick": True,
                    "chords": [[52, 55, 59], [53, 57, 60], [55, 58, 62], [50, 54, 57]],
                    "melody": [76, 79, 76, 74, 72, 74, 76, 79, 83, 81, 79, 76, 74, 72, 71, 74]},
    "combat_eclipse": {"bpm": 148, "inst": "piano", "pad": "cello", "drums": True, "tick": True,
                       "chords": [[57, 60, 64], [53, 57, 60], [50, 53, 57], [52, 56, 59]],
                       "melody": [81, 79, 76, 81, 83, 81, 79, 76, 77, 76, 74, 72, 76, 74, 71, 68]},
    "story_lullaby": {"bpm": 66, "inst": "musicbox", "pad": "pad",
                      "chords": [[60, 64, 67], [57, 60, 64], [53, 57, 60], [55, 59, 62]],
                      "melody": [79, 0, 76, 72, 74, 0, 72, 0, 69, 72, 76, 0, 74, 0, 72, 0]},
    "gacha_ambient": {"bpm": 92, "inst": "musicbox", "pad": "pad", "tick": True,
                      "chords": [[57, 60, 64], [55, 59, 62], [53, 57, 60], [55, 59, 62]],
                      "melody": [76, 79, 84, 79, 74, 79, 83, 79, 72, 76, 81, 76, 74, 79, 83, 84]},
}


def generate_sfx(force=False):
    def sweep(f0, f1, dur, amp=0.6, noise=0.0):
        n = int(dur * SR)
        t = np.linspace(0, dur, n, endpoint=False)
        freqs = np.linspace(f0, f1, n)
        phase = 2 * np.pi * np.cumsum(freqs) / SR
        sig = np.sin(phase) * (1.0 - noise)
        if noise > 0:
            rng = np.random.default_rng(int(f0 + f1))
            sig += rng.normal(0, 1.0, n) * noise
        env = np.minimum(1.0, t / 0.006) * np.exp(-6.0 * t / dur)
        return sig * env * amp

    def chime(freqs, dur, amp=0.55):
        n = int(dur * SR)
        t = np.linspace(0, dur, n, endpoint=False)
        sig = np.zeros(n)
        for i, f in enumerate(freqs):
            delay = int(i * 0.055 * SR)
            if delay < n:
                tt = t[: n - delay]
                s = (np.sin(2 * np.pi * f * tt) * 0.7 + np.sin(4 * np.pi * f * tt) * 0.3) * np.exp(-4.0 * tt)
                sig[delay:] += s
        return sig * amp

    sfx_map = {
        "attack_slash": sweep(780, 180, 0.16, 0.55, 0.35),
        "attack_heavy": sweep(420, 70, 0.28, 0.70, 0.40),
        "hit_impact": sweep(260, 55, 0.14, 0.65, 0.45),
        "projectile_fire": sweep(980, 380, 0.13, 0.45, 0.15),
        "boss_telegraph": chime([220, 311, 220], 0.45, 0.65),
        "minigame_hit": chime([880, 1320], 0.20, 0.55),
        "minigame_win": chime([659, 880, 1175, 1568], 0.70, 0.65),
        "dodge_whoosh": sweep(320, 960, 0.22, 0.45, 0.50),
        "perfect_dodge": chime([880, 1320, 1760], 0.55, 0.65),
        "perfect_parry": chime([1046, 1568, 2093, 2637], 0.70, 0.75),
        "skill_cast": chime([523, 659, 784], 0.45, 0.60),
        "ultimate_cutin": np.concatenate([sweep(180, 1200, 0.35, 0.65, 0.2), chime([523, 784, 1046, 1568], 0.85, 0.7)]),
        "reaction_trigger": chime([659, 988, 1318], 0.50, 0.65),
        "fuel_switch": sweep(480, 720, 0.12, 0.45, 0.1),
        "backlash_trigger": sweep(620, 95, 0.65, 0.70, 0.35),
        "player_hurt": sweep(240, 110, 0.22, 0.60, 0.3),
        "ui_click": sweep(900, 1200, 0.06, 0.35, 0.05),
        "ui_confirm": chime([660, 880], 0.24, 0.45),
        "gacha_pull_start": chime([440, 554, 659, 880, 1108], 1.25, 0.65),
        "gacha_shatter": np.concatenate([sweep(1800, 320, 0.18, 0.6, 0.55), chime([1318, 1760, 2349], 0.65, 0.65)]),
        "gacha_reveal_R": chime([523, 659], 0.50, 0.55),
        "gacha_reveal_SR": chime([523, 659, 784, 1046], 0.85, 0.65),
        "gacha_reveal_SSR": chime([587, 740, 880, 1175, 1480], 1.35, 0.75),
        "gacha_reveal_UR": chime([523, 659, 784, 1046, 1318, 1568, 2093, 2637], 1.85, 0.85),
    }
    for name, sig in sfx_map.items():
        save_ogg(sig, AUDIO_DIR / "sfx" / f"{name}.ogg", "4", force=force)
    print(f"SFX prêts: {len(sfx_map)}")


def generate_voice_timbres(force=False):
    chars = json.loads((ROOT / "data" / "characters.json").read_text(encoding="utf-8"))["characters"]
    female_ids = {"seraphine", "isolde", "noemi", "lyra", "maelis", "aurelia", "celeste", "eleonore", "alba", "yuna", "iris", "veronica"}
    for c in chars:
        out = AUDIO_DIR / "voices" / f"{c['id']}_blip.ogg"
        if out.exists() and out.stat().st_size > 100 and not force:
            continue
        base = 340.0 if c["id"] in female_ids else 185.0
        if c["id"] in ("noemi", "iris", "celeste"):
            base += 65.0
        elif c["id"] in ("viktorien", "cassien", "malachie", "dante"):
            base -= 35.0
        f = base + (c["num"] % 7) * 11.0
        dur = 0.065
        n = int(dur * SR)
        t = np.linspace(0, dur, n, endpoint=False)
        vib = 1.0 + 0.03 * np.sin(2 * np.pi * 24 * t)
        sig = np.sin(2 * np.pi * f * vib * t) * 0.70 + np.sin(4 * np.pi * f * vib * t) * 0.30
        if c["id"] == "alba":
            sig = sig * 0.7 + np.sin(2 * np.pi * f * 3.0 * t) * 0.3
        env = np.minimum(1.0, t / 0.008) * np.minimum(1.0, (dur - t) / 0.015)
        save_ogg(sig * env * 0.48, out, "3", force=force)
    print("24 timbres vocaux prêts.")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--force", action="store_true")
    args = ap.parse_args()
    for name, tdef in TRACKS.items():
        out = AUDIO_DIR / "music" / f"{name}.ogg"
        if not (out.exists() and out.stat().st_size > 100) or args.force:
            sig = compose_long_loop(tdef)
            save_ogg(sig, out, "4", force=True)
    print(f"OST Stéréo V2.0 prête: {len(TRACKS)} pistes")
    generate_sfx(force=args.force)
    generate_voice_timbres(force=args.force)


if __name__ == "__main__":
    main()
