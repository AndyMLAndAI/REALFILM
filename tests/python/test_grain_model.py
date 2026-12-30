import numpy as np

def lattice_noise(ix, iy, seed):
    h = (seed ^ ((ix & 0xFFFFFFFFFFFFFFFF) * 0x9E3779B97F4A7C15)) & 0xFFFFFFFFFFFFFFFF
    h = (h ^ ((iy & 0xFFFFFFFFFFFFFFFF) * 0xC2B2AE3D27D4EB4F)) & 0xFFFFFFFFFFFFFFFF
    h = ((h ^ (h >> 30)) * 0xBF58476D1CE4E5B9) & 0xFFFFFFFFFFFFFFFF
    h = ((h ^ (h >> 27)) * 0x94D049BB133111EB) & 0xFFFFFFFFFFFFFFFF
    h = (h ^ (h >> 31)) & 0xFFFFFFFFFFFFFFFF
    return (h >> 40) / float(1 << 23) - 1.0

def smooth_clump(x, y, seed):
    x0, y0 = int(np.floor(x)), int(np.floor(y))
    fx, fy = x - x0, y - y0
    sx = fx * fx * (3 - 2 * fx)
    sy = fy * fy * (3 - 2 * fy)
    n00 = lattice_noise(x0, y0, seed)
    n10 = lattice_noise(x0 + 1, y0, seed)
    n01 = lattice_noise(x0, y0 + 1, seed)
    n11 = lattice_noise(x0 + 1, y0 + 1, seed)
    nx0 = n00 + sx * (n10 - n00)
    nx1 = n01 + sx * (n11 - n01)
    return nx0 + sy * (nx1 - nx0)

def render_patch(w=64, h=64, seed=42, scale=1.35):
    arr = np.zeros((h, w), dtype=np.float32)
    for y in range(h):
        for x in range(w):
            xf, yf = x / scale, y / scale
            c = smooth_clump(xf * 0.52, yf * 0.52, seed + 101)
            f = smooth_clump(xf * 1.18, yf * 1.18, seed + 307)
            arr[y, x] = c * 0.62 + f * 0.38
    return arr

def test_grain_is_deterministic_for_same_seed():
    a = render_patch(32, 32, seed=0x9F4A2B)
    b = render_patch(32, 32, seed=0x9F4A2B)
    c = render_patch(32, 32, seed=0x111111)
    assert np.array_equal(a, b)
    assert not np.array_equal(a, c)

def test_grain_is_spatially_correlated_not_white_gaussian():
    p = render_patch(64, 64, seed=12345, scale=1.35)
    # 1-pixel horizontal autocorrelation of white noise is ~0.0; clumped grain must be strongly positive
    corr = float(np.corrcoef(p[:, :-1].ravel(), p[:, 1:].ravel())[0, 1])
    assert corr > 0.35, f"Expected spatially clumped grain (corr > 0.35), got {corr:.3f}"

def test_density_envelope_peaks_in_midtones_and_suppresses_highlights():
    def env(l):
        bell = 4.0 * (l ** 0.72) * ((1.0 - l * 0.92) ** 0.85)
        sf = (1.0 - l) * 0.35 * 0.55
        hs = max(0.12, 1.0 - (l ** 2.2) * 0.65)
        return (bell * 0.82 + sf) * hs
    assert env(0.40) > env(0.98) * 3.0
