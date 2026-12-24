// How a fighter of the title painting moves. All positions and distances are pixels of the 2688x1792 painting, so the
// same numbers work for every layer that belongs to a fighter (the wizard and the magic in its hand).

uniform vec2 origin; // top left corner of this layer in the painting
uniform vec2 picture_size; // size of this layer
uniform vec2 feet; // the point that stays on the ground
uniform float tall = 600.0; // from the feet to the top of the head
uniform float phase = 0.0; // keeps the fighters out of step
uniform vec2 sway = vec2(12.0, 7.0); // leaning sideways and breathing in
uniform float lunge = 0.0; // 0 at rest, 1 at the peak of a threat toward the enemy
uniform vec2 lunge_move = vec2(44.0, 10.0);
// Three body parts: center and radius, then how far they move, how fast, and how much a lunge moves them.
uniform vec4 part_a = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec4 part_a_move = vec4(0.0);
uniform vec4 part_b = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec4 part_b_move = vec4(0.0);
uniform vec4 part_c = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec4 part_c_move = vec4(0.0);
// Cloth or a tail: center and radius, then how far it moves, and which way the wave runs through it.
uniform vec4 cloth = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec4 cloth_move = vec4(0.0);
uniform float cloth_speed = 4.0;

// The movement at this moment, the same for the whole layer. Each shader's vertex() fills these in.
varying flat vec3 lean; // sideways, up and across the chest
varying flat vec4 parts_ab;
varying flat vec2 parts_c;

vec2 part_offset(vec4 move, float shift) {
	return move.xy * (sin(TIME * move.z + phase + shift) + lunge * move.w);
}

float inside(vec2 point, vec4 area) {
	vec2 away = (point - area.xy) / area.zw;
	float far = clamp(dot(away, away), 0.0, 1.0);
	return (1.0 - far) * (1.0 - far);
}

vec3 lean_now() {
	float breath = 0.5 + 0.5 * sin(TIME * 2.1 + phase);
	return vec3(sway.x * sin(TIME * 0.9 + phase * 1.7) + lunge * lunge_move.x, breath * sway.y - lunge * lunge_move.y, breath * 0.012);
}

vec4 parts_ab_now() {
	return vec4(part_offset(part_a_move, 0.6), part_offset(part_b_move, 1.9));
}

vec2 parts_c_now() {
	return part_offset(part_c_move, 3.1);
}

// How far the painting has moved at a point.
vec2 motion(vec2 point) {
	float up = clamp((feet.y - point.y) / tall, 0.0, 1.4);
	vec2 moved = vec2(lean.x * up * up, -lean.y * up);
	moved.x += (point.x - feet.x) * lean.z * smoothstep(0.1, 0.6, up);
	moved += parts_ab.xy * inside(point, part_a) + parts_ab.zw * inside(point, part_b) + parts_c * inside(point, part_c);
	moved += cloth_move.xy * inside(point, cloth) * sin(dot(point, cloth_move.zw) - TIME * cloth_speed + phase);
	return moved;
}
