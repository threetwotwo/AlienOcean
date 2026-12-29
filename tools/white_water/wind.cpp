// The storm wind over the computed wave, and the spray it tears off. Reads flip's frames; the air is solved on half the cells (no wind through water: the
// water's own speed at its surface), Smagorinsky-free MacCormack, SOR pressure. Spray parcels: born where the water is torn (air in it, free drops, or a sharp lip in a strong wind),
// each a cloud of drops of one radius, flown with the drops' real drag. Out: spray per frame (x y z in m, speed, radius, age, mass), for the picture and for the game's record.
#include <cstdio>
#include <cstdlib>
#include <cmath>
#include <vector>
#include <deque>
#include <string>
#include <algorithm>
#include <random>
#include <omp.h>
using namespace std; typedef vector<float> V; typedef vector<unsigned char> B;
int NX,NY,NZ,nx,ny,nz,F0=0,F1=100; float L=40,FPS=24,WIND=26,RATE=1,MASS=1,LEV=.22; int SLOTS=16384; string REC,TRK; string IN,OUT; int UP=2;   // the air box is UP times as high as the water's
inline int wr(int i,int n){return i<0?i+n:(i>=n?i-n:i);}
inline size_t id(int i,int j,int k){return ((size_t)j*nz+k)*nx+i;}
struct Fr{B phi,a; V u[3];}; Fr A,C;
bool load(int f,Fr&r){ char nm[300]; snprintf(nm,300,"%s/f%04d.bin",IN.c_str(),f); FILE*fp=fopen(nm,"rb"); if(!fp) return false; size_t N=(size_t)NX*NY*NZ,M=N/8; r.phi.resize(N); r.a.resize(N); size_t ok=fread(r.phi.data(),1,N,fp)+fread(r.a.data(),1,N,fp); vector<short> s(M); for(int c=0;c<3;c++){ok+=fread(s.data(),2,M,fp);r.u[c].resize(M);for(size_t i=0;i<M;i++)r.u[c][i]=s[i]*.001f;} fclose(fp); return ok==2*N+3*M; }
inline float P(const Fr&r,int i,int j,int k){ return k>=NZ?2.f:k<0?-2.f:r.phi[((size_t)wr(j,NY)*NZ+k)*NX+wr(i,NX)]/63.f-2; }
float phis(const Fr&r,float x,float y,float z){ x-=.5;y-=.5;z-=.5; int i=floorf(x),j=floorf(y),k=floorf(z); float fx=x-i,fy=y-j,fz=z-k,s=0; for(int d=0;d<8;d++) s+=((d&1)?fx:1-fx)*((d&2)?fy:1-fy)*((d&4)?fz:1-fz)*P(r,i+(d&1),j+((d>>1)&1),k+(d>>2)); return s; }
V U[3],T[3],p,kf; B sol; float h; 
inline float smp(const V&g,float x,float y,float z){ int i=floorf(x),j=floorf(y),k=floorf(z); float fx=x-i,fy=y-j,fz=z-k; if(k<0){k=0;fz=0;} if(k>nz-2){k=nz-2;fz=1;} i=((i%nx)+nx)%nx;j=((j%ny)+ny)%ny; int i1=wr(i+1,nx),j1=wr(j+1,ny);
  float a=g[id(i,j,k)]*(1-fx)+g[id(i1,j,k)]*fx,b=g[id(i,j1,k)]*(1-fx)+g[id(i1,j1,k)]*fx,c=g[id(i,j,k+1)]*(1-fx)+g[id(i1,j,k+1)]*fx,d=g[id(i,j1,k+1)]*(1-fx)+g[id(i1,j1,k+1)]*fx; return (a*(1-fy)+b*fy)*(1-fz)+(c*(1-fy)+d*fy)*fz; }
const float off[3][3]={{0,.5,.5},{.5,0,.5},{.5,.5,0}}; inline float vel(int c,const V&g,float x,float y,float z){return smp(g,x-off[c][0],y-off[c][1],z-off[c][2]);}
float wspeed(int c,int i,int j,int k){ return k<NZ/2? A.u[c][((size_t)j*(NZ/2)+k)*nx+i]/h : 0; }
void bounds(){ // on faces beside water: the water's speed
  #pragma omp parallel for
  for(int j=0;j<ny;j++)for(int k=0;k<nz;k++)for(int i=0;i<nx;i++){ size_t e=id(i,j,k); if(sol[e]||sol[id(wr(i-1,nx),j,k)]) U[0][e]=wspeed(0,i,j,k); if(sol[e]||sol[id(i,wr(j-1,ny),k)]) U[1][e]=wspeed(1,i,j,k); if(k==0||sol[e]||sol[e-nx]) U[2][e]=k?wspeed(2,i,j,k):0; } }
