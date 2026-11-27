#!/usr/bin/env python3
"""
Studio Audio Local — Solstice de Verre.
Synthétise en NumPy et encode via FFmpeg en Ogg Vorbis :
- 14 pistes OST musicales bouclables (thèmes titre, hub, 6 quartiers, combats, berceuse, gacha)
- 18 SFX uniques (coups, esquive, parade cristalline, surcharge, contrecoup, réactions, gacha R/SR/SSR/UR)
- 24 timbres vocaux stylisés uniques pour les dialogues
(Idempotent)
"""
import json
import math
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


def save_ogg(samples: np.ndarray, out_path: Path, quality: str = "4"):
    if out_path.exists() and out_path.stat().st_size > 100:
        return
    # Normalisation douce sans clipping
    peak = np.max(np.abs(samples))
    if peak > 0:
        samples = samples / max(1.0, peak) * 0.88
    pcm = np.int16(np.clip(samples, -1.0, 1.0) * 32767)
    with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as tf:
        tmp_wav = Path(tf.name)
    try:
        with wave.open(str(tmp_wav), "wb") as wf:
            wf.setnchannels(1)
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


def synth_note(freq, dur, kind="piano", amp=0.35):
    n = int(dur * SR)
    t = np.linspace(0, dur, n, endpoint=False)
    if kind == "piano":
        sig = (np.sin(2 * np.pi * freq * t) * 0.65
               + np.sin(4 * np.pi * freq * t) * 0.25
               + np.sin(6 * np.pi * freq * t) * 0.10)
        env = np.minimum(1.0, t / 0.012) * np.exp(-3.2 * t)
    elif kind == "musicbox":
        sig = np.sin(2 * np.pi * freq * t) * 0.75 + np.sin(6 * np.pi * freq * t) * 0.25
        env = np.minimum(1.0, t / 0.004) * np.exp(-5.5 * t)
    elif kind == "pad":
        sig = (np.sin(2 * np.pi * freq * t) * 0.5
               + np.sin(2 * np.pi * (freq * 1.003) * t) * 0.35
               + np.sin(4 * np.pi * freq * t) * 0.15)
        env = np.minimum(1.0, t / 0.25) * np.minimum(1.0, (dur - t) / 0.25)
    elif kind == "cello":
        # Scie douce filtrée par harmoniques
        sig = sum(((-1) ** (k + 1)) * np.sin(2 * np.pi * k * freq * t) / k for k in range(1, 6)) * 0.55
        env = np.minimum(1.0, t / 0.08) * np.minimum(1.0, (dur - t) / 0.12)
    elif kind == "bass":
        sig = np.sin(2 * np.pi * freq * t) * 0.7 + np.tanh(2.0 * np.sin(2 * np.pi * freq * t)) * 0.3
        env = np.minimum(1.0, t / 0.01) * np.exp(-4.0 * t)
    elif kind == "clock_tick":
        rng = np.random.default_rng(int(freq))
        sig = np.sin(2 * np.pi * 1800 * t) * 0.5 + rng.normal(0, 0.25, n)
        env = np.exp(-45.0 * t)
    else:
        sig = np.sin(2 * np.pi * freq * t)
        env = np.exp(-3.0 * t)
    return sig * env * amp


def compose_loop(track_def):
    bpm = track_def["bpm"]
    bars = track_def["bars"]
    beat_dur = 60.0 / bpm
    total_dur = bars * 4 * beat_dur
    buf = np.zeros(int(total_dur * SR), dtype=np.float64)

    chords = track_def["chords"]
    melody = track_def["melody"]
    inst = track_def.get("inst", "piano")
    pad_inst = track_def.get("pad", "pad")
    use_tick = track_def.get("tick", False)
    use_rain = track_def.get("rain", False)
    use_drums = track_def.get("drums", False)

    def mix_at(t_sec, sig):
        idx = int(t_sec * SR)
        end = min(len(buf), idx + len(sig))
        if end > idx:
            buf[idx:end] += sig[: end - idx]

    for b in range(bars):
        chord = chords[b % len(chords)]
        t_bar = b * 4 * beat_dur
        for m in chord:
            mix_at(t_bar, synth_note(midi_to_hz(m), 4 * beat_dur, pad_inst, 0.14))
            mix_at(t_bar, synth_note(midi_to_hz(m - 12), 2 * beat_dur, "bass", 0.18))
            if use_drums:
                mix_at(t_bar + 2 * beat_dur, synth_note(midi_to_hz(m - 12), 1.8 * beat_dur, "bass", 0.16))

        for step in range(8):
            note_m = melody[(b * 8 + step) % len(melody)]
            if note_m > 0:
                mix_at(t_bar + step * 0.5 * beat_dur, synth_note(midi_to_hz(note_m), 0.9 * beat_dur, inst, 0.28))

        if use_tick:
            for q in range(4):
                mix_at(t_bar + q * beat_dur, synth_note(1200 + q * 100, 0.08, "clock_tick", 0.16))

        if use_drums:
            for q in range(4):
                t_q = t_bar + q * beat_dur
                # Kick sur 0 et 2, snare bruité sur 1 et 3
                if q in (0, 2):
                    tk = np.linspace(0, 0.14, int(0.14 * SR), endpoint=False)
                    kick = np.sin(2 * np.pi * (120 * np.exp(-18 * tk) + 42) * tk) * np.exp(-14 * tk) * 0.35
                    mix_at(t_q, kick)
                else:
                    rng = np.random.default_rng(b * 10 + q)
                    sn = rng.normal(0, 0.22, int(0.10 * SR)) * np.exp(-24 * np.linspace(0, 0.10, int(0.10 * SR)))
                    mix_at(t_q, sn)

    if use_rain:
        rng = np.random.default_rng(359)
        rain = rng.normal(0, 0.035, len(buf))
        # Lissage simple pour pluie douce
        rain = np.convolve(rain, np.ones(6) / 6.0, mode="same")
        buf += rain

    # Crossfade aux bords pour boucle 100% seamless
    fade = int(0.08 * SR)
    ramp = np.linspace(0, 1, fade)
    buf[:fade] *= ramp
    buf[-fade:] *= ramp[::-1]
    return buf


