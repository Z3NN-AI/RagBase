"""Recorta el cuadrado del icono de cada imagen (icono_MCP.tiff, icono_RAG.tiff) y genera los AppIcon de macOS."""
import json
from pathlib import Path
from PIL import Image, ImageChops

RAIZ = Path(__file__).resolve().parent.parent
SIZES = [(16, 1), (16, 2), (32, 1), (32, 2), (128, 1), (128, 2), (256, 1), (256, 2), (512, 1), (512, 2)]


def recorte(img):
    """Caja del icono: lo que se aparta del color del fondo (esquina superior izquierda)."""
    rgb = img.convert("RGB")
    fondo = Image.new("RGB", rgb.size, rgb.getpixel((5, 5)))
    caja = ImageChops.difference(rgb, fondo).convert("L").point(lambda v: 255 if v > 60 else 0).getbbox()
    x0, y0, x1, y1 = caja
    lado = max(x1 - x0, y1 - y0)
    cx, cy = (x0 + x1) // 2, (y0 + y1) // 2
    return rgb.crop((cx - lado // 2, cy - lado // 2, cx + lado // 2, cy + lado // 2))


for origen, destino in (("icono_MCP.tiff", "MemBase"), ("icono_RAG.tiff", "RagBase")):
    cuadro = recorte(Image.open(RAIZ / origen))
    carpeta = RAIZ / destino / "Assets.xcassets" / "AppIcon.appiconset"
    carpeta.mkdir(parents=True, exist_ok=True)
    (carpeta.parent / "Contents.json").write_text('{"info":{"author":"xcode","version":1}}\n')
    imagenes = []
    for size, scale in SIZES:
        nombre = f"mac_{size}@{scale}x.png"
        cuadro.resize((size * scale,) * 2, Image.LANCZOS).save(carpeta / nombre)
        imagenes.append({"idiom": "mac", "size": f"{size}x{size}", "scale": f"{scale}x", "filename": nombre})
    (carpeta / "Contents.json").write_text(json.dumps({"images": imagenes, "info": {"author": "xcode", "version": 1}}, indent=1))
    print(destino, "recorte", cuadro.size)
