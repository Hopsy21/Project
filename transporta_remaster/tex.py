import os; os.chdir(os.path.dirname(os.path.abspath(__file__))); os.makedirs('t',exist_ok=True)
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
def save(name,rgb,h,rough,metal,ns=1.0):
    Image.fromarray((np.clip(rgb,0,1)*255).astype(np.uint8)).save(f't/{name}_c.jpg',quality=90)
    dx=(np.roll(h,-1,1)-np.roll(h,1,1))*ns; dy=(np.roll(h,-1,0)-np.roll(h,1,0))*ns
    n=np.dstack([-dx,dy,np.ones_like(h)]); n/=np.linalg.norm(n,axis=2,keepdims=True)
    Image.fromarray(((n*.5+.5)*255).astype(np.uint8)).save(f't/{name}_n.jpg',quality=92)
    Image.fromarray((np.dstack([np.ones_like(h),np.clip(rough,0.04,1)*np.ones_like(h),metal*np.ones_like(h)])*255).astype(np.uint8)).save(f't/{name}_r.jpg',quality=90)
C=lambda *c: np.array(c)[None,None,:]/255
mix=lambda a,b,m:a*(1-m[...,None])+b*m[...,None]
# okrový lak: tahy štětcem, zašlost, odřené flíčky až na základovku
def paint(name,base,prim):
    br=noise(90,5); f=fbm(4); g=fbm(14)
    c=np.ones((N,N,3))*C(*base); c=c*(1+.035*f[...,None]+.018*br[...,None])
    grime=sm(f+.4*g,1.0,3.2)*.22; c=mix(c,C(60,38,20),grime)
    ch=sm(fbm(26)+.5*f,2.75,2.85); c=mix(c,C(*prim),ch)
    sc=sm(noise(3,240)+.3*noise(8),3.2,3.6)*.35; c=mix(c,C(225,180,120),sc)
    save(name,c,.5*noise(60)+.8*br-ch*5,.40+.06*g+.2*grime+.3*ch,0,.045)
paint('lak',(168,110,52),(92,48,34))
# dubové dekorativní umakartové desky (vlákna svisle)
y,x=np.mgrid[0:N,0:N]/N
g=noise(150,3); g2=noise(34,1.6); f=fbm(3)
ring=np.sin(2*np.pi*(12*x)+1.5*g2+1.2*f)
c=mix(np.ones((N,N,3))*C(203,157,108),C(168,118,74),np.clip(.38+.16*ring+.2*g,0,1))
pore=sm(noise(260,9),1.5,2.4); c=mix(c,C(118,78,46),pore*.55)
save('drevo',c,-pore+.2*g,.42+.05*f+.12*pore,0,.10)
# nažloutlá překližka zvenku kabiny
c=np.ones((N,N,3))*C(206,176,104); c=c*(1+.05*fbm(3)[...,None]+.03*noise(120,4)[...,None]); c=mix(c,C(110,85,45),sm(fbm(9),1.3,3)*.5)
save('preklizka',c,noise(120,4),.62+.05*fbm(6),0,.03)
# kartáčovaný nerez
b=noise(3,300); c=np.ones((N,N,3))*C(186,188,188)*(1+.03*b[...,None]+.02*fbm(4)[...,None])
save('nerez',c,b,.32+.05*b+.05*fbm(5),1.0,.03)
# surová/zaolejovaná ocel
f=fbm(5); c=np.ones((N,N,3))*C(92,92,90)*(1+.12*f[...,None]); r=sm(f+.5*fbm(20),1.2,2.4); c=mix(c,C(96,52,28),r*.7)
save('ocel',c,fbm(30),.48+.08*f+.3*r,1-r*.8,.05)
# černé linoleum
c=np.ones((N,N,3))*C(62,56,50)*(1+.08*fbm(40)[...,None]); sp=sm(noise(150),1.9,2.3); c=mix(c,C(120,108,92),sp*.5)
save('lino',c,noise(90),.6+.06*fbm(4),0,.04)
# teraco: skutečné úlomky (Voronoi, periodické)
M=1500; P=rng.random((M,2))*N; d1=np.full((N,N),1e9); d2=d1.copy(); idx=np.zeros((N,N),int)
R=70
for i,(px,py) in enumerate(P):
    xs=np.arange(int(px)-R,int(px)+R); ys=np.arange(int(py)-R,int(py)+R)
    D=np.hypot(xs[None,:]-px,ys[:,None]-py); ix=np.ix_(ys%N,xs%N)
    a1=d1[ix];a2=d2[ix];ii=idx[ix]; near=D<a1
    d2[ix]=np.where(near,a1,np.minimum(a2,D)); idx[ix]=np.where(near,i,ii); d1[ix]=np.where(near,D,a1)
