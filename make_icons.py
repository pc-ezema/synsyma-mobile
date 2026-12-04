#!/usr/bin/env python3
"""
Generate launcher icon assets from a single source logo.

Produces three PNGs (in ./icons by default):

  app_icon.png             foreground composited on the background
                           → legacy launcher icon / iOS base (opaque, square)
  app_icon_background.png  background layer only, default 432x432
                           → Android adaptive-icon <background>, full bleed,
                             no rounding (the OS masks it)
  icon_background.png      background layer only, default 1024x1024
                           → store listing / splash / PWA background,
                             optional rounded corners via --bg-radius

Foreground is extracted with the same flood-fill as remove_bg_resize.py
(or --ai with rembg). It's scaled to occupy --fill of the canvas
(default 0.72 ≈ the Android adaptive-icon safe zone).

Install:  pip install pillow numpy scipy opencv-python
Optional: pip install rembg   (--ai mode)

Examples:
  python make_icons.py logo.png
  python make_icons.py logo.png --color "#0E7C66"
  python make_icons.py logo.png --color "#0E7C66" --color-end "#064E3B"
  python make_icons.py logo.png --color none              # transparent app_icon only
  python make_icons.py logo.png --ai --color "#1E40AF"
  python make_icons.py logo.png --app-size 1024x1024 \\
                                --adaptive-bg-size 432x432 \\
                                --icon-bg-size 1024x1024 \\
                                --bg-radius 180
"""
import argparse
from pathlib import Path

import cv2
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as ndi


# ---------- helpers ---------------------------------------------------------

