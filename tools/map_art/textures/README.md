# Level map materials

These 22 grayscale tiles are original procedural artwork, released under
[CC0 1.0 Universal](https://creativecommons.org/publicdomain/zero/1.0/).
They can be used, modified and distributed in commercial games without attribution.
This dedication covers the generated tile PNGs only. The map designs and the game's existing artwork are separate.

Run `python tools/map_art/textures/generate.py` to regenerate the tiles with NumPy,
SciPy and Pillow. The generator uses a fixed seed, periodic noise, wrapped stamps and
analytic patterns. It reads no images. The tiles are already included for ordinary builds.

With Affinity's MCP server running and `CATS_DESIGN_DIR` pointing at the template folder,
run `python tools/affinity/build.py level_map --preview --only van stops` from the project root.
Other names after `--only`, such as `ground` or `temple`, draw parts of the first map, which a
painting has replaced in the game.

The map script uses one texel per export pixel by default. Adjust the swatches near
the top of `tools/affinity/level_map.js` to change opacity, orientation or scale.
In a saved design, expand the material's parent and toggle the `texture_` children
or change their opacity. The narrow shoreline and garden borders use inset bitmap
strokes directly above the corresponding rim. Fine base grain is the noise slider
on the underlying fill. The road's gravel and pebbles are separate curves under
**map → route → road**. The offset inner shadow and light outer shadow on the road
give the dirt a recessed edge. No external texture files are needed to edit a design.
