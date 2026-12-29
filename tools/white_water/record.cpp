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
static size_t N_(int a,int b,int c){return (size_t)a*b*c;}
int main(int n,char**v){ int NX=128,NY=96,NZ=48,F0=0,F1=99,S=256,R=96,blur=2; float L=40,FPS=20,lev=.22; string in,out; float STILL=0,UPW=.02f; int T=14; float LIP=.62f;      // UPW: how dear it is to leap over water that stands above the level (a jet)
 
  for(int i=1;i+1<n;i+=2){string a=v[i];float f=atof(v[i+1]);if(a=="nx")NX=f;if(a=="ny")NY=f;if(a=="nz")NZ=f;if(a=="f0")F0=f;if(a=="f1")F1=f;if(a=="S")S=f;if(a=="R")R=f;if(a=="L")L=f;if(a=="fps")FPS=f;if(a=="lev")lev=f;if(a=="blur")blur=f;if(a=="up")UPW=f;if(a=="T")T=f;if(a=="lip")LIP=f;if(a=="still")STILL=f;if(a=="in")in=v[i+1];if(a=="out")out=v[i+1];}
  V vel[3]; for(auto&q:vel)q.resize(N_(NX,NY,NZ)/8); vector<vector<short>> O2;      // the water's own speed (half as fine as the grid), and where the water of each spot came from
  float H=L/NX; size_t N=(size_t)NX*NY*NZ; vector<unsigned char> ph(N),ar(N); V g(N),a(N),t(N); int nf=F1-F0+1; vector<V> hh(nf,V(NX*NY)); vector<vector<short>> O(nf);
  auto rd=[&](int f){ char nm[300]; snprintf(nm,300,"%s/f%04d.bin",in.c_str(),f); FILE*fp=fopen(nm,"rb"); if(!fp)return false; bool ok=fread(ph.data(),1,N,fp)+fread(ar.data(),1,N,fp)==2*N; static vector<short> sh; sh.resize(N/8); for(int c=0;c<3&&ok;c++){ ok=fread(sh.data(),2,N/8,fp)==N/8; for(size_t i=0;i<N/8;i++)vel[c][i]=sh[i]*.001f; } fclose(fp); return ok; };
  // how fast the crest runs: the first wave of its length, picture by picture
  vector<double> pos; double last=0; for(int f=F0;f<=F1;f++){ if(!rd(f)){nf=f-F0;break;} double c=0,s=0; for(int i=0;i<NX;i++){double q=0;for(int j=0;j<NY;j++)for(int k=0;k<NZ;k++)q+=ph[((size_t)j*NZ+k)*NX+i]<126; q/=NY; c+=q*cos(2*M_PI*(i+.5)/NX);s+=q*sin(2*M_PI*(i+.5)/NX);} double p=atan2(s,c)/(2*M_PI)*L; while(p<last-L/2)p+=L; last=p; pos.push_back(p); }
  double sx=0,sy=0,sxx=0,sxy=0; for(int i=0;i<nf;i++){sx+=i;sy+=pos[i];sxx+=i*(double)i;sxy+=i*pos[i];} double c=(nf*sxy-sx*sy)/(nf*sxx-sx*sx),x0=(sy-c*sx)/nf; if(STILL>0){c=0;x0=L/2;} fprintf(stderr,"%d pictures, crest runs %.2f m/s, starts at %.1f m\n",nf,c*FPS,x0);
  struct T_{float x,z,f,o=1;}; const int M=2*S; const float SC=L/40; vector<T_> line((size_t)R*M),at((size_t)R*S),was; long torn=0; long lost=0; float zmin=1e9,zmax=-1e9;
  // THE WATER'S OWN SKIN. The sheet's points keep their place beside the crest while the water runs through them: a pattern pinned to them rushed through the white water at the crest's speed (9 m/s) where the water in truth travels WITH the crest,
  // and the foam flickered. So every spot learns which water lies on it: it is followed back one picture along the water's own speed. q: how far the pattern has to be shifted there. After T pictures a pattern is drawn out of shape and starts
  // afresh, unseen, while a second one, half a period later, is shown (two patterns that take turns). How white the water is goes with it too: it whitens in a tenth of a second and wears off in two or three
  // Every place has its own moment for that (own()), or the whole wave changed its foam at once, twice a second: it pulsed. look/white_water ww_shift knows the same moments
  auto own=[&](int r,int s){ double u=s/(double)(S-1),v=(r+.5)/R; return .25*sin(6.283185*(u+.3*v))+.25*sin(6.283185*(.7*v-.6*u)+1.); }; vector<float> ow((size_t)R*S); for(int r=0;r<R;r++)for(int s=0;s<S;s++)ow[r*S+s]=own(r,s);
  auto turn=[&](int i,int k,int f){ return (int)floor(f/(double)T+ow[i]+.5*k+4); };
  struct Q_{float x[2],y[2];}; vector<Q_> q((size_t)R*S),q0; V fo((size_t)R*S,0),fo0; double st_n=0,st_b=0,far_n=0; V flick;
  auto ride=[&](int f){ const float dt=1/FPS,DS=L/(S-1),DY=NY*H/R,cf=c; q0=q;fo0=fo; int n2=NX/2,m2=NY/2,k2=NZ/2; double xc=x0+c*f;
    auto sp=[&](int c_,float X,float Y,float Z){ X=(X-1)*.5f;Y=(Y-1)*.5f;Z=min(k2-1.001f,max(0.f,(Z-1)*.5f)); int i=(int)floorf(X),j=(int)floorf(Y),k=(int)Z; float a_=X-i,b_=Y-j,g_=Z-k; i=((i%n2)+n2)%n2;j=((j%m2)+m2)%m2; int i1=(i+1)%n2,j1=(j+1)%m2,k1=min(k+1,k2-1); auto A=[&](int p,int o,int l){return vel[c_][((size_t)o*k2+l)*n2+p];};
      return ((A(i,j,k)*(1-a_)+A(i1,j,k)*a_)*(1-b_)+(A(i,j1,k)*(1-a_)+A(i1,j1,k)*a_)*b_)*(1-g_)+((A(i,j,k1)*(1-a_)+A(i1,j,k1)*a_)*(1-b_)+(A(i,j1,k1)*(1-a_)+A(i1,j1,k1)*a_)*b_)*g_; };
    #pragma omp parallel for reduction(+:far_n) schedule(static)
    for(int r=0;r<R;r++){ // a fresh pattern: as long along the outline as the water is there (evenly spaced over the folds too), what that is too long is taken up over the calm water beside it
      V ex(S,0),sm(S,0); for(int s=1;s<S;s++){const T_&a_=at[r*S+s-1],&b_=at[r*S+s];ex[s]=hypotf(b_.x-a_.x,b_.z-a_.z)-DS;} int w=(int)(9*SC/DS); double tot=0,t2=0; for(int s=0;s<S;s++){double n_=0,g_=0;for(int d=-2*w;d<=2*w;d++){int e=s+d;if(e<0||e>=S)continue;double k_=exp(-2.*d*d/(double)(w*w));g_+=k_*ex[e];n_+=k_;}sm[s]=g_/n_;tot+=ex[s];t2+=sm[s];} V fr_(S,0); double run=0; for(int s=0;s<S;s++){run+=ex[s]-sm[s]-(tot-t2)/S;fr_[s]=run;}
      for(int s=0;s<S;s++){ const T_&m=at[r*S+s]; Q_&o=q[r*S+s]; float X=(m.x+xc)/H,Y=(r+.5f)*NY/R,Z=m.z/H+lev*NX; float ux=sp(0,X,Y,Z)-cf*FPS,uy=sp(1,X,Y,Z),uz=sp(2,X,Y,Z); float a_=m.f;
        { // the thrown lip: a sheet of water less than a metre thick, flying at the wind's speed, tears and turns white from its edge inward
          auto g3=[&](float a,float b,float c_){int i=(int)floorf(a),j=(int)floorf(b),k=min(NZ-1,max(0,(int)floorf(c_)));i=((i%NX)+NX)%NX;j=((j%NY)+NY)%NY;return g[((size_t)j*NZ+k)*NX+i];}; float nx=g3(X+1.5f,Y,Z)-g3(X-1.5f,Y,Z),ny=g3(X,Y+1.5f,Z)-g3(X,Y-1.5f,Z),nz=g3(X,Y,Z+1.5f)-g3(X,Y,Z-1.5f),l=sqrtf(nx*nx+ny*ny+nz*nz)+1e-6f; float th=9; for(int e=2;e<14;e++){ float d=e*.1f*SC/H; if(g3(X-nx/l*d,Y-ny/l*d,Z-nz/l*d)>.2f&&d>1.f){th=e*.1f;break;} } float sp_=sqrtf(ux*ux+uy*uy+uz*uz); a_=max(a_,LIP*max(0.f,1-th/1.25f)*min(1.f,max(0.f,m.z/SC-.2f))*min(1.f,(sp_+cf*FPS*0)/(4*sqrtf(SC)))); }
        if(f){ float tx=m.x-ux*dt,tz=m.z-uz*dt,ry=r-uy*dt/DY; int r0=(int)floorf(ry); float v_=ry-r0; r0=((r0%R)+R)%R; int r1=(r0+1)%R; const T_*A=&was[r0*S],*B=&was[r1*S]; float ds=min(20.f,max(-20.f,-ux*dt/DS)),best=1e9,sb=s; int K=18;
          for(int e=max(0,(int)(s+min(0.f,ds)*1.5f)-K/2);e<min(S-1,(int)(s+max(0.f,ds)*1.5f)+K/2);e++){ float x1=A[e].x*(1-v_)+B[e].x*v_,z1=A[e].z*(1-v_)+B[e].z*v_,x2=A[e+1].x*(1-v_)+B[e+1].x*v_-x1,z2=A[e+1].z*(1-v_)+B[e+1].z*v_-z1,l=x2*x2+z2*z2,p=l>1e-9f?min(1.f,max(0.f,((tx-x1)*x2+(tz-z1)*z2)/l)):0; float dx=x1+p*x2-tx,dz=z1+p*z2-tz,d=dx*dx+dz*dz+.0004f*SC*SC*(e+p-s-ds)*(e+p-s-ds); if(d<best){best=d;sb=e+p;} }
          int e=min(S-2,(int)sb); float p=sb-e; auto L4=[&](auto g){return (g(r0*S+e)*(1-p)+g(r0*S+e+1)*p)*(1-v_)+(g(r1*S+e)*(1-p)+g(r1*S+e+1)*p)*v_;}; for(int k=0;k<2;k++){ int me=turn(r*S+s,k,f-1),i_[4]={r0*S+e,r0*S+e+1,r1*S+e,r1*S+e+1}; float g_[4]={(1-p)*(1-v_),p*(1-v_),(1-p)*v_,p*v_},n_=0,x_=0,y_=0; for(int j=0;j<4;j++)if(turn(i_[j],k,f-1)==me){n_+=g_[j];x_+=g_[j]*q0[i_[j]].x[k];y_+=g_[j]*q0[i_[j]].y[k];} if(n_>1e-4f){x_/=n_;y_/=n_;} else {x_=q0[r*S+s].x[k];y_=q0[r*S+s].y[k];} o.x[k]=x_+(sb-s)*DS-cf; o.y[k]=y_-uy*dt; }
          float w_=L4([&](int i){return fo0[i];}); far_n+=best>.09f*SC*SC; float tl=sqrtf(SC); a_=w_+(a_-w_)*(1-expf(-dt/((a_>w_?.07f:2.4f)*tl))); }
        for(int k=0;k<2;k++) if(!f||turn(r*S+s,k,f)!=turn(r*S+s,k,f-1)){o.x[k]=fr_[s];o.y[k]=0;}
        fo[r*S+s]=a_; } }
    for(int it=0;it<2;it++){ vector<Q_> o=q;      // (a tear in the pattern is drawn as a smear: it closes)
      #pragma omp parallel for
      for(int r=0;r<R;r++)for(int s=1;s<S-1;s++)for(int k=0;k<2;k++){ int m_=r*S+s,me=turn(m_,k,f),i_[4]={(r+R-1)%R*S+s,(r+1)%R*S+s,m_-1,m_+1}; float x_=.6f*o[m_].x[k],y_=.6f*o[m_].y[k]; for(int j=0;j<4;j++){int h=turn(i_[j],k,f)==me?i_[j]:m_;x_+=.1f*o[h].x[k];y_+=.1f*o[h].y[k];} q[m_].x[k]=x_;q[m_].y[k]=y_; } }
    for(int r=0;r<R;r++)for(int s=1;s<S-1;s++){ double P_=f/(double)T+ow[r*S+s]; float wt=1-fabsf(2*(float)(P_-floor(P_))-1); int k=wt>.5f?0:1; const T_&m=at[r*S+s],&n_=at[r*S+s+1]; float al=hypotf(n_.x-m.x,n_.z-m.z),dq=DS+q[r*S+s+1].x[k]-q[r*S+s].x[k]; if(fo[r*S+s]>.05f){st_n++; float st=fabsf(dq)/max(al,.02f); st_b+=(st<.4f||st>2.5f);} }
    O2.emplace_back(S/2*(R/2)*4); auto&o=O2.back(); for(int r=0;r<R/2;r++)for(int s=0;s<S/2;s++)for(int k=0;k<2;k++){ int i=2*r*S+2*s,j=i+S; auto cl=[](float v){return (short)max(-32000.f,min(32000.f,v*1000));}; o[(r*(S/2)+s)*4+2*k]=cl(.25f*(q[i].x[k]+q[i+1].x[k]+q[j].x[k]+q[j+1].x[k])); o[(r*(S/2)+s)*4+2*k+1]=cl(.25f*(q[i].y[k]+q[i+1].y[k]+q[j].y[k]+q[j+1].y[k])); }
    // a strip a few spots wide between two whites (where the lip has closed on the water, or the outline leapt over a hollow) is no dark water but a seam: it closes. (It was drawn as a thin black line across the white)
    V c1=fo,c2; auto pick=[&](V&v,int n_,bool mx){ for(int it=0;it<n_;it++){ c2=v;
      #pragma omp parallel for
      for(int r=0;r<R;r++)for(int s=1;s<S-1;s++){ float a_=c2[r*S+s-1],b_=c2[r*S+s+1],d_=c2[(r+1)%R*S+s],e_=c2[(r+R-1)%R*S+s],m=c2[r*S+s]; v[r*S+s]=mx?max(m,max(max(a_,b_),max(d_,e_))):min(m,min(min(a_,b_),min(d_,e_))); } } }; pick(c1,5,true); pick(c1,5,false);
    for(size_t i=0;i<fo.size();i++) at[i].f=max(fo[i],c1[i]); };
  for(int f=0;f<nf;f++){ rd(F0+f); for(size_t i=0;i<N;i++){g[i]=ph[i]/63.f-2;a[i]=ar[i]/255.f;} V raw=g; auto bl=[&](V&q,int it){for(int r=0;r<it;r++)for(int ax=0;ax<3;ax++){
      #pragma omp parallel for
      for(int j=0;j<NY;j++)for(int k=0;k<NZ;k++)for(int i=0;i<NX;i++){size_t e=((size_t)j*NZ+k)*NX+i,x,y; if(ax==0){x=e-i+(i+NX-1)%NX;y=e-i+(i+1)%NX;}else if(ax==1){x=((size_t)((j+NY-1)%NY)*NZ+k)*NX+i;y=((size_t)((j+1)%NY)*NZ+k)*NX+i;}else{x=k?e-NX:e;y=k<NZ-1?e+NX:e;} t[e]=.5f*q[e]+.25f*(q[x]+q[y]);} q.swap(t);} };
    bl(g,blur); for(size_t i=0;i<N;i++) g[i]+=.12f; bl(a,1);
    double xc=x0+c*f, xl=(xc-L/2)/H; O[f].assign(S*R*4,0);
    #pragma omp parallel for reduction(+:lost) schedule(dynamic)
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
      V len(pt.size(),0); for(size_t q=1;q<pt.size();q++)len[q]=len[q-1]+hypotf(pt[q].first-pt[q-1].first,pt[q].second-pt[q-1].second); size_t q=0; T_*o=&line[r*M]; for(int s=0;s<M;s++){ float w=len.back()*s/(M-1); while(q+2<pt.size()&&len[q+1]<w)q++; float u=len[q+1]>len[q]?min(1.f,max(0.f,(w-len[q])/(len[q+1]-len[q]))):0; float X=pt[q].first*(1-u)+pt[q+1].first*u,Z=pt[q].second*(1-u)+pt[q+1].second*u;
        float fo=0; { float gx=I0+X; int ii=(int)floorf(gx); gx-=ii; for(int d=0;d<4;d++){ float gz=Z+.2f-.7f*d; int kk=(int)floorf(gz); gz-=kk; fo+=(d==0?.2f:(d==1?.4f:.2f))*((G(a,ii,kk)*(1-gx)+G(a,ii+1,kk)*gx)*(1-gz)+(G(a,ii,kk+1)*(1-gx)+G(a,ii+1,kk+1)*gx)*gz); } } o[s]={(float)((X+I0+.5f-xl-NX*.5f)*H),(Z+.5f-lev*NX)*H,fo}; } }
    // which spot of its outline each of a row's S points is: the one next to the same point of the rows beside it and of the picture before. (Laid out evenly along each outline by itself, a row that runs down into a hollow was a third longer than
    // its neighbour, every point after it lay somewhere else, and the sheet between the two stood up in white shards.) A hollow the neighbours do not have is leapt over: JUMP
    for(int pass=0;pass<5;pass++){
      #pragma omp parallel for schedule(dynamic)
      for(int r=0;r<R;r++){ if(pass&&(r&1)!=(pass&1)) continue; const T_*o=&line[r*M]; T_*m=&at[r*S]; int n_=0; const T_*ref[3]; if(f) ref[n_++]=&was[r*S]; if(pass){ref[n_++]=&at[(r+R-1)%R*S];ref[n_++]=&at[(r+1)%R*S];} if(!n_){ for(int s=0;s<S;s++){float q=(float)s*(M-1)/(S-1);int a_=min(M-2,(int)q);q-=a_;m[s]={o[a_].x*(1-q)+o[a_+1].x*q,o[a_].z*(1-q)+o[a_+1].z*q,o[a_].f*(1-q)+o[a_+1].f*q};} continue; }
        const int K=7; const float W=(M-1.f)/(S-1),MU=.02f*SC*SC,JUMP=1.6f*SC*SC,INF=1e9; vector<float> D(M,INF),E(M),A(M,0); for(int q=1;q<M;q++)A[q]=A[q-1]+UPW*SC*max(0.f,o[q].z); vector<short> from((size_t)S*M); D[0]=0; for(int s=1;s<S;s++){ float best=INF;int bi=0; for(int q=0;q<M;q++){ float v=INF;int w=q; for(int d=0;d<=K&&d<=q;d++){float c=D[q-d]+MU*(d-W)*(d-W); if(c<v){v=c;w=q-d;}} if(q>K){ if(D[q-K-1]-A[q-K-1]<best){best=D[q-K-1]-A[q-K-1];bi=q-K-1;} if(best+A[q]+JUMP<v){v=best+A[q]+JUMP;w=bi;} } if(v<INF){ float c=0; for(int k=0;k<n_;k++){float dx=o[q].x-ref[k][s].x,dz=o[q].z-ref[k][s].z;c+=min(4.f*SC*SC,dx*dx+dz*dz);} v+=c/n_; } E[q]=v;from[(size_t)s*M+q]=w; } D.swap(E); }
        vector<float> Q(S); int q=M-1; for(int s=S-1;s>=0;s--){Q[s]=q;if(s)q=from[(size_t)s*M+q];} for(int it=0;it<2;it++){vector<float> Z_=Q; for(int s=1;s<S-1;s++) if(Z_[s+1]-Z_[s]<=K&&Z_[s]-Z_[s-1]<=K) Q[s]=.5f*Z_[s]+.25f*(Z_[s-1]+Z_[s+1]);}
        for(int s=0;s<S;s++){int a_=min(M-2,(int)Q[s]);float u=Q[s]-a_;m[s]={o[a_].x*(1-u)+o[a_+1].x*u,o[a_].z*(1-u)+o[a_+1].z*u,o[a_].f*(1-u)+o[a_+1].f*u};} } }
    // the sheet holds no more than its rows can: what stands up in one row alone (closer than two rows apart) is not a shape but a comb of teeth. Such spots ease toward their neighbours, across the rows and along them, until the sheet is smooth at its own scale
    for(int it=0;it<14;it++){ vector<T_> o=at;
      #pragma omp parallel for
      for(int r=0;r<R;r++)for(int s=1;s<S-1;s++){ const T_&m=o[r*S+s],&a_=o[(r+R-1)%R*S+s],&b_=o[(r+1)%R*S+s],&c_=o[r*S+s-1],&d_=o[r*S+s+1]; float ax=.5f*(a_.x+b_.x),az=.5f*(a_.z+b_.z),k=hypotf(ax-m.x,az-m.z)/SC,w=it<1?.5f:.5f*min(1.f,max(0.f,(k-.05f)/.10f)); float lx=.5f*(c_.x+d_.x),lz=.5f*(c_.z+d_.z),k2=hypotf(lx-m.x,lz-m.z)/SC,w2=.35f*min(1.f,max(0.f,(k2-.08f)/.15f)); T_&t_=at[r*S+s]; t_.x+=w*(ax-m.x)+w2*(lx-m.x);t_.z+=w*(az-m.z)+w2*(lz-m.z);t_.f+=.5f*w*(.5f*(a_.f+b_.f)-m.f); } }
    // how much of the sky each spot sees: under the lip and in the folds it is dark, on top of the heap light. Without it white water has no body
    { V op((size_t)R*S); const float ang[3]={.95f,.62f,.28f};
      #pragma omp parallel for schedule(static)
      for(int r=0;r<R;r++)for(int s=0;s<S;s++){ const T_&m=at[r*S+s]; float X=(m.x+xc)/H,Y=(r+.5f)*NY/R,Z=m.z/H+lev*NX,sum=0,n_=0; for(int q_=0;q_<13;q_++){ float up=q_?ang[q_%3]:1.f,az=q_*2.4f,ho=sqrtf(1-up*up),dx=ho*cosf(az),dy=ho*sinf(az),t_=0; bool hit=false; for(int e=0;e<11;e++){ t_+=(.25f+.09f*e)*SC/H; int i=(int)floorf(X+dx*t_),j=(int)floorf(Y+dy*t_),k=(int)floorf(Z+up*t_); if(k>=NZ)break; if(k<0)continue; i=((i%NX)+NX)%NX;j=((j%NY)+NY)%NY; if(e>0&&g[((size_t)j*NZ+k)*NX+i]<-.35f){hit=true;break;} } sum+=up*(hit?min(1.f,t_*H/SC/9):1.f);n_+=up; } op[r*S+s]=sum/n_; }
      for(int it=0;it<2;it++){V o_=op; for(int r=0;r<R;r++)for(int s=1;s<S-1;s++)op[r*S+s]=.4f*o_[r*S+s]+.15f*(o_[r*S+s-1]+o_[r*S+s+1]+o_[(r+1)%R*S+s]+o_[(r+R-1)%R*S+s]);} for(size_t i=0;i<op.size();i++)at[i].o=op[i]; }
    ride(f);
    was=at; for(int r=0;r<R;r++)for(int s=0;s<S;s++){ const T_&m=at[r*S+s]; float dx=m.x-L*((float)s/(S-1)-.5f); zmin=min(zmin,m.z);zmax=max(zmax,m.z); short*o=&O[f][(r*S+s)*4]; o[3]=(short)(m.o*1000); o[0]=(short)(dx*1000);o[1]=(short)(m.z*1000);o[2]=(short)(m.f*1000); if(r){const T_&b=at[(r-1)*S+s]; float d=hypotf(m.x-b.x,m.z-b.z); torn+=d>1.5f*SC;} } }
  FILE*fp=fopen(out.c_str(),"wb"); int hd[4]={nf,S,R,T}; float hf[4]={FPS,L,(float)(NY*H),(float)(c*FPS)}; fwrite(hd,4,4,fp);fwrite(hf,4,4,fp); for(int f=0;f<nf;f++)fwrite(O[f].data(),2,O[f].size(),fp); for(auto&o:O2)fwrite(o.data(),2,o.size(),fp); fclose(fp); fprintf(stderr,"pattern drawn out or squeezed more than 2.5 times: %.1f %% of the white; water not found again: %.2f %%\n",100*st_b/st_n,100*far_n/((double)nf*R*S)); fprintf(stderr,"outlines that did not reach the other trough: %ld of %d; heights %.1f to %.1f m; neighbours that stand apart: %.3f %%\n",lost,nf*R,zmin,zmax,100.*torn/((double)nf*R*S)); }
