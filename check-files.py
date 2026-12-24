"""Exercise local file management on disposable CPCSyntaxError SD cards."""
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from build import ROM, assemble
import shutil
import subprocess
import sys
import tempfile

root = Path(__file__).resolve().parent
exe = Path(sys.argv[1]).resolve(strict=True)
rom = ROM.read_bytes()
long = "A Long Game Name With Spaces And More Than One Line.CPR"
files = {long: b"game", "Z.CPR": b"other"}
save = bytes(range(256))*64
pair = {"Game.CPR": b"game", "Game.SAV": save}
menu = "KeyM,r25,"
rename = menu + "KeyR,r25,Tab,r20,"
delete = menu + "KeyD,r25,"
new = menu + "KeyN,r25,"
pages = {f"Entry {i:02}.TXT": bytes([i]) for i in range(16)}


def transfer(key, confirm="KeyY"):
    return ("ArrowDown,r30," + menu + key + ",r60,Space,r60,ArrowUp,r25,Enter,r110,"
            + menu + "KeyP,r60," + confirm)


data = bytes(range(256)) * 3 + b"tail"
source = {"Target": None, long: data}
target = {"Target": None, "Target/" + long: data}
occupied = {**source, "Target/" + long: b"original"}
both = {"Target": None, "A.TXT": data, "B.bin": b"B", "C.BIN": b"unmarked"}
batch = "ArrowDown,Space,r25,ArrowDown,Space,r25,"


def paste(action):
    return (menu + action + ",r75,Space,r100,ArrowUp,ArrowUp,Enter,r110,"
            + menu + "KeyP,r80,KeyY,r90")


many = {"Target": None, **{f"Entry {i:02}.TXT": bytes([i]) for i in range(63)}}
cross = ("ArrowDown,Space,r30," + "ArrowRight,r140," * 5 + "Space,r40,"
         + menu + "KeyC,r80,Space,r120," + "ArrowLeft,r140," * 5
         + "ArrowLeft,r50,Enter,r120," + menu + "KeyP,r80,KeyY,r90")
limit_card = {f"File{i:02}.TXT": bytes([i]) for i in range(33)}
limit_keys = "Space,r15," + "".join(
    ("ArrowRight,r105," if i % 12 == 0 else "ArrowDown,r12,") + "Space,r15,"
    for i in range(1, 33))
retry = (batch + paste("KeyM") + ",Space,r120," + new + "KeyZ,Enter,r120,"
         + "Enter,r120," + menu + "KeyP,r80,KeyY,r90")
