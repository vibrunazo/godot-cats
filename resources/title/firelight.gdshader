shader_type canvas_item;
render_mode blend_add;
// Flickering light of a fire that is out of sight.

varying float flicker;

void vertex() {
	flicker = 0.62 + 0.16 * sin(TIME * 6.1) + 0.12 * sin(TIME * 9.7 + 1.3) + 0.1 * sin(TIME * 17.3 + 0.4);
}

void fragment() {
	COLOR.rgb *= flicker;
}
