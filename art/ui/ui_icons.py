"""Íconos del menú (estilo del juego: contorno oscuro grueso, brillo, chispa)."""
import math
from PIL import Image, ImageDraw
from base import *  # SS, W, OUT, C, new, fin, OW, star_pts, sparkle, coin, iso, egg_shape, icon_egg

def shadow(d, y=0.86, w=0.3):
    d.ellipse([W*(0.5-w), W*y, W*(0.5+w), W*(y+0.09)], fill=(0, 0, 0, 70))

def shade(col, k):
    c = C(col) if isinstance(col, str) else col
    return tuple(max(0, min(255, int(v*k))) for v in c[:3]) + (255,)

def rrect(d, box, r, fill, outline=OUT, width=OW):
    d.rounded_rectangle(box, radius=r, fill=fill, outline=outline, width=width)

# ---------- dado (Suerte) ----------
def i_dice():
    im, d = new(); shadow(d)
    s = W*0.31; cx = W/2; cy = W*0.36; h = W*0.36
    T, L, R = iso(d, cx, cy, s, h, C("#ff6b7d"), C("#e0344d"), C("#b91f38"))
    pip = W*0.035
    def dot(x, y, sq=1.0):
        d.ellipse([x-pip, y-pip*sq, x+pip, y+pip*sq], fill=(255, 255, 255, 255))
    # cara de arriba: 1 punto
    dot(cx, cy, 0.6)
    # izquierda: 2 puntos
    dot(cx-s*0.7, cy+h*0.25); dot(cx-s*0.3, cy+s*0.4+h*0.6)
    # derecha: 3 puntos
    for k in range(3):
        dot(cx+s*0.25+s*0.25*k, cy+s*0.42+h*0.2+h*0.25*k - s*0.14*k)
    # brillo
    d.polygon([(cx-s*0.55, cy-s*0.12), (cx-s*0.15, cy-s*0.34), (cx-s*0.05, cy-s*0.28), (cx-s*0.45, cy-s*0.05)], fill=(255, 255, 255, 150))
    # trébol pequeño
    tx, ty, tr = W*0.8, W*0.72, W*0.06
    for a in range(4):
        ang = a*math.pi/2+math.pi/4
        px, py = tx+math.cos(ang)*tr*0.8, ty+math.sin(ang)*tr*0.8
        d.ellipse([px-tr*0.75, py-tr*0.75, px+tr*0.75, py+tr*0.75], fill=C("#46d36a"), outline=OUT, width=int(3*SS))
    sparkle(d, W*0.84, W*0.18, W*0.06); sparkle(d, W*0.14, W*0.26, W*0.04)
    fin(im, "ui_dice.png")

# ---------- libro (Índice) ----------
def i_book():
    im, d = new(); shadow(d)
    x0, y0, x1, y1 = W*0.2, W*0.16, W*0.8, W*0.82
    # páginas
    d.rounded_rectangle([x0+W*0.04, y0+W*0.05, x1+W*0.02, y1+W*0.03], radius=W*0.04, fill=C("#fff6dc"), outline=OUT, width=OW)
    for k in range(3):
        yy = y1 - W*0.01 + k*W*0.012
        d.line([(x0+W*0.1, yy), (x1-W*0.01, yy)], fill=C("#d9c9a0"), width=int(2*SS))
    # tapa
    d.rounded_rectangle([x0, y0, x1-W*0.03, y1-W*0.02], radius=W*0.05, fill=C("#3f8cff"), outline=OUT, width=OW)
    d.rounded_rectangle([x0, y0, x0+W*0.1, y1-W*0.02], radius=W*0.04, fill=C("#2a63c9"), outline=OUT, width=OW)
    # estrella
    cx, cy = (x0+x1)/2+W*0.04, (y0+y1)/2-W*0.02
    d.polygon([(x+W*0.012, y+W*0.014) for x, y in star_pts(cx, cy, W*0.17, W*0.075)], fill=C("#1d4aa0"))
    d.polygon(star_pts(cx, cy, W*0.17, W*0.075), fill=C("#ffd84a"), outline=OUT, width=int(4*SS))
    d.line([(x0+W*0.16, y0+W*0.07), (x1-W*0.1, y0+W*0.07)], fill=(255, 255, 255, 150), width=int(5*SS))
    sparkle(d, W*0.86, W*0.14, W*0.06)
    fin(im, "ui_book.png")

