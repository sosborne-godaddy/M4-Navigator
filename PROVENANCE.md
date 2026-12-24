# M4 Navigator source and credits

M4FE Enhanced grew from a disassembly of Abalore's M4FE, with an earlier CPR patch. The local history begins at Enhanced v3.0. Both the source tree and Git history still contain inherited material. Flibblesan developed M4 Navigator from that work. The launcher retains the credit **Based on M4FE by Abalore**.

## Compact development branch

`unpack.asm` uses the standard ZX0 decoder by Einar Saukas and Urusergi, adapted from the copy bundled with RASM. Keep [the BSD 3-Clause licence](ZX0-LICENSE.txt) with source and binary distributions. Use the unpacked images when comparing code with older versions. Compression obscures byte matches.

## What the comparison establishes

The local reference is `M4FEv203.rom` (12,379 bytes) beside the M4ROM workspace, together with `M4FEv203.asm`. The CPR-patched versions and the archived 2.0.5 browser are intermediate builds. The historical v3.2 comparison below uses Git tag `v3.2-original` (a2f1e87, 15,519 occupied bytes). Development changes described here were subsequently promoted to stable v3.2. Offsets refer to the builds reviewed. Comparing identical byte sequences misses relocated and edited code. It also counts data, common firmware calls and short instruction sequences. **There is no reliable percentage of original code from these matches.**

Examples below use hexadecimal file offsets, including for code copied to RAM. These are starting points for review, not an exhaustive inventory.

