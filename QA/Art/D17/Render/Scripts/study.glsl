// 24 metre-space volumes. Sampling a fixed world basis keeps the fill stable on moving shots.
uniform sampler3D occupancy[24];
uniform vec4 studyGrid[24];
uniform bool materialOnly;
uniform bool grainTrial;

float surfaceCover(sampler3D volume, vec3 point, vec3 normal) {
    vec3 q=point+1.18*normal;
    vec3 dx=vec3(1.,0.,0.), dy=dx.yxy, dz=dx.yyx;
    vec3 stepSize=1./vec3(textureSize(volume,0));
    float blocked=0.;
    for(int i=0;i<4;i++){
        float level=float(i);
        float reach=2.25*exp2(level);
        vec3 uv=.5+(q+normal*reach*.42)*stepSize;
        vec3 delta=stepSize*reach;
        // Opposite rays have smoothly varying cosine weights, no tangent-frame seam.
        vec3 plus=vec3(textureLod(volume,uv+dx*delta,level).r,
                       textureLod(volume,uv+dy*delta,level).r,
                       textureLod(volume,uv+dz*delta,level).r);
        vec3 minus=vec3(textureLod(volume,uv-dx*delta,level).r,
                        textureLod(volume,uv-dy*delta,level).r,
                        textureLod(volume,uv-dz*delta,level).r);
        vec3 gather=plus*max(vec3(0.),.46+normal)+minus*max(vec3(0.),.46-normal);
        blocked+=dot(gather,vec3(.36))*(.93+.16*level);
    }
    return 1.-exp(-blocked*1.22);
}
float architecture(vec3 n){
    float occlusion=0.;
    for(int j=0;j<7;j++){
        vec3 q=(W-studyGrid[j].xyz)/studyGrid[j].w;
        vec3 margin=vec3(256.,256.,96.)-abs(q);
        float fade=smoothstep(0.,24.,min(margin.z,min(margin.x,margin.y)));
        if(fade>0.){
            float oc=surfaceCover(occupancy[j],q,n);
            if(j==6)occlusion=mix(occlusion,oc*.82+occlusion*.18,fade);
            else occlusion=max(occlusion,fade*oc);
        }
    }
    return occlusion;
}
float envelope(vec3 center,vec3 extent,float blend){
    vec3 delta=abs(W-center)-extent;
    return 1.-smoothstep(0.,blend,max(delta.x,max(delta.y,delta.z)));
}
float studyMask(){
    float neighborhood=envelope(vec3(-335.,-401.,5.),vec3(82.,34.,11.),12.);
    float practice=envelope(vec3(-885.,105.,5.),vec3(29.,28.,9.),6.);
    float clinic=envelope(vec3(460.,-295.,9.),vec3(34.,28.,11.),6.);
    float yoshiwara=envelope(vec3(-60.,-1050.,-94.),vec3(194.,205.,24.),5.);
    return max(max(neighborhood,practice),max(clinic,yoshiwara));
}
// Long strokes are locked to each timber's major UV axis in metres. Close grain
// tapers away before its wavelength drops below the projected pixel footprint.
const vec4 roadSegments[35]=vec4[35](
vec4(-421.0,-198.0,-428.0,5.0),
vec4(-391.0,-188.0,-307.0,5.5),
vec4(-428.0,-282.0,-330.0,-2.5),
vec4(-448.0,-307.0,-270.0,-4.5),
vec4(-428.0,-365.0,-368.0,-2.0),
vec4(-368.0,-270.0,-412.0,1.3),
vec4(-399.0,-330.0,-365.0,2.0),
vec4(-330.0,-225.0,-348.0,2.5),
vec4(-348.0,-307.0,-225.0,-1.6),
vec4(-188.0,-166.0,-307.0,5.5),
vec4(-198.0,-166.0,-428.0,5.0),
vec4(-428.0,-307.0,-166.0,-5.0),
vec4(-166.0,195.0,-345.0,7.0),
vec4(-625.0,-345.0,195.0,-7.0),
vec4(195.0,268.0,-480.0,4.5),
vec4(-390.0,195.0,-625.0,5.0),
vec4(-625.0,-428.0,-390.0,-4.5),
vec4(-625.0,-428.0,-166.0,-4.0),
vec4(-166.0,195.0,-428.0,4.5),
vec4(-428.0,-345.0,40.0,-3.5),
vec4(-244.0,610.0,-330.0,-4.1),
vec4(-244.0,610.0,-221.0,-4.1),
vec4(-244.0,610.0,-109.0,-5.75),
vec4(-244.0,610.0,109.0,-5.75),
vec4(-244.0,610.0,221.0,-4.1),
vec4(-244.0,610.0,330.0,-4.1),
vec4(263.0,610.0,0.0,-4.0),
vec4(-435.0,435.0,-186.0,4.21),
vec4(-435.0,435.0,-76.0,4.21),
vec4(-435.0,435.0,32.0,6.21),
vec4(-435.0,435.0,263.0,6.21),
vec4(-435.0,435.0,373.0,4.21),
vec4(-435.0,435.0,480.0,4.21),
vec4(-435.0,-109.0,151.0,4.2),
vec4(109.0,435.0,151.0,4.2)
);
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