# ---------- huella (Mascotas) ----------
def i_paw():
    im, d = new(); shadow(d)
    col, dark, pad = C("#ffb347"), C("#e07b12"), C("#ff8fb8")
    cx, cy = W/2, W*0.6
    d.ellipse([cx-W*0.22, cy-W*0.17, cx+W*0.22, cy+W*0.2], fill=col, outline=OUT, width=OW)
    d.ellipse([cx-W*0.12, cy-W*0.05, cx+W*0.12, cy+W*0.13], fill=pad)
    for (x, y, r) in ((-0.3, -0.2, 0.1), (-0.11, -0.34, 0.105), (0.11, -0.34, 0.105), (0.3, -0.2, 0.1)):
        px, py = cx+x*W, cy+y*W
        d.ellipse([px-r*W, py-r*W*1.1, px+r*W, py+r*W*1.1], fill=col, outline=OUT, width=OW)
        d.ellipse([px-r*W*0.55, py-r*W*0.5, px+r*W*0.55, py+r*W*0.7], fill=pad)
    d.arc([cx-W*0.18, cy-W*0.13, cx+W*0.18, cy+W*0.16], 200, 250, fill=(255, 255, 255, 200), width=int(5*SS))
    sparkle(d, W*0.85, W*0.14, W*0.06)
    fin(im, "ui_paw.png")

# ---------- rayo (Mejoras) ----------
def i_bolt():
    im, d = new(); shadow(d)
    pts = [(0.58, 0.08), (0.24, 0.52), (0.46, 0.52), (0.36, 0.9), (0.76, 0.4), (0.53, 0.4), (0.66, 0.08)]
    P = [(x*W, y*W) for x, y in pts]
    d.polygon([(x+W*0.03, y+W*0.03) for x, y in P], fill=C("#c05a00"))
    d.polygon(P, fill=C("#ffd23a"))
    d.polygon([(0.58*W, 0.08*W), (0.24*W, 0.52*W), (0.36*W, 0.52*W), (0.62*W, 0.12*W)], fill=C("#fff3a0"))
    d.polygon(P, outline=OUT, width=OW)
    sparkle(d, W*0.82, W*0.2, W*0.07); sparkle(d, W*0.2, W*0.28, W*0.045)
    fin(im, "ui_bolt.png")

# ---------- cúpula (Mi corral) ----------
def i_dome():
    im, d = new(); shadow(d, 0.84, 0.36)
    cx, by = W/2, W*0.72
    # base
    d.rounded_rectangle([W*0.12, by, W*0.88, by+W*0.12], radius=W*0.03, fill=C("#b98cff"), outline=OUT, width=OW)
    d.line([(W*0.16, by+W*0.035), (W*0.84, by+W*0.035)], fill=(255, 255, 255, 150), width=int(4*SS))
    # cúpula de cristal
    r = W*0.34
    d.pieslice([cx-r, by-r, cx+r, by+r], 180, 360, fill=C("#9fe6ff"), outline=OUT, width=OW)
    for a in (210, 240, 270, 300, 330):
        ang = math.radians(a)
        d.line([(cx, by), (cx+math.cos(ang)*r*0.98, by+math.sin(ang)*r*0.98)], fill=C("#5cb6e0"), width=int(3*SS))
    d.arc([cx-r*0.6, by-r*0.6, cx+r*0.6, by+r*0.6], 180, 360, fill=C("#5cb6e0"), width=int(3*SS))
    d.arc([cx-r*0.82, by-r*0.82, cx+r*0.82, by+r*0.82], 200, 245, fill=(255, 255, 255, 230), width=int(7*SS))
    # puerta y estrella
    d.rounded_rectangle([cx-W*0.07, by-W*0.15, cx+W*0.07, by+W*0.005], radius=W*0.03, fill=C("#ff8fd0"), outline=OUT, width=int(4*SS))
    d.polygon(star_pts(cx, by-r-W*0.02, W*0.07, W*0.03), fill=C("#ffd84a"), outline=OUT, width=int(3*SS))
    sparkle(d, W*0.86, W*0.2, W*0.06)
    fin(im, "ui_dome.png")

