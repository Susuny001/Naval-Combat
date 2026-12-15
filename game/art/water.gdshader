shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec4 islands[17];
uniform int slots;
uniform float clock;
uniform vec4 haze : source_color = vec4(.498,.670,.722,1.);
varying vec2 world;
void vertex() {
    world = (MODEL_MATRIX*vec4(VERTEX,1.)).xz;
}
float hash(vec2 p) {
    vec3 a = fract(p.xyx * vec3(.1031,.11369,.13787));
    a += dot(a, a.yzx+19.19);
    return fract((a.x+a.y)*a.z);
}
float noise(vec2 p){
    vec2 q = floor(p), f = fract(p);
    f = f*f*(3.-2.*f);
    return mix(mix(hash(q), hash(q+vec2(1,0)), f.x),mix(hash(q+vec2(0,1)),hash(q+1.),f.x),f.y);
}
void fragment(){
    vec2 p=world;
    float t=clock;
    float n=noise(p*.84 + vec2(t*.052,0.));
    float w=noise(p*vec2(2.7,5.6)+vec2(t*.2,-t*.26));
    float f=noise(p*vec2(4.4,11.8)+w*.7+vec2(t*.49,t*.27));
    float rip=sin(p.y*14.+w*3.+t*1.31+sin(p.x*8.+t*.6))*.5+.5;
    float k = min(min(p.x,13.-p.x),min(p.y,13.-p.y));
    float shore=50.; float shadow=50.;
    for(int i=0;i<17;i++){
        if (i>=slots) {break;}
        vec3 isle=islands[i].xyz;
        vec2 delta=p-isle.xy;
        shore=min(shore,length(delta)-isle.z);
        shadow=min(shadow,length(delta-vec2(.12,-.09))-isle.z*.89);
    }
    vec3 deep=vec3(.028,.215,.355);
    vec3 aqua=vec3(.055,.655,.73);
    float radial=length((p-vec2(5.3,5.5))*.091);
    float shallows=clamp(.54+.29*n+.08*w-.32*radial+.42*exp(-max(0.,shore)*1.74),0.,1.);
    vec3 c=mix(deep,aqua,shallows);
    c=mix(c,vec3(.114,.829,.764),.72*(1.-smoothstep(.0,1.23,shore+.26*n)));
    c*=.968+.049*rip+.1*(f-.42);
    float caustic=1.-smoothstep(.015,.068,abs(w+f*.23-.68));
    c+=vec3(.021,.06,.045)*caustic*shallows;
    float sunlight=exp(-pow(abs(p.x+p.y*.36-7.-n),2.)*.161);
    c+=vec3(.085,.091,.062)*sunlight;
    c+=vec3(.45,.50,.43)*smoothstep(.69,.80,.48*f+.29*w+.23*rip)*(.22+.85*sunlight);
    float line=shore+.032*sin(t*2.+p.x*16.)-.067*f;
    float foam=1.-smoothstep(.02,.056,abs(line-.052));
    foam+=max(0.,1.-smoothstep(.004,.027,abs(line-.2)))*smoothstep(.22,.51,f);
    c=mix(c,vec3(.78,1.,.929),clamp(foam*.81,0.,1.));
    c*=.69+.31*smoothstep(-.035,.178,shadow);
    float edge=1.-smoothstep(.013,.03,abs(k));
    float dots=1.-smoothstep(.13,.18,abs(fract((p.x+p.y)*4.)-.5));
    c*=.84+.16*smoothstep(-.37,.013,k);
    c=mix(c,vec3(.82,.986,.893),edge*(.14+.64*dots));
    float air = smoothstep(21.,87.,length(p-CAMERA_POSITION_WORLD.xz));
    ALBEDO=mix(clamp(c,0.,1.),haze.rgb,air);
}
