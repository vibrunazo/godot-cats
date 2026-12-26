shader_type canvas_item;
// Wind over the painted land of the level map. Gusts travel across it: flowers, wheat and trees bend as they pass and
// swing back, and light runs over wheat and grass. The painting itself is bent. tools/map_art/wind.py marks what moves.

/// Red: how far things bend. Green: how much leaves flutter. Blue: how much light the gusts bring.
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
uniform float flutter = 1.1;
/// How much brighter the strongest gust makes wheat.
uniform float shine = 0.3;

void fragment() {
	vec3 here = texture(moves, UV).rgb;
	vec2 moved = vec2(0.0);
	float light = 1.0;
	if (here.r + here.g + here.b > 0.01) {
		vec2 pixel = UV * size;
		float gust = smoothstep(0.4, 0.85, textureLod(noise, (pixel - wind * TIME) / gust_size, 0.0).r);
		// Things lean with the gust and swing about that. Neighbors swing one after the other.
		float swing = sin(TIME * 2.6 - pixel.x * 0.045 - pixel.y * 0.02) + 0.5 * sin(TIME * 4.3 - pixel.x * 0.08 + pixel.y * 0.06);
		float lean = gust * 0.75 + swing * (0.1 + 0.2 * gust);
		vec2 leaves = vec2(
			sin(TIME * 5.1 + pixel.x * 0.42 + pixel.y * 0.23) + sin(TIME * 3.7 - pixel.x * 0.19 + pixel.y * 0.51),
			sin(TIME * 4.6 - pixel.x * 0.33 + pixel.y * 0.37)) * (0.25 + 0.75 * gust);
		moved = here.r * bend * lean * vec2(1.0, 0.22) + here.g * flutter * 0.5 * leaves;
		// Wheat shows its bright side when it bends.
		light = 1.0 + here.b * shine * (gust - 0.25);
	}
	COLOR = vec4(texture(TEXTURE, UV - moved / size).rgb * light, 1.0);
}
