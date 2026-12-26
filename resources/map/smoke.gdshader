shader_type canvas_item;
// Smoke from a chimney: puffs that rise, swell, drift with the wind and fray until they are gone. The mouth of the
// chimney is in the middle of the lower edge of the picture this is on, one puff above it.

const int PUFFS = 17;

uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
/// Size of the picture this is on, in pixels of the game.
uniform vec2 size = vec2(150.0, 170.0);
/// How long a puff lasts, in seconds.
uniform float life = 7.0;
/// Radius of a puff at first and at last, in pixels.
uniform float radius_start = 6.0;
uniform float radius_end = 24.0;
/// How far the wind has carried a puff to the side at last, in pixels.
uniform float wind = 45.0;
uniform float strength : hint_range(0.0, 1.0) = 0.92;
uniform vec3 lit : source_color = vec3(1.0, 0.985, 0.95);
uniform vec3 shaded : source_color = vec3(0.76, 0.78, 0.84);
/// Moves this smoke to another moment, so two chimneys do not puff alike.
uniform float moment = 0.0;

vec2 random(float seed) {
	return fract(sin(vec2(seed * 12.9898, seed * 78.233)) * 43758.5453) * 2.0 - 1.0;
}

void fragment() {
	vec2 pixel = vec2((UV.x - 0.5) * size.x, (1.0 - UV.y) * size.y - radius_start);
	float height = size.y - radius_start - radius_end * 1.3;
	float clock = (TIME + moment) / life;
	vec3 color = vec3(0.0);
	float cover = 0.0;
	// From the newest puff to the oldest, each behind the ones before it.
	for (int i = 0; i < PUFFS; i++) {
		float birth = floor(clock * float(PUFFS)) - float(i);
		float age = clock - birth / float(PUFFS);
		vec2 chance = random(mod(birth, 97.0) + 1.0);
		vec2 center = vec2(wind * age * age + (chance.x * 9.0 + 5.0 * sin(TIME * 0.9 + moment + age * 5.0)) * age, height * age * (1.2 - 0.2 * age));
		float radius = mix(radius_start, radius_end, pow(age, 0.6)) * (1.0 + 0.2 * chance.y);
		vec2 away = (pixel - center) / radius;
		if (dot(away, away) > 2.2) {
			continue;
		}
		float fray = textureLod(noise, away * 0.11 + chance * 0.5 + vec2(0.0, -TIME * 0.025), 0.0).r - 0.5;
		float body = 1.0 - dot(away, away) + fray * mix(1.0, 2.4, age);
		float puff = smoothstep(0.0, mix(0.6, 1.1, age), body) * smoothstep(0.0, 0.03, age) * pow(1.0 - age, 0.8);
		// Light from the top left, as on everything else.
		float light = smoothstep(-0.75, 0.75, dot(away, vec2(-0.6, 0.8)) + fray * 1.2);
		color += (1.0 - cover) * puff * mix(shaded, lit, light);
		cover += (1.0 - cover) * puff;
	}
	COLOR = vec4(color / max(cover, 0.001), cover * strength);
}