vec3 pigment(vec3 paint,vec2 uv,vec3 n,int material,float weight){
    float width=length(fwidth(uv));
    float fine=1.-smoothstep(.002,.017,width);
    float mid=1.-smoothstep(.025,.14,width);
    vec2 wall=vec2(W.x+W.y,W.z);
    vec2 plane=mix(wall,W.xy,abs(n.z));
    float cloud=octave(plane*.63)-.49;
    vec3 result=paint;
    float roadWidth=length(fwidth(W.xy));
    if((material==3 || material==2) && n.z>.985 && W.z>.0003 && W.z<.094 &&
       ((material==3&&W.z<.043&&C.r>.88&&C.g>.741&&C.b<.505) || (material==2&&W.z>.05&&distance(C,vec3(.39608,.37255,.37647))<.009))){
        return laneSurface(paint,material,roadWidth);
    }
    // Blend the two pieces of packed earth across the end of the Kabuki carriageway.
    float joinRoad=envelope(vec3(-425.,-430.,0.),vec3(6.1,6.3,.035),4.2);
    if(material==3 && joinRoad>0. && n.z>.94){
        float wear=octave(W.xy*vec2(.27,.081));
        vec3 mud=mix(vec3(.674,.514,.365),vec3(.895,.747,.463),.36+.59*wear);
        return mix(paint,mud,joinRoad);
    }
    if(material==3 && n.z>.92 && W.z<.035 && W.z>-.01){
        // Two shopping lanes. Keep the junction open, with grit and runoff at the edges.
        float market=envelope(vec3(-342.,-427.36,0.),vec3(61.,5.75,.05),2.);
        float side=envelope(vec3(-269.8,-386.,0.),vec3(4.7,36.,.05),2.);
        if(max(market,side)>0.){
            float gutter=mix(abs(W.y+427.36)/5.38,abs(W.x+269.8)/4.22,side);
            vec2 lane=mix(W.xy,W.yx,side);
            float dirt=octave(lane*vec2(.432,.892)+.53*octave(lane*.58));
            float shore=smoothstep(.57,.99,gutter+.233*(dirt-.5));
            float stone=smoothstep(.57,.783,noise(W.xy*9.2+2.32*dirt))*(1.-smoothstep(.032,.096,width));
            float runs=octave(lane*vec2(.139,3.26))-.48;
            vec3 sand=mix(vec3(.662,.515,.351),vec3(.944,.792,.529),smoothstep(.18,.819,dirt));
            sand+=vec3(.127,.109,.066)*runs;
            sand=mix(sand,vec3(.56,.487,.367)+.07*dirt,shore*.668);
            sand+=(stone-.17)*(.051+.121*shore);
            return mix(paint,sand,.824*max(market,side));
        }
    }
    if(material==59){
        // Milled cloth, nap cut across the seat. No polar UV at the stool crown.
        vec3 t=W*vec3(41.,37.,46.);
        float mottle=(noise(t.xy+t.z*.43)+noise(t.yz*.42+t.x*.48)-1.)*.081;
        float pile=octave(plane*4.54)-.45;
        float weave=.023*sin(t.x*7.1+t.z*5.3)*cos(t.y*6.24+t.z*2.9);
        result=C*(.99+.135*pile+fine*(weave+mottle));
        result+=vec3(.039,.033,.036)*smoothstep(.21,.71,n.z);
    }else if(material==1){
        float bend=noise(uv*vec2(1.7,2.45));
        float fibre=uv.y+.054*bend+.016*noise(uv*vec2(2.46,6.3));
        float stroke=noise(vec2(uv.x*2.5,fibre*54.));
        float latewood=smoothstep(.52,.78,stroke)-.28;
        float cut=octave(vec2(uv.x*.71,fibre*9.))-.52;
        vec3 warm=C*vec3(1.1,1.01,.96);
        vec3 stain=warm*(1.+.38*cut*mid-.23*latewood*fine);
        stain+=vec3(.053,.032,.016)*smoothstep(.59,.77,bend)*mid;
        // Split broad quarter-sawn stripes around a knot. Suppress at distance.
        vec2 cellUV=uv*vec2(.823,2.23);
        vec2 cutUV=fract(cellUV)-.5;
        float side=hash(floor(cellUV));
        cutUV-=vec2(.32,.17)*(side-.5);
        float eyelet=length(cutUV*vec2(8.34,11.27));
        float taper=(1.-smoothstep(.4,1.76,eyelet))*smoothstep(.82,.97,side);
        float annual=smoothstep(.38,.72,sin(eyelet*12.8+cut*.6));
        stain*=1.-(.162*annual+.092)*taper*mid;
        float longcut=noise(vec2(uv.x*.79,fibre*17.));
        stain+=vec3(.049,.029,.014)*(smoothstep(.619,.76,longcut)-.24)*mid;
        if(grainTrial)stain=C*(1.+.32*(stroke-.5)*fine);
        result=mix(paint,stain,.69);
    }else if(material==4 || material==2 || material==3){
        float wash=noise(plane*.97+vec2(.48*cloud));
        float bevel=smoothstep(.54,.73,wash+.14*cloud);
        vec3 lime=vec3(.96,.94,.89)+cloud*vec3(.095,.086,.063)+.057*bevel;
        if(material==4)result=mix(paint,C*lime,.8);
        if(material==2)result=mix(paint,paint*(.94+.25*cloud)+vec3(.051,.069,.088)*bevel,.54);
        if(material==3){
            float ruts=noise(plane*vec2(.35,3.1)+.74*cloud);
            result=mix(paint,C*vec3(.93,.93,.96)*(.94+.21*cloud+.13*ruts),.55);
        }
    }else if(material==5){
        float nap=smoothstep(.33,.81,octave(plane*2.34));
        result*=mix(vec3(.92,.934,.95),vec3(1.046,1.03,1.02),nap);
        float thread=sin(uv.y*371.+.32*sin(uv.x*21.));
        result*=1.+.024*thread*fine+.091*cloud*mid;
    }
    return mix(paint,result,weight);
}
vec3 studyLight(vec3 light,vec3 n,float visible,float occlusion,float night,float weight){
    vec3 indirect=vec3(0.);
    vec3 office=W-vec3(-390.,-415.,0.);
    if(office.x>-5.11 && office.x<2.54 && office.y>-5.59 && office.y<6.58 && W.z<6.5){
        // Upper shoji and street door are separate, finite light sources.
        float upper=smoothstep(3.04,3.31,W.z);
        vec3 delta=office-mix(vec3(-2.,-5.8,1.42),vec3(-.034,6.42,4.88),upper);
        float reach=exp(-dot(delta*vec3(.36,.21,.59),delta*vec3(.36,.21,.59)));
        float aperture=max(0.,dot(n,normalize(-delta+vec3(0.,0.,.12))));
        indirect+=mix(vec3(.29,.32,.4),vec3(.88,.84,.73),upper)*reach*(.47+.53*aperture);
        light*=mix(vec3(.9,.97,1.),vec3(.754,.889,.953),upper);
        indirect+=vec3(.165,.16,.146)*upper*max(0.,n.y)*reach;
    }
    vec3 dojo=W-vec3(-873.,96.,3.9);
    float side=exp(-dot(dojo*vec3(.18,.18,.41),dojo*vec3(.18,.18,.41)));
    indirect+=vec3(.31,.243,.165)*side*(.61+.39*n.x);
    vec3 gate=W-vec3(-885.,123.,3.);
    float bounce=exp(-.032*gate.x*gate.x-.045*gate.y*gate.y-.123*gate.z*gate.z);
    indirect+=vec3(.32,.237,.127)*bounce*(.54-.34*n.z);
    float sideWindow=envelope(vec3(-874.,94.,4.),vec3(5.7,1.6,1.8),3.);
    indirect+=vec3(.126,.154,.19)*sideWindow*(.66-.32*n.y);
    float sky=.5+.5*n.z;
    indirect+=vec3(.095,.119,.155)*sky*(1.-visible)*(1.-night);
    indirect+=vec3(.153,.089,.049)*(1.-sky)*(1.-night);
    return (light+indirect*weight)*(1.-occlusion*weight*vec3(.385,.365,.337));
}
void studySurface(inout vec3 rgb,inout float bloom,vec3 n,vec3 v,int kind,
                  float lit,float occlusion,float night,float mask,float fog){
    float visible=1.-fog;
    float fresnel=pow(clamp(1.-abs(dot(n,v)),0.,1.),3.);
    vec3 reflected=reflect(-v,n);
    float rough=clamp(M.z,.09,.96);
    float highlight=pow(max(0.,dot(reflected,sun)),mix(135.,5.,rough));
    float contact=mask*occlusion;
    float sky=clamp(.5+.5*reflected.z,0.,1.);
    if(kind==7 && W.z>10. && distance(W.xy,vec2(0.,160.))<325.){
        float tower=envelope(vec3(0.,160.,90.),vec3(251.,202.,82.),37.);
        tower*=smoothstep(43.,72.,distance(W.xy,vec2(0.,160.)));
        float height=smoothstep(18.,154.,W.z);
        float glint=smoothstep(.6,.92,sin((W.x+W.y)*.33+W.z*.021));
        vec3 skyline=mix(vec3(.175,.274,.368),vec3(.65,.827,.908),height);
        skyline+=vec3(.22,.209,.17)*glint*(.3+.7*height);
        rgb=mix(rgb,skyline,.46*tower*visible*(1.-night));
    }
    // Camera-independent hemispherical visibility at three scales.
    float range=distance(eye,W);
    if(range>28. && W.z>-5. && W.z<66.){
        float altitude=smoothstep(28.,103.,eye.z);
        float cover=0., extent=0.;
        for(int j=7;j<10;j++){
            vec3 q=(W-studyGrid[j].xyz)/studyGrid[j].w;
            vec3 margin=vec3(256.,256.,96.)-abs(q);
            float a=smoothstep(0.,32.,min(margin.z,min(margin.x,margin.y)));
            if(j==9)a*=smoothstep(138.,339.,eye.z);
            if(a>0.){
                cover=max(cover,a*surfaceCover(occupancy[j],q,n));
                extent=max(extent,a);
            }
        }
        float strength=altitude*smoothstep(28.,96.,range)*visible*(1.-night);
        float breakLight=smoothstep(.31,.68,octave(W.xy*.0061+vec2(.71,-.25)));
        if(kind==8){
            float jetty=octave(W.xy*vec2(.009,.071));
            float stripe=smoothstep(.543,.72,jetty);
            rgb=mix(rgb,vec3(.135,.475,.614)+vec3(.35,.31,.235)*stripe,
                    .44*strength*extent);
            rgb+=vec3(.16,.161,.136)*smoothstep(.67,.76,jetty)*strength*extent;
        }else if(extent>.001){
            vec3 lee=vec3(.74,.825,.917);
            vec3 warm=vec3(1.25,1.149,1.045);
            vec3 weather=mix(lee,warm,breakLight);
            float sunlight=smoothstep(.03,.81,dot(n,sun))*(.46+.54*lit);
            float high=smoothstep(1.1,6.,W.z);
            vec3 surface=rgb*(weather*(.89+.16*sunlight)+.028*high);
            surface+=vec3(.122,.098,.061)*sunlight*high*breakLight;
            surface*=1.-vec3(.46,.39,.31)*cover;
            rgb=mix(rgb,surface,strength*extent);
        }
    }
    // Preserve roof families, but let their glaze and tree shadows read in the two approach districts.
    float streets=max(envelope(vec3(-420.,-466.,5.),vec3(68.,53.,9.),43.),
                      envelope(vec3(-920.,232.,7.),vec3(135.,101.,10.),64.));
    if(streets>0. && W.z>-.01){
        float patch0=octave(W.xy*.048);
        if(n.z>.6 && W.z>2.9 && kind==2 && C.r<.5){
            float ink=octave(W.xy*.21+W.z*.032);
            vec3 slate=mix(vec3(.132,.199,.269),vec3(.419,.51,.553),.52*ink+.33*lit+.15*patch0);
            rgb=mix(rgb,slate,streets*.46);
        }
        if(kind==4 && abs(n.z)<.45 && W.z>1.1){
            float jamb=1.-smoothstep(.15,.74,patch0);
            rgb*=1.-streets*vec3(.17,.127,.092)*(.6+.4*jamb);
        }
        if(n.z>.85 && W.z<.2 && kind==3){
            vec3 verge=mix(vec3(.29,.331,.188),vec3(.704,.554,.316),smoothstep(.16,.72,patch0));
            rgb=mix(rgb,verge*(.76+.29*lit),.36*streets);
        }
    }
    if(mask<=.001)return;
    if(kind==33){
        rgb=pondWater(contact,v,reflected,lit);
        bloom=0.;
    }
    // Mineral layers, warm dry tops and a wet waterline. Do not tint the wood gallery.
    if(kind==2 && W.z<2.66 && W.z>2.009 && abs(W.y-74.435)<4.6 && abs(W.x+883.429)<6.2){
        float arc=length((W.xy-vec2(-883.429,74.435))/vec2(4.543,2.996));
        float bank=smoothstep(.59,.86,arc)*(1.-smoothstep(1.17,1.38,arc));
        float mineral=octave(W.xy*2.16+vec2(1.32,-2.41)*W.z);
        float wet=1.-smoothstep(2.063,2.124,W.z+.037*(mineral-.5));
        float cut=smoothstep(.61,.78,noise(vec2(dot(W.xy,vec2(1.41,.67)),W.z*32.)+1.14*mineral));
        rgb=mix(rgb,rgb*(1.-wet*vec3(.38,.31,.267))*(.911+.155*mineral)+vec3(.064,.065,.057)*cut,bank);
    }
    if(kind==55){
        float core=clamp(.34-.52*n.z+.23*dot(n,v),0.,1.);
        rgb=mix(vec3(.548,.578,.665),vec3(.992,.925,.716),core)+.08*smoothstep(.84,.98,dot(n,v));
        bloom=.16*core;
    }
    if(kind==2 && W.x>441. && W.x<450. && W.y>-282. && W.y< -271. && abs(W.z-.12)<.006 && n.z>.98){
        // Blue-grey aggregate in the sheltered hospital approach.
        float wash=.54*octave(W.xy*.99)+.46*octave(W.xy*5.4);
        float returnLight=exp(-.17*pow(abs(W.y+274.),2.));
        rgb*=.875+.24*wash;
        rgb+=vec3(.054,.047,.037)*returnLight*(1.-contact);
    }
    if(kind==56)rgb=mix(rgb,vec3(.35,.445,.351)*(.79+.23*lit+.14*sky),.53);
    if(kind==57){
        float arc=pow(max(0.,dot(reflected,normalize(vec3(.81,.42,.35)))),8.);
        float streak=1.-smoothstep(.067,.372,abs(reflected.x+.28*reflected.z+.64));
        vec3 cuirass=vec3(.089,.114,.167)+vec3(.082,.11,.14)*sky;
        rgb=mix(rgb,cuirass,.53)+vec3(.153,.17,.196)*(.69*arc+.42*streak+.48*fresnel);
    }
    vec3 room=W-vec3(-390.,-415.,0.);
    float interior=envelope(vec3(-391.3,-414.54,3.32),vec3(3.69,6.1,3.17),.1);
    if(interior>0.){
        float upper=smoothstep(3.1,3.48,W.z);
        float north=exp(-.085*(room.y-6.53)*(room.y-6.53));
        if(kind==4 && C.r>C.g*1.35){
            float plaster=.49+.21*octave(room.yz*.68+room.x*.31);
            float lightness=dot(rgb,vec3(.31,.56,.13));
            vec3 wash=vec3(lightness)*vec3(1.06,.992,1.02);
            rgb=mix(rgb,wash,plaster*interior*(.59+.25*upper));
        }
        if(kind==59){
            float edge=pow(1.-clamp(dot(n,v),0.,1.),2.);
            rgb+=vec3(.065,.052,.042)*edge*(1.-contact);
            rgb*=1.-.21*contact;
        }
        if(upper>.5){
            if(room.z<3.536 && n.z>.84){
                vec2 delta=abs(room.xy-vec2(0.,1.994));
                float shade=(1.-smoothstep(.57,1.042,delta.x))*(1.-smoothstep(.64,1.137,delta.y));
                float seat=(1.-smoothstep(.32,.61,abs(delta.x-1.296)))*(1.-smoothstep(1.07,1.39,delta.y));
                rgb*=1.-.31*shade-.23*seat;
            }
            if(abs(room.z-3.89)<.0035 && abs(room.x)<.85 && abs(room.y-2.039)<.79 && n.z>.99){
                // Penumbrae projected away from the desk shoji by the three cups and the tray.
                vec2 service[4]=vec2[](vec2(-.531,2.419),vec2(-.441,1.579),vec2(.535,2.312),vec2(.116,2.261));
                for(int i=0;i<4;++i){
                    vec2 dr=room.xy-service[i];
                    float radius=(i==3?.152:.032);
                    float touch=1.-smoothstep(radius*.58,radius+.021,length(dr));
                    float castSize=length((dr+vec2(.009,.43*radius))*vec2(1.,.57))/radius;
                    rgb*=1.-.32*touch-.154*(1.-smoothstep(.7,1.91,castSize));
                }
            }
            float pane=envelope(vec3(-390.034,-408.49,4.881),vec3(.967,.098,.675),.006);
            if(kind==5 && C.g>.75)rgb=mix(rgb,vec3(.912,.862,.752),.3*interior);
            if(room.y>6.1 && room.z>5.58 && C.g>.75)rgb*=vec3(.95,.91,.852);
            if(C.g>.78 && C.b>.72){
                float deckle=octave(W.xz*vec2(24.,8.)+.32*octave(W.xz*7.));
                vec3 washi=mix(vec3(.988,.827,.638),vec3(.935,.962,.971),smoothstep(4.17,5.61,W.z));
                washi*=.85+.062*deckle+.034*noise(W.xz*4.21);
                rgb=mix(rgb,washi,pane);
            }
            if(kind==54 && abs(room.y-2.1)<1.){
                float glint=dot(reflected,normalize(vec3(-.36,.86,.54)));
                float highlight=smoothstep(.873,.976,glint);
                rgb+=vec3(.31,.325,.293)*highlight*(.7+.28*n.z);
                rgb+=vec3(.094,.088,.067)*smoothstep(.57,.76,n.z)*sky;
            }
            float fill=smoothstep(-1.,.5,n.y)*north*(1.-.83*contact);
            rgb+=vec3(.093,.099,.108)*fill*interior;
            if(kind==1)rgb*=mix(vec3(1),vec3(.881,.93,.985),interior*(1.-.31*north));
        }else{
            if(kind==3 && abs(W.z-.18)<.002 && n.z>.95){
                // G0474 mottled russet floor. Shallow chips are inlaid below the top surface.
                vec2 tile=room.xy;
                float raw=octave(tile*.83);
                float lime=octave(tile*2.41+raw*.72);
                float roughness=noise(tile*vec2(2.31,4.76)+.56*lime);
                float mottled=smoothstep(.21,.79,.68*raw+.23*lime+.09*roughness);
                vec3 russet=mix(vec3(.396,.222,.16),vec3(.749,.548,.368),mottled);
                float sweep=exp(-.16*pow(abs(tile.x+1.56),2.)-.059*pow(abs(tile.y+3.),2.));
                russet+=sweep*vec3(.147,.119,.104);
                float shade=exp(-.62*pow(abs(tile.x-.39),2.))*(1.-smoothstep(2.23,4.88,abs(tile.y)));
                float chairs=smoothstep(2.1,2.83,-tile.x);
                float dust=noise(tile*13.4+.417*lime);
                russet+=.058*(dust-.49)+.072*(lime-.49);
                rgb=mix(rgb,russet*(1.-contact*.61),.67*interior);
                rgb*=1.-.253*shade-.238*chairs;
            }
            // Four wall sconces cast individual warm pools between the end posts.
            float nearWall=exp(-2.06*pow(abs(room.y-6.428),2.));
            float dx=abs(abs(room.x+1.25)-2.17);
            float returnLight=exp(-1.12*dx*dx-.89*pow(abs(W.z-2.08),2.));
            rgb+=vec3(.157,.096,.041)*nearWall*returnLight*interior;
        }
    }
    if(kind==1 || kind==2 || kind==5 || kind==53 || kind==54){
        float sheen=(.028+.27*(1.-rough))*(.55+.45*lit);
        vec3 reflection=vec3(.94,.8,.64)*highlight*lit;
        reflection+=vec3(.48,.63,.88)*fresnel*sky;
        if(kind==5)reflection*=.38;
        if(kind==53){
            float rim=smoothstep(.17,.24,reflected.z)-smoothstep(.29,.45,reflected.z);
            reflection+=vec3(.22,.36,.46)*sky+vec3(.86,.76,.64)*rim;
        }
        rgb+=reflection*sheen*(1.-contact)*visible*mask;
    }
    // T09. The packed-earth threshold is set below the timber platform.
    if(abs(W.x+885.)<5.04 && W.y>102.98 && W.y<110.02 && abs(W.z-2.016)<.002 && n.z>.94) {
        float patchDirt=octave(W.xy*1.65);
        vec3 earth=vec3(.621,.477,.318)*(.75+.28*patchDirt)*(.74+.26*smoothstep(106.,110.,W.y));
        float edge=smoothstep(4.12,5.,abs(W.x+885.));
        float riser=1.-smoothstep(5.32,6.29,W.y-100.);
        float stair=(1.-smoothstep(1.74,2.46,abs(W.x+885.)))*(1.-smoothstep(7.22,7.86,W.y-100.));
        float shelter=1.-.42*contact-.41*riser-.117*edge-.164*stair;
        earth*=.967+.077*noise(W.xy*7.8);
        rgb=mix(rgb,earth*max(.218,shelter),.95);
    }
    if(kind==32){
        vec2 g=vec2((W.x+W.y)*.18,W.z*.263);
        float transmission=noise(g*vec2(1.,2.));
        vec3 pane=mix(vec3(.084,.195,.233),vec3(.41,.606,.73),sky);
        pane+=.16*smoothstep(.44,.75,transmission)+.079*sin(g.y*3.14);
        float u=abs(n.x)>.7?W.y+318.5:W.x-412.;
        float storey=floor((W.z-.17)/3.86);
        float upper=smoothstep(1.,15.,W.z);
        float shade=hash(vec2(floor(u/1.432),storey));
        vec3 roomDark=mix(vec3(.113,.193,.226),vec3(.303,.419,.442),shade);
        vec3 backing=mix(roomDark,vec3(.611,.646,.573),.54*smoothstep(.68,.87,shade));
        float line=smoothstep(.49,.68,octave(vec2(u*.081+reflected.y*1.32,reflected.z+.38*storey)));
        pane=mix(backing,mix(vec3(.345,.552,.716),vec3(.731,.846,.879),line),.09+.52*upper+.13*sky);
        pane+=.047*smoothstep(.61,.88,cos(u*5.36));
        rgb=mix(rgb,pane,.77*mask);
    }
    if(kind==6 || kind==13){
        float crown=octave(W.xy*.69+W.z*.44);
        vec3 forest=mix(vec3(.085,.215,.19),vec3(.6,.719,.219),clamp(.22+.38*n.z+.38*lit+.48*(crown-.45),0.,1.));
        if(C.g>C.r)rgb=mix(rgb,forest,.47*(1.-night)*mask);
    }
    if(W.z<-66.){
        vec3 local=W+vec3(60.,1050.,112.);
        float center=1.-smoothstep(12.,48.,abs(local.x));
        float variation=noise(vec2(local.x*.233,floor(local.z*.27)*5.));
        if(abs(n.y)>.98 && abs(local.x)<51. && local.z>5. && local.z<34.6 &&
           local.y>16.9 && local.y<29. && M.y>.27 && kind!=10){
            float entry=center*(1.-smoothstep(13.,21.,local.z));
            vec3 shine=mix(vec3(.85,.183,.128),vec3(1.06,.59,.219),variation);
            rgb=mix(rgb,shine*(.61+.29*center+.18*entry),.71);
            rgb+=entry*vec3(.14,.13,.073);
            bloom*=.73+.29*center;
        }
        if(M.y<.12 && kind!=10){
            float warmth=texture(districtGlow,(W+vec3(284.,1274.,115.))/vec3(448.,448.,28.)).r;
            float direct=1.-exp(-1.7*warmth);
            float arch=exp(-.014*(local.y+40.)*(local.y+40.))*center;
            float ledge=clamp(n.z+.3,0.,1.);
            rgb*=mix(vec3(.7,.79,.92),vec3(1.,.955,.91),direct*.82+.15*center);
            rgb*=1.-.26*contact;
            rgb+=vec3(.12,.058,.021)*direct*(1.-contact)*ledge;
            rgb+=arch*vec3(.135,.057,.011)*ledge;
            // Five lamp houses on each side of PeonyBridge, at the actual tread elevations.
            float j=clamp(round((local.y+37.)/3.44),0.,4.);
            vec3 rel=vec3(abs(local.x)-6.86,local.y+37.-j*3.44,local.z-(.97+.86*j));
            float pool=exp(-dot(rel*vec3(.57,.86,.96),rel*vec3(.57,.86,.96)));
            float stairs=envelope(vec3(-60.,-1080.,-110.),vec3(7.36,7.98,2.17),.68);
            rgb*=mix(vec3(1.),vec3(.82,.876,1.13),stairs);
            rgb+=vec3(.602,.339,.108)*pool*(.83+.17*n.z)*(1.-.4*contact);
            float rail=1.-smoothstep(5.,18.,abs(local.x));
            float paperLight=(.43+.57*smoothstep(.1,.84,cos(local.y*1.38)))*rail;
            rgb+=vec3(.099,.057,.027)*paperLight*(.33+.67*ledge);
            rgb+=vec3(.059,.048,.071)*center*(1.-direct)*(.84-.14*contact);
            if(stairs>.001 && kind==58){
                float slab=floor((local.y+38.001)*1.5);
                float dye=.67*octave(local.xy*1.05)+.33*octave(local.xy*4.5);
                vec3 granite=mix(vec3(.211,.165,.223),vec3(.539,.414,.327),smoothstep(.18,.85,dye));
                float castLight=exp(-dot(rel*vec3(.318,.73,.53),rel*vec3(.318,.73,.53)));
                float midStair=1.-smoothstep(1.,7.,abs(local.x));
                float patina=.72+.17*noise(local.xy*.31)+.13*noise(vec2(slab,.1));
                vec3 diffuse=granite*patina*(.71+.35*max(n.z,0.));
                diffuse+=vec3(.563,.302,.059)*castLight;
                diffuse+=vec3(.201,.076,.028)*midStair*(.38+.56*max(n.z,0.));
                rgb=mix(rgb,diffuse,stairs*.86);
            }
        }
        float shop=1.-smoothstep(8.,22.,abs(local.x));
        shop*=smoothstep(-78.,-63.,local.y)*(1.-smoothstep(8.,16.,local.y));
        // The rails, central bridge and overhead signs share one light field across X=0.
        // Vary only the lateral shopfronts. Keep the illuminated motifs independent.
        shop*=smoothstep(3.75,7.5,abs(local.x));
        if(kind==10)shop=0.;
        float wing=smoothstep(-2.,2.,local.x);
        vec2 lampUV=local.yz*vec2(.19,.34);
        float lightBox=mix(noise(lampUV-vec2(0.,2.43)),noise(lampUV+vec2(0.,2.43)),wing);
        if(kind==12 || kind==11 || M.y>.18){
            float fall=smoothstep(.27,.84,lightBox);
            rgb*=mix(vec3(1.),mix(vec3(.565,.579,.689),vec3(1.1,1.013,.945),fall),shop);
            bloom*=1.-shop*.43*(1.-fall);
        }else{
            float lane=1.-smoothstep(2.3,6.26,abs(local.x));
            float pocket=smoothstep(.24,.77,lightBox)*max(n.z,0.);
            vec3 spill=mix(vec3(.616,.701,.893),vec3(1.046,.936,.773),pocket);
            rgb*=mix(vec3(1.),spill,shop*(1.-.39*lane));
            rgb+=vec3(.012,.016,.043)*shop*(1.-pocket);
        }
        if(kind==52){
            float radius=abs(dot(n,v));
            float core=smoothstep(.08,.99,radius)*(1.-.67*abs(n.z));
            float ribs=cos(st.y*2.*3.14159265*16.)*(1.-smoothstep(.012,.044,fwidth(st.y)));
            vec3 edge=C.g>.5 ? vec3(.618,.132,.049) : vec3(.47,.036,.041);
            vec3 hot=C.g>.5 ? vec3(1.24,.788,.28) : vec3(1.2,.284,.059);
            float roll=noise(local.xy*.62+local.z*.54);
            // Anchor to the actual fixture so a moving camera cannot move the light field.
            float oil=hash(floor(anchor.xy*7.+anchor.z*3.91));
            float rhythm=smoothstep(.14,.89,noise(anchor.xy*.493+anchor.z*1.638));
            float steady=.719+.194*roll+.227*smoothstep(.19,.84,lightBox);
            float heat=steady*mix(1.,.674+.208*oil+.357*rhythm,shop);
            hot=mix(hot,hot*vec3(.972,1.245,1.231),shop*smoothstep(.63,.91,oil)*.79);
            heat*=.94+.101*noise(local.xy*.562);
            rgb=mix(edge,hot,core)*(.979+.053*ribs)*heat;
            bloom=(.28+.48*core)*heat;
        }
    }
}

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


