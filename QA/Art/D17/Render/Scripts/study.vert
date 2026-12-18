#version 450 core
layout(location=0) in vec3 position;
layout(location=5) in vec4 r0;
layout(location=6) in vec4 r1;
layout(location=7) in vec4 r2;
uniform vec3 origin;
uniform float cell;
uniform int axis;
out vec3 grid;
void main(){
    vec4 point=vec4(position,1.);
    vec3 world=vec3(dot(r0,point),dot(r1,point),dot(r2,point));
    grid=(world-origin)/cell;
    vec2 plane=axis==0 ? grid.xy : axis==1 ? grid.xz : grid.yz;
    gl_Position=vec4(plane/256.,.5,1.);
}