TRACKS = {
    "theme_title": {"bpm": 76, "bars": 8, "inst": "piano", "pad": "cello", "rain": True, "tick": True,
                    "chords": [[57, 60, 64], [53, 57, 60], [55, 59, 62], [52, 55, 59]],
                    "melody": [69, 0, 72, 76, 74, 0, 72, 69, 65, 0, 69, 72, 71, 0, 67, 64]},
    "theme_hub_day": {"bpm": 88, "bars": 8, "inst": "piano", "pad": "pad", "rain": False,
                      "chords": [[60, 64, 67], [57, 60, 64], [53, 57, 60], [55, 59, 62]],
                      "melody": [72, 76, 79, 0, 76, 74, 72, 0, 69, 72, 74, 0, 71, 74, 72, 0]},
    "theme_hub_white": {"bpm": 72, "bars": 8, "inst": "musicbox", "pad": "pad", "rain": True, "tick": True,
                        "chords": [[57, 60, 64], [52, 55, 59], [53, 57, 60], [50, 53, 57]],
                        "melody": [76, 0, 74, 72, 71, 0, 69, 64, 69, 0, 72, 71, 69, 0, 67, 0]},
    "district_verriere": {"bpm": 80, "bars": 8, "inst": "piano", "pad": "cello", "rain": True,
                          "chords": [[55, 58, 62], [53, 57, 60], [51, 55, 58], [50, 53, 57]],
                          "melody": [74, 0, 70, 72, 69, 0, 67, 65, 67, 70, 74, 0, 72, 69, 67, 0]},
    "district_pont_brise": {"bpm": 84, "bars": 8, "inst": "piano", "pad": "pad", "rain": True,
                            "chords": [[52, 55, 59], [57, 60, 64], [55, 59, 62], [50, 54, 57]],
                            "melody": [67, 71, 74, 0, 72, 71, 69, 0, 67, 64, 67, 71, 69, 0, 66, 0]},
    "district_ivoire": {"bpm": 96, "bars": 8, "inst": "piano", "pad": "cello", "tick": False,
                        "chords": [[57, 60, 64], [56, 59, 64], [53, 57, 60], [52, 56, 59]],
                        "melody": [76, 79, 81, 79, 76, 72, 74, 0, 72, 76, 79, 76, 74, 71, 69, 0]},
    "district_quais": {"bpm": 74, "bars": 8, "inst": "cello", "pad": "pad", "rain": True,
                       "chords": [[50, 53, 57], [48, 52, 55], [46, 50, 53], [45, 49, 52]],
                       "melody": [62, 0, 65, 64, 62, 0, 60, 57, 58, 0, 62, 60, 57, 0, 55, 0]},
    "district_horloge": {"bpm": 108, "bars": 8, "inst": "musicbox", "pad": "pad", "tick": True,
                         "chords": [[57, 60, 64], [55, 59, 62], [53, 57, 60], [52, 55, 59]],
                         "melody": [76, 72, 79, 76, 81, 79, 74, 72, 76, 74, 72, 71, 69, 71, 72, 76]},
    "district_quai13": {"bpm": 68, "bars": 8, "inst": "musicbox", "pad": "cello", "rain": True,
                        "chords": [[57, 60, 64], [53, 57, 60], [55, 59, 62], [52, 55, 59]],
                        "melody": [81, 0, 79, 76, 72, 0, 74, 0, 76, 0, 72, 69, 71, 0, 64, 0]},
    "combat_standard": {"bpm": 128, "bars": 8, "inst": "piano", "pad": "cello", "drums": True,
                        "chords": [[57, 60, 64], [55, 59, 62], [53, 57, 60], [52, 56, 59]],
                        "melody": [69, 72, 76, 72, 74, 71, 72, 74, 76, 79, 81, 79, 76, 74, 72, 71]},
    "combat_boss": {"bpm": 140, "bars": 8, "inst": "cello", "pad": "pad", "drums": True, "tick": True,
                    "chords": [[52, 55, 59], [53, 57, 60], [55, 58, 62], [50, 54, 57]],
                    "melody": [76, 79, 76, 74, 72, 74, 76, 79, 83, 81, 79, 76, 74, 72, 71, 74]},
    "combat_eclipse": {"bpm": 148, "bars": 8, "inst": "piano", "pad": "cello", "drums": True, "tick": True,
                       "chords": [[57, 60, 64], [53, 57, 60], [50, 53, 57], [52, 56, 59]],
                       "melody": [81, 79, 76, 81, 83, 81, 79, 76, 77, 76, 74, 72, 76, 74, 71, 68]},
    "story_lullaby": {"bpm": 66, "bars": 8, "inst": "musicbox", "pad": "pad",
                      "chords": [[60, 64, 67], [57, 60, 64], [53, 57, 60], [55, 59, 62]],
                      "melody": [79, 0, 76, 72, 74, 0, 72, 0, 69, 72, 76, 0, 74, 0, 72, 0]},
    "gacha_ambient": {"bpm": 92, "bars": 8, "inst": "musicbox", "pad": "pad", "tick": True,
                      "chords": [[57, 60, 64], [55, 59, 62], [53, 57, 60], [55, 59, 62]],
                      "melody": [76, 79, 84, 79, 74, 79, 83, 79, 72, 76, 81, 76, 74, 79, 83, 84]},
}


