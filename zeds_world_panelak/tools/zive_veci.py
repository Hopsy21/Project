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

    def zb(self, mat, pos, size, r=0.02, n=8):
        """Zaobleny kvadr - telo spotrebice nema ostre hrany."""
        x, y, z = size
        self.b(mat, pos, [x-2*r, y, z-2*r])
        self.b(mat, pos, [x, y-2*r, z-2*r])
        self.b(mat, pos, [x-2*r, y-2*r, z])
        for sx in (-1, 1):
            for sy in (-1, 1):
                self.val(mat, [pos[0]+sx*(x/2-r), pos[1]+sy*(y/2-r), pos[2]],
                         r, z-2*r, 'z', n=n)
            for sz in (-1, 1):
                self.val(mat, [pos[0]+sx*(x/2-r), pos[1], pos[2]+sz*(z/2-r)],
                         r, y-2*r, 'y', n=n)
        for sy in (-1, 1):
            for sz in (-1, 1):
                self.val(mat, [pos[0], pos[1]+sy*(y/2-r), pos[2]+sz*(z/2-r)],
                         r, x-2*r, 'x', n=n)
        for sx in (-1, 1):
            for sy in (-1, 1):
                for sz in (-1, 1):
                    self.kou(mat, [pos[0]+sx*(x/2-r), pos[1]+sy*(y/2-r),
                                   pos[2]+sz*(z/2-r)], r, sub=1)

    def trubka(self, mat, body, r, n=14, kolena=True):
        """Kulata trubka podel drahy, v ohybech koule - spoj je plynuly."""
        body = [np.array(p, float) for p in body]
        for i in range(len(body)-1):
            p0, p1 = body[i], body[i+1]
            d = p1-p0; dl = float(np.linalg.norm(d))
            if dl < 1e-6: continue
            m = CYL(radius=r, height=dl, sections=n)
            osa = d/dl; z = np.array([0, 0, 1.0])
            v = np.cross(z, osa); sn = float(np.linalg.norm(v))
            rot = R(math.atan2(sn, float(np.dot(z, osa))), v/sn) if sn > 1e-6 else None
            self.add(mat, m, rot, list((p0+p1)/2))
            if kolena and 0 < i < len(body)-1:
                self.kou(mat, list(p0), r*1.04, sub=2)
        if kolena:
            for p in (body[0], body[-1]):
                self.kou(mat, list(p), r*1.04, sub=2)

    def oko_zapustene(self, pos, r=0.04, smer=(0, 0, 1), mat_duhovka="oko"):
        """Oko zapustene do tmave jamky - nevypada jako nalepeny micek."""
        s = np.array(smer, float); s = s/np.linalg.norm(s)
        self.kou("cerna", pos, r*1.35, (1, 1, 0.55), sub=2)
        self.kou(mat_duhovka, list(np.array(pos) + s*r*0.45), r*0.95,
                 (1, 1, 0.5), sub=3)
        self.kou("zornice", list(np.array(pos) + s*r*0.80), r*0.46, (1, 1, 0.4), sub=2)
        self.kou("zub", list(np.array(pos) + s*r*0.95
                             + np.array([r*0.25, r*0.26, 0])), r*0.11, sub=1)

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
r_ = np.random.default_rng(7)
# svazek silovych kabelu - cerna a seda guma, ne drevo
for i in range(14):
    a0 = r_.uniform(0, 6.28); a1 = a0 + r_.uniform(1.2, 3.4)
    d0 = r_.uniform(0.10, 0.30); d1 = r_.uniform(0.35, 0.60)
    barva = ["cerna", "guma", "cerna", "plech_tm"][i % 4]
    t.chapadlo(barva, [d0*np.cos(a0), 0.015, d0*np.sin(a0)],
               [d1*np.cos(a1), r_.uniform(0.05, 0.40), d1*np.sin(a1)],
               10, r_.uniform(0.012, 0.022), 0.010, r_.uniform(-0.06, 0.16),
               r_.uniform(-0.08, 0.08))
