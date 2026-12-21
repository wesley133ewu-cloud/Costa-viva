"""Builds assets/: python3 tools/make_assets.py <Microsoft-Rocketbox checkout>. Outputs are committed."""
import glob, shutil, sys, wave
import numpy as np
from PIL import Image, ImageDraw

rng = np.random.default_rng(2026)
OUT = "assets"

# Characters: (folder, source, texture size). The first one is the player, seen up close.
for name, src, size in [("m1", "Male_Adult_01", 1024), ("m2", "Male_Adult_08", 512), ("m3", "Male_Adult_12", 512),
                        ("f1", "Female_Adult_01", 512), ("f2", "Female_Adult_07", 512)]:
    base = f"{sys.argv[1]}/Assets/Avatars/Adults/{src}"
    out = f"{OUT}/characters/{name}"
    shutil.os.makedirs(out, exist_ok=True)
    shutil.copy(f"{base}/Export/{src}.fbx", f"{out}/model.fbx")
    for tex in glob.glob(f"{base}/Textures/*.tga"):
        kind = tex.rsplit("_", 2)[-2] + "_" + tex.rsplit("_", 2)[-1][:-4]
        img = Image.open(tex)
        if kind == "opacity_color":
            img.convert("RGBA").resize((size // 2 * 1, size // 2), Image.LANCZOS).save(f"{out}/hair.png")
        elif kind.endswith("_color"):
            img.convert("RGB").resize((size, size), Image.LANCZOS).save(f"{out}/{kind[:4]}.jpg", quality=88)
        elif size == 1024:
            img.convert("RGB").resize((512, 512), Image.LANCZOS).save(f"{out}/{kind[:4]}_normal.png")


def noise(n, cells):
    """Tileable value noise in 0..1."""
    g = rng.random((cells, cells))
    x = np.arange(n) * cells / n
    i, f = x.astype(int), x % 1
    f = f * f * (3 - 2 * f)
    a, b = g[i % cells], g[(i + 1) % cells]
    rows = a * (1 - f[:, None]) + b * f[:, None]
    return rows[:, i % cells] * (1 - f) + rows[:, (i + 1) % cells] * f


def fbm(n, cells=4, octaves=5):
    total = sum(noise(n, cells * 2 ** o) * 0.5 ** o for o in range(octaves))
    return total / (2 - 0.5 ** (octaves - 1))


def save(name, rgb):
    Image.fromarray(np.clip(rgb * 255, 0, 255).astype(np.uint8)).save(f"{OUT}/textures/{name}.png")


def normal_map(name, height, strength):
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * strength
    dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * strength
    n = np.dstack([-dx, dy, np.ones_like(dx)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    save(name, n * 0.5 + 0.5)


def gray(v):
    return np.dstack([v, v, v])


N = 512
yy, xx = np.mgrid[0:N, 0:N]
# Asphalt: aggregate speckle, patches and cracks.
speck = noise(N, 256)
cracks = np.clip(1 - np.abs(fbm(N, 5) - 0.5) * 90, 0, 1) * (fbm(N, 3) > 0.52)
asphalt = 0.62 + (speck - 0.5) * 0.45 + (fbm(N, 3) - 0.5) * 0.35 - cracks * 0.3
save("asphalt", gray(asphalt))
normal_map("asphalt_n", speck - cracks, 1.5)
# Sidewalk pavers: 4x4 slabs per tile.
joint = ((xx % 128) < 3) | ((yy % 128) < 3)
slab = rng.random((4, 4))[yy // 128, xx // 128]
walk = 0.78 + (slab - 0.5) * 0.14 + (fbm(N, 16) - 0.5) * 0.25 - joint * 0.3
save("sidewalk", gray(walk))
normal_map("sidewalk_n", (~joint) * 1.0 + noise(N, 128) * 0.25, 1.2)
# Brick, running bond.
row = yy // 32
bx = (xx + (row % 2) * 40) % N
mortar = ((yy % 32) < 4) | ((bx % 80) < 4)
tone = rng.random((16, 13))[row, np.minimum(bx // 80, 12)]
brick = np.dstack([0.95 + tone * 0.05, 0.72 + tone * 0.2, 0.62 + tone * 0.2]) * (0.72 + fbm(N, 32)[..., None] * 0.4)
brick[mortar] = 0.9
save("brick", brick)
save("concrete", gray(0.82 + (fbm(N, 4, 6) - 0.5) * 0.35 - (((yy % 256) < 2) | ((xx % 256) < 2)) * 0.15))
grain = noise(N, 8) * 3 + xx / N * 40
plank = rng.random(16)[xx // 32]
save("wood", gray(0.7 + np.sin(grain * 6) * 0.07 + (plank - 0.5) * 0.3 - ((xx % 32) < 2) * 0.35))
save("metal", gray(0.78 + np.sin(xx / N * 2 * np.pi * 24) * 0.16 + (fbm(N, 4) - 0.5) * 0.2))
save("grass", np.dstack([fbm(N, 8), fbm(N, 16), fbm(N, 8)]) * [0.18, 0.3, 0.1] + [0.17, 0.27, 0.07] + (noise(N, 256)[..., None] - 0.5) * 0.18)
save("sand", gray(0.86 + (noise(N, 256) - 0.5) * 0.18 + (fbm(N, 6) - 0.5) * 0.2))
# Leaf cluster with alpha, used on tree cards. White-ish so vertex color tints the species.
leaves = Image.new("RGBA", (256, 256), (180, 190, 170, 0))
draw = ImageDraw.Draw(leaves)
for _ in range(230):
    r, a = 105 * np.sqrt(rng.random()), rng.random() * 6.283
    cx, cy = 128 + r * np.cos(a), 128 + r * np.sin(a)
    t, s = rng.random() * 6.283, 9 + rng.random() * 9
    pts = [(cx + np.cos(t) * s, cy + np.sin(t) * s), (cx - np.sin(t) * s * 0.45, cy + np.cos(t) * s * 0.45),
           (cx - np.cos(t) * s, cy - np.sin(t) * s), (cx + np.sin(t) * s * 0.45, cy - np.cos(t) * s * 0.45)]
    v = int(150 + rng.random() * 105)
    draw.polygon(pts, fill=(v, v, int(v * 0.9), 255))
    draw.line([pts[0], pts[2]], fill=(int(v * 0.75),) * 3 + (255,), width=1)
leaves.save(f"{OUT}/textures/leaves.png")
Image.new("RGB", (256, 256), (16, 32, 52)).save(f"{OUT}/textures/icon.png")
icon = Image.open(f"{OUT}/textures/icon.png")
draw = ImageDraw.Draw(icon)
draw.ellipse([150, 36, 214, 100], fill=(255, 170, 60))
for x, h in [(30, 90), (78, 140), (132, 110)]:
    draw.rectangle([x, 200 - h, x + 40, 200], fill=(230, 235, 240))
draw.rectangle([0, 200, 256, 256], fill=(30, 130, 160))
icon.save(f"{OUT}/textures/icon.png")

# Audio, synthesized (22.05 kHz mono).
SR = 22050


def t(sec):
    return np.arange(int(sec * SR)) / SR


def lowpass(x, k):
    """Cheap circular low-pass through the FFT, so loops stay seamless."""
    f = np.fft.rfftfreq(len(x), 1 / SR)
    return np.fft.irfft(np.fft.rfft(x) / (1 + (f / k) ** 2), len(x))


def wav(name, x, peak=0.8):
    x = x / (np.abs(x).max() + 1e-9) * peak
    with wave.open(f"{OUT}/audio/{name}.wav", "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())


x = t(2)
wav("engine", sum(np.sin(2 * np.pi * 45 * h * x + h) / h for h in range(1, 9)) * (1 + 0.3 * np.sin(2 * np.pi * 22.5 * x))
    + lowpass(rng.standard_normal(len(x)), 400) * 3)
x = t(8)
wav("city", lowpass(rng.standard_normal(len(x)), 180) * (1 + 0.35 * np.sin(2 * np.pi * x / 8) + 0.2 * np.sin(2 * np.pi * 3 * x / 8)), 0.5)
x = t(6)
birds = np.zeros(len(x))
for _ in range(16):
    s, d, f0 = rng.random() * 5.6, 0.05 + rng.random() * 0.12, 2500 + rng.random() * 2500
    u = t(d)
    i = int(s * SR)
    birds[i:i + len(u)] += np.sin(2 * np.pi * (f0 * u + 9000 * u * u * rng.choice([-1, 1]))) * np.sin(np.pi * u / d) ** 2
wav("birds", birds, 0.6)
# Murmur: several syllable-modulated noise bands, unintelligible on purpose.
x = t(6)
murmur = np.zeros(len(x))
for k in range(8):
    voice = lowpass(rng.standard_normal(len(x)), 350 + k * 90) - lowpass(rng.standard_normal(len(x)), 120)
    env = np.clip(np.sin(2 * np.pi * (rng.integers(12, 30) / 6) * x + k) , 0, 1) * np.clip(np.sin(2 * np.pi * (rng.integers(1, 5) / 6) * x + k * 2), 0, 1)
    murmur += voice * env
wav("crowd", murmur, 0.6)
x = t(0.12)
wav("step", lowpass(rng.standard_normal(len(x)), 900) * np.exp(-x * 45), 0.7)
x = t(0.7)
wav("door", np.sin(2 * np.pi * (180 * x + 60 * x * x)) * np.exp(-x * 9) * (x < 0.3) +
    lowpass(rng.standard_normal(len(x)), 700) * np.exp(-((x - 0.42) * 30) ** 2) * 3)
