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
