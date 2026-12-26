"""Takes one area of an edited painting over into the original, so the rest stays exactly as it was.

python patch.py <original> <edited> <result.png> x,y x,y x,y ...   (corners around the area, in pixels)

An image model repaints the whole picture for a small edit and sometimes drops things nobody asked about.
Only what really differs inside the area is copied, with a soft edge.
"""
import sys

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

original, edited = (Image.open(path).convert("RGB") for path in sys.argv[1:3])
corners = [tuple(int(v) for v in arg.split(",")) for arg in sys.argv[4:]]
edited = edited.resize(original.size, Image.LANCZOS) if edited.size != original.size else edited
changed = ImageChops.difference(original, edited).convert("L").filter(ImageFilter.GaussianBlur(2)).point(lambda v: 255 if v > 14 else 0)
area = Image.new("L", original.size, 0)
ImageDraw.Draw(area).polygon(corners, fill=255)
mask = ImageChops.multiply(changed, area).filter(ImageFilter.MaxFilter(13)).filter(ImageFilter.MinFilter(5)).filter(ImageFilter.GaussianBlur(3))
result = Image.composite(edited, original, mask)
result.save(sys.argv[3])
moved = np.asarray(ImageChops.difference(original, result).convert("L")) > 0
left_out = (np.asarray(changed) > 0) & (np.asarray(mask) == 0)
print(f"changed {moved.mean():.1%} of the picture; differences left out: {left_out.mean():.1%}")
