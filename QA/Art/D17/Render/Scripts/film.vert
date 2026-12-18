#version 450 core
layout(location=0) in vec3 position;
layout(location=1) in vec3 normal;
layout(location=2) in vec2 uv;
layout(location=3) in vec3 color;
layout(location=4) in vec3 props;
layout(location=5) in vec4 r0;
layout(location=6) in vec4 r1;
layout(location=7) in vec4 r2;
uniform vec3 eye,rightV,upV,dir;
out vec3 W,N,C,M;
out vec2 st;
flat out vec3 anchor;
uniform bool mirrorCourt;
uniform float waterZ;
void main(){
 mat3 transform=transpose(mat3(r0.xyz,r1.xyz,r2.xyz));
 W=transform*position+vec3(r0.w,r1.w,r2.w);
 anchor=vec3(r0.w,r1.w,r2.w);
 gl_ClipDistance[0]=mirrorCourt?W.z-(waterZ+.007):1.;
 N=transpose(inverse(transform))*normal;C=color;M=props;st=uv;
 vec3 v=W-eye;
 gl_Position=vec4(dot(v,rightV),-dot(v,upV),.042,dot(v,dir));
}
