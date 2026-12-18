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