// Inferred fixture spill, registered to the authored emitters and bays.
// Only diffuse surfaces receive this component. No exposure or backbuffer access.
vec3 c12Rooms(vec3 albedo,vec3 n,vec3 v,vec2 oc,vec3 lamp,float night,int kind){
    vec3 p=W+vec3(60.,1050.,112.);
    vec3 gain=albedo;
    if(M.y>.28||kind==52||kind==10||night<=.01)return gain;
    float blocked=1.-.44*oc.y;
    // Point lights from palace12.room(), two 116 W amber practicals at z=-94.87.
    float room=envelope(vec3(-60.,-1000.3,-94.42),vec3(6.58,5.05,1.64),.39);
    if(room>.001){
        vec3 d=vec3(abs(W.x+60.)-1.744,W.y+996.71,W.z+94.87);
        float lambert=max(0.,dot(vec3(abs(W.x+60.)<.0001?0.:sign(W.x+60.)*n.x,n.yz),-d)*inversesqrt(.09+dot(d,d)));
        float wick=loft(d*vec3(1.066,.786,.622));
        float pool=wick*(.29+.84*lambert)*blocked;
        float tatami=smoothstep(.73,.95,n.z)*(1.-smoothstep(-95.74,-95.2,W.z));
        float amber=loft(vec3(d.x*.84,(d.y+.66)*.617,d.z*.44));
        float bounced=loft(vec3(d.x*.64,(d.y-1.33)*1.12,d.z*.72));
        vec3 line=albedo*(.92-.22*max(0.,-n.z))+
            vec3(.789,.419,.133)*pool*(.76+.44*albedo)+
            vec3(.306,.162,.062)*(amber*tatami+.72*bounced)*blocked;
        gain=mix(gain,line,room);
    }
    // Beams receive warm gradients under paired coffer lights. Directional
    // sheen across the cedar floor remains tied to the spacing of the fittings.
    float hall=envelope(vec3(-28.9,-1001.4,-94.67),vec3(20.61,1.77,1.28),.27);
    if(hall>.0){
        float bay=(p.x-7.38)/1.079+10.5-12.8;
        float pitch=2.038;
        float run=bay-pitch*clamp(round(bay/pitch),0.,19.);
        float soffit=loft(vec3(run*1.16,abs(W.y+1001.4)-.67,(W.z+93.56)*.42));
        float along=.55+.39*cos(bay*3.0831+.29*(noise(p.xy*.62)-.5));
        float footing=smoothstep(.87,.99,n.z)*(1.-smoothstep(-95.93,-95.55,W.z));
        float reflectivity=pow(1.-clamp(dot(n,v),0.,1.),2.);
        float variation=.43+.887*noise(vec2(bay*.42,p.y*1.13));
        float glint=variation*loft(vec3(run*(1.441-.513*variation),(abs(W.y+1001.4)-.67)*2.4,0.));
        vec3 oak=albedo*vec3(.88,.879,.957)+blocked*(vec3(.241,.116,.04)*soffit+
           vec3(.224,.113,.056)*(along*.35+glint*.65)*footing*(.54+.51*reflectivity));
        gain=mix(gain,oak,hall);
    }
    // Temple balconies. The gilt apron is below the floor datum on all levels.
    float court=envelope(vec3(-60.,-1018.28,-96.),vec3(17.,8.02,10.5),.46);
    if(court>0. && C.r>1.44*C.b && C.g>.36 && abs(n.z)<.42){
        float h=mod(p.z-8.78+1.05,3.63)-1.05;
        float gold=smoothstep(-.86,-.71,h)*(1.-smoothstep(-.13,-.04,h));
        float u=abs(n.y)>.6?p.x:p.y;
        float panel=.44*octave(vec2(1.23*u,8.2*h))+.56*noise(vec2(.54*u,p.z));
        float up=smoothstep(-.72,-.23,h);
        float seam=exp(-98.*(h+.68)*(h+.68));
        float flash=smoothstep(.49,.72,panel)*(.55+.45*up);
        gain=mix(gain,albedo*(.761+.332*up+.155*panel-.138*seam)+
            vec3(.184,.132,.044)*flash, gold*court);
    }
    // festival._shopfronts. Spill from the real row at the overhang, carried
    // onto the lintel and grille. Width and storey datum change at the stairs.
    float street=envelope(vec3(-60.,-1090.,-103.6),vec3(9.74,53.8,9.36),2.);
    if(street>.0){
        float wing=smoothstep(3.43,5.58,abs(p.x));
        float centre=floor((p.y+109.5)/16.93+.5);
        float deck=centre>=5.?4.:0.;
        float eave=(centre==4.||centre==5.)?8.67:7.7;
        float z=p.z-deck;
        float band=clamp(round((z+.69)/3.46),1.,4.);
        float along=p.y+109.5-16.93*centre+7.2;
        float rail=along-1.593*clamp(round(along/1.593),0.,9.);
        vec3 d=vec3(abs(p.x)-eave+1.028,rail,z-3.46*band+.71);
        float edge=1.-smoothstep(6.25,8.4,abs(along-7.2));
        vec3 normal=vec3(n.x*sign(p.x),n.yz);
        float facing=clamp(dot(normal,-d)*inversesqrt(.12+dot(d,d)),0.,1.);
        float pool=loft(d*vec3(.81,.95,.947));
        float recess=(.41+.59*facing)*pool*edge;
        float soffit=loft(vec3(.77*(d.x+.15),.58*rail,.66*(d.z-.2)));
        vec3 radiance=vec3(.589,.19,.037)*recess+
            vec3(.212,.081,.026)*soffit*(.47+.53*edge)+vec3(.143,.058,.013)*lamp.x;
        gain+=blocked*wing*street*radiance*(.71+.63*albedo);
    }
    return gain;
}

