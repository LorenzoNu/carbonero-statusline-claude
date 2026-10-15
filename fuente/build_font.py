"""Arma la fuente "Penarol Icons" para la status line de Claude Code.

Es una fuente a color (COLR/CPAL v0): cada ícono es una pila de capas, cada capa un
color y una grilla de píxeles con cobertura 0..1. Cada píxel se emite como un
rectángulo alineado a la grilla real de la terminal, así se ve nítido. Una cobertura
parcial se dibuja como una franja de ancho completo y alto parcial, que el
rasterizador convierte en el mismo tono intermedio (antialiasing hecho a mano).

Los glifos a color se dibujan como imágenes, sin antialiasing por subpíxeles, así que
no aparecen bordes rojos y verdes aunque el sistema lo tenga activado. Las terminales
sin soporte de color usan el glifo base, la silueta en un solo color.

Grilla medida en Tilix con JetBrains Mono 12 a 96 dpi: celda de 10 x 22 px, 1 px =
62.5/1000 em (125 unidades de esta fuente), y la fila r de la celda (0 = arriba) ocupa y = (16-r)..(17-r) px.
Todos los íconos se apoyan en la fila 20. Si cambiás la fuente o el tamaño de la
terminal, hay que volver a medirla.

Uso (desde cualquier carpeta; regenera ../fonts/PenarolIcons.otf a partir de imagenes/):
    uv run --no-project --with fonttools --with pillow python -I fuente/build_font.py [PREVIEW.png]
"""
import math
import sys
from pathlib import Path

from fontTools.fontBuilder import FontBuilder
from fontTools.pens.t2CharStringPen import T2CharStringPen
from PIL import Image, ImageDraw, ImageFilter, ImageFont

UPM = 2000  # con 2000 unidades por em, 1 px = 125 unidades: coordenadas enteras, bordes exactos
PX = 125
CELL_W, CELL_H, BASE_ROW = 10, 22, 16  # px; BASE_ROW = última fila sobre la línea base
BOTTOM_ROW = 20  # fila donde se apoyan todos los íconos
ADVANCE = 1200  # avance de JetBrains Mono (600/1000 em)
SS = 16  # sobremuestreo para dibujar y reducir

# Colores: el dorado sale del PNG del escudo; el plateado es el de la status line anterior.
NEGRO = (0, 0, 0)
DORADO = (254, 213, 51)
PLATA = (200, 200, 210)
MADERA = (122, 78, 45)
ORO_COPA = (230, 180, 40)

# Letras góticas: se sacan de la Fraktur negrita de Noto Sans Math (la fuente que la
# terminal usaba para 𝕬..𝖟) y se encajan en la celda. Van en U+100100 en adelante:
# A..Z y después a..z.
NOTO_MATH = "/usr/share/fonts/truetype/noto/NotoSansMath-Regular.ttf"
GOTHIC_CP = 0x100100
FONT_PX = 16  # JetBrains Mono 12 a 96 dpi
GOTHIC_PX = 18  # un poco más grandes que el texto: llenan mejor la celda y se leen mejor

# Números góticos: Unicode no tiene dígitos Fraktur, así que salen de UnifrakturCook Bold
# (blackletter de verdad, en negrita, OFL, guardada en fuentes/).
# Van en U+100134 (0..9) y U+10013E (".").
UNIFRAKTUR = Path(__file__).resolve().parent / "fuentes" / "UnifrakturCook-Bold.ttf"
GOTHIC_DIGIT_CP = 0x100134
GOTHIC_DOT_CP = 0x10013E
DIGIT_PX = 18  # alto parejo con las mayúsculas góticas
DIGIT_BOLD = 0.0  # px de engrosado extra; UnifrakturCook ya es negrita


def downsample(mask):
    """Imagen 'L' sobremuestreada -> lista de filas con cobertura 0..1 por píxel. Lo que
    queda casi lleno o casi vacío se redondea, para no teñir los bordes de 1 px."""
    w, h = mask.width // SS, mask.height // SS
    small = mask.resize((w, h), Image.BOX)
    snap = lambda c: 1.0 if c > 0.94 else 0.0 if c < 0.06 else c
    return [[snap(small.getpixel((x, y)) / 255) for x in range(w)] for y in range(h)]


