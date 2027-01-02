"""Prachtbauten für reich gewordene Goldgräber. Wird von make_props.py ausgeführt und nutzt dessen Helfer."""


def block_wall(p, half_x, half_z, height):
    """Glatte Steinwände mit Eckquadern."""
    p.box([0, height / 2, 0], [half_x * 2, height, half_z * 2], "Stone", along=0, faces="xXzZ")
    for sx in (-1, 1):
        for sz in (-1, 1):
            for i in range(int(height / 0.5)):
                wide = 0.5 if i % 2 else 0.34
                p.box([sx * (half_x - wide / 2 + 0.04), 0.25 + i * 0.5, sz * (half_z - wide / 2 + 0.04)], [wide, 0.46, wide], "Trim", along=0)


def snow_slab(p, x0, x1, z0, z1, y):
    """Schneedecke auf einer ebenen Fläche, zum Rand hin dünner."""
    p.sheet([[[x0 + (x1 - x0) * i / 8, y + (0.16 if 0 < i < 8 and 0 < k < 6 else 0.02) + 0.03 * math.sin(i * 1.7 + k), z0 + (z1 - z0) * k / 6]
              for i in range(9)] for k in range(7)], "Snow")


def hip_roof(p, half_x, half_z, eave, rise, over, flat=0.35):
    """Walmdach mit Schnee. `flat`: Anteil, der oben eben bleibt."""
    hx, hz = half_x + over, half_z + over
    low = [[-hx, hz], [hx, hz], [hx, -hz], [-hx, -hz]]
    for i in range(4):
        a, b = low[i], low[(i + 1) % 4]
        rows, under = [], []
        for t in range(6):
            s = 1 - (1 - flat) * t / 5
            rows.append([[(a[0] + (b[0] - a[0]) * k / 8) * s, eave + rise * t / 5 + 0.16 + 0.03 * math.sin(k * 1.9 + t), (a[1] + (b[1] - a[1]) * k / 8) * s] for k in range(9)])
            under.append([[(a[0] + (b[0] - a[0]) * k / 2) * s, eave + rise * t / 5, (a[1] + (b[1] - a[1]) * k / 2) * s] for k in range(3)])
        p.sheet(rows, "Snow")
        p.sheet(under, "Grey", False)
        p.face([under[0][0], under[0][2], rows[0][8], rows[0][0]], [[0, 0], [1, 0], [1, 0.1], [0, 0.1]], "Snow")
    p.box([0, eave - 0.05, 0], [hx * 2, 0.1, hz * 2], "Trim", along=0)
    snow_slab(p, -hx * flat, hx * flat, -hz * flat, hz * flat, eave + rise + 0.1)


# --- Bank: Stein, Säulen und Giebel ---
p = Prop("bank")
hx, hz = 4.2, 4.6
p.box([0, -0.25, 0], [hx * 2 + 0.3, 0.98, hz * 2 + 0.3], "Stone", along=0, faces="xXzZY")
block_wall(p, hx, hz, 5.0)
for x in (-2.6, 2.6):
    opening(p, "z+", x, 1.15, 1.0, 3.1, hz + 0.05, "window")
    for side in ("x+", "x-"):
        opening(p, side, x, 1.0, 1.1, 3.0, hx + 0.05, "window")
opening(p, "z+", 0.0, 1.5, 0.24, 2.9, hz + 0.05, "door")
p.box([0, -0.05, hz + 1.15], [hx * 2, 0.58, 2.3], "Stone", along=0)
p.box([0, 0.02, hz + 2.45], [3.4, 0.16, 0.4], "Stone", along=0)
for x in (-3.7, -1.35, 1.35, 3.7):
    p.box([x, 0.34, hz + 1.9], [0.62, 0.2, 0.62], "White", along=0)
    p.log([x, 0.42, hz + 1.9], [x, 4.3, hz + 1.9], 0.25, "White", 12, "White", 0.2)
    p.box([x, 4.38, hz + 1.9], [0.6, 0.2, 0.6], "White", along=0)
p.box([0, 4.75, hz + 1.1], [hx * 2 + 0.3, 0.56, 2.5], "Trim", along=0)
p.box([0, 5.07, 0.2], [hx * 2 + 0.5, 0.16, hz * 2 + 0.3], "Trim", along=0)
gable(p, hx + 0.25, hz + 2.36, 5.05, 1.35, "Trim", 1)
gable(p, hx + 0.25, -hz - 0.1, 5.05, 1.35, "Trim", -1)
p.log([0, 5.55, hz + 2.3], [0, 5.55, hz + 2.45], 0.36, "Nugget", 14, "Nugget")
for sign in (-1, 1):
    slope = math.atan2(1.35, hx + 0.25)
    turn = rot("z", -sign * slope)
    p.box([sign * (hx + 0.45) / 2, 5.76, 1.15], [(hx + 0.5) / math.cos(slope), 0.1, hz * 2 + 2.9], "Grey", turn, along=0)
    rows = [[[sign * (hx + 0.5) * (1 - t / 5), 5.02 + 1.45 * t / 5 + (0.17 if t else 0.05) + 0.02 * math.sin(k + t), -hz - 0.28 + (hz * 2 + 2.9) * k / 8] for k in range(9)] for t in range(6)]
    p.sheet(rows if sign < 0 else [r[::-1] for r in rows], "Snow")
p.box([0, 4.75, hz + 2.38], [6.2, 0.46, 0.05], "Sign", along=0)
p.log([2.6, 5.0, -2.6], [2.6, 7.0, -2.6], 0.2, "Stone", 8, "Dark")
p.build()

