import hashlib
import json
import struct
import math
from pathlib import Path
import numpy as np

PROFILES = Path(__file__).resolve().parents[2] / "Sources" / "RealFilmCore" / "Resources" / "Profiles"

def load_json(sub, name):
    return json.loads((PROFILES / sub / f"{name}.json").read_text(encoding="utf-8"))

def apply_matrix(m, rgb):
    return np.maximum(0.0, rgb @ np.array(m, dtype=np.float32).T)

def interp_curve(pts, log_e):
    xs = np.array([p[0] for p in pts], dtype=np.float64)
    ys = np.array([p[1] for p in pts], dtype=np.float64)
    return np.interp(log_e, xs, ys)

def test_rfneg_binary_header_and_sha256_vector():
    assert hashlib.sha256(b"abc").hexdigest() == "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
    w, h = 4, 3
    pixels = np.linspace(0.1, 2.0, w * h * 3, dtype="<f4")
    header = struct.pack("<4sIIIII", b"RFN1", 1, w, h, 3, 0)
    raw = header + pixels.tobytes()
    assert len(raw) == 24 + w * h * 3 * 4
    magic, ver, dw, dh, ch, flags = struct.unpack("<4sIIIII", raw[:24])
    assert (magic, ver, dw, dh, ch, flags) == (b"RFN1", 1, w, h, 3, 0)
    unpacked = np.frombuffer(raw[24:], dtype="<f4")
    assert np.allclose(unpacked, pixels)

def test_end_to_end_c41_orange_mask_and_polarity():
    gold = load_json("stocks", "kodak_gold_200")
    mask = np.array(gold["orangeMaskRGB"], dtype=np.float64)
    # Shadow exposure (low linear light)
    log_e = np.log10(max(0.02, 1e-6) / 0.18)
    d = np.array([interp_curve(gold["characteristicCurve"][c], log_e) for c in "rgb"]) + mask
    # Beer-Lambert transmission light-table preview (matches FilmPipeline.renderNegativeLightTable)
    t = np.clip(10.0 ** (-d * 0.45), 0.0, 1.0)
    assert t[0] > t[1] > t[2], f"Expected warm orange base (R>G>B), got {t}"

    # Verify bright highlight scans brighter than shadow after negative inversion
    hi_log_e = np.log10(0.85 / 0.18)
    lo_log_e = np.log10(0.03 / 0.18)
    d_min = min(p[1] for c in "rgb" for p in gold["characteristicCurve"][c])
    d_max = max(p[1] for c in "rgb" for p in gold["characteristicCurve"][c])
    d_hi = interp_curve(gold["characteristicCurve"]["g"], hi_log_e)
    d_lo = interp_curve(gold["characteristicCurve"]["g"], lo_log_e)
    s_hi = (d_hi - d_min) / (d_max - d_min)
    s_lo = (d_lo - d_min) / (d_max - d_min)
    assert s_hi > s_lo

def test_end_to_end_e6_reversal_polarity():
    velvia = load_json("stocks", "fujifilm_velvia_50")
    hi_log_e = np.log10(0.85 / 0.18)
    lo_log_e = np.log10(0.03 / 0.18)
    d_min = min(p[1] for c in "rgb" for p in velvia["characteristicCurve"][c])
    d_max = max(p[1] for c in "rgb" for p in velvia["characteristicCurve"][c])
    d_hi = interp_curve(velvia["characteristicCurve"]["g"], hi_log_e)
    d_lo = interp_curve(velvia["characteristicCurve"]["g"], lo_log_e)
    # Reversal transparency: brighter scene = lower density = brighter positive (1 - normD)
    s_hi = 1.0 - (d_hi - d_min) / (d_max - d_min)
    s_lo = 1.0 - (d_lo - d_min) / (d_max - d_min)
    assert d_hi < d_lo and s_hi > s_lo

def test_ei_stop_math_correct_direction():
    # Rating ISO 200 stock at EI 800 MUST deliver 0.25x (-2 stops) light
    nominal = 200.0
    for target, expected in [(50.0, 4.0), (100.0, 2.0), (200.0, 1.0), (400.0, 0.5), (800.0, 0.25)]:
        ei_stops = math.log2(nominal / target)
        scale = 2.0 ** ei_stops
        assert abs(scale - expected) < 1e-9

def test_asymptotic_highlight_rolloff_never_clips_prematurely():
    def rolloff(x, strength):
        knee = 0.65
        if strength <= 0 or x <= knee:
            return max(0.0, min(1.0, x))
        over = x - knee
        span = 1.0 - knee
        return min(1.0, knee + (span * over) / (span + over * (1.0 + strength)))

    vals = [rolloff(x, 0.22) for x in (0.7, 1.0, 1.5, 3.0, 10.0)]
    assert all(a < b < 1.0 for a, b in zip(vals, vals[1:]))

def test_variance_preserving_grain_correlation():
    rng = np.random.default_rng(0)
    shared = rng.standard_normal(50000)
    indep = rng.standard_normal(50000)
    for corr in (0.0, 0.52, 0.62, 1.0):
        mixed = shared * math.sqrt(corr) + indep * math.sqrt(1.0 - corr)
        assert abs(float(np.std(mixed)) - 1.0) < 0.02
