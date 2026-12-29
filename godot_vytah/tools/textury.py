import os
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter
N=1024; rng=np.random.default_rng(7)
fx=np.fft.fftfreq(N)[None,:]*N; fy=np.fft.fftfreq(N)[:,None]*N
def noise(cx,cy=None,p=2.0):   # periodic, band around freq; anisotropic
    cy=cy or cx
    r=np.sqrt((fx/cx)**2+(fy/cy)**2); w=1/(1+r**(p*2))
    a=np.real(np.fft.ifft2(np.fft.fft2(rng.standard_normal((N,N)))*w)); a-=a.mean(); return a/a.std()
def fbm(c): return (noise(c)+.5*noise(c*2)+.25*noise(c*4)+.12*noise(c*8))/1.2
def sm(a,lo,hi): t=np.clip((a-lo)/(hi-lo),0,1); return t*t*(3-2*t)
def _old(name,rgb,h,rough,metal,ns=1.0):
    Image.fromarray((np.clip(rgb,0,1)*255).astype(np.uint8)).save(f't/{name}_c.jpg',quality=90)
    dx=(np.roll(h,-1,1)-np.roll(h,1,1))*ns; dy=(np.roll(h,-1,0)-np.roll(h,1,0))*ns
    n=np.dstack([-dx,dy,np.ones_like(h)]); n/=np.linalg.norm(n,axis=2,keepdims=True)
    Image.fromarray(((n*.5+.5)*255).astype(np.uint8)).save(f't/{name}_n.jpg',quality=92)
    Image.fromarray((np.dstack([np.ones_like(h),np.clip(rough,0.04,1)*np.ones_like(h),metal*np.ones_like(h)])*255).astype(np.uint8)).save(f't/{name}_r.jpg',quality=90)
C=lambda *c: np.array(c)[None,None,:]/255
mix=lambda a,b,m:a*(1-m[...,None])+b*m[...,None]
# Generátor textur pro hru (spustit: python tools/textury.py)
OUT=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','tex'); os.makedirs(OUT,exist_ok=True)
def out(name,rgb,h=None,ns=.05,size=512):
    Image.fromarray((np.clip(rgb,0,1)*255).astype(np.uint8)).resize((size,size),Image.LANCZOS).save(f'{OUT}/{name}.jpg',quality=88)
    if h is not None:
        dx=(np.roll(h,-1,1)-np.roll(h,1,1))*ns; dy=(np.roll(h,-1,0)-np.roll(h,1,0))*ns
        n=np.dstack([-dx,dy,np.ones_like(h)]); n/=np.linalg.norm(n,axis=2,keepdims=True)
        Image.fromarray(((n*.5+.5)*255).astype(np.uint8)).resize((size,size),Image.LANCZOS).save(f'{OUT}/{name}_n.jpg',quality=90)
W=np.ones((N,N,3)); y,x=np.mgrid[0:N,0:N]/N
# štuk (tónuje se barvou): válečkovaná malba, praskliny, ušmudlané fleky
f=fbm(3); r=noise(120); cr=1-sm(np.abs(fbm(5)),.0,.02); cr*=sm(noise(3),.9,1.4)
c=W*.93*(1+.03*f[...,None]+.018*r[...,None]); c=mix(c,C(120,112,100),cr*.35); c=mix(c,C(170,158,138),sm(fbm(4),1.4,3)*.35); out('omitka',c,r-cr*3,.05)
# olejový sokl: lesklé tahy štětce a oděrky
c=W*.92*(1+.03*noise(90,4)[...,None]+.03*fbm(4)[...,None]); ch=sm(fbm(26)+.5*fbm(5),2.7,2.8); c=mix(c,C(225,215,195),ch*.8); c=mix(c,C(90,85,75),sm(noise(4,200),3.1,3.6)*.3); out('sokl',c)
# beton s otisky bednění
c=W*C(150,147,140)*(1+.06*fbm(5)[...,None]+.05*fbm(70)[...,None]); bd=np.minimum(x*4%1,1-x*4%1); c*=(1-.18*(1-sm(bd,.004,.02)))[...,None]; pit=sm(noise(110),2.2,2.6); c=mix(c,C(80,78,74),pit*.7); c=mix(c,C(95,85,70),sm(fbm(3),1.2,3)*.4); out('beton',c,fbm(50)-pit*2,.06)
# břízolitový panel: okraj = spára, šmouhy pod ní
rb=noise(170); c=W*C(196,184,156)*(1+.05*fbm(4)[...,None]+.07*rb[...,None]); mica=sm(noise(260),2.4,2.8); c=mix(c,C(245,240,225),mica*.7)
strk=np.clip(noise(60,1.2),0,3)/3*np.exp(-(y)*3.2); c=mix(c,C(96,88,76),strk*.75)
e=np.minimum(np.minimum(x,1-x)*1.55,np.minimum(y,1-y)); j=1-sm(e,.006,.010); c=mix(c,C(84,82,78),j); out('brizolit',c,rb-j*14,.06,1024)
# teraco
M=1500; P=rng.random((M,2))*N; d1=np.full((N,N),1e9); d2=d1.copy(); idx=np.zeros((N,N),int); R=70
for i,(px,py) in enumerate(P):
    xs=np.arange(int(px)-R,int(px)+R); ys=np.arange(int(py)-R,int(py)+R); D=np.hypot(xs[None,:]-px,ys[:,None]-py); ix=np.ix_(ys%N,xs%N)
    a1=d1[ix];a2=d2[ix];ii=idx[ix]; near=D<a1; d2[ix]=np.where(near,a1,np.minimum(a2,D)); idx[ix]=np.where(near,i,ii); d1[ix]=np.where(near,D,a1)