void solve(){ static V b; b.assign(p.size(),0);
  #pragma omp parallel for
  for(int j=0;j<ny;j++)for(int k=0;k<nz;k++)for(int i=0;i<nx;i++){size_t e=id(i,j,k); if(sol[e])continue; b[e]=-(U[0][id(wr(i+1,nx),j,k)]-U[0][e]+U[1][id(i,wr(j+1,ny),k)]-U[1][e]+(k<nz-1?U[2][e+nx]:0)-U[2][e]);}
  for(int it=0;it<70;it++) for(int col=0;col<2;col++)
    #pragma omp parallel for
    for(int j=0;j<ny;j++)for(int k=0;k<nz;k++)for(int i=(j+k+col)&1;i<nx;i+=2){size_t e=id(i,j,k); if(sol[e])continue; float s=0;int n=0; auto g=[&](size_t f){if(!sol[f]){s+=p[f];n++;}}; g(id(wr(i-1,nx),j,k));g(id(wr(i+1,nx),j,k));g(id(i,wr(j-1,ny),k));g(id(i,wr(j+1,ny),k)); if(k)g(e-nx); if(k<nz-1)g(e+nx); else n++; if(n) p[e]+=1.75f*((s+b[e])/n-p[e]); }
  #pragma omp parallel for
  for(int j=0;j<ny;j++)for(int k=0;k<nz;k++)for(int i=0;i<nx;i++){size_t e=id(i,j,k),x=id(wr(i-1,nx),j,k),y=id(i,wr(j-1,ny),k); if(!sol[e]&&!sol[x])U[0][e]-=p[e]-p[x]; if(!sol[e]&&!sol[y])U[1][e]-=p[e]-p[y]; if(k&&!sol[e]&&!sol[e-nx])U[2][e]-=p[e]-p[e-nx];} }
void advect(float dt){ V N1[3];
  for(int c=0;c<3;c++){ N1[c].resize(p.size());
    #pragma omp parallel for
    for(int j=0;j<ny;j++)for(int k=0;k<nz;k++)for(int i=0;i<nx;i++){ float x=i+off[c][0],y=j+off[c][1],z=k+off[c][2]; float a=vel(0,U[0],x,y,z),b=vel(1,U[1],x,y,z),d=vel(2,U[2],x,y,z); float mx=x-.5f*dt*a,my=y-.5f*dt*b,mz=z-.5f*dt*d; a=vel(0,U[0],mx,my,mz);b=vel(1,U[1],mx,my,mz);d=vel(2,U[2],mx,my,mz); N1[c][id(i,j,k)]=vel(c,U[c],x-dt*a,y-dt*b,z-dt*d); } }
  for(int c=0;c<3;c++){ T[c]=U[c]; V M(p.size());      // and the error of it taken back out (MacCormack), held within its neighbours
    #pragma omp parallel for
    for(int j=0;j<ny;j++)for(int k=0;k<nz;k++)for(int i=0;i<nx;i++){ size_t e=id(i,j,k); float x=i+off[c][0],y=j+off[c][1],z=k+off[c][2]; float a=vel(0,U[0],x,y,z),b=vel(1,U[1],x,y,z),d=vel(2,U[2],x,y,z); float back=vel(c,N1[c],x+dt*a,y+dt*b,z+dt*d); float v=N1[c][e]+.5f*(U[c][e]-back); float lo=1e9,hi=-1e9; float px=x-dt*a-off[c][0],py=y-dt*b-off[c][1],pz=z-dt*d-off[c][2]; int I=floorf(px),J=floorf(py),K=min(nz-2,max(0,(int)floorf(pz))); for(int q=0;q<8;q++){float s=U[c][id((((I+(q&1))%nx)+nx)%nx,(((J+((q>>1)&1))%ny)+ny)%ny,K+(q>>2))];lo=min(lo,s);hi=max(hi,s);} M[e]=min(hi,max(lo,v)); }
    T[c].swap(M); }
  const float top=1.7f*WIND/h; for(int c=0;c<3;c++){ for(auto&q:T[c]) q=min(top,max(-top,q)); U[c].swap(T[c]); } }      // (between torn scraps of water, a cell wide, the pressure cannot follow: no gust blows harder than the lip's own)
