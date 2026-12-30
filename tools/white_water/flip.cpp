// White water as moving water: FLIP on a MAC grid, periodic along x and across y, free surface by ghost fluid, multigrid PCG.
// Event "wave": a third order Stokes wave too steep to stand (start as in Deike 2016, Mostert 2022), steeper in the middle of the crest than at its ends.
// Units: cells for place, cells/s for speed; L = length of the box along x in m. Every water parcel carries its air (a), so foam goes where its water goes.
#include <cstdio>
#include <cstdlib>
#include <cmath>
#include <vector>
#include <string>
#include <cstring>
#include <algorithm>
#include <random>
#include <omp.h>
using namespace std; typedef vector<float> V; typedef vector<unsigned char> B;
int NX=128,NY=96,NZ=56; float L=40,DEPTH=.25,EPS0=.36,EPS1=.56,TEND=9,FPS=20,FL=.985; string OUT="/tmp/wave"; int SEED=1;
size_t N;
inline int wx(int i){return i<0?i+NX:(i>=NX?i-NX:i);}
inline int wy(int j){return j<0?j+NY:(j>=NY?j-NY:j);}
inline size_t id(int i,int j,int k){return ((size_t)j*NZ+k)*NX+i;}
struct P{float x,y,z,u,v,w,a,age;};
vector<P> p,q; V U[3],O[3],W[3],phi; vector<int> cnt,start_;
template<class F> void slabs(F f){ int S=NY/4; for(int c=0;c<2;c++){
  #pragma omp parallel for schedule(dynamic,1)
  for(int s=c;s<S;s+=2) f(s*4,s*4+4);} }      // NY a multiple of 8
