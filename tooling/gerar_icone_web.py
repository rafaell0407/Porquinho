"""Gera os ícones da Web do Nordri a partir das camadas do ícone do Android.

Uso (fora do app; precisa de Pillow):
    python tooling/gerar_icone_web.py

Lê android/app/src/main/res/mipmap-xxxhdpi (fundo + símbolo, geradas por
tooling/gerar_icone_app.py) e escreve web/icons/Icon-*.png e web/favicon.png.
- Icon-192 / Icon-512: área visível do ícone adaptável (72 dp de 108 dp).
- Icon-maskable-*: camada inteira (o símbolo já fica dentro da zona segura).
"""

import os

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RES = os.path.join(ROOT, 'android', 'app', 'src', 'main', 'res', 'mipmap-xxxhdpi')
WEB = os.path.join(ROOT, 'web')


def main():
    bg = Image.open(os.path.join(RES, 'ic_launcher_background.png')).convert('RGBA')
    fg = Image.open(os.path.join(RES, 'ic_launcher_foreground.png')).convert('RGBA')
    full = bg.copy()
    full.alpha_composite(fg)
    n = full.width
    off = round(n * (108 - 72) / 2 / 108)
    visible = full.crop((off, off, n - off, n - off))

    icons = os.path.join(WEB, 'icons')
    os.makedirs(icons, exist_ok=True)
    for size in (192, 512):
        visible.resize((size, size), Image.LANCZOS).save(
            os.path.join(icons, f'Icon-{size}.png'), optimize=True)
        full.resize((size, size), Image.LANCZOS).save(
            os.path.join(icons, f'Icon-maskable-{size}.png'), optimize=True)
    visible.resize((64, 64), Image.LANCZOS).save(
        os.path.join(WEB, 'favicon.png'), optimize=True)
    print('ícones da Web gerados em', WEB)


if __name__ == '__main__':
    main()
