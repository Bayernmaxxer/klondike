"""Macht aus Bewegungsaufnahmen (BVH der Carnegie Mellon University) kurze, schleifende Bewegungen für die Figuren.

Aufruf: python -I make_motion.py <ordner mit .bvh> <ziel.json>

Jede Drehung ist die Abweichung von der Ruhelage unseres Skeletts in Modellachsen, gemessen gegen das Elterngelenk.
Dieselbe Rechenweise nutzt PlayerModel._turn.
"""
import json
import sys

import numpy as np
from scipy.spatial.transform import Rotation as R, Slerp

# Unser Gelenk, sein Elternteil, Gelenk der Aufnahme, Richtung in unserer Ruhelage und Kind in der Aufnahme
ARM, FORE, LEG, SHIN = (0.167, -0.192, -0.002), (0.133, -0.126, 0.188), (0.043, -0.426, 0.035), (0.043, -0.435, -0.012)
BONES = [("Hips", None, "Hips", None, None), ("Spine", "Hips", "Spine", None, None), ("Chest", "Spine", "Spine1", None, None),
         ("Neck", "Chest", "Neck1", None, None), ("Head", "Neck", "Head", None, None)]
for side, long, sign in (("L", "Left", 1), ("R", "Right", -1)):
    m = lambda v: (v[0] * sign, v[1], v[2])
    BONES += [(f"Shoulder_{side}", "Chest", f"{long}Shoulder", None, None),
              (f"UpperArm_{side}", f"Shoulder_{side}", f"{long}Arm", m(ARM), f"{long}ForeArm"),
              (f"LowerArm_{side}", f"UpperArm_{side}", f"{long}ForeArm", m(FORE), f"{long}Hand"),
              (f"Hand_{side}", f"LowerArm_{side}", f"{long}Hand", m(FORE), None),
              (f"UpperLeg_{side}", "Hips", f"{long}UpLeg", m(LEG), f"{long}Leg"),
              (f"LowerLeg_{side}", f"UpperLeg_{side}", f"{long}Leg", m(SHIN), f"{long}Foot"),
              (f"Foot_{side}", f"LowerLeg_{side}", f"{long}Foot", None, None)]
NAMES = [b[0] for b in BONES]
MIRROR = [NAMES.index(n[:-1] + {"L": "R", "R": "L"}[n[-1]]) if n[-2:] in ("_L", "_R") else i for i, n in enumerate(NAMES)]


def read(path):
    joints, parent, offsets, channels, stack, skip = [], [], [], [], [], False
    lines = open(path).read().splitlines()
    for number, line in enumerate(lines):
        w = line.split()
        if not w:
            continue
        if w[0] in ("ROOT", "JOINT"):
            joints.append(w[1]); parent.append(stack[-1] if stack else -1); stack.append(len(joints) - 1)
        elif w[0] == "End":
            skip = True; stack.append(-9)
        elif w[0] == "OFFSET" and stack[-1] != -9:
            offsets.append([float(v) for v in w[1:]])
        elif w[0] == "CHANNELS":
            channels.append(int(w[1]))
        elif w[0] == "}":
            stack.pop()
        elif w[0] == "MOTION":
            break
    step = float(lines[number + 2].split()[-1])
    data = np.array([[float(v) for v in l.split()] for l in lines[number + 3:] if l.strip()])
    count = len(data)
    world, place, at = {}, {}, 0
    for i, name in enumerate(joints):
        if channels[i] == 6:
            pos = data[:, at:at + 3]; at += 3
        turn = R.from_euler("ZYX", data[:, at:at + 3], degrees=True); at += 3
        if parent[i] < 0:
            world[name], place[name] = turn, pos
        else:
            up = joints[parent[i]]
            world[name] = world[up] * turn
            place[name] = place[up] + world[up].apply(np.tile(offsets[i], (count, 1)))
    return world, place, step


def between(a, b):
    a, b = np.array(a) / np.linalg.norm(a), np.array(b) / np.linalg.norm(b)
    axis = np.cross(a, b); s = np.linalg.norm(axis)
    return R.from_rotvec(axis / max(s, 1e-9) * np.arctan2(s, a @ b))


