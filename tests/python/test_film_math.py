import json
import math
from pathlib import Path
import numpy as np

PROFILES = Path(__file__).resolve().parents[2] / "Sources" / "RealFilmCore" / "Resources" / "Profiles"

def load_json(sub, name):
    return json.loads((PROFILES / sub / f"{name}.json").read_text(encoding="utf-8"))

def interp_curve(pts, log_e):
    xs = np.array([p[0] for p in pts], dtype=np.float64)
    ys = np.array([p[1] for p in pts], dtype=np.float64)
    return float(np.interp(log_e, xs, ys))

def test_color_matrix_near_neutral_balance():
    for p in (PROFILES / "stocks").glob("*.json"):
        s = json.loads(p.read_text(encoding="utf-8"))
        m = np.array(s["colorMatrix"], dtype=np.float64)
        row_sums = m.sum(axis=1)
        assert np.allclose(row_sums, 1.0, atol=0.05), f"{s['id']} matrix row sums {row_sums}"

def test_push_pull_increases_contrast_slope():
    gold = load_json("stocks", "kodak_gold_200")
    proc = load_json("processes", "c41")
    cmin = min(p[1] for ch in "rgb" for p in gold["characteristicCurve"][ch])
    cmax = max(p[1] for ch in "rgb" for p in gold["characteristicCurve"][ch])
    mid = (cmin + cmax) * 0.5

    def eval_span(push):
        scale = max(0.6, 1.0 + push * proc["pushPullContrastPerStop"])
        lo = mid + (interp_curve(gold["characteristicCurve"]["g"], -1.0) - mid) * scale
        hi = mid + (interp_curve(gold["characteristicCurve"]["g"], +1.0) - mid) * scale
        return hi - lo

    assert eval_span(1.0) > eval_span(0.0) > eval_span(-1.0)

def test_cinestill_halation_exceeds_vision3_remjet():
    cs = load_json("stocks", "cinestill_800t")
    v3 = load_json("stocks", "kodak_vision3_500t")
    assert cs["halation"]["enabled"] is True
    assert cs["halation"]["strength"] > v3["halation"]["strength"] * 5.0
    assert cs["halation"]["tintRGB"][0] > cs["halation"]["tintRGB"][2]

def test_c41_orange_mask_present_e6_and_bw_clear():
    gold = load_json("stocks", "kodak_gold_200")
    velvia = load_json("stocks", "fujifilm_velvia_50")
    trix = load_json("stocks", "kodak_trix_400")
    # Under Beer-Lambert transmission T = 10^(-D), C-41 orange mask absorbs blue most, green moderately, red least.
    assert gold["orangeMaskRGB"][2] > gold["orangeMaskRGB"][1] > gold["orangeMaskRGB"][0] > 0.0
    assert sum(velvia["orangeMaskRGB"]) == 0.0
    assert sum(trix["orangeMaskRGB"]) == 0.0