# zvednuta "hlava" svazku
t.chapadlo("cerna", [0, 0.04, -0.05], [0.04, 0.46, 0.14], 10, 0.045, 0.030, -0.10)
t.chapadlo("guma", [0.05, 0.04, 0.02], [-0.06, 0.40, 0.16], 9, 0.035, 0.024, -0.08)
# plochy kabel (ribbon) jako jazyk
for i in range(10):
    f = i/9.0
    t.b("plech_tm", [0.02+0.16*f, 0.30-0.12*f+0.10*math.sin(math.pi*f), 0.20+0.22*f],
        [0.085, 0.004, 0.030], rot=R(0.5*f, [1, 0, 0]) @ R(0.3*f, [0, 1, 0]))
# zakladni deska jako hrudni kost
t.b("zelen_tm", [0, 0.26, -0.02], [0.30, 0.34, 0.014], rot=R(0.12, [1, 0, 0]))
for k in range(9):                                  # zlate cestky
    t.b("mosaz", [-0.12+k*0.03, 0.26, -0.013], [0.004, 0.30, 0.002],
        rot=R(0.12, [1, 0, 0]))
for k in range(7):
    t.b("mosaz", [0, 0.12+k*0.045, -0.013], [0.28, 0.003, 0.002], rot=R(0.12, [1, 0, 0]))
# procesor uprostred
t.b("plech_tm", [0, 0.28, -0.030], [0.095, 0.095, 0.010], rot=R(0.12, [1, 0, 0]))
t.b("cerna", [0, 0.28, -0.038], [0.070, 0.070, 0.006], rot=R(0.12, [1, 0, 0]))
for i in range(8):                                  # chladic
    t.b("kov", [-0.035+i*0.010, 0.28, -0.048], [0.004, 0.085, 0.016],
        rot=R(0.12, [1, 0, 0]))
# mensi cipy s nozickami
for (cx, cy) in [(-0.10, 0.15), (0.10, 0.16), (-0.09, 0.39), (0.10, 0.38)]:
    t.b("cerna", [cx, cy, -0.026], [0.058, 0.026, 0.009], rot=R(0.12, [1, 0, 0]))
    for nz in (-1, 1):
        for q in range(6):
            t.b("kov", [cx-0.022+q*0.009, cy+nz*0.016, -0.024],
                [0.003, 0.009, 0.003], rot=R(0.12, [1, 0, 0]))
# kondenzatory
for (cx, cy, h) in [(-0.11, 0.27, 0.030), (0.11, 0.26, 0.024), (0.04, 0.42, 0.020)]:
    t.val("plech_tm", [cx, cy, -0.028-h/2], 0.011, h, 'z', n=10, rot=R(0.12, [1, 0, 0]))
    t.val("cerna", [cx, cy, -0.028-h], 0.011, 0.004, 'z', n=10)
# konektory jako tlamy
for sx in (-1, 1):
    t.b("plech", [sx*0.21, 0.10, 0.12], [0.085, 0.055, 0.045])
    for q in range(6):
        t.b("mosaz", [sx*0.21-0.030+q*0.012, 0.088, 0.140], [0.005, 0.016, 0.004])
    t.zuby([sx*0.21-0.032, 0.118, 0.142], [sx*0.21+0.032, 0.118, 0.142], 5, 0.018)
# oci
t.oko_zapustene([-0.055, 0.40, 0.012], 0.034, (0, 0.25, 1))
t.oko_zapustene([0.062, 0.42, 0.010], 0.030, (0, 0.25, 1))
t.kou("led_mod", [-0.15, 0.22, 0.10], 0.012, sub=2)
t.kou("zluta", [0.17, 0.30, 0.04], 0.010, sub=2)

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
# dve stoupacky v rohu, pozinkovane, s objimkami do zdi
for sx, r_t, barva in ((-0.15, 0.045, "kov_tm"), (0.14, 0.036, "rez")):
    t.trubka(barva, [[sx, 0.0, 0], [sx, 2.20, 0]], r_t, n=16)
    for i in range(5):
        y = 0.28 + i*0.46
        t.prst("kov", [sx, y, 0], r_t+0.014, 0.012, osa='y', n=14)   # objimka
        t.b("kov_tm", [sx, y, -0.085], [0.05, 0.05, 0.09])            # drzak do zdi
        t.sroub("kov", [sx, y, -0.132], 0.009, 0.012, 'z')
    # svar kazdych 0.7 m
    for i in range(3):
        t.prst(barva, [sx, 0.55 + i*0.70, 0], r_t+0.005, 0.006, osa='y', n=14)