# ---------- huevo blanco con estrellas (Tienda) ----------
def i_shop():
    icon_egg("ui_egg.png", "#fff4e0", "#f0c48a", "#ffffff", "stars", "#ff9f3a")

# ---------- astronautas (Social) ----------
def helmet(d, cx, cy, r, suit, visor):
    d.rounded_rectangle([cx-r*0.95, cy+r*0.55, cx+r*0.95, cy+r*1.55], radius=r*0.35, fill=suit, outline=OUT, width=OW)
    d.ellipse([cx-r, cy-r, cx+r, cy+r], fill=C("#f4f4ff"), outline=OUT, width=OW)
    d.rounded_rectangle([cx-r*0.68, cy-r*0.42, cx+r*0.68, cy+r*0.4], radius=r*0.3, fill=visor, outline=OUT, width=int(4*SS))
    d.arc([cx-r*0.55, cy-r*0.34, cx+r*0.4, cy+r*0.2], 200, 260, fill=(255, 255, 255, 220), width=int(5*SS))
def i_social():
    im, d = new(); shadow(d, 0.86, 0.36)
    helmet(d, W*0.66, W*0.36, W*0.17, C("#9fd8ff"), C("#5a7dff"))
    helmet(d, W*0.36, W*0.44, W*0.19, C("#ffb3d9"), C("#ff8a3d"))
    # corazón
    hx, hy, hr = W*0.82, W*0.74, W*0.06
    d.ellipse([hx-hr*1.6, hy-hr*1.2, hx, hy+hr*0.4], fill=C("#ff5577"), outline=OUT, width=int(3*SS))
    d.ellipse([hx, hy-hr*1.2, hx+hr*1.6, hy+hr*0.4], fill=C("#ff5577"), outline=OUT, width=int(3*SS))
    d.polygon([(hx-hr*1.55, hy-hr*0.2), (hx+hr*1.55, hy-hr*0.2), (hx, hy+hr*1.6)], fill=C("#ff5577"))
    d.line([(hx-hr*1.55, hy-hr*0.15), (hx, hy+hr*1.6), (hx+hr*1.55, hy-hr*0.15)], fill=OUT, width=int(3*SS))
    sparkle(d, W*0.14, W*0.16, W*0.05)
    fin(im, "ui_social.png")

# ---------- pergamino (Misiones) ----------
def i_scroll():
    im, d = new(); shadow(d)
    x0, x1, y0, y1 = W*0.24, W*0.76, W*0.2, W*0.8
    d.rounded_rectangle([x0, y0, x1, y1], radius=W*0.03, fill=C("#ffeec2"), outline=OUT, width=OW)
    for k in range(4):
        yy = y0+W*0.13+k*W*0.1
        d.line([(x0+W*0.08, yy), (x1-W*(0.08 if k % 2 else 0.16), yy)], fill=C("#c9a46a"), width=int(5*SS))
        if k < 3:
            d.line([(x0+W*0.03, yy-W*0.015), (x0+W*0.05, yy+W*0.005), (x0+W*0.075, yy-W*0.03)], fill=C("#3fbf55"), width=int(4*SS))
    for y in (y0, y1):
        d.rounded_rectangle([x0-W*0.06, y-W*0.05, x1+W*0.06, y+W*0.05], radius=W*0.05, fill=C("#d98c3a"), outline=OUT, width=OW)
        d.line([(x0-W*0.02, y-W*0.02), (x1, y-W*0.02)], fill=(255, 255, 255, 130), width=int(4*SS))
    sparkle(d, W*0.86, W*0.14, W*0.06)
    fin(im, "ui_scroll.png")

