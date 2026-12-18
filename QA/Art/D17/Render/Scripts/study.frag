#version 450 core
layout(r8,binding=0) uniform writeonly image3D volume;
in vec3 grid;
void main(){
    // Use only the dominant projection, so a nearly edge-on triangle never draws a streak.
    vec3 dx=dFdx(grid), dy=dFdy(grid);
    if(max(dot(dx,dx),dot(dy,dy))>2.05)discard;
    ivec3 p=ivec3(floor(grid))+imageSize(volume)/2;
    if(all(greaterThanEqual(p,ivec3(0))) && all(lessThan(p,imageSize(volume))))
        imageStore(volume,p,vec4(1.));
}