# odbocka s kolenem: nahoru, do strany a dopredu - plynuly ohyb
draha = [[0.14, 1.62, 0], [0.14, 1.74, 0], [0.14, 1.80, 0.10],
         [0.14, 1.74, 0.26], [0.14, 1.56, 0.40], [0.14, 1.36, 0.46]]
t.trubka("rez", draha, 0.036, n=14)
t.prst("kov", [0.14, 1.62, 0], 0.052, 0.012, osa='y', n=14)
# usti s tlamou
t.trubka("rez", [[0.14, 1.36, 0.46], [0.14, 1.34, 0.54]], 0.050, n=16)
t.prst("kov", [0.14, 1.335, 0.555], 0.064, 0.013, osa='z', n=18)
t.val("cerna", [0.14, 1.335, 0.545], 0.042, 0.03, 'z', n=16)
for i in range(9):
    a = 2*np.pi*i/9
    m = CONE(radius=0.011, height=0.048, sections=7)
    m.apply_transform(R(np.pi/2, [1, 0, 0]))
    m.apply_transform(R(a, [0, 0, 1]))
    t.add("zub", m, None, [0.14+0.045*np.cos(a), 1.335+0.045*np.sin(a), 0.556])
t.oko_zapustene([0.14, 1.335, 0.50], 0.026, (0, 0, 1))
# ventil - kanon: netoci se, jen tam je
t.val("kov_tm", [-0.15, 1.24, 0], 0.062, 0.085, 'y', n=16)
t.prst("kov", [-0.15, 1.20, 0], 0.066, 0.010, osa='y', n=14)
t.prst("med", [-0.15, 1.33, 0], 0.095, 0.013, osa='y', n=18)
for i in range(5):
    a = 2*np.pi*i/5
    t.b("med", [-0.15+0.048*np.cos(a), 1.33, 0.048*np.sin(a)],
        [0.095, 0.011, 0.014], rot=R(a, [0, 1, 0]))
t.val("med", [-0.15, 1.335, 0], 0.016, 0.022, 'y', n=10)
for i in range(6):
    a = 2*np.pi*i/6
    t.sroub("kov", [-0.15+0.078*np.cos(a), 1.197, 0.078*np.sin(a)], 0.008, 0.01, 'y')
# izolace na kousku stoupacky
for i in range(6):
    t.prst("plech", [-0.15, 1.72+i*0.055, 0], 0.062, 0.022, osa='y', n=14)
# kapky pod ustim
for (yy, rr) in ((1.26, 0.011), (1.14, 0.008), (1.02, 0.006)):
    t.kou("sklo", [0.14, yy, 0.555], rr, (1, 1.5, 1), sub=2)
t.val("rez", [0.14, 0.004, 0.55], 0.07, 0.004, 'y', n=18)      # loužička
# oci na stoupacce
t.oko_zapustene([-0.15, 1.86, 0.042], 0.034, (0, 0.2, 1))
t.oko_zapustene([-0.15, 1.86, -0.042], 0.034, (0, 0.2, -1))

# ============================================================ 6. KOHOUTEK
t = tvor("kohoutek_ozivy")
# umyvadlo: misa s okrajem, ne placka
t.val("plech", [0, 0.062, 0.06], 0.245, 0.030, 'y', n=30)       # deska umyvadla
t.val("plech", [0, 0.078, 0.06], 0.238, 0.012, 'y', n=30)       # lem
t.val("plech", [0, 0.084, 0.06], 0.222, 0.010, 'y', n=30)
for i in range(9):                                              # vybrana misa
    f = i/8.0
    t.val("plech", [0, 0.074-f*0.058, 0.06], 0.205-f*0.135, 0.012, 'y', n=26)
t.val("cerna", [0, 0.016, 0.06], 0.028, 0.012, 'y', n=14)      # odpad
t.prst("kov", [0, 0.020, 0.06], 0.030, 0.005, osa='y', n=12)
# telo baterie - chromovane, stihle
t.val("kov", [0, 0.085, -0.13], 0.034, 0.075, 'y', n=20)
t.prst("kov", [0, 0.050, -0.13], 0.040, 0.009, osa='y', n=18)
t.val("kov", [0, 0.170, -0.13], 0.026, 0.110, 'y', n=18)
# hubice: plynuly oblouk dopredu
oblouk = [[0, 0.225, -0.13], [0, 0.258, -0.118], [0, 0.272, -0.085],
          [0, 0.272, -0.040], [0, 0.262, -0.005], [0, 0.240, 0.018]]