def _hex_to_rgb(value: str) -> tuple:
    """'#rgb' or '#rrggbb' → (r, g, b, 255)."""
    v = value.strip().lstrip("#")
    if len(v) == 3:
        v = "".join(c * 2 for c in v)
    if len(v) != 6:
        raise ValueError(f"Unsupported colour {value!r} — use #RRGGBB or 'none'")
    return tuple(int(v[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


def _parse_size(value: str) -> tuple:
    w, h = value.lower().split("x")
    return int(w), int(h)


# ---------- foreground extraction (same logic as remove_bg_resize.py) ------

def _extract_foreground(img, min_bright=195, max_chroma=22,
                        min_speck=500, feather=1.0):
    img = img.convert("RGBA")
    arr = np.array(img)

    # Trust real transparency already in the source.
    if (arr[:, :, 3] < 250).sum() > arr.shape[0] * arr.shape[1] * 0.05:
        return img

    rgb = arr[:, :, :3].astype(np.int16)
    mx, mn = rgb.max(2), rgb.min(2)
    cand = (mn > min_bright) & ((mx - mn) < max_chroma)
    lab, _ = ndi.label(cand)

    edge_labels = np.unique(np.concatenate(
        [lab[0], lab[-1], lab[:, 0], lab[:, -1]]))
    edge_labels = edge_labels[edge_labels != 0]
    bg = np.isin(lab, edge_labels)
    fg = ndi.binary_fill_holes(~bg)

    lab2, n2 = ndi.label(fg)
    if n2:
        sizes = ndi.sum(fg, lab2, range(1, n2 + 1))
        fg = np.isin(lab2, [i + 1 for i, s in enumerate(sizes) if s > min_speck])

    alpha = cv2.erode(fg.astype(np.uint8) * 255, np.ones((3, 3), np.uint8))
    if feather > 0:
        alpha = cv2.GaussianBlur(alpha, (0, 0), feather)

    return Image.fromarray(np.dstack([arr[:, :, :3], alpha]), "RGBA")


def _ai_foreground(img):
    from rembg import remove
    return remove(img).convert("RGBA")


def _crop_alpha(img: Image.Image) -> Image.Image:
    box = img.getchannel("A").getbbox()
    return img.crop(box) if box else img


# ---------- background + composition ---------------------------------------

def _make_background(size, color_start, color_end=None, radius=0):
    """Solid or vertical-gradient RGBA fill; radius>0 rounds the corners."""
    w, h = size
    if color_end is None:
        color_end = color_start
    start = np.array(color_start, dtype=np.float32)
    end = np.array(color_end, dtype=np.float32)
    t = np.linspace(0, 1, h, dtype=np.float32).reshape(h, 1, 1)
    grad = (start.reshape(1, 1, 4) * (1 - t) + end.reshape(1, 1, 4) * t)
    grad = np.repeat(grad.astype(np.uint8), w, axis=1)
    img = Image.fromarray(grad, "RGBA")

    if radius > 0:
        radius = min(radius, min(w, h) // 2)
        mask = Image.new("L", (w, h), 0)
        ImageDraw.Draw(mask).rounded_rectangle(
            (0, 0, w - 1, h - 1), radius=radius, fill=255)
        img.putalpha(mask)
    return img


def _compose(foreground, canvas_size, background, fill_ratio):
    """Centre the cropped foreground on `background` at `fill_ratio` of the canvas."""
    w, h = canvas_size
    fg = _crop_alpha(foreground)
    target = max(1, int(min(w, h) * fill_ratio))
    scale = min(target / fg.width, target / fg.height)
    if abs(scale - 1) > 1e-3:
        fg = fg.resize(
            (max(1, round(fg.width * scale)),
             max(1, round(fg.height * scale))),
            Image.LANCZOS,
        )
    out = background.copy()
    out.alpha_composite(fg, ((w - fg.width) // 2, (h - fg.height) // 2))
    return out


# ---------- CLI -------------------------------------------------------------

def main():
    p = argparse.ArgumentParser(
        description=__doc__,
        formatter_class=argparse.RawDescriptionHelpFormatter,
    )
    p.add_argument("source", help="source logo image")
    p.add_argument("--out", default="icons",
                   help="output folder (default: ./icons)")
    p.add_argument("--color", default="#0E7C66",
                   help="background colour hex, or 'none' for transparent app_icon only")
    p.add_argument("--color-end",
                   help="second colour for a vertical gradient (default: same as --color)")
    p.add_argument("--app-size", default="1024x1024",
                   help="app_icon.png size (default 1024x1024)")
    p.add_argument("--adaptive-bg-size", default="432x432",
                   help="app_icon_background.png size (default 432x432)")
    p.add_argument("--icon-bg-size", default="1024x1024",
                   help="icon_background.png size (default 1024x1024)")
    p.add_argument("--bg-radius", type=int, default=0,
                   help="corner radius in px for icon_background.png only (0 = square)")
    p.add_argument("--fill", type=float, default=0.72,
                   help="foreground occupies this fraction of the canvas (default 0.72)")
    p.add_argument("--ai", action="store_true",
                   help="use rembg for foreground extraction")
    p.add_argument("--bright", type=int, default=195,
                   help="flood-fill bg min brightness (default 195)")
    args = p.parse_args()

    src = Image.open(args.source)
    fg = _ai_foreground(src) if args.ai else _extract_foreground(src, min_bright=args.bright)
    fg = _crop_alpha(fg)
    if fg.width < 2 or fg.height < 2:
        raise SystemExit("Foreground is empty — nothing to place on the icon.")

    out = Path(args.out)
    out.mkdir(parents=True, exist_ok=True)

    if args.color.strip().lower() == "none":
        size = _parse_size(args.app_size)
        canvas = Image.new("RGBA", size, (0, 0, 0, 0))
        app_icon = _compose(fg, size, canvas, args.fill)
        app_icon.save(out / "app_icon.png")
        print(f"app_icon.png             {app_icon.width}x{app_icon.height}  (transparent)")
        print("Skipped app_icon_background.png / icon_background.png (--color none).")
        return

    start = _hex_to_rgb(args.color)
    end = _hex_to_rgb(args.color_end) if args.color_end else start

    # 1. app_icon.png — foreground on full-bleed background (square, opaque)
    app_size = _parse_size(args.app_size)
    app_bg = _make_background(app_size, start, end)
    app_icon = _compose(fg, app_size, app_bg, args.fill)
    app_icon.save(out / "app_icon.png")
    print(f"app_icon.png             {app_icon.width}x{app_icon.height}")

    # 2. app_icon_background.png — full bleed, no rounding (Android masks it)
    ab_size = _parse_size(args.adaptive_bg_size)
    ab = _make_background(ab_size, start, end)
    ab.save(out / "app_icon_background.png")
    print(f"app_icon_background.png  {ab.width}x{ab.height}")

    # 3. icon_background.png — full bleed, optional rounding (web / splash / PWA)
    ib_size = _parse_size(args.icon_bg_size)
    ib = _make_background(ib_size, start, end, radius=args.bg_radius)
    ib.save(out / "icon_background.png")
    print(f"icon_background.png      {ib.width}x{ib.height}")


if __name__ == "__main__":
    main()