pal=np.array([(214,206,190),(236,230,216),(150,142,130),(72,68,64),(120,84,66),(190,176,150)])/255
cols=pal[rng.choice(6,M,p=[.28,.2,.2,.14,.06,.12])]*(1+.1*rng.standard_normal((M,1)))
stone=sm(d2-d1,3,6)*(rng.random(M)<.72)[idx]
c=mix(np.ones((N,N,3))*C(138,130,118)*(1+.05*fbm(60)[...,None]),cols[idx],stone); c*=1-.08*np.clip(fbm(3),0,3)[...,None]
save('teraco',c,stone,.38+.12*(1-stone)+.05*fbm(4),0,.04)
c=np.ones((N,N,3))*C(128,122,113)*(1+.07*fbm(6)[...,None]+.05*fbm(80)[...,None])
save('beton',c,fbm(50),.85,0,.06)
# drátosklo: vlnky ("riffel") a drát 12,5 mm; dlaždice = 0,2 m (16 ok)
P_=N//16; dx=np.minimum(x*N%P_,P_-x*N%P_); dy=np.minimum(y*N%P_,P_-y*N%P_)
w=np.maximum(1-sm(dx,1.2,2.6),1-sm(dy,1.2,2.6)); f=fbm(4)
rgb=mix(np.ones((N,N,3))*C(158,172,162),C(58,56,50),w); a=np.clip(.27+.05*f,.15,.42)*(1-w)+w*.95
Image.fromarray((np.dstack([rgb,a])*255).astype(np.uint8)).save('t/sklo_c.png')
h=np.sin(2*np.pi*32*x)*.9+.5*noise(12); ddx=(np.roll(h,-1,1)-np.roll(h,1,1))*.45; ddy=(np.roll(h,-1,0)-np.roll(h,1,0))*.45
n=np.dstack([-ddx,ddy,np.ones_like(h)]); n/=np.linalg.norm(n,axis=2,keepdims=True)
Image.fromarray(((n*.5+.5)*255).astype(np.uint8)).save('t/sklo_n.jpg',quality=92)
# --- cedulky
F='/usr/share/fonts/opentype/inter/Inter-%s.otf'
def ft(s,w='SemiBold'): return ImageFont.truetype(F%w,s)
def fin(im,name,dirt=.1):
    a=np.asarray(im.convert('RGB')).astype(float)/255; h_,w_=a.shape[:2]
    n=np.asarray(Image.fromarray(fbm(5)).resize((w_,h_)))
    a=a*(1-dirt*np.clip(n*.5+.4,0,1.5))[...,None]*np.array([1,.985,.95]); Image.fromarray((np.clip(a,0,1)*255).astype(np.uint8)).save(f't/{name}.png')
def screw(d,x,y,r=11):
    d.ellipse((x-r,y-r,x+r,y+r),fill=(120,105,80),outline=(50,40,30),width=2); d.line((x-r*.6,y-r*.6,x+r*.6,y+r*.6),fill=(40,32,24),width=4)