def rect_mask(size, boxes):
    """Máscara sobremuestreada con rectángulos dados en píxeles (x0, y0, x1, y1)."""
    m = Image.new("L", size, 0)
    d = ImageDraw.Draw(m)
    for x0, y0, x1, y1 in boxes:
        d.rectangle([x0 * SS, y0 * SS, x1 * SS - 1, y1 * SS - 1], fill=255)
    return m


def penarol(path, w=15, h=20, stars=((4, (3, 5, 7, 9, 11)), (6, (2, 4, 6, 8, 10, 12))),
            stripes_from=8, stripe_x=(2, 5, 8, 11), margin=1):
    """Escudo de Peñarol: campo negro con la silueta del PNG (puntas arriba, pico al
    centro, punta abajo) y encima 11 estrellas y 4 franjas doradas puestas a mano en la
    grilla. Las filas siguen las proporciones del original (512 px de alto): estrellas a
    105 y 150 px, franjas desde 195 px. Las franjas de 2 px con 1 px de negro entre medio
    son lo más cerca de su ancho real (1.6 px cada una) que se puede sin desenfocarlas."""
    im = Image.open(path).convert("RGBA")
    alpha = im.getchannel("A")
    shape = alpha.crop(alpha.getbbox()).resize((w * SS, h * SS), Image.LANCZOS)
    # Margen alrededor: MinFilter repite el borde de la imagen y no erosionaría los lados.
    padded = Image.new("L", ((w + 2) * SS, (h + 2) * SS), 0)
    padded.paste(shape.point(lambda a: 255 if a > 127 else 0), (SS, SS))
    unpad = lambda m: m.crop((SS, SS, (w + 1) * SS, (h + 1) * SS))
    field = unpad(padded)
    # MinFilter(k) erosiona (k-1)/2 px de sobremuestreo: 2*SS+1 = 1 px real.
    inner = unpad(padded.filter(ImageFilter.MinFilter(2 * margin * SS + 1)))
    marks = rect_mask(field.size, [(c, y, c + 1, y + 1) for y, cols in stars for c in cols]
                      + [(x0, stripes_from, x0 + 2, h) for x0 in stripe_x])
    gold = Image.new("L", field.size, 0)
    gold.paste(marks, mask=inner)  # las franjas no llegan al borde, como en el original
    return [(downsample(field), NEGRO), (downsample(gold), DORADO)]


# Copa uruguaya de 1 celda, píxel por píxel, con las proporciones medidas en la foto
# (sin cintas: 304 x 498 px -> 9 x 15). '#' plata, ':' plata en el borde (media
# cobertura), '+' madera, '.' vacío. Remate, tapa, cuerpo con asas que salen del borde
# hacia afuera, bajan y vuelven a unirse al cuerpo, tallo, pie y base de madera con placa.
URUGUAYO_CHICO = """
....:....
...###...
..:###:..
##:###:##
#.#####.#
.:#####:.
..:###:..
...:#:...
....#....
...###...
..:###:..
..+###+..
..+###+..
..+++++..
..+++++..
"""


def from_ascii(art, inks):
    """Arte ASCII -> capas. `inks` mapea cada carácter a (color, cobertura)."""
    rows = art.strip().splitlines()
    colors = list(dict.fromkeys(color for color, _ in inks.values()))
    return [([[inks[ch][1] if ch in inks and inks[ch][0] == color else 0.0 for ch in row] for row in rows], color)
            for color in colors]


def from_image(path, h_px, max_w_px, color):
    """Silueta del PNG reducida a la grilla, con el corrimiento horizontal más nítido."""
    im = Image.open(path).convert("RGBA")
    alpha = im.getchannel("A").point(lambda a: 255 if a > 60 else 0)
    alpha = alpha.crop(alpha.getbbox())
    best = None
    for scale in (1.0, 0.97, 0.94, 0.91):
        hh = h_px * scale
        ww = alpha.width * hh / alpha.height
        if ww > max_w_px:
            ww, hh = max_w_px, max_w_px * alpha.height / alpha.width
        for shift in (0, 0.25, 0.5, 0.75):
            W, H = int(ww + shift + 0.999) + 1, round(hh)
            canvas = Image.new("L", (W * SS, H * SS), 0)
            canvas.paste(alpha.resize((round(ww * SS), H * SS), Image.LANCZOS), (round(shift * SS), 0))
            grid = downsample(canvas)
            blur = sum(c * (1 - c) for r in grid for c in r) / max(1, sum(c for r in grid for c in r))
            if best is None or blur < best[0] - 0.01:
                best = (blur, grid)
        if best and best[0] < 0.12:
            break
    return [(trim(best[1]), color)]


