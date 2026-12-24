"""Exercise save creation and collision handling on disposable emulator cards."""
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
parser.add_argument("games", type=Path, nargs="*")
args = parser.parse_args()
exe = args.emulator.resolve(strict=True)
counter = root.parent / "SaveSDK/counter.cpr"


def simulate_stat(work):
    # The emulator normally returns FR_NO_FILE. Exercise the suspected M4
    # false positive in a separate build without altering installed firmware.
    for src in root.glob("*.asm"):
        shutil.copyfile(src, work / src.name)
    shutil.copyfile(root / "enhanced-font.bin", work / "enhanced-font.bin")
    src = work / "savecheck.asm"
    original = src.read_text()
    target = "    cp 4\n    jr z,absent"
    assert original.count(target) == 1
    src.write_text(original.replace(target, """    cp 4
    jr nz,normalStat
    xor a
    ld de,candidate+3
    ld b,136
    call fillBytes
normalStat:"""))
    (work / "test.rom").write_bytes(assemble(work)[0])


def launch(work, keys, command=r"|NAV\n"):
    subprocess.run([str(exe), "--model", "cpc6128plus", "--m4", "sd",
                    "--xrom", "7=para.rom", "--xrom", "5=test.rom",
                    "--shot", "out.bmp", "--dumpram", "ram.bin", "--type", command,
                    "--frames", "550", "--keys", "r180," + keys],
                   cwd=work, timeout=90, check=True,
                   creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))


def check(game, name, initial=None, simulate=False, browse=False):
    with tempfile.TemporaryDirectory(prefix="m4-first-") as tmp:
        work = Path(tmp)
        sd = work / "sd"
        sd.mkdir()
        shutil.copyfile(args.parados, work / "para.rom")
        shutil.copyfile(game, sd / (name + ".CPR"))
        save = (sd if initial is not None else sd / "saves") / (name + ".SAV")
        if initial is not None:
            save.write_bytes(initial)
        if simulate:
            simulate_stat(work)
            # A mixed directory also exercises the browser's FSTAT path.
            (sd / "ZOther.CPR").write_bytes(b"unrelated")
            (sd / "ZOther.SAV").write_bytes(bytes(16384))
        else:
            shutil.copyfile(ROM, work / "test.rom")
        launch(work, "r80" if browse else "Enter,r300")
        ram = (work / "ram.bin").read_bytes()
        if browse:
            assert not save.parent.exists()
        elif initial is not None:
            assert not (sd / "saves").exists()
            assert save.read_bytes() == initial
            assert ram[0x7000:0x7004] == bytes(4), "Unexpected save handoff"
        else:
            assert not (sd / save.name).exists()
            data = save.read_bytes()
            assert len(data) == 16384
            if game == counter:
                assert data[:5] == b"CNT1\x01" and data[127] == 254
            # Midnight Run copies the handoff before unpacking over #7000.
            marker = game.read_bytes()[0x4004:0x4014]
            if marker[:8] == b"M4SAVE\x01\x10" and marker[8:12] in (b"HGXS", b"MRGX"):
                base = 0x8600 if marker[8:12] == b"MRGX" else 0x7000
                token = ram[base:base+27]
                assert token[1:4] == b"4S1" and token[4] ^ token[5] == 255, token
                assert token[6:] == marker[7:12] + bytes(16), token
        if simulate:
            assert (sd / "ZOther.SAV").read_bytes() == bytes(16384)
        print(name, "OK")


def locations():
    with tempfile.TemporaryDirectory(prefix="nav-shared-") as tmp:
        work = Path(tmp)
        folder = work / "sd" / "Games"
        folder.mkdir(parents=True)
        shutil.copyfile(args.parados, work / "para.rom")
        shutil.copyfile(ROM, work / "test.rom")
        shutil.copyfile(counter, folder / "Long Counter.cpr")
        local = folder / "Long Counter.SAV"
        shared = work / "sd" / "saves" / local.name
        def run():
            launch(work, "Enter,r300", r'|CD,"/Games":|NAV\n')
        local.write_bytes(bytes(16384))
        run()
        original = local.read_bytes()
        assert original[:5] == b"CNT1\x01" and not shared.exists()
        shared.parent.mkdir()
        shared.write_bytes(original)
        run()
        assert shared.read_bytes()[:5] == b"CNT1\x02" and local.read_bytes() == original
        local.unlink()
        run()
        assert shared.read_bytes()[:5] == b"CNT1\x03" and not local.exists()
        local.write_bytes(original)
        foreign = b"NOPE" + bytes(16380)
        shared.write_bytes(foreign)
        run()
        assert shared.read_bytes() == foreign and local.read_bytes() == original
        assert (work / "ram.bin").read_bytes()[0x7000:0x7004] == bytes(4)
        print("Legacy update, shared priority, shared reload and foreign record OK")


def renamed_counter():
    with tempfile.TemporaryDirectory(prefix="nav-rename-") as tmp:
        work = Path(tmp)
        folder = work / "sd" / "Games"
        folder.mkdir(parents=True)
        shutil.copyfile(args.parados, work / "para.rom")
        shutil.copyfile(ROM, work / "test.rom")
        shutil.copyfile(counter, folder / "Long Counter.cpr")
        saves = work / "sd" / "saves"
        command = r'|CD,"/Games":|NAV\n'
        launch(work, "Enter,r300", command)
        old = saves / "Long Counter.SAV"
        original = old.read_bytes()
        assert original[:5] == b"CNT1\x01"
        launch(work, "KeyM,r30,KeyR,r30,Tab,r25,KeyN,KeyE,KeyW,Period,KeyC,KeyP,KeyR,"
                     "Enter,r90,KeyY,r180", command)
        new = saves / "new.SAV"
        assert not old.exists() and new.read_bytes() == original
        assert (folder / "new.cpr").read_bytes() == counter.read_bytes()
        launch(work, "Enter,r300", command)
        assert new.read_bytes()[:5] == b"CNT1\x02"
        print("Counter resumed after renaming a shared save and restarting")


renamed_counter()
locations()
for game in args.games:
    check(game, game.stem)
check(counter, "Browse Only", browse=True)
check(counter, "First Save", simulate=True)
check(counter, "Wrong Size", b"keep this", simulate=True)
check(counter, "Foreign Save", b"NOPE" + bytes(16380))