int cellOf(const P&t){return id(min(NX-1,max(0,(int)t.x)),min(NY-1,max(0,(int)t.y)),min(NZ-1,max(0,(int)t.z)));}
void sortp(){
  size_t n=p.size(); vector<int> c(n); cnt.assign(N+1,0);
  #pragma omp parallel for
  for(size_t i=0;i<n;i++) c[i]=cellOf(p[i]);
  for(size_t i=0;i<n;i++) cnt[c[i]]++;
  start_.assign(N+1,0); for(size_t i=0;i<N;i++) start_[i+1]=start_[i]+cnt[i];
  q.resize(n); vector<int> h(start_.begin(),start_.end()-1); for(size_t i=0;i<n;i++) q[h[c[i]]++]=p[i]; p.swap(q);
}
const float off[3][3]={{0,.5,.5},{.5,0,.5},{.5,.5,0}};
inline float samp(const V&g,float x,float y,float z){
  int i=floorf(x),j=floorf(y),k=floorf(z); float fx=x-i,fy=y-j,fz=z-k; if(k<0){k=0;fz=0;} if(k>NZ-2){k=NZ-2;fz=1;}
  i=wx(i);j=wy(j); int i1=wx(i+1),j1=wy(j+1);
  float a=g[id(i,j,k)]*(1-fx)+g[id(i1,j,k)]*fx,b=g[id(i,j1,k)]*(1-fx)+g[id(i1,j1,k)]*fx,c=g[id(i,j,k+1)]*(1-fx)+g[id(i1,j,k+1)]*fx,d=g[id(i,j1,k+1)]*(1-fx)+g[id(i1,j1,k+1)]*fx;
  return (a*(1-fy)+b*fy)*(1-fz)+(c*(1-fy)+d*fy)*fz;
}
inline float vel(int c,const V&g,float x,float y,float z){return samp(g,x-off[c][0],y-off[c][1],z-off[c][2]);}
void p2g(){
  for(int c=0;c<3;c++){
    fill(U[c].begin(),U[c].end(),0.f); fill(W[c].begin(),W[c].end(),0.f);
    slabs([&](int j0,int j1){
      size_t m0=start_[id(0,j0,0)], m1=j1<NY?start_[id(0,j1,0)]:p.size();
      for(size_t m=m0;m<m1;m++){ const P&t=p[m]; float x=t.x-off[c][0],y=t.y-off[c][1],z=t.z-off[c][2]; int i=floorf(x),j=floorf(y),k=floorf(z); float fx=x-i,fy=y-j,fz=z-k,s=c==0?t.u:c==1?t.v:t.w;
        for(int d=0;d<8;d++){ int kk=k+(d>>2); if(kk<0||kk>=NZ) continue; float w=((d&1)?fx:1-fx)*((d&2)?fy:1-fy)*((d&4)?fz:1-fz); size_t e=id(wx(i+(d&1)),wy(j+((d>>1)&1)),kk); U[c][e]+=w*s; W[c][e]+=w; } }
    });
    #pragma omp parallel for
    for(size_t i=0;i<N;i++) if(W[c][i]>1e-4f) U[c][i]/=W[c][i]; else {U[c][i]=0;W[c][i]=0;}
  }
}
void extrap(){
  #pragma omp parallel for
  for(int c=0;c<3;c++){ B s(N); for(size_t i=0;i<N;i++) s[i]=W[c][i]>0; V&u=U[c];
    for(int it=0;it<4;it++){ B s2=s;
      for(int j=0;j<NY;j++)for(int k=0;k<NZ;k++)for(int i=0;i<NX;i++){ size_t e=id(i,j,k); if(s[e]) continue; float a=0;int n=0; auto g=[&](size_t f){if(s[f]){a+=u[f];n++;}};
        g(id(wx(i-1),j,k));g(id(wx(i+1),j,k));g(id(i,wy(j-1),k));g(id(i,wy(j+1),k)); if(k)g(id(i,j,k-1)); if(k<NZ-1)g(id(i,j,k+1)); if(n){u[e]=a/n;s2[e]=1;} }
      s.swap(s2); } }
}
void levelset(){
  fill(phi.begin(),phi.end(),2.f); const float R=.62f; B nr(N,0);
  #pragma omp parallel for
  for(int j=0;j<NY;j++)for(int k=0;k<NZ;k++)for(int i=0;i<NX;i++){ if(!cnt[id(i,j,k)]) continue; bool n=false;
    for(int d=1;d<=2&&!n;d++) n=!cnt[id(wx(i-d),j,k)]||!cnt[id(wx(i+d),j,k)]||!cnt[id(i,wy(j-d),k)]||!cnt[id(i,wy(j+d),k)]||(k+d<NZ&&!cnt[id(i,j,k+d)])||(k-d>=0&&!cnt[id(i,j,k-d)]);
    nr[id(i,j,k)]=n?1:2; }
  slabs([&](int j0,int j1){ for(int j=j0;j<j1;j++)for(int k=0;k<NZ;k++)for(int i=0;i<NX;i++){ size_t e=id(i,j,k); if(nr[e]==2){phi[e]=min(phi[e],-1.f);continue;} if(!nr[e]) continue;
    for(int m=start_[e];m<start_[e+1];m++){ const P&t=p[m]; for(int c=-1;c<=1;c++)for(int b=-1;b<=1;b++)for(int a=-1;a<=1;a++){ int kk=k+b; if(kk<0||kk>=NZ) continue; float dx=i+a+.5f-t.x,dy=j+c+.5f-t.y,dz=kk+.5f-t.z,r=sqrtf(dx*dx+dy*dy+dz*dz)-R; size_t f=id(wx(i+a),wy(j+c),kk); if(r<phi[f]) phi[f]=r; } } } });
}
// ---- pressure
struct Lv{int nx,ny,nz; B f; V d,x,b,r; size_t n;};
vector<Lv> mg;
template<class F> void each(Lv&l,F f){
  #pragma omp parallel for
  for(int j=0;j<l.ny;j++){ size_t jm=(j?j-1:l.ny-1),jp=(j<l.ny-1?j+1:0); for(int k=0;k<l.nz;k++){ size_t row=((size_t)j*l.nz+k)*l.nx; for(int i=0;i<l.nx;i++){ size_t e=row+i; if(!l.f[e]) continue;
    f(e,row+(i?i-1:l.nx-1),row+(i<l.nx-1?i+1:0),(jm*l.nz+k)*l.nx+i,(jp*l.nz+k)*l.nx+i,k?e-l.nx:e,k<l.nz-1?e+l.nx:e,k,(i+j+k)&1); } } } }
