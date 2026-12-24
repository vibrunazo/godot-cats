shader_type canvas_item;
// The ground behind the fighters: hot air shivers over the fires and the torn flag waves.

uniform vec4 fire = vec4(250.0, 960.0, 520.0, 260.0); // center and radius, in pixels of the painting
uniform vec4 flag = vec4(330.0, 735.0, 110.0, 70.0);

const vec2 PAINTING = vec2(2688.0, 1792.0);

varying vec4 tint;

float inside(vec2 point, vec4 area) {
	vec2 away = (point - area.xy) / area.zw;
	float far = clamp(dot(away, away), 0.0, 1.0);
	return (1.0 - far) * (1.0 - far);
}

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec2 point = UV * PAINTING;
	vec2 moved = 5.0 * inside(point, fire) * vec2(sin(point.y * 0.06 + TIME * 6.0), sin(point.x * 0.05 + point.y * 0.04 + TIME * 7.3));
	moved += vec2(4.0, 13.0) * inside(point, flag) * sin(point.x * 0.055 - TIME * 5.0);
	COLOR = texture(TEXTURE, UV - moved / PAINTING) * tint;
}
