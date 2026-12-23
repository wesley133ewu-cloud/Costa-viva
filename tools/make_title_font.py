# Blackletter title font: KaTeX Fraktur (SIL OFL) plus the Portuguese accents it lacks.
# A modified OFL font must not keep the reserved name, so it is renamed.
import sys
from fontTools.ttLib import TTFont
from fontTools.pens.ttGlyphPen import TTGlyphPen

font = TTFont(sys.argv[1])
glyphs, cmap = font.getGlyphSet(), font.getBestCmap()
glyf, hmtx = font["glyf"], font["hmtx"]
MARKS = {  # outlines around x=0, baseline of the mark at y=0 (clockwise)
    "tilde": [(-150, 0), (-110, 90), (-50, 110), (50, 60), (110, 70), (150, 110), (110, 20), (50, 0), (-50, 50), (-110, 40)],
    "acute": [(-70, 0), (30, 150), (120, 120), (-20, 0)],
    "circ": [(-140, 0), (0, 130), (140, 0), (70, 0), (0, 60), (-70, 0)],
    "cedilla": [(-30, 0), (40, 0), (20, -50), (80, -90), (60, -160), (-70, -190), (-60, -140), (20, -130), (30, -100), (-40, -60)],
}
ADD = {"ã": "a tilde", "õ": "o tilde", "á": "a acute", "é": "e acute", "í": "i acute", "ó": "o acute", "ú": "u acute",
       "â": "a circ", "ê": "e circ", "ô": "o circ", "ç": "c cedilla", "Ã": "A tilde", "Õ": "O tilde", "Á": "A acute",
       "É": "E acute", "Í": "I acute", "Ó": "O acute", "Ç": "C cedilla"}
order = font.getGlyphOrder()
for char, spec in ADD.items():
    base, mark = spec.split()
    source = cmap[ord(base)]
    width = hmtx[source][0]
    glyf[source].recalcBounds(glyf)
    top = 0 if mark == "cedilla" else glyf[source].yMax + 40
    pen = TTGlyphPen(glyphs)
    glyphs[source].draw(pen)
    points = [(x + width // 2, y + top) for x, y in MARKS[mark]]
    pen.moveTo(points[0])
    for point in points[1:]:
        pen.lineTo(point)
    pen.closePath()
    name = "uni%04X" % ord(char)
    order.append(name)
    glyf[name] = pen.glyph()
    hmtx[name] = (width, hmtx[source][1])
    for table in font["cmap"].tables:
        if table.isUnicode():
            table.cmap[ord(char)] = name
font.setGlyphOrder(order)
for record in font["name"].names:
    if record.nameID in (1, 3, 4, 6):
        record.string = "CostaTitle"
font.save(sys.argv[2])
