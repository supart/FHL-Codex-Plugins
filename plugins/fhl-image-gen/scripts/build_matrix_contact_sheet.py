#!/usr/bin/env python3
import argparse
import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont


def load_font(size):
    try:
        return ImageFont.truetype("segoeui.ttf", size)
    except OSError:
        return ImageFont.load_default()


def make_sheet(manifest_path, output_path, title):
    manifest = json.loads(Path(manifest_path).read_text(encoding="utf-8"))
    results = manifest.get("results") or []
    columns = 5
    thumb_width, thumb_height = 300, 230
    label_height, padding = 58, 12
    cell_width = thumb_width + padding * 2
    cell_height = thumb_height + label_height + padding * 2
    rows = max(1, (len(results) + columns - 1) // columns)
    sheet = Image.new("RGB", (columns * cell_width, rows * cell_height), "white")
    draw = ImageDraw.Draw(sheet)
    title_font = load_font(18)
    label_font = load_font(13)
    draw.text((padding, 4), title, fill="black", font=title_font)
    for index, item in enumerate(results):
        col, row = index % columns, index // columns
        x, y = col * cell_width, row * cell_height
        draw.rectangle((x + 2, y + 2, x + cell_width - 3, y + cell_height - 3), outline="#d0d0d0")
        path = item.get("path")
        if item.get("ok") and path and Path(path).exists():
            try:
                with Image.open(path) as source:
                    image = source.convert("RGB")
                    image.thumbnail((thumb_width, thumb_height))
                    image_x = x + padding + (thumb_width - image.width) // 2
                    image_y = y + padding + (thumb_height - image.height) // 2
                    sheet.paste(image, (image_x, image_y))
            except Exception:
                draw.text((x + padding, y + padding + 100), "invalid image", fill="#8b0000", font=label_font)
        else:
            draw.text((x + padding, y + padding + 100), "FAILED", fill="#8b0000", font=label_font)
        label = f"{item.get('index')}. {item.get('quality')} {item.get('ratio')}\n{item.get('requestSize')} -> {item.get('actualSize') or '-'} {item.get('classification')}"
        draw.multiline_text((x + padding, y + padding + thumb_height + 4), label, fill="#222222", font=label_font, spacing=2)
    Path(output_path).parent.mkdir(parents=True, exist_ok=True)
    sheet.save(output_path, format="PNG")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--manifest", required=True)
    parser.add_argument("--output", required=True)
    parser.add_argument("--title", default="FHL model matrix")
    args = parser.parse_args()
    make_sheet(args.manifest, args.output, args.title)
    print(f"CONTACT_SHEET: {args.output}")


if __name__ == "__main__":
    main()
