"""Exercise the packaged ROM on disposable cards in CPCSyntaxError."""
import argparse
from pathlib import Path
from build import ROM, assemble
import shutil
import subprocess
import tempfile

root = Path(__file__).resolve().parent
parser = argparse.ArgumentParser()
parser.add_argument("emulator", type=Path)
parser.add_argument("parados", type=Path)
parser.add_argument("--lowercase", action="store_true", help="name the card folder m4")
parser.add_argument("--failed-open", action="store_true",
                    help="simulate an ambiguous read OPEN and test exclusive creation")
parser.add_argument("--marked", action="store_true", help="test favourites across pages")
args = parser.parse_args()
exe = args.emulator.resolve(strict=True)
cart = root.parent / "SaveSDK/counter.cpr"


def launch(keys):
    subprocess.run([str(exe), "--model", "cpc6128plus", "--m4", "sd",
                    "--xrom", "7=para.rom", "--xrom", "5=test.rom",
                    "--shot", "out.bmp", "--dumpram", "ram.bin",
                    # Start each scripted selection at root even on emulators
                    # that remember the last working folder between sessions.
                    "--type", r'|CD,"/":|NAV\n', "--frames", "540",
                    "--keys", "r160," + keys + ",r180"],
                   cwd=work, check=True, timeout=90,
                   creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
    return (work / "ram.bin").read_bytes()


def expect(favourites, recent):
    content = lists.read_bytes()
    assert len(content) == 2048
    for base, names in [(0, favourites), (1024, recent)]:
        records = [content[i:i+128] for i in range(base, base+1024, 128)]
        expected = [("MFL1" + name).encode().ljust(128, b"\0")
                    for name in names + [""] * (8-len(names))]
        assert records == expected, (base, [r.rstrip(b"\0") for r in records])


with tempfile.TemporaryDirectory(prefix="m4fe-library-") as tmp:
    work = Path(tmp)
    sd = work / "sd"
    m4 = sd / ("m4" if args.lowercase else "M4")
    m4.mkdir(parents=True)
    lists = m4 / "M4FE.LST"
    position = m4 / "M4FE.POS"
    nested = "/A Long Folder/A Long Counter.cpr"
    other = "/Z Counter.cpr"
    game = sd / nested[1:]
    second = sd / other[1:]
    game.parent.mkdir()
    game.write_bytes(cart.read_bytes())
    second.write_bytes(cart.read_bytes())
    shutil.copyfile(ROM, work / "test.rom")
    shutil.copyfile(args.parados, work / "para.rom")
    board = {name: b"untouched" for name in
             ["config.txt", "romconfig.bin", "romslots.bin", "tmp.bin", "dir.txt"]}
    for filename, data in board.items():
        (m4 / filename).write_bytes(data)
    if args.marked:
        # A Long Folder sorts first. Use separate extensions and the first
        # item of page two, with a non-game at the end of page one.
        names = ["A Long Counter.cpr", "B.dSk", "C.SNA", "D.bas", "E.BIN"]
        names += [f"F{i}.CPR" for i in range(6)] + ["Notes.TXT", "Zed.CPR"]
        for name in names[1:]:
            (game.parent / name).write_bytes(b"fixture")
        paths = ["/A Long Folder/" + name for name in names]
        enter = "Enter,r110,"
        mark = "Space,r25,"
        down = "ArrowDown,r15,"
        page = "ArrowRight,r110,"
        two = enter + mark + page + mark
        ram = launch(two + "KeyF,r100")
        expect([paths[0], paths[12]], [])
        assert ram[0x70fa] == 0
        ram = launch(two + "KeyF,r100")
        expect([paths[0], paths[12]], [])
        assert ram[0x70fa] == 0
        print("Marked favourites span pages and re-adding keeps existing entries", flush=True)

        def seed(entries):
            records = entries + [""] * (8-len(entries)) + [other] + [""] * 7
            lists.write_bytes(b"".join(("MFL1" + name).encode().ljust(128, b"\0")
                                       for name in records))

        seed([paths[0]])
        ram = launch(enter + mark + (down + mark)*4 + "KeyM,r40,KeyF,r100")
        expect(paths[1:5] + [paths[0]], [other])
        assert ram[0x70fa] == 0
        print("Files menu adds all five supported types and preserves recent entries", flush=True)
        seed(paths[1:8])
        ram = launch(two + "KeyF,r100")
        expect(paths[1:8], [other])
        assert ram[0x70fa] == 2
        ram = launch(two + "KeyF,r100,Space,r40,Space,r40,KeyF,r100")
        expect(paths[:8], [other])
        assert ram[0x70fa] == 0
        print("Overflow leaves list and marks intact for adjustment and retry", flush=True)
        seed([])
        ram = launch(enter + down*11 + mark + page + mark + "KeyF,r100")
        expect([], [other])
        assert ram[0x70fa] == 2
        print("Unsupported file stops the batch before any edits")
        raise SystemExit(0)
    if args.failed_open:
        # Force a generic error without opening a handle. The actual CREATE_NEW
        # still goes to the emulated M4, first with a free path, then a collision.
        for src in root.glob("*.asm"):
            shutil.copyfile(src, work / src.name)
        shutil.copyfile(root / "enhanced-font.bin", work / "enhanced-font.bin")
        file = work / "library.asm"
        source = file.read_text()
        key = "    ld hl,libOpen\n    call openPacket"
        assert source.count(key) == 1
        file.write_text(source.replace(key, """    ld hl,#ffff
    ld (candidate+3),hl
    scf"""))
        (work / "test.rom").write_bytes(assemble(work)[0])
        launch("Enter,r50,KeyF")
        expect([nested], [])
        ram = launch("ArrowDown,ArrowDown,KeyF")
        expect([nested], [])
        # Emulator builds return either a FatFs collision or a generic
        # failed OPEN. Require the diagnostic to echo the actual reply.
        reply = ram[0x2803:0x2805]
        assert reply in (bytes([0xff, 8]), bytes([0, 0xff])), reply
        diagnostic = f"List create {reply.hex(' ').upper()} open FF FF".encode()
        assert diagnostic in ram
        print("Ambiguous OPEN, exclusive creation and collision diagnostic OK")
        raise SystemExit(0)
    launch("KeyL,r35,Backspace")
    assert not lists.exists()
    launch("Enter,r50,KeyF")
    expect([nested], [])
    sharedGame = sd / 'saves' / game.with_suffix('.SAV').name
    sharedSecond = sd / 'saves' / second.with_suffix('.SAV').name
    assert not sharedGame.exists()
    launch("KeyL,r45,Enter")
    expect([nested], [nested])
    assert position.read_bytes() == ("MFP1" + nested).encode().ljust(128, b"\0")
    assert sharedGame.read_bytes()[:5] == b"CNT1\x01"
    launch("ArrowDown,ArrowDown,ArrowDown,KeyF,r40,Space,r35,Enter")
    expect([other, nested], [other, nested])
    assert position.read_bytes() == ("MFP1" + other).encode().ljust(128, b"\0")
    ram = launch("r25")
    assert ram[0x4a37:0x4a39] == bytes([3, 0])
    print("Selection restored after cold cartridge launch", flush=True)
    launch("KeyL,r45,KeyL,r45,ArrowDown,r20,Enter")
    expect([other, nested], [nested, other])
    assert sharedGame.read_bytes()[:5] == b"CNT1\x02"
    assert sharedSecond.read_bytes()[:5] == b"CNT1\x01"
    print("Cold launches, full paths, independent saves and recent order OK", flush=True)
    launch("KeyL,r45,ArrowDown,r20,KeyF")
    expect([other], [nested, other])
    launch("ArrowDown,ArrowDown,ArrowDown,KeyF")
    expect([], [nested, other])
    game.rename(game.with_name(game.name + ".cpr"))
    ram = launch("KeyL,r45,KeyL,r45,Enter")
    expect([], [nested, other])
    assert not game.with_suffix(".cpr.SAV").exists()
    assert ram[0x7000:0x7004] == bytes(4)
    print("Removal and stale path OK", flush=True)
    old = [f"/Game{i}.CPR" for i in range(8)]
    full = b"".join(("MFL1" + name).encode().ljust(128, b"\0") for name in old)
    lists.write_bytes(full * 2)
    launch("ArrowDown,ArrowDown,ArrowDown,KeyF")
    expect(old, old)
    launch("ArrowDown,ArrowDown,ArrowDown,Enter")
    expect(old, [other] + old[:7])
    print("Full favourites preserved and least recent launch evicted", flush=True)
    unknown = b"unrelated".ljust(2048, b"\0")
    lists.write_bytes(unknown)
    launch("ArrowDown,ArrowDown,ArrowDown,Enter")
    assert lists.read_bytes() == unknown
    assert sharedSecond.read_bytes()[:5] == b"CNT1\x03"
    (sd / "M4FE.CFG").write_bytes(b"Fallback|127.0.0.1:8080/|1\n")
    (m4 / "M4FE.CFG").write_bytes(b"Preferred|127.0.0.1:8080/|1\n")
    ram = launch("KeyR")
    assert ram[0x4500:0x4509] == b"Preferred"
    for filename, data in board.items():
        assert (m4 / filename).read_bytes() == data
    print("Foreign file protection, launch fallback and config priority OK")
    # Empty 40-track CPC data disc. Mount it through the same list path.
    disc = bytearray(256)
    disc[:34] = b"MV - CPCEMU Disk-File\r\nDisk-Info\r\n"
    disc[48:52] = bytes([40, 1, 0, 19])
    for track in range(40):
        header = bytearray(256)
        header[:12] = b"Track-Info\r\n"
        header[16] = track
        header[20:24] = bytes([2, 9, 0x4e, 0xe5])
        for sector in range(9):
            i = 24 + sector * 8
            header[i:i+4] = bytes([track, 0, 0xc1 + sector, 2])
        disc.extend(header + b"\xe5" * (9*512))
    image = "/My Disc.DSK"
    (sd / image[1:]).write_bytes(disc)
    lists.write_bytes(("MFL1" + image).encode().ljust(128, b"\0") +
                      b"MFL1".ljust(128, b"\0") * 15)
    ram = launch("KeyL,r45,Enter")
    expect([image], [image])
    assert ram[0x4900:0x4940].split(b"\0")[0] == image.encode()
    assert (sd / image[1:]).read_bytes() == disc
    print("DSK mounted from Favourites and recorded in Recently Played")
