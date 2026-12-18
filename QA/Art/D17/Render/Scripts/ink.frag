#version 450 core
uniform sampler2D beauty,depths;
uniform vec3 eye,dir,rightV,upV,sun;
uniform int samples;
uniform float time;
in vec2 uv;
out vec4 frag;
float hash(vec2 p){vec3 q=fract(p.xyx*vec3(.1031,.1030,.0973));q+=dot(q,q.yzx+33.33);return fract((q.x+q.y)*q.z);}
float noise(vec2 p){
 vec2 a=floor(p),b=fract(p);b=b*b*(3.-2.*b);
 return mix(mix(hash(a),hash(a+vec2(1,0)),b.x),mix(hash(a+vec2(0,1)),hash(a+1.),b.x),b.y);
}
float cloud(vec2 p){
 float s=0.,k=.52;
 for(int i=0;i<6;++i){s+=k*noise(p);p=mat2(1.62,1.31,-1.31,1.62)*p;k*=.51;}
 return s;
}
// Two sheared, separated layers above the banks. Directional coordinates
// give the estuary, windows and the camera a shared, seam-free sky.
vec3 highClouds(vec3 ray,vec3 ground,float dusk,float sunDisk){
    if(ray.z<.002)return ground;
    vec2 x=ray.xy/(ray.z+.223);
    vec2 axis=vec2(.928,.373);
    vec2 y=vec2(dot(x,axis),dot(x,vec2(axis.y,-axis.x)));
    float power=cloud(y*vec2(.72,1.81)+vec2(-.0024,.0001)*time);
    y.y+=.172*(power-.48)+.061*y.x*y.x;
    float strand=cloud(y*vec2(2.64,9.37)+vec2(.0093,-.0001)*time+power*.34);
    float highPatch=smoothstep(.338,.726,power+.21*(strand-.42));
    float fibre=(.172*smoothstep(.436,.736,strand)+.072*smoothstep(.628,.691,strand))*highPatch;
    fibre*=smoothstep(.03,.42,ray.z)*(1.-smoothstep(.691,.87,ground.g));
    vec3 veil=mix(vec3(.834,.93,.986),vec3(.99,.556,.365),dusk);
    vec3 col=mix(ground,veil,fibre);
    float glow=pow(sunDisk,5.)*smoothstep(.101,.23,ray.z);
    col+=mix(vec3(.034,.018,.006),vec3(.105,.048,.017),dusk)*glow*(.47+.48*power);
    return col;
}
vec3 moonlight(vec3 ray,vec3 col,float disk){
    if(ray.z<.013)return col;
    vec2 q=ray.xy/(.245+ray.z);
    vec2 w=vec2(.0024,-.0004)*time;
    float haze=cloud(q*vec2(.84,2.41)+w);
    float cap=cloud(q*vec2(1.31,4.34)+haze*.34+w);
    float wash=cloud(q*vec2(1.31,4.34)+haze*.34+w+.069*sun.xy);
    float shade=smoothstep(.477,.681,cap)*smoothstep(.014,.17,ray.z);
    vec3 tint=mix(vec3(.101,.131,.238),vec3(.229,.298,.473),smoothstep(-.019,.099,cap-wash)*(.49+.51*pow(disk,3.)));
    return mix(col,tint,.415*shade*(1.-smoothstep(.971,.999,disk)));
}

