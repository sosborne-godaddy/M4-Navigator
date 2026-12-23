"""Launch disposable programs and observe RAM markers in CPCSyntaxError."""
import argparse
from pathlib import Path
import shutil
import struct
import subprocess
import tempfile

root = Path(__file__).resolve().parent
parser = argparse.ArgumentParser()
parser.add_argument("emulator", type=Path)
parser.add_argument("parados", type=Path)
parser.add_argument("--rom", type=Path, default=root / "M4-Navigator-v1.0.ROM")
args = parser.parse_args()


def run(work, model, *options):
    subprocess.run([str(args.emulator.resolve(strict=True)), "--model", model,
                    "--m4", "sd", "--xrom", "7=para.rom", "--xrom", "5=test.rom",
                    "--shot", "screen.bmp", "--dumpram", "ram.bin", *options],
                   cwd=work, timeout=90, check=True,
                   creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
    return (work / "ram.bin").read_bytes()


def launch(name, model="cpc6128plus", ascii_basic=False):
    with tempfile.TemporaryDirectory(prefix="m4-launch-") as tmp:
        work = Path(tmp)
        sd = work / "sd"
        sd.mkdir()
        shutil.copyfile(args.parados, work / "para.rom")
        shutil.copyfile(args.rom, work / "test.rom")
        path = sd / name
        if path.suffix == ".CPR":
            # DI / LD HL,&5AA5 / LD (&9000),HL / HALT
            bank = bytes.fromhex("f3 21 a5 5a 22 00 90 76").ljust(16384, b"\0")
            path.write_bytes(struct.pack("<4sI8sI", b"RIFF", 12+len(bank),
                                         b"AMS!cb00", len(bank)) + bank)
        elif path.suffix == ".SNA":
            # Capture the actual CPU registers just before the far jump.
            # The emulator does not implement all M4 snapshot operations.
            path.write_bytes(b"unused")
            rom = args.rom.read_bytes()
            jump = bytes.fromhex("4f 3e 01 c3 1b 00")
            assert rom.count(jump) == 1
            # In the remaining ROM padding, disable interrupts and store A, BC, HL,
            # and IX at 9000 before spinning. No firmware state is restored.
            capture = bytes.fromhex("f3 32 00 90 ed 43 01 90 22 03 90 dd 22 05 90 18 fe")
            offset = len(rom) - len(capture)
            assert rom[offset:] == bytes(len(capture))
            patched = bytearray(rom.replace(jump, jump[:3] + struct.pack("<BH", 0xc3, 0xc000 + offset)))
            patched[offset:] = capture
            (work / "test.rom").write_bytes(patched)
            ram = run(work, model, "--type", r"|NAV\n", "--keys", "r180,Enter,r100",
                      "--frames", "400")
            cpu = ram[0x9000:0x9007]
            ix = int.from_bytes(cpu[5:7], "little")
            descriptor = int.from_bytes(ram[ix:ix+2], "little")
            n = ram[descriptor]
            loc = int.from_bytes(ram[descriptor+1:descriptor+3], "little")
            assert cpu[:2] == bytes([1, 6]), cpu.hex()
            assert cpu[3:5] == ram[0x4a42:0x4a44] != bytes(2)
            assert ram[loc:loc+n].upper() == name.encode(), ram[loc:loc+n]
            print("SNA far call, slot and filename verified", flush=True)
            return True
        elif ascii_basic:
            # Plain text, like M4IRC.BAS. CAS reports type &16 for these.
            path.write_bytes(b"10 POKE &9000,165:POKE &9001,90\r\n20 GOTO 20\r\n")
        else:
            run(work, model, "--type", r'10 POKE &9000,165:POKE &9001,90\n20 GOTO 20\nSAVE "TEST.BAS"\n',
                "--frames", "490")
            saved = next(sd.glob("*.BAS"))
            assert saved.stat().st_size > 128
            saved.rename(path)
        ram = run(work, model, "--type", r"|NAV\n", "--frames", "550",
                  "--keys", "r180,Enter,r300")
        marker = ram[0x9000:0x9002]
        if marker != b"\xa5Z":
            (root / "build").mkdir(exist_ok=True)
            shutil.copyfile(work / "screen.bmp", root / "build" / (name + ".bmp"))
        print(model, name, marker.hex(), flush=True)
        assert not list(sd.rglob("*.SAV")) and not (sd / "saves").exists()
        return marker == b"\xa5Z"


results = [launch("ASCII.BAS", ascii_basic=True),
           launch("Plain BASIC loader.bAs", "cpc6128", ascii_basic=True),
           launch("RUN.BAS"), launch("Long BASIC program.BAS", "cpc6128"),
           launch("Ordinary cartridge.CPR"), launch("SAVE.SNA")]
if not all(results):
    raise SystemExit("Missing launch marker")
