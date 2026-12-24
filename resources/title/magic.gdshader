shader_type canvas_item;
render_mode blend_add;
// The magic flame in the wizard's hand. It licks upward and pulses, and follows the hand.
#include "res://resources/title/motion.gdshaderinc"

varying vec4 tint;

void vertex() {
	tint = COLOR;
	lean = lean_now();
	parts_ab = parts_ab_now();
	parts_c = parts_c_now();
}

void fragment() {
	vec2 point = origin + UV * picture_size;
	vec2 from = point - motion(point);
	float height = clamp(1.0 - UV.y, 0.0, 1.0);
	from.x += height * (11.0 * sin(point.y * 0.035 + TIME * 7.0) + 6.0 * sin(point.y * 0.081 + TIME * 11.3));
	from.y += height * 9.0 * sin(point.x * 0.045 + point.y * 0.03 + TIME * 8.1);
	float pulse = 1.15 + 0.22 * sin(TIME * 5.3) + 0.16 * sin(TIME * 12.7 + 1.0);
	COLOR = vec4(texture(TEXTURE, (from - origin) / picture_size).rgb * tint.rgb * pulse, tint.a);
}
