shader_type spatial;
// Juicy sword swipe: glowing crescent ribbon (tip-to-hilt arc mesh).
// UV.x runs tail(0) -> head/blade-tip-now(1); UV.y runs hilt(0) -> tip(1).
// The slash texture is a wispy streak mask panned along +x so energy
// streams toward the blade; vertex colour carries the tail fade
// (alpha is exactly 0 at the tail vertex, see combat_fx WeaponTrail).
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

uniform sampler2D slash_tex : filter_linear_mipmap, repeat_enable;
uniform vec4 swipe_tint : source_color = vec4(0.65, 0.85, 1.0, 1.0);
uniform vec4 core_tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float pan_speed = 2.6;   // texture x-pan, UV units per second
uniform float glow = 2.6;        // additive brightness (bloom-less glow)
uniform float fade = 1.0;        // whole-ribbon fade after the swing ends

void fragment() {
	// Step 5a: x-panning slash-texture mask (streams tail -> head).
	vec2 pan_uv = vec2(fract(UV.x - TIME * pan_speed), UV.y);
	float mask = texture(slash_tex, pan_uv).r;
	// Second, slower counter-layer breaks up banding / adds wisps.
	float mask2 = texture(slash_tex,
			vec2(fract(UV.x * 0.37 - TIME * pan_speed * 0.43),
			1.0 - UV.y)).r;
	mask = clamp(mask * 0.85 + mask2 * 0.45, 0.0, 1.0);
	// Crescent profile across the ribbon: bright near the tip edge
	// (UV.y -> 1), feathered to nothing at the hilt edge (UV.y -> 0),
	// with a hot core line just inside the tip edge.
	float edge = pow(clamp(UV.y, 0.0, 1.0), 2.6);
	float core = pow(clamp(1.0 - abs(UV.y - 0.86) * 4.5, 0.0, 1.0), 2.0);
	// Head flash: newest part of the arc burns brightest.
	float head = smoothstep(0.55, 1.0, UV.x);
	vec3 sat = pow(swipe_tint.rgb, vec3(1.6));
	vec3 col = sat * glow * (0.8 + 0.9 * head)
			* (0.7 + mask * 0.9)
			+ mix(sat, core_tint.rgb, 0.45) * core * 1.1;
	// COLOR.a = tail fade (0 at tail). Mask + edge shape the crescent.
	ALBEDO = col;
	ALPHA = COLOR.a * swipe_tint.a * fade * (0.05 + 0.95 * edge)
			* clamp(0.8 + mask * 0.9, 0.0, 1.0);
	EMISSION = col * ALPHA;
}