def trim(grid):
    cols = [x for x in range(len(grid[0])) if any(r[x] > 0.02 for r in grid)]
    return [r[cols[0] : cols[-1] + 1] for r in grid]


def union(layers):
    """Cobertura combinada de todas las capas: el glifo base, en un solo color."""
    grids = [g for g, _ in layers]
    return [[1 - math.prod(1 - g[r][x] for g in grids) for x in range(len(grids[0][0]))]
            for r in range(len(grids[0]))]


def glyph(grid, cells, top_row=None):
    """Grilla -> charstring, centrada en `cells` celdas. Sin `top_row`, se apoya en BOTTOM_ROW."""
    w = len(grid[0])
    if top_row is None:
        top_row = BOTTOM_ROW + 1 - len(grid)
    x0 = (cells * CELL_W - w) // 2
    pen = T2CharStringPen(ADVANCE, None)

    def rect(xa, xb, yb, yt):
        pen.moveTo((xa, yb)); pen.lineTo((xb, yb)); pen.lineTo((xb, yt)); pen.lineTo((xa, yt)); pen.closePath()

    for r, row in enumerate(grid):
        yb = (BASE_ROW - (top_row + r)) * PX
        x = 0
        while x < w:
            c = row[x]
            if c >= 0.97:  # junta los píxeles llenos contiguos en un solo rectángulo
                x1 = x
                while x1 < w and row[x1] >= 0.97:
                    x1 += 1
                rect((x0 + x) * PX, (x0 + x1) * PX, yb, yb + PX)
                x = x1
                continue
            if c > 0.06:
                rect((x0 + x) * PX, (x0 + x + 1) * PX, yb, yb + round(c * PX))
            x += 1
    return pen.getCharString()


def fraktur(ch, cells, max_w, size=GOTHIC_PX, align="center", font_path=NOTO_MATH, bold=0.0):
    """Carácter gótico de `font_path`, con la línea base en su lugar y comprimido a lo
    ancho solo si no entra en `max_w` px. Devuelve la celda entera (`cells` x 22 px).
    Las mayúsculas van en 2 celdas, pegadas a la derecha para quedar junto a la letra
    que sigue; las minúsculas y los números en 1, centrados. `bold` engrosa el trazo
    esa cantidad de px."""
    font = ImageFont.truetype(str(font_path), round(size * SS))
    m = Image.new("L", ((cells * CELL_W + 8) * SS, CELL_H * SS), 0)
    ImageDraw.Draw(m).text((4 * SS, (BASE_ROW + 1) * SS), ch, font=font, anchor="ls", fill=255)
    if bold:
        m = m.filter(ImageFilter.MaxFilter(2 * round(bold * SS / 2) + 1))
    x0, _, x1, _ = m.getbbox()
    ink = m.crop((x0, 0, x1, CELL_H * SS))
    if ink.width > max_w * SS:
        ink = ink.resize((max_w * SS, ink.height), Image.LANCZOS)
    W = cells * CELL_W
    canvas = Image.new("L", (W * SS, CELL_H * SS), 0)
    x = W * SS - ink.width - SS // 2 if align == "right" else (W * SS - ink.width) // 2
    canvas.paste(ink, (x, 0))
    return downsample(canvas)


def letters(size=GOTHIC_PX):
    """(codepoint, nombre, grilla, celdas) de las letras góticas."""
    out = []
    for i, ch in enumerate("ABCDEFGHIJKLMNOPQRSTUVWXYZ"):
        out.append((GOTHIC_CP + i, f"goth.{ch}", fraktur(chr(0x1D56C + i), 2, 19, size, "right"), 2))
    for i, ch in enumerate("abcdefghijklmnopqrstuvwxyz"):
        out.append((GOTHIC_CP + 26 + i, f"goth.{ch}.lc", fraktur(chr(0x1D586 + i), 1, 10, size), 1))
    return out


def digits(size=DIGIT_PX, bold=DIGIT_BOLD):
    """(codepoint, nombre, grilla, celdas) de los números góticos y el punto, 1 celda cada uno."""
    out = [(GOTHIC_DIGIT_CP + d, f"goth.{d}", fraktur(str(d), 1, 10, size, font_path=UNIFRAKTUR, bold=bold), 1)
           for d in range(10)]
    out.append((GOTHIC_DOT_CP, "goth.period", fraktur(".", 1, 10, size, font_path=UNIFRAKTUR, bold=bold), 1))
    return out


