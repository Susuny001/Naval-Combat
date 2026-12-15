shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec4 islands[17];
uniform int slots;
uniform float clock;
uniform vec2 chart_focus = vec2(6.5);
uniform float preview_mode = 0.;
uniform vec4 haze : source_color = vec4(.498,.670,.722,1.);
varying vec2 world;

void vertex() {
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;
}
float hash(vec2 p) {
	vec3 a=fract(p.xyx*vec3(.1031,.11369,.13787));
	a+=dot(a,a.yzx+19.19);
	return fract((a.x+a.y)*a.z);
}
float noise(vec2 p) {
	vec2 q=floor(p), f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(hash(q),hash(q+vec2(1.,0.)),f.x),
		mix(hash(q+vec2(0.,1.)),hash(q+1.),f.x),f.y);
}
void fragment() {
	vec2 p=world;
	float t=clock;
	vec3 eye=CAMERA_POSITION_WORLD-vec3(p.x,0.,p.y);
	float true_distance=length(eye);
	float distance_to_eye=mix(true_distance,length(p-chart_focus)*1.2,preview_mode);
	vec3 view=normalize(mix(eye/max(true_distance,.001),INV_VIEW_MATRIX[2].xyz,preview_mode));
	float glancing=clamp(1.-view.y,0.,1.);
	float shelf_noise=noise(p*.42+vec2(t*.018,-t*.013));
	float broken=noise(p*vec2(4.2,5.7)+vec2(t*.33,-t*.21));
	float phase_a=dot(p,vec2(6.1,13.7))+t*1.58+shelf_noise*2.1;
	float phase_b=dot(p,vec2(-13.6,8.3))-t*1.14+broken*.71;
	float phase_c=dot(p,vec2(20.1,28.6))+t*2.19;
	float aa=1.-smoothstep(.38,1.92,max(fwidth(phase_a),fwidth(phase_b)));
	float fine=1.-smoothstep(.52,1.8,fwidth(phase_c));
	vec2 slope=(vec2(.29,.67)*cos(phase_a)+vec2(-.65,.36)*cos(phase_b))*.096*aa;
	slope+=vec2(.48,.62)*cos(phase_c)*.030*fine;
	vec3 normal=normalize(vec3(-slope.x,1.,-slope.y));
	float fresnel=1.-clamp(dot(view,normal),0.,1.);
	fresnel=pow(fresnel,4.3);
	float shore=2.4;
	for (int i=0;i<17;i++) {
		if (i>=slots) { break; }
		vec3 isle=islands[i].xyz;
		vec2 delta=p-isle.xy;
		float max_reach=isle.z+1.4;
		float d2=dot(delta,delta);
		if (d2<max_reach*max_reach) { shore=min(shore,sqrt(d2)-isle.z); }
	}
	float bank=1.-smoothstep(.02,1.25,shore+.29*(shelf_noise-.5));
	float channel=.46+.29*(shelf_noise-.5)+.11*sin(dot(p,vec2(.12,.15))+.5);
	vec3 deep=vec3(.034,.214,.294);
	vec3 shoal=vec3(.155,.399,.387);
	vec3 sky=vec3(.39,.583,.64);
	vec3 c=mix(deep,shoal,channel+bank*.38);
	c*=1.-.22*(1.-smoothstep(-.035,.135,shore));
	float capillary=sin(phase_a+broken*2.8)*sin(phase_c+shelf_noise*4.+broken);
	c+=vec3(.015,.031,.037)*capillary*aa*fine;
	c+=vec3(.029,.048,.051)*(broken-.5);
	float pocket=pow(1.-abs(sin(phase_b*.51+broken*2.7))*abs(cos(phase_a*.42)),8.);
	c+=vec3(.034,.074,.068)*pocket*bank*aa;
	c=mix(c,sky,(.05+.62*fresnel)*(.80+.20*shelf_noise));
	// Wide sky glint and small, anti-aliased wind-ripple highlights.
	vec3 sunlight=normalize(vec3(-.42,.65,-.63));
	float glint=max(0.,dot(reflect(-view,normal),sunlight));
	float soft=pow(glint,10.);
	float sparkling=pow(glint,62.)*smoothstep(.47,.77,broken)*aa;
	c+=vec3(.105,.118,.097)*soft+vec3(.24,.22,.16)*sparkling;
	float wash=shore+.031*sin(t*1.4+phase_a)-.115*(broken-.52);
	float primary=(1.-smoothstep(.017,.095,abs(wash-.048)))*smoothstep(.29,.78,broken);
	float residue=(1.-smoothstep(.021,.081,abs(wash-.191)))*smoothstep(.58,.82,broken);
	float foam=(primary*.54+residue*.27)*(1.-smoothstep(.68,1.30,glancing));
	c=mix(c,vec3(.66,.735,.678),foam);
	float chart_edge=min(min(p.x,13.-p.x),min(p.y,13.-p.y));
	float outside=1.-smoothstep(-.01,.45,chart_edge);
	c*=1.-.12*outside;
	float dashed=smoothstep(.34,.44,fract((p.x+p.y)*3.));
	float trace=(1.-smoothstep(.011,.032,abs(chart_edge)))*dashed;
	c=mix(c,vec3(.49,.61,.58),.33*trace);
	float mist=smoothstep(22.,86.,distance_to_eye);
	vec3 display_color=clamp(c,0.,1.);
	if (!OUTPUT_IS_SRGB) { display_color=pow(display_color,vec3(2.2)); }
	ALBEDO=mix(display_color,haze.rgb,mist);
}
