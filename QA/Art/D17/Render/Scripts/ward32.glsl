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
