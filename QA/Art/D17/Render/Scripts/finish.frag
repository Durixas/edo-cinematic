#version 450 core
uniform sampler2D image0, zMap;
uniform vec3 curRay,curDx,curDy,advF,advDx,advDy,advEye;
uniform float span,fastGrid;
uniform int samples;
in vec2 uv;
out vec4 frag;
void main(){
 vec2 pix=1./vec2(textureSize(image0,0));
 vec3 col=vec3(0);
 for(int j=0;j<samples;j++)for(int k=0;k<samples;k++)
    col+=texture(image0,uv+pix*(vec2(j,k)-.5*float(samples-1))*(samples==2?1.30:1.)).rgb;
 col/=float(samples*samples);
 // Integrate residual screen travel of the shutter over stable depth layers.
 // Reject silhouettes instead of streaking the foreground across the sky.
 if(span>0.){
   float z=texture(zMap,uv).r;
   vec2 xy=2.*uv-1.;
   vec3 d=curRay+curDx*xy.x-curDy*xy.y+advEye*(z/.042);
   vec2 st=.5+.5*vec2(dot(d,advDx),-dot(d,advDy))/max(.05,dot(d,advF));
   vec2 dv=(st-uv);
   vec2 size=vec2(textureSize(image0,0))/float(samples);
   float trail=length(dv*size)*span;
   // Crossing a fine grille produces multiple alternating foreground and background samples.
   // Widen the footprint only on high-contrast, quickly moving projections.
   float sweep=length(dv*size);
   float len=clamp(.54*trail-.7,0.,size.x*.008);
   vec2 step0=dv/max(.001,sweep);
   float contrast=0.;
   for(int k=1;k<=4;k++){
     vec3 plus=texture(image0,uv+step0*float(k)*1.69).rgb;
     vec3 minus=texture(image0,uv-step0*float(k)*1.69).rgb;
     contrast=max(contrast,max(length(plus-col),length(minus-col)));
   }
   float grille=smoothstep(.22,.59,contrast)*smoothstep(3.,11.,sweep);
   len=mix(len,min(size.x*mix(.014,.028,fastGrid),mix(.46,.59,fastGrid)*sweep),grille);
   // Prevent high-frequency shutter bands on repetitive window bars and paper screens.
   // Widen in the direction of true projected motion only. At rest the filter is inert.
   len=max(len,fastGrid*clamp(.489*sweep-.35,0.,size.x*.065));
   if(len>.2){
     dv*=len/max(.001,length(dv*size));
     float total=1.23; vec3 c=1.23*col;
     int taps=len>30.?32:(len>14.?18:7);
     for(int k=-taps;k<=taps;k++){
       if(k==0)continue;
       float u=float(k)/float(taps);
       vec2 p=uv+dv*u;
       float dz=abs(texture(zMap,p).r-z);
       float w=(1.-.23*u*u)*(1.-(.91-.74*grille)*smoothstep(.027,.162,dz/max(z,.000001)));
       c+=w*texture(image0,p).rgb;
       total+=w;
     }
     col=mix(col,c/total,smoothstep(.2,1.3,len));
   }
 }
 vec3 halo=vec3(0);
 vec2 dr=vec2(1.,0.);mat2 turn=mat2(-.73737,.67549,-.67549,-.73737);
 for(int i=0;i<36;i++){
   dr=turn*dr;
   vec2 b=uv+dr*pix*(float(i)*.00058*float(textureSize(image0,0).x));
   vec4 q=texture(image0,b);
   halo+=q.rgb*(q.a*.87+.28*smoothstep(.85,1.,min(q.g,q.r)));
 }
 col+=(1.-col*.88)*halo/36.*.616;
 float lum=dot(col,vec3(.264,.665,.071));
 col=mix(vec3(lum),col,.968);
 col=(col-.47)*1.07+.489;
 col+=.022*vec3(.87,.41,-.09)*smoothstep(.47,.86,lum)+.013*vec3(-.14,.32,.88)*(1.-smoothstep(.05,.4,lum));
 col=col*(1.-.198*dot(uv-.5,uv-.5))+vec3(.014,.012,.021);
 frag=vec4(col,1.);
}
