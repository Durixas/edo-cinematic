 // Daylight on the hospital's green steel sash. The reflected gradient
 // changes continuously across bays with one low-frequency pondUV of sky.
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
    // Warm bounce off the wainscot, cool rectangular daylight spill from
    // the east window in the single room and pools of light over both tables.
    float room=smoothstep(5.96,6.19,h.x)*smoothstep(-9.,-8.86,h.y)*(1.-smoothstep(-3.13,-2.99,h.y));
    float rays=sin((h.y-h.x*.56-h.z*.16)*4.27);
    float sill=smoothstep(-.26,.32,rays)*smoothstep(6.31,9.34,h.x)*smoothstep(.06,.68,1.-abs(h.z-.76)/1.44);
    color=color*(1.-room*.139)+room*(.046+.23*sill)*vec3(.926,.941,1.);
    float floorLight=smoothstep(-6.,-5.8,h.x)*(1.-smoothstep(2.03,2.21,h.x));
    float unit=floorLight*smoothstep(-23.3,-23.,h.y)*(1.-smoothstep(-15.2,-14.99,h.y));
    float bayLit=exp(-.19*pow(h.y+18.74,2.)-.214*pow(h.x+1.79,2.));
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
    color=color*(1.-dojo*.164)+vec3(.222,.189,.128)*dojo*fill;
    // Inset backlights and a highlight on each vending case.
    vec3 vend=vec3(min(abs(stp.x+11.647),abs(stp.x+10.212)),abs(stp.y-9.663),abs(stp.z-1.963));
    float led=(1.-smoothstep(.462,.51,vend.x))*(1.-smoothstep(.06,.116,vend.y))*(1.-smoothstep(.636,.69,vend.z));
    color+=vec3(.166,.225,.261)*led;
    glow+=led*.164;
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