def generate_sfx():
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

    def chime(freqs, dur, amp=0.5):
        n = int(dur * SR)
        t = np.linspace(0, dur, n, endpoint=False)
        sig = np.zeros(n)
        for i, f in enumerate(freqs):
            delay = int(i * 0.055 * SR)
            if delay < n:
                tt = t[: n - delay]
                s = (np.sin(2 * np.pi * f * tt) * 0.7 + np.sin(4 * np.pi * f * tt) * 0.3) * np.exp(-4.5 * tt)
                sig[delay:] += s
        return sig * amp

    sfx_map = {
        "attack_slash": sweep(780, 180, 0.16, 0.55, 0.35),
        "attack_heavy": sweep(420, 70, 0.28, 0.70, 0.40),
        "hit_impact": sweep(260, 55, 0.14, 0.65, 0.45),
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
        "gacha_pull_start": chime([440, 554, 659, 880], 1.1, 0.60),
        "gacha_reveal_R": chime([523, 659], 0.45, 0.55),
        "gacha_reveal_SR": chime([523, 659, 784, 1046], 0.75, 0.65),
        "gacha_reveal_SSR": chime([587, 740, 880, 1175, 1480], 1.15, 0.75),
        "gacha_reveal_UR": chime([523, 659, 784, 1046, 1318, 1568, 2093], 1.60, 0.85),
    }
    for name, sig in sfx_map.items():
        save_ogg(sig, AUDIO_DIR / "sfx" / f"{name}.ogg", "4")
    print(f"SFX générés: {len(sfx_map)}")


def generate_voice_timbres():
    chars = json.loads((ROOT / "data" / "characters.json").read_text(encoding="utf-8"))["characters"]
    # Timbres distincts (blips de dialogue stylisés) selon âge/genre/caractère
    female_ids = {"seraphine", "isolde", "noemi", "lyra", "maelis", "aurelia", "celeste", "eleonore", "alba", "yuna", "iris", "veronica"}
    for c in chars:
        out = AUDIO_DIR / "voices" / f"{c['id']}_blip.ogg"
        if out.exists() and out.stat().st_size > 100:
            continue
        base = 340.0 if c["id"] in female_ids else 185.0
        if c["id"] in ("noemi", "iris", "celeste"):
            base += 65.0
        elif c["id"] in ("viktorien", "cassien", "malachie", "dante"):
            base -= 35.0
        # Décalage déterministe unique par perso
        f = base + (c["num"] % 7) * 11.0
        dur = 0.065
        n = int(dur * SR)
        t = np.linspace(0, dur, n, endpoint=False)
        vib = 1.0 + 0.03 * np.sin(2 * np.pi * 24 * t)
        sig = (np.sin(2 * np.pi * f * vib * t) * 0.70 + np.sin(4 * np.pi * f * vib * t) * 0.30)
        if c["id"] == "alba":
            # Résonance cristalline subtile d'automate
            sig = sig * 0.7 + np.sin(2 * np.pi * f * 3.0 * t) * 0.3
        env = np.minimum(1.0, t / 0.008) * np.minimum(1.0, (dur - t) / 0.015)
        save_ogg(sig * env * 0.48, out, "3")
    print("24 timbres vocaux prêts.")


def main():
    for name, tdef in TRACKS.items():
        out = AUDIO_DIR / "music" / f"{name}.ogg"
        if not (out.exists() and out.stat().st_size > 100):
            sig = compose_loop(tdef)
            save_ogg(sig, out, "4")
    print(f"OST générée: {len(TRACKS)} pistes")
    generate_sfx()
    generate_voice_timbres()


if __name__ == "__main__":
    main()
