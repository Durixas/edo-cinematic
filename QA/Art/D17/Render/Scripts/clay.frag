#version 450 core
in vec3 W,N,C,M;
in vec2 st;
uniform vec3 eye;
out vec4 frag;
void main(){
 if(int(M.x+.5)==14){frag=vec4(.59,.82,.92,.16);return;}
 vec3 n=normalize(N),v=normalize(eye-W);
 if(dot(v,n)<0.)n=-n;
 float key=.5+.5*dot(n,normalize(vec3(.33,-.77,1.)));
 float a=.23+.37*key+.12*abs(dot(n,v))+.225*dot(C,vec3(.3,.55,.15));
 if(M.y>.78)a=.94;
 frag=vec4(vec3(.985,1.,1.02)*a,1.);
}