t.trubka("kov", oblouk, 0.020, n=16)
# perlator = tlama
t.val("kov", [0, 0.222, 0.018], 0.027, 0.028, 'y', n=18)
t.prst("kov", [0, 0.207, 0.018], 0.030, 0.007, osa='y', n=16)
t.val("cerna", [0, 0.205, 0.018], 0.021, 0.008, 'y', n=14)
for i in range(8):
    a = 2*np.pi*i/8
    m = CONE(radius=0.0065, height=0.028, sections=6)
    m.apply_transform(R(np.pi, [1, 0, 0]))
    t.add("zub", m, None, [0.021*np.cos(a), 0.190, 0.018+0.021*np.sin(a)])
t.kou("maso", [0, 0.206, 0.018], 0.016, (1, 0.55, 1), sub=2)
# kapky
t.kou("sklo", [0, 0.150, 0.018], 0.010, (1, 1.5, 1), sub=2)
t.kou("sklo", [0, 0.098, 0.018], 0.007, (1, 1.35, 1), sub=2)
# krizove kohouty po stranach
for sx, barva in ((-1, "oko"), (1, "led_mod")):
    t.val("kov", [sx*0.075, 0.095, -0.13], 0.016, 0.085, 'x', n=14)
    t.val("kov", [sx*0.125, 0.095, -0.13], 0.030, 0.014, 'x', n=16)
    for i in range(4):
        a = np.pi*i/4
        t.b("kov", [sx*0.133, 0.095+0.030*np.cos(a), -0.13+0.030*np.sin(a)],
            [0.010, 0.062, 0.010], rot=R(a, [1, 0, 0]))
    t.kou(barva, [sx*0.141, 0.095, -0.13], 0.010, sub=2)
# oci na tele baterie
t.oko_zapustene([-0.021, 0.128, -0.100], 0.019, (-0.3, 0.1, 1))
t.oko_zapustene([0.021, 0.128, -0.100], 0.019, (0.3, 0.1, 1))

# ============================================================ 7. ZELENE BERUSKY
t = tvor("berusky_toxicke")
rr = np.random.default_rng(42)
def beruska(cx, cz, s=1.0, nat=0.0):
    """Electro green lady bug - kanon, faze 4: otrava babicky."""
    rot = R(nat, [0, 1, 0])
    def P(x, y, z):
        v = np.array([x*s, y*s, z*s, 1.0])
        v = rot @ v
        return [cx+v[0], v[1], cz+v[2]]
    y0 = 0.022*s
    # krovky: klenuta kopule, delsi nez sirsi
    t.kou("zelen", P(0, 0.020, 0.012), 0.062*s, (0.92, 0.78, 1.18), sub=3)
    t.kou("zelen", P(0, 0.016, 0.045), 0.040*s, (0.80, 0.62, 0.85), sub=2)   # zadecek
    # sev mezi krovkami
    t.b("zelen_tm", P(0, 0.078, 0.012), [0.004*s, 0.012*s, 0.125*s], rot=rot)
    # cerne tecky
    for (ox, oz, rp) in [(-0.028, -0.012, 0.014), (0.028, -0.010, 0.013),
                         (-0.024, 0.030, 0.012), (0.026, 0.032, 0.012),
                         (-0.034, 0.012, 0.010), (0.034, 0.010, 0.010),
                         (0.0, 0.055, 0.009)]:
        t.kou("cerna", P(ox, 0.052, oz+0.012), rp*s, (1, 0.45, 1.1), sub=2)
    # stitek (pronotum) a hlava
    t.kou("cerna", P(0, 0.028, -0.048), 0.040*s, (1.05, 0.55, 0.70), sub=3)
    t.kou("zelen", P(-0.022, 0.040, -0.052), 0.011*s, (1, 0.5, 1), sub=2)
    t.kou("zelen", P(0.022, 0.040, -0.052), 0.011*s, (1, 0.5, 1), sub=2)
    t.kou("cerna", P(0, 0.020, -0.082), 0.026*s, (1.0, 0.80, 0.85), sub=3)
    # oci a tykadla
    for sx in (-1, 1):
        t.kou("oko", P(sx*0.017, 0.026, -0.098), 0.008*s, sub=2)
        t.kou("zornice", P(sx*0.017, 0.026, -0.104), 0.004*s, sub=1)
        t.trubka("cerna", [P(sx*0.012, 0.034, -0.096),
                           P(sx*0.024, 0.050, -0.124),
                           P(sx*0.040, 0.044, -0.140)], 0.0028*s, n=6)
    # nozicky se dvema klouby
    for i, zz in enumerate((-0.052, -0.012, 0.030)):
        for sx in (-1, 1):
            k1 = P(sx*0.034, 0.024, zz)
            k2 = P(sx*0.062, 0.016, zz + sx*0.004)
            k3 = P(sx*0.072, 0.0, zz + 0.014)
            t.trubka("cerna", [k1, k2, k3], 0.0038*s, n=6)
    # jedovaty lesk a kapka jedu
    t.kou("zelen", P(0, 0.090, 0.012), 0.016*s, (1, 0.42, 1), sub=2)
    if s > 1.0:
        t.kou("zelen", P(0.02, 0.006, -0.10), 0.010*s, (1, 1.4, 1), sub=2)