# ---------- calendario (Semanal) ----------
def i_calendar():
    im, d = new(); shadow(d)
    x0, x1, y0, y1 = W*0.17, W*0.83, W*0.2, W*0.82
    d.rounded_rectangle([x0, y0, x1, y1], radius=W*0.06, fill=C("#ffffff"), outline=OUT, width=OW)
    d.rounded_rectangle([x0, y0, x1, y0+W*0.2], radius=W*0.06, fill=C("#ff5a4f"), outline=OUT, width=OW)
    d.rectangle([x0+OW/2, y0+W*0.12, x1-OW/2, y0+W*0.2-OW/2], fill=C("#ff5a4f"))
    for x in (0.33, 0.67):
        d.rounded_rectangle([W*x-W*0.03, y0-W*0.07, W*x+W*0.03, y0+W*0.06], radius=W*0.02, fill=C("#d9dcef"), outline=OUT, width=int(4*SS))
    # cuadritos
    for r in range(2):
        for c in range(3):
            bx = x0+W*0.08+c*W*0.17; by = y0+W*0.28+r*W*0.15
            done = r == 0 or c == 0
            d.rounded_rectangle([bx, by, bx+W*0.12, by+W*0.1], radius=W*0.02, fill=C("#7be495") if done else C("#e6e3f5"))
            if done:
                d.line([(bx+W*0.025, by+W*0.05), (bx+W*0.05, by+W*0.075), (bx+W*0.095, by+W*0.02)], fill=OUT, width=int(4*SS))
    # regalito en la esquina
    gx, gy = W*0.72, W*0.7
    d.rounded_rectangle([gx-W*0.1, gy-W*0.06, gx+W*0.1, gy+W*0.12], radius=W*0.02, fill=C("#b06bff"), outline=OUT, width=int(4*SS))
    d.rectangle([gx-W*0.02, gy-W*0.06, gx+W*0.02, gy+W*0.12], fill=C("#ffd84a"))
    d.rounded_rectangle([gx-W*0.12, gy-W*0.1, gx+W*0.12, gy-W*0.03], radius=W*0.02, fill=C("#c48aff"), outline=OUT, width=int(4*SS))
    sparkle(d, W*0.88, W*0.12, W*0.06)
    fin(im, "ui_calendar.png")

# ---------- ruleta ----------
def i_wheel():
    im, d = new(); shadow(d)
    cx, cy, r = W/2, W*0.47, W*0.34
    cols = ["#ff5a6e", "#ffd84a", "#4fc3ff", "#7be495", "#b06bff", "#ff9f3a", "#ff7ac8", "#5fe0d8"]
    for k, col in enumerate(cols):
        d.pieslice([cx-r, cy-r, cx+r, cy+r], k*45-90, (k+1)*45-90, fill=C(col))
    for k in range(8):
        a = math.radians(k*45-90)
        d.line([(cx, cy), (cx+math.cos(a)*r, cy+math.sin(a)*r)], fill=OUT, width=int(3*SS))
    d.ellipse([cx-r, cy-r, cx+r, cy+r], outline=OUT, width=OW)
    d.ellipse([cx-r-W*0.03, cy-r-W*0.03, cx+r+W*0.03, cy+r+W*0.03], outline=C("#ffd84a"), width=int(5*SS))
    d.ellipse([cx-r-W*0.045, cy-r-W*0.045, cx+r+W*0.045, cy+r+W*0.045], outline=OUT, width=int(3*SS))
    d.ellipse([cx-W*0.07, cy-W*0.07, cx+W*0.07, cy+W*0.07], fill=C("#fff3c4"), outline=OUT, width=int(4*SS))
    d.polygon([(cx-W*0.07, W*0.04), (cx+W*0.07, W*0.04), (cx, W*0.17)], fill=C("#ffffff"), outline=OUT)
    d.line([(cx-W*0.07, W*0.04), (cx, W*0.17), (cx+W*0.07, W*0.04), (cx-W*0.07, W*0.04)], fill=OUT, width=int(4*SS))
    d.arc([cx-r*0.85, cy-r*0.85, cx+r*0.85, cy+r*0.85], 200, 245, fill=(255, 255, 255, 200), width=int(6*SS))
    sparkle(d, W*0.88, W*0.2, W*0.05)
    fin(im, "ui_wheel.png")

