shader_type canvas_item;

// CRT monitor feel: barrel curvature, scanlines, vignette, plus a
// transient glitch (RGB split + line displacement) driven from GDScript,
// and the tube switching on/off: the picture is squeezed into a glowing
// line (power_y -> 0) and then a dot (power_x -> 0).
// Applied to the SubViewportContainer showing the game, so it samples the
// game's render texture (TEXTURE) - no per-frame screen copy.

uniform float scanline_strength : hint_range(0.0, 1.0) = 0.15;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.35;
uniform float curvature : hint_range(0.0, 0.5) = 0.06;
uniform float glitch_intensity : hint_range(0.0, 1.0) = 0.0;
uniform float time_seconds = 0.0;
uniform float power_x : hint_range(0.0, 1.0) = 1.0;
uniform float power_y : hint_range(0.0, 1.0) = 1.0;
uniform float power_glow : hint_range(0.0, 1.0) = 0.0;

float hash(float n) {
	return fract(sin(n) * 43758.5453123);
}

void fragment() {
	vec2 uv = UV;
	vec2 centered = uv - 0.5;
	float dist2 = dot(centered, centered);
	uv += centered * dist2 * curvature;

	// Tube power: show the picture squeezed into the open part of the screen,
	// washed toward white by the beam glow, with a soft halo around it.
	vec2 open = max(vec2(power_x, power_y), vec2(0.002));
	vec2 from_mid = uv - 0.5;
	vec2 outside = max(abs(from_mid) - 0.5 * open, vec2(0.0));
	bool lit = outside.x == 0.0 && outside.y == 0.0;
	uv = 0.5 + from_mid / open;

	if (glitch_intensity > 0.0) {
		float band = floor(uv.y * 60.0);
		float jitter = hash(band + time_seconds * 37.0) - 0.5;
		if (hash(band + time_seconds * 11.0) < 0.25 * glitch_intensity) {
			uv.x += jitter * 0.06 * glitch_intensity;
		}
	}

	vec4 col;
	if (glitch_intensity > 0.05) {
		float shift = 0.004 * glitch_intensity;
		col.r = texture(TEXTURE, uv + vec2(shift, 0.0)).r;
		col.g = texture(TEXTURE, uv).g;
		col.b = texture(TEXTURE, uv - vec2(shift, 0.0)).b;
		col.a = texture(TEXTURE, uv).a;
	} else {
		col = texture(TEXTURE, uv);
	}

	float scan = sin(uv.y * 800.0) * 0.5 + 0.5;
	col.rgb *= 1.0 - scanline_strength * (1.0 - scan);

	float vig = smoothstep(0.95, 0.35, length(centered));
	col.rgb *= mix(1.0 - vignette_strength, 1.0, vig);

	if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
		col.rgb = vec3(0.0);
	}

	if (!lit) {
		col.rgb = vec3(0.0);
	}
	if (power_glow > 0.0) {
		col.rgb = mix(col.rgb, vec3(1.0, 0.98, 0.92), lit ? power_glow : 0.0);
		float halo = exp(-length(outside) * 70.0) * power_glow * 0.7;
		col.rgb += vec3(0.85, 0.9, 1.0) * (lit ? 0.0 : halo);
	}

	COLOR = col;
}
