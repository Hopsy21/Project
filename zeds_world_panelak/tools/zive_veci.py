# -*- coding: utf-8 -*-
"""Zive veci v panelaku - vse, co slovo ALIVER probudilo k zivotu.

Kanon Zeds World, edice 2.5: ALIVER ozivuje TECHNIKU, ne nabytek.
A nezive veci se netoci dokola o 360 stupnu - kohoutek, trubky ani
ventil se tedy nerotuji, jen se krouti, zivaji a kapou.

Kazdy tvor ma pivot v [0,0,0] (stoji na zemi) a civa smerem +Z.
Spousti se:  python3 zive_veci.py
"""
import os, math, numpy as np, trimesh
from trimesh.creation import box as BOX, cylinder as CYL, icosphere as ICO, cone as CONE
from trimesh.transformations import rotation_matrix as R, translation_matrix as T

VEN = os.path.join(os.path.dirname(os.path.abspath(__file__)),
                   "..", "assets", "models", "zive")
os.makedirs(VEN, exist_ok=True)

def C(r, g, b, a=255): return [r/255., g/255., b/255., a/255.]

# material: barva, drsnost, kovovost, svitivost
MAT = {
 "plech":    (C(226,224,216), .45, .25, 0.0),
 "plech_tm": (C(150,150,152), .50, .45, 0.0),
 "kov":      (C(176,178,182), .32, .90, 0.0),
 "kov_tm":   (C( 96, 98,104), .45, .85, 0.0),
 "mosaz":    (C(196,152, 72), .30, .90, 0.0),
 "med":      (C(176, 98, 52), .35, .85, 0.0),
 "rez":      (C(132, 74, 36), .85, .30, 0.0),
 "cerna":    (C( 26, 26, 28), .55, .20, 0.0),
 "guma":     (C( 40, 40, 44), .95, .00, 0.0),
 "sklo":     (C(170,200,215,110), .06, .00, 0.0),
 "sklo_tm":  (C( 40, 54, 60,170), .10, .00, 0.0),
 "oko":      (C(205, 16, 26), .25, .00, 0.6),
 "zornice":  (C( 10, 10, 12), .30, .00, 0.0),
 "zub":      (C(244,242,232), .35, .00, 0.0),
 "maso":     (C(126, 38, 44), .80, .00, 0.0),
 "zelen":    (C( 74,196, 62), .35, .10, 1.1),
 "zelen_tm": (C( 24, 84, 28), .60, .10, 0.2),
 "zluta":    (C(226,186, 58), .45, .10, 0.3),
 "drevo":    (C(126, 84, 46), .80, .00, 0.0),
 "textil":   (C(120, 38, 38), .95, .00, 0.0),
 "beton":    (C(150,146,138), .95, .00, 0.0),
 "led_mod":  (C( 80,170,240), .20, .00, 1.4),
}

class Tvor:
    """Jeden ozivly kus techniky."""
    def __init__(self, jmeno):
        self.jmeno = jmeno
        self.dily = {}

    def add(self, mat, mesh, rot=None, pos=None, scale=None):
        if scale is not None: mesh.apply_scale(scale)
        if rot is not None: mesh.apply_transform(rot)
        if pos is not None: mesh.apply_transform(T(pos))
        self.dily.setdefault(mat, []).append(mesh)
        return mesh

    # --- zakladni tvary
    def b(self, mat, pos, size, rot=None):
        return self.add(mat, BOX(extents=[max(s, 1e-4) for s in size]), rot, pos)

    def val(self, mat, pos, r, h, osa='y', n=18, rot=None):
        m = CYL(radius=r, height=h, sections=n)
        if osa == 'y': m.apply_transform(R(np.pi/2, [1, 0, 0]))
        elif osa == 'x': m.apply_transform(R(np.pi/2, [0, 1, 0]))
        return self.add(mat, m, rot, pos)

    def kou(self, mat, pos, r, scale=(1, 1, 1), sub=3):
        return self.add(mat, ICO(subdivisions=sub, radius=r), None, pos, scale)

    def kuz(self, mat, pos, r, h, rot=None, n=14):
        return self.add(mat, CONE(radius=r, height=h, sections=n), rot, pos)

    def prst(self, mat, pos, R_=0.1, r=0.02, osa='y', n=16):
        """Prstenec (torus) - tesneni dvirek, priruba, obroucka."""
        dily = []
        for i in range(n):
            a = 2*np.pi*i/n
            if osa == 'y':   p = [pos[0]+R_*np.cos(a), pos[1], pos[2]+R_*np.sin(a)]
            elif osa == 'z': p = [pos[0]+R_*np.cos(a), pos[1]+R_*np.sin(a), pos[2]]
            else:            p = [pos[0], pos[1]+R_*np.cos(a), pos[2]+R_*np.sin(a)]
            dily.append(self.kou(mat, p, r, sub=1))
        return dily

    def sroub(self, mat, pos, r=0.012, h=0.012, osa='z'):
        self.val(mat, pos, r, h, osa, n=6)

    # --- "zive" prvky
    def oko(self, pos, r=0.055, smer=(0, 0, 1), zlost=0.0):
        """Rude oko s cernou zornici a lesklym odleskem."""
        s = np.array(smer, float); s = s/np.linalg.norm(s)
        self.kou("oko", pos, r, (1.0, 1.0 - 0.25*zlost, 1.0), sub=3)
        self.kou("zornice", list(np.array(pos) + s*r*0.62), r*0.52, (1, 1, 0.6), sub=3)
        self.kou("zub", list(np.array(pos) + s*r*0.78 + np.array([r*0.2, r*0.22, 0])),
                 r*0.14, sub=2)

    def vicko(self, pos, r=0.055, smer=(0, 0, 1), mat="plech_tm"):
        """Plechove vicko nad okem - pulmesic."""
        s = np.array(smer, float); s = s/np.linalg.norm(s)
        self.add(mat, BOX(extents=[r*2.3, r*0.5, r*0.5]), R(0.25, [0, 0, 1]),
                 list(np.array(pos) + np.array([0, r*0.85, 0]) + s*r*0.5))

    def zuby(self, a, b_, pocet=9, vel=0.05, dolu=True, mat="zub", stridat=True):
        """Rada zubu podel usecky."""
        a = np.array(a, float); b_ = np.array(b_, float)
        for i in range(pocet):
            t = (i + 0.5)/pocet
            p = a + (b_-a)*t
            sm = -1 if (dolu if not stridat else (dolu if i % 2 == 0 else not dolu)) else 1
            m = CONE(radius=vel*0.5, height=vel*1.9, sections=8)
            m.apply_transform(R(np.pi/2 if sm < 0 else -np.pi/2, [1, 0, 0]))
            self.add(mat, m, None, list(p))

    def chapadlo(self, mat, a, b_, clanku=10, r0=0.035, r1=0.018, prohyb=0.25,
                 bok=0.0):
        """Hadice / kabel / chapadlo s prohnutim."""
        a = np.array(a, float); b_ = np.array(b_, float)
        for i in range(clanku):
            t0, t1 = i/clanku, (i+1)/clanku
            def bod(t):
                p = a + (b_-a)*t
                p[1] -= prohyb*math.sin(math.pi*t)
                p[0] += bok*math.sin(math.pi*t*2)
                return p
            p0, p1 = bod(t0), bod(t1)
            stred = (p0+p1)/2
            d = p1-p0; dl = np.linalg.norm(d)
            if dl < 1e-5: continue
            r = r0 + (r1-r0)*t0
            m = CYL(radius=r, height=dl*1.25, sections=10)
            osa = d/dl
            z = np.array([0, 0, 1.0])
            v = np.cross(z, osa); s = np.linalg.norm(v)
            if s > 1e-6:
                m.apply_transform(R(math.atan2(s, np.dot(z, osa)), v/s))
            self.add(mat, m, None, list(stred))
            if i % 3 == 0:
                self.kou(mat, list(stred), r*1.25, sub=1)

    def mrizka(self, mat, stred, sirka, vyska, lamel=8, hloubka=0.02, svisle=False):
        for i in range(lamel):
            t = (i + 0.5)/lamel
            if svisle:
                self.b(mat, [stred[0]-sirka/2 + t*sirka, stred[1], stred[2]],
                       [sirka/lamel*0.6, vyska, hloubka])
            else:
                self.b(mat, [stred[0], stred[1]-vyska/2 + t*vyska, stred[2]],
                       [sirka, vyska/lamel*0.55, hloubka],
                       rot=R(0.22, [1, 0, 0]))

    def hranate_potrubi(self, mat, body, sir0, sir1, priruby=True):
        """Souvisly hranaty kanal podel drahy bodu - clanky na sebe navazuji."""
        body = [np.array(p, float) for p in body]
        for i in range(len(body)-1):
            p0, p1 = body[i], body[i+1]
            d = p1 - p0
            dl = float(np.linalg.norm(d))
            if dl < 1e-6: continue
            f = i/max(1, len(body)-2)
            sir = sir0 + (sir1-sir0)*f
            m = BOX(extents=[sir, sir, dl*1.04])
            osa = d/dl
            z = np.array([0, 0, 1.0])
            v = np.cross(z, osa); sn = float(np.linalg.norm(v))
            rot = R(math.atan2(sn, float(np.dot(z, osa))), v/sn) if sn > 1e-6 else None
            self.add(mat, m, rot, list((p0+p1)/2))
            if priruby:
                mp = BOX(extents=[sir+0.06, sir+0.06, 0.03])
                self.add(mat, mp, rot, list(p1))
        return body[-1]

    def scena(self):
        S = trimesh.Scene()
        for mat, lst in self.dily.items():
            m = trimesh.util.concatenate(lst)
            col, rough, met, emis = MAT[mat]
            pbr = trimesh.visual.material.PBRMaterial(
                name=mat, baseColorFactor=col, roughnessFactor=rough,
                metallicFactor=met, doubleSided=True,
                alphaMode="BLEND" if col[3] < 1.0 else "OPAQUE")
            if emis > 0:
                pbr.emissiveFactor = [min(1.0, col[0]*emis), min(1.0, col[1]*emis),
                                      min(1.0, col[2]*emis)]
            m.visual = trimesh.visual.TextureVisuals(material=pbr)
            S.add_geometry(m, geom_name="%s__%s" % (self.jmeno, mat))
        return S

