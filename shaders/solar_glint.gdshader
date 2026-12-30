shader_type canvas_item;
render_mode blend_add, unshaded;

// Separate, finite lens elements. No full-screen veil or dust overlay.
uniform float glass = 0.;
void fragment() {
	vec2 p=2.*UV-1.;
	float r=length(p);
	float shade=1.-smoothstep(.55,1.,r);
	float k=0.;
	if (glass<.5) {
		vec2 q=abs(p);
		vec2 u=abs(mat2(vec2(.7071,.7071),vec2(-.7071,.7071))*p);
		float vane=min(q.x,q.y);
		float diagonal=min(u.x,u.y);
		k=.45*exp(-17.*r)+(.23*exp(-232.*vane)+.13*exp(-200.*diagonal))*exp(-3.8*r);
	} else {
		float a=atan(p.y,p.x+.00001);
		float iris=r*cos(mod(a+.3927,.7854)-.3927);
		k=.028*(1.-smoothstep(.62,.77,iris))+.041*exp(-57.*abs(iris-.71));
	}
	COLOR=vec4(COLOR.rgb,COLOR.a*shade*k);
}
