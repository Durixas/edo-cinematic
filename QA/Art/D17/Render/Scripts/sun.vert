#version 450 core
layout(location=0) in vec3 position;
layout(location=5) in vec4 r0;
layout(location=6) in vec4 r1;
layout(location=7) in vec4 r2;
uniform vec3 sun,east,north,bound;
void main(){
 vec3 w=transpose(mat3(r0.xyz,r1.xyz,r2.xyz))*position+vec3(r0.w,r1.w,r2.w);
 gl_Position=vec4((vec2(dot(w,east),dot(w,north))-bound.xy)/bound.z,.5+dot(w,sun)/7900.,1.);
}