TVOROVE = []
def tvor(jmeno):
    t = Tvor(jmeno); TVOROVE.append(t); return t

# ============================================================ 1. PRACKA
t = tvor("pracka_oziva")
# korpus s mirne vyboulenymi boky - dycha
t.b("plech", [0, 0.43, 0], [0.60, 0.85, 0.58])
t.b("plech_tm", [0, 0.86, 0], [0.62, 0.03, 0.60])
for sx in (-1, 1):
    t.b("plech", [sx*0.305, 0.43, 0], [0.02, 0.80, 0.54])
    t.kou("plech", [sx*0.31, 0.45, 0], 0.08, (0.35, 3.6, 3.2), sub=2)   # boule
# noha na kazdem rohu
for sx in (-1, 1):
    for sz in (-1, 1):
        t.val("kov_tm", [sx*0.25, 0.025, sz*0.24], 0.028, 0.05)
# dvirka: prstenec, sklo, buben uvnitr = oko
t.prst("kov", [0, 0.50, 0.295], 0.19, 0.022, osa='z', n=22)
t.prst("guma", [0, 0.50, 0.285], 0.165, 0.018, osa='z', n=20)
t.val("sklo", [0, 0.50, 0.286], 0.158, 0.012, 'z', n=24)
t.val("kov_tm", [0, 0.50, 0.21], 0.15, 0.14, 'z', n=20)       # buben
for i in range(12):                                            # dirky bubnu
    a = 2*np.pi*i/12
    t.val("cerna", [0.11*np.cos(a), 0.50+0.11*np.sin(a), 0.16], 0.012, 0.02, 'z', n=6)
t.oko([0, 0.50, 0.255], 0.085, (0, 0, 1), zlost=0.3)           # oko v bubnu
t.b("kov", [0.20, 0.50, 0.30], [0.05, 0.10, 0.05])             # klika dvirek
# ovladaci panel
t.b("plech_tm", [0, 0.78, 0.30], [0.56, 0.12, 0.03])
t.val("cerna", [-0.20, 0.78, 0.325], 0.045, 0.03, 'z', n=14)   # volic programu
t.b("plech", [-0.20, 0.80, 0.342], [0.012, 0.05, 0.008])
for i in range(5):
    t.b("led_mod" if i % 2 else "zluta", [-0.05+i*0.055, 0.78, 0.323],
        [0.022, 0.022, 0.006])
# zasuvka na prasek - vyplazeny jazyk se zuby
t.b("plech", [0.17, 0.70, 0.40], [0.22, 0.07, 0.22], rot=R(-0.22, [1, 0, 0]))
t.b("maso", [0.17, 0.685, 0.47], [0.17, 0.03, 0.16], rot=R(-0.30, [1, 0, 0]))
t.zuby([0.09, 0.72, 0.50], [0.25, 0.72, 0.50], 7, 0.028)
# hadice vzadu jako chapadla
t.chapadlo("guma", [-0.22, 0.70, -0.30], [-0.55, 0.12, 0.35], 12, 0.035, 0.022, 0.20, 0.10)
t.chapadlo("guma", [0.22, 0.66, -0.30], [0.52, 0.10, 0.30], 12, 0.032, 0.020, 0.22, -0.12)
t.val("mosaz", [-0.55, 0.12, 0.35], 0.03, 0.06, 'z', n=12)
t.val("mosaz", [0.52, 0.10, 0.30], 0.028, 0.06, 'z', n=12)
# napajeci kabel
t.chapadlo("cerna", [0.0, 0.10, -0.30], [0.35, 0.03, -0.55], 10, 0.014, 0.012, 0.06)
# ocka nahore nad panelem
t.oko([-0.14, 0.905, 0.12], 0.045, (0, 0.6, 0.8))
t.oko([0.14, 0.905, 0.12], 0.045, (0, 0.6, 0.8))
t.vicko([-0.14, 0.905, 0.12], 0.045, (0, 0.6, 0.8))
t.vicko([0.14, 0.905, 0.12], 0.045, (0, 0.6, 0.8))

# ============================================================ 2. KABELY A CIPY
t = tvor("kabely_cipy_ozivle")
# hnizdo kabelu
r_ = np.random.default_rng(7)
for i in range(16):
    a0 = r_.uniform(0, 6.28); a1 = a0 + r_.uniform(1.5, 4.0)
    rr = r_.uniform(0.18, 0.42)
    barva = r_.choice(["cerna", "guma", "med", "zelen_tm", "rez"])
    t.chapadlo(barva,
               [rr*np.cos(a0), 0.02, rr*np.sin(a0)],
               [rr*1.9*np.cos(a1), r_.uniform(0.05, 0.55), rr*1.9*np.sin(a1)],
               9, r_.uniform(0.016, 0.03), 0.012, r_.uniform(-0.15, 0.30),
               r_.uniform(-0.1, 0.1))