struct S{float x,y,z,u,v,w,r,age,m; }; struct X_{float lx,ly; int slot;}; vector<X_> xt; vector<S> sp; deque<int> freeS; float crest0=0,crestc=0,KEEP=1,SHADE=.5,COARSE=.55;
float vt(float r){ return r<4e-5?1.2e8f*r*r:(r<6e-4?8000.f*r:min(9.f,4.8f+5000.f*(r-6e-4f))); }   // m/s, a drop's fall
int main(int n,char**v){ for(int i=1;i+1<n;i+=2){string a=v[i];float f=atof(v[i+1]); if(a=="nx")NX=f;if(a=="ny")NY=f;if(a=="nz")NZ=f;if(a=="L")L=f;if(a=="wind")WIND=f;if(a=="f0")F0=f;if(a=="f1")F1=f;if(a=="fps")FPS=f;if(a=="rate")RATE=f;if(a=="mass")MASS=f;if(a=="keep")KEEP=f;if(a=="shade")SHADE=f;if(a=="coarse")COARSE=f;if(a=="c0")crest0=f;if(a=="cc")crestc=f;if(a=="slots")SLOTS=f;if(a=="lev")LEV=f;if(a=="rec")REC=v[i+1];if(a=="trk")TRK=v[i+1];if(a=="in")IN=v[i+1];if(a=="out")OUT=v[i+1];}
  nx=NX/2;ny=NY/2;nz=NZ/2*UP; h=L/nx; float H=L/NX; size_t N=(size_t)nx*ny*nz; for(int c=0;c<3;c++)U[c].assign(N,0); p.assign(N,0); sol.assign(N,0); if(!load(F0,A))return 1;
  mt19937 R(3); auto rnd=[&]{return uniform_real_distribution<float>(0,1)(R);}; float lev=0; for(int k=0;k<NZ;k++){double s=0;for(int j=0;j<NY;j+=4)for(int i=0;i<NX;i+=4)s+=P(A,i,j,k)<0; lev+=s/(NX*NY/16);} fprintf(stderr,"still level at cell %.1f\n",lev);
  auto U0=[&](float k){float z=max((k+.5f)*h-lev*H,.4f); return WIND*(.62f+.38f*min(1.f,logf(z/.02f)/logf(10/.02f)))/h;};
  for(int j=0;j<ny;j++)for(int k=0;k<nz;k++)for(int i=0;i<nx;i++)U[0][id(i,j,k)]=U0(k);
  auto solid=[&](){
    #pragma omp parallel for
    for(int j=0;j<ny;j++)for(int k=0;k<nz;k++)for(int i=0;i<nx;i++){int s=0;if(k<NZ/2)for(int d=0;d<8;d++)s+=P(A,2*i+(d&1),2*j+((d>>1)&1),2*k+(d>>2))<0; sol[id(i,j,k)]=s>=4;} };
  auto air=[&](float dt){ advect(dt); 
    #pragma omp parallel for
    for(int j=0;j<ny;j++)for(int k=0;k<nz;k++)for(int i=0;i<nx;i++){ float w=max(0.f,(k-nz*.55f)/(nz*.45f)); size_t e=id(i,j,k); if(!sol[e]) U[0][e]+=(U0(k)-U[0][e])*min(1.f,dt*(.25f+4*w)*(k*h>lev*H+2.f?1:0)); }      // the storm above pushes it on
    bounds(); solve(); bounds(); };
  solid(); for(int i=0;i<60;i++) air(.02f);      // let the wind find its way over the crest first
  for(int f=F0;f<=F1;f++){ if(!load(f,A))break; solid(); int sub=max(2,(int)ceilf(1.4f*WIND/h/FPS/3)); for(int s=0;s<sub;s++) air(1/FPS/sub);
    // births
    vector<S> born; float cell=H*H;
    for(int j=0;j<NY;j++)for(int i=0;i<NX;i++) for(int k=NZ-2;k>2;k--){ float a=P(A,i,j,k),b=P(A,i,j,k+1); if(!(a<0&&b>=0)) continue; size_t e=((size_t)j*NZ+k)*NX+i; float air_=A.a[e]/255.f;
        int I=i/2,J=j/2,K=k/2; size_t M=((size_t)J*(NZ/2)+K)*nx+I; float wu=A.u[0][M],wv=A.u[1][M],ww=A.u[2][M];
        float X=(i+.5f)/2,Y=(j+.5f)/2,Z=(k+2.5f)/2; float au=vel(0,U[0],X,Y,Z)*h,av=vel(1,U[1],X,Y,Z)*h,aw=vel(2,U[2],X,Y,Z)*h; float rel=sqrtf((au-wu)*(au-wu)+(av-wv)*(av-wv)+(aw-ww)*(aw-ww));
        float curv=0; for(int d=2;d<=4;d+=2) curv+=(P(A,i+d,j,k)+P(A,i-d,j,k)+P(A,i,j+d,k)+P(A,i,j-d,k)+P(A,i,j,k-d)); curv/=10; float sharp=min(1.f,max(0.f,(curv+.15f)/1.1f));      // how much air is round about: a lip has much
        bool loose=a>-.75f&&P(A,i,j,k-2)>0;      // a string or a drop, not the sea
        float tear=max(0.f,rel-9)/12; tear*=tear; float q=(tear*sharp*(.35f+.65f*min(1.f,air_*2.5f))*1.0f+ (loose?.35f:0.f)*min(1.f,.3f+air_) + .10f*max(0.f,air_-.35f)*tear)*RATE*30/FPS*cell/.0244f; int c=(int)q+(rnd()<q-(int)q); if(c>60)c=60;
        for(int t=0;t<c;t++){ S s; s.x=(i+rnd())*H;s.y=(j+rnd())*H;s.z=(k+.6f+rnd()*.9f)*H; float kick=1.2f+.05f*rel; s.u=wu+(rnd()-.5f)*kick+.12f*(au-wu);s.v=wv+(rnd()-.5f)*kick;s.w=max(ww,0.f)*.9f+rnd()*kick*.8f; float g=rnd(); s.r=loose&&g<COARSE?3e-4f+9e-4f*rnd()*rnd():(g<.8f?4e-5f+8e-5f*rnd():1.2e-4f+2e-4f*rnd()); s.age=0;s.m=MASS; born.push_back(s);} }
    sp.insert(sp.end(),born.begin(),born.end()); for(size_t i=0;i<born.size();i++) xt.push_back({0,0,-1});
    int ss=4; float dt=1/FPS/ss; for(int q=0;q<ss;q++){
      #pragma omp parallel for
      for(size_t i=0;i<sp.size();i++){ S&s=sp[i]; if(s.m<=0)continue; float X=s.x/h,Y=s.y/h,Z=s.z/h; if(Z>nz-2)Z=nz-2; float a[3]; for(int c=0;c<3;c++)a[c]=vel(c,U[c],X,Y,Z)*h; float V_=vt(s.r),tau=V_/9.81f; float ru=a[0]-s.u,rv=a[1]-s.v,rw=a[2]-s.w; float rel=sqrtf(ru*ru+rv*rv+rw*rw); if(s.r>3e-4f&&rel>V_) tau*=V_/rel; float e=1-expf(-dt/tau); s.u+=ru*e;s.v+=rv*e;s.w+=(rw-V_)*e; s.x+=s.u*dt;s.y+=s.v*dt;s.z+=s.w*dt; float gx=L*floorf(s.x/L); s.x-=gx; xt[i].lx+=gx; float LY=NY*H,gy=LY*floorf(s.y/LY); s.y-=gy; xt[i].ly+=gy; s.age+=dt; s.m*=expf(-dt/(s.r<3e-4f?1.7f:.9f)); if(s.z<NZ*H&&phis(A,s.x/H,s.y/H,s.z/H)<-.3f) s.m=0; if(s.age>7||s.m<.03f*MASS)s.m=0; } }
    { size_t o=0; for(size_t i=0;i<sp.size();i++) if(sp[i].m>0){sp[o]=sp[i];xt[o]=xt[i];o++;} else if(xt[i].slot>=0) freeS.push_back(xt[i].slot); sp.resize(o); xt.resize(o); }
    if(TRK.size()){ // the game's share: so many places, each a parcel's whole flight, then the next one's
      if(f==F0){ for(int i=SLOTS-1;i>=0;i--) freeS.push_back(i); }
      float xc=crest0+crestc*(f-F0); vector<short> row(SLOTS*4,0); vector<size_t> want; for(size_t i=0;i<sp.size();i++) if(xt[i].slot==-1) want.push_back(i); shuffle(want.begin(),want.end(),R);
      for(size_t i:want){ if(freeS.size()*3<(size_t)SLOTS*0+3||rnd()>min(KEEP,.55f*SLOTS/max(1.f,(float)sp.size()))){xt[i].slot=-2;continue;} xt[i].slot=freeS.front(); freeS.pop_front(); }
      // how deep each lies in the cloud: what flies over it, toward the sky, keeps the light off it
      const float gc=.4f; int gx=(int)ceilf(L/gc),gy=(int)ceilf(NY*H/gc),gz=(int)ceilf(NZ*H*2/gc); vector<float> G((size_t)gx*gy*gz,0); auto gi=[&](const S&s){return ((size_t)min(gz-1,max(0,(int)(s.z/gc)))*gy+min(gy-1,(int)(s.y/gc)))*gx+min(gx-1,(int)(s.x/gc));}; for(auto&s:sp) G[gi(s)]+=s.m/MASS*(s.r>3e-4f?1.f:.35f)/RATE; V near(sp.size()); for(size_t i=0;i<sp.size();i++){ int c=gi(sp[i]),X=c%gx,Y=c/gx%gy,Z=c/gx/gy; float q=0; for(int d=0;d<27;d++){int zz=Z+d/9-1; if(zz<0||zz>=gz)continue; q+=G[((size_t)zz*gy+wr(Y+d/3%3-1,gy))*gx+wr(X+d%3-1,gx)];} near[i]=min(1.f,.12f+q*RATE/7); } for(int k=gz-2;k>=0;k--)for(int j=0;j<gy;j++)for(int i=0;i<gx;i++){size_t e=((size_t)k*gy+j)*gx+i,u=e+(size_t)gx*gy; float s=.4f*G[u]; s+=.15f*(G[((size_t)(k+1)*gy+j)*gx+wr(i-1,gx)]+G[((size_t)(k+1)*gy+j)*gx+wr(i+1,gx)]+G[((size_t)(k+1)*gy+wr(j-1,gy))*gx+i]+G[((size_t)(k+1)*gy+wr(j+1,gy))*gx+i]); G[e]+=s; }
      for(size_t i=0;i<sp.size();i++) if(xt[i].slot>=0){ short*q=&row[xt[i].slot*4]; auto cl=[](float v){return (short)max(-32000.f,min(32000.f,v));}; float lx=sp[i].x+xt[i].lx-xc; if(f==F0||true){ while(xt[i].lx==0&&lx>L*.5f){xt[i].lx-=L;lx-=L;} while(xt[i].lx==0&&lx<-L*.5f){xt[i].lx+=L;lx+=L;} } q[0]=cl(lx*200);q[1]=cl((sp[i].y+xt[i].ly-NY*H*.5f)*200);q[2]=cl((sp[i].z-LEV*L)*200); bool big_=sp[i].r>3e-4f; float R_=big_?.12f+.22f*sp[i].age:.14f+.42f*powf(sp[i].age,.8f); int a_=(int)max(1.f,min(31.f,sp[i].m/MASS*31*near[i]))*8+(int)(7.99f*expf(-SHADE*G[gi(sp[i])])), r_=(int)min(127.f,R_*40); q[3]=(short)(unsigned short)((big_?32768:0)+r_*256+a_); }
      static FILE*tf=0; if(!tf){tf=fopen(TRK.c_str(),"wb");} fwrite(row.data(),2,row.size(),tf); if(f==F1)fclose(tf); }
    char nm[300]; snprintf(nm,300,"%s/s%04d.bin",OUT.c_str(),f); FILE*fp=fopen(nm,"wb"); fwrite(sp.data(),sizeof(S),sp.size(),fp); fclose(fp);
    if(f%8==0){ float mx=0; for(size_t i=0;i<N;i++)mx=max(mx,fabsf(U[0][i])); fprintf(stderr,"frame %d: %zu born, %zu fly, wind up to %.0f m/s\n",f,born.size(),sp.size(),mx*h); } }
}
