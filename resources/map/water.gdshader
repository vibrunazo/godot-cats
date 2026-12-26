shader_type canvas_item;
// The lake and the river of the level map: the painted ripples drift with the current, and the sun glints on them.
// The pictures come from tools/map_art/water.py. TEXTURE is the water without its ripples.

uniform sampler2D ripples : filter_linear_mipmap;
uniform sampler2D current : filter_linear;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
/// Size of the ripples picture in its pixels.
uniform vec2 picture_size = vec2(624.0, 1584.0);
/// How fast the river runs, in pixels of the picture per second.
uniform float speed = 26.0;
/// How long ripples travel before they start over, in seconds. Two sets take turns, so nobody sees them do it.
uniform float travel_time = 2.4;
/// How strong the ripples are. The painting has 1.
uniform float ripple_strength = 1.15;
/// How far the water sways, in pixels of the picture.
uniform float sway = 1.6;
/// Brightness of the glints.
uniform float glints = 0.42;

vec3 ripples_at(vec2 pixel) {
	return texture(ripples, pixel / picture_size).rgb * 2.0 - 1.0;
}

void fragment() {
	vec4 water = texture(TEXTURE, UV);
	vec2 pixel = UV * picture_size;
	vec3 here = texture(current, UV).rgb;
	vec2 flow = (here.rg - 0.5) * 3.0 * speed;

	// Small waves everywhere, also where the current stands still.
	vec2 wave = vec2(
		sin(pixel.y * 0.11 + TIME * 1.7) + sin(pixel.x * 0.07 + pixel.y * 0.05 - TIME * 1.1),
		sin(pixel.x * 0.09 - TIME * 1.4) + sin(pixel.y * 0.08 - pixel.x * 0.04 + TIME * 1.9));
	pixel += wave * 0.5 * sway;

	// The patchy delay keeps the whole river from starting over at once.
	float turn = TIME / travel_time + here.b;
	float first = fract(turn);
	float second = fract(turn + 0.5);
	float share = abs(first * 2.0 - 1.0);
	vec3 drifting = mix(ripples_at(pixel - flow * (first - 0.5) * travel_time), ripples_at(pixel - flow * (second - 0.5) * travel_time), share);
	// Two different sets of ripples weaken each other when mixed, the more so the farther they are apart.
	float apart = smoothstep(2.0, 10.0, length(flow) * 0.5 * travel_time);
	drifting *= mix(1.0, inversesqrt(share * share + (1.0 - share) * (1.0 - share)), apart);

	// Glints sit where two moving patterns meet. They are wider than high, as the water is seen from the side.
	vec2 place = pixel * vec2(0.55, 1.5) / 256.0;
	float glint = texture(noise, place + vec2(TIME * 0.020, TIME * 0.013)).g + texture(noise, place * 1.37 + vec2(-TIME * 0.017, TIME * 0.021)).g;
	// They stay where they are, so on running water they would hide that it runs.
	glint = smoothstep(1.46, 1.72, glint) * (1.0 - 0.85 * smoothstep(0.3, 0.9, length(flow) / speed));

	COLOR = vec4(water.rgb + drifting * ripple_strength + glint * glints * (0.4 + water.rgb), water.a);
}
