shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// Shared, projected microfinish. Authored vertex colours remain the readable
// team palette; grain, wear and specular response become visible up close.
uniform sampler2D grain_atlas : repeat_enable, filter_linear_mipmap;
uniform int finish = 0;
uniform float border_fade = 0.;
varying vec3 model_pos;
varying vec3 model_n;
varying vec3 world_pos;
void vertex() {
    model_pos = VERTEX;
    model_n = NORMAL;
    world_pos = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment() {
    if (border_fade > 0.) {
        float nearby = 1. - smoothstep(3.7, 7.6, length(world_pos.xz-CAMERA_POSITION_WORLD.xz));
        float south = smoothstep(13.03, 13.92, world_pos.z);
        float dither = fract(52.9829189*fract(dot(floor(FRAGCOORD.xy),vec2(.06711056,.00583715))));
        if (dither < border_fade*max(nearby,south)) discard;
    }
    vec3 axis = abs(normalize(model_n));
    vec2 planar = axis.y > max(axis.x, axis.z) ? model_pos.xz :
        (axis.x > axis.z ? model_pos.zy : model_pos.xy);
    vec3 grain = texture(grain_atlas, planar * (finish == 3 ? vec2(14., 5.) : vec2(18., 18.))).rgb;
    vec3 stain = texture(grain_atlas, planar * vec2(2.6, 1.7) + vec2(.21, .7)).rgb;
    float speck = grain.r - .5;
    float wear = smoothstep(.32, .83, stain.g);
    vec3 base = COLOR.rgb;
    if (!OUTPUT_IS_SRGB) base = pow(base, vec3(2.2));
    float rough = .62;
    float metal = .0;
    float spec = .31;
    float relief = .075*speck + .052*(stain.g-.5);
    vec3 light_emit = vec3(0.);
    if (finish == 1) { // Oxidised naval steel.
        rough = .42 + .15*wear;
        metal = .63;
        spec = .57;
        relief = .14*speck + .12*(stain.g-.5);
    } else if (finish == 2) { // Poured stone, aggregate and splash staining.
        rough = .83;
        relief = .125*speck + .16*(stain.g-.5);
        base *= 1. - .10*wear;
        if (axis.y < .65 && model_pos.y < .23) {
            float wet = 1.-smoothstep(.035,.23,model_pos.y + (.5-stain.r)*.082);
            base = mix(base,base*vec3(.55,.63,.65),wet*.66);
            rough -= wet*.2;
        }
    } else if (finish == 3) { // Timber planks and grain.
        vec2 uv = axis.y>.75 ? model_pos.xz : planar;
        float board = fract(uv.x*32.);
        float joint = 1.-smoothstep(.008,.033,min(board,1.-board));
        float fiber = texture(grain_atlas,uv*vec2(26.,3.9)).r;
        rough = .64 + wear*.2;
        relief = .22*(fiber-.5) + .21*(stain.g-.5) - joint*.19;
    } else if (finish == 4) { // Tinted wheelhouse windows; cool glancing reflection.
        float fresnel = pow(1.-clamp(abs(dot(normalize(NORMAL),VIEW)),0.,1.), 2.4);
        vec3 cool = OUTPUT_IS_SRGB ? vec3(.27,.52,.61) : vec3(.06,.22,.31);
        base = mix(base,cool,.15+.57*fresnel);
        rough = .18 + grain.g*.14;
        metal = .18;
        spec = .72;
        light_emit = cool*(.04+.12*fresnel);
        relief = .036*speck;
    } else if (finish == 5) { // Weathered brass.
        rough = .35+wear*.24;
        metal = .58;
        spec = .55;
        relief = .13*speck+.18*(stain.g-.5);
    } else if (finish == 6) { // Fenders and deck anti-slip.
        rough = .94;
        relief = .22*speck;
    } else if (finish == 7) { // Rope; fine helical fibre pattern.
        rough = .97;
        relief = .23*speck + .11*sin((model_pos.y*6.+planar.x)*730.);
    } else if (finish == 8) { // Fresnel lens and running lamps.
        rough = .23;
        spec = .56;
        light_emit = base*.61;
        relief = 0.;
    } else if (finish == 9) { // Layered coastal vegetation.
        rough = .73;
        relief = .18*speck + .17*(stain.g-.5);
    }
    ALBEDO = clamp(base*(1.+relief),0.,1.);
    ROUGHNESS = rough;
    METALLIC = metal;
    SPECULAR = spec;
    AO = .9 + .10*stain.b;
    EMISSION = light_emit;
}