def retarget(path):
    """Drehungen (Bilder, Gelenke, 4) und Hüftlage (Bilder, 3) in Beinlängen. Bild 0 ist die T-Haltung."""
    world, place, step = read(path)
    leg = np.linalg.norm(place["LeftUpLeg"][0] - place["LeftLeg"][0]) + np.linalg.norm(place["LeftLeg"][0] - place["LeftFoot"][0])
    total = {}
    last = None
    for name, _, source, direction, child in BONES:
        fix = R.identity()
        if child:
            fix = last = between(direction, place[child][0] - place[source][0])
        elif direction:
            fix = last
        total[name] = world[source][1:] * world[source][0].inv() * fix
    # Der Hals ist in den Aufnahmen unruhig: Er liegt halb zwischen Brust und Kopf.
    total["Neck"] = total["Chest"] * R.from_rotvec((total["Chest"].inv() * total["Head"]).as_rotvec() * 0.5)
    hip = (place["LeftUpLeg"][1:] + place["RightUpLeg"][1:]) / 2
    feet = {s: place[l + "Foot"][1:] for s, l in (("L", "Left"), ("R", "Right"))}
    floor = np.percentile(np.minimum(feet["L"][:, 1], feet["R"][:, 1]), 5)
    hip = hip.copy(); hip[:, 1] = hip[:, 1] - floor - leg
    return total, hip / leg, {s: f / leg for s, f in feet.items()}, step


def turned(total, hip, yaw):
    """Dreht alles um die Hochachse und gibt die Drehungen gegen das Elterngelenk zurück."""
    spin = R.from_euler("y", yaw)
    total = {n: spin * r for n, r in total.items()}
    local = np.stack([(total[p].inv() * total[n] if p else total[n]).as_quat() for n, p, *_ in BONES], 1)
    return local, spin.apply(hip)


def smooth_sign(q):
    q = q.copy()
    for i in range(1, len(q)):
        q[i] *= np.where((q[i] * q[i - 1]).sum(-1, keepdims=True) < 0, -1, 1)
    return q


def sample(q, times):
    base = np.arange(len(q))
    return np.stack([Slerp(base, R.from_quat(q[:, b]))(np.clip(times, 0, len(q) - 1)).as_quat() for b in range(q.shape[1])], 1)


def mix(a, b, w):
    b = b * np.where((a * b).sum(-1, keepdims=True) < 0, -1, 1)
    out = a * (1 - w) + b * w
    return out / np.linalg.norm(out, axis=-1, keepdims=True)