# ---------- trofeo (Logros) ----------
def i_trophy():
    im, d = new(); shadow(d)
    g, gd, gl = C("#ffc93a"), C("#d98a12"), C("#fff0a0")
    cx = W/2
    # asas
    for s in (-1, 1):
        d.arc([cx+s*W*0.2-W*0.12, W*0.2, cx+s*W*0.2+W*0.12, W*0.46], 90 if s > 0 else -90, 270 if s > 0 else 90, fill=OUT, width=int(13*SS))
        d.arc([cx+s*W*0.2-W*0.12, W*0.2, cx+s*W*0.2+W*0.12, W*0.46], 90 if s > 0 else -90, 270 if s > 0 else 90, fill=g, width=int(6*SS))
    # copa
    cup = [(cx-W*0.24, W*0.16), (cx+W*0.24, W*0.16), (cx+W*0.2, W*0.42), (cx+W*0.08, W*0.54), (cx-W*0.08, W*0.54), (cx-W*0.2, W*0.42)]
    d.polygon(cup, fill=g)
    d.polygon([(cx+W*0.08, W*0.16), (cx+W*0.24, W*0.16), (cx+W*0.2, W*0.42), (cx+W*0.08, W*0.54)], fill=gd)
    d.polygon([(cx-W*0.18, W*0.2), (cx-W*0.11, W*0.2), (cx-W*0.1, W*0.4), (cx-W*0.15, W*0.38)], fill=gl)
    d.polygon(cup, outline=OUT, width=OW)
    d.rectangle([cx-W*0.045, W*0.54, cx+W*0.045, W*0.66], fill=gd, outline=OUT, width=int(4*SS))
    d.rounded_rectangle([cx-W*0.17, W*0.66, cx+W*0.17, W*0.82], radius=W*0.03, fill=C("#8b5cf6"), outline=OUT, width=OW)
    d.rounded_rectangle([cx-W*0.09, W*0.7, cx+W*0.09, W*0.77], radius=W*0.015, fill=C("#ffd84a"))
    d.polygon(star_pts(cx, W*0.33, W*0.08, W*0.035), fill=C("#fff6c8"), outline=gd, width=int(3*SS))
    sparkle(d, W*0.86, W*0.12, W*0.07); sparkle(d, W*0.15, W*0.6, W*0.045)
    fin(im, "ui_trophy.png")

# ---------- renacer (estrella con flechas) ----------
def i_rebirth():
    im, d = new(); shadow(d)
    cx, cy, r = W/2, W*0.47, W*0.33
    # anillo de flechas
    for a0 in (20, 200):
        d.arc([cx-r, cy-r, cx+r, cy+r], a0, a0+140, fill=OUT, width=int(17*SS))
        d.arc([cx-r, cy-r, cx+r, cy+r], a0, a0+140, fill=C("#c48aff"), width=int(9*SS))
        a = math.radians(a0+140)
        tx, ty = cx+math.cos(a)*r, cy+math.sin(a)*r
        tang = a+math.pi/2
        p1 = (tx+math.cos(tang)*W*0.09, ty+math.sin(tang)*W*0.09)
        p2 = (tx+math.cos(a)*W*0.08, ty+math.sin(a)*W*0.08)
        p3 = (tx-math.cos(a)*W*0.08, ty-math.sin(a)*W*0.08)
        d.polygon([p1, p2, p3], fill=C("#c48aff"), outline=OUT, width=int(4*SS))
    pts = star_pts(cx, cy, W*0.2, W*0.09)
    d.polygon([(x+W*0.012, y+W*0.015) for x, y in pts], fill=C("#7a3fd0"))
    d.polygon(pts, fill=C("#ffe14a"), outline=OUT, width=OW)
    d.polygon(star_pts(cx-W*0.02, cy-W*0.02, W*0.08, W*0.035), fill=C("#fff6c8"))
    sparkle(d, W*0.86, W*0.14, W*0.07); sparkle(d, W*0.14, W*0.76, W*0.05)
    fin(im, "ui_rebirth.png")

