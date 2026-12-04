#!/usr/bin/env python3
"""
Remove a plain (white/light) background from images and optionally resize.

Install:   pip install pillow numpy scipy opencv-python
Optional:  pip install rembg   (AI mode, works on any background)

Examples:
  python remove_bg_resize.py cleaner.jpg handyman.jpg
  python remove_bg_resize.py *.jpg --width 720 --height 1000
  python remove_bg_resize.py *.jpg --size 720x1000 --pad --out ./done
  python remove_bg_resize.py photo.png --ai --width 512
"""
import argparse
from pathlib import Path

import cv2
import numpy as np
from PIL import Image
from scipy import ndimage as ndi


def remove_bg_flood(img, min_bright=195, max_chroma=22, min_speck=500, feather=1.0):
    """Remove light, neutral background connected to the image border."""
    rgb = np.array(img.convert("RGB")).astype(np.int16)
    mx, mn = rgb.max(2), rgb.min(2)

    # background-like pixels: bright and nearly grey/white (covers soft shadows too)
    cand = (mn > min_bright) & ((mx - mn) < max_chroma)
    lab, _ = ndi.label(cand)

    edge_labels = np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))
    edge_labels = edge_labels[edge_labels != 0]
    bg = np.isin(lab, edge_labels)

    # keep the subject solid (fills white shirts, shoe soles, etc.)
    fg = ndi.binary_fill_holes(~bg)

    # drop leftover specks from JPEG noise
    lab2, n2 = ndi.label(fg)
    if n2:
        sizes = ndi.sum(fg, lab2, range(1, n2 + 1))
        fg = np.isin(lab2, [i + 1 for i, s in enumerate(sizes) if s > min_speck])

    # eat the white halo by 1px, then feather the edge
    alpha = cv2.erode(fg.astype(np.uint8) * 255, np.ones((3, 3), np.uint8))
    if feather > 0:
        alpha = cv2.GaussianBlur(alpha, (0, 0), feather)

    out = np.dstack([rgb.astype(np.uint8), alpha])
    return Image.fromarray(out, "RGBA")


def remove_bg_ai(img):
    from rembg import remove  # pip install rembg
    return remove(img).convert("RGBA")


def resize(img, width=None, height=None, pad=False):
    """Resize keeping aspect ratio.
    - only width or height given: scale to that
    - both given, pad=False: fit inside the box
    - both given, pad=True : fit inside, centered on a transparent canvas of exactly WxH
    """
    w, h = img.size
    if not width and not height:
        return img

    if width and height:
        scale = min(width / w, height / h)
    else:
        scale = (width / w) if width else (height / h)

    new = img.resize((max(1, round(w * scale)), max(1, round(h * scale))), Image.LANCZOS)

    if width and height and pad:
        canvas = Image.new("RGBA", (width, height), (0, 0, 0, 0))
        canvas.paste(new, ((width - new.width) // 2, (height - new.height) // 2), new)
        return canvas
    return new


def crop_to_subject(img, margin=0):
    box = img.getchannel("A").getbbox()
    if not box:
        return img
    l, t, r, b = box
    return img.crop((max(0, l - margin), max(0, t - margin),
                     min(img.width, r + margin), min(img.height, b + margin)))


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("inputs", nargs="+", help="image files")
    p.add_argument("--out", default="output", help="output folder (default: ./output)")
    p.add_argument("--size", help="WIDTHxHEIGHT, e.g. 720x1000")
    p.add_argument("--width", type=int)
    p.add_argument("--height", type=int)
    p.add_argument("--pad", action="store_true", help="pad to exact WxH with transparency")
    p.add_argument("--trim", action="store_true", help="crop empty space around the subject first")
    p.add_argument("--ai", action="store_true", help="use rembg instead of flood-fill")
    p.add_argument("--bright", type=int, default=195, help="background min brightness (lower = more aggressive)")
    args = p.parse_args()

    width, height = args.width, args.height
    if args.size:
        width, height = map(int, args.size.lower().split("x"))

    out_dir = Path(args.out)
    out_dir.mkdir(parents=True, exist_ok=True)

    for f in args.inputs:
        img = Image.open(f)
        cut = remove_bg_ai(img) if args.ai else remove_bg_flood(img, min_bright=args.bright)
        if args.trim:
            cut = crop_to_subject(cut, margin=10)
        cut = resize(cut, width, height, args.pad)
        dst = out_dir / (Path(f).stem + ".png")  # PNG keeps transparency
        cut.save(dst)
        print(f"{f} -> {dst}  {cut.size[0]}x{cut.size[1]}")


if __name__ == "__main__":
    main()