multi = [
    ("batch-retry", {**both, "Target/B.bin": b"keep"}, retry,
     {"Target": None, "Target/A.TXT": data, "Target/B.bin": b"keep",
      "Target/z": None, "Target/z/B.bin": b"B", "C.BIN": b"unmarked"}),
    ("mark-limit", limit_card, limit_keys + "Escape", limit_card),
    ("cache-boundary", many, cross,
     {**many, "Target/Entry 00.TXT": bytes([0]), "Target/Entry 59.TXT": bytes([59])}),
    ("unmark-first", both, batch + "ArrowUp,Space,r30,ArrowDown," + paste("KeyC"),
     {**both, "Target/B.bin": b"B"}),
    ("batch-clear", both, batch + menu + "KeyX,r60,Space,r80," + paste("KeyC"),
     {**both, "Target/B.bin": b"B"}),
    ("batch-paired", {"Target": None, "A.TXT": data, **pair},
     batch + paste("KeyM"), {"Target": None, "Target/A.TXT": data,
                             "Target/Game.CPR": b"game", "Target/Game.SAV": save}),
    ("batch-copy", both, batch + paste("KeyC"), {**both, "Target/A.TXT": data, "Target/B.bin": b"B"}),
    ("batch-move", both, batch + paste("KeyM"),
     {"Target": None, "Target/A.TXT": data, "Target/B.bin": b"B", "C.BIN": b"unmarked"}),
    ("unmark", both, batch + "Space,r25," + paste("KeyC"), {**both, "Target/A.TXT": data}),
    ("batch-stop", {**both, "Target/B.bin": b"keep"}, batch + paste("KeyM"),
     {"Target": None, "Target/A.TXT": data, "Target/B.bin": b"keep", "B.bin": b"B", "C.BIN": b"unmarked"}),
]
cases = [
    ("copy", source, transfer("KeyC"), {**source, **target}),
    ("move", source, transfer("KeyM"), target),
    ("copy-collision", occupied, transfer("KeyC"), occupied),
    ("move-collision", occupied, transfer("KeyM"), occupied),
    ("cancel-move", source, transfer("KeyM", "Escape"), source),
    ("zero", {"Target": None, "Empty": b""}, transfer("KeyC"),
     {"Target": None, "Empty": b"", "Target/Empty": b""}),
    ("same-folder", files, menu + "KeyM,r60,Space,r60," + menu + "KeyP,r60,KeyY", files),
    ("cleared", source, transfer("KeyM").replace("ArrowUp", menu + "KeyX,r60,Space,r60,ArrowUp"), source),
    ("nested-move", {"From": None, "From/A.BIN": data, "To": None},
     "Enter,r100," + menu + "KeyM,r60,Space,r60,Backspace,r100,ArrowDown,Enter,r110,"
     + menu + "KeyP,r60,KeyY", {"From": None, "To": None, "To/A.BIN": data}),
    ("second-page", pages, "ArrowRight,r90," + delete + "KeyY",
     {k: v for k, v in pages.items() if k != "Entry 12.TXT"}),
    ("last-file", {"Only": b"data"}, delete + "KeyY", {}),
    ("limit", {"A"*96: b"data"}, menu + "KeyR,r25,Backspace,KeyB,Enter",
     {"A"*95 + "b": b"data"}),
    ("nested", {"Games": None}, "Enter,r90," + new + "KeyA,Enter",
     {"Games": None, "Games/a": None}),
    ("sorted", files, rename + "KeyZ,KeyZ,Enter,r75,KeyY", {"zz": b"game", "Z.CPR": b"other"}),
    ("prefix", {"File": b"1", "File1": b"2"}, delete + "KeyY", {"File1": b"2"}),
    ("empty", {}, new + "KeyA,Space,KeyB,Enter", {"a b": None}),
    ("rename", files, rename + "KeyB,Period,KeyC,KeyP,KeyR,Enter,r75,KeyY",
     {"b.cpr": b"game", "Z.CPR": b"other"}),
    ("delete", files, delete + "KeyY", {"Z.CPR": b"other"}),
    ("cancel", files, delete + "KeyN", files),
    ("collision", files, rename + "KeyZ,Period,KeyC,KeyP,KeyR,Enter,r75,KeyY", files),
    ("folder", {"Alpha": None}, rename + "KeyB,Enter", {"b": None}),
    ("no-rmdir", {"Alpha": None}, delete + "KeyY", {"Alpha": None}),
    ("paired", pair, rename + "KeyB,Enter", pair),
    ("save-kept", pair, delete + "KeyY", {"Game.SAV": save}),
    ("protect", {"m4": None}, rename + "KeyB,Enter", {"m4": None}),
    ("inside", {"m4": None, "m4/config.txt": b"keep"}, "Enter,r90," + delete + "KeyY",
     {"m4": None, "m4/config.txt": b"keep"}),
    ("escape", files, rename + "KeyA,Escape", files),
    ("too-long", {"A"*100: b"keep"}, delete + "KeyY", {"A"*100: b"keep"}),
    ("edit", {"Games": None}, menu + "KeyR,r25,Backspace,KeyX,Enter", {"Gamex": None}),
    ("duplicate", {"Games": None}, new + "KeyG,KeyA,KeyM,KeyE,KeyS,Enter", {"Games": None}),
    ("invalid", {}, new + "Period,Period,Enter", {}),
]


shared = {"saves": None, "Game.CPR": b"game", "saves/Game.SAV": save}
ren = rename + "KeyB,Period,KeyC,KeyP,KeyR,Enter,r75,"
to = {"Target": None, "Target/Game.CPR": b"game", "Target/Game.SAV": save}
conflict = {**pair, "b.SAV": b"keep"}
shared_card = {**shared, "Target": None}
share_keys = "ArrowDown,r30," + transfer("KeyM")
tmp_card = {"Target": None, **pair, "Target/M4PAIR.TMP": b"precious"}
taken = {"Target": None, **pair, "Target/Game.CPR": b"precious"}
sav_taken = {"Target": None, **pair, "Target/Game.SAV": b"precious"}
hexagon = {"MYCPR": None, "saves": None, "MYCPR/HEXAGON-GX.cpr": b"game",
           "saves/HEXAGON-GX.SAV": save}