# jadro: svazek desek plosnych spoju
for i, (ry, h) in enumerate([(0.0, 0.30), (1.1, 0.40), (2.2, 0.24), (3.4, 0.34)]):
    t.b("zelen_tm", [0.05*np.cos(ry), h, 0.05*np.sin(ry)], [0.26, 0.19, 0.012],
        rot=R(ry, [0, 1, 0]) @ R(r_.uniform(-0.3, 0.3), [1, 0, 0]))
    # cipy na desce
    for k in range(4):
        t.b("cerna", [0.05*np.cos(ry)+(k-1.5)*0.055, h+0.03, 0.05*np.sin(ry)+0.012],
            [0.04, 0.035, 0.012], rot=R(ry, [0, 1, 0]))
        for nz in (-1, 1):                                    # nozicky cipu
            for q in range(4):
                t.b("kov", [0.05*np.cos(ry)+(k-1.5)*0.055-0.012+q*0.008,
                            h+0.03, 0.05*np.sin(ry)+0.012+nz*0.022],
                    [0.004, 0.004, 0.012], rot=R(ry, [0, 1, 0]))
    # zlate cestky
    for k in range(6):
        t.b("mosaz", [0.05*np.cos(ry), h-0.06+k*0.022, 0.05*np.sin(ry)+0.007],
            [0.22, 0.004, 0.002], rot=R(ry, [0, 1, 0]))
# konektory jako tlamy se zuby
for sx in (-1, 1):
    t.b("bila" if False else "plech", [sx*0.30, 0.16, 0.22], [0.10, 0.07, 0.05])
    t.zuby([sx*0.30-0.04, 0.165, 0.245], [sx*0.30+0.04, 0.165, 0.245], 5, 0.022)
    for q in range(5):
        t.b("mosaz", [sx*0.30-0.035+q*0.018, 0.145, 0.243], [0.008, 0.02, 0.004])
# oci: dve LED hluboko v hnizde
t.oko([-0.07, 0.46, 0.14], 0.05, (0, 0.3, 1.0), zlost=0.5)
t.oko([0.09, 0.50, 0.11], 0.042, (0, 0.3, 1.0), zlost=0.5)
t.kou("led_mod", [-0.18, 0.30, 0.19], 0.018, sub=2)
t.kou("led_mod", [0.21, 0.22, 0.14], 0.015, sub=2)
t.kou("zluta", [0.02, 0.58, -0.05], 0.016, sub=2)

# ============================================================ 3. TELEVIZOR
t = tvor("televize_oziva")
# telo CRT: vpredu sirsi, vzadu kuzel
t.b("drevo", [0, 0.30, 0], [0.86, 0.58, 0.46])
t.b("plech_tm", [0, 0.30, -0.26], [0.70, 0.46, 0.10])
t.kuz("plech_tm", [0, 0.30, -0.42], 0.22, 0.26, rot=R(-np.pi/2, [1, 0, 0]))
t.val("kov_tm", [0, 0.30, -0.56], 0.05, 0.10, 'z', n=12)
# ramecek a obrazovka (vypoukla)
t.b("cerna", [0, 0.32, 0.232], [0.70, 0.50, 0.02])
t.kou("sklo_tm", [0, 0.32, 0.235], 0.33, (1.0, 0.70, 0.07), sub=3)
t.prst("drevo", [0, 0.32, 0.240], 0.345, 0.028, osa='z', n=26)
# oci primo v obrazovce
t.oko([-0.14, 0.40, 0.265], 0.075, (0, 0.1, 1), zlost=0.4)
t.oko([0.14, 0.40, 0.265], 0.075, (0, 0.1, 1), zlost=0.4)
# tlama pres spodek obrazovky
t.b("maso", [0, 0.16, 0.258], [0.52, 0.09, 0.02])
t.zuby([-0.25, 0.165, 0.272], [0.25, 0.165, 0.272], 11, 0.05)
# knofliky a reproduktor vpravo
t.b("plech", [0.50, 0.30, 0.23], [0.14, 0.52, 0.02])
for i in range(2):
    t.val("cerna", [0.50, 0.46-i*0.10, 0.248], 0.035, 0.03, 'z', n=12)
    t.b("plech", [0.50, 0.48-i*0.10, 0.262], [0.008, 0.04, 0.006])
for i in range(7):
    t.b("cerna", [0.50, 0.16+i*0.012, 0.245], [0.10, 0.005, 0.004])
# anteny jako tykadla
for sx in (-1, 1):
    t.val("kov", [sx*0.16, 0.74, -0.10], 0.012, 0.42, 'y',
          rot=R(sx*0.5, [0, 0, 1]) @ R(-0.3, [1, 0, 0]))
    t.kou("kov", [sx*0.33, 0.93, -0.16], 0.025, sub=2)
t.b("drevo", [0, 0.60, -0.10], [0.16, 0.05, 0.12])
# nozky a ocasni kabel
for sx in (-1, 1):
    for sz in (-1, 1):
        t.val("kov_tm", [sx*0.34, 0.015, sz*0.16], 0.022, 0.03)
t.chapadlo("cerna", [0, 0.08, -0.40], [0.45, 0.02, -0.70], 12, 0.016, 0.012, 0.10, 0.08)

# ============================================================ 4. VENTILACE
t = tvor("ventilace_oziva")
# dráha kanálu: ze zdi nahoře, ohyb dolů a dopředu
draha = [[0, 1.62, -0.42], [0, 1.62, -0.16], [0, 1.60, 0.10], [0, 1.52, 0.34],
         [0, 1.38, 0.56], [0, 1.20, 0.74], [0, 1.02, 0.86], [0, 0.86, 0.94]]
konec = t.hranate_potrubi("plech_tm", draha, 0.50, 0.40)
# kotveni do zdi
t.b("plech", [0, 1.62, -0.44], [0.62, 0.62, 0.05])
for sx in (-1, 1):
    for sy in (-1, 1):
        t.sroub("kov", [sx*0.26, 1.62+sy*0.26, -0.46], 0.012, 0.03, 'z')
# hlava: vyustka s mrizkou na konci drahy
hx, hy, hz = 0.0, 0.80, 1.02
t.b("plech_tm", [hx, hy+0.04, hz-0.04], [0.44, 0.44, 0.18], rot=R(-0.75, [1, 0, 0]))
t.b("plech", [hx, hy, hz+0.04], [0.54, 0.52, 0.03], rot=R(-0.75, [1, 0, 0]))
t.mrizka("plech", [hx, hy, hz+0.05], 0.42, 0.38, lamel=7, hloubka=0.02)
t.zuby([hx-0.19, hy-0.17, hz+0.07], [hx+0.19, hy-0.17, hz+0.07], 9, 0.042)
# vrtule a oko hluboko v kanalu
for i in range(5):
    a = 2*np.pi*i/5
    t.b("kov", [0.11*np.cos(a), hy+0.22+0.11*np.sin(a), hz-0.22],
        [0.10, 0.03, 0.02], rot=R(a, [0, 0, 1]) @ R(0.4, [1, 0, 0]))