beruska(0.0, 0.0, 1.7, 0.2)
for i in range(10):
    a = rr.uniform(0, 6.28); d = rr.uniform(0.16, 0.44)
    beruska(d*math.cos(a), d*math.sin(a), rr.uniform(0.75, 1.2), rr.uniform(0, 6.28))
# kaluz jedu
t.val("zelen_tm", [0, 0.0015, 0.04], 0.33, 0.003, 'y', n=30)
t.val("zelen", [0, 0.0030, 0.04], 0.18, 0.002, 'y', n=24)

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
Y = 2.74
# plechove korytko s odraznou plochou
t.b("plech_tm", [0, Y+0.120, 0], [1.26, 0.030, 0.15])           # strop korytka
for sz in (-1, 1):                                               # sikme boky
    t.b("plech_tm", [0, Y+0.072, sz*0.098], [1.26, 0.115, 0.016],
        rot=R(sz*0.55, [1, 0, 0]))
t.b("plech", [0, Y+0.112, 0], [1.22, 0.004, 0.13])              # odrazka
for sx in (-1, 1):                                               # celni vika
    t.b("plech_tm", [sx*0.625, Y+0.068, 0], [0.026, 0.135, 0.20])
    t.val("kov", [sx*0.60, Y, 0], 0.022, 0.05, 'x', n=14)        # objimka
    for q in (-1, 1):
        t.val("kov", [sx*0.585, Y+q*0.006, 0], 0.004, 0.02, 'x', n=6)  # kolicky
# trubice se sklenenym koncem
t.val("sklo", [0, Y, 0], 0.019, 1.16, 'x', n=18)
t.val("zluta", [0, Y, 0], 0.014, 1.12, 'x', n=14)
t.val("plech", [-0.56, Y, 0], 0.020, 0.03, 'x', n=14)
t.val("plech", [0.56, Y, 0], 0.020, 0.03, 'x', n=14)
# startér a predradnik
t.val("plech", [0.30, Y+0.040, 0.06], 0.016, 0.040, 'y', n=12)
t.b("plech_tm", [-0.15, Y+0.150, 0], [0.22, 0.040, 0.06])
# oci v korytku a zuby na okraji
t.oko_zapustene([-0.19, Y+0.012, 0.072], 0.030, (0, -0.25, 1))
t.oko_zapustene([0.19, Y+0.012, 0.072], 0.030, (0, -0.25, 1))
t.zuby([-0.30, Y-0.030, 0.082], [0.30, Y-0.030, 0.082], 9, 0.028)
# zaveseni na dvou retizcich ke stropu
for sx in (-1, 1):
    for i in range(9):
        t.prst("kov_tm", [sx*0.42, Y+0.150+i*0.022, 0], 0.009, 0.0022,
               osa='x' if i % 2 else 'z', n=8)
    t.b("plech_tm", [sx*0.42, Y+0.355, 0], [0.05, 0.018, 0.05])

# ============================================================ 14. TELEFON
t = tvor("telefon_ozivy")
# telo: zaobleny klin, vzadu vyssi
t.zb("cerna", [0, 0.055, 0.01], [0.235, 0.085, 0.215], r=0.022, n=8)
t.zb("cerna", [0, 0.105, -0.055], [0.225, 0.075, 0.095], r=0.020, n=8)
for sx in (-1, 1):                                   # nozky
    for sz in (-1, 1):
        t.val("guma", [sx*0.085, 0.010, 0.01+sz*0.075], 0.010, 0.016)
