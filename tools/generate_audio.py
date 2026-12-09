#!/usr/bin/env python3
"""
Valkyrie Echo — Procedural Audio Generator
Synthesizes warm SoundTeMP-inspired zone BGM loops and crisp RO combat/UI SFX WAVs.
"""
import math
import os
import wave
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
AUDIO_DIR = os.path.join(ROOT, "assets", "audio")
os.makedirs(AUDIO_DIR, exist_ok=True)
SR = 22050


def save_wav(filename: str, samples: np.ndarray):
    path = os.path.join(AUDIO_DIR, filename)
    clipped = np.clip(samples, -1.0, 1.0)
    pcm = (clipped * 32767.0).astype(np.int16)
    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(pcm.tobytes())


def note_freq(midi: int) -> float:
    return 440.0 * (2.0 ** ((midi - 69) / 12.0))


def synth_bgm(chords, melody, bpm: float, filename: str, timbre: str = "warm"):
    beat = 60.0 / bpm
    total_beats = len(melody) * 0.5
    dur = total_beats * beat
    n = int(dur * SR)
    t = np.linspace(0, dur, n, endpoint=False)
    mix = np.zeros(n, dtype=np.float32)

    # Pad / Harp arpeggio chords
    chord_dur = dur / len(chords)
    for ci, chord in enumerate(chords):
        s0 = int(ci * chord_dur * SR)
        s1 = min(n, int((ci + 1) * chord_dur * SR))
        lt = np.linspace(0, (s1 - s0) / SR, s1 - s0, endpoint=False)
        env = np.minimum(lt * 8.0, 1.0) * np.exp(-lt * 0.65)
        for m in chord:
            f = note_freq(m)
            wave_c = np.sin(2 * np.pi * f * lt) + 0.3 * np.sin(4 * np.pi * f * lt)
            mix[s0:s1] += wave_c * env * 0.11

    # Melody voice
    step_dur = beat * 0.5
    for i, m in enumerate(melody):
        if m <= 0:
            continue
        s0 = int(i * step_dur * SR)
        s1 = min(n, int((i + 0.95) * step_dur * SR))
        if s1 <= s0:
            continue
        lt = np.linspace(0, (s1 - s0) / SR, s1 - s0, endpoint=False)
        f = note_freq(m)
        env = np.minimum(lt * 30.0, 1.0) * np.exp(-lt * (3.2 if timbre == "harp" else 2.2))
        if timbre == "dark":
            sig = np.sin(2 * np.pi * f * lt) + 0.45 * np.sign(np.sin(2 * np.pi * f * lt)) * 0.25
        else:
            sig = np.sin(2 * np.pi * f * lt) + 0.35 * np.sin(4 * np.pi * f * lt) + 0.15 * np.sin(6 * np.pi * f * lt)
        mix[s0:s1] += sig * env * 0.22

    # Gentle loop crossfade
    fade = min(1024, n // 10)
    mix[:fade] *= np.linspace(0, 1, fade)
    mix[-fade:] *= np.linspace(1, 0, fade)
    peak = np.max(np.abs(mix)) + 1e-6
    save_wav(filename, mix / peak * 0.65)


def generate_sfx():
    # Slash / melee hit
    dur = 0.14
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    rng = np.random.default_rng(7)
    noise = rng.normal(0, 1, len(t))
    sweep = np.sin(2 * np.pi * (420 * np.exp(-t * 14.0)) * t)
    save_wav("sfx_hit.wav", (noise * 0.35 + sweep * 0.65) * np.exp(-t * 22.0) * 0.8)

    # Critical hit (bright metallic chime + punch)
    dur = 0.26
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    chime = np.sin(2 * np.pi * 1180 * t) + 0.6 * np.sin(2 * np.pi * 1770 * t) + 0.5 * np.sin(2 * np.pi * 220 * np.exp(-t * 8) * t)
    save_wav("sfx_crit.wav", chime * np.exp(-t * 11.0) * 0.7)

    # Spell cast chime (iconic RO rising shimmer)
    dur = 0.42
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    f_sweep = 480.0 + 720.0 * (t / dur)
    sig = np.sin(2 * np.pi * f_sweep * t) + 0.4 * np.sin(3 * np.pi * f_sweep * t)
    save_wav("sfx_cast.wav", sig * np.minimum(t * 20, 1.0) * np.exp(-t * 4.5) * 0.55)

    # Fire / Elemental burst
    dur = 0.32
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    noise = rng.normal(0, 1, len(t))
    boom = np.sin(2 * np.pi * (160 * np.exp(-t * 6.0)) * t)
    save_wav("sfx_spell.wav", (noise * 0.4 + boom * 0.8) * np.exp(-t * 8.5) * 0.75)

    # Level Up Fanfare (iconic triumphant arpeggio)
    dur = 0.9
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    mix = np.zeros_like(t)
    for idx, m in enumerate([60, 64, 67, 72, 76]):
        s0 = int(idx * 0.11 * SR)
        lt = np.linspace(0, (len(t) - s0) / SR, len(t) - s0, endpoint=False)
        f = note_freq(m)
        mix[s0:] += (np.sin(2 * np.pi * f * lt) + 0.35 * np.sin(4 * np.pi * f * lt)) * np.exp(-lt * 4.0) * 0.32
    save_wav("sfx_levelup.wav", mix)

    # Rare Card Drop chime
    dur = 0.75
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    mix = np.zeros_like(t)
    for idx, m in enumerate([72, 76, 79, 84]):
        s0 = int(idx * 0.08 * SR)
        lt = np.linspace(0, (len(t) - s0) / SR, len(t) - s0, endpoint=False)
        f = note_freq(m)
        mix[s0:] += np.sin(2 * np.pi * f * lt) * np.exp(-lt * 5.0) * 0.35
    save_wav("sfx_card_drop.wav", mix)

    # UI click
    dur = 0.05
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    save_wav("sfx_click.wav", np.sin(2 * np.pi * 880 * t) * np.exp(-t * 70) * 0.45)

    # Warp portal whoosh
    dur = 0.45
    t = np.linspace(0, dur, int(SR * dur), endpoint=False)
    sig = np.sin(2 * np.pi * (320 + 640 * np.sin(t * 9.0)) * t)
    save_wav("sfx_warp.wav", sig * np.sin(np.pi * t / dur) * 0.5)


if __name__ == "__main__":
    # Town (Prontera-like bright royal waltz feel)
    synth_bgm(
        [[60, 64, 67], [57, 60, 64], [53, 57, 60], [55, 59, 62]],
        [72, 0, 74, 76, 79, 0, 76, 74, 72, 76, 74, 72, 69, 0, 72, 0,
         74, 0, 76, 77, 79, 0, 81, 79, 76, 74, 72, 74, 72, 0, 0, 0],
        118, "bgm_town.wav", "harp",
    )
    # Meadow (upbeat cheerful adventure)
    synth_bgm(
        [[62, 66, 69], [59, 62, 66], [55, 59, 62], [57, 61, 64]],
        [74, 76, 78, 81, 78, 0, 74, 0, 71, 74, 76, 78, 76, 0, 73, 0,
         74, 78, 81, 83, 81, 78, 76, 74, 76, 74, 73, 76, 74, 0, 0, 0],
        126, "bgm_meadow.wav", "warm",
    )
    # Woods (mystical Payon-inspired minor pentatonic)
    synth_bgm(
        [[57, 60, 64], [53, 57, 60], [55, 59, 62], [52, 55, 59]],
        [69, 0, 72, 74, 76, 0, 74, 72, 69, 0, 67, 69, 64, 0, 0, 0,
         72, 0, 74, 76, 79, 0, 76, 74, 72, 74, 72, 69, 69, 0, 0, 0],
        104, "bgm_woods.wav", "harp",
    )
    # Crypt (tense dungeon atmosphere)
    synth_bgm(
        [[50, 53, 57], [46, 50, 53], [48, 52, 55], [45, 49, 52]],
        [62, 0, 65, 64, 62, 0, 58, 0, 60, 62, 65, 64, 61, 0, 0, 0,
         62, 65, 69, 67, 65, 64, 62, 60, 58, 60, 62, 61, 62, 0, 0, 0],
        112, "bgm_crypt.wav", "dark",
    )
    generate_sfx()
    print("All audio assets generated successfully!")
