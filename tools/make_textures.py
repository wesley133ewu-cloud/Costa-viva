"""Paints the city's original low-resolution textures. Run: python3 tools/make_textures.py"""
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

rng = np.random.default_rng(2004)
OUT = 'assets/textures/'


def noise(size, cells):
    """Tileable value noise in -1..1."""
    small = rng.uniform(-1, 1, (cells, cells))
    tiled = Image.fromarray(np.tile(small, (3, 3)).astype(np.float32), 'F')
    return np.array(tiled.resize((size * 3, size * 3), Image.BICUBIC))[size:size * 2, size:size * 2]


def grain(color, size=128, speck=10, blot=14):
    value = noise(size, 6) * blot + noise(size, 24) * blot * .6 + rng.normal(0, speck, (size, size))
    return np.clip(np.array(color)[None, None, :] + value[..., None], 0, 255).astype(np.uint8)


def image(color, **kw):
    return Image.fromarray(grain(color, **kw)).convert('RGB')


def save(img, name):
    img.save(OUT + name + '.png', optimize=True)


def cracks(img, count, color):
    d = ImageDraw.Draw(img)
    for _ in range(count):
        p = rng.uniform(0, img.width, 2)
        for _ in range(7):
            q = p + rng.uniform(-9, 9, 2)
            d.line([tuple(p), tuple(q)], fill=color)
            p = q


asphalt = image((74, 72, 70), speck=9, blot=7); cracks(asphalt, 3, (48, 46, 45)); save(asphalt, 'asphalt')
walk = image((158, 150, 136), blot=10); d = ImageDraw.Draw(walk)
for v in (0, 64):
    d.line([(0, v), (128, v)], fill=(112, 106, 96), width=2); d.line([(v, 0), (v, 128)], fill=(112, 106, 96), width=2)
cracks(walk, 4, (118, 110, 100)); save(walk, 'sidewalk')
save(image((96, 112, 52), speck=14, blot=20), 'grass')
save(image((150, 118, 78), speck=10, blot=18), 'dirt')
save(image((206, 180, 130), speck=8, blot=10), 'sand')
save(image((222, 218, 208), speck=6, blot=12), 'stucco')

brick = image((150, 80, 58), blot=16); d = ImageDraw.Draw(brick)
for row in range(9):
    y = row * 16
    d.line([(0, y), (128, y)], fill=(184, 164, 140), width=2)
    for x in range((row % 2) * 16, 129, 32):
        d.line([(x, y), (x, y + 16)], fill=(184, 164, 140), width=2)
save(brick, 'brick')

roof = image((168, 160, 154), blot=14); d = ImageDraw.Draw(roof)
for row in range(9):
    y = row * 14
    d.line([(0, y), (128, y)], fill=(96, 90, 86), width=3)
    for x in range((row % 2) * 9, 129, 18):
        d.line([(x, y), (x, y + 14)], fill=(118, 112, 106))
save(roof, 'roof')


def wall(name, base, draw):
    """One wall tile: 4 m wide, 3.2 m tall."""
    img = image(base, speck=6, blot=10)
    draw(ImageDraw.Draw(img))
    save(img.filter(ImageFilter.GaussianBlur(.4)), name)


