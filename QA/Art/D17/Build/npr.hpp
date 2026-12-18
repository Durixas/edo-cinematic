// Orthographic directional shadows, stable world grid. Depth along the sun vector.
Vec sun=Vec{-.58,-.71,1.f}.unit(),east=sun.cross({0,0,1}).unit(),north=east.cross(sun);
void directions(){vec("sun",sun);vec("east",east);vec("north",north);}
GLuint shadowProg,inkProg,filmProg,finalProg,screenVao;
void bindTexture(int channel,GLuint handle,const char*name){
 glActiveTexture(GL_TEXTURE0+channel);glBindTexture(GL_TEXTURE_2D,handle);glUniform1i(un(name),channel);
}
#include "lantern_volume.hpp"
struct Cascade{
 Canvas target;
 Vec offset{}; float previous=-1;
 float track[14]={};
 int side=0;
 float radius;
 bool ready=false;
 void init(int pixels,float range){
   side=pixels;radius=range;target.init(side,side,false);
   glBindTexture(GL_TEXTURE_2D,target.depth);
   glTexParameteri(GL_TEXTURE_2D,GL_TEXTURE_COMPARE_MODE,GL_COMPARE_REF_TO_TEXTURE);
   glTexParameteri(GL_TEXTURE_2D,GL_TEXTURE_COMPARE_FUNC,GL_GEQUAL);
   glTexParameteri(GL_TEXTURE_2D,GL_TEXTURE_MIN_FILTER,GL_LINEAR);
   glTexParameteri(GL_TEXTURE_2D,GL_TEXTURE_MAG_FILTER,GL_LINEAR);
 }
 void project(Vec eye){
   // Snap every camera origin to a whole texel so the footprint is invariant.
   float cell=2*radius/side;
   Vec at={round(eye.dot(east)/cell)*cell,round(eye.dot(north)/cell)*cell,radius};
   Vec diff=offset-at;
   float now[14]={clubOpen,gateOpen,leafRad[0],leafRad[1],leafRad[2],leafRad[3]};copy(embRad,embRad+8,now+6);
   if(ready && equal(track,track+14,now) && shift==previous && diff.dot(diff)<cell*cell*.25f)return;
   copy(now,now+14,track);
   previous=shift;offset=at;ready=true;
   glBindFramebuffer(GL_FRAMEBUFFER,target.fb);glViewport(0,0,side,side);
   glClear(GL_DEPTH_BUFFER_BIT);
   glUseProgram(program=shadowProg);directions();vec("bound",offset);
   for(auto&m:layers){
    if(m.anim||m.name=="SM_Foothills"||m.name=="SM_ECGlass"||m.name=="SM_HP21_WardGlass")continue;
    batch.clear();
    if(cutaway&&door(m))continue;
    for(auto b:m.items){
      moveLeaf(m,b);
      if(abs(b.centre.dot(east)-offset.x)>radius+b.half.dot(east.positive()))continue;
      if(abs(b.centre.dot(north)-offset.y)>radius+b.half.dot(north.positive()))continue;
      batch.push_back(b);
    }
    if(!batch.size())continue;
    glBindVertexArray(m.vao);glBindBuffer(GL_ARRAY_BUFFER,m.ib);
    glBufferData(GL_ARRAY_BUFFER,batch.size()*sizeof(Instance),batch.data(),GL_STREAM_DRAW);
    glDrawElementsInstanced(GL_TRIANGLES,m.n,GL_UNSIGNED_INT,nullptr,batch.size());
   }
 }
} global,mid,detail;
Canvas shade,ink,result,courtReflection;
constexpr int mirrorW=1280,mirrorH=720;
void mirrorPond(int i,Camera c,int w,int h){
 // Mirror the true eye across the ST water surface. The reflected view
 // has a wider frustum so the normal perturbation never samples a border.
 Vec centre={-883.429f,74.435f,2.058f};
 Vec d=c.eye-centre;
 float extent=1.f-swing(sqrt(d.dot(d)),27.f,43.f);
 // Closest visible water plane. Positions follow the authored coastline,
 // Edo keep, Yagyu garden and patrol court, independent of route timing.
 auto region=[&](Vec origin,float inner,float outer){
    Vec q=c.eye-origin;
    float amount=1.f-swing(sqrt(q.dot(q)),inner,outer);
    if(amount>extent){extent=amount;centre=origin;}
 };
 if(c.eye.z> -2.96f){
    region({939.f,-484.f,-3.f},192.f,352.f);
    region({1206.f,-838.f,-3.f},228.f,445.f);
    region({-686.f,500.f,.0615f},196.f,302.f);
    region({-1125.f,829.f,10.098f},29.f,55.f);
    region({-1120.f,884.f,10.098f},22.f,45.f);
 }
 glUniform1f(un("waterZ"),centre.z);
 bool active=extent>0 && artView=="beauty" && !getenv("ART_MATERIAL") && !getenv("NO_POND_MIRROR");
 glUniform1f(un("filmSeconds"), (i+(adjacent-i)*sampleU)/60.f);
 bindTexture(14,0,"pondImage");
 glUniform1f(un("pondWeight"),0.f);
 if(active){
   c.eye.z=2.f*centre.z-c.eye.z;
   c.f.z=-c.f.z;
   c.lens*=.94f;
   glUniform1i(un("mirrorCourt"),1);
   glBindFramebuffer(GL_FRAMEBUFFER,courtReflection.fb);
   glViewport(0,0,mirrorW,mirrorH);
   glClearColor(0,0,0,0);
   glClear(GL_COLOR_BUFFER_BIT|GL_DEPTH_BUFFER_BIT);
   glEnable(GL_CLIP_DISTANCE0);
   draw(i,c);
   glDisable(GL_CLIP_DISTANCE0);
   glUniform1i(un("mirrorCourt"),0);
   glBindFramebuffer(GL_FRAMEBUFFER,shade.fb);
   glViewport(0,0,w,h);
   glUniform1f(un("pondWeight"),extent);
 }
 bindTexture(14,courtReflection.color,"pondImage");
}
int scale;
void setupArt(){
 bakeDistrict();
 scale=getenv("AA")?atoi(getenv("AA")):2;
 int w=width*scale,h=height*scale;
 glGenVertexArrays(1,&screenVao);filmProg=program;
 shadowProg=compilePair("sun.vert","sun.frag");
 inkProg=compilePair("screen.vert","ink.frag");finalProg=compilePair("screen.vert","finish.frag");
 global.init(12288,2496);mid.init(6144,245);detail.init(4096,36);
 shade.init(w,h,true);ink.init(w,h,true);result.init(width,height,true);
 check(!glGetError(),"buffers");
 global.project({0,0,0});
 if(study){
   buildStudies();
   courtReflection.init(mirrorW,mirrorH,true);
   glBindTexture(GL_TEXTURE_2D,courtReflection.color);
   glTexParameteri(GL_TEXTURE_2D,GL_TEXTURE_MIN_FILTER,GL_LINEAR);
   glTexParameteri(GL_TEXTURE_2D,GL_TEXTURE_MAG_FILTER,GL_LINEAR);
 }
}
void art(int i,Camera c){
 float t=clockSec(i);
 auto ease=[t](float a,float b){float q=clamp((t-a)/(b-a),0.f,1.f);return q*q*(3.f-2.f*q);};
 // The setting sun drops toward the hills. The evening key rises over the bay.
 float sunset=ease(104,133),moon=ease(132,149);
 Vec next=Vec{-.58f-.57f*sunset+.46f*moon,-.71f+.43f*sunset+.49f*moon,1.f-.78f*sunset+.8f*moon}.unit();
 if((sun-next).dot(sun-next)>1.e-16f){
    sun=next;east=sun.cross({0,0,1}).unit();north=east.cross(sun);
    global.ready=mid.ready=detail.ready=false;
 }
 glEnable(GL_DEPTH_TEST);
 global.project({0,0,0});mid.project(c.eye);detail.project(c.eye);
 int w=width*scale,h=height*scale;
 glBindFramebuffer(GL_FRAMEBUFFER,shade.fb);glViewport(0,0,w,h);
 glClearColor(0,0,0,0);glClear(GL_COLOR_BUFFER_BIT|GL_DEPTH_BUFFER_BIT);
 glUseProgram(program=filmProg);directions();
 vec("farB",global.offset);vec("midB",mid.offset);vec("nearB",detail.offset);
 bindTexture(0,global.target.depth,"farMap");bindTexture(1,mid.target.depth,"midMap");bindTexture(2,detail.target.depth,"nearMap");
 glActiveTexture(GL_TEXTURE3); glBindTexture(GL_TEXTURE_3D,districtTex);
 glUniform1i(un("districtGlow"),3);
 if(study){
   glActiveTexture(GL_TEXTURE0+29);glBindTexture(GL_TEXTURE_3D,districtDir);
   glUniform1i(un("lampFlux"),29);
 }
 vector<float> illum;
 for(auto&l:lights){
   if(l.data[7]<0)continue;
   float* v=l.data;Vec p={v[0],v[1],v[2]};Vec d=p-c.eye;
   float cutoff=min(260.f,51.f+sqrt(v[3])*1.8f);
   if(v[2]<-57.f && c.eye.z>-30.f && shift>0.f)cutoff=max(cutoff,min(740.f,c.eye.z+252.f));
   float vis=clamp(2.f-2.f*sqrt(d.dot(d))/cutoff,0.f,1.f);
   if(vis==0)continue;
   if(illum.size()>=2048)break;
   illum.insert(illum.end(),v,v+8);illum[illum.size()-5]*=vis;
 }
 glUniform4fv(un("lamps"),illum.size()/4,illum.data());
 glUniform1i(un("nLights"),illum.size()/8);
 if(study){bindStudies();glUniform1i(un("materialOnly"),getenv("ART_MATERIAL")!=nullptr);glUniform1i(un("grainTrial"),getenv("ART_GRAIN")!=nullptr);}
 const vector<string> views={"beauty","clay","normals","wire","base","rough","light"};
 auto view=find(views.begin(),views.end(),artView);
 check(view!=views.end(),"Unknown ART_VIEW");
 glUniform1i(un("artView"),view-views.begin());
 if(study)mirrorPond(i,c,w,h);
 if(artView=="wire")glPolygonMode(GL_FRONT_AND_BACK,GL_LINE);
 draw(i,c);
 if(artView=="wire")glPolygonMode(GL_FRONT_AND_BACK,GL_FILL);
 if(artView!="beauty"){
    glBindFramebuffer(GL_READ_FRAMEBUFFER,shade.fb);
    glBindFramebuffer(GL_DRAW_FRAMEBUFFER,result.fb);
    glBlitFramebuffer(0,0,w,h,0,0,width,height,GL_COLOR_BUFFER_BIT,GL_LINEAR);
    glBindFramebuffer(GL_READ_FRAMEBUFFER,result.fb);
    return;
 }
 glDisable(GL_DEPTH_TEST);glBindVertexArray(screenVao);
 glBindFramebuffer(GL_FRAMEBUFFER,ink.fb);glUseProgram(program=inkProg);
 bindTexture(0,shade.color,"beauty");bindTexture(1,shade.depth,"depths");
 Vec r=c.f.cross({0,0,1}).unit(),u=r.cross(c.f);
 float ax=18/c.lens,ay=ax*height/width;
 vec("dir",c.f);vec("rightV",r*ax);vec("upV",u*ay);vec("eye",c.eye);vec("sun",sun);
 glUniform1f(un("time"),clockSec(i));glUniform1i(un("samples"),scale);
 glDrawArrays(GL_TRIANGLES,0,3);
 glBindFramebuffer(GL_FRAMEBUFFER,result.fb);glViewport(0,0,width,height);
 glUseProgram(program=finalProg);bindTexture(0,ink.color,"image0");
 glTexParameteri(GL_TEXTURE_2D,GL_TEXTURE_MAG_FILTER,GL_LINEAR);
 glTexParameteri(GL_TEXTURE_2D,GL_TEXTURE_MIN_FILTER,GL_LINEAR);
 glUniform1i(un("samples"),scale);
 float span=(!chart && i>0 && i<frameCount-1 && getenv("SHUTTER"))?atof(getenv("SHUTTER")):0;
 if(getenv("NO_TRAIL"))span=0;
 glUniform1f(un("span"),span);
 float grid=0.f;
 for(auto centre:{1510,1630,5130,10534}){
   float q=clamp(2.f-abs(timing[i]-centre)/36.f,0.f,1.f);
   grid=max(grid,q*q*(3.f-2*q));
 }
 glUniform1f(un("fastGrid"),grid);
 bindTexture(1,shade.depth,"zMap");
 if(span>0.f){
   auto nextView=camera[i+1]; auto front=nextView.f;
   Vec ar=front.cross({0,0,1}).unit(),au=ar.cross(front);
   vec("curRay",c.f);vec("curDx",r*ax);vec("curDy",u*ay);
   vec("advF",front);vec("advDx",ar*(nextView.lens/18.f));vec("advDy",au*(nextView.lens*width/(18.f*height)));
   vec("advEye",c.eye-nextView.eye);
 }
 if(exposureMix<1.f){
  glEnable(GL_BLEND);
  glBlendColor(0,0,0,exposureMix);
  glBlendFunc(GL_CONSTANT_ALPHA,GL_ONE_MINUS_CONSTANT_ALPHA);
 }
 glDrawArrays(GL_TRIANGLES,0,3);
 glDisable(GL_BLEND);
}