t.val("kov_tm", [0, hy+0.22, hz-0.24], 0.04, 0.08, 'z', n=12)
t.oko([0, hy+0.22, hz-0.30], 0.07, (0, -0.3, 1), zlost=0.2)
# ohebne hadice po stranach jako paze - vychazeji z kanalu
for sx in (-1, 1):
    a0 = [sx*0.24, 1.58, -0.05]
    a1 = [sx*0.66, 0.34, 0.60]
    t.chapadlo("plech_tm", a0, a1, 14, 0.058, 0.038, 0.34, sx*0.07)
    for i in range(9):
        f = i/8.0
        p = [a0[0] + (a1[0]-a0[0])*f,
             a0[1] + (a1[1]-a0[1])*f - 0.34*math.sin(math.pi*f),
             a0[2] + (a1[2]-a0[2])*f + 0.07*sx*math.sin(math.pi*f*2)]
        t.prst("plech", p, 0.058-0.020*f, 0.009, osa='z', n=8)
    t.b("plech_tm", a1, [0.14, 0.10, 0.14])
    t.zuby([a1[0]-0.06, a1[1]-0.05, a1[2]+0.07],
           [a1[0]+0.06, a1[1]-0.05, a1[2]+0.07], 5, 0.026)

# ============================================================ 5. POTRUBI
t = tvor("potrubi_ozivle")
# svisle stoupacky
for sx, r in ((-0.16, 0.055), (0.16, 0.045)):
    t.val("rez", [sx, 1.05, 0], r, 2.10)
    for i in range(5):
        t.prst("kov_tm", [sx, 0.25+i*0.45, 0], r+0.012, 0.012, osa='y', n=12)
# vodorovna odbocka s kolenem - ohyba se jako krk
t.val("rez", [0.16, 1.70, 0.16], 0.045, 0.32, 'z')
t.kou("rez", [0.16, 1.70, 0.0], 0.055, sub=2)
t.val("rez", [0.16, 1.62, 0.34], 0.045, 0.28, 'y', rot=R(0.6, [1, 0, 0]))
# ustí s tlamou
t.val("rez", [0.16, 1.38, 0.46], 0.062, 0.12, 'z')
t.prst("kov", [0.16, 1.38, 0.52], 0.075, 0.016, osa='z', n=16)
t.val("cerna", [0.16, 1.38, 0.50], 0.05, 0.06, 'z', n=14)
for i in range(8):
    a = 2*np.pi*i/8
    m = CONE(radius=0.014, height=0.055, sections=7)
    m.apply_transform(R(np.pi/2, [1, 0, 0]))
    m.apply_transform(R(a, [0, 0, 1]))
    t.add("zub", m, None, [0.16+0.052*np.cos(a), 1.38+0.052*np.sin(a), 0.52])
t.oko([0.16, 1.38, 0.44], 0.03, (0, 0, 1), zlost=0.6)
# ventil - kanon: netoci se dokola, jen drzi
t.val("kov_tm", [-0.16, 1.30, 0], 0.07, 0.09, 'y')
t.prst("med", [-0.16, 1.38, 0], 0.11, 0.014, osa='y', n=18)
for i in range(4):
    a = 2*np.pi*i/4
    t.b("med", [-0.16+0.055*np.cos(a), 1.38, 0.055*np.sin(a)],
        [0.11, 0.012, 0.016], rot=R(a, [0, 1, 0]))
# prirubove sroubky
for i in range(6):
    a = 2*np.pi*i/6
    t.sroub("kov", [-0.16+0.085*np.cos(a), 1.255, 0.085*np.sin(a)])
# kapky
for i, (yy, rr) in enumerate([(1.22, 0.012), (1.08, 0.009), (0.92, 0.007)]):
    t.kou("sklo", [0.16, yy, 0.52], rr, (1, 1.5, 1), sub=2)
# oci na stoupacce
t.oko([-0.16, 1.80, 0.06], 0.045, (0, 0.2, 1))
t.oko([-0.16, 1.80, -0.06], 0.045, (0, 0.2, -1))

# ============================================================ 6. KOHOUTEK
t = tvor("kohoutek_ozivy")
# kus umyvadla pod nim
t.b("plech", [0, 0.02, 0.06], [0.52, 0.04, 0.38])
t.val("plech", [0, 0.03, 0.10], 0.14, 0.03, 'y', n=20)
t.val("cerna", [0, 0.025, 0.10], 0.035, 0.02, 'y', n=12)
# telo baterie
t.val("mosaz", [0, 0.09, -0.08], 0.045, 0.12)
t.prst("mosaz", [0, 0.16, -0.08], 0.05, 0.012, osa='y', n=14)
# vyvysena hubice, ohnuta jako krk
t.val("mosaz", [0, 0.26, -0.08], 0.032, 0.22)
t.kou("mosaz", [0, 0.37, -0.08], 0.038, sub=2)
t.val("mosaz", [0, 0.37, -0.01], 0.030, 0.16, 'z', rot=R(0.25, [1, 0, 0]))
t.val("mosaz", [0, 0.345, 0.075], 0.030, 0.10, 'z', rot=R(0.9, [1, 0, 0]))
# tlama na konci hubice
t.val("kov_tm", [0, 0.30, 0.115], 0.040, 0.05, 'y')
t.prst("mosaz", [0, 0.285, 0.115], 0.044, 0.010, osa='y', n=12)
for i in range(7):
    a = 2*np.pi*i/7
    m = CONE(radius=0.008, height=0.034, sections=6)
    m.apply_transform(R(np.pi, [1, 0, 0]))
    t.add("zub", m, None, [0.030*np.cos(a), 0.272, 0.115+0.030*np.sin(a)])
t.kou("maso", [0, 0.30, 0.115], 0.026, (1, 0.6, 1), sub=2)
# kapka, co prave padá
t.kou("sklo", [0, 0.22, 0.115], 0.013, (1, 1.6, 1), sub=2)
t.kou("sklo", [0, 0.13, 0.115], 0.009, (1, 1.4, 1), sub=2)
# kohoutky teplá/studená jako usi
for sx, barva in ((-1, "oko"), (1, "led_mod")):
    t.val("mosaz", [sx*0.12, 0.10, -0.08], 0.022, 0.07, 'x')
    t.val("mosaz", [sx*0.17, 0.10, -0.08], 0.042, 0.02, 'x', n=16)
    for i in range(4):
        a = 2*np.pi*i/4
        t.b("mosaz", [sx*0.18, 0.10+0.032*np.cos(a), -0.08+0.032*np.sin(a)],
            [0.016, 0.055, 0.012], rot=R(a, [1, 0, 0]))
    t.kou(barva, [sx*0.19, 0.10, -0.08], 0.012, sub=2)
# oci na tele baterie
t.oko([-0.028, 0.135, -0.042], 0.024, (-0.3, 0.2, 1))
t.oko([0.028, 0.135, -0.042], 0.024, (0.3, 0.2, 1))

