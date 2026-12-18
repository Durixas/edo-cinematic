#version 450 core
in vec3 W,N,C,M;
in vec2 st;
uniform vec3 eye,sun,east,north,farB,midB,nearB;
uniform sampler2DShadow farMap,midMap,nearMap;
uniform sampler3D districtGlow;
uniform int nLights;
uniform vec4 lamps[512];
uniform float time,openFrac;
uniform vec4 leafRad;
out vec4 frag;
uniform int artView;
float hash(vec2 p){
 vec3 q=fract(p.xyx*vec3(.1031,.1030,.0973));
 q+=dot(q,q.yzx+33.33);
 return fract((q.x+q.y)*q.z);
}
float noise(vec2 p){
 vec2 a=floor(p),b=fract(p);b=b*b*(3.-2.*b);
 return mix(mix(hash(a),hash(a+vec2(1,0)),b.x),mix(hash(a+vec2(0,1)),hash(a+1.),b.x),b.y);
}
float octave(vec2 p){return noise(p)*.55+.28*noise(p*2.35)+.17*noise(p*5.79);}
// R32 mountain belts (60..62) and embedded cedar groups (63..64).
// G0222, G0411. Midslope cloud shade is locked to the land. The long brush
// marks follow contours, while drainage breaks the lower wash into clumps.
// Brushwork for steep or oblique slopes. Sample a continuous volume,
// so a face parallel to an old projection ray cannot smear the leaves.
float edoFoliage(vec3 p){
    float a=floor(p.z);
    float b=fract(p.z); b*=b*(3.-2.*b);
    vec2 uv=p.xy+vec2(83.,47.)*a;
    return mix(noise(uv),noise(uv+vec2(83.,47.)),b);
}
vec3 edoRange(vec3 n,int kind,float dist,float dusk,float night){
    float tier=kind>=63?float(kind-63):float(kind-60);
    float h=W.z/(155.+tier*126.);
    float h01=clamp(h,0.,1.);
    vec2 p=W.xy+W.z*vec2(.38,-.26);
    float swath=octave(p*vec2(.0038,.0051)+2.13*tier);
    float cut=octave(p*.0137+W.z*.006);
    vec2 patchUV=mat2(.73,-.68,.68,.73)*W.xy;
    vec3 q=vec3(patchUV.x,patchUV.y,W.z);
    vec3 bed=q+vec3(16.*cut,12.*swath,0.);
    float brush=edoFoliage(bed*vec3(.042,.040,.061));
    float small=edoFoliage((q.yzx+3.8*brush)*vec3(.088,.124,.095));
    float comb=.58*brush+.42*small;
    // Short, irregular leaf groups with small broken patches of light below them.
    vec3 leafP=q+vec3(2.*small,1.7*brush,1.24*small);
    float speck=edoFoliage(leafP*vec3(.187,.168,.269));
    speck+=.38*(edoFoliage(q.zxy*vec3(.454,.32,.35))-.5);
    float leaves=smoothstep(.35,.61,comb+.78*(speck-.5));
    float lightTip=smoothstep(.59,.77,speck+.33*(small-.5)+.25*(brush-.5));
    float litDir=clamp(.49+.48*dot(n,sun),0.,1.);
    float roll=litDir+.32*(cut-.5)+.26*(swath-.5)+.116*(small-.5)+.108*(leaves-.5);
    float key=.31*litDir+.44*smoothstep(.63,.735,roll)+.25*smoothstep(.81,.91,roll);
    float grass=smoothstep(.31,.72,swath+.33*(comb-.5));
    vec3 low=mix(vec3(.061,.214,.247),vec3(.098,.283,.255),grass);
    vec3 high=mix(vec3(.16,.397,.341),vec3(.36,.537,.297),grass);
    vec3 cover=mix(low,high,key);
    cover+=vec3(.074,.079,.023)*(leaves-.45)+vec3(-.019,.009,.052)*h01;
    cover+=vec3(.112,.125,.048)*lightTip*(key+.17);
    // Silhouette interiors keep evergreen colour well up onto protected slopes.
    vec3 body=cover;
    float ridge=smoothstep(.35,.98,h+.28*(cut-.48)+.21*(swath-.51));
    float upland=clamp(tier*.33+ridge*.24*tier,0.,1.);
    vec3 shale=mix(vec3(.093,.254,.323),vec3(.29,.467,.539),key)
              +vec3(.068,.076,.079)*(comb-.45)+vec3(.067,.053,.04)*(cut-.5);
    body=mix(cover,shale,upland);
    float fracture=octave(vec2(.015*(W.x-W.y)+.013*W.z, .05*W.z+.003*patchUV.y));
    float steep=1.-smoothstep(.46,.84,n.z+.29*(fracture-.5));
    float rock=steep*smoothstep(.53,1.18,h+.38*(cut-.5))*(.13+.153*tier);
    vec3 cliff=mix(vec3(.208,.298,.366),vec3(.602,.64,.641),key)
               + .079*(fracture-.48)+.05*smoothstep(.55,.68,fracture);
    body=mix(body,cliff,rock);
    if(kind>=63){
        float sunward=smoothstep(-.28,.79,dot(n,sun)+.32*(speck-.5));
        vec3 shade=mix(vec3(.055,.196,.253),vec3(.17,.352,.263),grass);
        vec3 tip=mix(vec3(.176,.406,.341),vec3(.391,.56,.258),grass);
        vec3 tuft=mix(shade,tip,.18+.34*sunward+.32*leaves+.16*lightTip);
        body=mix(body,tuft,tier>.5?.48:.73)+.079*(C-vec3(.25,.42,.27));
        body+=vec3(.084,.079,.015)*lightTip*sunward;
    }
    // Reflected warm light falls on the upper ridges as the sun descends.
    vec3 warm=mix(vec3(.198,.166,.254),vec3(.531,.317,.26),
                  clamp(.79*key+.19*swath+.14*h01,0.,1.));
    warm+=vec3(.12,.065,.033)*h01*key+.12*(body-.25);
    float trees=(1.-.41*tier)*(1.-.44*ridge);
    vec3 atDusk=vec3(.15,.149,.222)+vec3(.042,.102,.048)*grass
                +vec3(.269,.146,.042)*(.55*key+.29*leaves+.16*lightTip);
    atDusk+=vec3(.15,.108,.035)*lightTip*key;
    body=mix(body,mix(warm,atDusk,trees*.85),dusk);
    body=mix(body,vec3(.043,.063,.147)+vec3(.038,.06,.119)*key,night);
    float sill=W.z+42.*(cut-.48)+95.*(swath-.46);
    float veil=1.-smoothstep(7.+tier*17.,107.+tier*83.,sill);
    float transmission=exp(-dist*(.000168+.000031*tier));
    float fog=1.-transmission*(1.-.122*tier)*(1.-.25*veil);
    vec3 air=mix(vec3(.56,.766,.846),vec3(.759,.846,.914),.22*tier+.21*veil);
    air=mix(air,vec3(.87,.557,.483)-tier*vec3(.036,.012,-.012),dusk);
    air=mix(air,vec3(.123,.144,.266),night);
    return mix(body,air,fog);
}


float sampleSun(sampler2DShadow map,vec3 p,vec3 b,float bias){
 float s=1./float(textureSize(map,0).x);
 vec2 uv=.5+.5*(p.xy-b.xy)/b.z;
 float z=.5+(p.z+bias*b.z*s)/7900.;
 vec3 at=vec3(uv,z);
 vec3 d=vec3(.71*s,.71*s,0.);
 return .25*(texture(map,at+d)+texture(map,at-d)+texture(map,at+vec3(d.x,-d.y,0))+texture(map,at+vec3(-d.x,d.y,0)));
}
float falloff(vec2 p,vec3 b){
 vec2 v=abs(p-b.xy)/b.z;
 return smoothstep(.72,.99,max(v.x,v.y));
}
float shadow(vec3 n,float f){
 vec3 v=vec3(dot(W,east),dot(W,north),dot(W,sun));
 float k=falloff(v.xy,nearB),l=falloff(v.xy,midB);
 float bias=1.6+min(14.,2.55*sqrt(max(1.-f*f,0.))/max(.05,f));
 float a=0.;
 if(k<1.)a=sampleSun(nearMap,v,nearB,bias);
#ifdef ART_STUDY
 // On the old shopping street, the real eave rolls cast separate tooth shadows.
 // Integrate the sun disk across the receiver plane, using a 7 m roof-to-road throw.
 if(k<1. && n.z>.94 && W.z<.25 && W.z>-.1 && W.x>-421. && W.x< -238. && W.y>-455. && W.y< -330.){
    float t=smoothstep(4.,9.,length(eye-W));
    vec3 rx=vec3(east.x,north.x,sun.x)*.059;
    vec3 ry=vec3(east.y,north.y,sun.y)*.059;
    float total=0.;
    for(int j=-2;j<=2;j++) for(int i=-2;i<=2;i++){
        float w=1./(1.+.36*(i*i+j*j));
        total+=w;
    }
    float sum=0.;
    for(int j=-2;j<=2;j++)for(int i=-2;i<=2;i++){
        float w=1./(1.+.36*(i*i+j*j));
        sum+=w*sampleSun(nearMap,v+rx*i+ry*j,nearB,bias);
    }
    a=mix(a,sum/total,.92+.08*t);
 }
#endif
 if(l<1.&&k>0.)a=mix(a,sampleSun(midMap,v,midB,bias),k);
 if(l>0.)a=mix(a,sampleSun(farMap,v,farB,bias),l);
 return a;
}
vec3 bay(vec3 v,float d,float sunlit){
 vec2 s=W.xy;
 float wave=octave(s*vec2(.055,.105)+vec2(.12*time,.052*time));
 float ripple=noise(s*vec2(.79,4.14)+vec2(time*.31,time*.62));
 float glint=noise(s*vec2(2.,11.5)+vec2(0,time));
 float shine=smoothstep(.83,.94,ripple*.61+.39*glint)*(1.-smoothstep(80.,660.,d));
 float reef=octave(s*.0052);
 vec3 c=mix(vec3(.042,.373,.566),vec3(.255,.642,.721),.46*wave+.44*reef+.10*ripple);
 c+=vec3(.18,.263,.29)*pow(1.-abs(v.z),3.);
 c+=vec3(.15,.21,.19)*smoothstep(.72,.75,wave)*(1.-smoothstep(160.,860.,d));
 vec2 drift=s+79.*vec2(octave(s*.0038),octave(s*.0047+8.));
 float sweep=.57*octave(drift*vec2(.0047,.0081))+.43*octave(drift.yx*.012);
 vec3 bayColor=mix(vec3(.066,.291,.458),vec3(.367,.722,.831),smoothstep(.13,.96,sweep));
 c=mix(c,bayColor,smoothstep(360.,1960.,d)*.72);
 c+=vec3(.118,.096,.073)*smoothstep(.59,.648,wave)*smoothstep(220.,600.,d)*(1.-smoothstep(1540.,3100.,d));
 float creek=1.-smoothstep(.74,1.38,length((s-vec2(944.,-477.))/vec2(101.,165.)));
 c=mix(c,vec3(.066,.274,.343)+.115*wave,.48*creek);
 return c*(.64+.36*sunlit)+shine*vec3(.92,.93,.75);
}
// YG18–30, in the same local metres as yg_rest.py. The front is at y=0.
// Round to the centre of a repeating moulding, rib or tile joint.
float ygRib(float u,float period){
 return abs(u-period*round(u/period));
}
float ygRect(vec2 p,vec2 c,vec2 h,float penumbra){
 vec2 d=abs(p-c)-h;
 return 1.-smoothstep(-penumbra,penumbra,max(d.x,d.y));
}
// Front high lights: 18 spaces per bay. Keep the mean transmission as the
// individual bars go out of focus. The entry beside the vanity is unobstructed.
float ygFront(vec2 q,float blur){
 bool first=q.x<-.84;
 float x0=first?-4.15:-.27;
 float span=first?2.73:2.68;
 float bay=ygRect(q,vec2(x0+.5*span,1.86),vec2(.5*span,.48),blur);
 float stop=ygRib(q.x-x0,span/18.);
 float openBar=smoothstep(.031-blur,.031+blur,stop);
 float aperture=bay*mix(openBar,.58,smoothstep(.025,.16,blur));
 return max(aperture,ygRect(q,vec2(4.05,1.205),vec2(.59,1.135),blur));
}
// A vertical segment test lets an open stall door eclipse the rear lattice.
void ygPanel(vec3 p,vec3 ray,vec2 a,vec2 b,inout float t,inout vec3 col){
 vec2 d=b-a,n=vec2(d.y,-d.x);
 float denom=dot(ray.xy,n);
 if(abs(denom)<.00001)return;
 float hit=dot(a-p.xy,n)/denom;
 if(hit<=0.||hit>=t)return;
 vec3 q=p+ray*hit;
 float u=dot(q.xy-a,d)/dot(d,d);
 if(u<0.||u>1.||q.z<.212||q.z>2.292)return;
 t=hit;
 float border=min(min(u,1.-u)*length(d),min(q.z-.212,2.292-q.z));
 col=mix(vec3(.32,.425,.498),vec3(.267,.381,.237)*(.82+.21*q.z),
         smoothstep(.042,.055,border));
}
vec3 ygMirror(vec3 p,vec3 v,float night,out float glow){
 // Reverse only the component normal to the vanity plane. Clip against the
 // five other sides of the actual room, then test the internal dividers.
 vec3 r=vec3(-max(abs(v.x),.0001),-v.yz);
 vec3 h=(vec3(-5.56,r.y<0.?.025:5.205,r.z<0.?.07:3.005)-p)
          /vec3(r.x,abs(r.y)<.0001?.0001:r.y,abs(r.z)<.0001?.0001:r.z);
 if(abs(r.y)<.0001)h.y=1e5;
 if(abs(r.z)<.0001)h.z=1e5;
 float t=min(h.x,min(h.y,h.z));
 vec3 q=p+r*t;
 vec3 c=vec3(.4,.375,.303);
 vec3 timber=vec3(.135,.145,.12);
 if(t==h.z){
    if(r.z>0.){
       float edge=min(ygRib(q.x,.7),ygRib(q.y,.75));
       c=vec3(.236,.224,.19)*(.52+.48*smoothstep(.014,.028,edge));
    }else{
       float grout=min(ygRib(q.x,.175),ygRib(q.y,.175));
       c=vec3(.168,.237,.268)*(.61+.39*smoothstep(.001,.008,grout));
    }
 }else{
    float along=t==h.x?q.y:q.x;
    float post=t==h.x?abs(abs(q.y-1.77)-.89):ygRib(along,1.6);
    if(q.z<1.323||abs(q.z-2.394)<.055||post<.059)c=timber;
    if(q.z<1.30)c*=.68+.26*smoothstep(.001,.012,ygRib(along,.119));
    float aperture=0.;
    if(t==h.x){
       float bay=ygRect(q.yz,vec2(1.77,1.86),vec2(.862,.475),.009);
       float bar=smoothstep(.022,.038,ygRib(q.y-.88,1.78/12.));
       c=mix(c,timber,bay);
       aperture=bay*bar;
    }else if(r.y<0.)aperture=ygFront(q.xz,.009);
    c=mix(c,mix(vec3(.788,.896,.91),vec3(.224,.296,.408),night),aperture);
 }
 if(r.y<-.001){
    float hit=(.281-p.y)/r.y;
    vec3 u=p+hit*r;
    float edge=ygRib(u.x+4.44,1.12);
    if(hit>0.&&hit<t&&u.z<1.297&&u.x> -4.628&&u.x<2.468&&edge<.188){
       t=hit;
       c=vec3(.54,.65,.713)*(.58+.42*step(.151,edge));
    }
 }
 ygPanel(p,r,vec2(2.88,3.25),vec2(2.88,5.2),t,c);
 for(int j=0;j<4;++j){
    vec2 h=vec2(-2.544+1.72*float(j),3.205);
    ygPanel(p,r,h,h-1.18*vec2(cos(leafRad[j]),sin(leafRad[j])),t,c);
 }
 float mist=.115+.118*pow(1.-abs(v.x),2.)+.041*smoothstep(1.2,1.8,p.z);
 glow=.355*smoothstep(.75,.95,c.g);
 return mix(c,vec3(.577,.746,.822),mist);
}

