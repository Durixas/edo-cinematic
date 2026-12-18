// Blender offscreen pass. Shared indexed meshes, HDR material attributes, metre-space transforms.
#define GL_GLEXT_PROTOTYPES 1
#include <GL/glx.h>
#include <GL/glext.h>
#include <png.h>
#include <bits/stdc++.h>
using namespace std;
struct Vec {
 float x,y,z;
 Vec operator+(Vec b)const{return {x+b.x,y+b.y,z+b.z};}
 Vec operator-(Vec b)const{return {x-b.x,y-b.y,z-b.z};}
 Vec operator*(float f)const{return {x*f,y*f,z*f};}
 float dot(Vec b)const{return x*b.x+y*b.y+z*b.z;}
 Vec cross(Vec b)const{return {y*b.z-z*b.y,z*b.x-x*b.z,x*b.y-y*b.x};}
 Vec unit()const{return *this*(1.f/sqrt(dot(*this)));}
 Vec positive()const{return {abs(x),abs(y),abs(z)};}
};
struct Instance {float matrix[12];Vec centre,half;};
struct Camera {Vec eye,f; float lens;};
struct Layer {GLuint vao,ib,n;vector<Instance> items;int anim;string name;};
vector<Layer> layers;
float exposureMix=1.f,sampleU=0.f;
int adjacent=0;
constexpr int MAX_SAMPLES=60*520;
int frameCount=0;
float timing[MAX_SAMPLES],embassy[MAX_SAMPLES][8],embRad[8]={};
float daylightPhase[MAX_SAMPLES]={};
float covers[MAX_SAMPLES]={}, shift=0.f;
string qa=getenv("CACHE_DIR")?getenv("CACHE_DIR"):"QA";
bool cutaway=getenv("SECTION")!=nullptr;
bool chart=getenv("SCOUT")!=nullptr;
float clockSec(int i){return chart?(getenv("DUSK")?atof(getenv("DUSK")):0.f):daylightPhase[i];}
bool door(const Layer&m){return m.name=="SM_YR_Cover_West"||m.name=="SM_YR_Cover_East";}
float gateOpen,clubOpen,club[MAX_SAMPLES],stalls[MAX_SAMPLES][4],leafRad[4]={};
float swing(float t,float a,float b){
 float u=clamp((t-a)/(b-a),0.f,1.f);return u*u*(3.f-2.f*u);
}
void turnAbout(Instance& b,float x,float y,float deg){
 float a=deg*.017453292519943295f,c=cosf(a),s=sinf(a);
 auto rotate=[&](float&u,float&v,float px,float py){
  float o=u-px,p=v-py;u=px+c*o-s*p;v=py+s*o+c*p;
 };
 for(int k=0;k<4;k++)rotate(b.matrix[k],b.matrix[k+4],k==3?x:0.f,k==3?y:0.f);
 rotate(b.centre.x,b.centre.y,x,y);
 float w=b.half.x,d=b.half.y;
 b.half.x=fabs(c)*w+fabs(s)*d;b.half.y=fabs(s)*w+fabs(c)*d;
}
void moveLeaf(const Layer&m,Instance&b){
 if(m.name.rfind("SM_EM30_",0)==0){
   int j=m.name.back()-'0';
   if(j>=0 && j<8)turnAbout(b,b.matrix[3],b.matrix[7],embRad[j]*57.2957795131f);
 }
 if(m.name.compare(0,5,"SM_YG")==0){
    if(m.name=="SM_YG_Portal_LeafL")turnAbout(b,-1056.064f,852.5f,70*gateOpen);
    if(m.name=="SM_YG_Portal_LeafR")turnAbout(b,-1056.064f,857.5f,-70*gateOpen);
    if(m.name.rfind("SM_YGWashroom_Door_0",0)==0){
       int j=m.name.back()-'1';
       if(j>=0 && j<4) turnAbout(b,b.matrix[3],b.matrix[7],leafRad[j]*57.2957795131f);
    }
 }
 if(m.name=="SM_HF_Door_L")turnAbout(b,-83.68f,-360.f,85*clubOpen);
 if(m.name=="SM_HF_Door_R")turnAbout(b,-86.32f,-360.f,-85*clubOpen);
 if(door(m)){float v=m.name=="SM_YR_Cover_West"?-shift:shift;b.centre.x+=v;b.matrix[3]+=v;}
}
Camera camera[MAX_SAMPLES]; struct Aircraft{Vec p;float yaw;}; Aircraft sky[MAX_SAMPLES][18];
GLuint program,width,height;
struct Light {float data[8];};vector<Light> lights;
void check(bool a,string s){if(!a){cerr<<s<<endl;exit(1);}}
bool study=getenv("ART_STUDY")!=nullptr;
string artView=getenv("ART_VIEW")?getenv("ART_VIEW"):"beauty";
void start(){
 auto d=XOpenDisplay(nullptr);check(d,"Need X display");
 int a[]={GLX_RGBA,GLX_DEPTH_SIZE,24,None};
 auto v=glXChooseVisual(d,DefaultScreen(d),a);check(v,"visual");
 XSetWindowAttributes wa{};auto root=RootWindow(d,v->screen);
 wa.colormap=XCreateColormap(d,root,v->visual,AllocNone);
 auto window=XCreateWindow(d,root,0,0,1,1,0,v->depth,InputOutput,v->visual,CWColormap,&wa);
 auto ctx=glXCreateContext(d,v,nullptr,True);
 check(ctx && glXMakeCurrent(d,window,ctx),"GLX");
 cerr<<glGetString(GL_RENDERER)<<" "<<glGetString(GL_VERSION)<<endl;
 string gpu=(const char*)glGetString(GL_RENDERER);
 check(gpu.find("NVIDIA")!=string::npos,"Hardware NVIDIA renderer required");
 glClipControl(GL_LOWER_LEFT,GL_ZERO_TO_ONE);
 glEnable(GL_DEPTH_TEST);glDepthFunc(GL_GREATER);glClearDepth(0);
 glPixelStorei(GL_PACK_ALIGNMENT,1);
}
GLuint compilePair(string vertex,string fragment){
 auto p=glCreateProgram(); GLchar msg[4096];int ok;
 for(int k=0;k<2;k++){
   string path="Scripts/"+(k?fragment:vertex);ifstream fs(path);check(bool(fs),path);
   string s((istreambuf_iterator<char>(fs)),{});if(path=="Scripts/npr.frag" && study){
       ifstream art("Scripts/study.glsl");
       check(bool(art),"missing study library");
       string library((istreambuf_iterator<char>(art)),{});
       s.insert(s.find('\n')+1,"#define ART_STUDY 1\n");
       ifstream pond("Scripts/pond.glsl");
       check(bool(pond),"missing pond shader");
       string water((istreambuf_iterator<char>(pond)),{});
       // Share the sky and cloud model with ink.frag. Both use identical hash/noise.
       ifstream skyFile("Scripts/ink.frag");
       string screen((istreambuf_iterator<char>(skyFile)),{});
       auto begin=screen.find("float cloud("),end=screen.find("void main()");
       check(begin!=string::npos && end!=string::npos && begin<end,"missing reflected sky");
       s.insert(s.find("void main()"),screen.substr(begin,end-begin)+water+"\n"+library+"\n");
   }
   if(study && path=="Scripts/ink.frag")s.insert(s.find('\n')+1,"#define ART_STUDY 1\n");
   const char* q=s.c_str();
   auto shader=glCreateShader(k?GL_FRAGMENT_SHADER:GL_VERTEX_SHADER);
   glShaderSource(shader,1,&q,nullptr);glCompileShader(shader);
   glGetShaderiv(shader,GL_COMPILE_STATUS,&ok);
   if(!ok){glGetShaderInfoLog(shader,sizeof(msg),nullptr,msg);cerr<<path<<" "<<msg;exit(1);}
   glAttachShader(p,shader);glDeleteShader(shader);
 }
 glLinkProgram(p);glGetProgramiv(p,GL_LINK_STATUS,&ok);
 if(!ok){glGetProgramInfoLog(p,sizeof(msg),nullptr,msg);cerr<<msg;exit(1);}
 return p;
}
int un(const char*s){return glGetUniformLocation(program,s);}
void vec(const char*s,Vec v){glUniform3f(un(s),v.x,v.y,v.z);}
void loadScene(){
 ifstream f(qa+"/scene.bin",ios::binary);
 auto read=[&](void*ptr,size_t bytes){check(bool(f.read((char*)ptr,bytes)),"scene buffer");};
 unsigned n;read(&n,4);
 for(unsigned j=0;j<n;j++){
   char name[64];unsigned nv,ni,nb;
   read(name,64);read(&nv,4);read(&ni,4);read(&nb,4);
   Layer m{};m.n=ni;m.name=name;m.anim=m.name.rfind("SM_Cloud16_",0)==0 ? 1+stoi(m.name.substr(11)):0;
   glGenVertexArrays(1,&m.vao);glBindVertexArray(m.vao);
   auto fill=[&](int target,size_t len){
    vector<char>b(len);read(b.data(),len);GLuint id;glGenBuffers(1,&id);glBindBuffer(target,id);
    glBufferData(target,len,b.data(),GL_STATIC_DRAW);
   };
   fill(GL_ARRAY_BUFFER,nv*56);fill(GL_ELEMENT_ARRAY_BUFFER,ni*4);
   int pos=0,l=0;
   for(int c:{3,3,2,3,3}){
    glVertexAttribPointer(l,c,GL_FLOAT,false,56,(void*)(uintptr_t)pos);glEnableVertexAttribArray(l++);
    pos+=4*c;
   }
   m.items.resize(nb);read(m.items.data(),nb*sizeof(Instance));
   glGenBuffers(1,&m.ib);glBindBuffer(GL_ARRAY_BUFFER,m.ib);
   glBufferData(GL_ARRAY_BUFFER,nb*sizeof(Instance),m.items.data(),GL_STREAM_DRAW);
   for(int k=0;k<3;k++){
    glVertexAttribPointer(5+k,4,GL_FLOAT,false,sizeof(Instance),(void*)(uintptr_t)(k*16));
    glEnableVertexAttribArray(5+k);glVertexAttribDivisor(5+k,1);
   }
   layers.push_back(move(m));
 }
 read(&n,4);lights.resize(n);read(lights.data(),n*sizeof(Light));
 check(bool(ifstream(qa+"/camera.dat",ios::binary).read((char*)camera,frameCount*sizeof(camera[0]))),"camera buffer");
 check(bool(ifstream(qa+"/cover.dat",ios::binary).read((char*)covers,frameCount*sizeof(covers[0]))),"cover track");
 if(!chart)check(bool(ifstream(qa+"/solar.dat",ios::binary).read((char*)daylightPhase,frameCount*sizeof(daylightPhase[0]))),"solar track");
 check(bool(ifstream(qa+"/air.dat",ios::binary).read((char*)sky,frameCount*sizeof(sky[0]))),"18 traffic tracks");
 check(bool(ifstream(qa+"/club.dat",ios::binary).read((char*)club,frameCount*sizeof(club[0]))),"club door track");
 check(bool(ifstream(qa+"/stalls.dat",ios::binary).read((char*)stalls,frameCount*sizeof(stalls[0]))),"4 independent stall tracks");
 if(!chart){
  check(bool(ifstream(qa+"/embassy.dat",ios::binary).read((char*)embassy,frameCount*sizeof(embassy[0]))),"embassy leaves");
  check(bool(ifstream(qa+"/timing.dat",ios::binary).read((char*)timing,frameCount*sizeof(float))),"retime clock");
 }
 check(!glGetError(),"geometry");
}
GLuint tex(int internal,int w,int h){
 GLuint x;glGenTextures(1,&x);glBindTexture(GL_TEXTURE_2D,x);
 glTexStorage2D(GL_TEXTURE_2D,1,internal,w,h);
 glTexParameteri(GL_TEXTURE_2D,GL_TEXTURE_MIN_FILTER,GL_NEAREST);glTexParameteri(GL_TEXTURE_2D,GL_TEXTURE_MAG_FILTER,GL_NEAREST);
 glTexParameteri(GL_TEXTURE_2D,GL_TEXTURE_WRAP_S,GL_CLAMP_TO_EDGE);glTexParameteri(GL_TEXTURE_2D,GL_TEXTURE_WRAP_T,GL_CLAMP_TO_EDGE);
 return x;
}
struct Canvas{
 GLuint fb=0,depth=0,color=0;
 void init(int w,int h,bool rgb){
  glGenFramebuffers(1,&fb);glBindFramebuffer(GL_FRAMEBUFFER,fb);
  depth=tex(GL_DEPTH_COMPONENT32F,w,h);
  glFramebufferTexture2D(GL_FRAMEBUFFER,GL_DEPTH_ATTACHMENT,GL_TEXTURE_2D,depth,0);
  if(rgb){
    color=tex(GL_RGBA8,w,h);
    glFramebufferTexture2D(GL_FRAMEBUFFER,GL_COLOR_ATTACHMENT0,GL_TEXTURE_2D,color,0);
  }else{glDrawBuffer(GL_NONE);glReadBuffer(GL_NONE);}
  check(glCheckFramebufferStatus(GL_FRAMEBUFFER)==GL_FRAMEBUFFER_COMPLETE,"incomplete framebuffer");
 }
};
vector<Instance> batch;
void draw(int i,Camera c){
 Vec r=c.f.cross({0,0,1}).unit(),u=r.cross(c.f);
 float ax=c.lens/18,ay=ax*width/height;
 Vec planes[]={c.f,c.f+r*ax,c.f-r*ax,c.f+u*ay,c.f-u*ay};
 glUseProgram(program);vec("eye",c.eye);vec("dir",c.f);vec("rightV",r*ax);vec("upV",u*ay);glUniform1f(un("time"),clockSec(i));glUniform4fv(un("leafRad"),1,leafRad);glUniform1f(un("openFrac"),shift/105.75f);
 for(int pass=0;pass<2;pass++){
 if(pass){
    glDepthMask(GL_FALSE);glEnable(GL_BLEND);
    glBlendFuncSeparate(GL_SRC_ALPHA,GL_ONE_MINUS_SRC_ALPHA,GL_ZERO,GL_ONE);
 }
 for(auto&m:layers){
  if((m.name=="SM_ECGlass" || m.name=="SM_HP21_WardGlass")!=(pass==1))continue;
  batch.clear();
  if(cutaway&&(door(m)||m.name=="SM_Yoshiwara_Roof_Fixed_Rim"))continue;
  for(auto b:m.items){
    moveLeaf(m,b);
    if(m.anim){
     int k=m.anim-1;
     const auto &start=sky[0][k];
     auto a=sky[i][k];auto b2=sky[adjacent][k];
     a.p=a.p+(b2.p-a.p)*sampleU;a.yaw+=(b2.yaw-a.yaw)*sampleU;
     turnAbout(b,start.p.x,start.p.y,57.2957795f*(a.yaw-start.yaw));
     Vec shiftAir=a.p-start.p;
     b.centre=b.centre+shiftAir;b.matrix[3]+=shiftAir.x;b.matrix[7]+=shiftAir.y;b.matrix[11]+=shiftAir.z;
    }
    Vec p=b.centre-c.eye;
    bool ok=true;
    for(auto&n:planes)if(p.dot(n)<-b.half.dot(n.positive())){ok=false;break;}
    if(ok)batch.push_back(b);
  }
  if(batch.empty())continue;
  glBindVertexArray(m.vao);
  glBindBuffer(GL_ARRAY_BUFFER,m.ib);
  glBufferData(GL_ARRAY_BUFFER,batch.size()*sizeof(Instance),batch.data(),GL_STREAM_DRAW);
  glDrawElementsInstanced(GL_TRIANGLES,m.n,GL_UNSIGNED_INT,nullptr,batch.size());
 }
 }
 glDepthMask(GL_TRUE);glDisable(GL_BLEND);
}
#include "art_volume.hpp"
#include "npr.hpp"
double secs(){return chrono::duration<double>(chrono::steady_clock::now().time_since_epoch()).count();}
int main(int argc,char**argv){
 check(argc>=5,"width shader[proxy] destination[- or folder] frames [start-end or integers]");
 width=atoi(argv[1]);height=width*9/16;
 auto bytes=filesystem::file_size(qa+"/camera.dat");
 frameCount=bytes/sizeof(Camera);
 check(frameCount>0 && frameCount<=MAX_SAMPLES && bytes==frameCount*sizeof(Camera),"camera count");
 string mode=argv[2],output=argv[3];vector<int>frames;
 for(int j=4;j<argc;j++){int a,b;int n=sscanf(argv[j],"%d-%d",&a,&b);if(n==1)b=a;check(a>=1&&b<=frameCount&&b>=a,"bad range");for(int k=a;k<=b;k++)frames.push_back(k);}
 start();loadScene();program=compilePair("film.vert",mode+".frag");
 Canvas scene;scene.init(width,height,true);glViewport(0,0,width,height);
 vector<unsigned char>data(width*height*3);glClearColor(.58,.8,.91,1);
 bool full=mode=="npr";if(full)setupArt();
 double started=secs();int count=0;
 // Cache the static scene once. Probe the seventeen hall frames before the full HD set.
 const string folder=output;
 const auto keys=frames;
 for(string pass:{"clay","normals","wire","base","rough","light","beauty"}){
 artView=pass;
 output=folder+"/"+(pass=="beauty"?"HD":pass);
 filesystem::create_directories(output);
 frames=keys;
 if(pass!="beauty")frames.resize(17);
 cerr<<"Begin "<<pass<<endl;
 for(int frame:frames){
  double begin=secs();
  shift=covers[frame-1]; clubOpen=club[frame-1];
  gateOpen=swing(clockSec(frame-1),104.42076f,104.728874f);
  for(int j=0;j<4;j++)leafRad[j]=stalls[frame-1][j];
  for(int j=0;j<8;j++)embRad[j]=embassy[frame-1][j];
  if(full){
    int i=frame-1; Camera cur=camera[i];
    float shutter=getenv("SHUTTER")?atof(getenv("SHUTTER")):0;
    if(shutter<=0 || chart || frame==1 || frame==frameCount)art(i,cur);
    else{
      // Centre and two opposing samples *within* the shutter. No prior-frame history.
      auto length=[](Vec v){return sqrtf(v.dot(v));};
      float range=clamp(4.5f+.54f*max(0.f,cur.eye.z-10.f),4.5f,230.f);
      float rate=width*cur.lens/36.f*.5f*(length(camera[i+1].f-camera[i-1].f)+length(camera[i+1].eye-camera[i-1].eye)/range);
      float dt=min(shutter/3.f,1.26f/max(1.f,rate));
      for(int tap=-1;tap<=1;tap++){
         adjacent=i+tap;sampleU=dt;
         exposureMix=tap<0?1.f:tap==0?.598f:.287f;
         auto sub=[&](float* values){return values[i]+dt*(values[adjacent]-values[i]);};
         shift=sub(covers);clubOpen=sub(club);
         gateOpen=swing(sub(daylightPhase),104.42076f,104.728874f);
         for(int j=0;j<4;j++)leafRad[j]=stalls[i][j]+dt*(stalls[adjacent][j]-stalls[i][j]);
         auto next=camera[adjacent];
         Camera c{cur.eye+(next.eye-cur.eye)*dt,(cur.f+(next.f-cur.f)*dt).unit(),cur.lens+(next.lens-cur.lens)*dt};
         for(int j=0;j<8;j++)embRad[j]=embassy[i][j]+dt*(embassy[adjacent][j]-embassy[i][j]);
         art(i,c);
      }
      sampleU=0;exposureMix=1.f;
    }
  }else{
  glClear(GL_COLOR_BUFFER_BIT|GL_DEPTH_BUFFER_BIT);
  draw(frame-1,camera[frame-1]);
  }
  glReadPixels(0,0,width,height,GL_RGB,GL_UNSIGNED_BYTE,data.data());check(!glGetError(),"read");
  double elapsed=secs()-begin;
  if(output=="-")check(fwrite(data.data(),1,data.size(),stdout)==data.size(),"pipe");
  else{
   char dest[2048];snprintf(dest,sizeof(dest),"%s/F%04d.png",output.c_str(),frame);
   png_image img{};img.version=PNG_IMAGE_VERSION;img.width=width;img.height=height;img.format=PNG_FORMAT_RGB;
   img.flags|=PNG_IMAGE_FLAG_FAST;check(png_image_write_to_file(&img,dest,0,data.data(),0,nullptr),dest);
  }
  if(++count%100==0||frames.size()<100||count==1)fprintf(stderr,"f%d %.5f + %.5fs  %.1ffps\n",frame,elapsed,secs()-begin-elapsed,count/(secs()-started));
 }
 }
 cerr<<"finished "<<count<<" in "<<secs()-started<<endl;
}
