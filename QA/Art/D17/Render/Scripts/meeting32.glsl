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
    // Diffuse illuminated paper, no emission inside. Keep thin dark lattice lines.
    if(h.z>1.17 && h.z<4.13 && M.y<.01 && kind==5 && C.r>.72 && C.g>.63){
        float side=smoothstep(6.38,6.49,ax);
        float entry=smoothstep(3.91,4.13,h.y);
        float mask=max(side,entry);
        float bounce=1.-.52*smoothstep(.18,1.85,abs(h.z-2.26));
        color=mix(color,vec3(.856,.684,.424)*bounce+vec3(.044,.045,.054)*cloud,mask*(.38+.28*side));
        glow=0.;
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
