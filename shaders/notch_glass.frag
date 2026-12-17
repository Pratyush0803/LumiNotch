#include <flutter/runtime_effect.glsl>

uniform vec2 size;
uniform vec2 radii;
uniform vec2 pointer;
uniform float scale;
uniform sampler2D backdrop;
out vec4 fragColor;

// Interior distance and inward normal along the open, bezel-attached rim.
// The upper fillets are concave. The lower fillets are convex.
vec3 rim(vec2 p) {
  float side = p.x < size.x * .5 ? 1.0 : -1.0;
  float x = min(p.x, size.x-p.x);
  float w = min(radii.x, min(size.x * .25, size.y * .5));
  float r = min(radii.y, min(size.x * .5-w, size.y-w));
  if (p.y < w && x < w*2.0) {
    vec2 v = vec2(x,p.y-w);
    float d = max(length(v),.001);
    return vec3(d-w,side*v.x/d,v.y/d);
  }
  if (x < w+r && p.y > size.y-r) {
    vec2 v = vec2(w+r-x,size.y-r-p.y);
    float d = max(length(v),.001);
    return vec3(r-d,side*v.x/d,v.y/d);
  }
  if (x-w < size.y-p.y) return vec3(x-w,side,0.);
  return vec3(size.y-p.y,0.,-1.);
}

vec3 sampleScene(vec2 uv) {
  // Mirror the environment beyond the edges of the lens.
  vec2 pos = 1.0-abs(mod(uv,2.0)-1.0);
  return texture(backdrop,pos).rgb;
}

void main(){
  vec2 p = FlutterFragCoord().xy;
  vec3 edge = rim(p);
  float depth = max(0.,edge.x);
  float width = min(size.y*.42,16.*scale);
  float slope = 1.-smoothstep(0.,width,depth);
  vec3 normal = normalize(vec3(-edge.yz*slope,1.-.88*slope));
  vec2 uv = p/size;
  // Snell refraction through the curved face, with slight dispersion.
  vec3 ray = refract(vec3(0.,0.,-1.),normal,1./1.46);
  vec2 bend = ray.xy / max(.15,-ray.z) * width * 1.7 / size;
  vec2 base = (uv-.5)*.94+.5;
  vec3 transmitted = vec3(sampleScene(base+bend*1.04).r,
                          sampleScene(base+bend).g,
                          sampleScene(base+bend*.96).b);
  vec3 light = normalize(vec3((pointer-p)/size.y, .75));
  vec3 halfVector = normalize(light+vec3(0.,0.,1.));
  float glint = pow(max(dot(normal,halfVector),0.),36.);
  float fresnel = .04+.96*pow(1.-normal.z,5.);
  vec3 reflected = reflect(vec3(0.,0.,-1.),normal);
  float strip = smoothstep(.55,1.,abs(dot(reflected.xy,vec2(.64,-.77))));
  float line = 1.-smoothstep(0.,1.65*scale,depth);
  float lobe = pow(abs(dot(edge.yz,vec2(.77,-.638))),4.);
  float shine = (.28+.70*lobe)*line;
  float focus = exp(-pow(abs(depth/scale-2.3),2.)*.75);
  float highlight = pow(max(0.,dot(-edge.yz,light.xy)),3.);
  vec3 color = transmitted*(.92+.62*slope)+vec3(.014,.023,.041);
  color += vec3(.76,.88,1.)*(.24*fresnel+.16*strip+.10*glint+shine*.62);
  color += glint*slope*.38 + vec3(.76,.92,1.)*focus*(.12*lobe+.38*highlight);
  color += line*highlight*.24;
  fragColor = vec4(min(color,vec3(1.)),1.);
}
