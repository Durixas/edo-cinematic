// C11. All queries use metre-space scene positions and the original sun track.
// The shadow cascades provide direct visibility. Geometry volumes estimate the
// portion of the sky seen by a wall and the shelter above a window or pavement.
uniform sampler3D lampFlux;
uniform bool c11Control;
vec2 courtVisibility(sampler3D grid,vec3 q,vec3 n){
    vec3 inv=1./vec3(textureSize(grid,0));
    vec3 anchor=.5+(q+n*1.28)*inv;
    float overhead=0.,side=0.;
    // Integrate three increasingly wide cone sections and their lateral toes.
    for(int k=0;k<4;++k){
        float level=float(k);
        vec3 stride=inv*exp2(level);
        vec3 tip=anchor+stride*(vec3(0.,0.,1.63)+n*.96);
        float sky=textureLod(grid,tip,level+.78).r;
        overhead+=sky*(1.13+.37*level);
        vec3 face=anchor+stride*n*1.32;
        float h=textureLod(grid,face,level+.4).r;
        vec3 a=vec3(1.77*stride.x,0.,0.);
        vec3 b=vec3(0.,1.77*stride.y,0.);
        float l=textureLod(grid,face+a,level+.65).r*max(0.,.5+n.x)
            +textureLod(grid,face-a,level+.65).r*max(0.,.5-n.x)
            +textureLod(grid,face+b,level+.65).r*max(0.,.5+n.y)
            +textureLod(grid,face-b,level+.65).r*max(0.,.5-n.y);
        side+=(.81*h+.33*l)*(1.14+.17*level);
    }
    return 1.-exp(-vec2(overhead,side)*vec2(1.39,1.31));
}
vec2 shelterBands(vec3 n,float dist){
    vec2 shade=vec2(0.);
    for(int i=0;i<24;i++){
        if(i>=6 && i<=9)continue;
        vec3 p=(W-studyGrid[i].xyz)/studyGrid[i].w;
        vec3 edge=vec3(256.,256.,96.)-abs(p);
        float w=smoothstep(2.,35.,min(min(edge.x,edge.y),edge.z));
        if(i==23)w*=.73*smoothstep(53.,222.,dist);
        else w*=1.-smoothstep(107.,344.,dist);
        if(w>.0001)shade=max(shade,w*courtVisibility(occupancy[i],p,n));
    }
    return shade;
}
// Signed first angular moment. Opposing lamps have little directionality.
// The scalar irradiance remains in districtGlow so the interior never drops to black.
vec3 lanternKey(vec3 n,vec2 shelter){
    vec3 uv=(W+vec3(284.,1274.,115.))/vec3(448.,448.,28.);
    vec4 flux=textureLod(lampFlux,uv,0.);
    float energy=1.-exp(-1.27*flux.w);
    vec3 axis=flux.xyz/(flux.w+.026);
    float incidence=dot(n,axis);
    float wall=1.-abs(n.z);
    float lit=smoothstep(-.07,.63,incidence);
    float attenuation=1.-.37*shelter.y-.12*shelter.x;
    return vec3(energy*lit*attenuation,energy*max(-incidence,0.),energy);
}
float loft(vec3 p){
    return exp(-dot(p,p));
}
void c11Lighting(inout vec3 light,inout vec3 emit,vec3 n,vec3 v,int kind,
        float lit,float night,float dusk,float under,float dist,vec2 oc,vec3 lamp){
    float close=1.-smoothstep(185.,740.,dist);
    float plane=max(.0,n.z), side=1.-abs(n.z);
    float lambert=max(.0,dot(n,sun));
    float angle=smoothstep(.02,.63,lambert);
    float roof=oc.x, inset=oc.y;
    float sunlit=lit*(.29+.71*angle);
    if(under<.96){
        float extent=close*(1.-under)*(1.-.65*night);
        vec3 env=light;
        // Daylight is split into blue skylight, a warm key and diffuse earth.
        // A continuous cloud shadow spans many roofs at once.
        vec2 deck=(W.xy+sun.xy*(89.-W.z)*.48)*vec2(.0052,.0065);
        float openBank=smoothstep(.26,.63,octave(deck+vec2(.9,2.21)));
        float strength=(.68+.32*openBank);
        float contact=mix(.14,.34,side)*inset+.23*roof;
        vec3 cool=mix(vec3(.79,.866,.991),vec3(.857,.829,1.01),dusk);
        vec3 shade=cool*(1.-contact*vec3(.91,.86,.67));
        float warm=max(-n.z,0.)+.36*side;
        vec3 bounced=vec3(.149,.083,.038)*warm*(1.-.76*inset);
        bounced+=vec3(.019,.037,.067)*(.5+.5*n.z)*(1.-roof);
        env=env*mix(shade,vec3(1.)-.18*inset,lit)+bounced*(1.-.8*lit);
        vec3 solar=mix(vec3(.286,.206,.098),vec3(.378,.174,.069),dusk);
        env+=solar*sunlit*strength;
        env*=1.-(.31-.05*side)*lit*(1.-openBank);
        // Surfaces facing the open street catch reflected light along their edges.
        float edge=pow(1.-clamp(abs(dot(v,n)),0.,1.),3.);
        env+=vec3(.134,.148,.162)*edge*(1.-roof)*side*(.25+.75*sunlit);
        // Thin foliage has a wider lit transition on a backlit bough.
        if(kind==6||kind==13){
            float transmit=pow(max(0.,dot(-v,sun)),3.)*smoothstep(-.8,.36,n.z);
            env+=vec3(.34,.301,.104)*transmit*(.35+.65*(1.-roof));
            env+=vec3(.044,.085,.074)*(1.-lit)*(1.-inset);
        }
        light=mix(light,env,extent);
        emit*=1.-.19*inset*extent;
        // Diffuse shoji and the lower door each illuminate a different room.
        vec3 office=W-vec3(-390.,-415.,0.);
        float interior=envelope(vec3(-391.3,-414.54,3.32),vec3(3.69,5.72,2.82),.24);
        if(interior>.0){
            float up=smoothstep(3.13,3.45,W.z);
            vec3 d=mix(vec3(-2.,-5.82,1.68),vec3(-.034,6.42,4.88),up)-office;
            float cosine=max(.0,dot(n,d)*inversesqrt(.22+dot(d,d)));
            float window=loft(d*vec3(.374,.179,.46))*(.26+.74*cosine);
            float patch0=loft((office-vec3(.03,2.82,3.92))*vec3(.72,.51,1.34));
            light+=interior*(1.-.52*inset)*(mix(vec3(.31,.396,.493),vec3(.497,.433,.307),up)*window+
                vec3(.108,.097,.062)*plane*patch0);
            float dx=abs(abs(office.x+1.25)-2.17);
            float sconce=loft(vec3(dx*1.38,(office.y-6.33)*.83,(W.z-2.18)*1.21));
            emit+=vec3(.35,.177,.074)*sconce*(1.-up)*interior;
        }
        // Reflected afternoon light through the large north opening of the ST entrance.
        vec3 stepW=W-vec3(-885.,108.5,3.4);
        float gate=loft(stepW*vec3(.223,.174,.445));
        light+=vec3(.468,.281,.119)*gate*(.32+.42*plane+.46*max(0.,n.y))*(1.-.5*inset);
    }
    if(under<.05 && dist<175.){
        float nearField=1.-smoothstep(105.,175.,dist);
        // Two bounces off the light stone approach and the exposed timber floor.
        // ST/G0036. Keep ink and shaded doors separate on the two sides of the post.
        vec3 approach=W-vec3(-885.,125.5,3.73);
        float lintel=loft(approach*vec3(.217,.605,.417));
        float porch=loft((approach-vec3(0.,-.08,.31))*vec3(.151,.417,.331));
        // ST2/U09. Prevent the warm entrance stones from washing out the
        // sun-facing grain of the two uprights, without changing the ink.
        vec3 gateEnergy=mix(vec3(1.),vec3(.601,.765,.916),
               (1.-smoothstep(3.25,5.5,length(approach)))*(.72+.28*max(n.y,0.)));
        light+=gateEnergy*nearField*(1.-.32*inset)*(.32+.68*max(n.y,0.))*
           (vec3(.413,.284,.101)*lintel+vec3(.196,.141,.058)*porch);
        vec3 sill=W-vec3(-885.68,105.76,3.08);
        sill.x+=sill.y*.22;
        float reflected=loft(sill*vec3(.323,.254,.651));
        float door=max(.0,dot(n,normalize(vec3(.27,.81,.52))));
        light+=vec3(.575,.393,.204)*reflected*(.41+.73*door)*(1.-.63*inset)*nearField;
        // Hospital lobby and the return wall catch the blue-white light from the arch.
        vec3 lobby=W-vec3(455.7,-276.5,1.68);
        float waiting=loft(lobby*vec3(.128,.265,.447))*smoothstep(445.5,449.,W.x);
        light+=vec3(.425,.467,.443)*waiting*(.41+.59*max(-n.x,0.))*(1.-.48*inset)*nearField;
    }
    if(under>.005){
        float w=under*night;
        vec3 direct=vec3(.716,.307,.093)*lamp.x;
        vec3 vault=vec3(.061,.093,.172)*(.62+.38*n.z)*(1.-lamp.z);
        vec3 back=vec3(.771,.818,.952)*(1.-.18*roof-.29*inset);
        light=mix(light,light*back+direct+vault,w);
        emit*=1.-w*(.31*inset+.29*lamp.y);
    }
}