# ============================================================ 7. ZELENE BERUSKY
t = tvor("berusky_toxicke")
rr = np.random.default_rng(42)
def beruska(cx, cz, s=1.0, nat=0.0):
    y = 0.030*s
    t.kou("zelen", [cx, y, cz], 0.055*s, (1.0, 0.62, 1.22), sub=3)     # krovky
    t.b("zelen_tm", [cx, y+0.030*s, cz], [0.004*s, 0.02*s, 0.13*s],
        rot=R(nat, [0, 1, 0]))                                          # sev
    for (ox, oz, rp) in [(-0.025, -0.020, 0.013), (0.025, -0.018, 0.012),
                         (-0.022, 0.028, 0.011), (0.024, 0.030, 0.012),
                         (-0.030, 0.006, 0.009), (0.031, 0.004, 0.009)]:
        t.kou("zelen_tm", [cx+ox*s, y+0.028*s, cz+oz*s], rp*s, (1, 0.4, 1), sub=2)
    t.kou("cerna", [cx, y+0.004*s, cz-0.052*s], 0.030*s, (1, 0.75, 0.85), sub=3)  # hlava
    for sx in (-1, 1):                                                  # oci
        t.kou("oko", [cx+sx*0.014*s, y+0.014*s, cz-0.072*s], 0.009*s, sub=2)
    for sx in (-1, 1):                                                  # tykadla
        t.val("cerna", [cx+sx*0.012*s, y+0.022*s, cz-0.086*s], 0.0025*s, 0.035*s,
              'z', rot=R(sx*0.4, [0, 1, 0]) @ R(-0.5, [1, 0, 0]))
    for i in range(3):                                                  # nozicky
        for sx in (-1, 1):
            t.val("cerna", [cx+sx*0.050*s, y-0.012*s, cz-0.030*s+i*0.030*s],
                  0.0035*s, 0.045*s, 'x', rot=R(sx*0.6, [0, 0, 1]))
    t.kou("zelen", [cx, y+0.052*s, cz], 0.016*s, (1, 0.5, 1), sub=2)    # jedovaty lesk
# hejno
beruska(0.0, 0.0, 1.6, 0.0)
for i in range(11):
    a = rr.uniform(0, 6.28); d = rr.uniform(0.14, 0.42)
    beruska(d*math.cos(a), d*math.sin(a), rr.uniform(0.7, 1.15), rr.uniform(0, 3.14))
# kalu¾ jedu pod nimi
t.val("zelen_tm", [0, 0.002, 0.05], 0.30, 0.004, 'y', n=28)

# ============================================================ 8. LEDNICE
t = tvor("lednice_oziva")
t.b("plech", [0, 0.85, 0], [0.62, 1.70, 0.62])
t.b("plech_tm", [0, 1.705, 0], [0.64, 0.04, 0.64])
t.b("plech", [0, 1.25, 0.315], [0.60, 0.80, 0.02])      # dvirka mraznicky
t.b("plech", [0, 0.44, 0.315], [0.60, 0.84, 0.02])      # dvirka chladnicky
t.b("kov", [0.26, 1.25, 0.335], [0.04, 0.44, 0.03])     # madla
t.b("kov", [0.26, 0.50, 0.335], [0.04, 0.44, 0.03])
t.b("guma", [0, 0.86, 0.322], [0.60, 0.02, 0.01])       # spara mezi dvirky = tlama
t.zuby([-0.26, 0.865, 0.330], [0.26, 0.865, 0.330], 11, 0.042)
t.oko([-0.15, 1.42, 0.332], 0.055, (0, 0.2, 1), zlost=0.2)
t.oko([0.15, 1.42, 0.332], 0.055, (0, 0.2, 1), zlost=0.2)
t.vicko([-0.15, 1.42, 0.332], 0.055); t.vicko([0.15, 1.42, 0.332], 0.055)
for i in range(9):                                      # mrizka kompresoru vzadu
    t.b("kov_tm", [0, 0.30+i*0.07, -0.34], [0.46, 0.012, 0.012])
t.val("cerna", [0, 0.16, -0.26], 0.09, 0.16, 'y', n=14) # kompresor
t.chapadlo("cerna", [0.2, 0.10, -0.32], [0.5, 0.02, -0.6], 10, 0.014, 0.011, 0.08)
for sx in (-1, 1):
    for sz in (-1, 1):
        t.val("kov_tm", [sx*0.26, 0.015, sz*0.26], 0.025, 0.03)

# ============================================================ 9. RADIO
t = tvor("radio_oziva")
t.b("drevo", [0, 0.16, 0], [0.74, 0.32, 0.26])
t.b("drevo", [0, 0.325, 0], [0.76, 0.03, 0.28])
t.b("cerna", [-0.17, 0.17, 0.135], [0.30, 0.22, 0.012])   # reproduktor
for i in range(8):
    t.b("plech_tm", [-0.17, 0.08+i*0.025, 0.142], [0.28, 0.006, 0.004])
t.b("sklo", [0.17, 0.23, 0.135], [0.26, 0.09, 0.012])     # stupnice
t.b("maso", [0.17, 0.23, 0.128], [0.24, 0.07, 0.004])
t.b("oko", [0.17, 0.23, 0.142], [0.006, 0.07, 0.004])     # ladici ryska
for i, x in enumerate((0.07, 0.17, 0.27)):
    t.val("cerna", [x, 0.10, 0.14], 0.030, 0.03, 'z', n=14)
    t.b("plech", [x, 0.115, 0.157], [0.006, 0.022, 0.006])
t.val("kov", [0.30, 0.60, -0.08], 0.008, 0.58, 'y', rot=R(0.35, [0, 0, 1]))  # antena
t.kou("kov", [0.40, 0.88, -0.08], 0.016, sub=2)
t.oko([-0.17, 0.17, 0.148], 0.045, (0, 0, 1), zlost=0.4)  # oko v reproduktoru
t.zuby([-0.30, 0.055, 0.145], [-0.04, 0.055, 0.145], 7, 0.03)
t.chapadlo("cerna", [0, 0.06, -0.14], [0.34, 0.02, -0.42], 9, 0.012, 0.010, 0.06)

# ============================================================ 10. SPORAK
t = tvor("sporak_oziva")
t.b("plech", [0, 0.42, 0], [0.60, 0.84, 0.58])
t.b("plech_tm", [0, 0.85, 0], [0.62, 0.02, 0.60])
for sx in (-1, 1):
    for sz in (-1, 1):                                   # plotynky
        t.val("cerna", [sx*0.14, 0.865, sz*0.14], 0.085, 0.02, 'y', n=18)
        for i in range(3):
            t.prst("kov_tm", [sx*0.14, 0.872, sz*0.14], 0.03+i*0.025, 0.004, osa='y', n=12)
t.val("oko", [-0.14, 0.868, -0.14], 0.07, 0.006, 'y', n=18)   # jedna plotna ziha
t.b("plech_tm", [0, 0.45, 0.30], [0.52, 0.42, 0.03])     # dvirka trouby
t.b("sklo_tm", [0, 0.47, 0.316], [0.40, 0.26, 0.012])
t.b("kov", [0, 0.67, 0.335], [0.50, 0.035, 0.035])       # madlo
t.oko([-0.10, 0.47, 0.326], 0.052, (0, 0, 1), zlost=0.5)  # oci v troube
t.oko([0.10, 0.47, 0.326], 0.052, (0, 0, 1), zlost=0.5)
t.zuby([-0.19, 0.265, 0.320], [0.19, 0.265, 0.320], 9, 0.045)
for i in range(4):                                       # knofliky
    t.val("cerna", [-0.21+i*0.14, 0.78, 0.30], 0.028, 0.03, 'z', n=12)
    t.b("plech", [-0.21+i*0.14, 0.795, 0.317], [0.006, 0.022, 0.006])

# ============================================================ 11. VYSAVAC
t = tvor("vysavac_oziva")
t.kou("oko" if False else "plech", [0, 0.17, 0], 0.22, (1.5, 0.75, 1.0), sub=3)
t.b("plech_tm", [0, 0.30, 0], [0.30, 0.06, 0.24])
t.val("cerna", [0, 0.345, 0], 0.08, 0.05, 'y', n=16)      # navijak
for sx in (-1, 1):
    t.val("guma", [sx*0.26, 0.06, -0.10], 0.055, 0.035, 'x', n=14)   # kolecka
