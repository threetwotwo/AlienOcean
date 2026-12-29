// A computed wave made small for the game. For each picture and each row across the crest the water's outline is walked from trough to trough (it may fold over: that is what a height map cannot hold)
// and laid on S points, evenly along its length. The window runs with the crest (speed c). Out: rec.bin = header, then per picture S x R of (dx, dz, foam) as half-size numbers.
#include <cstdio>
#include <cstdlib>
#include <cmath>
#include <vector>
#include <string>
#include <algorithm>
#include <omp.h>
using namespace std; typedef vector<float> V;
int main(int n,char**v){ int NX=128,NY=96,NZ=48,F0=0,F1=99,S=256,R=96,blur=2; float L=40,FPS=20,lev=.22; string in,out; float STILL=0;
  for(int i=1;i+1<n;i+=2){string a=v[i];float f=atof(v[i+1]);if(a=="nx")NX=f;if(a=="ny")NY=f;if(a=="nz")NZ=f;if(a=="f0")F0=f;if(a=="f1")F1=f;if(a=="S")S=f;if(a=="R")R=f;if(a=="L")L=f;if(a=="fps")FPS=f;if(a=="lev")lev=f;if(a=="blur")blur=f;if(a=="still")STILL=f;if(a=="in")in=v[i+1];if(a=="out")out=v[i+1];}
  float H=L/NX; size_t N=(size_t)NX*NY*NZ; vector<unsigned char> ph(N),ar(N); V g(N),a(N),t(N); int nf=F1-F0+1; vector<V> hh(nf,V(NX*NY)); vector<vector<short>> O(nf);
  auto rd=[&](int f){ char nm[300]; snprintf(nm,300,"%s/f%04d.bin",in.c_str(),f); FILE*fp=fopen(nm,"rb"); if(!fp)return false; bool ok=fread(ph.data(),1,N,fp)+fread(ar.data(),1,N,fp)==2*N; fclose(fp); return ok; };
  // how fast the crest runs: the first wave of its length, picture by picture
  vector<double> pos; double last=0; for(int f=F0;f<=F1;f++){ if(!rd(f)){nf=f-F0;break;} double c=0,s=0; for(int i=0;i<NX;i++){double q=0;for(int j=0;j<NY;j++)for(int k=0;k<NZ;k++)q+=ph[((size_t)j*NZ+k)*NX+i]<126; q/=NY; c+=q*cos(2*M_PI*(i+.5)/NX);s+=q*sin(2*M_PI*(i+.5)/NX);} double p=atan2(s,c)/(2*M_PI)*L; while(p<last-L/2)p+=L; last=p; pos.push_back(p); }
  double sx=0,sy=0,sxx=0,sxy=0; for(int i=0;i<nf;i++){sx+=i;sy+=pos[i];sxx+=i*(double)i;sxy+=i*pos[i];} double c=(nf*sxy-sx*sy)/(nf*sxx-sx*sx),x0=(sy-c*sx)/nf; if(STILL>0){c=0;x0=L/2;} fprintf(stderr,"%d pictures, crest runs %.2f m/s, starts at %.1f m\n",nf,c*FPS,x0);
  long lost=0; float zmin=1e9,zmax=-1e9;
  for(int f=0;f<nf;f++){ rd(F0+f); for(size_t i=0;i<N;i++){g[i]=ph[i]/63.f-2;a[i]=ar[i]/255.f;} V raw=g; auto bl=[&](V&q,int it){for(int r=0;r<it;r++)for(int ax=0;ax<3;ax++){
      #pragma omp parallel for
      for(int j=0;j<NY;j++)for(int k=0;k<NZ;k++)for(int i=0;i<NX;i++){size_t e=((size_t)j*NZ+k)*NX+i,x,y; if(ax==0){x=e-i+(i+NX-1)%NX;y=e-i+(i+1)%NX;}else if(ax==1){x=((size_t)((j+NY-1)%NY)*NZ+k)*NX+i;y=((size_t)((j+1)%NY)*NZ+k)*NX+i;}else{x=k?e-NX:e;y=k<NZ-1?e+NX:e;} t[e]=.5f*q[e]+.25f*(q[x]+q[y]);} q.swap(t);} };
    bl(g,blur); for(size_t i=0;i<N;i++) g[i]+=.12f; bl(a,1);
    double xc=x0+c*f, xl=(xc-L/2)/H; O[f].assign(S*R*3,0);
    #pragma omp parallel for reduction(+:lost) reduction(min:zmin) reduction(max:zmax) schedule(dynamic)
    for(int r=0;r<R;r++){ float y=(r+.5f)*NY/R-.5f; int j0=(int)floorf(y); float fy=y-j0; j0=(j0+NY)%NY; int j1=(j0+1)%NY; auto G=[&](const V&q,int i,int k){ int ii=((i%NX)+NX)%NX; k=min(NZ-1,max(0,k)); return q[((size_t)j0*NZ+k)*NX+ii]*(1-fy)+q[((size_t)j1*NZ+k)*NX+ii]*fy; };
      int W=NX+1,I0=(int)floor(xl); // cell corners i in 0..W, k in 0..NZ-1
      auto P=[&](int i,int k){float q=k<=0?-1.f:(k>=NZ-1?1.f:G(g,I0+i,k)); return fabsf(q)<1e-4f?1e-4f:q;};
      int k=NZ-2; while(k>0&&P(0,k)>0)k--;      // the open surface at the left edge: between k and k+1
      vector<pair<float,float>> pt; auto cut=[&](float A,float B){return A/(A-B);}; pt.push_back({0,k+cut(P(0,k),P(0,k+1))}); int i=0,side=0; // entered cell (i,k) by its left side; water below: keep water on the right hand
      for(int st=0;st<20000;st++){ float p00=P(i,k),p10=P(i+1,k),p01=P(i,k+1),p11=P(i+1,k+1); // sides: 0 left,1 bottom,2 right,3 top
        bool c0=(p00<0)!=(p01<0),c1=(p00<0)!=(p10<0),c2=(p10<0)!=(p11<0),c3=(p01<0)!=(p11<0); bool cr[4]={c0,c1,c2,c3}; int cn=c0+c1+c2+c3,ex=-1; if(cn==2){for(int q=0;q<4;q++)if(cr[q]&&q!=side)ex=q;} else if(cn==4){ bool mid=(p00+p10+p01+p11)<0; bool diag=p00<0; // joined through the middle or not
            bool pairA=mid==diag; /* water corners joined: the lines cut off the air corners */ if(pairA){ static const int m[4]={3,2,1,0}; ex=m[side]; } else { static const int m[4]={1,0,3,2}; ex=m[side]; } } else break;
        float X,Z; if(ex==0){X=i;Z=k+cut(p00,p01);}else if(ex==1){X=i+cut(p00,p10);Z=k;}else if(ex==2){X=i+1;Z=k+cut(p10,p11);}else{X=i+cut(p01,p11);Z=k+1;} pt.push_back({X,Z}); if(ex==0){i--;side=2;}else if(ex==1){k--;side=3;}else if(ex==2){i++;side=0;}else{k++;side=1;} if(i>=NX||i<0||k<0||k>=NZ-1)break; }
      if(pt.back().first<NX-.01f) lost++;
      V len(pt.size(),0); for(size_t q=1;q<pt.size();q++)len[q]=len[q-1]+hypotf(pt[q].first-pt[q-1].first,pt[q].second-pt[q-1].second); size_t q=0; for(int s=0;s<S;s++){ float w=len.back()*s/(S-1); while(q+2<pt.size()&&len[q+1]<w)q++; float u=len[q+1]>len[q]?min(1.f,max(0.f,(w-len[q])/(len[q+1]-len[q]))):0; float X=pt[q].first*(1-u)+pt[q+1].first*u,Z=pt[q].second*(1-u)+pt[q+1].second*u;
        float fo=0; for(int d=0;d<3;d++){int ii=I0+(int)roundf(X),kk=(int)roundf(Z)-d; fo=max(fo,G(a,ii,kk));} float dx=(X+I0+.5f-xl-NX*.5f)*H-(L*((float)s/(S-1)-.5f)),dz=(Z+.5f-lev*NX)*H; zmin=min(zmin,dz);zmax=max(zmax,dz); short*o=&O[f][(r*S+s)*3]; o[0]=(short)(dx*1000);o[1]=(short)(dz*1000);o[2]=(short)(fo*1000);} } }
  FILE*fp=fopen(out.c_str(),"wb"); int hd[4]={nf,S,R,0}; float hf[4]={FPS,L,(float)(NY*H),(float)(c*FPS)}; fwrite(hd,4,4,fp);fwrite(hf,4,4,fp); for(int f=0;f<nf;f++)fwrite(O[f].data(),2,O[f].size(),fp); fclose(fp); fprintf(stderr,"outlines that did not reach the other trough: %ld of %d; heights %.1f to %.1f m\n",lost,nf*R,zmin,zmax); }
