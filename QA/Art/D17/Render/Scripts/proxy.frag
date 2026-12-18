#version 450 core
in vec3 W,N,C,M;
in vec2 st;
uniform vec3 eye;
out vec4 frag;
void main(){
 if(int(M.x+.5)==14){frag=vec4(.62,.84,1.,.133);return;}
 vec3 n=normalize(N);
 vec3 v=eye-W;
 if(dot(n,v)<0.)n=-n;
 float f=dot(n,normalize(vec3(-.44,-.58,.91)));
 vec3 col=(C*.93+.09)*(.82+.21*f+.09*max(f,0.));
 if(int(M.x+.5)==8)col=vec3(.09,.54,.73);
 col=mix(col,vec3(.57,.74,.85),1.-exp(-.00018*length(v)));
 frag=vec4(col,1.);
}
