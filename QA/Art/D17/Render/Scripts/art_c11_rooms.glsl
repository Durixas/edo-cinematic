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
        float along=.55+.45*cos(bay*3.0831);
        float footing=smoothstep(.87,.99,n.z)*(1.-smoothstep(-95.93,-95.55,W.z));
        float reflectivity=pow(1.-clamp(dot(n,v),0.,1.),2.);
        float glint=loft(vec3(run*.952,(abs(W.y+1001.4)-.67)*2.4,0.));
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
