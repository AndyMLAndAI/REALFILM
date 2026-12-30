import json
from pathlib import Path

PROFILES = Path(__file__).resolve().parents[2] / "Sources" / "RealFilmCore" / "Resources" / "Profiles"
VALID_PROV = {
    "manufacturer_published",
    "experimentally_measured",
    "estimated_from_published_graphs",
    "artistically_tuned",
}

def load_all(sub):
    return [json.loads(p.read_text(encoding="utf-8")) for p in sorted((PROFILES / sub).glob("*.json"))]

def test_catalog_counts():
    stocks = load_all("stocks")
    core = [s for s in stocks if not s.get("isExtra", False)]
    extras = [s for s in stocks if s.get("isExtra", False)]
    assert len(core) == 17, f"Expected 17 core catalog stocks, got {len(core)}"
    assert len(extras) == 1 and extras[0]["id"] == "kodak_vision3_500t"
    assert len(load_all("processes")) == 4
    assert len(load_all("scanners")) == 4
    assert len(load_all("artistic_presets")) == 5

def test_gold200_and_velvia50_are_core_targets():
    by_id = {s["id"]: s for s in load_all("stocks")}
    assert by_id["kodak_gold_200"]["isCoreTarget"] is True
    assert by_id["kodak_gold_200"]["processId"] == "c41"
    assert by_id["fujifilm_velvia_50"]["isCoreTarget"] is True
    assert by_id["fujifilm_velvia_50"]["processId"] == "e6"

def test_pro_400h_marked_legacy_discontinued():
    by_id = {s["id"]: s for s in load_all("stocks")}
    assert by_id["fujicolor_pro_400h"]["availability"] == "legacy_discontinued"
    assert by_id["fujicolor_pro_400h"]["lastCheckedDate"]

def test_every_stock_has_valid_provenance_and_curves():
    procs = {p["id"] for p in load_all("processes")}
    for s in load_all("stocks"):
        assert s["provenance"] in VALID_PROV, s["id"]
        assert s["processId"] in procs, s["id"]
        assert s["lastCheckedDate"], s["id"]
        assert len(s["colorMatrix"]) == 3 and all(len(r) == 3 for r in s["colorMatrix"])
        for ch in ("r", "g", "b"):
            pts = s["characteristicCurve"][ch]
            assert len(pts) >= 5, f"{s['id']} {ch}"
            xs = [p[0] for p in pts]
            ys = [p[1] for p in pts]
            assert xs == sorted(xs), f"{s['id']} {ch} logE not sorted"
            if s["processId"] == "e6":
                assert ys[0] > ys[-1], f"{s['id']} reversal curve must descend"
            else:
                assert ys[0] < ys[-1], f"{s['id']} negative curve must ascend"

def test_artistic_presets_are_strictly_not_film_stocks():
    for pr in load_all("artistic_presets"):
        assert pr["isFilmStock"] is False
        assert pr["provenance"] == "artistically_tuned"

def test_hardware_named_scanners_honesty_flag():
    for sc in load_all("scanners"):
        assert sc["provenance"] in VALID_PROV
        if any(k in sc["id"] for k in ("hs1800", "sp3000", "flextight")):
            assert sc["hardwareInspiredNotCalibrated"] is True
            assert "not calibrated" in sc["description"].lower()
