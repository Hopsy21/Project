shader_type canvas_item;
// VHS efekt přes celou obrazovku: rozjetí barev, řádky, šum, vlnění a pruh „trackingu“
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float strength : hint_range(0.0, 2.0) = 0.4;
uniform float glitch : hint_range(0.0, 1.0) = 0.0;

float rand(vec2 co) { return fract(sin(dot(co, vec2(12.9898, 78.233))) * 43758.5453); }

void fragment() {
	vec2 uv = SCREEN_UV;
	float t = TIME;
	// vlnění řádků + občasný trhanec
	float wob = sin(uv.y * 180.0 + t * 7.0) * 0.0006 * strength;
	float band_y = fract(t * 0.07);
	float band = smoothstep(0.035, 0.0, abs(uv.y - band_y));
	wob += band * 0.006 * strength + (rand(vec2(floor(uv.y * 90.0), floor(t * 20.0))) - 0.5) * 0.03 * glitch;
	uv.x += wob;
	// rozjetí RGB
	float ca = 0.0016 * strength + 0.006 * glitch;
	vec3 col;
	col.r = texture(screen_tex, uv + vec2(ca, 0.0)).r;
	col.g = texture(screen_tex, uv).g;
	col.b = texture(screen_tex, uv - vec2(ca, 0.0)).b;
	// řádky
	float scan = 0.5 + 0.5 * sin(SCREEN_UV.y / SCREEN_PIXEL_SIZE.y * 1.57);
	col *= 1.0 - 0.10 * strength * scan;
	// šum
	float n = rand(SCREEN_UV * vec2(1.3, 0.7) + fract(t * 3.1));
	col += (n - 0.5) * 0.07 * strength + band * 0.08 * strength * n + glitch * (n - 0.5) * 0.25;
	// mírně vybledlé VHS barvy + vinětace
	col = mix(col, vec3(dot(col, vec3(0.3, 0.59, 0.11))), 0.12 * strength);
	col *= vec3(1.02, 1.0, 0.96);
	vec2 v = SCREEN_UV - 0.5;
	col *= 1.0 - dot(v, v) * 0.55 * strength;
	COLOR = vec4(col, 1.0);
}
