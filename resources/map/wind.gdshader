shader_type canvas_item;
// Wind over the painted land of the level map. Gusts travel across it: trees, wheat, crops and flowers bend as they
// pass and swing back, and light runs over the wheat. Only those move, cut out of the painting by tools/map_art/wind.py,
// and the ground beside them stands still.

/// What is cut out (alpha), and the ground behind its edges (color).
uniform sampler2D cut : filter_linear;
/// Red: how far things bend. Green: how much leaves flutter. Blue: how much light the gusts bring. Alpha: where in its
/// swing a tree is, 0 for what waves like a field.
uniform sampler2D moves : filter_linear;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
/// Size of the map in pixels of the game.
uniform vec2 size = vec2(1935.0, 1290.0);
/// How fast the gusts travel, in pixels per second. The smoke of the chimneys drifts the same way.
uniform vec2 wind = vec2(120.0, 26.0);
/// Distance between two gusts, about, in pixels. They are wider across the wind than along it.
uniform vec2 gust_size = vec2(900.0, 1500.0);
/// How far a flower bends at most, in pixels.
uniform float bend = 5.0;
/// How far leaves flutter, in pixels.
uniform float flutter = 1.2;
/// How much brighter the strongest gust makes wheat.
uniform float shine = 0.3;

void fragment() {
	vec4 here = texture(moves, UV);
	vec2 moved = vec2(0.0);
	float light = 1.0;
	float covered = 0.0;
	vec4 ground = vec4(0.0);
	if (here.r + here.g > 0.01) {
		vec2 pixel = UV * size;
		float gust = smoothstep(0.4, 0.85, textureLod(noise, (pixel - wind * TIME) / gust_size, 0.0).r);
		// Not filtered, since the mean of two trees' swings would be that of neither.
		float tree = texelFetch(moves, ivec2(UV * vec2(textureSize(moves, 0))), 0).a;
		// In a field, neighbors swing one after the other. A tree swings as a whole.
		float swing = tree > 0.0
			? sin(TIME * 1.9 + tree * 40.0) + 0.4 * sin(TIME * 3.1 + tree * 70.0)
			: sin(TIME * 2.6 - pixel.x * 0.045 - pixel.y * 0.02) + 0.5 * sin(TIME * 4.3 - pixel.x * 0.08 + pixel.y * 0.06);
		float lean = gust * 0.75 + swing * (0.1 + 0.2 * gust);
		vec2 leaves = vec2(
			sin(TIME * 5.1 + pixel.x * 0.42 + pixel.y * 0.23) + sin(TIME * 3.7 - pixel.x * 0.19 + pixel.y * 0.51),
			sin(TIME * 4.6 - pixel.x * 0.33 + pixel.y * 0.37)) * (0.25 + 0.75 * gust);
		moved = (here.r * bend * lean * vec2(1.0, 0.22) + here.g * flutter * 0.5 * leaves) / size;
		// Wheat shows its bright side when it bends.
		light = 1.0 + here.b * shine * (gust - 0.25);
		covered = textureLod(cut, UV - moved, 0.0).a;
		ground = textureLod(cut, UV, 0.0);
	}
	vec3 still = mix(texture(TEXTURE, UV).rgb, ground.rgb, min(ground.a * 3.0, 1.0));
	COLOR = vec4(mix(still, texture(TEXTURE, UV - moved).rgb * light, covered), 1.0);
}
