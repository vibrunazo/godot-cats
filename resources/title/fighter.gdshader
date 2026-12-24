shader_type canvas_item;
// A fighter of the title painting: breathes, leans, moves its limbs and its cloth, and lunges at the enemy.
#include "res://resources/title/motion.gdshaderinc"

varying vec4 tint;

void vertex() {
	tint = COLOR;
	lean = lean_now();
	parts_ab = parts_ab_now();
	parts_c = parts_c_now();
}

void fragment() {
	COLOR = texture(TEXTURE, UV - motion(origin + UV * picture_size) / picture_size) * tint;
}