// World-space tide and wave groups. Shore cross sections from CINEMATIC_LAYOUT.
uniform float waterZ;
const vec2 coastY[42]=vec2[](vec2(-9800.0,866.0),vec2(-4760.0,734.0),vec2(-2900.0,775.0),vec2(-1600.0,856.0),vec2(-1400.0,844.0),vec2(-1220.0,860.0),vec2(-1150.0,850.0),vec2(-1000.0,890.0),vec2(-800.0,900.0),vec2(-660.0,891.0),vec2(-500.0,878.0),vec2(-260.0,865.0),vec2(-185.0,868.0),vec2(-150.0,936.0),vec2(-90.0,1054.0),vec2(-5.0,1087.0),vec2(120.0,1075.0),vec2(270.0,1036.0),vec2(347.0,1100.0),vec2(550.0,1076.0),vec2(686.0,1033.0),vec2(864.0,971.0),vec2(1050.0,856.0),vec2(1172.0,719.0),vec2(1266.0,578.0),vec2(1300.0,380.0),vec2(1343.0,186.0),vec2(1390.0,39.0),vec2(1480.0,-38.0),vec2(1580.0,-117.0),vec2(1730.0,-161.0),vec2(1850.0,-137.0),vec2(2000.0,-62.0),vec2(2140.0,62.0),vec2(2270.0,301.0),vec2(2430.0,432.0),vec2(2750.0,678.0),vec2(3290.0,563.0),vec2(3810.0,407.0),vec2(4160.0,6.0),vec2(4980.0,-660.0),vec2(10100.0,-1040.0));
const vec3 shelfY[9]=vec3[](vec3(-1080.0,1100.0,1280.0),vec3(-984.0,1030.0,1331.0),vec3(-933.0,1013.0,1371.0),vec3(-790.0,1040.0,1371.0),vec3(-642.0,1015.0,1330.0),vec3(-560.0,1012.0,1260.0),vec3(-483.0,1010.0,1183.0),vec3(-397.0,1001.0,1111.0),vec3(-357.0,1034.0,1044.0));
float coastEdge(vec2 p){
    float d=1600.;
    for(int i=1;i<coastY.length();i++){
        vec2 a=coastY[i-1].yx,b=coastY[i].yx;
        vec2 q=b-a;
        if(p.y<a.y-26.||p.y>b.y+26.)continue;
        d=min(d,length(p-a-q*clamp(dot(q,p-a)/dot(q,q),0.,1.)));
    }
    if(p.y>shelfY[0].x-68. && p.y<shelfY[shelfY.length()-1].x+68.){
        for(int i=1;i<shelfY.length();i++){
            vec3 a=shelfY[i-1],b=shelfY[i];
            vec2 g=mix(a.yz,b.yz,clamp((p.y-a.x)/(b.x-a.x),0.,1.));
            float j=max(a.x-p.y,max(p.y-b.x,0.));
            float k=max(0.,max(g.x-p.x,p.x-g.y));
            d=min(d,length(vec2(j,k)));
        }
    }
    return d;
}
// The inside and outside follow different bank polylines. Distances in metres.
vec2 castleShore(vec2 p){
    const vec2 bank[15]=vec2[15](vec2(-158.82686,-94.23389),
vec2(-108.64368,-137.71547),
vec2(-39.02171,-152.50674),
vec2(67.70828,-139.94852),
vec2(134.07823,-115.55530),
vec2(167.15386,-64.52586),
vec2(181.85690,-18.44094),
vec2(165.65025,67.05962),
vec2(133.13631,109.20037),
vec2(84.75497,134.66104),
vec2(20.72617,156.78146),
vec2(-72.59811,138.90469),
vec2(-133.94651,105.35811),
vec2(-164.21996,65.15216),
vec2(-177.12116,1.04632));
    const vec2 footwall[15]=vec2[15](vec2(-137.86171,-81.79502),
vec2(-94.30271,-119.53703),
vec2(-33.87084,-132.37585),
vec2(58.77079,-121.47531),
vec2(116.37990,-100.30200),
vec2(145.08954,-56.00845),
vec2(157.85178,-16.00674),
vec2(143.78443,58.20775),
vec2(115.56232,94.78592),
vec2(73.56731,116.88578),
vec2(17.99032,136.08630),
vec2(-63.01516,120.56927),
vec2(-116.26557,91.45084),
vec2(-142.54293,56.55208),
vec2(-153.74117,0.90821));
    vec2 result=vec2(99999.);
    for(int j=0;j<15;j++){
        int k=(j+1)%15;
        vec2 a=p-bank[j],b=bank[k]-bank[j];
        vec2 c=p-footwall[j],d=footwall[k]-footwall[j];
        a-=b*clamp(dot(a,b)/dot(b,b),0.,1.);
        c-=d*clamp(dot(c,d)/dot(d,d),0.,1.);
        result=min(result,vec2(dot(a,a),dot(c,c)));
    }
    return sqrt(result);
}
vec3 estuary(vec3 v,float dist,float direct,int domain){
    bool sea=domain==0,moat=domain==1;
    vec2 p=W.xy;
    float waterline=sea?-3.:moat?.0615:10.098;
    float t=filmSeconds;
    float pixel=max(length(dFdx(p)),length(dFdy(p)));
    float foot=1.-smoothstep(.053,.47,pixel);
    float mid=1.-smoothstep(.33,2.32,pixel);
    float shoal=0.,edge=0.; vec2 banks=vec2(99.);
    vec2 q=p;
    if(sea){
        edge=coastEdge(p);
        shoal=1.-smoothstep(1.4,49.,edge);
    }else if(moat){
        q=p+vec2(686.,-500.);
        banks=castleShore(q);
        edge=min(banks.x,banks.y);
        float rill=1.6*noise(q*.23)+.5*noise(q*.65);
        shoal=(1.-smoothstep(.18,4.8+rill,banks.x))*.83+
              (1.-smoothstep(.22,1.4+.51*rill,banks.y))*.29;
    }else{
        vec2 g=vec2(p.y-855.,-1120.-p.x);
        bool west=g.x<0.;
        q=west?g-vec2(-26.,5.):g-vec2(29.,0.);
        vec2 a=q/(west?vec2(8.,11.):vec2(5.25,4.25));
        a.x-=.73*a.y/(west?8.:5.25);
        float b=length(vec2(a.x/(west?.77+.69*a.y*a.y:.96+.096*sin(3.*atan(a.y,a.x))),a.y));
        shoal=smoothstep(.55,1.02,b);
        edge=max(0.,1.-b)*5.;
    }
    vec2 dir0=sea?vec2(.346,.938):moat?vec2(.866,.5):vec2(-.651,.76);
    vec2 uv=vec2(dot(q,dir0),dot(q,vec2(dir0.y,-dir0.x)));
    uv*=sea?1.:moat?1.42:4.21;
    vec2 drift=vec2(.235,.054)*t;
    vec2 warp=vec2(noise(uv*.069-drift*.281),noise(uv*.118+vec2(29.,17.)+drift*.108))-.5;
    vec2 u=uv+warp*1.246;
    float s0=octave(u*vec2(.065,.28)-drift*.221);
    float s1=noise(u*vec2(.431,1.236)+vec2(.157,-.356)*t+1.13*s0);
    vec2 vx=mat2(.846,.533,-.533,.846)*u;
    float s2=noise(vx*vec2(.82,2.17)+vec2(-.231,.437)*t+.736*s0);
    vec2 slope=vec2((s1-.5)*mid+.58*warp.x,(s2-.5)*foot+.672*(s0-.5));
    if(domain==2){
        slope+=vec2(.37,-.42)*wavePacket(q,vec2(1.87,1.72),t,.41,5.6);
    }
    // Wavelets keep a short transverse crest. Break long ribbons with a
    // crossing current. Gentle slopes under the bridge retain the pier shadow.
    float eddy=noise(vx*vec2(1.79,.88)+vec2(.29,-.137)*t);
    slope=.78*slope+.22*(vec2(eddy,s1)-.5);
    float nearWall=1.-smoothstep(242.,301.,length(eye-vec3(-686.,500.,0.)));
    if(moat){
        // Long capillary trains follow the breeze with weaker ripples travelling across them.
        float rip=1.-smoothstep(.046,.32,pixel);
        vec2 train=vec2(sin(uv.y*4.36+3.9*warp.x+t*1.127+1.7*s0),
                        sin(uv.y*8.61-uv.x*1.69-t*1.65+5.2*warp.y));
        vec2 windSlope=slope;
        slope+=vec2(.146,-.292)*train.x*mid + vec2(.164,.259)*train.y*rip;
        slope+=vec2(.21,.12)*sin(2.1*uv.x+.96*uv.y+.85*t+2.4*warp.x)*mid;
        // Keep calm water under the curtain. Reflect sky and the actual tree line through
        // irregular low-amplitude normals, with a wind-sheltered band near the stonework.
        float flow=noise(vec2(.127,.53)*vx+vec2(.046,-.143)*t+warp*.82);
        vec2 crossed=vec2(s1-.5,flow-.5)*.135*mid;
        slope=mix(slope,.437*windSlope+crossed,nearWall);
        slope*=mix(.32,1.,smoothstep(.08,1.57,edge));
    }
    vec3 n=normalize(vec3(slope*(sea?.021:moat?.036:.012),1.));
    vec3 ray=reflect(-v,n);
    float fres=pow(1.-clamp(dot(n,v),0.,1.),3.);
    float path=.7*octave(p*.0042+vec2(.026,-.013)*t)+.3*octave(p*.018+warp*.61);
    float deep=smoothstep(.194,.793,path);
    vec3 dye=sea?mix(vec3(.041,.306,.486),vec3(.141,.503,.659),deep):
        (moat?vec3(.057,.255,.283):vec3(.065,.357,.395));
    vec3 c=mix(dye,sea?vec3(.215,.674,.668):vec3(.266,.554,.466),shoal*(.54+.31*s0));
    if(moat){
        vec3 bed=mix(vec3(.036,.171,.188),vec3(.109,.313,.313),deep);
        c=mix(bed,vec3(.284,.476,.352),shoal*(.64+.23*s0));
        c*=1.-.41*exp(-max(banks.y-.13,0.)*.67);
    }
    float swell=smoothstep(.44,.688,s0+.105*warp.x);
    c+=vec3(.062,.095,.118)*(swell-.44)*(.44+.56*mid);
    c*=.684+.316*direct;
    vec3 horizon=mix(vec3(.351,.59,.698),vec3(.686,.854,.926),smoothstep(.045,.44,ray.z));
    vec3 incoming=horizon;
    if(pondWeight>0. && abs(waterZ-waterline)<.01 && !mirrorCourt){
        vec3 f=ray*vec3(1.,1.,-1.);
        vec2 tex=.5+.47*vec2(dot(f,rightV),dot(f,upV))/max(.01,dot(f,dir));
        vec2 dx=vec2(.00286,.00161),dy=vec2(-.00181,.00549);
        vec4 tap=textureLod(pondImage,tex,0.)*.4;
        tap+=.15*(textureLod(pondImage,tex+dx,0.)+textureLod(pondImage,tex-dx,0.)+
                 textureLod(pondImage,tex+dy,0.)+textureLod(pondImage,tex-dy,0.));
        float fade=1.-smoothstep(.475,.498,max(abs(tex.x-.5),abs(tex.y-.5)));
        vec3 refl=tap.rgb+(1.-tap.a)*mix(horizon,sky(ray),.70);
        incoming=mix(horizon,refl*vec3(.85,.947,.993)+vec3(.016,.053,.043),pondWeight*fade);
    }
    if(moat){
        float f=.245+.57*pow(1.-clamp(dot(n,v),0.,1.),2.05);
        c=mix(c,incoming,f*(1.-.36*shoal)*(1.-.075*nearWall));
        c*=.76+.24*smoothstep(.12,2.15,banks.y);
        c+=vec3(.071,.089,.088)*(1.-smoothstep(.04,.35,edge))*(.35+.65*s1)*mid;
    }else c=mix(c,incoming,clamp((sea?.112:.208)+fres*(sea?.279:.307)-.098*shoal,0.,.79));
    float brush=noise(u*vec2(.884,3.39)+warp*.31+vec2(.063,-.387)*t);
    float ribbons=smoothstep(.58,.83,.45*s0+.55*brush)*(.32+.68*s1);
    c+=vec3(.082,.126,.117)*mid*ribbons*(.46+.54*direct);
    float crest=smoothstep(.733,.902,.63*s1+.17*s2+.2*s0)*mid;
    float spangle=smoothstep(.765,.896,.49*s2+.32*s1+.19*s0)*foot;
    if(moat){
        float vLight=pow(max(0.,dot(ray,sun)),96.);
        c+=vec3(.65,.71,.65)*vLight*(.16+.42*s1)*direct;
        c+=vec3(.327,.449,.452)*mid*crest*(.31+.69*direct);
        c*=.83+.17*smoothstep(.04,.65,edge);
        return c;
    }
    float flare=pow(max(0.,dot(ray,sun)),31.);
    c+=vec3(.692,.804,.827)*((.245*crest+.417*spangle)*(.21+.84*eddy)+flare*.32)*(.11+.89*direct);
    if(sea){
        float fringe=1.-smoothstep(.04,1.1,abs(edge-.87-.57*sin(t*1.17+s0*3.)-.228*s1));
        c+=vec3(.357,.41,.393)*fringe*smoothstep(.32,.659,s0+.2*s2);
        c=mix(c,vec3(.287,.582,.718)+vec3(.26,.28,.252)*(deep-.5),.48*smoothstep(228.,1818.,dist));
    }else c*=1.-.22*(1.-smoothstep(.06,.588,edge));
    return c;
}