def window(d, x0, y0, x1, y1, bars=False):
    d.rectangle([x0 - 4, y0 - 4, x1 + 4, y1 + 4], fill=(236, 232, 220))
    d.rectangle([x0, y0, x1, y1], fill=(52, 66, 78))
    d.polygon([(x0, y1), (x0, y0 + 18), (x1 - 14, y0), (x1, y0), (x1, y0 + 6)], fill=(86, 106, 118))
    d.line([((x0 + x1) // 2, y0), ((x0 + x1) // 2, y1)], fill=(236, 232, 220), width=3)
    d.line([(x0, (y0 + y1) // 2), (x1, (y0 + y1) // 2)], fill=(236, 232, 220), width=2)
    d.rectangle([x0 - 6, y1 + 4, x1 + 6, y1 + 9], fill=(150, 144, 132))
    if bars:
        for x in range(x0, x1 + 1, 9):
            d.line([(x, y0 - 2), (x, y1 + 2)], fill=(30, 30, 30), width=2)


def door(d):
    d.rectangle([43, 34, 85, 127], fill=(232, 228, 216))
    d.rectangle([48, 39, 80, 127], fill=(104, 62, 40))
    for y in (46, 74, 100):
        d.rectangle([53, y, 75, y + 20], outline=(72, 42, 28), width=2)
    d.ellipse([72, 84, 77, 89], fill=(196, 170, 90))


def shop(d):
    d.rectangle([0, 6, 127, 30], fill=(70, 66, 62))
    d.rectangle([6, 36, 121, 116], fill=(44, 58, 68))
    d.polygon([(8, 114), (8, 80), (60, 38), (80, 38)], fill=(74, 94, 106))
    for x in (6, 44, 84, 121):
        d.line([(x, 36), (x, 116)], fill=(190, 186, 176), width=3)
    d.rectangle([0, 117, 127, 127], fill=(100, 94, 84))


def office(d):
    for x in range(0, 128, 32):
        for y in (14, 78):
            d.rectangle([x + 4, y, x + 28, y + 46], fill=(58, 82, 100))
            d.polygon([(x + 4, y + 46), (x + 4, y + 24), (x + 24, y), (x + 28, y)], fill=(96, 124, 140))


wall('wall_window', (222, 218, 208), lambda d: window(d, 40, 34, 88, 92))
wall('wall_bars', (222, 218, 208), lambda d: window(d, 40, 34, 88, 92, True))
wall('wall_door', (222, 218, 208), door)
wall('wall_shop', (214, 208, 196), shop)
wall('wall_office', (196, 190, 178), office)

fence = image((138, 102, 70), blot=16); d = ImageDraw.Draw(fence)
for x in range(0, 128, 16):
    d.line([(x, 0), (x, 128)], fill=(70, 50, 34), width=2)
save(fence, 'fence')


def cutout(name, draw, size=128):
    img = Image.new('RGBA', (size, size), (0, 0, 0, 0))
    draw(ImageDraw.Draw(img))
    save(img, name)


def frond(d):
    d.line([(0, 64), (126, 64)], fill=(92, 98, 40, 255), width=4)
    for x in range(4, 122, 7):
        reach = 46 * np.sin(np.pi * (x + 8) / 140)
        for side in (-1, 1):
            shade = int(rng.integers(-18, 18))
            d.polygon([(x, 64), (x + 8, 64), (x + 18, 64 + side * reach)],
                      fill=(70 + shade, 112 + shade, 38, 255))


def leaves(d):
    for _ in range(520):
        r, a = 58 * np.sqrt(rng.uniform()), rng.uniform(0, 6.283)
        x, y = 64 + r * np.cos(a), 64 + r * np.sin(a) * .85
        shade = int(rng.integers(-26, 26) - y * .2 + 14)
        d.ellipse([x - 6, y - 4, x + 6, y + 4], fill=(72 + shade, 104 + shade, 40, 255))


cutout('frond', frond)
cutout('leaves', leaves)


bark = image((142, 110, 84), blot=16); d = ImageDraw.Draw(bark)
for y in range(0, 128, 12):
    d.line([(0, y), (128, y)], fill=(86, 64, 48), width=4)
save(bark, 'bark')

rock = image((134, 120, 100), speck=14, blot=28); cracks(rock, 16, (86, 76, 62)); save(rock, 'rock')


def pine(d):
    for tier in range(11):
        y = 4 + tier * 11
        half = 10 + tier * 4.6
        for x in np.arange(64 - half, 64 + half, 6):
            shade = int(rng.integers(-12, 12))
            d.polygon([(64, y), (x, y + 17), (x + 9, y + 12)], fill=(46 + shade, 80 + shade, 40, 255))


def blossom(d):
    for _ in range(430):
        r, a = 58 * np.sqrt(rng.uniform()), rng.uniform(0, 6.283)
        x, y = 64 + r * np.cos(a), 64 + r * np.sin(a) * .85
        shade = int(rng.integers(-24, 24) - y * .2 + 14)
        d.ellipse([x - 5, y - 4, x + 5, y + 4], fill=(196 + shade, 112 + shade, 160 + shade, 255))


def bush(d):
    for _ in range(46):
        x = rng.uniform(4, 124)
        shade = int(rng.integers(-20, 20))
        d.polygon([(58, 128), (70, 128), (x, rng.uniform(8, 70) + abs(x - 64) * .6)],
                  fill=(84 + shade, 118 + shade, 58, 255))


def chain(d):
    for x in range(-128, 256, 12):
        d.line([(x, 0), (x + 128, 128)], fill=(150, 154, 156, 255), width=2)
        d.line([(x, 0), (x - 128, 128)], fill=(150, 154, 156, 255), width=2)
    d.rectangle([0, 0, 127, 5], fill=(120, 122, 124, 255))
    d.rectangle([0, 0, 4, 127], fill=(120, 122, 124, 255))


cutout('pine', pine)
cutout('blossom', blossom)
cutout('bush', bush)
cutout('chain', chain)
