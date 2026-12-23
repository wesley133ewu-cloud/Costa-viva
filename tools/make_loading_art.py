"""Turns game screenshots into the illustrated loading panels: flat colours and ink lines."""
import sys
from PIL import Image, ImageChops, ImageEnhance, ImageFilter, ImageOps

# panel name -> (width, height) on screen
PANELS = {"load_1": (520, 700), "load_2": (720, 350), "load_3": (720, 350)}

for shot, (name, size) in zip(sys.argv[1:], PANELS.items()):
    art = ImageOps.fit(Image.open(shot).convert("RGB"), size)
    art = ImageEnhance.Color(art.filter(ImageFilter.MedianFilter(5))).enhance(1.35)
    art = ImageOps.posterize(ImageEnhance.Contrast(art).enhance(1.15), 4)
    edges = art.convert("L").filter(ImageFilter.FIND_EDGES).point(lambda v: 40 if v > 45 else 255)
    ImageChops.multiply(art, edges.convert("RGB")).save(f"assets/ui/{name}.jpg", quality=88)
