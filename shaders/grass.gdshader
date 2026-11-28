shader_type spatial;
render_mode cull_disabled;

// ---------------------------------------------------------------------------
// Wind (driven by the on-screen controls)
// ---------------------------------------------------------------------------
// Normalised world-space XZ direction the wind blows toward.
uniform vec2 wind_direction = vec2(1.0, 0.0);
uniform float wind_strength : hint_range(0.0, 1.0) = 0.35;
uniform float wind_speed : hint_range(0.0, 3.0) = 1.0;
// Size of the large travelling gust field (smaller = bigger gusts).
uniform float gust_scale : hint_range(0.005, 0.3) = 0.05;
uniform float gust_strength : hint_range(0.0, 1.0) = 0.65;

// ---------------------------------------------------------------------------
// Blade colours
// ---------------------------------------------------------------------------
uniform vec3 color_base : source_color = vec3(0.075, 0.16, 0.035);
uniform vec3 color_tip : source_color = vec3(0.32, 0.5, 0.12);
uniform float color_variation : hint_range(0.0, 1.0) = 0.45;

varying float v_height;
varying float v_tint;

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

// Smooth value noise used for the gust field.
float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash12(i);
	float b = hash12(i + vec2(1.0, 0.0));
	float c = hash12(i + vec2(0.0, 1.0));
	float d = hash12(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

void vertex() {
	// Blade meshes are built with a height of exactly 1.0, so VERTEX.y is the
	// normalised height along the blade (0 at the root, 1 at the tip).
	float h = clamp(VERTEX.y, 0.0, 1.0);
	v_height = h;

	// Stable per-blade randomness (phase, stiffness, colour tint).
	float r1 = hash11(float(INSTANCE_ID) * 0.7317 + 11.13);
	float r2 = hash11(float(INSTANCE_ID) * 1.371 + 5.71);
	v_tint = r1;

	// World position of this blade's root, for the travelling gust field.
	vec3 wpos = MODEL_MATRIX[3].xyz;
	float t = TIME * wind_speed;

	// Large gusts rolling across the field along the wind direction.
	vec2 gp = wpos.xz * gust_scale - wind_direction * t * 1.5;
	float gust = value_noise(gp);
	gust = gust * gust * (3.0 - 2.0 * gust); // sharpen into gust bands
	float gust_fine = value_noise(gp * 3.7 + vec2(19.7, 7.3));

	// Per-blade flutter so not every blade moves in lockstep.
	float flutter = 0.5 + 0.5 * sin(t * (2.0 + 2.5 * r2) + r1 * 6.2831);

	// Total bend amplitude for this blade at this moment.
	float amp = wind_strength * (0.30 + gust_strength * gust + 0.25 * gust_fine + 0.22 * flutter);
	amp *= 0.75 + 0.5 * r2;
	// A barely-there idle shimmer so the field never looks frozen.
	amp += 0.012 * (0.5 + 0.5 * sin(t * 1.3 + r1 * 6.2831));
	amp = clamp(amp, 0.0, 1.35);

	// Tip bend angle in radians (how far over the blade leans).
	float theta = amp * 1.7;

	// Express the wind direction in the blade's local space so bending always
	// happens along the world wind direction regardless of the blade's yaw.
	vec3 wd_world = vec3(wind_direction.x, 0.0, wind_direction.y);
	vec2 wd_local = vec2(
		dot(wd_world, normalize(MODEL_MATRIX[0].xyz)),
		dot(wd_world, normalize(MODEL_MATRIX[2].xyz))
	);

	// Instance scales (used to keep the arc proportional to blade length).
	float hscale = length(MODEL_MATRIX[1].xyz);
	float wscale = max(length(MODEL_MATRIX[0].xyz), 0.0001);
	float to_world = hscale / wscale;

	// Constant-curvature circular arc: the blade keeps its length while it
	// bends over, instead of stretching like a rubber band.
	float k = theta;
	vec2 arc = vec2(0.0, h);
	if (abs(k) > 0.001) {
		arc = vec2((1.0 - cos(k * h)) / k, sin(k * h) / k);
	}

	VERTEX.y = arc.y;
	VERTEX.xz += wd_local * arc.x * to_world;

	// A little sideways wiggle at the tip.
	vec2 perp = vec2(-wd_local.y, wd_local.x);
	VERTEX.xz += perp * (0.035 * h * h * wind_strength * sin(t * 3.1 + r1 * 6.2831) * to_world);
}

void fragment() {
	// Soften normals toward world-up so the field reads as a mass of grass
	// rather than a collection of flat cards.
	vec3 up_view = normalize((INV_VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	NORMAL = normalize(mix(NORMAL, up_view, 0.3));

	// Colour: dark at the roots, lighter at the tips, plus per-blade variation
	// toward warmer/yellower blades.
	vec3 col = mix(color_base, color_tip, pow(v_height, 1.15));
	col = mix(col, col * vec3(1.25, 1.1, 0.55), v_tint * color_variation);
	col *= 0.75 + 0.5 * v_tint;

	// Fake ambient occlusion: blades shade each other near the ground.
	float ao = mix(0.35, 1.0, pow(v_height, 0.85));
	ALBEDO = col * ao;
	ROUGHNESS = 0.72;
	METALLIC = 0.0;
}