def icons(img_dir):
    """(codepoint, nombre, capas de abajo hacia arriba, celdas)."""
    d = Path(img_dir)
    return [
        (0x100000, "penarol", penarol(d / "penarol-escudo.png"), 2),
        (0x100001, "libertadores", from_image(d / "libertadores-trofeo.png", 20, 9, PLATA), 1),
        (0x100002, "intercontinental", from_image(d / "intercontinental-trofeo.png", 20, 9, PLATA), 1),
        (0x100004, "mundial", from_image(d / "copa-mundial-trofeo.png", 20, 9, ORO_COPA), 1),
        (0x100005, "uruguayo_chico",
         from_ascii(URUGUAYO_CHICO, {"#": (PLATA, 1.0), ":": (PLATA, 0.55), "+": (MADERA, 1.0)}), 1),
    ]


def preview(items, out, zoom=10, bg=(40, 44, 52)):
    """Los íconos tal como deberían verse (capas sobre el fondo de la terminal), ampliados."""
    tiles = []
    for _, _, layers, cells in items:
        t = Image.new("RGB", (cells * CELL_W, CELL_H), bg)
        for grid, color in layers:
            x0, top = (cells * CELL_W - len(grid[0])) // 2, BOTTOM_ROW + 1 - len(grid)
            for r, row in enumerate(grid):
                for x, c in enumerate(row):
                    if c:
                        under = t.getpixel((x0 + x, top + r))
                        t.putpixel((x0 + x, top + r), tuple(round(u + c * (f - u)) for u, f in zip(under, color)))
        tiles.append(t.resize((t.width * zoom, t.height * zoom), Image.NEAREST))
    sheet = Image.new("RGB", (sum(t.width for t in tiles) + 10 * len(tiles), tiles[0].height), (70, 70, 70))
    x = 0
    for t in tiles:
        sheet.paste(t, (x, 0)); x += t.width + 10
    sheet.save(out)


def main(preview_png=None):
    here = Path(__file__).resolve().parent
    img_dir, out = here / "imagenes", here.parent / "fonts" / "PenarolIcons.otf"
    items = icons(img_dir)
    blank = lambda: T2CharStringPen(ADVANCE, None).getCharString()
    charstrings = {".notdef": blank(), "space": blank()}
    cmap, colr, palette = {0x20: "space"}, {}, []
    for cp, name, layers, cells in items:
        charstrings[name] = glyph(union(layers), cells)
        colr[name] = []
        for i, (grid, color) in enumerate(layers):
            charstrings[f"{name}.c{i}"] = glyph(grid, cells)
            if color not in palette:
                palette.append(color)
            colr[name].append((f"{name}.c{i}", palette.index(color)))
        cmap[cp] = name
        size = f"{len(layers[0][0][0])}x{len(layers[0][0])}"
        print(f"U+{cp:X}  {name:17} {size} px, {cells} celda(s), {len(layers)} capa(s)")

    for cp, name, grid, cells in letters() + digits():  # un solo color: toman el de la status line
        charstrings[name] = glyph(grid, cells, top_row=0)
        cmap[cp] = name
    print(f"U+{GOTHIC_CP:X}..U+{GOTHIC_CP + 51:X}  letras góticas A..Z a..z")
    print(f"U+{GOTHIC_DIGIT_CP:X}..U+{GOTHIC_DOT_CP:X}  números góticos 0..9 y punto")

    order = list(charstrings)
    fb = FontBuilder(UPM, isTTF=False)
    fb.setupGlyphOrder(order)
    fb.setupCharacterMap(cmap)
    fb.setupCFF("PenarolIcons-Regular", {"FullName": "Penarol Icons"}, charstrings, {})
    fb.setupHorizontalMetrics({g: (ADVANCE, 0) for g in order})
    fb.setupHorizontalHeader(ascent=2040, descent=-600)
    fb.setupNameTable({"familyName": "Penarol Icons", "styleName": "Regular"})
    fb.setupOS2(sTypoAscender=2040, sTypoDescender=-600, usWinAscent=2330, usWinDescent=800)
    fb.setupPost(isFixedPitch=1)
    fb.setupCOLR(colr, version=0)
    fb.setupCPAL([[(r / 255, g / 255, b / 255, 1.0) for r, g, b in palette]])
    fb.save(out)
    print("->", out)
    if preview_png:
        preview(items, preview_png)


if __name__ == "__main__":
    main(*sys.argv[1:])