W,H=960,620; im=Image.new('RGB',(W,H),(120,26,22)); d=ImageDraw.Draw(im); d.rounded_rectangle((16,16,W-16,H-16),40,fill=(240,236,224))
for cx in(0,W):
    for cy in(0,H): d.ellipse((cx-86,cy-86,cx+86,cy+86),fill=(120,26,22))
R_=(96,26,24)
d.text((W/2,84),'MINISTERSTVO STROJÍRENSTVÍ',font=ft(38),fill=R_,anchor='mm'); d.text((W/2,146),'Z P C H S',font=ft(62,'Bold'),fill=R_,anchor='mm'); d.text((W/2,206),'NÁRODNÍ PODNIK PARDUBICE',font=ft(34),fill=R_,anchor='mm')
for i,(a_,b_) in enumerate([('TYP VÝTAHU:','TOV 250'),('TECH. PODMÍNKY:',''),('VÝROBNÍ ČÍSLO:','4124 0846'),('ROK VÝROBY:','III/IV 1964'),('NOSNOST:','250 kg')]):
    yy=282+i*60; d.text((96,yy),a_,font=ft(38,'Bold' if i in(0,4) else 'SemiBold'),fill=R_,anchor='lm'); d.text((520,yy),b_,font=ft(42,'Bold') if i in(0,4) else ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf',36),fill=(50,44,44),anchor='lm')
for cx in(44,W-44):
    for cy in(44,H-44): screw(d,cx,cy,20)
fin(im,'zpchs')
im=Image.new('RGB',(1000,130),(238,235,224)); d=ImageDraw.Draw(im); d.text((500,66),'VÝTAH  nosnost 250 kg',font=ft(70),fill=(24,22,20),anchor='mm'); screw(d,34,65,12); screw(d,966,65,12); fin(im,'nosnost')
im=Image.new('RGB',(600,840),(240,238,230)); d=ImageDraw.Draw(im); d.rectangle((14,14,586,826),outline=(30,30,30),width=5)
d.text((300,82),'NÁVOD',font=ft(78,'Bold'),fill=(24,24,24),anchor='mm'); d.text((300,146),'K OBSLUZE VÝTAHU',font=ft(44,'Bold'),fill=(24,24,24),anchor='mm')
T=['1. Výtah přivolejte stisknutím','    tlačítka u šachetních dveří.','2. Svítí-li OBSAZENO, vyčkejte.','3. Po vstupu zavřete šachetní','    dveře a zatáhněte mříž.','4. Stiskněte tlačítko patra.','5. V nebezpečí stiskněte STOP.','6. Dětem do 10 let je jízda bez','    doprovodu zakázána.','7. Při požáru nepoužívejte!','','NOSNOST 250 kg – 3 OSOBY']
for i,t in enumerate(T): d.text((52,222+i*48),t,font=ft(31,'Bold' if i==11 else 'Medium'),fill=(24,24,24),anchor='lm')
for cx in(34,566):
    for cy in(34,806): screw(d,cx,cy,12)
fin(im,'navod')
# nerez panely s rytými čísly (průhledná vrstva)
def engr(w_,h_,items,name):
    im=Image.new('RGBA',(w_,h_),(20,20,20,0)); d=ImageDraw.Draw(im)
    for (x_,y_,t,s) in items: d.text((x_,y_),t,font=ft(s,'Bold'),fill=(18,18,18,255),anchor='mm')
    im.save(f't/{name}.png')
S=2400   # px/m
it=[(int(.045*S),int((.045+i*.046)*S),str(11-i),46) for i in range(14)]+[(int(.04*S),int(.725*S),'STOP',34),(int(.04*S),int(.778*S),'ZVONEK',24)]
engr(int(.15*S),int(.83*S),it,'panel_txt'); engr(int(.09*S),int(.24*S),[(108,60,'OBSAZENO',30),(108,300,'VOLAT',34)],'volat_txt')
im=Image.new('RGBA',(256,256),(20,16,12,0)); ImageDraw.Draw(im).text((128,128),'5',font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf',230),fill=(26,20,14,255),anchor='mm'); im.save('t/patro.png')
