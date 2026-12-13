#!/usr/bin/env python3
"""Fork Bilancino: genera tutti i file del logo (variante «A», scelta il 13/12/2026).

Uso (dalla radice del repo):

    python3 tool/fork/genera_logo.py
    dart run flutter_launcher_icons      # rigenera le icone Android/iOS dai PNG

Il disegno sta in un viewBox 100×100 (vedi docs/mockups/logo-8.html, variante A).
Per non toccare il codice di upstream, i file che l'app già usa vengono
SOVRASCRITTI mantenendo i loro nomi (assets/icon/ont_*, splash_spoon_avd.xml).
Le sorgenti con il nome del fork stanno in assets/brand/.

Rasterizza con Chrome headless (google-chrome nel PATH), sfondo trasparente.
"""

import pathlib
import subprocess
import tempfile

ROOT = pathlib.Path(__file__).resolve().parents[2]
BRAND = ROOT / "assets" / "brand"
ICON = ROOT / "assets" / "icon"
RES = ROOT / "android" / "app" / "src" / "main" / "res"

# Palette «oliva & terracotta»
TERRACOTTA = "#C65D3B"
OLIVA = "#5F7F2F"
INCHIOSTRO = "#3A2A1E"   # struttura su sfondo chiaro
CREMA = "#FBF3E6"        # sfondo icona / struttura su sfondo scuro
CREMA_SCURO = "#EFE4D0"

# Geometria (viewBox 0 0 100 100). Centro visivo del disegno: (50, 52).
PIATTO_SX = "M9,19 h32 a16,15 0 0 1 -32,0 z"
PIATTO_DX = "M59,19 h32 a16,15 0 0 1 -32,0 z"
STRUTTURA = [
    "M22,33 h6 v8 h-6 z",                                                   # gambo sx
    "M72,33 h6 v8 h-6 z",                                                   # gambo dx
    "M14.5,40 H85.5 A4.5,4.5 0 0 1 85.5,49 H14.5 A4.5,4.5 0 0 1 14.5,40 Z",  # braccio
    "M50,47 L64,80 L36,80 Z",                                               # fulcro
    "M31.5,78 H68.5 A3.5,3.5 0 0 1 68.5,85 H31.5 A3.5,3.5 0 0 1 31.5,78 Z",  # base
]


def disegno(struttura_style: str, sx: str = TERRACOTTA, dx: str = OLIVA) -> str:
    """Il simbolo come gruppo SVG; struttura_style è lo style CSS della struttura."""
    parti = [f'<path d="{PIATTO_SX}" style="fill:{sx}"/>',
             f'<path d="{PIATTO_DX}" style="fill:{dx}"/>']
    parti += [f'<path d="{d}" style="{struttura_style}"/>' for d in STRUTTURA]
    return "".join(parti)


def svg(contenuto: str, size: int | None = None, sfondo: str | None = None,
        scala: float = 1.0) -> str:
    """Documento SVG 100×100; con scala < 1 il disegno viene rimpicciolito attorno al centro visivo."""
    dim = f' width="{size}" height="{size}"' if size else ""
    fondo = f'<rect width="100" height="100" style="fill:{sfondo}"/>' if sfondo else ""
    if scala != 1.0:
        tx, ty = 50 - 50 * scala, 50 - 52 * scala
        contenuto = f'<g transform="translate({tx:.2f},{ty:.2f}) scale({scala})">{contenuto}</g>'
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100"{dim}>'
            f'{fondo}{contenuto}</svg>\n')


def rasterizza(sorgente_svg: str, destinazione: pathlib.Path) -> None:
    with tempfile.TemporaryDirectory() as tmp:
        f = pathlib.Path(tmp) / "logo.svg"
        f.write_text(sorgente_svg, encoding="utf-8")
        subprocess.run(
            ["google-chrome", "--headless=new", "--disable-gpu", "--hide-scrollbars",
             "--force-device-scale-factor=1", "--default-background-color=00000000",
             "--window-size=1024,1024", f"--screenshot={destinazione}", f.as_uri()],
            check=True, capture_output=True, timeout=120)


def vector_drawable(colore_struttura: str) -> str:
    """Splash Android 12+: vettore statico 288dp, disegno dentro il cerchio visibile di 192dp."""
    paths = [(TERRACOTTA, PIATTO_SX), (OLIVA, PIATTO_DX)] + [(colore_struttura, d) for d in STRUTTURA]
    corpo = "\n".join(
        f'            <path android:fillColor="{c}" android:pathData="{d}" />' for c, d in paths)
    return f'''<?xml version="1.0" encoding="utf-8"?>
<!-- Fork Bilancino: icona della splash Android 12+ (statica), generata da
     tool/fork/genera_logo.py. Il nome del file resta quello di upstream per
     non toccare values-v31/styles.xml. Disegno dentro il cerchio di 192dp. -->
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="288dp"
    android:height="288dp"
    android:viewportWidth="288"
    android:viewportHeight="288">
    <group
        android:scaleX="1.7"
        android:scaleY="1.7"
        android:translateX="59"
        android:translateY="55.6">
{corpo}
    </group>
</vector>
'''


def main() -> None:
    BRAND.mkdir(parents=True, exist_ok=True)
    chiaro = disegno(f"fill:{INCHIOSTRO}")
    scuro = disegno(f"fill:{CREMA_SCURO}")

    # Sorgenti con il nome del fork
    sorgenti = {
        "bilancino_logo.svg": svg(chiaro),
        "bilancino_logo_dark.svg": svg(scuro),
        "bilancino_ios.svg": svg(chiaro, sfondo=CREMA, scala=0.66),
        "bilancino_ios_dark.svg": svg(scuro, scala=0.66),
    }
    for nome, testo in sorgenti.items():
        (BRAND / nome).write_text(testo, encoding="utf-8")

    # File che l'app usa già (nomi di upstream)
    (ICON / "ont_logo_square.svg").write_text(svg(disegno("fill:spoonColor")), encoding="utf-8")
    (ICON / "ont_logo_square_color_back.svg").write_text(sorgenti["bilancino_logo.svg"], encoding="utf-8")
    (ICON / "ont_logo_square_color_white.svg").write_text(sorgenti["bilancino_logo_dark.svg"], encoding="utf-8")
    # Splash Flutter: gli «anelli» restano vuoti, il «cucchiaio» diventa tutto il logo
    # (struttura in currentColor: nera su chiaro, bianca su scuro, come in upstream).
    (ICON / "ont_splash_rings.svg").write_text(
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100"></svg>\n', encoding="utf-8")
    (ICON / "ont_splash_spoon.svg").write_text(svg(disegno("fill:currentColor")), encoding="utf-8")

    png = {
        "ont_logo_square_color_back_1024x1024.png": svg(chiaro, size=1024),
        "ont_logo_square_color_white_1024x1024.png": svg(scuro, size=1024),
        "ont_launcher_ios_color_back_1024x1024.png": svg(chiaro, size=1024, sfondo=CREMA, scala=0.66),
        "ont_launcher_ios_color_white_1024x1024.png": svg(scuro, size=1024, scala=0.66),
    }
    for nome, testo in png.items():
        rasterizza(testo, ICON / nome)
        print("PNG", ICON / nome)

    (RES / "drawable" / "splash_spoon_avd.xml").write_text(vector_drawable(INCHIOSTRO), encoding="utf-8")
    (RES / "drawable-night" / "splash_spoon_avd.xml").write_text(vector_drawable(CREMA_SCURO), encoding="utf-8")
    print("Fatto. Ora: dart run flutter_launcher_icons")


if __name__ == "__main__":
    main()