# ---------- árbol de navidad (Evento) ----------
def i_tree():
    im, d = new(); shadow(d)
    cx = W/2
    d.rectangle([cx-W*0.05, W*0.72, cx+W*0.05, W*0.84], fill=C("#a8642a"), outline=OUT, width=int(4*SS))
    for (y0, y1, w) in ((0.5, 0.76, 0.32), (0.32, 0.58, 0.25), (0.15, 0.4, 0.17)):
        tri = [(cx, W*y0-W*0.06), (cx+W*w, W*y1), (cx-W*w, W*y1)]
        d.polygon(tri, fill=C("#2fbf5a"))
        d.polygon([(cx, W*y0-W*0.06), (cx+W*w, W*y1), (cx+W*w*0.3, W*y1)], fill=C("#1f9445"))
        d.polygon(tri, outline=OUT, width=OW)
    for (x, y, col) in ((-0.12, 0.66, "#ff4d5e"), (0.14, 0.7, "#ffd84a"), (0.05, 0.48, "#4fc3ff"), (-0.08, 0.5, "#ffd84a"), (0.02, 0.3, "#ff4d5e")):
        r = W*0.028
        d.ellipse([cx+x*W-r, W*y-r, cx+x*W+r, W*y+r], fill=C(col), outline=OUT, width=int(2.5*SS))
    d.polygon(star_pts(cx, W*0.09, W*0.08, W*0.036), fill=C("#ffe14a"), outline=OUT, width=int(4*SS))
    sparkle(d, W*0.84, W*0.2, W*0.06); sparkle(d, W*0.16, W*0.3, W*0.04)
    fin(im, "ui_tree.png")

i_dice(); i_book(); i_paw(); i_bolt(); i_dome(); i_shop(); i_social(); i_scroll(); i_calendar(); i_wheel(); i_trophy(); i_rebirth(); i_tree()
names = ["ui_dice", "ui_book", "ui_paw", "ui_bolt", "ui_dome", "ui_egg", "ui_social", "ui_scroll", "ui_calendar", "ui_wheel", "ui_trophy", "ui_rebirth", "ui_tree", "i_gem", "gift1", "i_potion_luck"]
sh = Image.new("RGBA", (8*260, 2*260), (40, 30, 70, 255))
for k, n in enumerate(names):
    sh.alpha_composite(Image.open(n+".png").resize((256, 256)), ((k % 8)*260, (k//8)*260+2))
sh.save("ui_prev.png")

def i_gift():
    im, d = new(); shadow(d, 0.86, 0.34)
    cx = W/2
    x0, x1, y0, y1 = W*0.2, W*0.8, W*0.42, W*0.84
    d.rounded_rectangle([x0, y0, x1, y1], radius=W*0.03, fill=C("#ff5fa8"), outline=OUT, width=OW)
    d.rectangle([cx+W*0.06, y0+OW/2, x1-OW/2, y1-OW/2], fill=C("#e03d88"))
    d.rounded_rectangle([x0-W*0.04, W*0.3, x1+W*0.04, W*0.44], radius=W*0.03, fill=C("#ff86c0"), outline=OUT, width=OW)
    d.rectangle([cx-W*0.06, W*0.3+OW/2, cx+W*0.06, y1-OW/2], fill=C("#ffd84a"))
    d.line([(cx-W*0.06, W*0.3), (cx-W*0.06, y1)], fill=OUT, width=int(4*SS))
    d.line([(cx+W*0.06, W*0.3), (cx+W*0.06, y1)], fill=OUT, width=int(4*SS))
    # lazo
    for s in (-1, 1):
        lp = [(cx, W*0.3), (cx+s*W*0.2, W*0.12), (cx+s*W*0.24, W*0.26), (cx+s*W*0.06, W*0.31)]
        d.polygon(lp, fill=C("#ffd84a"), outline=OUT, width=int(5*SS))
    d.ellipse([cx-W*0.06, W*0.24, cx+W*0.06, W*0.34], fill=C("#ffe680"), outline=OUT, width=int(4*SS))
    d.line([(x0+W*0.03, W*0.33), (cx-W*0.1, W*0.33)], fill=(255, 255, 255, 170), width=int(5*SS))
    sparkle(d, W*0.86, W*0.14, W*0.07); sparkle(d, W*0.12, W*0.22, W*0.045)
    fin(im, "ui_gift.png")
i_gift()
