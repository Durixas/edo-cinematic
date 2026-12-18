// All lane marks are anchored to metre space, evaluated before illumination.
// Carry the lateral coordinate through straight junctions, taper before a turn.
vec3 laneSurface(vec3 old, int kind, float foot){
    bool blacktop=kind==2 && distance(C,vec3(.39608,.37255,.37647))<.009;
    bool loam=kind==3 && C.r>.88 && C.g>.741 && C.b<.505;
    float axis=1.,offset=0.,radius=5.;
    float mask=0.,across=0.,along=0.;
    for(int i=0;i<35;i++){
        vec4 r=roadSegments[i];
        float q=r.w>0.?W.x:W.y;
        float t=(r.w>0.?W.y:W.x)-r.z;
        float lateral=abs(t)/abs(r.w);
        float w=(1.-smoothstep(.93,1.01,lateral))*(1.-smoothstep(.1,2.5,max(r.x-q,q-r.y)));
        if(r.w<0.)across=max(across,w);else along=max(along,w);
        if(w>mask){
            mask=w;axis=sign(r.w);radius=abs(r.w);offset=t;
        }
    }
    if(mask<.001||(!loam&&!blacktop))return old;
    // World-space mottling is continuous through intersections. Only the
    // long wheel traces and verge wear use road-local coordinates.
    vec2 p=W.xy;
    vec2 a=axis>0.?p:p.yx;
    float straight=1.-min(across,along);
    float sandbar=octave(p*.312+vec2(.59*noise(p*.65),.43*noise(p*.83)));
    float chip=octave(p*2.57+1.57*sandbar);
    float broad=noise(p*.155+.48*chip);
    float fleck=1.-smoothstep(.016,.073,foot);
    float mid=1.-smoothstep(.093,.37,foot);
    float grains=noise(p*13.74+chip);
    float rake=noise(a*vec2(.81,8.73)+sandbar);
    float track=offset+.191*(noise(a*vec2(.19,.44))-.5)+.08*(sandbar-.5);
    float edge=smoothstep(.61,.979,abs(track)/radius+.195*(chip-.51));
    float sweep=octave(a*vec2(.128,2.351)+.51*broad);
    sweep=mix(.5,sweep,straight);
    rake=mix(.5,rake,straight);
    float wheel=abs(abs(track)-mix(.72,1.01,smoothstep(3.,5.,radius)));
    float rut=straight*(1.-smoothstep(.047,.248,wheel))*smoothstep(.19,.72,sweep+.183*broad);
    float grain=smoothstep(.64,.787,grains+.14*(chip-.48));
    vec3 col;
    if(blacktop){
        float twin=abs(abs(track)-2.);
        float strip=straight*(1.-smoothstep(.19,.517,abs(twin-.76)));
        col=mix(vec3(.269,.289,.356),vec3(.396,.408,.469),.21+.35*sandbar+.26*broad);
        col+=.041*(chip-.5)*mid+.036*(grains-.51)*fleck;
        // Hand-laid strips and tar repairs taper away before the junction.
        float seams=abs(abs(track)-3.47-.042*(chip-.5));
        col-=vec3(.067,.062,.054)*(1.-smoothstep(.012,.064,seams))*straight*mid;
        col*=1.-.062*smoothstep(.69,.809,broad+.105*chip)*mid;
        col+=vec3(.019,.021,.023)*smoothstep(.41,.693,sandbar+.09*chip);
        col-=vec3(.055,.049,.041)*strip*(.45+.52*sweep)*mid;
        col+=vec3(.038,.035,.032)*(rake-.46)*mid+.018*fleck*grain;
        col=mix(col,vec3(.24,.249,.313)+.146*chip,edge*.68);
    }else{
        float mottling=sandbar+.17*(chip-.5)+.17*(broad-.45);
        col=mix(vec3(.684,.542,.382),vec3(.866,.713,.498),smoothstep(.238,.721,mottling));
        col+=vec3(.038,.035,.024)*smoothstep(.529,.61,mottling);
        col+=vec3(.129,.108,.091)*(sweep-.51)*mid;
        col+=.097*(chip-.51)*mid+.061*(rake-.5)*fleck;
        col-=vec3(.087,.082,.062)*rut*mid;
        col+=vec3(.061,.054,.043)*smoothstep(.7,.83,rake)*mid*smoothstep(.48,.78,chip);
        col=mix(col,mix(vec3(.441,.39,.329),vec3(.754,.592,.396),smoothstep(.221,.69,mottling)),edge*.68);
        col+=(grain-.19)*(.038+.089*edge)*fleck;
        col-=.044*(1.-smoothstep(.16,.25,grains))*fleck;
    }
    // Reduce directional details before the projected footprint spans a mark.
    return mix(old,col,.943*mask*(1.-smoothstep(.154,.76,foot)));
}
