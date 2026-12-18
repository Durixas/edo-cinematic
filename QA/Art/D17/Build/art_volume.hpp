// Static architecture and foliage occupancy. Slots 10-23 extend C10 along the route.
// World-fixed grids, independent of the camera, the frame and the output size.
struct StudyVolume {
    Vec center;
    float cell;
    GLuint texture = 0;
};
StudyVolume studies[] = {
    {{-390,-415,4}, .064f}, {{-342,-426,5}, .18f},
    {{-266,-373,5}, .12f}, {{-885,109,6}, .136f},
    {{452,-292,9}, .16f}, {{-60,-1100,-96}, .34f},
    {{-390,-412.9f,4.08f}, .0095f}, {{-927,209,18},.84f}, {{-389,-450,19},.55f}, {{-10,760,35},3.55f},
    {{-86,-364,6},.203f},{{231,-430,8},.316f},{{1188,-767,9},.265f},
    {{689,5,9},.22f},{{-686,462,23},.63f},{{-686,489,36},.141f},
    {{-1119,859,17},.355f},{{-1201,-1120,18},.285f},{{-20,-600,8},.392f},
    {{-60,-1101,-105},.118f},{{-49,-1012,-95},.149f},{{-890,77,6},.128f},
    {{-161,-351,9},.294f},{{-66,-32,63},6.84f}
};
constexpr int gridWidth=512, gridDepth=192;
void buildStudies() {
    GLuint voxelProgram=compilePair("study.vert","study.frag");
    GLuint target;
    glGenFramebuffers(1,&target);
    glBindFramebuffer(GL_FRAMEBUFFER,target);
    glFramebufferParameteri(GL_FRAMEBUFFER,GL_FRAMEBUFFER_DEFAULT_WIDTH,gridWidth);
    glFramebufferParameteri(GL_FRAMEBUFFER,GL_FRAMEBUFFER_DEFAULT_HEIGHT,gridWidth);
    glDrawBuffer(GL_NONE);
    glReadBuffer(GL_NONE);
    check(glCheckFramebufferStatus(GL_FRAMEBUFFER)==GL_FRAMEBUFFER_COMPLETE,"study grid");
    glViewport(0,0,gridWidth,gridWidth);
    glDisable(GL_DEPTH_TEST);
    glUseProgram(program=voxelProgram);
    for(auto& grid:studies) {
        glGenTextures(1,&grid.texture);
        glBindTexture(GL_TEXTURE_3D,grid.texture);
        glTexStorage3D(GL_TEXTURE_3D,7,GL_R8,gridWidth,gridWidth,gridDepth);
        glClearTexImage(grid.texture,0,GL_RED,GL_UNSIGNED_BYTE,nullptr);
        glTexParameteri(GL_TEXTURE_3D,GL_TEXTURE_MIN_FILTER,GL_LINEAR_MIPMAP_LINEAR);
        glTexParameteri(GL_TEXTURE_3D,GL_TEXTURE_MAG_FILTER,GL_LINEAR);
        for(auto axis:{GL_TEXTURE_WRAP_S,GL_TEXTURE_WRAP_T,GL_TEXTURE_WRAP_R})
            glTexParameteri(GL_TEXTURE_3D,axis,GL_CLAMP_TO_BORDER);
        glBindImageTexture(0,grid.texture,0,GL_TRUE,0,GL_WRITE_ONLY,GL_R8);
        vec("origin",grid.center);
        glUniform1f(un("cell"),grid.cell);
        for(auto& mesh:layers) {
            if(mesh.anim || door(mesh) || mesh.name=="SM_HP21_WardGlass" || mesh.name=="SM_ECGlass") continue;
            batch.clear();
            for(auto& obj:mesh.items) {
                Vec d=(obj.centre-grid.center).positive()-obj.half;
                if(max(d.x,d.y)>grid.cell*gridWidth*.5f || d.z>grid.cell*gridDepth*.5f)continue;
                batch.push_back(obj);
            }
            if(batch.empty())continue;
            glBindVertexArray(mesh.vao);
            glBindBuffer(GL_ARRAY_BUFFER,mesh.ib);
            glBufferData(GL_ARRAY_BUFFER,batch.size()*sizeof(Instance),batch.data(),GL_STREAM_DRAW);
            for(int axis=0;axis<3;axis++) {
                glUniform1i(un("axis"),axis);
                glDrawElementsInstanced(GL_TRIANGLES,mesh.n,GL_UNSIGNED_INT,nullptr,batch.size());
            }
        }
        glMemoryBarrier(GL_TEXTURE_UPDATE_BARRIER_BIT | GL_TEXTURE_FETCH_BARRIER_BIT);
        glGenerateMipmap(GL_TEXTURE_3D);
    }
    glBindFramebuffer(GL_FRAMEBUFFER,0);
    glDeleteFramebuffers(1,&target);
    glDeleteProgram(voxelProgram);
    check(!glGetError(),"study voxelization");
}
void bindStudies(){
    for(size_t j=0;j<size(studies);j++) {
        string subscript="["+to_string(j)+"]";
        int unit=4+j+(j>=10); // 14 is the courtyard mirror
        glActiveTexture(GL_TEXTURE0+unit);
        glBindTexture(GL_TEXTURE_3D,studies[j].texture);
        glUniform1i(un(("occupancy"+subscript).c_str()),unit);
        auto& g=studies[j];
        glUniform4f(un(("studyGrid"+subscript).c_str()),g.center.x,g.center.y,g.center.z,g.cell);
    }
}
