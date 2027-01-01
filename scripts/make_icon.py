#!/usr/bin/env python3
"""Ray-traces the app icon: a rounded glass box half full of water.
Needs numpy and Pillow. Output is opaque and square; iOS applies the mask."""
import sys
import numpy as np
from PIL import Image

SIZE, SS = 1024, 2
N = SIZE * SS
HALF, ROUND = 1.0, 0.24
LEVEL = 0.22  # water height, in box coordinates (-1..1)

def norm(v):
    return v / np.linalg.norm(v, axis=-1, keepdims=True)

def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)

def mix(a, b, t):
    return a + (b - a) * t[..., None]

def box_sdf(p, half=HALF, r=ROUND):
    q = np.abs(p) - (half - r)
    return (np.linalg.norm(np.maximum(q, 0), axis=-1)
            + np.minimum(q.max(axis=-1), 0) - r)

def box_normal(p):
    e = 1e-4
    return norm(np.stack([box_sdf(p + d) - box_sdf(p - d)
                          for d in np.eye(3) * e], axis=-1))

def wave(p):
    return (LEVEL + 0.075 * np.sin(2.6 * p[..., 0] + 0.6)
            + 0.05 * np.sin(3.1 * p[..., 2] - 0.4))

def water_sdf(p):
    return np.maximum(box_sdf(p, HALF - 0.07, ROUND - 0.06), p[..., 1] - wave(p))

def march(o, d, sdf, steps=160, scale=0.8):
    t = np.zeros(d.shape[:-1])
    for _ in range(steps):
        dist = sdf(o + d * t[..., None])
        t = np.where(t < 12, t + np.maximum(dist, 0) * scale, t)
    hit = sdf(o + d * t[..., None]) < 2e-3
    return t, hit

# Camera: orthographic, turned 45 degrees and tilted down.
yaw, pitch = np.radians(45), np.radians(27)
fwd = -np.array([np.cos(pitch) * np.sin(yaw), np.sin(pitch), np.cos(pitch) * np.cos(yaw)])
right = norm(np.cross(fwd, [0, 1, 0]))
up = np.cross(right, fwd)
u = (np.arange(N) + 0.5) / N * 2 - 1
x, y = np.meshgrid(u, -u)
SPAN = 2.1
origin = (x * SPAN)[..., None] * right + (y * SPAN)[..., None] * up - fwd * 6
rays = np.broadcast_to(fwd, origin.shape)
light = norm(np.array([0.25, 0.9, 0.55]))

# Background: deep blue with a soft glow and a shadow below the box.
v = (y + 1) / 2
bg = mix(np.array([0.02, 0.13, 0.36]) * np.ones((N, N, 3)), np.array([0.07, 0.44, 0.86]), v)
bg = mix(bg, np.array([0.45, 0.80, 1.0]), 0.45 * np.exp(-((x * 1.1) ** 2 + (y - 0.05) ** 2) / 0.35))
bg *= (1 - 0.45 * np.exp(-((x / 0.56) ** 2 + ((y + 0.70) / 0.11) ** 2)))[..., None]
color = bg.copy()

t, hit = march(origin, rays, box_sdf)
p = origin + rays * t[..., None]
n = box_normal(p)

# Inner back edges seen through the glass.
far = origin + rays * 12
tb, _ = march(far, -rays, box_sdf)
back = far - rays * tb[..., None]
nb = box_normal(back)
back_edge = (1 - np.sort(np.abs(nb), axis=-1)[..., 2]) * hit
glass = mix(color, np.array([0.80, 0.93, 1.0]), 0.16 * hit)
glass = mix(glass, np.array([0.92, 0.98, 1.0]), smooth(0.03, 0.22, back_edge) * 0.35)
color = np.where(hit[..., None], glass, color)

# Water, starting at the front face.
start = p + rays * 0.002
tw, wet = march(start, rays, water_sdf, 220, 0.7)
wet &= hit
w = start + rays * tw[..., None]
surface = wet & (wave(w) - w[..., 1] < 6e-3)

