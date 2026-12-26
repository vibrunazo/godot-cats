shader_type canvas_item;
// Rays of light that turn slowly behind something worth looking at.

uniform vec4 light : source_color = vec4(1.0, 0.85, 0.45, 1.0);
/** Rays around the middle. A whole number, or a seam shows. */
uniform float rays = 13.0;
/** Turns per second. */
uniform float turning = 0.02;

void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	float far = length(at);
	float around = fract((atan(at.y, at.x) / TAU + TIME * turning) * rays);
	float ray = smoothstep(0.42, 0.72, abs(around - 0.5) * 2.0);
	float fade = pow(max(1.0 - far, 0.0), 1.3);
	COLOR = vec4(light.rgb, light.a * fade * mix(0.35, 1.0, ray));
}