| Area | 2.0.3 | Original v3.2 | Evidence and current status |
| --- | --- | --- | --- |
| Firmware and keyboard setup | 00A0 | 0093 | 51 matching bytes. Development now binds the six joystick inputs from a table. Firmware initialisation still follows the inherited sequence. |
| Workspace clearing | 00E2 | 00C9 | 16 matching bytes in v3.2. Development initialises session state directly and clears the handoff separately. See [startup](DEVELOPMENT.md#development-startup). |
| Selected file address | 0AA8 | 0C44 | 19 matching bytes. Replaced with a bounded page-relative offset. The 20-byte entry layout remains. |
| Previous row and page | 0DE6 | 0DD5 | 13 matching bytes. Removed five calls and the routine. The sorted browser uses its own row, page and folder history. |
| BASIC launch stub and names | 2A3B | 0E94 | 44 matching bytes in v3.2. Development now uses a fixed RAM pointer for the far call and builds the quoted argument in the shared packet buffer. |
| M4 command sender | 2B3D | 0EE0 | 17 matching bytes in v3.2. The development branch now uses an explicit port loop in `transport.asm`. |

## M4 transport review

The rewrite used the existing launcher and M4Duke's local `m4info.txt` (ports, packets, response pointer and commands) and `M4ROM.s` (CAS input refill). The embedded 2.0.8 ROM stores #E800 at #FF02. The launcher now reads this pointer while the M4 ROM is mapped. The firmware bank selectors, packet conventions and calling code retain their lineage.

The sender includes the length byte and strobes #FC00 once after the last byte on #FE00. Directory changes read status before switching back. Metadata requests keep the fixed 142-byte window and trailing zero. Disc reads now use C_READ2 on CAS handle 1 and require success and a count of 256 before copying from offset 8. Check long folder names, parent navigation, a first save and cold reload, downloads and the DSK options panel on a Plus. Emulator tests cannot establish physical bus timing.

## Launcher review

`launch.asm` keeps the original 20-byte row format, extension flags and BASIC ROM entry addresses. The shared alias helper opens files through CAS IN OPEN. Type #16 opens the viewer. For RUN, KL PROBE ROM selects ROM 0's entry from H (#E9BD for 0, #EA7D for 1 and #EA78 otherwise). RST #18 reads a fixed pointer to that far address. HL points at a quoted, unpadded alias in ioPacket+2.

SNA and CTRUP share a far address slot and pass one counted string via IX to #001B. Its data starts at ioPacket+3, so list updates must finish first. CTR uses its own address and takes no arguments. Cartridge save handling and DSK mounting remain in the existing handoff and folder routines. The refactor retains firmware conventions and prior implementation knowledge.

## Disc copier review

The earlier copier used the sector read call as a readability test and overwrote the source in RAM. The development copier keeps the original track, maps each sector ID to its source page and size code, and compares the readback bytes separately. It retains the panel, command lookup, drive parameter offsets and ROM switching conventions from the existing code. The reworked routines use the [AMSDOS BIOS entries](https://www.cantrell.org.uk/david/tech/cpc/cpc-firmware/amsdos.htm) for sector read (#C03C), write (#C03F) and track format (#C042). The [DSK format reference](https://www.cpcwiki.eu/index.php/Format%3ADSK_disk_image_file_format) describes both track length layouts. See the [supported subset](DEVELOPMENT.md#development-disc-copier).

## Phase 5 review of assets and firmware

Run `python check-provenance.py` from M4FE for the local comparison. It reads the archived Enhanced v3.0 ROM, the original v3.2 image from local Git tag `v3.2-original`, the development image and the local CPCSyntaxError OS references. Use `--os-dir`, `--original` and `--rom` to override the external reference locations and the current build. The script copies no ROM content into the repository. Offsets below are hexadecimal file offsets for development commit `f0300cc`. The comparison reports exact runs of at least 12 bytes whose first 12 bytes are not a uniform fill. Some overlap or cross label boundaries. Review the associated instructions before attributing any match.

### Glyphs

At f0300cc the assembly included one external binary, `enhanced-font.bin`. The file was already present at the first local commit, `95451f6`. The Mode 1 browser and Mode 2 viewer use the same packed table at offset 135B. Its 840 bytes cover codes 0 through 8 and 32 through 127. Codes 9 through 31 map to space. The blank at code 0 has no useful identifying features.

| Codes | Bytes | Evidence |
| --- | ---: | --- |
| 32 through 127 | 768 | The complete block matches offset 3900 in the local CPC 464, 664, 6128 and combined 464+/6128+ OS images. The separate 464+ Plus A2 reference differs. Only four individual patterns from this block occur anywhere in the original M4FE ROM (32, 45, 95 and 126). |
| 1 through 4 | 32 | The four arrows match the same four OS images at 3F80. |
| 5 through 7 | 24 | Folder, pointer and header stripe come from the binary font. |
| 8 | 8 | The floppy is defined inline in `enhanced.asm`. Its position in the binary font is blank. |

All four graphics at codes 5 through 8 are present in Enhanced v3.0. Their individual byte patterns were absent from the original 2.0.3 ROM and the five OS references checked. Their designer and earlier history remain unverified. A byte match establishes common data but cannot establish the route by which the data entered the project.

The development build now copies the 800 OS bytes at runtime using the [firmware ROM switching calls](https://cpctech.cpcwiki.de/docs/manual/s968se17.pdf). Four icons are defined inline from the same Enhanced bitmaps. The source assembles without an external font file. The old font stays in the private repository as a regression fixture. The combined font, alias and message changes save 747 ROM bytes at the cost of an 840-byte cache. OS variants that move the glyphs have not been tested.

### Text and startup

At f0300cc the longest qualifying run was 92 bytes at 06B1, including five disc error messages. Another 44 bytes at 0EC6 include the missing-board and empty-folder messages. The RUN error, parts of the viewer prompts and the firmware command names also match. The Enhanced banner credits Abalore and Flibblesan. Preserve that credit when editing the text.

The first 12 bytes of `reset_firmware` at 0081 are the original four calls in order (screen, text, keyboard, cassette). The following joystick setup uses the new table. Both browser and viewer still initialise text, call #BD1C and then select their screen mode. These sequences are distinct from the background ROM banner, which runs before the user enters `|M4FE`. Retain the call order while the first-launch return to BASIC is under investigation. The byte comparison gives no evidence about that intermittent fault.

Other matches worth reviewing are the 19-byte start of `packAlias` at 0DF4, the 15-byte GETPATH call at 0C8B, and short sequences in key handling, directory reset and expansion command invocation. Some are standard calling conventions. The development build now shares a forward alias packer between CAS and expansion commands. It also updates the disc, missing-board, empty-folder and launch messages. The longest remaining qualifying run at this review is 18 bytes at 0E97, covering the RSX names, terminators and banner controls. That measurement cannot establish independent authorship.

## Distribution permission

Abalore, the author of M4FE, granted Flibblesan permission to modify M4FE and subsequently confirmed that the M4 Navigator ROM and source may be made public. This records the permission reported by Flibblesan. The correspondence remains private.

No general licence for downstream reuse is specified here. The release omits the private development history, previous ROM builds, reference firmware and the legacy font fixture. The original source of the four small Enhanced icons remains unverified as described above.

## Regression checks

Run `python check.py` after rebuilding the development ROM. Run `python check-navigation.py path/to/CPCSyntaxError.exe path/to/ParaDOS.rom` to compare ten emulator screenshots against keyboard navigation on the same development ROM. The test drives all six joystick inputs directly and checks both page boundaries, return from a folder and the Mode 2 viewer. It does not test a physical joystick. Use `--reference M4FE-Enhanced-v3.2.ROM` only for builds with the same UI as stable.