# cislovy kotouc se seti dirkami
t.val("plech_tm", [0, 0.100, 0.045], 0.062, 0.010, 'y', n=26)
t.val("cerna", [0, 0.106, 0.045], 0.054, 0.004, 'y', n=24)
for i in range(10):
    a = -0.5 + 2*np.pi*i/13
    t.val("cerna", [0.040*np.sin(a), 0.108, 0.045+0.040*np.cos(a)], 0.009, 0.010,
          'y', n=10)
    t.prst("plech", [0.040*np.sin(a), 0.108, 0.045+0.040*np.cos(a)], 0.011, 0.002,
           osa='y', n=8)
t.val("plech", [0, 0.112, 0.045], 0.016, 0.006, 'y', n=14)   # stred kotouce
t.b("kov", [0.052, 0.108, 0.078], [0.012, 0.008, 0.022], rot=R(0.5, [0, 1, 0]))  # zarazka
# vidlice
for sx in (-1, 1):
    t.b("cerna", [sx*0.072, 0.152, -0.055], [0.030, 0.030, 0.050])
# sluchatko: dva sirsi konce a tenci stred, zvednute jako hlava
t.zb("cerna", [0, 0.205, -0.045], [0.072, 0.048, 0.060], r=0.016, n=8)   # naslouchatko
t.zb("cerna", [0, 0.196, 0.075], [0.066, 0.044, 0.056], r=0.015, n=8)    # mluvitko
for i in range(7):                                                        # rukojet
    f = i/6.0
    t.b("cerna", [0, 0.206+0.018*math.sin(math.pi*f), -0.045+f*0.12],
        [0.034, 0.024, 0.022])
t.val("plech_tm", [0, 0.185, 0.080], 0.024, 0.006, 'y', n=16)            # mrizka mluvitka
for i in range(6):
    a = 2*np.pi*i/6
    t.val("cerna", [0.012*np.cos(a), 0.182, 0.080+0.012*np.sin(a)], 0.003, 0.006,
          'y', n=6)
# oci a zuby na sluchatku
t.oko_zapustene([-0.026, 0.228, -0.062], 0.019, (-0.2, 0.3, -1))
t.oko_zapustene([0.026, 0.228, -0.062], 0.019, (0.2, 0.3, -1))
t.zuby([-0.026, 0.186, 0.098], [0.026, 0.186, 0.098], 5, 0.018)
# kroucena snura: pravidelna spirala od tela ke sluchatku
for i in range(44):
    f = i/43.0
    a = f*26.0
    t.kou("cerna", [0.105 + 0.11*f + 0.019*math.cos(a),
                    0.115 - 0.055*f + 0.019*math.sin(a),
                    -0.02 + 0.07*f], 0.0075, sub=1)
# privodni snura do zdi
t.chapadlo("cerna", [-0.10, 0.040, -0.10], [-0.40, 0.012, -0.28], 10, 0.009, 0.008, 0.05)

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
# Kanon: sirenove "molo" se u Mikea doma udelalo antenou. Tahle stoji
# na strese panelaku a tvari se, ze chyta signal.
t = tvor("antena_oziva")
# stozar z trubky s patkou a vzperami
t.trubka("kov_tm", [[0, 0.0, 0], [0, 2.30, 0]], 0.032, n=16)
t.val("kov_tm", [0, 0.012, 0], 0.16, 0.024, 'y', n=20)
for i in range(4):
    a = 2*np.pi*i/4 + 0.4
    t.sroub("kov", [0.12*np.cos(a), 0.026, 0.12*np.sin(a)], 0.010, 0.016, 'y')
    t.trubka("kov_tm", [[0.115*np.cos(a), 0.035, 0.115*np.sin(a)],
                        [0.030*np.cos(a), 0.62, 0.030*np.sin(a)]], 0.011, n=8)
# nosnik (boom) a prvky - klasicka Yagi
t.trubka("kov", [[0, 1.95, -0.52], [0, 1.95, 0.62]], 0.018, n=14)
delky = [0.78, 0.74, 0.62, 0.54, 0.48, 0.42, 0.38, 0.34]
for i, d in enumerate(delky):
    z = -0.44 + i*0.135
    t.trubka("kov", [[-d/2, 1.95, z], [d/2, 1.95, z]], 0.008, n=10)
    t.b("plech_tm", [0, 1.95, z], [0.030, 0.026, 0.026])
