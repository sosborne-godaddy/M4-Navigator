"""Rebuild M4 Navigator and verify the packaged ROM."""
from pathlib import Path
import re
import shutil
import tempfile
from build import ROOT as root, ROM, assemble

with tempfile.TemporaryDirectory() as tmp:
    work = Path(tmp)
    for src in root.glob("*.asm"):
        shutil.copyfile(src, work / src.name)
    rom, symbols = assemble(work)
    content = b"".join((work / "build" / (name + ".bin")).read_bytes()
                       for name in ("core", "payload", "tools"))

def check(condition, message):
    if not condition:
        raise SystemExit(message)

def offset(name):
    return symbols[name] - 0xc000

check(not re.search(rb"[a-z0-9-]+(?:[.][a-z0-9-]+)+[.][a-z]{2,}/", content.lower()), "Unexpected built-in host")
check(len(rom) == 16384, "Expected a 16 KiB ROM")
check(rom == ROM.read_bytes(), "Packaged ROM differs")
check(rom[:4] == bytes([1, 1, 2, 0]), "Expected v1.2 background ROM")
check(rom.count(b"M4 Navigator v1.2") == 2, "Check BASIC banner and browser title")
table = int.from_bytes(rom[4:6], "little") - 0xc000
check(rom[table:].startswith(b"M4 NAVIGATO\xd2NA\xd6\0"), "Incorrect ROM name or |NAV command")
check(rom[offset("MSG_BANNER"):].startswith(
    b"\x0f\x02M4 Navigator v1.2\x0f\x01 - |NAV to launch\r\n\0"), "Incorrect launch instructions")
check(b"M4 Navigator by Flibblesan\0" in content and b"Based on M4FE by Abalore\0" in content,
      "Missing credits")
check("TRACESTAGE" not in symbols and "TRACEKEY" not in symbols and b"M4FE received Q" not in rom,
      "Temporary startup diagnostics still present")
check(symbols["GLYPHEND"] <= symbols["PAYLOAD"] <= symbols["TOOLSEND"]
      <= symbols["SHAREDSTART"] <= symbols["UNPACKEND"] <= 0x9a00, "RAM images outside the guarded workspace")
check(int.from_bytes(rom[offset("PACKED"):offset("PACKED")+2], "little")
      == symbols["TOOLSPACKED"] < symbols["ROMUSEDEND"], "Incorrect tools pointer")
used = offset("ROMUSEDEND")
free = len(rom) - used
check(free == symbols["ROMFREEBYTES"] and rom[used:] == bytes(free), "Padding changed")

# The launcher copies only the bank-switching code, names and descriptors.
# Check the emitted copy instructions as well as the assembler's layout.
base = symbols["RAM_FARCALL_STUB"]
end = symbols["RAM_EXT_END"]
size = end - base
start = offset("RAMIMAGE")
check(base == 0x6e42 and size == offset("RAMIMAGEEND") - start > 0,
      "RAM image or copy range changed")
check(symbols["FORMATIDS"] == end and symbols["FORMATIDBYTES"] == 29 * 4
      and end + symbols["FORMATIDBYTES"] <= symbols["CONTRACT"] == 0x7000
      and symbols["CONTRACTSIZE"] == 139, "Disc scratch or save contract overlaps code")
check(symbols["READBACK"] + 4096 <= symbols["HISTORY"]
      and symbols["TRACKDATA"] == symbols["SORTPOOL"]
      and symbols["TRACKEND"] <= base
      and symbols["DISCTRACK"] == 0x4cad,
      "Disc buffers overlap history or executable RAM, or test counter moved")
for label in ("RAMCHANGE", "RAMREAD256", "RAMWRITESECTOR", "RAMREADSECTOR",
              "RAMFORMATTRACK", "REQUESTM4REPLY", "SENDM4PACKET", "RAMRESTORE",
              "M4EXCHANGE", "CHANGEPATH", "RAMPARENTFOLDER", "TRANSFERRETURN",
              "SELECTDISCROM", "SELECTSDROM", "SELECTLAUNCHERROM"):
    check(base <= symbols[label] < end, f"{label} missing from the copied image")

def word(label):
    return symbols[label].to_bytes(2, "little")

copy = (b"\x21" + word("RAMIMAGE") + b"\x11" + word("RAM_FARCALL_STUB")
        + b"\x01" + size.to_bytes(2, "little") + b"\xed\xb0\xcd" + word("CLEARCONTRACT"))
pos = offset("INSTALLNAVIGATOR")
check(rom[pos:pos+len(copy)] == copy, "RAM installer does not copy and clear the expected ranges")
# Verify the BASIC stub and individual firmware strings, independent of order.
stub = b"\xdf" + word("BASICTARGET") + b"\xc9" + bytes(3)
check(symbols["BASICTARGET"] == base+4 and symbols["BASICARGS"] == symbols["IOPACKET"]+2
      and rom[start:start+len(stub)] == stub, "BASIC far call or RUN buffer changed")
pos = start + symbols["FILEARGS"] - base
descriptor = word("FILESTRING") + b"\0" + (symbols["IOPACKET"]+3).to_bytes(2, "little")
check(rom[pos:pos+5] == descriptor and symbols["FILESTRING"] == symbols["FILEARGS"]+2,
      "RSX filename descriptor changed")
for name in ("NAV", "SD", "GETPATH", "SNA", "CPM", "CTRUP", "CTR"):
    address = symbols["RAM_NM_" + name]
    pos = start + address - base
    encoded = name[:-1].encode("ascii") + bytes([ord(name[-1]) | 128])
    check(base <= address and address+len(encoded) <= end and rom[pos:pos+len(encoded)] == encoded,
          f"Missing or malformed RAM command {name}")

# The release contains just the four local icons. The historical font
# fixture provides an extra check when running in the original workspace.
icons = bytes.fromhex("7000fe00fefefe00 4060707870604000 33336666cccc9999 fe9393ff81bd81ff")
fixture = root / "enhanced-font.bin"
if fixture.exists():
    font = fixture.read_bytes()
    check(font[40:64] == icons[:24] and font[256:] not in rom, "Unexpected font data")
pos = offset("LOCALICONS")
check(rom[pos:pos+32] == icons, "Unexpected local icons")
check(symbols["GLYPHS"] == 0x7100 and symbols["GLYPHEND"] == 0x7448,
      "Check the runtime font location and startup tests")
for pos, label in [(6, "ROM_INIT"), (9, "RSX_NAV")]:
    check(rom[pos:pos+3] == b"\xc3" + symbols[label].to_bytes(2, "little"),
          f"Invalid firmware jump to {label}")
print(f"RAM image ({size} bytes) and local icons verified. Used {used:,} bytes. Free {free:,} bytes.")