inline float around(const Lv&l,const V&x,size_t a,size_t b,size_t c,size_t d,size_t f,size_t g,int k){ float s=0; if(l.f[a])s+=x[a]; if(l.f[b])s+=x[b]; if(l.f[c])s+=x[c]; if(l.f[d])s+=x[d]; if(k>0&&l.f[f])s+=x[f]; if(k<l.nz-1&&l.f[g])s+=x[g]; return s; }
void build(){
  mg.clear(); Lv l; l.nx=NX;l.ny=NY;l.nz=NZ;l.n=N;l.f.resize(N);l.d.assign(N,0); for(size_t i=0;i<N;i++) l.f[i]=phi[i]<0; mg.push_back(l);
  { Lv&g=mg[0]; each(g,[&](size_t e,size_t a,size_t b,size_t c,size_t d,size_t f,size_t h,int k,int){ float s=0; auto t=[&](size_t o){ if(g.f[o]) s+=1; else s+=1/max(phi[e]/(phi[e]-phi[o]),.08f); }; t(a);t(b);t(c);t(d); if(k>0)t(f); if(k<NZ-1)t(h); else s+=1; g.d[e]=1/s; }); }
  while(mg.size()<5&&mg.back().nx%2==0&&mg.back().ny%2==0&&mg.back().nz%2==0){ const Lv&o=mg.back(); Lv m; m.nx=o.nx/2;m.ny=o.ny/2;m.nz=o.nz/2;m.n=(size_t)m.nx*m.ny*m.nz;m.f.assign(m.n,0);m.d.assign(m.n,0);
    for(int j=0;j<m.ny;j++)for(int k=0;k<m.nz;k++)for(int i=0;i<m.nx;i++){ int s=0; for(int d=0;d<8;d++) s+=o.f[((size_t)(2*j+((d>>1)&1))*o.nz+2*k+(d>>2))*o.nx+2*i+(d&1)]; m.f[((size_t)j*m.nz+k)*m.nx+i]=s>=4; }
    each(m,[&](size_t e,size_t,size_t,size_t,size_t,size_t,size_t,int k,int){m.d[e]=1.f/(k>0?6:5);}); mg.push_back(m); }
  for(auto&m:mg){m.x.assign(m.n,0);m.b.assign(m.n,0);m.r.assign(m.n,0);}
}
void gs(Lv&l,int col){ each(l,[&](size_t e,size_t a,size_t b,size_t c,size_t d,size_t f,size_t g,int k,int o){ if(o==col) l.x[e]=l.d[e]*(l.b[e]+around(l,l.x,a,b,c,d,f,g,k)); }); }
void vc(size_t n){
  Lv&l=mg[n]; fill(l.x.begin(),l.x.end(),0.f); if(n==mg.size()-1){ for(int i=0;i<30;i++){gs(l,0);gs(l,1);} for(int i=0;i<30;i++){gs(l,1);gs(l,0);} return; }
  gs(l,0);gs(l,1);gs(l,0);gs(l,1); fill(l.r.begin(),l.r.end(),0.f); each(l,[&](size_t e,size_t a,size_t b,size_t c,size_t d,size_t f,size_t g,int k,int){ l.r[e]=l.b[e]-l.x[e]/l.d[e]+around(l,l.x,a,b,c,d,f,g,k); });
  Lv&m=mg[n+1];
  #pragma omp parallel for
  for(int j=0;j<m.ny;j++)for(int k=0;k<m.nz;k++)for(int i=0;i<m.nx;i++){ float s=0; for(int d=0;d<8;d++) s+=l.r[((size_t)(2*j+((d>>1)&1))*l.nz+2*k+(d>>2))*l.nx+2*i+(d&1)]; m.b[((size_t)j*m.nz+k)*m.nx+i]=s*.5f; }
  vc(n+1);
  #pragma omp parallel for
  for(int j=0;j<l.ny;j++)for(int k=0;k<l.nz;k++)for(int i=0;i<l.nx;i++){ size_t e=((size_t)j*l.nz+k)*l.nx+i,f=((size_t)(j/2)*m.nz+k/2)*m.nx+i/2; if(l.f[e]&&m.f[f]) l.x[e]+=m.x[f]; }
  gs(l,1);gs(l,0);gs(l,1);gs(l,0);
}
double dot(const V&a,const V&b){ double s=0;
  #pragma omp parallel for reduction(+:s)
  for(size_t i=0;i<a.size();i++) s+=(double)a[i]*b[i];
  return s; }