# reflektor vzadu: mrizka
for i in range(5):
    t.trubka("kov", [[-0.42, 1.95-0.18+i*0.09, -0.50],
                     [0.42, 1.95-0.18+i*0.09, -0.50]], 0.006, n=8)
for sx in (-1, 1):
    t.trubka("kov", [[sx*0.40, 1.77, -0.50], [sx*0.40, 2.13, -0.50]], 0.006, n=8)
# svorka na stozar a svod
t.b("kov_tm", [0, 1.95, 0.0], [0.07, 0.08, 0.07])
t.chapadlo("cerna", [0.03, 1.90, 0.04], [0.16, 0.30, 0.22], 14, 0.009, 0.008, 0.12)
# hlava nahore - to, co se tvari jako anténní krabička
t.b("plech_tm", [0, 2.34, 0], [0.13, 0.10, 0.13])
t.kou("maso", [0, 2.45, 0], 0.095, (1.0, 0.92, 1.05), sub=3)
t.zuby([-0.065, 2.45, 0.070], [0.065, 2.45, 0.070], 7, 0.034)
t.oko_zapustene([-0.038, 2.50, 0.078], 0.024, (0, 0.3, 1))
t.oko_zapustene([0.038, 2.50, 0.078], 0.024, (0, 0.3, 1))
# kotvici lanka
for i in range(3):
    a = 2*np.pi*i/3 + 0.9
    t.trubka("kov_tm", [[0.46*np.cos(a), 0.02, 0.46*np.sin(a)],
                        [0.012*np.cos(a), 1.70, 0.012*np.sin(a)]], 0.004, n=6)

# ============================================================ 18. NUZ
# Kuchynsky nuz z panelakove kuchyne. Cepel ma hrbet, bricho a spicku,
# strenka je ze dvou drevenych stranic na tri nyty.
t = tvor("nuz")
L = 0.195                                          # delka cepele
def profil(f):
    """sirka cepele v podilu delky: u zaruby nejsirsi, pak do spicky"""
    if f < 0.70:
        return 0.040 - 0.004*f
    return 0.037 * max(0.0, 1.0 - (f-0.70)/0.30)**0.85
for i in range(26):
    f = i/25.0
    sir = max(profil(f), 0.0025)
    tl = 0.0026 - 0.0013*f                         # ztencuje se ke spicce
    y_s = -0.004*max(0.0, f-0.55)                  # hrbet klesa ke spicce
    t.b("kov", [0, y_s + sir*0.5 - 0.020, 0.030 + f*L], [tl, sir, L/26*1.05])
    # nabrouseny bril po spodni hrane
    t.b("zub", [0, y_s - 0.020, 0.030 + f*L], [tl*0.5, 0.0030, L/26*1.05])
t.kou("kov", [0, -0.0205, 0.030+L], 0.0022, (0.6, 1.2, 1.6), sub=2)   # spicka
# zaruba
t.b("kov", [0, -0.004, 0.022], [0.0135, 0.034, 0.018])
t.kou("kov", [0, -0.004, 0.0155], 0.0085, (1.6, 2.0, 0.8), sub=2)
# trn skrz strenku
t.b("kov", [0, -0.002, -0.052], [0.0045, 0.019, 0.125])
# dve drevene stranice
for sx in (-1, 1):
    for i in range(10):
        f = i/9.0
        h = 0.0225 - 0.0035*math.sin(math.pi*f)
        t.b("drevo", [sx*0.0062, -0.002, -0.004 - f*0.108],
            [0.0075, h*2, 0.0122])
    t.kou("drevo", [sx*0.0045, -0.002, -0.118], 0.010, (1.2, 2.0, 1.1), sub=2)
t.b("drevo", [0, 0.0175, -0.058], [0.0125, 0.004, 0.115])      # hrbet strenky
t.b("drevo", [0, -0.0215, -0.058], [0.0125, 0.004, 0.115])
for z in (-0.016, -0.058, -0.100):                             # nyty
    t.val("kov", [0, -0.002, z], 0.0038, 0.0135, 'x', n=10)
    for sx in (-1, 1):
        t.val("kov", [sx*0.0068, -0.002, z], 0.0045, 0.0012, 'x', n=10)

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
