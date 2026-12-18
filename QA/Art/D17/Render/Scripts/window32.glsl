 // G0243–45. Only the inward pane surface receives diffuse daylight.
 // Window32 assigns a separate unlit material on the outside and the reveals.
 if(kind==17){
    float paneH=smoothstep(11.325,12.294,W.z);
    float jamb=abs(n.x)>.5
       ?abs(mod(W.y-875.,2.90)-1.45)
       :abs(mod(W.x+1093.2,2.88)-1.44);
    float edge=smoothstep(.625,.818,jamb);
    float rim=(1.-smoothstep(11.325,11.475,W.z))+smoothstep(12.135,12.294,W.z);
    float daylight=1.-.84*night;
    vec3 pane=mix(vec3(.712,.827,.812),vec3(.764,.874,.919),paneH);
    color=pane*(1.-.072*edge-.055*rim)*daylight;
    glow=(.392+.063*paneH-.094*edge-.085*rim)*daylight;
 }