# Depth of water along the ray drives how dark it looks.
inside = w + rays * 0.01
length = np.zeros((N, N))
for _ in range(90):
    live = water_sdf(inside + rays * length[..., None]) < 0
    length = np.where(live, length + 0.04, length)

depth = smooth(-1.0, LEVEL, w[..., 1])
body = mix(np.array([0.00, 0.25, 0.70]) * np.ones((N, N, 3)), np.array([0.05, 0.78, 0.96]), depth)
body = mix(body, np.array([0.00, 0.18, 0.55]), 0.35 * smooth(0.4, 2.6, length))
side = np.clip((n * light).sum(-1), 0, 1)
body *= (0.80 + 0.32 * side)[..., None]

e = 1e-3
wn = norm(np.stack([-(wave(w + [e, 0, 0]) - wave(w - [e, 0, 0])) / (2 * e), np.ones((N, N)),
                    -(wave(w + [0, 0, e]) - wave(w - [0, 0, e])) / (2 * e)], axis=-1))
refl = fwd - 2 * (wn * fwd).sum(-1)[..., None] * wn
spec = np.clip((refl * light).sum(-1), 0, 1) ** 30
top = mix(np.array([0.22, 0.80, 0.97]) * np.ones((N, N, 3)), np.array([0.72, 0.97, 1.0]),
          np.clip((wn * light).sum(-1) * 2.2 - 1.3, 0, 1))
top += 0.55 * spec[..., None]
water = np.where(surface[..., None], top, body)

# Bright waterline where the surface meets the front glass.
line = wet & ~surface & (tw < 0.25)
water = mix(water, np.array([0.80, 0.98, 1.0]), line * (1 - smooth(0.0, 0.05, wave(w) - w[..., 1])))

# Rising bubbles.
for cx, cy, r in [(-0.34, -0.42, 0.065), (-0.24, -0.31, 0.043), (0.40, -0.42, 0.055),
                  (0.33, -0.22, 0.030), (-0.40, -0.19, 0.028)]:
    d = np.hypot(x - cx, y - cy) / (r * 0.62)
    ring = smooth(0.55, 0.95, d) * (1 - smooth(0.95, 1.05, d))
    dot = 1 - smooth(0.0, 0.35, np.hypot(x - cx + r * 0.2, y - cy - r * 0.2) / (r * 0.62))
    water = mix(water, np.array([0.85, 0.98, 1.0]),
                np.clip(ring * 0.75 + dot * 0.9, 0, 1) * (wet & ~surface))

color = np.where(wet[..., None], mix(color, water, np.full((N, N), 0.93)), color)

# Front glass: fresnel sheen, bright rounded edges and a glossy streak.
edge = 1 - np.sort(np.abs(n), axis=-1)[..., 2]
sheen = smooth(0.012, 0.26, edge) * hit
color = mix(color, np.array([0.88, 0.97, 1.0]), sheen * (0.34 + 0.46 * np.clip(n[..., 1] + 0.35, 0, 1)))
hv = norm(light - fwd)
glint = np.clip((n * hv).sum(-1), 0, 1) ** 60 * hit
color += (0.65 * glint)[..., None]
left = (n[..., 2] > 0.98) & hit
streak = np.exp(-((p[..., 0] + 0.60 - 0.10 * p[..., 1]) / 0.06) ** 2) * smooth(-0.75, -0.3, p[..., 1]) * (1 - smooth(0.45, 0.8, p[..., 1]))
color = mix(color, np.ones(3), 0.38 * streak * left)

img = Image.fromarray((np.clip(color, 0, 1) * 255 + 0.5).astype(np.uint8), "RGB")
img.resize((SIZE, SIZE), Image.LANCZOS).save(sys.argv[1] if len(sys.argv) > 1 else "icon.png")