t.val("guma", [0, 0.05, 0.22], 0.045, 0.03, 'x', n=12)
# hadice jako krk, zakoncena hubici s tlamou
# hadice: zvedne se a ohne dopredu, hubice na ni primo navazuje
HZ0 = np.array([0.0, 0.28, 0.20]); HZ1 = np.array([0.06, 0.52, 0.66])
t.chapadlo("guma", list(HZ0), list(HZ1), 14, 0.055, 0.045, -0.26, 0.06)
for i in range(10):
    f = i/9.0
    p = HZ0 + (HZ1-HZ0)*f
    p[1] += 0.26*math.sin(math.pi*f)
    p[0] += 0.06*math.sin(math.pi*f*2)
    t.prst("guma", list(p), 0.055-0.010*f, 0.008, osa='z', n=8)
t.val("plech_tm", [HZ1[0], HZ1[1], HZ1[2]+0.04], 0.05, 0.12, 'z')
t.prst("kov", [HZ1[0], HZ1[1], HZ1[2]+0.10], 0.055, 0.010, osa='z', n=12)
t.b("plech_tm", [HZ1[0], HZ1[1]-0.015, HZ1[2]+0.17], [0.24, 0.055, 0.10],
    rot=R(0.18, [1, 0, 0]))
t.zuby([HZ1[0]-0.11, HZ1[1]-0.035, HZ1[2]+0.21],
       [HZ1[0]+0.11, HZ1[1]-0.035, HZ1[2]+0.21], 7, 0.032)
t.oko([HZ1[0], HZ1[1]+0.035, HZ1[2]+0.14], 0.032, (0, 0.4, 1), zlost=0.5)
t.chapadlo("cerna", [0, 0.12, -0.22], [-0.45, 0.02, -0.46], 10, 0.013, 0.010, 0.08)

# ============================================================ 12. RADIATOR
t = tvor("radiator_oziva")
for i in range(11):                                       # zebra
    x = -0.50 + i*0.10
    t.b("plech", [x, 0.42, 0], [0.055, 0.56, 0.12])
    t.b("plech", [x, 0.42, 0.065], [0.045, 0.52, 0.02])
t.b("plech", [0, 0.70, 0], [1.08, 0.05, 0.14])
t.b("plech", [0, 0.14, 0], [1.08, 0.05, 0.14])
t.val("rez", [-0.56, 0.20, 0], 0.028, 0.30, 'y')          # pripojky
t.val("rez", [0.56, 0.20, 0], 0.028, 0.30, 'y')
t.val("kov_tm", [0.56, 0.38, 0], 0.05, 0.07, 'y')         # ventil
t.prst("med", [0.56, 0.42, 0], 0.07, 0.012, osa='y', n=14)
t.oko([-0.22, 0.52, 0.075], 0.042, (0, 0.2, 1))
t.oko([0.22, 0.52, 0.075], 0.042, (0, 0.2, 1))
t.zuby([-0.34, 0.20, 0.075], [0.34, 0.20, 0.075], 11, 0.035)
for sx in (-1, 1):                                        # drzaky do zdi
    t.b("kov_tm", [sx*0.40, 0.42, -0.10], [0.03, 0.10, 0.10])

# ============================================================ 13. ZARIVKA
t = tvor("zarivka_oziva")
t.b("plech_tm", [0, 2.86, 0], [1.26, 0.09, 0.16])         # teleso u stropu
for sx in (-1, 1):
    t.b("plech", [sx*0.62, 2.84, 0], [0.04, 0.12, 0.14])
t.val("sklo", [0, 2.80, 0], 0.028, 1.18, 'x', n=16)       # trubice
t.val("zluta", [0, 2.80, 0], 0.020, 1.10, 'x', n=12)      # svetlo uvnitr
t.val("kov", [-0.60, 2.80, 0], 0.030, 0.05, 'x', n=12)
t.val("kov", [0.60, 2.80, 0], 0.030, 0.05, 'x', n=12)
t.oko([-0.20, 2.80, 0.035], 0.038, (0, -0.3, 1), zlost=0.7)
t.oko([0.20, 2.80, 0.035], 0.038, (0, -0.3, 1), zlost=0.7)
t.zuby([-0.30, 2.745, 0.05], [0.30, 2.745, 0.05], 9, 0.03)
# visi na dratech a kyve se
for sx in (-1, 1):
    t.val("cerna", [sx*0.40, 2.95, 0], 0.006, 0.14, 'y', rot=R(sx*0.08, [0, 0, 1]))

# ============================================================ 14. TELEFON
t = tvor("telefon_ozivy")
t.b("cerna", [0, 0.05, 0], [0.24, 0.10, 0.20])
t.b("cerna", [0, 0.115, -0.02], [0.22, 0.04, 0.14], rot=R(-0.1, [1, 0, 0]))
t.val("plech", [0, 0.115, 0.055], 0.055, 0.015, 'y', n=20)      # cisel. kotouc
for i in range(10):
    a = 2*np.pi*i/10
    t.val("cerna", [0.038*np.cos(a), 0.124, 0.055+0.038*np.sin(a)], 0.009, 0.006,
          'y', n=8)
# sluchatko lezici navrchu, zveda se jako hlava
t.b("cerna", [0, 0.20, 0.0], [0.22, 0.05, 0.06], rot=R(0.15, [1, 0, 0]))
for sx in (-1, 1):
    t.val("cerna", [sx*0.10, 0.17, 0.0], 0.038, 0.05, 'y', n=14)
t.oko([-0.05, 0.225, 0.035], 0.026, (0, 0.3, 1))
t.oko([0.05, 0.225, 0.035], 0.026, (0, 0.3, 1))
t.zuby([-0.07, 0.185, 0.035], [0.07, 0.185, 0.035], 5, 0.022)
# kroucena snura
for i in range(26):
    f = i/25.0
    a = f*20.0
    t.kou("cerna", [0.12+0.22*f+0.018*math.cos(a), 0.14-0.09*f+0.018*math.sin(a),
                    -0.04+0.10*f], 0.009, sub=1)

# ============================================================ 15. ROZVADEC
t = tvor("rozvadec_ozivy")
t.b("plech_tm", [0, 1.30, -0.06], [0.44, 0.60, 0.14])
t.b("plech", [-0.23, 1.30, 0.06], [0.02, 0.60, 0.12], rot=R(0.5, [0, 1, 0]))
t.b("plech", [0.12, 1.30, 0.12], [0.40, 0.56, 0.02], rot=R(-0.45, [0, 1, 0]))
for i in range(6):                                        # jistice
    t.b("bila" if False else "plech", [-0.14+i*0.055, 1.42, 0.02], [0.045, 0.10, 0.06])
    t.b("cerna", [-0.14+i*0.055, 1.47, 0.055], [0.022, 0.035, 0.02],
        rot=R(0.3 if i % 2 else -0.3, [1, 0, 0]))
t.b("sklo", [0, 1.18, 0.03], [0.18, 0.10, 0.01])          # elektromer
t.b("maso", [0, 1.18, 0.025], [0.16, 0.08, 0.004])
for i in range(5):
    t.b("cerna", [-0.06+i*0.03, 1.18, 0.034], [0.018, 0.05, 0.004])
