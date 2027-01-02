@tool
extends TileMapLayer

class_name Scenery

## Things that stand or grow on the ground of a level, painted as tiles over the same cells as the road.
##
## Each kind of place has a tile set of its own in `assets/ground/`, such as `garden.tres` or `farm.tres`, made by
## `tools/ground/scenery.py`. A thing of several cells starts at the cell it is painted on and goes on to the right and down.
## Cats can stand on flat things such as flowers, but not on solid ones.

## Every cell that has something on it, and whether that is solid.
func get_covered() -> Dictionary[Vector2i, bool]:
	var covered: Dictionary[Vector2i, bool] = {}
	for cell: Vector2i in get_used_cells():
		var tile: TileData = get_cell_tile_data(cell)
		if tile == null:
			continue
		var solid: bool = tile.has_custom_data("solid") and tile.get_custom_data("solid")
		var atlas: TileSetAtlasSource = tile_set.get_source(get_cell_source_id(cell)) as TileSetAtlasSource
		var size: Vector2i = atlas.get_tile_size_in_atlas(get_cell_atlas_coords(cell)) if atlas != null else Vector2i.ONE
		for down: int in range(size.y):
			for across: int in range(size.x):
				var place: Vector2i = cell + Vector2i(across, down)
				covered[place] = solid or covered.get(place, false)
	return covered


## Whether something stands in this cell that leaves no room for a cat.
func is_solid(cell: Vector2i) -> bool:
	return get_covered().get(cell, false)