// Sky dome shared by the camera and specular rays. Directions stay fixed in
// world azimuth. Cel banks use connected billows, cool cores and thin sunlit edges.
vec3 paintedBanks(vec3 ray,vec3 background,float dusk,float solar){
    if(ray.z<.004)return background;
    float th=.00083*time;
    vec3 d=vec3(mat2(cos(th),sin(th),-sin(th),cos(th))*ray.xy,ray.z);
    vec2 plane=d.xy/(d.z+.64);
    vec2 shear=plane*vec2(6.6,12.2)+vec2(.0017*time,0.);
    float thread=cloud(shear+noise(plane*6.2)*.83);
    float veil=smoothstep(.54,.79,thread)*smoothstep(.04,.43,d.z);
    vec3 milk=mix(vec3(.793,.909,.981),vec3(.982,.599,.486),dusk);
    vec3 col=mix(background,milk,.29*veil);
    // Low detached strips recede towards a luminous humid horizon.
    vec2 floorUV=d.xy/(.085+max(.0,d.z));
    float wisps=cloud(floorUV*vec2(.69,1.28)+.04*thread);
    float strata=smoothstep(.502,.63,wisps)*smoothstep(.007,.083,d.z)*(1.-smoothstep(.16,.356,d.z));
    col=mix(col,mix(vec3(.931,.966,1.),vec3(.932,.57,.462),dusk),strata*.7);
    vec2 uv=plane*27.;
    float fine=cloud(uv*1.85)-.49;
    vec2 shift=vec2(cloud(uv*.26),cloud(uv*.32+23.))-.5;
    vec3 r=normalize(d+vec3(shift*.031,shift.y*.021+fine*.011));
    float alpha=0.,lit=0.,high=0.;
    // The view vector samples staggered banks on two different altitude bands.
    for(int i=0;i<21;i++){
        float fi=float(i);
        bool upper=i>=14;
        float phase=upper?(fi-14.)*.8976+.26:fi*.448799;
        float seed=hash(vec2(fi,41.)),height=hash(vec2(fi,3.2));
        float slope=hash(vec2(47.1,fi+2.4));
        float angle=phase+(seed-.5)*.211+(slope-.5)*.12;
        vec3 cen=vec3(cos(angle),sin(angle),0.);
        float base=upper?.398+.31*height:.041+.213*height;
        float size=(upper?.117:.089)*(.51+1.02*seed);
        float lift=.37+.605*slope;
        if((upper && seed<.48)||(!upper && height<.135))continue;
        if(dot(d.xy,cen.xy)<.46||d.z<base-.055||d.z>base+size*2.96+.08)continue;
        vec3 axis=vec3(-cen.y,cen.x,0.);
        float x=dot(r,axis);
        if(abs(x)>size*2.86+.04)continue;
        float y=r.z-base-.025*shift.x;
        vec2 p=vec2(x,y/lift)/size;
        p.x+=.079*shift.y-.165*p.y*(height-.43);
        p.y+=.13*shift.x;
        float shape=-3.,value=-1.;
        for(int j=0;j<10;j++){
            float fj=float(j);
            float a=hash(vec2(fi+12.,fj)),b=hash(vec2(fj,fi+9.2));
            float x0=(fj-4.5)*.442+(a-.5)*.26;
            float arc=max(0.,1.-abs(x0-.84*(2.*height-1.))*(.33+.438*seed));
            float radius=.18+.34*b+.315*arc;
            float up=.027+.116*b+arc*(.197+.747*a);
            vec2 pp=(p-vec2(x0,up))/radius;
            pp.y*=.842+.675*hash(vec2(3.3+fi,fj-11.));
            pp.x*=.81+.27*b;
            float f=1.-dot(pp,pp);
            float nDotL=dot(pp,vec2(.56*dot(sun,axis)-.085,.72+.21*sun.z))+.27*sqrt(max(0.,f));
            if(f>shape){shape=f;value=nDotL;}
        }
        float rim=shape+.114*(cloud(uv*4.2+fine)-.48)+.56*fine+.19*(thread-.5)+.19*shift.y;
        float under=p.y+.14+.16*fine+.08*sin(p.x*4.9);
        float cover=smoothstep(-.09,.047,rim)*smoothstep(-.09,.1,under);
        float shade=.258*value+.202*(cloud(uv*.77+fine*.3)-.5)+.42*smoothstep(.03,1.53,under)+.19*fine+.078*thread+.16*shift.x;
        float crest=smoothstep(.23,.45,value)*(1.-smoothstep(.02,.31,rim))*smoothstep(.18,.55,under);
        cover*=smoothstep(.46,.56,dot(d.xy,cen.xy));
        lit=mix(lit,shade,cover);
        high=mix(high,crest,cover);
        alpha=max(alpha,cover);
    }
    vec3 dark=mix(vec3(.546,.699,.89),vec3(.335,.258,.439),dusk);
    vec3 paper=mix(vec3(.736,.832,.931),vec3(.706,.381,.422),dusk);
    vec3 white=mix(vec3(.891,.926,.964),vec3(1.12,.717,.405),dusk);
    vec3 bank=mix(dark,paper,.21+.73*smoothstep(-.02,.26,lit));
    bank=mix(bank,white,.84*smoothstep(.204,.468,lit));
    bank+=high*vec3(.048,.044,.038)+smoothstep(.42,.87,lit)*.024;
    bank=mix(bank,white,.31*pow(solar,12.));
    bank=mix(bank,col,.43*(1.-smoothstep(.016,.263,d.z)));
    return mix(col,bank,alpha*(.96-.086*smoothstep(.43,.81,d.z)));
}

