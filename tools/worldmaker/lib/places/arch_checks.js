// The Arch measures (Unreal-era Rock thread checks_arch.js, PASS_CHECKS A1-A8 + hero H1-H4), PORTED unchanged except: the ground
// function is passed in (World Maker's drawn ground) instead of the old engine ground bake. Level design R18, 12 Dec 2026.
// The Arch measures (PASS_CHECKS.md A1-A8). node checks_arch.js '<opts>'
const A=require("./arch.js");
function measure(r,gzE){const {nx,ny,nz,cs,xa,ya,z0}=r.grid,S=r.field,NXY=nx*ny,o=r.o,on=(i,j,k)=>i<0||j<0||k<0||i>=nx||j>=ny||k>=nz?true:S[k*NXY+j*nx+i]>=0.5;
  const I=x=>Math.floor((x-xa)/cs),J=y=>Math.floor((y-ya)/cs),K=z=>Math.floor((z-z0)/cs),Z=k=>z0+(k+0.5)*cs,Y=j=>ya+(j+0.5)*cs;
  // per row across the passage: is there a roof (rock above open water at the axis), its thickness, the opening size
  let bl=0,thick=[],ow=[],oh=[],fl=[];for(let j=0;j<ny;j++){const y=Y(j);if(y>o.yN||y<o.yS)continue;const i=I(r.axX(y));let k=0;while(k<nz&&on(i,j,k))k++;const kf=k;let k2=kf;while(k2<nz&&!on(i,j,k2))k2++;
    if(k2<nz&&Z(k2)<r.G[j*nx+i]+0.01){let k3=k2;while(k3<nz&&on(i,j,k3))k3++;if(k3<nz){/* roof under open water above */}const t=(k3-k2)*cs;if(Z(k3)>=r.G[j*nx+i]-1.5||k3>=nz||true){bl+=cs;thick.push(t);oh.push((k2-kf)*cs);fl.push(Z(kf));
      const km=Math.floor((kf+k2)/2);let a=i,b=i;while(a>0&&!on(a-1,j,km))a--;while(b<nx-1&&!on(b+1,j,km))b++;ow.push((b-a+1)*cs);}}}
  const med=a=>a.length?+[...a].sort((x,y)=>x-y)[a.length>>1].toFixed(2):0;
  // swim-through: flood free voxels with 1.5 m clearance (eroded free space) from the slot top to the fore-reef exit
  const rad=3,free=new Uint8Array(S.length);for(let k=rad;k<nz-rad;k++)for(let j=rad;j<ny-rad;j++)for(let i=rad;i<nx-rad;i++){let ok=!on(i,j,k);for(let d=1;ok&&d<=rad;d++)ok=!on(i+d,j,k)&&!on(i-d,j,k)&&!on(i,j+d,k)&&!on(i,j-d,k)&&!on(i,j,k+d)&&!on(i,j,k-d);free[k*NXY+j*nx+i]=ok?1:0;}
  const st=[],seen=new Uint8Array(S.length),jn=J(o.yB1+4),is=I(r.axX(o.yB1+4));for(let k=K(o.floorB+1);k<K(-3);k++){const q=k*NXY+jn*nx+is;if(free[q]){seen[q]=1;st.push(q);}}
  let reach=false;const js=J(o.yB2-8);while(st.length){const q=st.pop(),k=(q/NXY)|0,c=q-k*NXY,j=(c/nx)|0;if(j<=js){reach=true;break;}for(const e of [1,-1,nx,-nx,NXY,-NXY]){const p=q+e;if(p>=0&&p<S.length&&!seen[p]&&free[p]){seen[p]=1;st.push(p);}}}
  // light: upward rays from the slot floor 4 m north of the bridge
  const yl=o.yB1+4,xl=r.axX(yl),zl=r.floor(yl)+0.8;let sky=0,n=0;for(let a=0;a<24;a++)for(let e=1;e<=6;e++){const az=a/24*2*Math.PI,el=e/6*Math.PI/2*0.95,dx=Math.cos(el)*Math.cos(az),dy=Math.cos(el)*Math.sin(az),dz=Math.sin(el);let hit=false;for(let t=0;t<40;t+=cs/2){const x=xl+dx*t,y=yl+dy*t,z=zl+dz*t;if(z>1)break;if(on(I(x),J(y),K(z))){hit=true;break;}}if(!hit)sky++;n++;}
  // HERO checks (stylised): H2 face, H3 window from 35 m out, H4 spur projection
  const solid=(x,y,z)=>{const i=I(x),j=J(y),k=K(z);if(i<0||j<0||k<0||i>=nx||j>=ny||k>=nz)return z<gzE(x,y);return S[k*NXY+j*nx+i]>=0.5;};
  let rimTop=-99;for(let x=o.x-12;x<=o.x+12;x+=0.5){const j=J(o.yB2-1),i=I(x);for(let k=nz-1;k>=0;k--)if(on(i,j,k)){rimTop=Math.max(rimTop,Z(k));break;}}
  const M=r.mesh;let fa=0,fs=0;for(let v=0;v<M.pos.length/3;v++){const x=M.pos[3*v],y=M.pos[3*v+1],z=M.pos[3*v+2];if(y>o.yB2+1||y<o.yB2-14||Math.abs(x-o.x)>20||z<o.floorB||z>rimTop)continue;if(Math.abs(z-gzE(x,y))<0.6||M.nor[3*v+1]>-0.2)continue;fa++;if(Math.abs(M.nor[3*v+2])<0.342)fs++;}
  const ex=o.x,ey=o.yB2-35,ez=(o.floorB+o.floorB+0.6*o.height)/2,through=(az,el)=>{const dx=Math.sin(az)*Math.cos(el),dy=Math.cos(az)*Math.cos(el),dz=Math.sin(el);for(let t=0;t<35+10;t+=0.25){if(solid(ex+dx*t,ey+dy*t,ez+dz*t))return false;}return true;};
  const D=Math.PI/180;let w0=0;for(let a=-30;a<=30;a+=0.5)if(through(a*D,0))w0+=0.5;let h0=0;for(let e=-30;e<=30;e+=0.5)if(through(0,e*D))h0+=0.5;
  const proj=s=>{let best=0;for(let x=o.x+s*(0.5*o.width);Math.abs(x-o.x)<=22;x+=s*0.5)for(let y=o.yB2-1;y>o.yB2-20;y-=0.5){const i=I(x),j=J(y),G0=gzE(x,y);let top=-99;for(let k=nz-1;k>=0;k--)if(on(i,j,k)){top=Z(k);break;}if(top>G0+3)best=Math.max(best,o.yB2-1-y);}return best;};
  const hero={face_h:+(rimTop-o.floorB).toFixed(1),face_steep:fa?+(fs/fa).toFixed(2):0,window_w_deg:w0,window_h_deg:h0,spur_E:proj(1),spur_W:proj(-1)};
  return {hero,swim:reach,bridge_len:+bl.toFixed(1),bridge_thick:med(thick),open_w:med(ow),open_h:med(oh),floor:med(fl),light:+(sky/n).toFixed(2),seam_snap_max:r.seam.maxMove,tris:r.mesh.idx.length/3};}
module.exports={measure};