def cycle(path, shortest=0.85, count=32):
    total, hip, feet, step = retarget(path)
    way = hip[-1] - hip[0]
    q, hip2 = turned(total, hip, -np.arctan2(way[0], way[2]))
    spin = R.from_euler("y", -np.arctan2(way[0], way[2]))
    ahead = (spin.apply(feet["L"]) - hip2)[:, 2]
    # Bestes Paar gleicher Haltungen im Abstand eines Doppelschritts, danach auf das Aufsetzen links drehen.
    q = smooth_sign(q)
    best = (1e9, 0, 0)
    for span in range(int(shortest / step), min(int(1.7 / step), len(q) - 2)):
        gap = np.abs(q[:-span] - q[span:]).mean((1, 2)) + np.abs(hip2[:-span, 1] - hip2[span:, 1])
        best = min(best, (gap.min(), int(gap.argmin()), span))
    a, b = best[1], best[1] + best[2]
    strike = a + int(ahead[a:b].argmax())
    at = strike + (np.arange(count) / count - 0.04) * (b - a)
    at = a + np.mod(at - a, b - a)
    qs = smooth_sign(sample(q, at))
    length, seconds = hip2[b, 2] - hip2[a, 2], (b - a) * step
    line = np.stack([np.interp(at, np.arange(len(hip2)), hip2[:, k]) for k in range(3)], 1)
    line[:, 2] -= hip2[a, 2] + (at - a) / (b - a) * length
    line[:, 0] -= line[:, 0].mean(); line[:, 2] -= line[:, 2].mean()
    # Beide Hälften angleichen, sonst hinkt die Figur in der Wiederholung.
    half = np.roll(np.arange(count), -count // 2)
    other = qs[half][:, MIRROR] * np.array([1, -1, -1, 1])
    qs = mix(qs, other, 0.5)
    line = (line + line[half] * np.array([-1, 1, 1])) / 2
    # Rauschen und Naht glätten (im Kreis)
    for _ in range(2):
        near = (np.roll(smooth_sign(qs), 1, 0), np.roll(smooth_sign(qs), -1, 0))
        qs = mix(qs, mix(near[0], near[1], 0.5), 0.3)
    print(f"{path[-9:-4]}: {seconds:.2f} s, Schrittlänge {length:.2f} Beinlängen, {length * 0.87 / seconds:.2f} m/s")
    return {"length": round(float(length), 4), "seconds": round(seconds, 4)}, qs, line


def upright(total, part, lean=3.0):
    """Richtet den Oberkörper auf, bis die Brust im Mittel nur noch `lean` Grad nach vorn geneigt ist."""
    ahead = total["Hips"].apply([0, 0, 1]); ahead[:, 1] = 0
    ahead /= np.linalg.norm(ahead, axis=1)[:, None]
    side = np.cross([0, 1, 0], ahead)
    for name, share in (("Spine", 0.5), ("Chest", 1.0), ("Neck", 1.0), ("Head", 1.0)):
        up = total["Chest" if name != "Head" else name].apply([0, 1, 0])
        excess = np.arctan2((up * ahead).sum(1), up[:, 1])[part].mean() - np.radians(lean)
        total[name] = R.from_rotvec(-side * excess * share) * total[name]


def loop(path, begin, seconds, soft=0.9, fps=12, straight=False):
    """Ausschnitt, dessen Ende weich in den Anfang übergeht."""
    total, hip, feet, step = retarget(path)
    span, fade, start = int(seconds / step), int(soft / step), int(begin / step)
    if straight:
        upright(total, slice(start, start + span))
    facing = total["Hips"][start:start + span].apply([0, 0, 1]).mean(0)
    q, hip = turned(total, hip, -np.arctan2(facing[0], facing[2]))
    at = np.arange(int(seconds * fps)) / fps / step
    q, hip = smooth_sign(q), hip - np.append(hip[start:start + span].mean(0)[[0]], [0, hip[start:start + span].mean(0)[2]])
    qs, line = sample(q, start + at), np.stack([np.interp(start + at, np.arange(len(hip)), hip[:, k]) for k in range(3)], 1)
    late = at + span
    ends = late < span + fade
    w = (1 - at[ends] / fade); w = w * w * (3 - 2 * w)
    qs[ends] = mix(qs[ends], sample(q, start + late[ends]), w[:, None, None])
    tail = np.stack([np.interp(start + late[ends], np.arange(len(hip)), hip[:, k]) for k in range(3)], 1)
    line[ends] = line[ends] * (1 - w[:, None]) + tail * w[:, None]
    print(f"{path[-9:-4]}: ab {begin} s, {len(qs)} Bilder, Hüfte {line[:, 1].mean():.3f}")
    return {"length": 0.0, "seconds": seconds}, smooth_sign(qs), line


folder, target = sys.argv[1], sys.argv[2]
result = {"bones": NAMES, "clips": {}}
for name, made in {"walk": cycle(f"{folder}/07_01.bvh"), "run": cycle(f"{folder}/09_01.bvh", 0.5), "stroll": cycle(f"{folder}/07_04.bvh"),
                   # Auf den Bus warten: ruhig stehen, und einmal das Gewicht verlagern und sich umsehen
                   "idle": loop(f"{folder}/40_10.bvh", 2.9, 2.8, 0.8, straight=True), "wait": loop(f"{folder}/40_11.bvh", 0.1, 3.6, 1.0, straight=True),
                   "fidget": loop(f"{folder}/40_10.bvh", 18.2, 3.4, 0.5, straight=True),
                   # Mit den Händen erklären, und dabei zuhören
                   "talk": loop(f"{folder}/18_08.bvh", 3.0, 11.0), "answer": loop(f"{folder}/19_08.bvh", 2.5, 9.0)}.items():
    info, q, line = made
    q = smooth_sign(q)
    info["turns"] = [int(v) for v in np.round(q.reshape(-1) * 999)]
    info["hips"] = [int(v) for v in np.round(line.reshape(-1) * 999)]
    result["clips"][name] = info
json.dump(result, open(target, "w"), separators=(",", ":"))
