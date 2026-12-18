// Resample thousands of fixed points once at load time. Other lights retain the direct path.
// The grid is anchored in world metres. It cannot paint light on the lid or above ground.
GLuint districtTex,districtDir;
void bakeDistrict(){
 constexpr int N=448,D=28;
 vector<Vec> field(N*N*D);
 vector<array<float,4>> incoming(N*N*D);
 int count=0;
 for(const auto &lamp:lights){
   const auto &p=lamp.data; if(p[7]>=0)continue;
   ++count;
   float x=p[0]+60+N*.5f-.5f,y=p[1]+1050+N*.5f-.5f,z=p[2]+115.f-.5f;
   Vec col={p[4],p[5],p[6]};
   for(int k=max(0,int(z)-12);k<=min(D-1,int(z)+12);k++)
    for(int j=max(0,int(y)-13);j<=min(N-1,int(y)+13);j++)
     for(int i=max(0,int(x)-13);i<=min(N-1,int(x)+13);i++){
        float dz=k-z;
        float r=(i-x)*(i-x)+(j-y)*(j-y)+dz*dz*(dz>0?1.95f:.85f);
        if(r>=169.f) continue;
        float fall=1.f-r/169.f;
        float value=p[3]*fall*fall/((r+3.1f)*83.f);
        auto &q=field[(k*N+j)*N+i];q=q+col*value;
        // First angular moment of the actual lamps, with anisotropic vertical falloff.
        float power=value*(.38f*col.x+.50f*col.y+.12f*col.z);
        Vec dir=Vec{x-i,y-j,z-k}*(power/sqrtf(.34f+(x-i)*(x-i)+(y-j)*(y-j)+dz*dz));
        auto &m=incoming[(k*N+j)*N+i];m[0]+=dir.x;m[1]+=dir.y;m[2]+=dir.z;m[3]+=power;
     }
 }
 glGenTextures(1,&districtTex);glBindTexture(GL_TEXTURE_3D,districtTex);
 glTexParameteri(GL_TEXTURE_3D,GL_TEXTURE_MIN_FILTER,GL_LINEAR);
 glTexParameteri(GL_TEXTURE_3D,GL_TEXTURE_MAG_FILTER,GL_LINEAR);
 for(auto i:{GL_TEXTURE_WRAP_S,GL_TEXTURE_WRAP_T,GL_TEXTURE_WRAP_R})
    glTexParameteri(GL_TEXTURE_3D,i,GL_CLAMP_TO_BORDER);
 glTexImage3D(GL_TEXTURE_3D,0,GL_RGB16F,N,N,D,0,GL_RGB,GL_FLOAT,field.data());
 glGenTextures(1,&districtDir);glBindTexture(GL_TEXTURE_3D,districtDir);
 glTexParameteri(GL_TEXTURE_3D,GL_TEXTURE_MIN_FILTER,GL_LINEAR);
 glTexParameteri(GL_TEXTURE_3D,GL_TEXTURE_MAG_FILTER,GL_LINEAR);
 for(auto axis:{GL_TEXTURE_WRAP_S,GL_TEXTURE_WRAP_T,GL_TEXTURE_WRAP_R})
    glTexParameteri(GL_TEXTURE_3D,axis,GL_CLAMP_TO_BORDER);
 glTexImage3D(GL_TEXTURE_3D,0,GL_RGBA16F,N,N,D,0,GL_RGBA,GL_FLOAT,incoming.data());
 cerr<<"Baked "<<count<<" district emitters"<<endl;
}

