#!/usr/bin/env python3
"""App Store 用のスクリーンショットを作る。

2 つのサイズを作る:
  medium: 1206 x 2622（Dynamic Island 付き iPhone の中サイズ。App Store Connect で必須）
  large:  1320 x 2868（大サイズ。入れなくても中サイズから縮小されて使われる）

使い方:
  pip install pillow
  python3 AppStore/make_screenshots.py
入力は AppStore/source/ のスクショ（iPhone で撮ったそのまま）。
差し替えたいときは同じ名前で置き換えるか、SHOTS の表を書き換える。
出力は AppStore/screenshots/<medium|large>/<ja|en>/。
"""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
W, H = 1320, 2868  # 描く大きさ（large と同じ）
SIZES = {
    "medium": (1206, 2622),  # 必須
    "large": (1320, 2868),
}
PAPER = (245, 240, 230)
INK = (23, 22, 20)
ACCENT = (240, 92, 61)

# (元画像, 日本語の見出し, 日本語の小見出し, 英語の見出し, 英語の小見出し)
SHOTS = [
    ("1-mirror.png", "鏡を見るだけで、\n不意打ちの1コマがたまる", "止まった瞬間の前後から、自動で1枚",
     "Just use the mirror.\nCandid frames pile up.", "Auto capture keeps one frame from a still moment"),
    ("2-pause.png", "タップで止めて、\nじっくり見る", "止めたまま拡大して、細かいところまで",
     "Tap to freeze,\nthen take a closer look", "Pinch to zoom into the paused mirror"),
    ("3-slice.png", "見返すと、\nちょっと笑える自分", "ブレても目をつぶっても、それが味",
     "Look back at\nthe you nobody posed", "Blurry, blinking, mid-yawn. That's the charm"),
    ("4-reel.png", "たまったら、\nぱらぱらリールに", "GIF・MP4、日付入り、ドット絵風にも",
     "Flip them into\na little reel", "GIF or MP4, date stamps, even chunky pixel looks"),
]

FONT_CANDIDATES = [
    ("/usr/share/fonts/opentype/noto/NotoSansCJK-Black.ttc", 0),
    ("/System/Library/Fonts/ヒラギノ角ゴシック W8.ttc", 0),
    ("/System/Library/Fonts/Hiragino Sans GB.ttc", 0),
]


def font(size, bold=True):
    paths = FONT_CANDIDATES if bold else [
        ("/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc", 0),
        ("/System/Library/Fonts/ヒラギノ角ゴシック W6.ttc", 0),
    ] + FONT_CANDIDATES
    for path, index in paths:
        if Path(path).exists():
            return ImageFont.truetype(path, size, index=index)
    return ImageFont.load_default()


def rounded(im, radius):
    mask = Image.new("L", im.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, im.size[0] - 1, im.size[1] - 1], radius, fill=255)
    out = Image.new("RGBA", im.size)
    out.paste(im, (0, 0), mask)
    return out


def make(src, title, sub):
    canvas = Image.new("RGB", (W, H), PAPER)
    d = ImageDraw.Draw(canvas)

    # 見出し
    title_font = font(96)
    d.multiline_text((W // 2, 250), title, font=title_font, fill=INK, anchor="mm", align="center", spacing=24)
    d.text((W // 2, 470), sub, font=font(46, bold=False), fill=ACCENT, anchor="mm")

    # スクショ（角を丸めて、ふちと影を付ける）
    shot = Image.open(src).convert("RGB")
    target_h = 2200
    scale = target_h / shot.height
    shot = shot.resize((round(shot.width * scale), target_h), Image.LANCZOS)
    x = (W - shot.width) // 2
    y = 600
    shadow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle([x - 4, y + 18, x + shot.width + 4, y + shot.height + 30], 110,
                                             fill=(0, 0, 0, 60))
    canvas.paste(shadow, (0, 0), shadow)
    d.rounded_rectangle([x - 14, y - 14, x + shot.width + 14, y + shot.height + 14], 120, fill=INK)
    framed = rounded(shot, 104)
    canvas.paste(framed, (x, y), framed)

    return canvas


def save(canvas, out, size):
    if canvas.size != size:
        canvas = canvas.resize(size, Image.LANCZOS)
    out.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(out, optimize=True)


def main():
    for i, (name, ja_t, ja_s, en_t, en_s) in enumerate(SHOTS, start=1):
        src = HERE / "source" / name
        if not src.exists():
            print("skip (no source):", name)
            continue
        for lang, title, sub in (("ja", ja_t, ja_s), ("en", en_t, en_s)):
            canvas = make(src, title, sub)
            for label, size in SIZES.items():
                save(canvas, HERE / "screenshots" / label / lang / f"{i:02d}.png", size)
        print("made", name)


if __name__ == "__main__":
    main()
