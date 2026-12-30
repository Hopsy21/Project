# Výtah Transporta TOV 250 (Godot 4)

Panelák: 2 podzemní podlaží (-2 a -1 sklepy), přízemí a 11 pater s byty, nahoře strojovna.
Otevři složku v Godotu 4.3+ a spusť (F5).

**PC:** WASD chůze, myš rozhled, LMB / E použít (do prázdna = odložit díl), RMB / F nástroj (sekat / šroubovat), R reset mapy, Esc myš.
**Mobil:** joystick vlevo, rozhled tažením vpravo, tlačítko POUŽÍT, nad ním SEKAT/ŠROUBOVAT (když držíš nástroj), RESET.

- Jízda: VOLAT → dveře → mříž → nástup → zavřít → patro -2…11 na panelu.
- Byty: 3 v každém patře, dveře se jmenovkami, nábytek, okna.
- Poruchy: kabina občas uvízne mezi patry.
- Požár: šíří se po patře i nahoru, stěny a nábytek černají, nábytek se rozpadá. Hasicí přístroj (3 použití) u každých dveří výtahu.
- Sekera (přízemí): rozbité díly odpadávají jako fyzikální úlomky.
- Montážní klíč (přízemí): odmontovaný díl neseš v rukou; náhrady jsou v krabicích v dílně údržbáře nahoře vedle strojovny.
  Tři modely: **Transporta TOV 250**, **Helgos** (modernizovaná Transporta), **KONE** (automatické posuvné dveře).
  Díly: šachetní dveře a přivolávač v každém patře zvlášť, dveře kabiny, panel, osvětlení, motor, řízení.
  Modely jdou míchat; dokud nějaký díl chybí, výtah nepojede.
- Rozvaděč ve strojovně opraví výtah, pult REKONSTRUKCE mění barvu.
- Evakuační plán a zelené EXIT nad schodištěm v každém patře.
- Nouzové okno v kabině: urvi drátěné sklo a prolez ven do nejbližšího patra (při uvíznutí nebo požáru).
- Transporta (původní motor + řízení) jede i při požáru a po poškození; Helgos/KONE se zablokují.
- 4× STOP během 3 s: brzda povolí, kabina spadne volným pádem na dno a rozbije se (hráč přežije).
- Rozsekáš-li motor, kabina spadne; pád z velké výšky nebo bez motoru zapálí sklep (-2).
- Šachta stojí volně v chodbě (pletivo vidět ze všech stran); okna bytů jsou skutečná – venku obloha, ulice, auta, stromy a sídliště.

## Panelák A+B
- Vchod s venkovním schodištěm a vchodovými dveřmi (A i B)
- Sekce B vedle A, společný sklep (průchod) a společná střecha
- Přístup na střechu po schodišti
- Vylepšený sklep (kóje, trubky, žárovky) a prádelna

## Panelák A–D
- 4 vchody vedle sebe = jeden dlouhý obdélníkový panelák s břízolitovou fasádou, spárami panelů a barevnými pásy pod okny; teraco podlahy
- A: Transporta TOV 250 (rozebíratelná, jezdí i při požáru)
- B: funkční Transporta, C: hotový výtah mimo provoz – rekonstrukce (servisní spínač v přízemí), D: KONE s automatickými posuvnými dveřmi (při požáru požární režim)
- Společný sklep: -2 sklepy + HUP/HUV, prádelna (B), dílna (C); -1 sklepy
- Díly výtahů jsou v dílně údržbáře vedle strojovny nahoře
- Požár vzniká jen zapalovačem (u výtahu A v přízemí)
- Startovní byt v 11. patře (vchod A): nářadí na stěně, plán domu, krabice s díly
- Detailní kuchyně ve všech bytech: lednice s pitím (otevírací), dřez, sporák s troubou, konvice, ovoce

## Verze 2.0 – přestavba paneláku a výtahů
- `detail.gd`: stavebnice detailních modelů (potrubí, zábradlí, nábytek, výtahy, sklep), textury generuje `tools/textury.py`
- KONE: nerezový portál, displej, skleněný panel, dveře kabiny spojené s šachetními
- Helgos: vlastní dveře s průhledem, nerezový přivolávač, světlá kabina, světelná závora
- Vchod C: lešení, zábrany a rozebraná kabina; po zapnutí servisním klíčem se stavba uklidí
- Sklep: cihlové zdi, 6 otevíracích kójí na sekci, výměníková stanice (A -2), úkryt CO (A -1), kolárny, prádelna, dílna
- Detaily se kreslí jen v okolí patra, kde je hráč

## Verze 2.2 – plynulost
- `fast.gd`: kreslí se jen buňky domu, které mohou být vidět; nehybné kvádry jsou slité, textury se čtou jednou na pixel a mají mipmapy + kompresi
- Na telefonu renderer Compatibility (OpenGL), 3D nejvýš 720p; při nízkém FPS se rozlišení samo sníží. FPS je vidět vlevo nahoře ve stavu výtahu.
