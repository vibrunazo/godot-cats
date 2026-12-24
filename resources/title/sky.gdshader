shader_type canvas_item;
// The sky behind the fighters: clouds roll by where the drift picture is white.

uniform sampler2D drift : filter_linear, repeat_disable;
uniform vec2 wind = vec2(-15.0, 2.0); // pixels of the painting per second
uniform float turn = 9.0; // seconds until a cloud starts over, hidden by a second copy

const vec2 PAINTING = vec2(2688.0, 1792.0);

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec2 flow = wind * turn / PAINTING * texture(drift, UV).r;
	float first = fract(TIME / turn);
	float second = fract(TIME / turn + 0.5);
	vec3 a = texture(TEXTURE, UV - flow * (first - 0.5)).rgb;
	vec3 b = texture(TEXTURE, UV - flow * (second - 0.5)).rgb;
	COLOR = vec4(mix(a, b, abs(2.0 * first - 1.0)), 1.0) * tint;
}
