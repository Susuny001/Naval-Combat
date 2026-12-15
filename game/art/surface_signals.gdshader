shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
uniform sampler2D grain_atlas : repeat_enable,filter_linear_mipmap;
uniform float phase;
varying vec4 style;
varying vec4 tint;
varying vec2 world;
void vertex() {
	style = INSTANCE_CUSTOM;
	tint = COLOR;
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xz;
}
void fragment() {
	vec2 p = UV*2.-1.;
	float r = length(p);
	float density = texture(grain_atlas, world*vec2(12.,18.)+vec2(phase*.09,-phase*.06)).g;
	float a = 0.;
	if (style.x < .25) {
		// Twin wakes bend across the water rather than sitting on the HUD.
		float trail = UV.y;
		float center = .15 + trail*.69;
		float feather = 1.-smoothstep(.045+.028*trail,.17+.09*trail,abs(abs(p.x)-center));
		float ribbons = feather*.6 + exp(-abs(p.x)*6.)*.29;
		float rough = smoothstep(.28,.67,density+sin(trail*27.-phase*9.)*.097);
		a = ribbons*rough*smoothstep(.012,.12,trail)*(1.-smoothstep(.42,.994,trail));
	} else if (style.x < .56) {
		// Low, broken foam and an expanding ripple made by a splash.
		float s = style.y;
		float front = .08 + .77*s;
		float rim = 1.-smoothstep(.025,.067,abs(r-front+(density-.5)*.08));
		a = (rim*.83 + exp(-r*7.)*(1.-s)*.46)*(.37+.73*density)*(1.-s);
	} else if (style.x < .78) {
		// Quiet signal ring, reserved for a waypoint, build, or capture.
		float ring = 1.-smoothstep(.022,.058,abs(r-.78));
		a = ring*.83*smoothstep(.15,.58,sin(atan(p.y,p.x)*7.+phase)*.5+.5)*(1.-style.y);
	} else {
		// A still vessel at the water line: soft contact shadow and edge foam.
		a = exp(-r*r*4.8)*.51*(1.-smoothstep(.7,1.,r));
	}
	ALBEDO = tint.rgb;
	ALPHA = clamp(a*tint.a,0.,.80);
}