vec3 sky(vec3 d){
 vec3 color=mix(vec3(.884,.939,.996),vec3(.217,.542,.827),smoothstep(-.081,.5,d.z));
 color=mix(color,vec3(.15,.324,.662),smoothstep(.44,1.,d.z));
 vec2 p=d.xy/max(.23,d.z+.23)*vec2(2.36,3.8)+vec2(.004,.001)*time;
 float a=cloud(p);
 float b=cloud(p+vec2(.07,.145));
 vec3 cumulus=mix(vec3(.66,.774,.91),vec3(.963,.97,.966),smoothstep(-.057,.072,a-b+.003));
 color=mix(color,cumulus,smoothstep(.532,.604,a)*smoothstep(.012,.139,d.z));
 float dusk=smoothstep(103.,135.,time),night=smoothstep(123.,148.3,time);
 float disk=max(0.,dot(d,sun));
 float cloudMask=smoothstep(.525,.603,a)*smoothstep(.012,.139,d.z);
 color+=vec3(1.,.93,.74)*(.3*pow(disk,12.)+.96*pow(disk,500.));
 vec3 amber=mix(vec3(1.,.601,.378),vec3(.268,.241,.518),smoothstep(.006,.43,d.z));
 amber=mix(amber,mix(vec3(.353,.216,.373),vec3(1.,.652,.423),smoothstep(-.05,.047,a-b)),cloudMask);
 amber+=vec3(1.,.702,.328)*(.42*pow(disk,14.)+pow(disk,1692.));
 color=mix(color,amber,dusk);
 vec3 midnight=mix(vec3(.166,.177,.333),vec3(.024,.039,.127),smoothstep(.016,.44,d.z));
 vec2 stars=d.xy/max(d.z+.31,.176)*246.;
 float dotStar=1.-smoothstep(.01,.17,length(fract(stars)-.5));
 midnight+=smoothstep(.967,1.,hash(floor(stars)))*dotStar*.41*smoothstep(.01,.28,d.z);
 midnight+=vec3(.462,.603,.815)*(.25*pow(disk,36.)+smoothstep(.99934,.99949,disk));
 midnight=mix(midnight,vec3(.119,.139,.249)+.112*smoothstep(-.051,.08,a-b),cloudMask*.53);
#ifdef ART_STUDY
 if(night<1.){
    vec3 day=mix(vec3(.889,.946,.991),vec3(.193,.57,.853),smoothstep(-.071,.419,d.z));
    day=mix(day,vec3(.092,.299,.621),smoothstep(.275,.976,d.z));
    vec3 pink=mix(vec3(1.051,.658,.387),vec3(.256,.232,.509),smoothstep(-.014,.508,d.z));
    color=paintedBanks(d,mix(day,pink,dusk),dusk,disk);
    color+=mix(vec3(1.,.965,.845),vec3(1.,.664,.348),dusk)*(.301*pow(disk,15.)+.961*pow(disk,569.));
 }
#endif
#ifdef ART_STUDY
 color=highClouds(d,color,dusk,disk);
 midnight=moonlight(d,midnight,disk);
#endif
 return mix(color,midnight,night);
}
void main(){
 float z=texture(depths,uv).r;
 vec3 ray=normalize(dir+(2.*uv.x-1.)*rightV-(2.*uv.y-1.)*upV);
 if(z<.0000005){frag=vec4(sky(ray),0);return;}
 float d=.042/z;
 vec2 pix=1./vec2(textureSize(depths,0));
 vec4 src=texture(beauty,uv);
 float edge=0.,occ=0.,shadow=0.;
 const vec2 a[4]=vec2[](vec2(1,0),vec2(0,1),vec2(.707,.707),vec2(-.707,.707));
 float thick=max(1.,float(textureSize(depths,0).x)/1870.);
 for(int i=0;i<4;i++){
    vec2 step0=a[i]*pix*thick;
    float e=texture(depths,uv+step0).r/z-1.;
    float f=texture(depths,uv-step0).r/z-1.;
    edge=max(edge,min(.97,max(-e,-f))*smoothstep(.003,.018,abs(e+f)));
    for(int j=1;j<=4;j++){
       vec2 q=step0*float(j*j+1);
       float g=texture(depths,uv+q).r/z-1.;
       float h=texture(depths,uv-q).r/z-1.;
       float t=clamp(.65/max(d,.01),.019,.48);
       float b=smoothstep(.0012,.008,g+h);
       occ+=b*((1.-smoothstep(.1*t,t,g))*step(.0008,g)+(1.-smoothstep(.1*t,t,h))*step(.0008,h));
    }
 }
 float alpha=clamp(occ/26.,0.,.66);
#ifdef ART_STUDY
 // Replace the duplicated image-space contact term only where fine geometry volumes exist.
 vec3 world=eye+d*ray/max(.01,dot(ray,dir));
 float nearOffice=1.-smoothstep(5.9,7.4,max(abs(world.x+390.),abs(world.y+415.)));
 float nearTable=1.-smoothstep(1.83,2.58,distance(world,vec3(-390.,-412.961,3.89)));
 // The shoji is lit from behind. The cross rails sit on its room side,
 // so their depth must not occlude the transmitted light through the paper.
 float paper=1.-smoothstep(.012,.04,abs(world.y+408.464));
 paper*=1.-smoothstep(.984,1.05,abs(world.x+389.966));
 paper*=1.-smoothstep(.674,.714,abs(world.z-4.881));
 alpha*=1.-max(paper,max(.94*nearTable,.44*nearOffice));
#endif
 vec3 col=src.rgb*(1.-vec3(.986,.936,.847)*alpha);
 float line=smoothstep(.018,.19,edge)*(.11+.45*exp(-d*.012)+.44*exp(-d*.028));
 col=mix(col,col*vec3(.27,.26,.379)+vec3(.035,.035,.064),line*.73);
 frag=vec4(col,src.a);
}