# --- Grand Hotel: drei Stockwerke mit Balkon ---
shop_front("grand_hotel", 6.0, 6.2, 8.3, 10.6, [(-4.2, 1.6, 0.85, 2.35), (-2.2, 1.1, 0.85, 2.35), (2.2, 1.1, 0.85, 2.35), (4.2, 1.6, 0.85, 2.35)], [(0.0, 1.7, 0.24, 2.5)],
           [(x, 1.0, low, low + 1.45) for low in (3.75, 6.55) for x in (-4.6, -2.3, 0.0, 2.3, 4.6)], 2.6, balcony=True)

# --- Villa: zwei Stockwerke, Turm und umlaufende Veranda ---
p = Prop("villa")
hx, hz, eave = 5.4, 4.4, 6.0
p.box([0, -0.2, 0], [hx * 2 + 0.1, 1.2, hz * 2 + 0.1], "Stone", along=0, faces="xXzZ")
plank_box(p, hx, hz, eave, "Paint", "Paint")
p.box([0, 3.15, hz + 0.05], [hx * 2 + 0.1, 0.22, 0.14], "White", along=0)
hip_roof(p, hx, hz, eave, 2.1, 0.5)
opening(p, "z+", 0.0, 1.35, 0.42, 2.65, hz + 0.07, "door")
for x in (-3.4, -1.9):
    opening(p, "z+", x, 0.95, 1.0, 2.6, hz + 0.07, "window")
    opening(p, "z+", x, 0.95, 3.9, 5.3, hz + 0.07, "window")
opening(p, "z+", 0.0, 1.1, 3.9, 5.3, hz + 0.07, "window")
for z in (-2.5, 0.4):
    for low in (1.0, 3.9):
        for side in ("x+", "x-"):
            opening(p, side, z, 1.0, low, low + 1.5, hx + 0.07, "window")
for x in (-3, 0, 3):
    for low in (1.0, 3.9):
        opening(p, "z-", x, 1.0, low, low + 1.5, hz + 0.07, "window")
# Turm an der rechten Ecke
tx, tz, r, high = 3.7, 3.9, 1.75, 8.2
ring = [(tx + r * math.cos(math.pi / 8 + i * math.pi / 4), tz + r * math.sin(math.pi / 8 + i * math.pi / 4)) for i in range(8)]
for i in range(8):
    (x0, z0), (x1, z1) = ring[i], ring[(i + 1) % 8]
    wide = math.hypot(x1 - x0, z1 - z0)
    p.face([[x1, 0, z1], [x0, 0, z0], [x0, high, z0], [x1, high, z1]], [[0, 0], [0, wide / 1.5], [high / 1.5, wide / 1.5], [high / 1.5, 0]], "Paint")
    p.log([x0, 0, z0], [x0, high, z0], 0.09, "White", 6, "White")
    angle = math.pi / 4 * (i + 1)
    turn = rot("y", math.pi / 2 - angle)
    out = [math.cos(angle), math.sin(angle)]
    if out[1] > -0.5 or out[0] > 0.5:
        for low in (1.0, 3.9, 6.5):
            at = [tx + out[0] * (r * 0.93), tz + out[1] * (r * 0.93)]
            p.box([at[0], low + 0.65, at[1]], [0.72, 1.3, 0.05], "Glass", turn)
            p.box([at[0], low + 0.65, at[1]], [0.05, 1.3, 0.08], "White", turn, along=1)
            for dy in (-0.68, 0.0, 0.68):
                p.box([at[0], low + 0.65 + dy, at[1]], [0.9, 0.09, 0.1], "White", turn, along=0)
for mat, lift, reach in (("Grey", 0.0, 2.15), ("Snow", 0.12, 2.18)):
    rows = [[[tx + math.cos(-a * math.pi / 8) * reach * (1 - t / 6) ** 1.25, high - 0.05 + lift + 3.1 * t / 6, tz + math.sin(-a * math.pi / 8) * reach * (1 - t / 6) ** 1.25] for a in range(17)] for t in range(7)]
    p.sheet(rows, mat, mat == "Snow")
p.log([tx, high + 2.9, tz], [tx, high + 4.2, tz], 0.04, "Nugget", 6, "Nugget")
p.log([tx, high + 3.5, tz], [tx, high + 3.72, tz], 0.13, "Nugget", 8, "Nugget")
# Veranda
z1 = hz + 2.3
p.box([-1.4, 0.16, hz + 1.15], [8.1, 0.5, 2.3], "Grey", along=2)
p.box([-1.4, -0.3, z1 - 0.05], [8.1, 0.6, 0.1], "Stone", along=0)
p.box([0, 0.14, z1 + 0.2], [2.4, 0.22, 0.42], "Grey", along=0)
p.box([-1.55, 3.0, hz + 1.2], [8.3, 0.1, 2.5], "Grey", along=2)
p.box([-1.55, 2.85, z1 - 0.1], [8.3, 0.22, 0.12], "White", along=0)
snow_slab(p, -5.7, 2.6, hz + 0.05, z1 + 0.1, 3.06)
for x in (-5.3, -3.3, -1.3, 1.3, 2.4):
    p.log([x, 0.4, z1 - 0.15], [x, 2.85, z1 - 0.15], 0.08, "White", 8, "White")
railing(p, -5.3, z1 - 0.15, -1.3, z1 - 0.15, 0.4, 0.85)
railing(p, -5.3, hz + 0.1, -5.3, z1 - 0.15, 0.4, 0.85)
for x, z in ((-3.2, -1.8), (2.4, -2.2)):
    p.box([x, eave + 1.7, z], [0.7, 3.2, 0.7], "Stone", along=1)
    p.box([x, eave + 3.3, z], [0.86, 0.14, 0.86], "Trim", along=0)
p.build()