// Soft daylight enters through the two barred windows and the doorway.
// Integrate the low-frequency veil only along the visible in-room ray. Sharp
// bar shadows are reserved for receivers, so the haze cannot form a moire.
float ygVeil(vec3 p,vec3 e){
 float lengthIn=distance(e,p);
 if(lengthIn<.015||e.y<0.||e.y>5.25||abs(e.x)>5.61||e.z>3.04)return 0.;
 float optical=0.;
 for(int i=0;i<8;i++){
    vec3 a=mix(e,p,(float(i)+.5)*.125);
    vec2 k=a.xz+(a.y+.065)*vec2(.284,.691);
    float beam=ygFront(k,.132);
    float cloud=.22+.78*smoothstep(-.86,.94,sin(k.x*3.1+k.y*1.72));
    float streak=.19+.81*smoothstep(-.96,.79,sin(k.y*15.3+k.x*.12));
    optical+=beam*cloud*streak*exp(-a.y*.987);
 }
 return (1.-exp(-.024*optical*min(lengthIn,9.)))*smoothstep(0.,.85,e.y);
}
vec3 ygInterior(vec3 p,vec3 e,vec3 n,vec3 v,vec3 base,int kind,float night,inout float glow){
 float day=1.-night*.9;
 float proximity=exp(-.89*p.y);
 float soft=.012+.015*p.y;
 vec2 projection=p.xz+(p.y+.065)*vec2(.284,.691);
 float direct=ygFront(projection,soft);
 float endLight=ygRect(p.yz+vec2(.137,.64)*(p.x+5.61),vec2(1.77,1.86),vec2(.89,.48),.17);
 float incidence=max(dot(n,normalize(vec3(.284,-1.,.691))),0.);
 float key=direct*(.15+.85*incidence)*exp(-.121*p.y);
 key+=endLight*.36*max(.0,dot(n,vec3(-.74,.116,.61)));
 float spill=ygFront(p.xz,1.)*proximity;
 float darkBay=smoothstep(3.2,3.55,p.y)*(1.-smoothstep(3.98,4.27,abs(p.x+.56)));
 float diffuse=.5+.24*n.z+.24*max(0.,-n.y)+.08*max(0.,-n.x);
 vec3 ambient=vec3(.369,.414,.416)+vec3(.184,.19,.183)*diffuse;
 ambient+=vec3(.079,.14,.192)*spill*day;
 ambient*=1.-.139*darkBay;
 ambient+=.053*smoothstep(2.33,2.77,p.z);
 vec3 c=base*ambient+vec3(.012,.022,.031);
 c+=day*key*(base*vec3(.512,.494,.423)+vec3(.126,.171,.189));
 if(p.z<.085){
    // Occlusion at the foot of the standing bowls, tankless pedestals,
    // stanchions and drain tubes. Glancing window reflections on glazed tile.
    float unit=ygRib(p.x+4.44,1.12);
    float standing=length(vec2(unit*1.36,p.y-.224));
    float toilet=length(vec2(ygRib(p.x-.30,1.72)*1.44,p.y-4.81));
    float pipe=length(vec2(ygRib(p.y-1.82,1.06),p.x-5.177));
    float occ=.32*(1.-smoothstep(.143,.526,standing))*step(abs(p.x+1.08),3.88);
    occ+=.41*(1.-smoothstep(.187,.554,toilet))*step(abs(p.x+.56),3.45);
    occ+=.37*(1.-smoothstep(.034,.275,pipe))*step(p.y,3.41);
    occ+=.22*(1.-smoothstep(.015,.46,abs(p.y-3.25)))*step(abs(p.x+.56),3.53);
    occ+=.19*exp(-6.*min(5.6-abs(p.x),min(p.y,5.25-p.y)));
    float high=ygRect(vec2(p.y,p.z),vec2(1.72,.07),vec2(.85,.46),.53)*exp(-.386*(5.6+p.x));
    float wet=pow(1.-abs(v.z),3.)*(high*.21+spill*.34+.027);
    c=(c*vec3(.808,.879,.851)+day*wet*vec3(.64,.82,.93))*(1.-occ);
 }else{
    c*=.81+.19*smoothstep(.058,.414,p.z);
 }
 if(kind==7||kind==16){
    vec3 ray=reflect(-v,n);
    float rim=pow(clamp(1.-abs(dot(v,n)),0.,1.),2.);
    float sky=smoothstep(.028,.088,ray.z)*(1.-smoothstep(.614,.751,ray.z));
    float stripe=smoothstep(.61,.74,abs(sin(ray.x*5.81+ray.z*3.53)));
    float band=sky*(.244+.59*stripe)+rim*.54;
    float glint=smoothstep(.894,.988,dot(ray,normalize(vec3(.227,-.87,.52))));
    float satin=kind==7?.255:.113;
    c+=vec3(.756,.912,1.)*(satin*band+glint*satin*1.41);
    if(kind==16&&p.y<.56&&p.x<2.61){
       float edge=ygRib(p.x+4.44,1.12);
       c*=1.-.52*(1.-smoothstep(.131,.172,edge))*smoothstep(.32,.43,p.z)
              *(1.-smoothstep(1.19,1.26,p.z));
    }
 }
 if(kind==15)c=ygMirror(p,v,night,glow);
 float bars=ygRect(p.yz,vec2(1.77,1.86),vec2(.91,.495),.055)*smoothstep(5.43,5.59,-p.x);
 bars+=ygFront(p.xz,.162)*(1.-smoothstep(.029,.36,p.y));
 float flank=ygFront(projection,.16)*exp(-1.09*p.y)*smoothstep(.83,1.31,p.z);
 float veil=day*clamp(ygVeil(p,e)+.385*bars+.34*flank,0.,.704);
 c=mix(c,vec3(.825,.943,1.),veil);
 glow=max(glow,.91*veil);
 return c;
}
void main(){
 vec3 n=normalize(N),v=normalize(eye-W);
 if(dot(v,n)<0.)n=-n;
 if(artView==2){frag=vec4(.5+.5*normalize(N),1.);return;}
 if(artView==3){frag=vec4(.74,.87,.99,1.);return;}
 if(artView==4){frag=vec4(C,1.);return;}
 if(artView==5){frag=vec4(vec3(M.z),1.);return;}
 if(int(M.x+.5)==14 && artView==0){
    float angle=1.-abs(dot(v,n));
    float skew=dot(W.xy,vec2(-.209,.978))+W.z*.66-v.y*.55;
    float glint=smoothstep(.954,.986,cos(1.11*skew));
    if(W.x>462.17 && W.x<462.23 && W.y> -298. && W.y< -295.12 && W.z<2.8){
        float s=smoothstep(.15,.83,octave(W.yz*2.71));
        frag=vec4(vec3(.514,.664,.758)+s*.062+glint*.11,.57+.163*angle);
        return;
    }
    frag=vec4(vec3(.632,.847,.947)+glint*.124,.161+.29*pow(angle,3.)+.206*glint);return;
 }
 float dist=length(eye-W),f=dot(n,sun);
 float under=(1.-smoothstep(292.,404.,abs(W.y+1050.)))*(1.-smoothstep(-6.,-.2,W.z))*(1.-smoothstep(360.,480.,abs(W.x+60.)));
 float lit=f>0.?shadow(n,f)*smoothstep(.012,.14,f):0.;
 float dusk=smoothstep(103.,135.,time),night=smoothstep(123.,148.3,time);

 float skyGate=1.-under*(1.-openFrac);
 lit*=skyGate;
 if(artView==1){
    float key=max(0.,dot(n,normalize(vec3(-.51,-.21,1.))));
    frag=vec4(vec3(.27+.29*key+.14*n.z+.21*lit+.08*abs(dot(n,v))),1.);
    return;
 }
 float band=.79+.13*smoothstep(.16,.22,f)+.08*smoothstep(.63,.67,f);
 vec3 base=C;
 int kind=int(M.x+.5);
 if(kind>=60 && kind<=64 && artView==0){
    frag=vec4(edoRange(n,kind,dist,dusk,night),0.);
    return;
 }
 vec2 a=st*2.;
 float area=max(length(dFdx(a)),length(dFdy(a)));
 float fine=1.-smoothstep(.003,.026,area);
 float medium=1.-smoothstep(.08,.47,area);
 vec2 p=W.xy+W.z*vec2(.37,.79);
 // Integrate each 14 mm hospital joint across the projected pixel footprint.
 // Receivers use exactly the same grid as the floor mesh in the Blender source.
 if(kind==31){
    vec2 g=(W.xy-vec2(460.,-295.))/.8+.5;
    vec2 fw=max(fwidth(g),vec2(.0003));
    vec2 distG=abs(fract(g+.5)-.5);
    vec2 alpha=clamp((min(distG+.5*fw,vec2(.00875))-max(distG-.5*fw,vec2(-.00875)))/fw,0.,1.);
    alpha=mix(alpha,vec2(.0175),smoothstep(.19,.62,fw));
    float joints=max(alpha.x,alpha.y);
    vec3 tiles=W.x>454.&&W.x<462.2&&W.y< -298.?vec3(.554,.638,.761):vec3(.465,.456,.601);
    base=mix(tiles,vec3(.893,.907,.977),.85*joints);
    base+=.028*(octave(W.xy*.667)-.5);
 }
 // Directional exposure and height from the same world-grid shadow atlas.
 vec3 pSun=vec3(dot(W,east),dot(W,north),dot(W,sun));
 float openSky=0.;
 if(dist<45.){
    for(int k=0;k<8;k++){
        float a=float(k)*.7854;
        vec3 probe=pSun+vec3(cos(a),sin(a),1.01)*(1.56+float(k%3)*.95);
        openSky+=texture(nearMap,vec3(.5+.5*(probe.xy-nearB.xy)/nearB.z,.5+probe.z/7900.))*.125;
    }
 }
 float shelter=(1.-openSky)*(1.-smoothstep(23.,35.,dist))*(1.-lit);
 float wash=(octave(p*.73)-.48)*.15*medium;
 if(kind==1){
  float knots=noise(a*vec2(.87,4.2));
  float grain=octave(vec2(a.x*1.14,a.y*31.+2.45*knots+1.23*sin(a.x*1.36+.5*a.y)));
  base*=1.+.27*(grain-.46)*fine+.15*(knots-.48)*medium;
  base+=vec3(.05,.024,.01)*smoothstep(.64,.73,grain)*fine;
 }else if(kind==2||kind==4||kind==3){
  float rough=octave(a*11.7)-.48;
  base*=1.+fine*rough*(kind==2?.21:.109);
  if(kind==3)base+=.077*(octave(a*1.87)-.49)*medium;
 }else if(kind==5){
  base*=1.+.035*fine*sin(242.*a.y)+.07*(noise(a*37.)-.48)*fine;
 }else if(kind==6||kind==13){
   float leaf=octave(p*vec2(4.5,6.1));
   float patchTint=octave(p*1.56);
   vec3 tint=C.r>C.g?vec3(.99,.74,.57):vec3(.66,.84,.351);
   base=mix(base,tint,.28*smoothstep(.46,.78,patchTint)*medium);
   base+=smoothstep(.66,.72,leaf)*vec3(.102,.121,.046)*medium;
 }
 base*=1.+wash;
 // Cooler tile bands, warmer diffuse plaster, small variation on individual fired tiles.
 if(kind==2&&C.r<.47&&C.g<.49){
   float surf=dot(n,normalize(sun+v));
   base=mix(base,base*vec3(.81,.985,1.22),.75);
   base+=vec3(.066,.065,.057)*smoothstep(.88,.975,surf)*lit;
 }
 if(kind==1){
   float soft=pow(max(0.,dot(n,normalize(v+sun))),11.);
   base+=vec3(.116,.097,.083)*soft*lit;
 }
 if(kind==0 && C.r>.64 && C.g>.4 && C.b<.42){
    float gold=smoothstep(.71,.95,dot(n,normalize(v+sun)));
    base*=.91+.12*noise(a*3.1)*medium;
    base+=gold*vec3(.246,.161,.052);
 }
 if(kind==13){
    vec3 vein=C.r>C.g?vec3(.99,.52,.153):vec3(.59,.792,.19);
    float broad=octave(W.xy*.72+W.z*.42);
    float speck=smoothstep(.57,.74,broad)*(.52+.48*max(n.z,0.));
    float blush=smoothstep(.12,.72,dot(n,sun))*.8+.2;
    base=mix(base,vein,(.18*speck+.089*blush)*lit);
    base*=.88+.20*smoothstep(.31,.67,broad);
    base+=vein*.106*lit*pow(1.-abs(dot(v,n)),2.);
 }
 if(kind==6)base=mix(base,vec3(dot(base,vec3(.32,.54,.14))),.11);
 
 // Wood pores and mineral speckling are anchored to the object surface.
 if(kind==1){
   float fibers=octave(vec2(a.x*4.,a.y*87.+3.7*noise(a*4.4)));
   float glaze=smoothstep(.57,.74,fibers);
   base*=1.+(.218*glaze-.058)*fine;
   base*=1.+.26*(octave(a*vec2(.36,1.1))-.45)*medium;
 }
 if(kind==2||kind==4||kind==3){
    float wash=octave(p*vec2(1.7,.67)+.33*octave(p*1.6));
    float patina=octave(p*vec2(8.7,2.1));
    float feet=1.-smoothstep(-.4,1.32,W.z);
    base*=1.+.224*(wash-.47)*medium+.14*(patina-.48)*fine;
    if(under<.03&&W.z>=.0)base*=1.-.39*feet*(1.-abs(n.z))*wash;
    if(kind==2 && n.z>.42 && C.r<.47 && C.g<.49){
       vec2 slope=abs(n.x)>abs(n.y)?W.yx:W.xy;
       float stroke=smoothstep(.28,.77,noise(slope*vec2(18.,.92)))*medium;
       base+=vec3(.024,.039,.043)*stroke;
    }
 }
#ifdef ART_STUDY
 float weight=studyMask();
 float cover=0.;
 if(weight>0. && dist<120.)cover=architecture(n)*(1.-smoothstep(85.,120.,dist));
 base=pigment(base,a,n,kind,weight);
 base=cityMaterials(base,n,kind,dist);
#endif
 vec3 shade=vec3(.564,.636,.788)+vec3(.053,.081,.077)*n.z;
 vec3 light=mix(shade,vec3(1.163,1.079,1.025)*band,lit);
 light+=vec3(.046,.025,.02)*max(0.,-n.z);
 // Diffuse sky, cool shade and warm reflected light on eaves.
 vec3 late=mix(vec3(.47,.415,.576)+vec3(.066,.06,.085)*n.z,vec3(1.283,.71,.455)*band,lit);
 light=mix(light,late,dusk);
 vec3 moon=mix(vec3(.202,.225,.392)+vec3(.036,.054,.107)*n.z,vec3(.381,.484,.684)*band,lit);
 light=mix(light,moon,night);
 vec3 cavern=vec3(.218,.193,.336)+.084*n.z;
 light=mix(light,cavern,under*(1.-.86*openFrac));
 float alley=exp(-abs(W.x+60.)*.088)*smoothstep(-1174.,-1150.,W.y)*(1.-smoothstep(-1036.,-1014.,W.y));
 float gas=under*night;
 float boudoir=(1.-smoothstep(54.,84.,abs(W.x+60.)))*(1.-smoothstep(43.,80.,abs(W.y+1020.)));
 float market=max(alley,boudoir*.71);
 vec3 amber=vec3(.81,.359,.127);
 float deck=1.-smoothstep(-105.,-91.,W.z);
 light+=vec3(.612,.277,.145)*gas*(.117+.275*market)*(.82-.29*n.z);
 // Bounced light from the floors of the lower shops, dim roof ridges above.
 float pits=gas*deck*max(n.z,0.);
 vec2 lanternField=W.xy*mat2(.042,.027,-.03,.050);
 float pools=smoothstep(.16,.78,octave(lanternField+.39*octave(W.xy*.182)));
 float stones=step(.24,n.z)*(1.-smoothstep(-107.,-104.,W.z));
 // The room treatment ends at its ceiling. Never darken the roof or the sliding cover.
 float roomZ=smoothstep(-97.5,-96.18,W.z)*(1.-smoothstep(-92.5,-91.3,W.z));
 float home=roomZ*(1.-smoothstep(6.,14.,abs(W.y+1000.9)));
 float corridor=home*smoothstep(-48.,-45.,W.x)*(1.-smoothstep(-10.,-7.,W.x));
 if(under>.1){
    light*=1.-.44*home*(1.-corridor)*(1.-.84*smoothstep(-1005.,-998.,W.y))*(1.-smoothstep(0.,14.,abs(W.x+60.)));

    light+=gas*vec3(.297,.115,.049)*(.35+.71*pools)*deck*(.39+.61*max(n.z,0.));
 }
 light+=vec3(.215,.12,.064)*max(-n.z,0.)*(.54+.46*lit);
 // Lit lower courtyards, with stronger reflected light on the paving.
 float eveningStreet=smoothstep(113.,147.,time)*smoothstep(-4.,.1,W.z)*(1.-smoothstep(3.,16.,W.z));
 float lane=noise(W.xy*.071);
 light+=eveningStreet*vec3(.247,.103,.028)*(.31+smoothstep(.42,.79,lane));


 vec3 emit=vec3(0);
 for(int j=0;j<nLights;++j){
   vec4 lamp=lamps[j*2],col=lamps[j*2+1];
   vec3 dp=lamp.xyz-W;float r=dot(dp,dp)+.82;
   if(r>lamp.w*2.)continue;
   float s=lamp.w/(55.*r+col.w*col.w*12.);
   float gain=(.26+.74*max(0.,dot(n,dp)*inversesqrt(r)))*s;
   if(abs(lamp.x+30.)<6. && abs(lamp.y+652.)<7.36 && lamp.z>1.9 && lamp.z<4.15){
       float throughDoor=(1.-smoothstep(1.,2.,abs(W.x+30.)))*(1.-smoothstep(-645.9,-643.58,W.y));
       float wallLeak=(1.-smoothstep(6.42,6.95,abs(W.x+30.)))*max(throughDoor,1.-smoothstep(-645.83,-645.19,W.y));
       gain*=wallLeak*smoothstep(-660.48,-659.82,W.y)*(1.-smoothstep(4.96,5.27,W.z));
   }
   emit+=col.rgb*gain;
 }
 light*=1.-shelter*vec3(.197,.211,.249)*(1.-under);
 emit=emit/(1.012+emit)*(.783+.465*night);
 emit*=mix(vec3(1.,.945,.851),vec3(1.13,.955,.92),under);
 
 // Variable ambient bounce in covered rooms and shopfronts. Leave the lettering clear.
 float ambient=shelter*(1.-under)*(1.-.76*night);
 vec3 floorTint=mix(vec3(.103,.058,.022),vec3(.021,.055,.107),smoothstep(.0,.94,n.z));
 float warmEdge=pow(clamp(1.-abs(dot(v,n)),0.,1.),4.);
 float selfShade=smoothstep(.24,.8,octave(W.xy*.335+W.z*.086));
 light*=1.-ambient*vec3(.071,.117,.144)*(.67+.66*selfShade);
 light+=ambient*floorTint*(.36+.58*(1.-selfShade));
 if(kind==1||kind==7)light+=warmEdge*vec3(.101,.123,.155)*(.28+.7*lit);
#ifdef ART_STUDY
 if(!materialOnly){light=studyLight(light,n,lit,cover,night,weight);emit*=1.-.34*cover*weight;
    vec3 room=W-vec3(-390.,-415.,0.);
    float inside=envelope(vec3(-391.3,-414.54,3.32),vec3(3.69,5.72,2.8),.27);
    emit*=1.-inside*vec3(.42,.252,.14);
    if(room.z>3.4 && room.y>6.5 && inside>.08 && C.b>.72 && C.g>.78 && abs(room.x)<1.){
        light+=vec3(.294,.228,.136);
    }}
#endif
#ifdef ART_STUDY
 vec2 oc11=vec2(0.);
 vec3 lamp11=vec3(0.);
 if(!materialOnly && !c11Control && kind!=8 && kind!=33 && kind<60){
    oc11=shelterBands(n,dist);
    if(under>.001)lamp11=lanternKey(n,oc11);
    c11Lighting(light,emit,n,v,kind,lit,night,dusk,under,dist,oc11,lamp11);
 }
#endif
 if(artView==6){frag=vec4((light+emit)*.72,1.);return;}
 vec3 color=base*(light+emit)+vec3(.021,.029,.054)*(1.-lit);
 color+=emit*vec3(.071,.037,.021);
 // Local reflected light from the shop rows reaches the stone and roof eaves.
 color+=pits*vec3(.476,.215,.062)*(.155+.315*stones)*(.43+.62*pools)*(.37+.64*market);
 float farGlow=smoothstep(40.,160.,dist)*under;
 float road=1.-smoothstep(4.,8.,abs(W.x+60.));
 float crossing=1.-smoothstep(3.,9.,abs(W.y+1190.));
 float garden=1.-smoothstep(7.,21.,abs(W.y+1034.));
 float ribbon=max(road*alley,max(crossing,garden*boudoir));
 color+=vec3(.542,.201,.041)*gas*deck*ribbon*(.037+.224*farGlow);
 color*=1.-.19*gas*(1.-deck)*(1.-market);
 if(under>.01&&n.z>.73&&W.z> -105.&&W.z< -78.){
    vec2 tile=abs(n.x)>abs(n.y)?W.yx:W.xy;
    float rib=abs(fract(tile.x*3.1)-.5);
    float course=abs(fract(tile.y*1.72)-.5);
    float track=1.-smoothstep(.2,.76,fwidth(tile.x)*3.1);
    color+=track*(.023*smoothstep(.37,.49,rib)-.036*(1.-smoothstep(.013,.08,course)));
    color*=1.+.32*(octave(tile*.53)-.47)*medium;
 }
 // Light leaking across the lintel and ceiling braces, with dark tube silhouettes.
 if(W.z> -92.&&W.z< -21. && under>.1){
    float bracket=octave(W.xy*.031+W.z*.027);
    color*=mix(.53,1.14,bracket);
 }
 if(eveningStreet>0.){
    float doc=1.-smoothstep(4.,8.,distance(W.xy,vec2(55.,-557.)));
    float hall=1.-smoothstep(4.,7.,distance(W.xy,vec2(-33.42,-636.66)));
    float practical=max(doc,hall)*smoothstep(.2,2.,W.z)*(1.-smoothstep(3.2,5.2,W.z));
    color+=base*practical*vec3(.49,.335,.207);
 }
 // Long lantern reflections stay attached to paving stones.
 if(gas>.0 && W.z< -106. && n.z>.7){
    float shine=pow(max(0.,1.-abs(n.z*v.z)),2.)*(.5+.5*noise(4.*a));
    float path=cos((W.x+60.)*1.08+noise(a*3.1)*.172);
    color+=amber*gas*market*shine*(.183+.141*path)*smoothstep(.21,.56,noise(vec2(W.x*.75,W.y*6.)));
 }
 if(kind==7){
    vec3 refl=reflect(-v,n);
    float h=clamp(.53+.81*refl.z,0.,1.);
    vec3 env=mix(vec3(.086,.203,.32),vec3(.81,.939,.98),smoothstep(.067,.715,h));
    float stripe=smoothstep(.458,.47,h)*(1.-smoothstep(.54,.55,h));
    env+=.17*stripe;
    env=mix(env,env*vec3(1.,.616,.44),dusk);
    env=mix(env,vec3(.131,.21,.376)*(.64+.6*h)+.035*stripe,night);
    float fres=pow(max(0.,1.-max(0.,dot(n,v))),2.);
    float line=smoothstep(.64,.665,octave(refl.xy*vec2(6.,3.)+refl.z*7.));
    color=mix(color,env*(.53+.47*lit),(.18+.21*fres+.12*line)*(1.-.86*under));
    color+=pow(max(dot(refl,sun),0.),61.)*.57*lit*(1.-.65*night);
 }
 // Brushed shell of the terminal reflects a band of bright sky along its curvature.
 if(kind==7&&W.z>33.&&distance(W.xy,vec2(0.,160.))<39.){
    vec2 norm=normalize(W.xy-vec2(0.,160.));
    float high=smoothstep(42.,225.,W.z);
    float h=abs(dot(norm,normalize(vec2(.976,.218))));
    float face=clamp(dot(norm,vec2(.219,-.976)),0.,1.);
    float streak=(.27*exp(-h*h*9.)+.36*exp(-h*h*49.))*pow(face,4.);
    float sparkle=exp(-(W.z-267.)*(W.z-267.)/1681.-h*h*147.)*.44;
    color=mix(color,vec3(.39,.662,.726),.18*high);
    color+=vec3(.93,1.,1.)*(streak*(.51+.42*high)+sparkle);
 }
#ifdef ART_STUDY
 if(kind==8)color=estuary(v,dist,lit,0);
 else if(kind==0 && W.z>.059 && W.z<.065 && distance(C,vec3(36,56,66)/255.)<.004 && abs(W.x+686.)<210. && abs(W.y-500.)<197.)color=estuary(v,dist,lit,1);
 else if(kind==7 && abs(W.z-10.098)<.002 && abs(W.x+1120.)<20. && abs(W.y-855.)<36.)color=estuary(v,dist,lit,2);
#else
 if(kind==8)color=bay(v,dist,lit);
#endif
 if(kind==9 && W.z>35.)color*=vec3(.88,1.07,1.16);
 if(kind==8||kind==9)color*=mix(mix(vec3(1.),vec3(.97,.65,.59),dusk),vec3(.165,.228,.413),night);
 float amberGlass=step(1.5,W.z)*step(6.9,float(kind))*step(float(kind),7.1)*step(abs(n.z),.14);
 // Dark brass and lit paper screens. Retain geometry at night.
 float glow=clamp(M.y*(.82+.24*night)+under*max(C.r-C.b-.22,0.)*.62,0.,1.);
 if(amberGlass>0. && C.b>C.r+.074 && (W.z<36. || (W.z<215. && distance(W.xy,vec2(0.,160.))>43.))){
    float spot=step(.73,noise(floor(W.xy*.37)+floor(W.z/3.5)));
    float tower=smoothstep(38.,64.,W.z);
    vec2 grid=vec2(dot(W.xy,vec2(1.,1.))*.369,W.z/3.51);
    float band=hash(floor(grid)+vec2(9.,42.));
    float levels=noise(vec2(floor(W.z/3.51)*.551,dot(n.xy,vec2(3.1,-.77))));
    float offices=smoothstep(.57,.74,band*.74+.26*levels);
    float shape=smoothstep(.034,.12,fract(grid.x))*(1.-smoothstep(.88,.96,fract(grid.x)));
    shape*=smoothstep(.05,.18,fract(grid.y))*(1.-smoothstep(.81,.95,fract(grid.y)));
    spot=mix(spot,offices*(.24+.76*shape),tower);
    vec3 lamp=mix(vec3(.948,.566,.236),vec3(.492,.742,.996),tower*smoothstep(.58,.8,levels));
    color=mix(color,lamp,spot*night*.44);
    glow+=spot*night*.34;
 }
 color=mix(color,C*vec3(1.29,1.12,.978)+vec3(.061,.015,.006),glow);
 if(M.y>.05)color+=C*under*.091;
 if(under>.01&&M.y>.27){
    float fire=smoothstep(-110.,-87.,W.z)*boudoir;
    vec3 silk=mix(vec3(1.29,.681,.245),vec3(1.31,.375,.235),fire*.81);
    color=mix(color,silk,step(.05,C.r-C.b)*(.45+.25*market));
    glow=max(glow,.66*market);
 }
 if(under>.01 && distance(W,vec3(-47.74,-1035.73,-81.82))<3.51 && abs(W.y+1035.73)<.26){
    color=M.y>1. ? vec3(1.325,1.18,.88) : color+vec3(.73,.014,.006);glow=max(glow,.9);
 }
 if(under<.03&&distance(W.xy,vec2(315,-370))<3.5&&W.z<40.1){
    color*=mix(vec3(.21,.153,.168),vec3(1.09,.944,.782),smoothstep(26.,40.,W.z));
 }
 // Warm shop bays alternate with unlit rooms along the lower streets.
 if(under>.01 && kind!=10 && W.z< -67.){
    vec2 grid=W.xy/vec2(6.11,5.34)+vec2(.17,.61)*floor((W.z+112.)/3.84);
    float pane=mix(.48,octave(grid),1.-smoothstep(48.,172.,dist));
    float gallery=smoothstep(15.,26.,abs(W.x+60.));
    float amt=night*gallery*(1.-.67*boudoir)*(1.-smoothstep(.42,.79,abs(n.z)));
    float idle=1.-smoothstep(.22,.62,pane);
    color*=1.-amt*idle*vec3(.53,.476,.32);
    glow*=1.-amt*idle*.77;
    color+=amt*vec3(.078,.039,.012)*smoothstep(.59,.79,pane);
 }
 // Atmospheric perspective is continuous across the high/low transition.
 float fog=1.-exp(-dist*.000243);
 // Broad indirect light from cloud gaps keeps adjacent wards legible from the air.
 float haze=smoothstep(290.,1620.,dist)*(1.-smoothstep(32.,134.,W.z));
 if(kind!=8 && haze>0.){
   float q=octave(W.xy*vec2(.0031,.0044)+.0035*time);
   vec3 tint=mix(vec3(.64,.75,.832),vec3(1.34,1.31,1.21),smoothstep(.21,.76,q));
   color*=mix(vec3(1.),tint,haze*.94);
 }
 vec3 air=mix(vec3(.545,.736,.819),vec3(.791,.881,.944),smoothstep(1100.,4500.,dist));
 if(kind==9 && W.z>50.)fog=min(fog+.079,.88);
 if(dist>330.&&W.z<54.&&kind!=8){
   float trees=octave(W.xy*.0039);
   float mass=smoothstep(290.,1830.,dist)*(1.-smoothstep(14.,55.,W.z));
   color=mix(color,vec3(.185,.39,.39),mass*(.071+.39*trees));
 }
 if(kind==8){
    float horizon=smoothstep(1780.,4350.,dist);
    fog*=.54+.35*horizon;
    color+=vec3(.154,.102,.077)*horizon*dusk;
 }
 // Indirect twilight in the stand of low timber houses.
 if(under<.03&&dist>65.&&W.z<17.&&W.z>-.2&&kind!=8){
    float a=smoothstep(65.,268.,dist)*(1.-smoothstep(12.,17.,W.z));
    float layer=octave(W.xy*.011+vec2(.09,.03));
    color*=mix(vec3(1.),mix(vec3(.668,.741,.825),vec3(1.17,1.08,.94),smoothstep(.26,.705,layer)),a);
    // The courtyard and approach use the same silt as the surrounding low streets,
    // but sit on a raised grade. Match the neighbourhood ambient contribution.
    bool raisedLane=abs(W.x+885.)<56. && abs(W.y-100.)<82. && W.z<2.024 && kind==2;
    raisedLane=raisedLane || (abs(W.x+875.)<35. && abs(W.y+815.)<76. && W.z<2.99 && kind==2);
    if((W.z<.26 || raisedLane) && n.z>.8)color*=mix(vec3(1.),vec3(.73,.782,.807),a*(.74+.26*layer));
    if(kind==7&&W.z>1.3&&W.z<11.&&abs(n.z)<.47){
       float house=noise(floor(W.xy*.104)+floor(W.z/3.5)*.51);
       float interior=smoothstep(.542,.727,house)*max(night,.42*dusk);
       color+=vec3(.537,.242,.029)*interior;
       glow+=.44*interior;
    }
 }
 if(W.z>25.)fog*=1.-.24*smoothstep(25.,136.,W.z);
 air*=mix(vec3(1.),vec3(.882,.956,.97),smoothstep(330.,1800.,dist));
 air=mix(air,vec3(.968,.573,.49),dusk);
 air=mix(air,vec3(.127,.151,.277),night);
 if(under>.1){
    glow=max(glow,gas*deck*ribbon*.55);
    float hall=roomZ*(1.-smoothstep(6.,9.,abs(W.x+60.)))*(1.-smoothstep(6.,10.,abs(W.y+1000.9)));
    color*=1.-hall*(.49-.452*smoothstep(-1002.,-996.,W.y));
    color+=gas*vec3(.697,.214,.024)*farGlow*deck*(.018+.099*pools+.061*ribbon);
    // Each bay of an emitting facade has a different screen and inner light level.
    bool litScreen=M.y>.25&&W.z< -77. && abs(n.z)<.56;
#ifdef ART_STUDY
    // The brass rail and peonies use the same luminous yellow as window paper.
    // Their curved faces must never be split by the per-bay occupancy grid.
    float bridgeMetal=envelope(vec3(-60.,-1093.6,-105.),vec3(7.,1.3,3.2),.49);
    if(!materialOnly && M.y>.88 && C.r>.96 && C.g>.87 && C.b<.74 && bridgeMetal>0.){
        vec3 ray=normalize(vec3(.51,-.64,.46));
        float gloss=smoothstep(.63,.91,dot(reflect(-v,n),ray));
        float lambert=smoothstep(-.43,.87,dot(n,ray));
        vec3 gilt=mix(vec3(.913,.473,.134),vec3(1.033,.823,.366),lambert);
        gilt+=vec3(.125,.17,.181)*gloss;
        color=mix(color,gilt,bridgeMetal*.937);
        glow=mix(glow,.46+.29*lambert+.15*gloss,bridgeMetal);
        if(bridgeMetal>.001)litScreen=false;
    }
#endif
    if(litScreen){
        float section=hash(floor(W.xy/vec2(4.62,4.73))+floor(W.z/3.44)*.37);
        float mullion=octave(vec2(W.x+W.y,W.z)*vec2(.51,.89));
        float variation=smoothstep(.14,.74,noise(floor(W.xy*.113)+floor(W.z/3.37)*.73));
        float hot=.389+.34*smoothstep(.03,.81,section)+.19*smoothstep(.36,.78,mullion)+variation*.16;
        if(W.z> -89.||abs(n.y)>.993&&abs(W.x+60.)<23.)hot=max(.794,hot);
        color*=mix(vec3(hot,hot*.873,hot*.739),vec3(hot*.979,hot,hot*1.14),section);
        glow*=hot;
    }
 }else if(W.z<12.&&W.z>-1.2&&night>0.){
    color*=1.-night*.21;
 }
 color=mix(color,air,fog);
 color=mix(color,mix(vec3(.366,.281,.522),vec3(.106,.092,.157),night),under*.302*(1.-exp(-dist*.009)));
 // Warm lamp pools, cool outer paving and controlled elastic contrast in the theatre.
 if(under>.01 && M.y<.34 && night>.2){
    float paving=smoothstep(.57,.98,n.z)*(1.-smoothstep(-108.1,-106.,W.z));
    float pool=mix(.18+.64*pools,.5+.5*cos((W.y+1145.)*.798),alley*(1.-smoothstep(65.,125.,dist)));
    float tile=octave(W.xy*vec2(.73,.41));
    float center=1.-smoothstep(1.,7.,abs(W.x+60.));
    float brightness=mix(.596,.927,.24*pool+.39*tile+.33*(1.-center));
    color*=mix(vec3(1.),vec3(brightness,brightness*.963,brightness*.918),paving);
    color+=paving*vec3(.132,.071,.032)*(1.-center)*pool;
    float lanternWall=smoothstep(-107.4,-104.5,W.z)*(1.-smoothstep(-95.,-91.,W.z));
    color*=mix(vec3(1.),vec3(.81,.87,.96),lanternWall*.59);
    float alcove=roomZ*(1.-smoothstep(6.7,10.,abs(W.x+60.)))*(1.-smoothstep(5.,9.,abs(W.y+1000.9)));
    float highlight=exp(-.099*dot(W.xy-vec2(-60.,-999.1),W.xy-vec2(-60.,-999.1)));
    color=mix(color,color*vec3(.711,.751,.812)+vec3(.123,.098,.064)*highlight,alcove);
    glow*=mix(1.,.51,paving);
 }
 if(under<.03&&kind!=8){
    float farRoof=smoothstep(830.,2590.,dist)*(1.-smoothstep(9.,42.,W.z));
    float lightwell=octave(W.xy*.00188);
    vec3 fill=mix(vec3(.146,.246,.336),vec3(.665,.711,.746),lightwell);
    color=mix(color,fill,farRoof*(.52-.36*night));
    // Preserve a soft colour gradient under the eaves and warmer reflected floor light.
    vec3 grain=vec3(.042,.027,.014)*(octave(p*vec2(.658,.596))-.44)*medium;
    if(kind==1||kind==2||kind==4)color+=grain;
    if(dist<45.&&kind==1){
        float gloss=pow(max(0.,dot(reflect(-v,n),normalize(vec3(.231,-.713,.416)))),15.);
        color+=.087*vec3(1.,.834,.587)*gloss;
        color=mix(color,color*vec3(.905,.859,.816),shelter*.76);
    }
 }
 // Per-inn warm bounce from the linked lanterns and side windows.
 if(under>.01 && W.z< -86. && W.z> -115.){
    vec3 bounced=texture(districtGlow,(W+vec3(284.,1274.,115.))/vec3(448.,448.,28.)).rgb;
    float level=night*(1.-roomZ*home*.84)*(.55+.35*octave(W.xy*.08))*(1.-.52*alley);
    vec3 inc=1.-exp(-bounced*vec3(1.13,1.27,1.33));
    float path=1.-smoothstep(-108.12,-106.5,W.z);
    float up=smoothstep(.35,.91,n.z);
    float curb=clamp(path*up,0.,1.);
    float edgeLight=1.-.71*up*(1.-path);
#ifdef ART_STUDY
    if(!materialOnly && !c11Control){
        float receive=.48+.96*lamp11.x-.33*lamp11.y;
        inc*=max(.29,receive)*(1.-.30*oc11.y);
    }
#endif
    color+=inc*vec3(.69,.61,.45)*level*(.65+.35*base)*edgeLight;
    color+=inc*vec3(.25,.21,.08)*level*curb;
    glow+=inc.r*level*(.32+.25*curb);
    if(kind==11){
       float q=noise(W.xz*1.35+W.y*.52);
       vec3 silk=mix(vec3(1.35,.124,.022),vec3(1.32,.652,.119),smoothstep(.37,.81,q));
       color=mix(color,silk+vec3(.08,.14,.032)*abs(dot(v,n)),.83);
       glow=1.21;
    }else if(kind==12){
       vec2 section=vec2(dot(W.xy,vec2(.94,1.06))*.217,floor((W.z+111.)/3.46));
       float bay=noise(vec2(section.x,section.y*11.41));
       float red=octave(W.xy*.034+section.y*.83);
       vec3 warmth=mix(vec3(1.21,.214,.027),vec3(1.12,.842,.267),smoothstep(.31,.673,red));
       vec3 paper=warmth*(.663+.423*bay);
       color=mix(color,paper,.64);
       glow=max(glow,.76+.34*bay);
    }
 }
 // Silhouette the northern conduits against the cool steel and allow warm backscatter near the roofs.
 if(under>.01 && W.y> -864. && W.y< -841. && W.z< -15. && W.z> -105.){
    float roll=clamp(.47-.41*n.x+.34*n.z,0.,1.);
    float shaft=.44+.56*octave(vec2(W.x*.028,W.z*.009));
    float bounce=exp(-abs(W.z+97.)*.075)*(.28+.72*octave(W.xy*.052));
    color+=night*vec3(.388,.158,.046)*bounce;
    color+=night*vec3(.098,.142,.186)*pow(roll,3.)*shaft;
 }
 if(under>.1&&M.y<.24&&W.z< -108.&&n.z>.68)color*=1.-.23*night*alley;
 // Enclosed ceremonial rooms in NorthKeep, EC01-27. The vertical envelope is shared by the exterior.
 vec2 site=W.xy-vec2(-686.,500.);
 vec3 keep=vec3(dot(site,vec2(.977966,.208765)),dot(site,vec2(-.208765,.977966)),W.z-16.);
 if(abs(keep.x)<17.64 && abs(keep.y)<21.46 && keep.z>14.94 && keep.z<24.90){
    float pane=smoothstep(12.05,12.37,keep.x);
    float parquet=smoothstep(.74,.97,n.z);
    float screen=1.-smoothstep(.2,.62,abs(n.z));
    float patina=octave((keep.xy+keep.z)*13.41);
    float sunstripe=smoothstep(.246,.428,abs(sin((keep.y+.16*(keep.x-15.))*.6766)));
    float band=mix(.26,.64,sunstripe)*smoothstep(12.1,17.6,keep.x);
    vec3 bounced=vec3(.417,.347,.248)+vec3(.105,.117,.086)*patina;
    bounced+=pane*(vec3(.142,.231,.318)+parquet*band*vec3(.367,.465,.516));
    float pool=exp(-.10*pow(abs(abs(keep.x)-5.),2.)-.156*pow(abs(abs(keep.y)-6.5),2.));
    float sheen=pow(max(0.,dot(n,normalize(vec3(.0,.0,1.0)+v))),7.);
    vec3 wood=base*(bounced+emit*.82)+vec3(.015,.01,.009)+parquet*vec3(.204,.134,.061)*pool;
    wood+=vec3(.104,.069,.038)*sheen*parquet;
    wood+=vec3(.029,.026,.008)*smoothstep(.47,.67,patina)*screen;
    if(parquet>.91 && pane>.92)wood=wood*vec3(.69,.78,.9)+vec3(.135,.137,.158)*band;
    if(base.r>base.b*1.6&&base.g>base.b*1.42)wood+=base*(.153+.15*pane)*screen;
    float radius=smoothstep(-21.46,-20.71,keep.y)*(1.-smoothstep(20.64,21.46,keep.y));
    if(M.y<.34)color=mix(color,wood,.96*radius);
    else if(M.y>.85){color=mix(color,vec3(1.,.93,.607),.80);glow=1.48;}
 }
 if(under>.1&&W.z< -97.8&&W.z> -105.5&&W.x< -68.1&&W.x> -76.1&&W.y< -1014.7&&W.y> -1021.6&&C.g>C.r+.19){
  float spec=pow(max(0.,dot(n,normalize(vec3(.59,-.76,.66)+v))),13.);
  color=color*(.62+.51*max(n.z,0.))+.18*vec3(.89,.82,.59)*pow(1.-abs(dot(n,v)),2.)+.5*vec3(.85,.89,.53)*spec;
 }
 if(kind==10){color=C*(.94+.08*noise(W.xy+W.z));glow=.85;}
 // Room datum is transformed by the two quarter-turns used in the manor.
 // Dense canopy shades the narrow ground outside the west wall (YG41–44).
 vec3 yard=vec3(W.y-855.,-1120.-W.x,W.z-10.);
 if(yard.x< -49.05 && yard.x> -65. && yard.y>7. && yard.y<65. && yard.z<16.){
    float cover=smoothstep(49.06,50.43,-yard.x)*(1.-smoothstep(56.,65.,-yard.x))
      *smoothstep(7.,15.,yard.y)*(1.-smoothstep(56.,65.,yard.y))*(1.-smoothstep(8.,16.,yard.z));
    float pool=smoothstep(.22,.91,sin(yard.x+yard.y*.79-yard.z*.58)+.31*cos(3.18*yard.x-yard.y))*octave(yard.xy*.46);
    vec3 cyan=vec3(.143,.376,.322);
    vec3 tint=color*vec3(.31,.544,.451)+cyan*.057+vec3(.084,.173,.138)*pool;
    color=mix(color,mix(tint,cyan,.53*smoothstep(3.,29.,length(W-eye))),cover);
 }
 // G0241–46. Dark coffer ribs, celadon-grey boards, matte green plaster,
 // and a honey floor with broad pools of softly reflected daylight.
 if(yard.x>20. && yard.x<43.24 && abs(yard.y+34.)<7.24 && yard.z<4.062){
    vec2 hPos=vec2(-yard.y-34.,yard.x-20.);
    float endDist=min(hPos.y,23.2-hPos.y);
    float sideDist=7.20-abs(hPos.x);
    float roomDepth=min(endDist,sideDist);
    float dayFactor=1.-.75*night;
    if(yard.z>3.91){
        if(M.y>.76){
            color=mix(color,vec3(.854,.941,.916),.88);
            glow=.57;
        }else{
            float board=smoothstep(4.012,4.022,yard.z);
            vec3 softCool=mix(vec3(.139,.152,.134),vec3(.255,.287,.253),board);
            color=mix(color,softCool*dayFactor,.60);
        }
    }else if(yard.z<.411 && n.z>.89 && yard.z>.383 && kind==1){
        float shadeIn=smoothstep(.04,3.8,roomDepth);
        float poolA=octave(hPos*vec2(.45,.295)+vec2(4.39,.133));
        float poolB=octave(hPos*vec2(.19,.27)+vec2(.33,3.14));
        float sunPatch=smoothstep(.265,.742,.40*poolA+.60*poolB);
        float golden=shadeIn*(.24+.76*sunPatch);
        float polished=(.45+.55*poolA)*golden;
        float fiber=clamp(dot(color,vec3(.37,.51,.12)),.11,.88);
        vec3 timber=mix(vec3(.224,.211,.157),vec3(.602,.468,.23),golden)
                    +vec3(.19,.17,.103)*polished;
        timber*=.77+.40*fiber+.054*poolA;
        color=mix(color,timber*dayFactor,.824);
    }else if(yard.z<1.285 && yard.z>.421 && kind==1){
        color=color*vec3(.642,.704,.484)+vec3(.021,.038,.009)*dayFactor;
    }else if(kind==0 && C.g>C.r+.067 && C.r>.40 && C.b<C.g*.725){
        float up=smoothstep(1.25,3.48,yard.z);
        float cloud=octave(vec2(hPos.x+hPos.y,yard.z)*.76);
        vec3 wash=mix(vec3(.263,.419,.146),vec3(.573,.764,.361),.18+.53*up+.18*cloud);
        color=mix(color,wash*dayFactor,.48);
    }else if(kind==1){
        color*=vec3(.851,.904,.748);
    }
 }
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
 const vec3 ygAxis=vec3(-1.,-1.,1.);
 const vec3 ygOrigin=vec3(-1153.,819.,10.);
 vec3 ygP=(W-ygOrigin)*ygAxis;
 if(abs(ygP.x)<5.605&&ygP.y>=-.005&&ygP.y<5.255&&ygP.z>.057&&ygP.z<3.044){
    color=ygInterior(ygP,(eye-ygOrigin)*ygAxis,n*ygAxis,v*ygAxis,base,kind,night,glow);
 }
 // Takamagahara. H14–19 golden corridor, H20–32 wine walls and inlaid floor,
 // H33 backlit bar. The lamp, booth and floor pitches agree with mh_hall.py.
 if(kind>=20 && kind<=24){
    vec3 hiP=vec3(-85.-W.x,-360.-W.y,W.z), hiN=n*vec3(-1.,-1.,1.);
    vec3 hiV=v*vec3(-1.,-1.,1.), hiR=reflect(-hiV,hiN);
    float hiU=abs(hiP.x);
    float hiGold=1.-smoothstep(9.88,10.36,hiP.y);
    float hiNeck=1.-smoothstep(1.71,2.1,hiU);
    float hiCorr=hiGold*hiNeck;
    float hiSteps=(1.-smoothstep(10.,12.45,hiP.y))*hiNeck;
    float hiBar= smoothstep(9.4,13.3,hiP.x)*(1.-smoothstep(2.0,3.54,abs(hiP.y-23.2)));
    float hiCove=1.-smoothstep(.24,1.58,min(14.-hiU,min(hiP.y-10.,35.-hiP.y)));
    float hiHigh=smoothstep(2.48,4.62,hiP.z);
    float hiFres=pow(clamp(1.-dot(hiV,hiN),0.,1.),3.);
    vec2 hiPitch=vec2(4.,25./6.);
    vec2 hiPanel=fract((hiP.xy-vec2(0.,10.))/hiPitch+vec2(.5,0.))-.5;
    vec3 hiLamp=vec3(-hiPanel*hiPitch,4.47-hiP.z);
    float hiKey=max(0.,dot(hiN,normalize(hiLamp)));
    float hiSoft=exp(-dot(hiPanel,hiPanel)*5.8);
    float hiVal=.727+.085*hiN.z+.077*hiKey*hiSoft+.058*smoothstep(.22,.27,hiKey)*hiSoft;
    float hiBase=smoothstep(.03,1.13,hiP.z);
    vec3 hiAmb=(vec3(.029,.034,.114)*(.92-.44*hiHigh)+vec3(.12,.08,.033)*hiBase);
    vec3 hiRoom=C*(hiAmb+hiVal+.11*emit);
    hiRoom*=1.-.26*hiCove*hiHigh;
    hiRoom+=vec3(.129,.067,.028)*hiBar*(.42+.58*hiN.z);
    // Warm shafts at the backlit glass, drawn from the actual light wells.
    hiRoom+=vec3(.31,.22,.079)*hiBar*smoothstep(13.13,13.86,hiP.x)*(1.-smoothstep(.54,.9,abs(hiP.z-1.95)));
    hiRoom+=vec3(.064,.037,.026)*hiSoft*(1.-hiHigh);
    hiRoom+=vec3(.057,.025,.02)*hiSteps*(1.-hiGold);
    hiRoom=mix(hiRoom,C*vec3(1.07,1.,.817)*(.95+.092*hiN.z)+vec3(.131,.071,.003)*(.74+.26*octave(hiP.xy)),hiCorr);
    if(hiCorr>.02 && hiP.z>.7){
       float hiFloorLamp=exp(-1.3*abs(hiP.z-1.2));
       hiRoom+=hiCorr*hiFloorLamp*vec3(.096,.126,.01)*(1.-.7*hiN.z);
    }
    glow=0.;
    if(kind==21){
       // Worn stone glaze with fractured variegation and soft lamp streaks.
       vec2 hiUV=hiP.xy+hiP.z*vec2(.22,.82);
       float hiVeins=octave(hiUV*3.2+octave(hiUV*6.)*1.72);
       float hiCloud=octave(hiUV*2.7+hiVeins*1.2);
       float hiWobble=.27*hiVeins+.73*hiCloud-.5;
       hiRoom*=1.+hiWobble*mix(.71,.21,step(.32,hiP.z))*medium;
       float hiMarble=(1.-smoothstep(.006,.072,abs(hiCloud-.47)))*fine;
       hiRoom+=hiMarble*mix(vec3(.029,.017,.024),vec3(.055,.016,.005),step(.35,hiP.z));
       vec2 hiRefl=hiP.xy+hiR.xy*(4.5-hiP.z)/max(.18,hiR.z);
       vec2 hiDist=fract((hiRefl-vec2(0.,10.))/hiPitch+vec2(.5,0.))-.5;
       float hiBuff=exp(-18.*dot(hiDist,hiDist))*(.62+hiWobble);
       float hiGround=1.-smoothstep(.11,.23,hiP.z);
       float hiTraces=(.83+hiWobble)*smoothstep(.55,1.,hiN.z);
       hiRoom+=hiTraces*(hiGround*vec3(.101,.064,.08)+hiBuff*vec3(.15,.093,.083))*(.26+hiGround*.68+.27*hiFres);
       hiRoom+=vec3(.218,.11,.057)*hiBuff*(.36+.84*hiSoft)*hiTraces*hiGround;
       float hiBaseStrip=1.-smoothstep(.02,.51,abs(hiU-2.10));
       float hiEdgeGlow=hiBaseStrip*(1.-smoothstep(.0,.4,hiP.z));
       hiRoom+=hiTraces*hiEdgeGlow*vec3(.02,.085,.23)*(1.-smoothstep(17.2,17.69,hiP.y)+smoothstep(20.09,20.47,hiP.y));
       hiRoom+=hiTraces*vec3(.168,.102,.016)*hiSteps*(.26+.54*hiGold+.33*hiWobble);
       hiRoom+=hiTraces*vec3(.13,.21,.03)*hiCorr*exp(-hiU*2.2);
    }else if(kind==22){
       // Brass picks up a sharp horizontal band and a broad violet underside.
       float hiSpec=.5+.5*dot(hiR,normalize(vec3(.61,-.32,.93)));
       float hiSweep=hiSpec*7.9+dot(hiP,vec3(.13,.06,.47));
       float hiFlash=smoothstep(.57,.987,sin(hiSweep));
       float hiEdge=smoothstep(.945,.999,sin(hiSweep*1.42+.3));
       float hiSun=.5+.5*hiN.z;
       vec3 hiMetal=C*(.52+.56*hiSun+.28*hiFlash+.28*hiFres);
       hiMetal+=vec3(.30,.298,.118)*hiFlash+vec3(.17,.18,.135)*hiEdge;
       hiRoom=mix(hiRoom,hiMetal,.84);
    }else if(kind==23){
       hiRoom=C*(1.015+.05*hiN.z);
       glow=clamp(M.y*.92,0.,1.);
       if(C.b>C.r+.2)glow*=.87;
       if(M.y<.59)glow*=.77;
    }else if(kind==24){
       float hiSatin=.51+.49*hiN.z;
       hiRoom=C*(.72+.35*hiSatin+.047*emit+.056*hiSoft)+vec3(.014,.019,.053);
       hiRoom+=hiFres*vec3(.089,.078,.115);
       hiRoom*=.91+.09*smoothstep(.45,1.0,hiP.z);
       hiRoom+=.021*(noise(hiP.xy*79.+hiP.z*62.)-.49)*fine;
    }
    // H14, H18, H20. Amber stone instead of a self-lit gold floor.
    if(kind==21){
       if(hiP.z<.24){
           hiRoom*=vec3(.80,.685,.61)*(.86+.26*hiSoft);

       }else if(hiGold<.01)hiRoom*=.87+.081*hiSoft;
       if(hiP.z>.68 && hiP.z<.78)hiRoom*=mix(vec3(1),vec3(.645,.401,.316),hiCorr);
    }
    if(kind==20 && hiCorr>.1){
        hiRoom*=vec3(.86,.819,.776);
        float glint=exp(-19.*pow(abs(sin(hiP.y*2.7-hiP.z*1.1+hiR.x*.85)),2.));
        float photo=smoothstep(1.61,1.71,hiU)*(1.-smoothstep(1.81,1.82,hiU))*smoothstep(1.23,1.34,hiP.z);
        hiRoom=mix(hiRoom,vec3(.85,.642,.304),.26*photo);
        hiRoom+=vec3(.198,.229,.129)*glint*photo;
    }
    float hiAxis=abs(hiP.y-10.)<.6 ? (abs(hiP.x)-2.)/2.4 : hiP.x/(28./12.);
    vec2 hiSconces=vec2((fract(hiAxis+.5)-.5)*2.4,hiP.z-(hiP.y<10.7&&hiU<2.1?2.95:3.22));
    if(hiU>13.45)hiSconces.x=mod(hiP.y-8.75,2.5)-1.25;
    float hiWarm=exp(-dot(hiSconces,hiSconces)*5.)*hiCove*(1.-hiCorr);
    if(hiP.x>12.2 && hiP.y>19.9 && hiP.y<26.3)hiWarm=0.;
    float hiTop=hiSoft*smoothstep(3.75,4.43,hiP.z);
    if(kind!=23){
        hiRoom*=1.-.16*hiHigh-.09*hiCove;
        hiRoom+=vec3(.48,.255,.093)*(hiWarm+.43*hiTop);
        glow+=hiWarm*.37+.21*hiTop;
    }else if(C.r>C.b)glow+=.45;
    if(hiP.y>=10. && (kind==22 || kind==24))hiRoom*=.844+.115*hiSoft;
    if(hiP.z<.076 && hiP.y>20.2 && hiP.y<26.2 && hiP.x>10.2){
       float seat=length(vec2(hiP.x-11.248,mod(hiP.y-23.2,1.134)-.567));
       hiRoom*=1.-.54*exp(-seat*seat*17.)-.19*exp(-seat*seat*6.);
    }
    if(hiP.z<.078 && hiP.y>=12.4)hiRoom*=.78+.22*smoothstep(0.,1.4,hiU<2.?2.-hiU:abs(hiP.x-9.));
    color=hiRoom*(1.-.035*night);
 }

 if(kind==25||kind==26){
    vec3 reflected=reflect(-v,n);
    float gleam=pow(abs(dot(normalize(vec3(.4,.1,.91)),reflected)),8.);
    float edge=pow(1.-clamp(dot(n,v),0.,1.),3.);
    float swirl=smoothstep(.71,.985,sin(dot(reflected,vec3(3.9,1.3,9.3))+W.z*.46));
    color=mix(color,C*(.53+.44*max(n.z,0.)+.31*lit)+vec3(1.,.865,.38)*(.47*gleam+.26*swirl+.19*edge),.82);
    if(kind==25){color=mix(color,vec3(1.,.26,.94),night);glow=max(glow,.97*night);}
 }
 if(kind==28){color=C.b>C.r?vec3(.40,.74,1.):vec3(1.,.959,.56);glow=1.36+1.52*night;}
 if(kind==27){color=min(C*1.12,vec3(1));glow=.62+.52*night;}
 // Warm spill from the recessed headlight and the projecting magenta marquee.
 if(W.x>-102. && W.x< -68. && W.y>=-360.1 && W.y< -346.5 && W.z<11.){
    vec3 p=vec3(W.x+85.,W.y+360.,W.z);
    float spill=exp(-dot(p.xy-vec2(0.,6.),p.xy-vec2(0.,6.))*.067);
    float upper=exp(-.105*dot(p-vec3(0.,3.55,6.65),p-vec3(0.,3.55,6.65)));
    float wet=octave(p.xy*vec2(.52,1.8))*.72+octave(p.xy*1.72)*.28;
    float ground=1.-smoothstep(.15,.55,p.z);
    float gleam=exp(-abs(p.x+.44*(p.y-6.))*.52)*smoothstep(.32,.68,wet);
    float fade=(1.-smoothstep(8.7,11.,W.z))*(1.-smoothstep(9.,13.45,p.y))*(1.-smoothstep(14.9,16.9,abs(p.x)))*smoothstep(-.094,.06,p.y);
    if(kind<25)color*=1.-fade*night*(.48+.38*ground);
    color+=vec3(.72,.511,.085)*exp(-1.1*dot(p-vec3(0.,2.214,5.07),p-vec3(0.,2.214,5.07)))*(.17+.75*night);
    color+=night*(vec3(.104,.023,.096)*spill*(.27+wet)+vec3(.214,.046,.168)*upper+ground*gleam*vec3(.26,.061,.247));
    if(kind!=27 && kind!=25 && kind!=26)color+=C*.108*exp(-.037*dot(p-vec3(0.,3.,3.),p-vec3(0.,3.,3.)));
 }
 if(abs(W.x-690.)>5.402 && abs(W.x-690.)<5.68 && W.y>36.31 && W.y<47.01 && W.z>3.64 && W.z<6.56 && C.b>.87 && C.g>.9){
     color=mix(vec3(.81,.825,.91),vec3(.994,.961,1.),smoothstep(3.75,6.51,W.z));glow=.22;
 }
 if(W.x> -53. && W.x< -10. && abs(W.y+1001.4)<2. && W.z> -96.1 && W.z< -93.3){
    color*=mix(.67,1.,smoothstep(-96.,-94.3,W.z)); 
 }
 // Local colour harmony around the hospital and the bridge approach.
 if(W.x>449.87 && W.x<470.12 && W.y> -301.7 && W.y< -290.2 && W.z>.127 && W.z<3.96){
    float paint=smoothstep(.57,.84,min(C.r,C.g))*(1.-smoothstep(.2,.48,abs(n.z)));
    color=mix(color,color*vec3(.935,1.,.876),paint);
    if(W.y< -298.17 && W.y> -298.65 && C.r>C.g*1.12)color*=.93+.065*sin(W.x*43.);
 }
 if(W.x> -23. && W.x<183. && abs(W.y+345.)<6. && W.z<.27){
    float curb=smoothstep(-23.,0.,W.x)*(1.-smoothstep(132.,183.,W.x));
    color*=mix(vec3(1),vec3(.89,.894,.948),curb);
 }
 if(abs(W.x-460.)<10.35 && abs(W.y+318.64)<.42 && W.z>.2 && W.z<16.6 && n.y<-.8){
    color*=vec3(.69,.694,.73);
 }
 // Daylight on the hospital's green steel sash. The reflected gradient
 // changes continuously across bays with one low-frequency patch of sky.
 if(kind==32){
    vec3 r=reflect(-v,n);
    float band0=smoothstep(-.4,.28,r.z);
    float sky0=octave(r.xy*4.15+W.xy*.035);
    float highlight=smoothstep(.72,.93,abs(dot(normalize(vec3(.39,-.27,.819)),r)));
    color=mix(color,vec3(.42,.645,.751)*(.47+.46*band0+.21*sky0),.43);
    color+=vec3(.162,.168,.17)*highlight+.055*smoothstep(.4,.645,sky0);
    if(W.z<3.)color+=vec3(.052,.09,.094)*smoothstep(.2,.8,sin(W.y*2.7+W.z*1.6));
 }
 if(kind==33){
    vec2 pondUV=W.xy-vec2(-883.43,74.435);
    vec3 r=reflect(-v,n);
    float ripple=octave(pondUV*vec2(.9,3.8)+.06*time);
    float shade=octave(r.xy*4.+pondUV*.71+ripple*.22);
    color=mix(color, mix(vec3(.118,.281,.214),vec3(.492,.697,.768),smoothstep(.33,.68,shade)),.65);
    color*=.72+.35*smoothstep(.04,.44,1.-dot(pondUV/vec2(4.5,2.4),pondUV/vec2(4.5,2.4)));
 }
 if(W.x>449.98 && W.x<470. && W.y> -318.4 && W.y< -271.55 && W.z>.09 && W.z<3.51){
    vec3 h=W-vec3(460.,-295.,.12);
    // HP2 G0662. The recessed luminous cove has dark grid strips on both sides.
    float ax0=abs(h.x-4.1);
    float column=(1.-smoothstep(1.90,2.04,ax0))*smoothstep(-23.46,-23.24,h.y)*(1.-smoothstep(-.4,.99,h.y));
    float pool=.5+.5*cos(h.y*3.14159);
    float panel0=smoothstep(3.101,3.157,h.z)*(1.-smoothstep(.692,.749,ax0));
    float cove=smoothstep(3.14,3.18,h.z);
    color*=mix(vec3(1),vec3(.765,.844,.853)*(.85+.095*pool)*(1.-.295*cove),column);
    color=mix(color,mix(vec3(.466,.676,.552),vec3(.921,1.,.945),1.-smoothstep(.238,.276,abs(fract(h.y*.5+.5)-.5)*2.)),column*panel0*.92);
    glow+=panel0*column*(.08+pool*.23);
    color+=column*smoothstep(.86,1.06,ax0)*vec3(.109,.095,.044)*exp(-abs(h.z-.55))*(.48+.52*pool);
    // Warm bounce off the wainscot, cool rectangular daylight spill from
    // the east window in the single room and pools of light over both tables.
    float room=smoothstep(5.96,6.19,h.x)*smoothstep(-9.,-8.86,h.y)*(1.-smoothstep(-3.13,-2.99,h.y));
    float rays=sin((h.y-h.x*.56-h.z*.16)*4.27);
    float sill=smoothstep(-.26,.32,rays)*smoothstep(6.31,9.34,h.x)*smoothstep(.06,.68,1.-abs(h.z-.76)/1.44);
    color=color*(1.-room*.139)+room*(.046+.23*sill)*vec3(.926,.941,1.);
    float floorLight=smoothstep(-6.,-5.8,h.x)*(1.-smoothstep(2.03,2.21,h.x));
    float unit=floorLight*smoothstep(-23.3,-23.,h.y)*(1.-smoothstep(-15.2,-14.99,h.y));
    float bayLit=exp(-.19*(h.y+18.74)*(h.y+18.74)-.214*(h.x+1.79)*(h.x+1.79));
    color*=1.-unit*(.379-.46*bayLit);
    float op=floorLight*smoothstep(-15.,-14.9,h.y)*(1.-smoothstep(-8.37,-8.25,h.y));
    vec2 delta=vec2(h.x+1.61,abs(h.y+11.65)-1.387);
    float spots=exp(-dot(delta,delta)*.892);
    color*=1.-op*.205; color+=vec3(.159,.212,.211)*spots*op;
 }
 if(W.x> -918. && W.x< -853. && W.y>67. && W.y<130. && W.z>1.91 && W.z<10.){
    vec3 stp=vec3(-885.-W.x,100.-W.y,W.z-2.);
    float store=(1.-smoothstep(2.31,2.55,abs(stp.x-26.)))*smoothstep(-14.1,-13.1,stp.y)*(1.-smoothstep(-4.81,-4.58,stp.y))*(1.-smoothstep(3.,3.46,stp.z));
    color*=1.-store*mix(.24,.57,smoothstep(-14.,-10.2,stp.y));
    float dojo=smoothstep(-16.9,-16.46,stp.x)*(1.-smoothstep(-1.6,-1.28,stp.x))*smoothstep(-9.13,-8.44,stp.y)*(1.-smoothstep(7.,7.53,stp.y));
    float fill=exp(-.11*abs(stp.x+16.9)-.082*abs(stp.y-2.24));
    color=color*(1.-dojo*.24)+vec3(.222,.189,.128)*dojo*fill;
    // Inset backlights and a highlight on each vending case.
    vec3 vend=vec3(min(abs(stp.x+11.647),abs(stp.x+10.212)),abs(stp.y-9.663),abs(stp.z-1.963));
    float led=(1.-smoothstep(.462,.51,vend.x))*(1.-smoothstep(.06,.116,vend.y))*(1.-smoothstep(.636,.69,vend.z));
#ifdef ART_STUDY
    led*=.61;
#endif
    color+=vec3(.166,.225,.261)*led;
    glow+=led*.164;
    if(stp.y>-2.175 && stp.y< -1.82 && stp.x>17.14 && stp.x<22.35 && stp.z>1.16 && stp.z<3.82 && C.b>C.r*1.1){
       float dayglass=smoothstep(.71,3.98,stp.z);
       color+=vec3(.113,.165,.187)*(.83+dayglass);
    }
    // Subtle cool window return on the tiled washroom floor.
    float bath=smoothstep(16.95,17.29,stp.x)*(1.-smoothstep(22.28,22.58,stp.x))*smoothstep(-2.04,-1.82,stp.y)*(1.-smoothstep(7.23,7.53,stp.y));
    color+=vec3(.11,.164,.195)*bath*exp(-.285*(stp.y+2.03))*smoothstep(.15,.81,n.z);
    if(stp.x>22.34 && stp.x<22.42 && abs(stp.y-6.029)<.352 && abs(stp.z-2.265)<.393 && abs(n.x)>.92){
        vec3 r=reflect(-v,n);
        vec2 q=stp.yz+r.yz*3.47;
        vec3 reflected=mix(vec3(.654,.381,.489),vec3(.43,.48,.41),smoothstep(2.5,2.59,q.y));
        reflected+=vec3(.136,.194,.211)*smoothstep(.14,.19,abs(sin(q.x*2.32)));
        color=mix(color,reflected,.45)+vec3(.131,.149,.206)*smoothstep(.57,.98,sin(q.x+q.y*2.));
    }
 }

 // Indirect sky falls off from the sunlit flagstones towards the covered doma.
 if(abs(W.x+885.)<5.3 && W.y>102.5 && W.y<111.1 && W.z>1.91 && W.z<6.41){
    float vault=(1.-smoothstep(4.37,5.3,abs(W.x+885.)))*smoothstep(102.5,103.3,W.y)*(1.-smoothstep(104.15,110.95,W.y));
    color*=mix(vec3(1),vec3(.49,.51,.574),vault*(1.-smoothstep(5.5,6.4,W.z)));
 }
 // Soft reflected amber inside the dining-room exit screen. Expose the
 // bright paper and dark cedar together, holding contrast as the grid sweeps by.
 if(W.x>-224.96 && W.x< -220. && W.y> -294.92 && W.y< -285.1 && W.z>.31 && W.z<3.52){
    float wall=smoothstep(.78,.93,abs(n.x))*smoothstep(-294.92,-293.84,W.y)*(1.-smoothstep(-286.79,-285.14,W.y));
    color=mix(color,vec3(.503,.38,.284),.296*wall);
    glow*=1.-wall*.35;
 }
 // Frosted meeting house paper. Let the mullions keep some reflected light.
 if(abs(W.x+30.)<7. && W.y< -643.1 && W.y> -647.1 && W.z<4.2 && W.z>.49 && abs(n.y)>.6){
     float frost=smoothstep(.24,.71,night)*(1.-smoothstep(5.2,6.99,abs(W.x+30.)));
     color=mix(color,color*.62+vec3(.063,.036,.023),frost);
     glow*=1.-frost*.52;
 }
 // G0494/96: gilt screens, bronze in the reflected pool of two stationary lanterns.
 vec3 hallP=W+vec3(30.,650.,0.);
 if(abs(hallP.x)<7.6 && hallP.y>-10.4 && hallP.y<6.4 && W.z>.43 && W.z<5.13){
    vec3 h=hallP;
    float ax=abs(h.x);
    float room=smoothstep(-10.4,-10.07,h.y)*(1.-smoothstep(4.15,4.35,h.y))*(1.-smoothstep(6.52,6.82,ax))*(1.-smoothstep(4.92,5.13,h.z));
    float warmth=mix(.7,1.,smoothstep(.41,.89,dusk))*room;
    float spread=exp(-.039*dot(h.xy+vec2(0,3.8),h.xy+vec2(0,3.8)));
    float left=abs(ax-2.211);
    float candle=min(abs(ax-3.789),abs(ax-5.419));
    vec2 wick=vec2(candle,h.z-2.586);
    vec2 stand=vec2(left,h.z-2.15);
    float shine=exp(-1.1*dot(stand,stand))+.52*exp(-2.2*dot(wick,wick));
    float wall=smoothstep(9.54,9.78,-h.y)*smoothstep(.85,.96,abs(n.y));
    float grain=octave(h.xy*vec2(7.5,.39)+h.z*.616);
    float cloud=octave(vec2(h.x,h.z)*2.1);
    color+=warmth*vec3(.039,.032,.011)*(.67+.6*spread);
    if(wall>.01){
       vec3 aged=vec3(.46,.305,.149)*(.64+.55*cloud+.23*grain);
       aged+=vec3(.31,.18,.057)*shine;
       color=mix(color,aged,wall*.78)*(1.-.19*wall*(1.-shine));
    }
    // Warm grey metal: broad key, narrow reflected gold band and cool sky from the side.
    if(kind==34 || kind==35){
        vec3 l=normalize(vec3(-.57,.79,.51));
        float Nl=dot(l,n);
        float broad=smoothstep(-.32,.82,Nl);
        float band=smoothstep(.35,.58,Nl);
        float shaft=max(0.,dot(n,normalize(vec3(2.211*sign(h.x),-7.5,2.38)-h)));
        float fres=pow(max(0.,1.-abs(dot(v,n))),3.);
        vec3 r=reflect(-v,n);
        float spec=pow(max(0.,dot(r,l)),15.);
        float patina=octave(vec2(dot(h.xy,vec2(1.,.57)),h.z)*5.5)-.5;
        float skin=kind==34?1.:0.;
        vec3 metal=mix(vec3(.085,.084,.093),vec3(.196,.204,.188),skin);
        metal+=vec3(.117,.125,.11)*broad+vec3(.036,.035,.028)*band;
        metal+=vec3(.094,.069,.043)*shaft+vec3(.067,.064,.043)*patina;
        metal+=vec3(.073,.092,.111)*fres+vec3(.169,.173,.147)*spec;
        metal+=vec3(.134,.084,.04)*shine*shaft;
        metal+=vec3(.086,.042,.013)*exp(-dot(stand,stand)*1.25);
        metal*=.82+.17*smoothstep(-.68,.74,n.z)+.094*broad;
        color=mix(metal,color,.103);glow=0.;
    }
    if(kind==36){
        float spec=pow(max(0.,dot(n,normalize(v+vec3(.48,.28,.84)))),22.);
        color=color*vec3(1.,1.02,1.15)+vec3(.135,.119,.105)*spec;
    }
    if(h.z<.607 && n.z>.88 && kind==1){
        // Each light streak is the projection of a visible stand onto the waxed boards.
        vec3 r=reflect(-v,n);
        vec2 stp=h.xy+r.xy*(2.15-h.z)/max(.048,r.z);
        vec2 streak=stp-vec2(sign(stp.x)*2.211,-7.93);
        float reflected=exp(-dot(streak*vec2(2.96,.68),streak*vec2(2.96,.68)));
        vec2 seats=vec2(min(abs(h.x+1.482),abs(h.x-1.379)),h.y+3.46);
        float contact=min(length(max(abs(seats)-vec2(.421,.396),vec2(0.))),length(max(vec2(ax,min(abs(h.y+4.859),abs(h.y+2.523)))-vec2(.425,.396),vec2(0.))));
        float occlusion=.42*exp(-16.*contact);
        float fres=.06+.94*pow(1.-clamp(dot(n,v),0.,1.),3.);
        float pools=.22+.78*spread;
        float shineFloor=reflected*(.58+.52*grain)*fres;
        vec3 floorC=mix(color,color*vec3(.851,.92,.905)+vec3(.036,.039,.037),room);
        floorC+=vec3(.094,.083,.061)*pools*room; floorC*=1.-.12*(1.-spread)*room;
        floorC+=vec3(.78,.535,.264)*shineFloor;
        floorC+=vec3(.146,.119,.07)*fres*(.58+grain*.69)*smoothstep(3.1,6.9,abs(stp.x))*room;
        color=floorC*(1.-occlusion);
    }
    if(h.z>.74 && h.z<4.71 && abs(h.y+7.20)<.34 && abs(ax-2.754)<.32 && C.r>C.g*1.6){
        float lacquer=pow(max(0.,dot(n,normalize(vec3(-.441,.774,.0)+v))),28.);
        color=color*vec3(.91,.855,.754)+vec3(.144,.098,.075)*lacquer;
    }
    if(h.y<-7.68 && h.y>-9.01 && M.y>.43 && (length(stand)<.26 || length(wick)<.126)){
        color=mix(color,vec3(1.,.854,.442),.84);glow=1.25;
    }
    if(h.z>.566 && h.z<.663 && h.y>4.18 && ax<1.6){
        color+=vec3(.091,.059,.022)*(1.-smoothstep(4.18,6.32,h.y))*(1.-smoothstep(1.11,1.6,ax));
    }
 }


 // Steel flower holders reflect interrupted hedge and sky bands, G0563.
 if(abs(W.x+1180.)<12. && abs(W.y+1119.30)<.24 && kind==7 && W.z>12.30 && W.z<12.75){
    vec3 r=reflect(-v,n);
    float side=dot(r,vec3(.825,.561,0.));
    float spec=smoothstep(.86,.95,side)+smoothstep(.76,.955,-side);
    float band=smoothstep(.948,.984,-side);
    float hedge=smoothstep(.34,.52,r.x)*(1.-smoothstep(.59,.77,r.x));
    vec3 metal=vec3(.205,.219,.246)+vec3(.23,.222,.223)*(.43+.46*r.z+.54*spec)+vec3(.31,.284,.227)*spec;
    color=mix(color,metal+vec3(.144,.139,.128)*(band-hedge),.73);
 }
 // Fine mineral colour, anchored in object space and filtered through the camera footprint.
 if(abs(W.x+1180.)<33.&&abs(W.y+1120.)<17.&&W.z>12.20&&W.z<14.5&&kind==2){
    vec2 g=vec2(W.x+W.y*.731,W.z+.59*W.y);
    float patina=octave(g*7.)-.5;
    float pigment=octave(g*133.)-.5;
    float gr=1.-smoothstep(.0022,.0088,max(length(dFdx(g)),length(dFdy(g))));
    color+=vec3(.056,.067,.074)*patina+vec3(.14,.152,.168)*pigment*gr;
    color=mix(color,vec3(.633,.655,.691),.062);
 }
 // Sand and cedar bench in M01. A small canopy bounce gives the dark phone its profile.
 if(W.x>210. && W.x<260. && W.y> -417. && W.y< -373. && W.z<6.){
    vec3 mp=W-vec3(225.,-395.,.06);
    float soil=1.-smoothstep(.015,.048,mp.z);
    float shade=.68+.32*smoothstep(.03,1.8,length(mp.xy));
    float spots=.85+.15*octave(mp.xy*3.1);
    float tint=soil*.21+(1.-soil)*.28*smoothstep(.43,.62,C.g)*smoothstep(.59,.71,C.r)*(1.-smoothstep(.58,.71,C.b));
    color*=mix(1.-tint,1.,night)*mix(1.,shade*spots,soil);
    vec3 tel=mp-vec3(1.05,-.31,1.38);
    float bounce=.6*exp(-4.3*dot(tel,tel))*(1.-smoothstep(1.12,1.24,mp.x));
    float fill=exp(-.10*dot(mp,mp));
    color+=night*(bounce*(C*vec3(.43,.39,.273)+.09)+fill*(vec3(.066,.06,.076)+C*.19));
    if(kind==13){
        float clump=octave(W.yz*2.15+vec2(.31,.44)*W.x);
        color=mix(color,vec3(.123,.207,.079)+vec3(.248,.224,.108)*clump,.41*(1.-night));
        color*=.85+.22*clump;
    }
    if(mp.x>3.)color=mix(color,vec3(.547,.573,.585),.36*(1.-night)*smoothstep(3.,17.,mp.x));
 }
 // H37–40 gate lightbox and three lantern lenses; letter faces remain dark.
 if(abs(W.x-20.)<.7 && abs(W.y+345.)<3.12 && W.z<8. && W.z>4.){
    if(abs(W.z-6.969)<.66 && C.g>.48 && C.r>.5){color=mix(color,C*.99,night);glow+=night*.39;}
    if(W.z<5.2 && C.r>C.g*1.9){color+=night*vec3(.63,.078,.042);glow+=.73*night;}
 }
 // HP2 P06/P08. Ward-local colours, cupboard and floor contact shadows.
 {
 vec3 h=W-vec3(460.,-295.,.12);
 if(h.x>-6.21&&h.x<2.31&&h.y>-3.1&&h.y<5.1&&h.z<3.41&&h.z>-.02){
    float hx=mod(h.x+1.89+1.34,2.68)-1.34, hw=3.865-abs(h.y-1.);
    float x=abs(hx), z=h.z;
    float sunWash=smoothstep(-5.3,1.9,h.x+.93*h.y);
    float side=dot(n,normalize(vec3(.86,.61,1.68)));
    float light=.18+.59*max(side,0.)+.19*smoothstep(.15,.26,side)+.04*smoothstep(.62,.67,side);
    float rim=pow(1.-clamp(dot(n,v),0.,1.),3.);
    vec2 g=h.xy+vec2(.433,.772)*z;
    float pigment=octave(g*6.)-.5;
    float fiber=(noise(g*254.)-.5)*(1.-smoothstep(.002,.009,length(fwidth(g))));
    if(kind==41||kind==42){
       vec3 r=reflect(-v,n);
       float s=dot(r,vec3(.69,.31,.52));
       float hot=smoothstep(.64,.73,s)+smoothstep(.73,.81,-s);
       float stripe=smoothstep(.06,.13,r.z)-smoothstep(.26,.32,r.z);
       vec3 fill=vec3(.23,.306,.36)+vec3(.271,.284,.297)*(.35+.43*r.z+.36*light);
       color=fill+(kind==41?1.:.45)*(.112*stripe+.31*hot+.153*rim+.144*smoothstep(.51,.56,r.z));
       color*=.81+.19*smoothstep(.041,.47,z);
    }else if(kind==43||kind==44){
       float peak=pow(.5+.5*abs(n.x),4.);
       float s=.573*peak+.36*light+.142*sunWash+.071*pigment;
       color=mix(vec3(.632,.425,.454),vec3(1.,.89,.776),s)+vec3(.073,.051,.056);
       color+=.033*pigment+.031*fiber+.054*rim;
       if(kind==44)color*=.876;
       color*=.826+.174*smoothstep(.08,.67,z);
    }else if(kind==45||kind==46||kind==47){
       float k=light+.14*sunWash;
       float folded=smoothstep(.36,.78,n.z);
       color=mix(vec3(.601,.679,.801),vec3(.939,.932,.865),.51*k+.437*folded);
       float pill=length(max(abs(vec2(hx,hw-.399))-vec2(.351,.181),vec2(0.)));
       if(kind==47)color*=1.-.195*exp(-19.*pill);
       if(kind==46)color+=.041;
       float lineShade=smoothstep(.51,.58,abs(hx+.055))*(1.-smoothstep(.57,.666,abs(hx+.055)));
       color*=1.-.081*lineShade*(1.-smoothstep(.77,.85,z));
       color+=.027*pigment+.049*fiber+.04*rim;
    }else if(kind==48||kind==51){
       vec2 q=vec2(mix(h.x,h.y,abs(n.x)),mix(z,h.y,abs(n.z)));
       float grain=octave(vec2(q.x*57.+.4*sin(q.y*4.+q.x*3.),q.y*2.9))-.5;
       color=mix(vec3(.944,.848,.567),vec3(.759,.574,.289),kind==48?0.:1.);
       color*=.77+.317*light+.044*sunWash;
       color+=.09*grain+.063*pigment+.028*fiber+.043*rim;
    }else if(kind==49)color=vec3(.757,.731,.801)*(.786+.32*light)+.062*rim;
    else if(kind==50)color=vec3(.235,.417,.235)*(.77+.366*light)+.077*rim;
    else if(h.x<2.066&&h.x> -5.851&&hw>.016&&hw<.045&&abs(n.y)>.96&&z>.1&&z<3.33){
       float tint=smoothstep(.734,2.361,z+.14*x+.15*pigment);
       color=mix(vec3(.956,.939,.726),vec3(.544,.849,.736),tint);
       float shadow=(1.-smoothstep(.985,1.021,abs(hx+.054)))*smoothstep(1.65,1.696,z)*(1.-smoothstep(2.42,2.47,z));
       color=mix(color,vec3(.335,.589,.555),.87*shadow);
       color*=1.-.238*exp(-21.*length(max(abs(vec2(hx,z-1.294))-vec2(.93,.153),vec2(0.))));
       color+=.045*pigment+.023*fiber;
    }else if(kind==31&&z<.1){
       float dark=length(max(abs(vec2(hx+.086,hw-1.18))-vec2(.62,1.041),vec2(0.)));
       float seat=length(vec2(hx+(h.y<1.?.945:-.945),hw-1.65));
       color=mix(color,base*vec3(1.035,.989,1.117),.754)+.054*sunWash;
       color*=1.-.337*exp(-8.*dark)-.123*exp(-3.1*seat)-.086*exp(-6.*abs(x-1.34))*(1.-smoothstep(1.43,2.39,hw));
       color+=.085*rim+vec3(.021,.017,.007)*sin(hx*4.68);
    }
 }
 }

#ifdef ART_STUDY
 if(!materialOnly)studySurface(color,glow,n,v,kind,lit,cover,night,weight,fog);
 if(!materialOnly && !c11Control && under>.01)
    color=c12Rooms(color,n,v,oc11,lamp11,night,kind);
 if(!materialOnly && under>.85 && W.z< -106. && n.z>.85 && abs(W.x+60.)<8.){
    float bayPool=.704+.296*smoothstep(.189,.803,octave(vec2((W.x+60.)*.67,W.y*.286)));
    color*=mix(1.,bayPool,smoothstep(18.,121.,dist)*.83);
 }
 // YR01, 06-09, 13, 16 and 17. Local to the historic shaft footprint.
 if(!materialOnly && abs(W.x+60.)<196.01 && abs(W.y+1050.)<206.01 && W.z<4.){
    vec3 wellP=W+vec3(60.,1050.,112.);
    vec2 lateral=abs(wellP.xy);
    float steel=smoothstep(166.,187.,max(lateral.x,lateral.y-9.));
    if(wellP.z>90.)steel=max(steel,smoothstep(92.,100.,max(lateral.x,lateral.y-47.)));
    if(steel>.01 && wellP.z>21. && M.y<.1){
       float grain=octave(vec2(dot(wellP.xy,vec2(.087,.091)),wellP.z*.61));
       float pooled=octave(wellP.xy*.037+wellP.z*.052);
       float moonEdge=smoothstep(.38,.89,dot(n,normalize(vec3(.37,-.73,.5))));
       float rim=pow(1.-min(1.,abs(dot(n,v))),3.);
       float slot=smoothstep(91.,114.,wellP.z);
       vec3 band=vec3(.073,.118,.152)*(.82*moonEdge+.39*rim)*(.38+.65*grain);
       band+=vec3(.011,.028,.047)*(.58+.42*grain);
       band+=vec3(.109,.039,.011)*smoothstep(.25,.69,pooled)*exp(-abs(wellP.z-25.)*.053)*max(0.,-n.z+.22);
       color=color*(1.-.24*steel*(1.-pooled)) + night*steel*band*(1.-slot*.45);
    }
    // Warm paper screens vary by bay and storey. Keep the neon and signs independent.
    if(kind==12 && lateral.x>10.){
       vec2 cell=vec2(dot(wellP.xy,vec2(.14,.165)),floor((wellP.z+.4)/3.6));
       float lanternDim=.69+.36*smoothstep(.14,.83,noise(cell+vec2(52.,-.8)));
       color*=vec3(lanternDim,.97*lanternDim+.017,.8*lanternDim+.175);
       glow*=lanternDim;
    }
    if(n.z>.92 && lateral.x<7.28 && wellP.y<17.62 && wellP.y> -119.98 &&
        ((wellP.y< -38.7 && abs(wellP.z-.005)<.012)||(wellP.y> -22. && abs(wellP.z-4.059)<.012))){
       bool upper=wellP.y> -22.;
       vec2 bed=vec2((wellP.x+.006)/1.832,upper?(wellP.y+21.985)/1.28:(wellP.y+119.995)/1.29);
       vec2 joint=.5-abs(fract(bed)-.5);
       float edge=1.-smoothstep(.001,.032,min(joint.x,joint.y));
       float paint=noise(floor(bed)+vec2(.394,8.91));
       float glaze=octave(wellP.xy*vec2(3.7,.83));
       float coarse=octave(wellP.xy*vec2(.69,.78)+glaze*.21);
       float wellPatch=smoothstep(.31,.75,glaze)*smoothstep(.46,.71,coarse);
       float lod=1.-smoothstep(9.,42.,dist);
       float fade=1.-smoothstep(18.,89.,dist);
       color*=1.+(.084*(paint-.52)+.14*(coarse-.52))*fade-.141*edge*lod;
       color+=vec3(.138,.086,.061)*fade*wellPatch*(1.-edge)*(.63+.37*(1.-dot(n,v)));
    }
 }

 // G0494 / G0502. Screen light on dark boards, bronze and the gilt wall.
 if(!materialOnly && abs(W.x+30.)<6.85 && W.y>-660.41 && W.y<-645.68 && W.z>.43 && W.z<5.13){
    vec3 h=W+vec3(30.,650.,0.);
    float ax=abs(h.x);
    float inside=smoothstep(-10.4,-10.08,h.y)*(1.-smoothstep(4.07,4.32,h.y))*
                 (1.-smoothstep(6.49,6.85,ax))*(1.-smoothstep(4.91,5.13,h.z));
    vec3 lamp=vec3(ax-2.211,h.y+7.93,h.z-2.15);
    float warm=exp(-.83*dot(lamp,lamp));
    float window=smoothstep(5.98,6.4,ax)*smoothstep(.88,1.5,h.z)*(1.-smoothstep(3.04,3.8,h.z));
    vec2 pad=vec2(ax*.43,(h.y+3.55)*.42);
    float centre=exp(-dot(pad,pad));
    float canopy=smoothstep(3.,4.71,h.z);
    vec3 shaded=color;
    if(kind==34 || kind==35){
        float bronze=kind==34?1.:0.;
        vec3 keyDir=normalize(vec3(-.8,.72,.405));
        float grazed=pow(max(0.,dot(n,normalize(v+keyDir))),14.);
        float rim=pow(max(0.,1.-min(1.,abs(dot(v,n)))),2.8);
        float relief=clamp(.4+.6*dot(n,keyDir),0.,1.);
        shaded*=mix(vec3(.565,.596,.579),vec3(.694,.724,.683),bronze);
        shaded+=vec3(.045,.048,.042)*grazed+vec3(.065,.047,.029)*rim*(.45+.55*relief);
        // Keep the edge of the forearm distinct from the folded shoulder.
        float face=bronze*smoothstep(3.27,3.62,h.z)*(1.-smoothstep(3.93,4.14,h.z));
        float palm=bronze*smoothstep(.65,1.,-h.x)*smoothstep(2.5,2.94,h.z);
        vec3 side=normalize(vec3(.56,-.85,.31));
        float edge=pow(max(0.,dot(side,n)),2.);
        shaded+=vec3(.057,.041,.021)*warm+vec3(.043,.04,.038)*face*(.4+.6*relief);
        shaded+=vec3(.067,.063,.055)*palm*(.72+.28*relief);
        shaded+=vec3(.086,.063,.028)*edge*(.21+.79*rim);
        float depth=1.-smoothstep(-8.2,-7.36,h.y);
        shaded*=1.-.13*depth*(1.-bronze);
        float grain=octave(vec2(dot(h.xy,vec2(1.71,1.27)),h.z*2.34)*3.9);
        shaded*=.912+.145*grain;
    }else if(M.y<.28){
        float screen=0.;
        float value=.51+.24*warm+.11*centre-.118*canopy;
        if(kind==36)value+=.105;
        shaded=color*vec3(.94,1.,1.06)*value+vec3(.009,.011,.016);
        shaded+=vec3(.076,.045,.012)*warm;
        shaded=mix(shaded,color*vec3(1.,1.11,1.09),screen);
        if(h.z<.608 && n.z>.88 && kind==1){
            vec3 r=reflect(-v,n);
            vec2 st=h.xy+r.xy*(2.15-h.z)/max(.048,r.z);
            vec2 d=(vec2(abs(st.x),st.y)-vec2(2.211,-7.93))*vec2(2.72,.61);
            float grain=octave(h.xy*vec2(7.5,.39));
            float spec=exp(-dot(d,d))*(.31+.63*grain);
            shaded*=.83+.12*grain;
            shaded+=vec3(.185,.125,.061)*spec+vec3(.03,.025,.02)*centre*grain;
        }
    }
    color=mix(color,shaded,inside);
 }
 // D11. The east exit has two sections of the same interior glazing.
 // Exclude the exterior's random room backing and hard glint bands inside.
 if(!materialOnly && kind==32 && W.x>469.952 && W.x<470.013 &&
    abs(W.y+293.29)<2.448 && W.z<2.827 && n.x<-.65){
    float vertical=smoothstep(.216,2.84,W.z);
    float grazing=pow(1.-clamp(dot(n,v),0.,1.),3.);
    vec3 glass=mix(vec3(.241,.338,.388),vec3(.369,.476,.505),vertical);
    glass+=vec3(.064,.069,.076)*grazing;
    glass+=vec3(.012,.017,.019)*smoothstep(-.63,.44,reflect(-v,n).z);
    color=glass+.041*min(color,vec3(.52));glow=0.;
 }
 // D11. Unlit reverse washi. Lattice relief stays in the original geometry.
 if(!materialOnly && W.z>1.14 && W.z<4.08 && abs(W.x+30.)<6.83 &&
    W.y < -645.53 && W.y > -660.24){
    vec3 bay=W+vec3(30.,650.,0.);
    float sx=abs(bay.x);
    bool interior=(sx>6.38 && sx<6.60 && n.x*sign(bay.x)<-.53)
               || (bay.y>4.02 && bay.y<4.20 && n.y<-.53);
    bool reverse=(kind==5 && distance(C,vec3(.79,.713,.566))<.007);
    if(reverse || (interior && (kind==12 || (C.r>.68 && C.g>.57 && C.b>.34)))){
        float z=smoothstep(1.18,1.68,bay.z)*(1.-smoothstep(2.58,3.18,bay.z));
        float edge=1.-smoothstep(.04,.32,abs(fract((bay.y+10.2)/2.4)-.5));
        float fiber=octave((sx>6.38?bay.yz:bay.xz)*vec2(6.,3.));
        float tone=.81+.13*z+.031*edge+.063*(fiber-.5);
        vec3 pulp=vec3(.379,.346,.296)*tone;
        pulp+=vec3(.029,.015,.005)*smoothstep(1.,7.,-bay.y);
        color=pulp+min(color,vec3(.44))*.058;
        glow=0.;
    }
 }
 if(mirrorCourt){ frag=vec4(clamp(color,0.,1.),1.);return; }
#endif
 frag=vec4(clamp(color,0.,1.),glow*(1.-fog));
}