pal=np.array([(206,198,182),(226,220,206),(150,142,130),(88,84,80),(130,96,80),(186,172,148)])/255
st=sm(d2-d1,3,6)*(rng.random(M)<.7)[idx]; c=mix(W*C(150,142,128)*(1+.04*fbm(60)[...,None]),(pal[rng.choice(6,M,p=[.3,.2,.2,.1,.06,.14])]*(1+.08*rng.standard_normal((M,1))))[idx],st)
g=np.minimum(np.minimum(x*2%1,1-x*2%1),np.minimum(y*2%1,1-y*2%1)); c=mix(c,C(104,97,86),1-sm(g,.004,.009)); c*=1-.05*np.clip(fbm(3),0,3)[...,None]; out('teraco',c,None,size=1024)
# parkety – rybinový vzor po sloupcích
nx,ny=8,24; k=np.zeros((N,N)); cx=(x*nx).astype(int); v=(y*ny+np.where(cx%2==0,1,-1)*(x*nx%1)*2.0)%ny; ci=v.astype(int); tone=rng.random((nx,ny))[cx%nx,ci%ny]
e=np.minimum(np.minimum(v%1,1-v%1)*N/ny,np.minimum(x*nx%1,1-x*nx%1)*N/nx); c=mix(W*C(186,132,78),C(142,92,50),tone*.8)*(1+.04*noise(200,20)[...,None]); c*=(.55+.45*sm(e,.5,2.5))[...,None]; out('parkety',c)
# dřevo (tónovatelné) a lak (tónovatelný)
g=noise(150,3); ring=np.sin(2*np.pi*12*x+1.5*noise(34,1.6)+1.2*fbm(3)); p_=sm(noise(260,9),1.5,2.4); c=W*np.clip(.9+.05*ring+.05*g-.22*p_,0,1)[...,None]*np.array([1,.97,.93]); out('drevo',c)
f=fbm(4); ch=sm(fbm(26)+.5*f,2.75,2.85); c=W*(.93+.03*f+.02*noise(90,5))[...,None]; c=mix(c,C(120,70,55),ch*.8); out('lak',c)
# kachličky a tapeta
e=np.minimum(np.minimum(x*6%1,1-x*6%1),np.minimum(y*6%1,1-y*6%1)); t=rng.random((6,6))[(y*6).astype(int),(x*6).astype(int)]; c=W*(.93+.05*t)[...,None]; c=mix(c,C(130,124,112),1-sm(e,.015,.03)); out('kachle',c,sm(e,.015,.05)*8,.08)
u=(x*4%1-.5); w=((y*4+.5*((x*4).astype(int)%2))%1-.5); rr=np.hypot(u,w); th=np.arctan2(w,u); fl=sm(.16+.10*np.cos(5*th)-rr,0,.02)*.8; ringm=sm(.02-np.abs(rr-.34),0,.012)*.6; stp=(np.abs(u)>.47)*.5
c=W*(.95+.012*noise(90))[...,None]; c=mix(c,C(168,140,120),np.clip(fl+ringm+stp,0,1)*.55); out('tapeta',c)
c=W*.85*(1+.10*fbm(8)[...,None]+.10*noise(200)[...,None]); out('teren',c)
# nabílená cihlová zeď (12 × 24 řad na 3 m)
rw=(y*24).astype(int); xs=(x*12+.5*(rw%2))%12; e=np.minimum(np.minimum(xs%1,1-xs%1)*2.6,np.minimum(y*24%1,1-y*24%1)); b=sm(e,.06,.16); t=rng.random((24,12))[rw,xs.astype(int)]
wear=sm(fbm(5)+.5*noise(60),.9,2.6)*.8; c=mix(W*C(222,216,202),W*C(158,92,68)*(.75+.5*t)[...,None],wear*b); c=c*(.72+.28*b)[...,None]*(1+.03*noise(200))[...,None]; out('cihla',c,b*10+noise(150)*.6,.06,1024)
# kartáčovaný nerez
c=W*C(196,199,202)*(1+.035*noise(3,300)+.02*fbm(4))[...,None]; out('nerez',c)
