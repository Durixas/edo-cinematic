// Sky dome shared by the camera and specular rays. Directions stay fixed in
// world azimuth. Cel banks use connected billows, cool cores and thin sunlit edges.
vec3 paintedBanks(vec3 ray,vec3 background,float dusk,float solar){
    if(ray.z<.004)return background;
    float th=.00083*time;
    vec3 d=vec3(mat2(cos(th),sin(th),-sin(th),cos(th))*ray.xy,ray.z);
    vec2 plane=d.xy/(d.z+.64);
    vec2 shear=plane*vec2(4.8,15.6)+vec2(.0017*time,0.);
    float thread=cloud(shear+noise(plane*6.2)*.83);
    float veil=smoothstep(.54,.79,thread)*smoothstep(.04,.43,d.z);
    vec3 milk=mix(vec3(.793,.909,.981),vec3(.982,.599,.486),dusk);
    vec3 col=mix(background,milk,.49*veil);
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
            float nDotL=dot(pp,vec2(-.42,.76))+.27*sqrt(max(0.,f));
            if(f>shape){shape=f;value=nDotL;}
        }
        float rim=shape+.42*fine+.19*(thread-.5)+.19*shift.y;
        float under=p.y+.14+.16*fine+.08*sin(p.x*4.9);
        float cover=smoothstep(-.09,.047,rim)*smoothstep(-.09,.1,under);
        float shade=.26*value+.42*smoothstep(.03,1.53,under)+.19*fine+.078*thread+.16*shift.x;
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
    bank=mix(bank,white,.93*smoothstep(.234,.381,lit));
    bank+=high*vec3(.048,.044,.038)+smoothstep(.42,.87,lit)*.024;
    bank=mix(bank,white,.31*pow(solar,12.));
    bank=mix(bank,col,.43*(1.-smoothstep(.016,.263,d.z)));
    return mix(col,bank,alpha*(.96-.086*smoothstep(.43,.81,d.z)));
}