t.oko([-0.09, 1.56, 0.04], 0.034, (0, 0.2, 1), zlost=0.6)
t.oko([0.09, 1.56, 0.04], 0.034, (0, 0.2, 1), zlost=0.6)
t.zuby([-0.14, 1.09, 0.03], [0.14, 1.09, 0.03], 7, 0.03)
# kabely, co z nej lezou
for sx in (-1, 1):
    t.chapadlo("cerna", [sx*0.20, 1.05, -0.02], [sx*0.52, 0.12, 0.30], 12,
               0.016, 0.012, 0.18, sx*0.06)

# ============================================================ 16. SCHRANKY
t = tvor("schranky_ozivle")
t.b("plech_tm", [0, 0.95, -0.06], [1.10, 0.90, 0.16])
for r_i in range(3):
    for c_i in range(5):
        x = -0.44 + c_i*0.22
        y = 0.65 + r_i*0.30
        t.b("plech", [x, y, 0.025], [0.20, 0.27, 0.015])
        t.b("kov", [x+0.07, y, 0.04], [0.02, 0.05, 0.012])        # zamek
        t.b("cerna", [x, y+0.10, 0.038], [0.14, 0.012, 0.006])    # stěrbina
        if (r_i + c_i) % 4 == 0:                                   # nektera ozila
            t.zuby([x-0.07, y+0.10, 0.045], [x+0.07, y+0.10, 0.045], 5, 0.02)
t.oko([-0.22, 1.25, 0.05], 0.03, (0, 0.2, 1))
t.oko([0.22, 0.95, 0.05], 0.03, (0, 0.2, 1))
t.oko([0.00, 0.65, 0.05], 0.03, (0, 0.2, 1))

# ============================================================ 17. ANTENA
# kanon: na nadrazi spadlo "molo" do batohu a u Mikea doma z nej vznikla
# zradna antena. Tahle stoji na strese panelaku.
t = tvor("antena_oziva")
t.val("kov_tm", [0, 1.10, 0], 0.045, 2.20)
for i in range(4):
    for sx in (-1, 1):
        y = 0.60 + i*0.45
        t.val("kov", [sx*0.01, y, 0], 0.012, 0.50 - i*0.07, 'x',
              rot=R(sx*0.1, [0, 1, 0]))
        t.kou("kov", [sx*(0.26-i*0.035), y, 0], 0.018, sub=2)
t.b("plech_tm", [0, 2.26, 0], [0.16, 0.12, 0.16])
t.kou("maso", [0, 2.40, 0], 0.11, (1.0, 0.85, 1.0), sub=3)   # hlava, co se otevre
t.zuby([-0.08, 2.40, 0.075], [0.08, 2.40, 0.075], 7, 0.04)
t.oko([-0.045, 2.46, 0.085], 0.03, (0, 0.3, 1), zlost=0.8)
t.oko([0.045, 2.46, 0.085], 0.03, (0, 0.3, 1), zlost=0.8)
for i in range(3):                                            # kotvici lanka
    a = 2*np.pi*i/3
    t.chapadlo("kov_tm", [0.35*np.cos(a), 0.02, 0.35*np.sin(a)],
               [0, 1.60, 0], 8, 0.006, 0.005, -0.05)

# ============================================================ 18. NUZ
# Obycejny kuchynsky nuz z panelakove kuchyne: ocelova cepel,
# drevena strenka na tri nyty. Neozil - je to vec do ruky.
t = tvor("nuz")
# cepel: od strenky se rozsiruje a pak se svazuje do spicky
for i in range(14):
    f = i/13.0
    sir = 0.034 + 0.013*math.sin(math.pi*min(1.0, f*1.15)) - 0.030*max(0.0, f-0.72)/0.28
    tl = 0.0030 - 0.0014*f
    t.b("kov", [0, 0.0, 0.035 + f*0.165], [max(sir, 0.003), tl, 0.014])
t.b("kov", [0, -0.012, 0.11], [0.004, 0.022, 0.15])          # hrbet neni, jen zuzeni
for i in range(12):                                           # nabrouseny bril
    f = i/11.0
    sir = 0.034 + 0.013*math.sin(math.pi*min(1.0, f*1.15)) - 0.030*max(0.0, f-0.72)/0.28
    t.b("zub", [0, -0.0, 0.035 + f*0.165], [max(sir, 0.003)*0.14, 0.0016, 0.013],
        rot=None)
t.b("kov", [0, 0, 0.028], [0.046, 0.006, 0.018])              # zaruba
# strenka
for i in range(9):
    f = i/8.0
    t.b("drevo", [0, 0, -0.012 - f*0.105], [0.030 - 0.006*math.sin(math.pi*f),
                                            0.019 - 0.004*f, 0.016])
t.kou("drevo", [0, 0, -0.125], 0.016, (1.0, 0.62, 0.9), sub=2)
for i, z in enumerate((-0.035, -0.070, -0.105)):              # nyty
    t.val("kov", [0, 0, z], 0.004, 0.034, 'y', n=10)
t.b("kov", [0, 0, 0.010], [0.034, 0.0065, 0.016])             # patka cepele

# ============================================================ 19. LOD
# Co Zed hazi po domech. Rezava naklad'ak, delka 92 m.
t = tvor("lod")
D, S, V = 92.0, 14.0, 9.0
# trup: pri dne uzsi, prova se zvedá
for i in range(18):
    f = i/17.0
    x = -D/2 + f*D
    uz = 1.0 - 0.55*max(0.0, (f-0.78)/0.22)**1.4 - 0.35*max(0.0, (0.14-f)/0.14)**1.5
    zdv = 1.6*max(0.0, (f-0.80)/0.20)**1.8
    t.b("plech_tm", [x, V*0.42 + zdv, 0], [D/18*1.02, V*0.84, S*uz])
    t.b("rez", [x, V*0.12 + zdv*0.4, 0], [D/18*1.02, V*0.26, S*uz*1.005])  # pas pod carou
t.kuz("plech_tm", [D/2 + 2.2, V*0.75, 0], S*0.22, 5.0,
      rot=R(np.pi/2, [0, 0, 1]) @ R(np.pi, [1, 0, 0]))        # prova
# paluba a zabradli
t.b("rez", [0, V*0.86, 0], [D*0.99, 0.5, S*0.98])
for sz in (-1, 1):
    for i in range(30):
        x = -D/2 + 1.6 + i*(D-3.2)/29
        t.val("kov_tm", [x, V*0.86 + 0.6, sz*S*0.47], 0.09, 1.2)
    for k in range(3):
        t.val("kov_tm", [0, V*0.86 + 0.35 + k*0.42, sz*S*0.47], 0.07, D-3.2, 'x')
# nakladove jicny
for i in range(4):
    x = -D*0.30 + i*D*0.17
    t.b("rez", [x, V*0.92, 0], [D*0.11, 0.6, S*0.56])
    t.b("plech_tm", [x, V*0.95, 0], [D*0.105, 0.3, S*0.52])
# nadstavba vzadu
t.b("plech", [-D*0.34, V*1.30, 0], [D*0.16, V*0.70, S*0.72])
t.b("plech", [-D*0.34, V*1.72, 0], [D*0.13, V*0.26, S*0.60])
for p in range(3):                                            # okna mustku
    for i in range(9):
        t.b("sklo_tm", [-D*0.34 - D*0.065 + i*D*0.016, V*1.12 + p*V*0.26, S*0.365],
            [D*0.012, V*0.12, 0.3])