V pr,rhs,s_,As,r_; int its=0;
void solve(){
  Lv&l=mg[0]; fill(pr.begin(),pr.end(),0.f); r_=rhs; double r0=sqrt(dot(r_,r_)); its=0; if(r0<1e-9) return; l.b=r_; vc(0); s_=l.x; double rz=dot(r_,l.x);
  for(;its<80;its++){ fill(As.begin(),As.end(),0.f); each(l,[&](size_t e,size_t a,size_t b,size_t c,size_t d,size_t f,size_t g,int k,int){ As[e]=s_[e]/l.d[e]-around(l,s_,a,b,c,d,f,g,k); }); double al=rz/dot(s_,As);
    #pragma omp parallel for
    for(size_t i=0;i<N;i++){pr[i]+=al*s_[i];r_[i]-=al*As[i];}
    if(sqrt(dot(r_,r_))<1e-4*r0) break; l.b=r_; vc(0); double n=dot(r_,l.x),be=n/rz; rz=n;
    #pragma omp parallel for
    for(size_t i=0;i<N;i++) s_[i]=l.x[i]+be*s_[i]; }
}
float dt;
// A body in the water (event "fall": it drops in; BODY half axes m, along x, y, z). It is water that moves as one: its cells take part in the pressure, its speed is given back to it, so it shoves aside just what it holds
struct Body{bool on=false; float r[3]={.6f,.32f,.32f},c[3]={0,0,0},v[3]={0,0,0};} bd;
// a ship's fore body (event "bow"): sharp stem, sides that lean out toward the deck; r = half length, half beam at the deck, half depth
bool HULL=false; inline float hdist(float x,float y,float z){ float X=fabsf(x)/bd.r[0],h=min(1.f,max(0.f,(z+bd.r[2])/(2*bd.r[2]))),lx=1-.10f*(1-h)*(x>0),b=bd.r[1]*max(-.3f,1-powf(X/lx,2.2f))*(.38f+.62f*sqrtf(h)); return max((fabsf(y)-b)*.9f,fabsf(z)-bd.r[2]); }
inline float bdist(float x,float y,float z,float*n=0){ if(HULL){ float a=x-bd.c[0],b=y-bd.c[1],c=z-bd.c[2],d0=hdist(a,b,c); if(n){n[0]=hdist(a+.5f,b,c)-hdist(a-.5f,b,c);n[1]=hdist(a,b+.5f,c)-hdist(a,b-.5f,c);n[2]=hdist(a,b,c+.5f)-hdist(a,b,c-.5f);float l=sqrtf(max(1e-9f,n[0]*n[0]+n[1]*n[1]+n[2]*n[2]));for(int i=0;i<3;i++)n[i]/=l;} return d0; } float d[3]={x-bd.c[0],y-bd.c[1],z-bd.c[2]},q=0; for(int i=0;i<3;i++)q+=d[i]*d[i]/(bd.r[i]*bd.r[i]); q=sqrtf(max(q,1e-6f)); if(n){float l=0;for(int i=0;i<3;i++){n[i]=d[i]/(bd.r[i]*bd.r[i]);l+=n[i]*n[i];}l=sqrtf(max(l,1e-9f));for(int i=0;i<3;i++)n[i]/=l;} return (q-1)*min(bd.r[0],min(bd.r[1],bd.r[2])); }
void hold(){ if(!bd.on)return; int lo[3],hi[3]; for(int i=0;i<3;i++){lo[i]=max(1,(int)(bd.c[i]-bd.r[i])-1);hi[i]=min((i==0?NX:i==1?NY:NZ)-2,(int)(bd.c[i]+bd.r[i])+2);} for(int j=lo[1];j<=hi[1];j++)for(int k=lo[2];k<=hi[2];k++)for(int i=lo[0];i<=hi[0];i++){ size_t e=id(i,j,k); for(int c=0;c<3;c++) if(bdist(i+off[c][0],j+off[c][1],k+off[c][2])<0){U[c][e]=bd.v[c];W[c][e]=1;} if(bdist(i+.5f,j+.5f,k+.5f)<0) phi[e]=-.98f; } }
void project(){
  build(); fill(rhs.begin(),rhs.end(),0.f); Lv&g=mg[0];
  each(g,[&](size_t e,size_t a,size_t b,size_t c,size_t d,size_t f,size_t h,int k,int){ rhs[e]=-(U[0][b]-U[0][e]+U[1][d]-U[1][e]+(k<NZ-1?U[2][h]:0)-(k?U[2][e]:0)); if(phi[e]<=-.99f) rhs[e]+=min(.4f,max(-.2f,(cnt[e]-8)*.012f))/max(dt,.01f)*.12f; });
  solve();
  #pragma omp parallel for
  for(int j=0;j<NY;j++)for(int k=0;k<NZ;k++)for(int i=0;i<NX;i++){ size_t e=id(i,j,k);
    auto gr=[&](size_t o,V&u,V&w){ bool a=g.f[e],b=g.f[o]; if(!a&&!b){w[e]=0;u[e]=0;return;} float pe=a?pr[e]:0,po=b?pr[o]:0;
      if(a&&!b) po=pr[e]*(1-1/max(phi[e]/(phi[e]-phi[o]),.08f)); if(b&&!a) pe=pr[o]*(1-1/max(phi[o]/(phi[o]-phi[e]),.08f)); u[e]-=pe-po; w[e]=1; };
    gr(id(wx(i-1),j,k),U[0],W[0]); gr(id(i,wy(j-1),k),U[1],W[1]); if(k) gr(e-NX,U[2],W[2]); else {U[2][e]=0;W[2][e]=1;} }
}
int main(int n,char**v){ float BOWV=0,HEAVE=3,PER=5,FALLV=0,SLANT=0,RIP=1,LONG=0;
  for(int i=1;i+1<n;i+=2){ string a=v[i]; float f=atof(v[i+1]); if(a=="nx")NX=f; if(a=="ny")NY=f; if(a=="nz")NZ=f; if(a=="L")L=f; if(a=="e0")EPS0=f; if(a=="e1")EPS1=f; if(a=="t")TEND=f; if(a=="fps")FPS=f; if(a=="depth")DEPTH=f; if(a=="seed")SEED=f; if(a=="out")OUT=v[i+1]; if(a=="fall"){bd.on=true;FALLV=f;} if(a=="bx")bd.r[0]=f; if(a=="by")bd.r[1]=f; if(a=="bz")bd.r[2]=f; if(a=="bow"){bd.on=HULL=true;BOWV=f;} if(a=="heave")HEAVE=f; if(a=="per")PER=f; if(a=="slant")SLANT=f; if(a=="rip")RIP=f; if(a=="lng")LONG=f; }
  N=(size_t)NX*NY*NZ; float h=L/NX,g=9.81/h,k=2*M_PI/NX,lev=DEPTH*NX; for(int c=0;c<3;c++){U[c].assign(N,0);W[c].assign(N,0);} phi.assign(N,2);pr=rhs=s_=As=r_=V(N,0);
  mt19937 R(SEED); uniform_real_distribution<float> ru(0,1); struct M{float kx,ky,ph,a;}; vector<M> md;
  for(int m=0;m<60;m++){ int a=(int)(ru(R)*17)-3,b=(int)(ru(R)*17)-8; float K=hypot(a,b*(float)NX/NY); float f1=ru(R),f2=ru(R); if(K<2.5) continue; md.push_back({(float)(2*M_PI*a/NX),(float)(2*M_PI*b/NY),(float)(6.283*f1),(float)(RIP*NX*.0032*(.5+f2)/pow(K,1.15))}); }      // the small seas that ride on it
  // lng 1: a long crest, in a box twice as wide as the wave is long: steep over two thirds of its length, not all of it at once, so it breaks here first and runs along from there (one narrow hump alone looks like a cone)
  auto E=[&](float y){ float s=2*M_PI*(y/NY-.5),b=.5+.5*cos(s); if(LONG>0){ b=min(1.f,max(0.f,(cosf(s)+.72f)/1.15f)); b=b*b*(3-2*b); return EPS0+(EPS1-EPS0)*b*(1-.30f*LONG*(.5f+.5f*cosf(3*s+1.1f+SEED))-.10f*LONG*(.5f+.5f*cosf(7*s+2.f*SEED))); } return EPS0+(EPS1-EPS0)*(b*b*(3-2*b)); };
  auto Ph=[&](float y){ float s=2*M_PI*(y/NY-.5); if(LONG>0) return .55f*(1-cosf(s))+.16f*sinf(2*s+SEED)+.07f*sinf(5*s+2*SEED); return .30f*(1-cosf(s))+.10f*sinf(2*s+1); };
  auto eta=[&](float x,float y){ float e=E(y),t=k*x-M_PI+Ph(y); float r=lev+e/k*(cos(t)+.5*e*cos(2*t)+.375*e*e*cos(3*t)); for(auto&m:md) r+=m.a*cos(m.kx*x+m.ky*y+m.ph); return r; };
  #pragma omp parallel
  { mt19937 r(SEED+77*omp_get_thread_num()+1); vector<P> l;
    #pragma omp for schedule(static)
    for(int j=0;j<NY;j++)for(int i=0;i<NX;i++){ float et[4]; for(int d=0;d<4;d++) et[d]=eta(i+(d&1)*.5+.25,j+(d>>1)*.5+.25);
      for(int kk=0;kk<NZ;kk++)for(int d=0;d<8;d++){ P t; t.x=i+((d&1)+ru(r))*.5f;t.y=j+(((d>>1)&1)+ru(r))*.5f;t.z=kk+((d>>2)+ru(r))*.5f; float ez=et[d&3]; if(t.z>ez-.3) continue;
        float e=E(t.y),th=k*t.x-M_PI+Ph(t.y),om=sqrt(g*k*(1+e*e)),z=t.z-lev,s=e/k*om*exp(k*z); t.u=s*cos(th);t.w=s*sin(th);t.v=0;
        if(ez-t.z<NX*.3) for(auto&m:md){ float K=hypot(m.kx,m.ky),o=sqrt(g*K),f=m.a*o*exp(K*min(t.z-ez,0.f)),a=m.kx*t.x+m.ky*t.y+m.ph,c=cos(a); t.u+=f*c*m.kx/K;t.v+=f*c*m.ky/K;t.w+=f*sin(a); }
        t.a=0;t.age=0;l.push_back(t); } }
    #pragma omp critical
    p.insert(p.end(),l.begin(),l.end()); }
  fprintf(stderr,"%zu parcels, cell %.3f m, period %.2f s, height %.1f m\n",p.size(),h,2*M_PI/sqrt(g*k),2*EPS1/k*h);
  if(bd.on){ for(int i=0;i<3;i++)bd.r[i]/=h; bd.c[0]=NX*.5f-SLANT*.2f/h;bd.c[1]=NY*.5f;bd.c[2]=lev+bd.r[2]+2+FALLV*.1f/h; bd.v[2]=-FALLV/h; bd.v[0]=SLANT/h; if(HULL){bd.c[0]=NX*.42f;bd.v[0]=0;bd.v[2]=0; for(auto&q_:p)q_.u-=BOWV/h;} /* seen from the ship: the sea runs past */ }
  float t=0,tl=sqrtf(40/L); int fr=0,st=0; double w0=omp_get_wtime(); dt=.01;
  while(t<TEND){
    sortp(); float mx=1;
    #pragma omp parallel for reduction(max:mx)
    for(size_t i=0;i<p.size();i++) mx=max(mx,max(fabsf(p[i].u),max(fabsf(p[i].v),fabsf(p[i].w))));
    dt=min(.05f/tl,2.5f/mx); bool save=false; float due=fr/FPS; if(t+dt>=due-1e-5f){dt=max(due-t,1e-4f);save=true;}
    if(HULL){ float w_=2*M_PI/PER,z1=lev+bd.r[2]*.25f+HEAVE/h*cosf(w_*(t+dt)); bd.v[2]=(z1-bd.c[2])/dt; if(st==0){bd.c[2]=z1;bd.v[2]=0;} else bd.c[2]=z1; } else if(bd.on){ float wet=min(1.f,max(0.f,(lev-(bd.c[2]-bd.r[2]))/(2*bd.r[2]))),sp=sqrtf(bd.v[0]*bd.v[0]+bd.v[2]*bd.v[2]),dr=wet*.55f*sp/(2.67f*bd.r[2]); bd.v[2]-=g*dt*(1-wet*.98f); for(int i=0;i<3;i++){bd.v[i]/=1+dr*dt;bd.c[i]+=dt*bd.v[i];} bd.c[2]=max(bd.c[2],bd.r[2]+2); }
    p2g(); levelset(); V phiS=phi; for(int c=0;c<3;c++) O[c]=U[c];
    { V keep[3]={W[0],W[1],W[2]}; extrap(); for(int c=0;c<3;c++){O[c]=U[c];} for(int c=0;c<3;c++)W[c]=keep[c]; }
    for(size_t i=0;i<N;i++) U[2][i]-=g*dt;
    for(int j=0;j<NY;j++)for(int i=0;i<NX;i++) U[2][id(i,j,0)]=0;
    for(int q=0;q<(bd.on?3:1);q++){ hold(); project(); } hold(); extrap(); phi=phiS;
    #pragma omp parallel for schedule(static)
    for(size_t i=0;i<p.size();i++){ P&s=p[i]; size_t e=cellOf(s); float nn[3],o[3]; for(int c=0;c<3;c++){nn[c]=vel(c,U[c],s.x,s.y,s.z);o[c]=vel(c,O[c],s.x,s.y,s.z);}
      int ci=min(NX-1,(int)s.x),cj=min(NY-1,(int)s.y),ck=min(NZ-2,(int)s.z),nb=0; for(int d=-1;d<=1;d++)for(int b=-1;b<=1;b++)for(int a=-1;a<=1;a++) if(ck+d>=0) nb+=cnt[id(wx(ci+a),wy(cj+b),ck+d)]; bool lone=nb<24;      // a drop on its own flies free
      float rel=sqrtf((s.u-o[0])*(s.u-o[0])+(s.v-o[1])*(s.v-o[1])+(s.w-o[2])*(s.w-o[2]))*h*tl, d=samp(phi,s.x-.5f,s.y-.5f,s.z-.5f);
      if(lone){ s.w-=g*dt; s.a=min(1.f,s.a+2*dt*tl); } else { s.u=nn[0]+FL*(s.u-o[0]);s.v=nn[1]+FL*(s.v-o[1]);s.w=nn[2]+FL*(s.w-o[2]); if(d>-1.3f) s.a=min(1.f,s.a+max(0.f,rel-1.f)*1.6f*dt*tl); }      // water that falls into water takes air with it
      if(HULL&&s.x>NX*.86f){ float w_=min(1.f,dt*6*(s.x/NX-.86f)/.14f); s.u+=(-BOWV/h-s.u)*w_;s.v-=s.v*w_;s.w-=s.w*w_;s.a-=s.a*w_; }      // the sea ahead of the ship is a fresh one, not its own wake come round
      float ux=nn[0],uy=nn[1],uz=nn[2];
      if(!lone){ float a=s.x+.5f*dt*ux,b=s.y+.5f*dt*uy,c=min(max(s.z+.5f*dt*uz,.01f),NZ-.02f); a-=NX*floorf(a/NX);b-=NY*floorf(b/NY); ux=vel(0,U[0],a,b,c);uy=vel(1,U[1],a,b,c);uz=vel(2,U[2],a,b,c); } else {ux=s.u;uy=s.v;uz=s.w;}
      if(bd.on){ float nn_[3],D=bdist(s.x,s.y,s.z,nn_); if(D<0){ D=max(D,-1.5f); s.x-=nn_[0]*D;s.y-=nn_[1]*D;s.z-=nn_[2]*D; float vn=(s.u-bd.v[0])*nn_[0]+(s.v-bd.v[1])*nn_[1]+(s.w-bd.v[2])*nn_[2]; if(vn<0){s.u-=vn*nn_[0];s.v-=vn*nn_[1];s.w-=vn*nn_[2];} ux=s.u;uy=s.v;uz=s.w; } }
      s.x+=dt*ux;s.y+=dt*uy;s.z+=dt*uz; s.x-=NX*floorf(s.x/NX);s.y-=NY*floorf(s.y/NY); if(s.x>=NX)s.x=0; if(s.y>=NY)s.y=0; if(s.z<.01f){s.z=.01f;if(s.w<0)s.w=0;} if(s.z>NZ-1.02f){s.z=NZ-1.02f;if(s.w>0)s.w=0;} }
    t+=dt; st++;
    if(save){ V a(N,0),c(N,0); for(auto&s:p){size_t e=cellOf(s);a[e]+=s.a;c[e]+=1;} char nm[300]; snprintf(nm,300,"%s/f%04d.bin",OUT.c_str(),fr); FILE*f=fopen(nm,"wb"); B o(N*2);
      for(size_t i=0;i<N;i++){o[i]=(unsigned char)min(255.f,max(0.f,(phi[i]+2)*63.f));o[N+i]=c[i]>0?(unsigned char)min(255.f,a[i]/c[i]*255.f):0;} fwrite(o.data(),1,N*2,f);
      for(int cc=0;cc<3;cc++){ vector<short> s; for(int j=0;j<NY;j+=2)for(int kk=0;kk<NZ;kk+=2)for(int i=0;i<NX;i+=2) s.push_back((short)min(32000.f,max(-32000.f,vel(cc,U[cc],i+1,j+1,kk+1)*h*1000))); fwrite(s.data(),2,s.size(),f); } fclose(f);
      if(fr%10==0) fprintf(stderr,"frame %d t %.2f steps %d its %d fastest %.1f m/s, %.0f s\n",fr,t,st,its,mx*h,omp_get_wtime()-w0); fr++; }
  }
}
