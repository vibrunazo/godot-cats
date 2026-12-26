"""Gives a finished painting more land on all sides, for tablets and wide phones.

python widen.py canvas <painting> <canvas.jpg>          the painting on a larger gray canvas, for `run.py wide 3:2 <canvas.jpg>`
python widen.py join <painting> <widened> <result.png>  the untouched painting back in the middle of what came out

The canvas is 1935x1290 in the game's pixels, for screens from about 4:3 to 22:9. The game's 1664x768 lies in its middle.
"""
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

SIZE, CORNER = (1564, 1042), (110, 154)  # for a painting of 1344x756
SOFT = 14  # px: width of the soft edge between the two

job, painting, *rest = sys.argv[1:]
painting = Image.open(painting).convert("RGB")
if job == "canvas":
    canvas = Image.new("RGB", SIZE, "#808080")
    canvas.paste(painting, CORNER)
    canvas.save(rest[0], quality=96, subsampling=0)
else:
    wide = Image.open(rest[0]).convert("RGB").resize(SIZE, Image.LANCZOS)
    box = (*CORNER, CORNER[0] + painting.width, CORNER[1] + painting.height)
    middle = np.abs(np.asarray(wide.crop(box), float) - np.asarray(painting, float)).mean()
    mask = Image.new("L", SIZE, 0)
    ImageDraw.Draw(mask).rectangle([box[0] + 2 * SOFT, box[1] + 2 * SOFT, box[2] - 2 * SOFT, box[3] - 2 * SOFT], fill=255)
    mask = mask.filter(ImageFilter.GaussianBlur(SOFT))
    layer = wide.copy()
    layer.paste(painting, CORNER)
    Image.composite(layer, wide, mask).save(rest[1])
    print(f"average difference to the painting in the middle: {middle:.1f} of 255 (a shifted picture is far above 10)")