t.b("plech_tm", [-D*0.34, V*1.92, 0], [D*0.14, 0.4, S*0.56])  # strecha mustku
# komin
t.val("rez", [-D*0.40, V*2.25, 0], S*0.17, V*0.80)
t.val("cerna", [-D*0.40, V*2.66, 0], S*0.175, 0.5)
t.b("oko", [-D*0.40, V*2.30, S*0.175], [3.0, 2.2, 0.2])       # cerveny pruh
# stozar a jerab
t.val("kov_tm", [D*0.08, V*1.70, 0], 0.4, V*1.7)
t.val("kov_tm", [D*0.08, V*2.30, 0], 0.3, 14.0, 'x', rot=R(0.5, [0, 0, 1]))
t.chapadlo("kov_tm", [D*0.08 + 6.5, V*2.9, 0], [D*0.08 + 7.5, V*0.9, 0], 8, 0.22, 0.18, 0)
# kotva, sroub, kormidlo
t.b("kov_tm", [D*0.44, V*0.60, S*0.33], [2.6, 3.2, 0.4])
t.val("kov_tm", [-D*0.49, V*0.30, 0], 1.2, 1.2, 'x', n=14)
for i in range(4):
    a = 2*np.pi*i/4
    t.b("mosaz", [-D*0.50, V*0.30 + 2.0*np.cos(a), 2.0*np.sin(a)],
        [0.5, 3.6, 1.4], rot=R(a, [1, 0, 0]) @ R(0.4, [0, 1, 0]))
t.b("kov_tm", [-D*0.47, V*0.45, 0], [3.0, 5.0, 0.6])
# zabrane plechy a dira po nárazu v boku
for i in range(7):
    t.b("rez", [-D*0.1 + i*4.0, V*0.5, S*0.49], [3.0, 1.6, 0.2],
        rot=R(0.1*(i % 3 - 1), [1, 0, 0]))

# ============================================================ 20. ZIDLE
t = tvor("zidle_oziva")
# sedak a opera - obycejna kuchynska zidle z panelaku
t.b("drevo", [0, 0.45, 0], [0.44, 0.045, 0.42])
t.b("drevo", [0, 0.47, 0], [0.40, 0.02, 0.38])
t.b("textil", [0, 0.482, 0], [0.37, 0.012, 0.35])
for sz in (-1, 1):
    t.b("drevo", [0, 0.46, sz*0.195], [0.44, 0.05, 0.035])
t.b("drevo", [0, 0.72, -0.19], [0.42, 0.50, 0.035], rot=R(-0.08, [1, 0, 0]))
for i in range(3):                                           # pricky opery
    t.b("drevo", [0, 0.60 + i*0.14, -0.185], [0.38, 0.045, 0.045],
        rot=R(-0.08, [1, 0, 0]))
# nohy - prednimi se opira, zadni pokrcene, jako by se chystala vyrazit
for sx in (-1, 1):
    t.b("drevo", [sx*0.19, 0.225, 0.185], [0.042, 0.45, 0.042],
        rot=R(sx*0.10, [0, 0, 1]) @ R(-0.16, [1, 0, 0]))
    t.b("drevo", [sx*0.19, 0.23, -0.175], [0.042, 0.46, 0.042],
        rot=R(sx*0.06, [0, 0, 1]) @ R(0.22, [1, 0, 0]))
    t.b("drevo", [sx*0.195, 0.14, 0.0], [0.03, 0.03, 0.36])  # spojovaci pricka
    t.kou("drevo", [sx*0.19, 0.012, 0.21], 0.028, (1, 0.6, 1.3), sub=2)
    t.kou("drevo", [sx*0.19, 0.012, -0.20], 0.028, (1, 0.6, 1.3), sub=2)
# tlama pod sedakem
t.b("maso", [0, 0.425, 0.21], [0.36, 0.035, 0.02])
t.zuby([-0.17, 0.428, 0.215], [0.17, 0.428, 0.215], 9, 0.042)
t.zuby([-0.15, 0.468, 0.213], [0.15, 0.468, 0.213], 7, 0.032, dolu=False)
# oci v opere
t.oko([-0.10, 0.80, -0.165], 0.045, (0, 0.1, 1), zlost=0.3)
t.oko([0.10, 0.80, -0.165], 0.045, (0, 0.1, 1), zlost=0.3)
t.vicko([-0.10, 0.80, -0.165], 0.045)
t.vicko([0.10, 0.80, -0.165], 0.045)
# trisky na hranach - driv na ni nekdo sedel
for i in range(6):
    a = (i/6.0)*6.28
    t.b("drevo", [0.20*math.cos(a), 0.44, 0.19*math.sin(a)], [0.05, 0.012, 0.012],
        rot=R(a, [0, 1, 0]) @ R(0.4, [0, 0, 1]))

# ============================================================ 21. SEKERA
# Hasicska sekera, co nosi hrac. Pivot = konec topurka.
t = tvor("sekera")
for i in range(10):                                   # topurko, zuzuje se
    f = i/9.0
    r_h = 0.030 - 0.009*f
    t.b("drevo", [0, 0.055 + f*0.60, 0], [r_h*2.0, 0.072, r_h*1.7])
t.b("drevo", [0, 0.020, 0], [0.078, 0.055, 0.062])    # patka
t.b("cerna", [0, 0.050, 0], [0.082, 0.016, 0.066])
for i in range(7):                                    # koznena omotavka
    t.b("maso", [0, 0.135 + i*0.040, 0], [0.072, 0.034, 0.060])
# hlava: oko, obuch, spic a cepel v jednom kuse
t.b("kov", [0.010, 0.690, 0], [0.090, 0.115, 0.046])  # oko kolem topurka
t.b("kov_tm", [0, 0.755, 0], [0.050, 0.022, 0.056])   # klin v oku
t.b("kov", [-0.075, 0.690, 0], [0.070, 0.135, 0.050]) # obuch
t.b("kov_tm", [-0.112, 0.690, 0], [0.012, 0.140, 0.052])
sp = BOX(extents=[0.100, 0.028, 0.028]); sp.apply_transform(R(0.40, [0, 0, 1]))
t.add("kov", sp, None, [-0.120, 0.755, 0])            # spic
for i in range(9):                                    # cepel: souvisla, siri se
    f = i/8.0
    sir = 0.130 + 0.105*f
    t.b("kov", [0.062 + f*0.115, 0.690 + 0.004*f, 0],
        [0.030, sir, 0.040 - 0.016*f])
t.b("zub", [0.188, 0.694, 0], [0.016, 0.228, 0.022])  # nabrouseny bril na konci
t.b("kov_tm", [0.010, 0.690, 0.024], [0.060, 0.060, 0.004])   # vyrazeny znak

# ============================================================ EXPORT
def uloz(scena, cesta):
    scena.export(cesta)
    return os.path.getsize(cesta)

celkem_tris = 0
vse = trimesh.Scene()
odsazeni = 0.0
print("%-24s %8s %7s" % ("tvor", "trojuh.", "kB"))
print("-"*42)
for tv in TVOROVE:
    s = tv.scena()
    tris = sum(len(g.faces) for g in s.geometry.values())
    celkem_tris += tris
    kb = uloz(s, os.path.join(VEN, tv.jmeno + ".glb")) // 1024
    print("%-24s %8d %7d" % (tv.jmeno, tris, kb))
    # do spolecne sceny vedle sebe
    for jm, g in s.geometry.items():
        g2 = g.copy()
        g2.apply_transform(T([odsazeni, 0, 0]))
        vse.add_geometry(g2, geom_name=jm)
    odsazeni += 2.2
uloz(vse, os.path.join(VEN, "_vsichni_zivi.glb"))
print("-"*42)
print("tvoru: %d   trojuhelniku celkem: %d" % (len(TVOROVE), celkem_tris))
