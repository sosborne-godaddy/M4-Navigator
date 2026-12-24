"""Three cartridges in /MYCPR, with a simulated stale FSTAT size."""
from pathlib import Path
from build import ROM, assemble
import shutil
import subprocess
import sys
import tempfile

root = Path(__file__).resolve().parent
exe = Path(sys.argv[1]).resolve(strict=True)


def boot(label, expected, sources=(1, 1, 0)):
    count = len(expected)
    before = {f.name: f.read_bytes() for f in folder.iterdir()}
    subprocess.run([str(exe), "--model", "cpc6128plus", "--m4", "sd",
                    "--xrom", "7=para.rom", "--xrom", "5=test.rom",
                    "--shot", "screen.bmp", "--dumpram", "ram.bin",
                    "--type", r'|CD,"MYCPR":|NAV\n', "--frames", "480",
                    "--keys", "r280"], cwd=work, timeout=90, check=True,
                   creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
    ram = (work / "ram.bin").read_bytes()
    assert before == {f.name: f.read_bytes() for f in folder.iterdir()}
    assert ram[0x4a35:0x4a37] == bytes([count, 0])
    rows = [0x3000 + 32*i for i in ram[0x2a00:0x2a00+count]]
    assert [ram[i+21] for i in rows] == list(sources[:count]), label
    marks = [ram[i+20] for i in rows]
    print(label, marks, flush=True)
    assert marks == expected, (label, marks)


with tempfile.TemporaryDirectory(prefix="m4fe-icons-") as tmp:
    work = Path(tmp)
    folder = work / "sd" / "MYCPR"
    folder.mkdir(parents=True)
    shutil.copyfile(sys.argv[2], work / "para.rom")
    for stem, tag in [("HEXAGON-GX", b"HGXS"), ("Midnight-Run-GX", b"MRGX")]:
        (folder / (stem + ".cpr")).write_bytes(b"placeholder")
        (folder / (stem + ".SAV")).write_bytes(tag + bytes(16380))
    extra = folder / "Monkey Island (Preview).cpr"
    shutil.copyfile(ROM, work / "test.rom")
    boot("two games", [8, 8])
    extra.write_bytes(b"ordinary")
    boot("added ordinary CPR", [8, 8, 0])
    shared = work / "sd" / "saves"
    shared.mkdir()
    first = shared / "Hexagon-GX.sav"
    (folder / "HEXAGON-GX.SAV").rename(first)
    boot("mixed locations", [8, 8, 0], (2, 1, 0))
    (folder / "HEXAGON-GX.cpr").rename(folder / "HEXAGON.cpr")
    boot("mismatched stem", [0, 8, 0], (0, 1, 0))
    (folder / "HEXAGON.cpr").rename(folder / "HEXAGON-GX.cpr")
    other = shared / "Midnight-Run-GX.SAV"
    other.write_bytes(b"short")
    boot("shared takes precedence", [8, ord("!"), 0], (2, 2, 0))
    other.unlink()
    first.rename(folder / "HEXAGON-GX.SAV")
    for src in root.glob("*.asm"):
        shutil.copyfile(src, work / src.name)
    src = work / "savecheck.asm"
    original = src.read_text()
    start = original.index("statPartner:")
    end = original.index("    ld a,(candidate+3)", start)
    src.write_text(original[:end] + """    ; Simulate the size of an unrelated file.
    ld hl,1234
    ld (candidate+4),hl
""" + original[end:])
    (work / "test.rom").write_bytes(assemble(work)[0])
    boot("stale stat size", [8, 8, 0])
    extra.unlink()
    boot("removed ordinary CPR", [8, 8])
    extra.write_bytes(b"ordinary")
    (folder / "Midnight-Run-GX.SAV").write_bytes(b"short")
    boot("short save", [8, ord("!"), 0])

    # A short FSIZE reply cannot establish a mismatch, even for a short file.
    target = "    call handSize\n    call sizeMark"
    assert original.count(target) == 1
    src.write_text(original.replace(target, """    call handSize
    ld a,3
    ld (candidate),a
    call sizeMark"""))
    (work / "test.rom").write_bytes(assemble(work)[0])
    boot("unavailable size", [ord("?"), ord("?"), 0])