// Metre-space ground, distinct roof and hall materials. Footprint attenuation
// suppresses subpixel brushwork instead of changing mesh detail by distance.
float paletteCode(vec3 rgb){
    return 1.-smoothstep(.23,.81,length(C*255.-rgb));
}
vec3 cityMaterials(vec3 b,vec3 n,int kind,float dist){
    if(dist>1900.||kind>=60)return b;
    vec2 p=W.xy;
    float pix=max(.00015,max(length(dFdx(p)),length(dFdy(p))));
    float fine=1.-smoothstep(.014,.073,pix);
    float mid=1.-smoothstep(.089,.51,pix);
    float farField=1.-smoothstep(370.,1900.,dist);
    float up=smoothstep(.64,.987,n.z);
    // Exterior fired courses wrap the existing raised rolls. True roof slope
    // and the original local height keep successive horizontal joints aligned.
    if(kind==2 && n.z>.16 && (W.z>2.35||W.z< -58.)){
        float ceramic=paletteCode(vec3(68,72,66))+paletteCode(vec3(77,80,73))
            +paletteCode(vec3(75,95,81))+paletteCode(vec3(96,98,91));
        if(ceramic>.5){
            vec2 uv=abs(n.x)>abs(n.y)?p.yx:p.xy;
            float pitch=W.z*5.421;
            float width=max(.001,fwidth(pitch));
            float row=fract(pitch);
            float limit=1.-smoothstep(.185,.696,width);
            float joint=1.-smoothstep(.012,.055+min(.089,width),abs(row-.213));
            float lip=1.-smoothstep(.011,.083+min(.093,width),abs(row-.295));
            float tint=octave(p*.121+vec2(.11*W.z));
            float fired=noise(uv*vec2(1.89,.86)+.114*tint);
            b*=1.+limit*mid*(.083*lip-.198*joint+.039*(row-.55))+.105*mid*(fired-.5);
            b*=mix(vec3(1.051,.98,.907),vec3(.902,1.046,1.139),tint);
        }
    }
    if(up<.04)return b;
    bool park=kind==3 && paletteCode(vec3(225,195,147))>.5;
    bool lawn=kind==3 && paletteCode(vec3(144,148,83))>.5;
    bool garden=kind==3 && (lawn||paletteCode(vec3(177,153,108))>.5);
    bool soil=(kind==3 && (garden||park||W.z<.16||abs(W.z-3.)<.05||abs(W.z-12.08)<.13)) ||
         (kind==2 && (W.z<.004 || (abs(W.x+885.)<56. && abs(W.y-100.)<82. && W.z<2.01) || (abs(W.x+875.)<35. && abs(W.y+815.)<76. && W.z<2.99)) && W.z>-.42 && paletteCode(vec3(169,151,129))>.6);
    bool paved=kind==2 && W.z>-.07 && W.z<.23 && C.r>.32 && (p.x>150.||C.r<.56);
    if((soil||paved) && W.z>-.6){
        vec2 wind=mat2(.895,.446,-.446,.895)*p;
        float lie=octave(p*.092+vec2(.134*noise(p*.57)));
        float bank=octave(wind*vec2(.026,.073)+.64*lie);
        float brush=octave(wind*vec2(.648,2.44)+lie*.91);
        float stain=smoothstep(.35,.724,lie+.226*(bank-.43)+.21*(brush-.46)*mid);
        float chip=noise(wind*vec2(6.13,11.39)+.8*lie);
        vec3 paint=b;
        if(soil){
            float farSilt=kind==2?1.:0.;
            vec3 warm=mix(vec3(1.068,1.035,.968),vec3(.988,1.006,1.064),farSilt);
            vec3 cool=mix(vec3(.817,.879,.949),vec3(.74,.831,.826),farSilt);
            paint*=mix(cool,warm,.061+.94*stain);
            if(lawn||park){
                float islands=smoothstep(.313,.712,bank+.437*(lie-.5)+.18*(brush-.54));
                vec3 old=lawn?vec3(.398,.49,.217):vec3(.775,.636,.434);
                paint=mix(paint,old*(.884+.2*islands+.123*brush),lawn?.38:.125);
                if(lawn)paint*=mix(vec3(.784,.919,.95),vec3(1.019,1.045,.998),islands);
            }
            float drag=noise(wind*vec2(2.4,7.61)+.61*brush);
            // Soft granular deposits cut across the older longitudinal marks.
            if(park || kind==2){
                float patchwork=octave(p*.46+vec2(brush,lie)*.68);
                vec3 deposit=C*(.836+.194*patchwork+.116*(stain-.44));
                paint=mix(paint,deposit,park?.57:.642);
            }
            float stone=smoothstep(.685,.826,chip)*smoothstep(.276,.75,brush);
            paint+=fine*(.026*(drag-.5)+.06*stone);
            paint+=mid*(.056*(brush-.5)+.014*smoothstep(.538,.689,brush));
            if(lawn){
                float tuft=octave(p*2.27+brush*.26);
                float sprig=noise(p*vec2(7.32,9.53)+vec2(brush,.62*tuft));
                float sungrass=smoothstep(.304,.752,.73*lie+.32*tuft+.18*(bank-.55));
                vec3 carpet=mix(vec3(.366,.442,.186),vec3(.622,.659,.329),sungrass);
                carpet+=vec3(.073,.081,.022)*(sprig-.46)*fine;
                carpet+=vec3(.083,.072,.026)*(tuft-.47)*mid;
                paint=mix(paint,carpet,.88);
            }
        }else{
            // Concrete panels laid out along the loading aprons and utility runs.
            bool quay=W.x>1010. && W.y< -445.;
            vec2 g=p/(quay?vec2(4.25,3.4):vec2(2.71,2.94))+.035;
            float w=max(.0007,.5*pix/(quay?3.4:2.71));
            vec2 s=abs(fract(g+.5)-.5);
            float grout=1.-smoothstep(.001,.004+w,min(s.x,s.y));
            float panel=.071*(noise(floor(g)+.5)-.5);
            paint*=.916+.121*stain+.067*(brush-.44)*mid+.069*fine*(chip-.5);
            paint*=1.+panel*mid-(quay?.228:.098)*grout*mid*min(1.,.006/w);
            paint+=.019*mid*smoothstep(.691,.741,lie);
        }
        b=mix(b,paint,up*farField);
    }
    // Timber and woven straw react at different scales in the older rooms.
    if(kind==1 && W.z>0. && (paletteCode(vec3(150,119,66))>.5 || paletteCode(vec3(81,67,53))>.5)){
        float row=floor(W.x/.207);
        float longMark=octave(vec2(W.x*13.86,W.y*.61)+.52*noise(p*1.72));
        b*=1.+up*mid*(.097*(hash(vec2(row,12.))-.5)+.161*(longMark-.451));
    }
    if(kind==5 && paletteCode(vec3(188,172,116))>.5){
        vec2 a=p*vec2(2.03,.93);
        float weave=octave(a*vec2(3.6,1.74));
        float edge=smoothstep(.31,.63,noise(p*.43+.32*weave));
        b*=mix(vec3(.92,.936,.95),vec3(1.051,1.025,.968),edge);
        b+=vec3(.058,.054,.04)*(.37*sin(118.*p.x+.23*weave)+weave-.45)*fine;
    }
    return b;
}