hex_keys = "Enter,r90," + rename + "KeyH,KeyE,KeyX,KeyA,KeyG,KeyO,KeyN,Period,KeyC,KeyP,KeyR,Enter,r75,"
pairs = [
    ("hexagon-cancel", hexagon, hex_keys + "KeyN", hexagon),
    ("hexagon-confirm", hexagon, hex_keys + "KeyY",
     {"MYCPR": None, "saves": None, "MYCPR/hexagon.cpr": b"game", "saves/hexagon.SAV": save}),
    ("rollback", pair, ren + "KeyY", pair),
    ("rollback-move", {"Target": None, **pair}, transfer("KeyM"), {"Target": None, **pair}),
    ("shared-move", shared_card, share_keys,
     {"Target": None, "Target/Game.CPR": b"game", "saves": None, "saves/Game.SAV": save}),
    ("shared-copy", shared_card, share_keys.replace("KeyM,r60", "KeyC,r60"),
     {**shared_card, "Target/Game.CPR": b"game"}),
    ("temp-busy", tmp_card, transfer("KeyC"), tmp_card),
    ("cart-busy", taken, transfer("KeyC"), taken),
    ("save-busy", sav_taken, transfer("KeyM"), sav_taken),
    ("unpaired-cancel", files, ren + "KeyN", files),
    ("local-rename", pair, ren + "KeyY", {"b.cpr": b"game", "b.SAV": save}),
    ("shared-rename", shared, "ArrowDown," + ren + "KeyY",
     {"saves": None, "b.cpr": b"game", "saves/b.SAV": save}),
    ("local-move", {"Target": None, **pair}, transfer("KeyM"), to),
    ("local-copy", {"Target": None, **pair}, transfer("KeyC") + ",r150", {**to, **pair}),
    ("pair-cancel", pair, ren + "Escape", pair),
    ("pair-conflict", conflict, "ArrowDown," + ren + "KeyY", conflict),
    ("dual-location", {**shared, **pair}, "ArrowDown," + ren + "KeyY", {**shared, **pair}),
    ("bad-size", {**pair, "Game.SAV": b"keep"}, ren + "KeyY", {**pair, "Game.SAV": b"keep"}),
    ("pair-long", {"My Long Game.cPr": b"cart", "My Long Game.sAv": save},
     ren + "KeyY", {"b.cpr": b"cart", "b.SAV": save}),
]


def run(case):
    label, initial, keys, expected = case
    with tempfile.TemporaryDirectory(prefix="m4fe-files-") as tmp:
        work = Path(tmp)
        card = work / "sd"
        card.mkdir()
        for name, data in initial.items():
            path = card / name
            if data is None:
                path.mkdir()
            else:
                path.write_bytes(data)
        shutil.copyfile(sys.argv[2], work / "para.rom")
        test_rom = rom
        if label.startswith("rollback"):
            # Force an error just after the first successful rename.
            for src in root.glob("*.asm"):
                shutil.copyfile(src, work / src.name)
            src = work / "pairs.asm"
            before = src.read_text()
            marker = "    ld hl,pairOld\n    ld de,pairNew\n    call dlRename"
            assert before.count(marker) == 1
            src.write_text(before.replace(marker, "    ld a,42\n    ld (#70fc),a\n    or a"))
            test_rom = assemble(work)[0]
        (work / "test.rom").write_bytes(test_rom)
        subprocess.run([str(exe), "--model", "cpc6128plus", "--m4", "sd",
                        "--xrom", "7=para.rom", "--xrom", "5=test.rom",
                        "--type", r"|NAV\n", "--keys", "r180," + keys + ",r120",
                        "--frames", "600", "--shot", "screen.bmp", "--dumpram", "ram.bin"],
                       cwd=work, check=True, timeout=90,
                       creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
        actual = {p.relative_to(card).as_posix(): None if p.is_dir() else p.read_bytes()
                  for p in card.rglob("*")}
        ram = (work / "ram.bin").read_bytes()
        if label.startswith("rollback"):
            assert ram[0x70fc] == 42, "Fault injection never reached"
        if label in ("sorted", "last-file", "second-page"):
            count = int.from_bytes(ram[0x4a35:0x4a37], "little")
            row = int.from_bytes(ram[0x4a37:0x4a39], "little")
            page = int.from_bytes(ram[0x4a3b:0x4a3d], "little")
            assert count == len(expected), (label, count)
            assert row + page == {"sorted": 1, "last-file": 0, "second-page": 12}[label]
        if label == "mark-limit":
            assert ram[0x70fa] == 32, ram[0x70fa]
            for i in range(32):
                start = 0x1001 + 128*i
                assert ram[start:start+97].split(b"\0")[0] == f"File{i:02}.TXT".encode()
        if label == "batch-stop":
            assert ram[0x708c] == ord("M") and ram[0x70fa:0x70fc] == bytes([1, 1])
        if label in ("copy", "move", "nested-move", "zero", "large"):
            assert ram[0x708c] == 0 and ram[0x4a35:0x4a37] == b"\x01\x00", label
        if actual != expected:
            shutil.copyfile(work / "screen.bmp", root / "build" / (label + ".bmp"))
            print(label, "FAILED", list(actual), ram[0x708c:0x709c], ram[0x70fa:0x70fc], ram[0x1000:0x1010], flush=True)
            return False
        print(label, "OK", flush=True)
        return True


if "--pairs" in sys.argv:
    cases = pairs
elif "--multi" in sys.argv:
    cases = multi
elif "--large" in sys.argv:
    large = bytes(range(256)) * 2048
    card = {"Target": None, "Game.CPR": large}
    cases = [("large", card, transfer("KeyC") + ",r1500", {**card, "Target/Game.CPR": large})]
elif "--transfer" in sys.argv:
    cases = cases[:next(i for i, case in enumerate(cases) if case[0] == "second-page")]

else:
    cases += multi + pairs

with ThreadPoolExecutor(max_workers=3) as pool:
    results = list(pool.map(run, cases))
assert all(results)
