"""Takes one area of an edited painting over into the original, so the rest stays exactly as it was.

python patch.py <original> <edited> <result> x,y x,y x,y ... [--at left,top,right,bottom]

The corners go around the area, in pixels of the original. With `--at`, the edited picture is a close-up of that part of
the original, which comes out sharper than editing the whole painting at once.
An image model repaints the whole picture for a small edit and sometimes drops things nobody asked about.
Only what really differs inside the area is copied, with a soft edge.
"""
import argparse

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
parser.add_argument("original")
parser.add_argument("edited")
parser.add_argument("result")
parser.add_argument("corners", nargs="+")
parser.add_argument("--at", help="left,top,right,bottom of the close-up in the original")
args = parser.parse_args()

original, edited = (Image.open(path).convert("RGB") for path in (args.original, args.edited))
corners = [tuple(int(v) for v in corner.split(",")) for corner in args.corners]
left, top, right, bottom = (int(v) for v in args.at.split(",")) if args.at else (0, 0, *original.size)
whole = original.copy()
whole.paste(edited.resize((right - left, bottom - top), Image.LANCZOS), (left, top))
edited = whole
# The largest difference of the three colors, since a purple robe can be just as bright as the brown fur that replaces it.
red, green, blue = ImageChops.difference(original, edited).split()
changed = ImageChops.lighter(ImageChops.lighter(red, green), blue).filter(ImageFilter.GaussianBlur(2)).point(lambda v: 255 if v > 14 else 0)
area = Image.new("L", original.size, 0)
ImageDraw.Draw(area).polygon(corners, fill=255)
mask = ImageChops.multiply(changed, area).filter(ImageFilter.MaxFilter(13)).filter(ImageFilter.MinFilter(5)).filter(ImageFilter.GaussianBlur(3))
result = Image.composite(edited, original, mask)
result.save(args.result, quality=95)
moved = np.asarray(ImageChops.difference(original, result).convert("L")) > 0
left_out = (np.asarray(changed) > 0) & (np.asarray(mask) == 0)
print(f"changed {moved.mean():.1%} of the picture; differences left out: {left_out.mean():.1%}")
