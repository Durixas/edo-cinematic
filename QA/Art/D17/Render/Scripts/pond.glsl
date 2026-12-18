// ST garden. World units are metres. Film time follows the approved 40 fps path.
uniform sampler2D pondImage;
uniform bool mirrorCourt;
uniform vec3 dir,rightV,upV;
uniform float filmSeconds;
uniform float pondWeight;
flat in vec3 anchor;

float wavePacket(in vec2 p, in vec2 centre, float seconds, float phase, float period){
    // An expanding group of capillary rings. Fade at both ends of the cycle.
    float age=period*fract((seconds+phase)/period);
    float d=distance(p,centre);
    float radius=.46*age;
    float envelope=exp(-pow(abs((d-radius)/(.065+.051*age)),2.));
    float visible=smoothstep(.06,.35,age)*(1.-smoothstep(1.16,2.41,age));
    return visible*envelope*sin(49.*d-25.*age+.54)*smoothstep(.015,.11,d);
}

vec3 pondWater(float contact, vec3 v, vec3 reflected, float lit){
    // Central 43-sided fan and shallow strip share one normal / colour function.
    vec2 p=W.xy-vec2(-883.429,74.435);
    vec2 d=-p/vec2(4.543,2.996);
    float angle=atan(d.y,d.x);
    float bank=length(d)/(1.+.143*sin(3.*angle)-.069*cos(5.*angle));
    float shelf=smoothstep(.5,.965,bank);
    float t=filmSeconds;
    vec2 eddy=vec2(noise(p*.819+vec2(.018,-.027)*t),noise(p*.573+vec2(-.021,.017)*t))-.5;
    vec2 flow=p+eddy*.294;
    // Short wind waves, cross-current and a weaker return reflected off the stones.
    float a=dot(flow,vec2(3.81,12.236))-.993*t;
    float b=dot(flow,vec2(-9.91,5.76))+1.153*t+sin(1.08*flow.y);
    float c=dot(flow,vec2(18.48,-14.17))-.813*t+1.32*sin(a*.296);
    float mixWind=.16+.72*noise(flow*.86+vec2(-.043,.008)*t);
    vec2 slope=vec2(.39,.82)*sin(a)*mixWind+vec2(-.727,.46)*sin(b)*(1.-mixWind);
    slope+=vec2(.18,-.139)*sin(c)+.63*eddy;
    float ripple=wavePacket(p,vec2(1.27,-.29),t,.83,4.57);
    float echo=.81*wavePacket(p,vec2(-2.01,.41),t*.79,1.03,5.44);
    vec2 outward=normalize(p-vec2(1.27,-.29)+.0001)*ripple+normalize(p-vec2(-2.01,.41)+.0001)*echo;
    slope+=outward*.88;
    slope*=1.-.51*shelf;
    float grain=.46*noise(p*1.87+.52*eddy)+.54*octave(.745*p+eddy*.63);
    vec3 deep=mix(vec3(.029,.134,.132),vec3(.132,.41,.35),grain);
    vec3 shoal=mix(vec3(.171,.327,.213),vec3(.437,.501,.332),grain);
    vec3 water=mix(deep,shoal,.79*shelf)*(.834+.212*lit);
    float fresnel=pow(1.-clamp(v.z,0.,1.),2.);
    // Use the same view ray for the water normal, reflected roof and sky.
    vec3 ray=reflect(-v,normalize(vec3(.0145*slope,1.)));
    vec3 horizon=mix(vec3(.242,.475,.572),vec3(.557,.708,.78),smoothstep(.05,.336,ray.z));
    float sunColor=pow(max(0.,dot(ray,normalize(vec3(-.59,-.33,.354)))),3.);
    horizon+=vec3(.232,.081,.016)*sunColor;
    vec3 reflection=horizon;
    if(pondWeight>.0){
        // The virtual camera has its up vector reversed when the eye is mirrored.
        vec3 f=ray*vec3(1.,1.,-1.);
        vec2 uv=.5+.47*vec2(dot(f,rightV),dot(f,upV))/max(.01,dot(f,dir));
        vec2 dx=vec2(.00144,.00083),dy=vec2(-.00085,.00227);
        vec4 silk=textureLod(pondImage,uv,0.)*.4;
        silk+=.15*(textureLod(pondImage,uv+dx,0.)+textureLod(pondImage,uv-dx,0.));
        silk+=.15*(textureLod(pondImage,uv+dy,0.)+textureLod(pondImage,uv-dy,0.));
        vec3 skylight=mix(vec3(.515,.551,.608),sky(ray),.463);
        vec3 incoming=silk.rgb+(1.-silk.a)*skylight;
        float border=1.-smoothstep(.483,.498,max(abs(uv.x-.5),abs(uv.y-.5)));
        reflection=mix(horizon,incoming*vec3(.84,.966,.98)+vec3(.025,.062,.073),pondWeight*border);
    }
    float reflectedLight=.384+.38*fresnel-.142*shelf;
    water=mix(water,reflection,reflectedLight);
    water+=vec3(.014,.058,.063)*grain;
    water*=1.-.39*contact-.187*smoothstep(.81,.977,bank);
    // Narrow, separated, tapered catches of light. Never paint a loop of foam.
    float glint=smoothstep(.71,.923,dot(slope,vec2(.473,.887)))*smoothstep(.29,.57,grain);
    float ring=smoothstep(.44,.89,max(echo,ripple))*(.13+.87*smoothstep(.18,.733,noise(p*2.67+.24*eddy)));
    float streak=smoothstep(.47,.749,abs(dot(slope,vec2(-.63,.78))))*smoothstep(.48,.75,grain);
    water+=vec3(.111,.132,.093)*streak;
    water+=vec3(.228,.271,.221)*(glint+.443*ring)*(1.-.7*contact);
    return water;
}
