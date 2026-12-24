"""Assemble the resident code and both RAM overlays, then pack one ROM."""
from pathlib import Path
import re
import subprocess

ROOT = Path(__file__).resolve().parent
ROM = ROOT / "M4-Navigator-v1.3.0.ROM"


def assemble(work):
    output = work / "build"
    output.mkdir(exist_ok=True)
    symbols = {}
    for source, stem, options in [
        ("M4FE-Enhanced.asm", "raw", []),
        ("compact.asm", "compact", ["-ob", "build/" + ROM.name]),
    ]:
        subprocess.run(["rasm", source, "-o", "build/" + stem, "-s", "-sa", *options],
                       cwd=work, check=True)
        data = (output / (stem + ".sym")).read_text()
        symbols.update((k.upper(), int(v, 16)) for k, v in
                       re.findall(r"^(\w+) #([0-9a-fA-F]+) ", data, re.M))
    return (output / ROM.name).read_bytes(), symbols


if __name__ == "__main__":
    image, labels = assemble(ROOT)
    ROM.write_bytes(image)
    print(f"{ROM.name}  {len(image)} bytes, {labels['ROMFREEBYTES']} free")
