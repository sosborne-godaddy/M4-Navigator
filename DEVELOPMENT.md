# M4 Navigator development notes

See the [user guide](README.md) for installation and everyday use. This file preserves the technical notes and test instructions for the local project.

M4 Navigator by Flibblesan, based on M4FE by Abalore.

Install [M4-Navigator-v1.2.ROM](M4-Navigator-v1.2.ROM) in your existing launcher slot and reset. BASIC shows `M4 Navigator v1.2 - |NAV to launch`. Type `|NAV` to open the browser. Press **C** in the local browser to see the credits, then press any key to return.

Keep your existing M4FE.LST, M4FE.POS, M4FE.CFG and game saves in place. The launcher command has changed from `|M4FE` to `|NAV`. Update any BASIC shortcuts accordingly.

The previous M4FE Enhanced v3.2 release remains available at Git tag `v3.2`. The [source review](PROVENANCE.md) describes the project's origins.

## Features carried over from M4FE Enhanced v3.2

- Press **F** to favourite a game. Press **L** to browse favourites and recent launches. Each SD card keeps its own lists.
- Press **M** to manage files and folders or **I** to inspect file details and SD free space.
- Quit with **Q** or launch a game to remember the highlighted name.
- Press **R** to choose from up to eight user-configured sources.
- On M4 2.0.8, first launch of a compatible cartridge now checks the directory listing before creating a save. This fixes a false `Cannot verify SAV` error with no file present.
- The launcher copies 216 bytes of code and data into RAM at startup, down from 850. Everything still fits in one 16 KiB ROM.

For the release checksum, test coverage and a hardware catalogue check, see v3.2 release notes.

## Getting started

See the [Wi-Fi guide](README.md#wi-fi-downloads) for catalogue and search configuration.

The v1.2 source release includes the current Navigator assembly, ROM and build checks. The historical tags, comparison builds and hardware notes below refer to the original development workspace. See [distribution permission](PROVENANCE.md#distribution-permission).

Use Up and Down to select, Left and Right to change page, Enter or Fire 1 to open, Del or Fire 2 to go back and Q to quit.

## Information

Press **I** in the local browser to see the M4's free space reading, including in an empty folder. For a file the panel shows its long name, CAT alias, type from the extension and exact byte count. For a directory it shows the folder name and identifies it as a directory. Any key returns to the browser.

M4FE opens the file read-only by its long name and requests FSIZE. If the name is clipped by the directory listing (119 visible characters maximum) or the request fails, the panel displays **Unavailable** for size. The CPR save line uses the directory's matching-name check and the browser's cached size result. The Bytes field refers to the CPR. A 16 KiB match does not verify cartridge support or the contents of the save.

## File management

Look for **M Files** in the footer. Back up the card and try these commands in a disposable folder first.

Press **M** in the local SD browser. **Del** in the browser still goes back.

| Key in Files | Action |
| --- | --- |
| **N** | Create a folder in the current directory, including when it is empty. |
| **R** | Edit the selected file or folder name, including its extension. |
| **D** | Review the full filename. **Y** permanently deletes that single file. Any other key cancels. Directories cannot be deleted. |
| **Esc** | Cancel. |

In the editor, **Del** removes the last character, **Tab** clears the name, **Enter** submits and **Esc** cancels. The browser reselects the new name when visible. Names must be printable ASCII, 1–96 characters, without wildcards, path separators, leading or trailing spaces, or a final dot. The same limits apply to the selected source. The M4 handles destination conflicts. M4FE never removes a destination to make way for a rename.

The manager protects the M4 system folder. For paired cartridges see [Cartridges with saves](README.md#cartridges-with-saves). Deleting a cartridge keeps its save, which can then appear in the browser. Favourites and recent paths are unchanged, so remove any stale entries manually. Avoid simultaneous changes through the web interface.

Run `python check-files.py path/to/CPCSyntaxError.exe path/to/ParaDOS.rom` to exercise the v1.2 ROM with disposable cards.

## Remembered selection

Quit the local browser with **Q** or launch a game that qualifies for Recently Played. On the next `|NAV`, the browser uses the M4's current directory and highlights the saved name if it is present there. The highlight follows the name across page changes after sorting. A missing entry or different directory leaves the cursor at the first row. The saved path never triggers a directory change or automatically runs a file.

The card holds one selection in `/M4/M4FE.POS`, a 128-byte record containing `MFP1` and a zero-padded absolute path of up to 123 bytes. The separate record keeps `M4FE.LST` compatible with earlier v3.2 builds. An unchanged selection skips the write. To clear the selection, remove only `M4FE.POS` while M4FE is closed.

Moving the highlight alone does not write to the SD card. Powering off while browsing leaves the previous selection in place. Empty folders, Wi-Fi results, programs within mounted DSKs and paths too long for the record do not replace it. A failed position update does not block exit or launch.

Run `python check-position.py path/to/CPCSyntaxError.exe path/to/ParaDOS.rom` for cold starts, nested paths, sorting, missing entries and list preservation. The emulator tests use `|CD` to simulate the active directory on the physical board.

## Favourites and Recently Played

Highlight a CPR, DSK, SNA, BAS or BIN and press **F** to add or remove a favourite. For a game inside a disc image, favourite the DSK itself. Press **L** in the browser to see Favourites. Press **L** again or **Tab** to switch between Favourites and Recently Played.

With marks active, **F** or **M** then **F** stages new favourites in RAM in reverse order so the first marked file appears first. Duplicate paths are skipped. The ROM validates the batch before calling `libStore` once. Validation failures keep the marks. An SD write failure can still interrupt the store. Run `python check-library.py path/to/CPCSyntaxError.exe path/to/ParaDOS.rom --marked` to test both shortcuts, duplicate handling and capacity checks.

Use **Up/Down** to select an entry. Its path appears below the list. **Enter** opens it through the normal launcher. **F** removes the selected entry from that list only. **Del** returns to the browser. If you move a game, remove the old entry and favourite it again at its new location.

Each list holds eight paths of up to 123 bytes including the leading slash. A full Favourites list stays intact until you remove an entry. Recently Played records launch requests, so a game that fails during startup can still appear. Reopening a game moves it to the top. The oldest entry drops off when a ninth game opens.

The first change creates the 2 KiB file `/M4/M4FE.LST` on that SD card. Leave the M4's own files in place. For an emulator with a bare SD directory, create the `M4` folder to enable lists. Viewing an empty list does not create the file. A list error does not block opening a game from the browser. If the file has an invalid size or header, back it up and move it aside before trying again.

When adding a favourite or recording a launch, a failed read-open now leads to an exclusive creation attempt. An existing file cannot be replaced by this command. The lists screen itself never creates a file. If an error appears, record the complete message. The first pair of hex bytes comes from the named operation and the second pair from the initial OPEN. For OPEN the bytes are the descriptor and result. For commands returning one status byte, only the first byte is meaningful.

## Wi-Fi Downloads

Navigator has no default host. [Configuration](README.md#custom-http-catalogues) accepts static and searchable providers. Each six-byte entry in `pvTable` stores a name pointer, an address pointer and either a count (1?999) or a second address pointer in the config buffer at #4500. Both strings remain valid while the browser uses the results pool. Before requesting a new search, select the source explicitly. Invalid configuration rejects the entire file.

A search prefix receives a form-encoded query. Spaces become `+` and punctuation is percent-encoded. A download prefix receives the alphanumeric ID. HTTPMEM returns a `*02*` header, a 234-space record and up to 32 records of 6 ID, 64 title and 164 description bytes each. Saved results use the same parser. The existing game and format filters apply to both types of provider.

## Downloading games

Open the destination SD folder before searching. Press **D** in the result list or details view. Saved searches also need a working M4 connection to download. The M4 waits for the HTTP transfer. On success the SD browser selects the new file. Press Enter to open it. In the SD browser D still means DSK to disc.

The launcher checks the header and expected length of standard and extended DSK, RIFF CPR and flat 64/128 KiB SNA files. This works even for a listing marked `?`. Archives, chunked snapshots and tapes are outside this build. These checks cannot authenticate downloads over plain HTTP or guarantee compatibility with the Plus.

The filename uses up to 25 cleaned title characters, the catalogue ID in brackets and the detected extension. For example, `Arkanoid 128 ENGLISH [B4262].CPR`. If the file already exists, **Y** replaces it. Any other key cancels and returns to the results. The old file stays in place during download and inspection.

Keep `M4GET.TMP` and `M4GET.BAK` free in the destination folder. M4FE reserves the temporary file with CREATE_NEW. During replacement it moves the old file to the backup, renames the temporary file and removes the backup on success. If interrupted, check the folder before retrying. The backup holds the previous version and the temporary file may be incomplete. The search-only build remains available.

### Empty-folder replacement prompts on M4 2.0.8

The earlier M4FE-Download.ROM treated a zero FSTAT result as proof the target or backup existed. In M4FIRM.BIN the FSTAT handler calls the directory search at #C438. Its loop at #C3EC can return zero with an empty filename (#C400 to #C402 and #C430). The handler copies the record and status at #334C to #3374 without testing for an empty filename. The emulator instead reports error 4 for a missing file.

This build walks the current folder once using LS after inspecting the transfer. It requires M4GET.TMP to be visible, compares whole names case-insensitively, and checks that an existing target can be opened without creating or truncating it. If image inspection fails the lower panel shows the failure stage and the first printable line of the M4 HTTPGET reply when available.

## Directory scan fix verified on the Plus

The previous Compact ROM could hang at the browser frame on a real Plus. It issued FSTAT between READDIR calls when it encountered a SAV. The 2.0.8 firmware uses stack offset #298 for the open directory (firmware offsets #24B6 and #36EE) and also for path processing in FSTAT (#2774). The emulator maintains its own directory list independently.

The browser queues up to 16 SAV keys in #4100 through #48FF. It finishes or resets the directory walk before resolving their CPR names. After a full batch it restarts the scan and skips the physical entries already processed. Unmatched saves rejoin the alias list in physical order. This avoids resuming a cursor after FSTAT. The local scan stays in the current directory. A separate lookup checks the shared save folder.

The original scan fix restored browsing on a physical Plus. The offline browser also worked in initial Plus testing. Live search worked on the Plus with M4FE-Live.ROM. The format and filter checks are described below.

## Cartridge saves

Launch a compatible CPR from `|NAV`. Navigator checks the cartridge declaration (M4SAVE v1 or legacy Midnight Run MRX4) before opening a save for update. Ordinary cartridges still launch normally. Browsing creates neither files nor folders for saves.

1. Navigator looks for `/saves/Game.SAV` first, even for `/Games/Game.CPR`.
2. If no shared match is found, Navigator uses an existing `/Games/Game.SAV` in place.
3. If neither exists, Navigator creates `/saves` as needed and creates a zero-filled 16,384-byte file there. The SD card must be writable.

To migrate, back up your saves and copy only the matching cartridge saves into the root `saves` folder. Keep their names. If both copies exist, only the shared file receives updates. A wrong size or foreign record in the selected shared file stops launch. Navigator never synchronises the copies. Cartridges with the same filename in different folders use the same shared save. Use distinct filenames for independent progress.

On a real Plus, the browser and rename check both missed an existing shared save. Both depended on a filtered directory listing for `/saves/*`. The board's exact reply is unknown. Navigator now opens the absolute shared filename read-only (#81) for each visible CPR and caches the location and size mark. It completes the current folder's long-name scan before opening any file because M4 commands share scratch space.

Launch repeats the lookup independently. Missing file, missing path and generic #FF failures allow the local fallback. A failed lookup cannot authorise an overwrite. Creation uses exclusive OPEN (#86) and an existing save must pass size and game-record checks before the game gets a writable handle. Rename checks the source again against its cached location, rejects conflicts and asks for explicit confirmation even when it finds no companion.

An incorrect FSTAT result for another game reproduced both a false icon and a wrong-record rejection in the previous build. This was a simulated failure. The exact response from the physical board remains unknown. M4FE distinguishes size, read and record errors.

**Save icons in v3.2.** The Plus showed two false size warnings after adding an unrelated CPR to a folder. Removing that CPR restored the floppy icons. The games still loaded their saves. Injecting stale FSTAT sizes reproduced the warnings in the old ROM, though the physical board's reply remains unknown. The browser now opens each listed companion by its full name, read-only (#81), calls FSIZE and closes the handle. It caches the result for the icon and Info. An incomplete reply or failed operation shows `?`. This adds two M4 commands per checked save. The separate launch validation is unchanged. The Plus test confirmed that both icons returned with all three CPRs present.

A local SAV beside its matching CPR is hidden in the browser, including when the CPR is an ordinary cartridge. Unpaired saves and directories remain visible. A floppy symbol on a CPR means a same-name file of the expected size exists. It does not prove the game can save. A blank space normally means no save yet. An exclamation mark indicates a size mismatch. A question mark means the name or file could not be verified. Keep filenames within 119 bytes including the extension. A clipped name blocks a recognised save launch.

Creation uses exclusive mode #86. If the name exists, creation fails without replacing the file. Existing records still go through size and game checks before the update handoff. Back up progress before testing. If creation is interrupted, a partial file may remain. Inspect it on a PC before retrying. M4FE never automatically deletes or repairs it.

## Browser tools

* **S Find.** Enter up to 16 characters from the start of a long filename or 8.3 alias. Matching ignores ASCII case. Del erases the previous character. Enter submits and an empty query returns to the browser.
* **V View.** The 80-column Mode 2 reader shows the selected filename, current page and 21 rows of text. Enter or Fire 1 advances. Del or Fire 2 returns to the browser. At the end of the file any key returns. The reader accepts CR, LF and CRLF line endings.
* **D DSK to Disc.** Select a DSK, check the source and drive, then use D to switch drive, F to toggle formatting and V to toggle verification. E exits. **S starts immediately and overwrites the destination disc.** The counter shows the current track, starting at 1. Use a spare disc for testing.

Track data at #4F00 reuses the sorted directory cache. After a transfer the browser rebuilds that cache while retaining the folder history, directory, page and row.

## Build

Run these commands with Python 3 and RASM on PATH.

    python build.py
    python check.py

The build writes `M4-Navigator-v1.2.ROM`. The v1.1 reference occupied 16,361 bytes. The compact build occupies 15,492 bytes with paired save operations, leaving 892 bytes at #FC84 through #FFFF. Read the exact free count after every build because relocating a routine can change compression elsewhere.

### Shared workspace

`M4FE-Enhanced.asm` assembles the resident core and two RAM images. RASM bank 1 separates the images at assembly time only. `compact.asm` stores the core, a two-byte pointer, and two independent ZX0 streams in one 16 KiB ROM. Only install the final ROM. The intermediate raw output is unusable as a cartridge.

| Image | Runtime addresses | Bytes before packing | ROM bytes |
| --- | --- | ---: | ---: |
| Resident code, including decoder | #C000 to #D75D | 5,982 | 5,982 |
| Pointer to packed tools | #D75E to #D75F | 2 | 2 |
| Browser, catalogue and shared routines | #7450 to #991C | 9,421 | 6,723 |
| Viewer, disc copier and file transfers | #7450 to #82A8 | 3,673 | 2,785 |

No extra RAM is reserved at boot. Use a fresh BASIC prompt. The launcher overwrites workspace and does not preserve an existing BASIC program. At entry the stack must be at least 512 bytes above the end of the larger image. The stack check cannot detect arbitrary software using this memory. The normal 64 KiB address space suffices.

Place shared routines in the resident core or after `sharedStart` in the browser image. Tools displace only the catalogue. Tools must return through the resident exit routines. Never call into a displaced image, retain its pointers across a switch, or decompress over a pending return address. Keep writable state outside both images. The glyph cache ends at #7448 exclusive. The handoff remains at #7000.

The tools image can grow by 824 bytes before it reaches `sharedStart`. The browser has 227 bytes below the #9A00 limit. Both images still share the remaining ROM budget.

`marks.asm` uses #1000 through #1FFF below the CAS buffer for 32 records. Each holds the save pairing flag, the original filename and a favourite eligibility flag at byte 127. The browser compares names across sort cache reloads. Leaving the directory clears uncommitted marks.

`transfer.asm` stores the source prefix, action, remaining count and queue index between the save contract and glyph cache. It checks path lengths before arming the clipboard and checks each destination before transfer. Only successful transfers advance the index. It uses C_RENAME for moves and two independent handles for copies. CREATE_NEW protects existing files. Reads and writes use blocks of up to 128 bytes and a 32-bit remaining count. A failed transfer never triggers an erase. Run `python check-files.py path/to/CPCSyntaxError.exe path/to/ParaDOS.rom` with `--transfer` for single files, `--multi` for selections or `--large` for a 512 KiB copy.

`pairs.asm` runs from the tools overlay. The shared `matchListedName` routine stays above that overlay so the local directory scan can finish before opening a shared save. For rename, the fresh lookup must agree with the selected slot. The 16 KiB size check uses a read-only handle. Each rename uses C_RENAME and the second failure triggers a reverse rename of the CPR. This is best-effort recovery, with no journal. Shared saves retain their path across transfers. A local copy uses exclusive creation and checks the temporary save size before publishing.

Run `check-files.py` with `--pairs` for paired transfers, collisions and simulated second-rename failures. `check-first-save.py` runs the SDK counter again after a shared rename and emulator restart.

Run `python package-release.py` with the adjacent SaveSDK and M4Catalogue folders to create a local test archive containing the decoder licence and compact source. The checks rebuild it from an extracted copy.

The optimisation after `864382c` recovered 634 bytes while keeping the 217-byte RAM image identical. Shared routines handle file modes, seeks, small file sizes, status replies, folder changes and common screen drawing. The viewer positions the right caption by column. Footer records store X, Y and key width, then the key and caption as zero-terminated strings. A zero width omits the key. X=0 ends the table.

Run `python check-panels.py path/to/CPCSyntaxError.exe path/to/ParaDOS.rom` to compare the panels against v1.1 at `8e68eb2`. Run `check-ram.py` with the same arguments to check the live RAM image on CPC464 and Plus.

The firmware expects three-byte jumps at #C006 and #C009. Preserve both when shortening branches. The browser and viewer share a packed font cache. Each invocation uses KL L ROM ENABLE and KL ROM RESTORE around a single copy from the standard CPC lower ROM. Characters 32 through 127 come from #3900 and the four arrows from #3F80. The launcher supplies the blank and four local icons. Codes 9 through 31 display as spaces. Replacement firmware with a different font layout can affect the display. The cache uses 840 bytes of RAM and the complete change saves 747 ROM bytes compared with f0300cc.

CAT aliases are packed in one forward pass. The shared routine keeps spaces inside a name and trims padding before the extension and at the end. It preserves the command word and clears the unused name bytes. CAS, BASIC RUN, folder fallback, cartridge and snapshot commands all use the same conversion. Long-name lookup for saves remains separate.

### Development startup

`startup.asm` copies the RAM routines and command names, then clears the cartridge handoff. On each invocation it finds NAV and SD through KL FIND COMMAND, keeping the two ROM numbers for bank switching. GETPATH supplies a far address for reading the active folder. If a required lookup fails, startup returns to BASIC before entering the browser.

The launcher resolves SNA when opening a snapshot, CTRUP and CTR when opening a cartridge, and CPM when entering the disc copier. A missing optional command only affects its own action. DISC was resolved but never called, so the launcher no longer looks it up.

The session starts with empty folder history, local browsing, drive A, format off and verify off. The directory reader resets the cache, row, page and count. GETPATH provides the terminated path after the leading slash. When there is no folder history, Del finds the exact child folder using that path. No routine should rely on the previous blanket clear of #2000 through #4E41.

Run `python check-info.py path/to/CPCSyntaxError.exe path/to/ParaDOS.rom` for file sizes, empty directories, save scenarios and long names. Run the catalogue test with `--scan --last` to exercise slot 8 and multiple indexes.

## Source map

* info.asm reads file information and the free space text on demand.

* position.asm remembers one exact path on quit or launch using the library path builder and M4 file routines.
* files.asm implements local file management and shares the M4 rename and erase commands with catalogue-download.asm.
* library.asm stores favourites and recent launches. providers.asm reads optional catalogue settings and handles source selection.
* catalogue-http.asm builds the query, sends HTTPGETMEM (#4328) and reads COPYBUF (#4329) in chunks of up to 117 bytes. catalogue.asm validates and displays both live and saved responses.

* catalogue-download.asm requests the configured image via HTTPGET (#4320), validates the staged image and publishes it with RENAME (#430F). sort.asm provides exact long-name selection.
* M4FE-Enhanced.asm handles navigation. launch.asm dispatches files, directories and mounted discs. enhanced.asm renders the browser. panels.asm contains the Find panel, messages and the alias helper used by View and Disc.
* disk.asm handles disk operations. disc-panel.asm renders the options and progress. viewer.asm uses the browser glyph cache. enhanced-font.bin remains a test reference.
* ram.asm contains the BASIC launch stub, command names, packets, and routines that must remain visible when the upper ROM changes.
* transport.asm sends M4 packets from RAM, selects the SD ROM for replies and reads the response address from #FF02. CTRBOOT sends directly while the launcher ROM still holds its packet.
* sort.asm manages the sorted directory cache. savecheck.asm matches saves. m4handoff.asm supplies compatible games with an open file and save record.

### Development disc copier

The copier accepts single-sided standard and extended DSK files with complete track data. It checks the signature, track number, side, sector count, unique IDs, sector sizes and track length. Each track can hold up to 29 descriptors and 7,936 bytes of data. Sector sizes must be 256, 512, 1,024, 2,048 or 4,096 bytes. The target drive and ROM must also support the requested geometry. Images with missing tracks, recorded sector errors, repeated IDs, nonstandard stored lengths or multiple sides are outside this copier's supported layouts. Mounting a DSK with Enter is separate.

The copier reads a complete track before formatting or writing it. Earlier tracks can already have been overwritten when a later track fails. An interrupted write or failed verification can also leave a partially written disc. Format uses the original ID order. Writes and reads visit sectors in ID order. Verify reads back each sector into a separate buffer and compares every byte with the source. The copier restores the saved drive parameters and rebuilds the browser on exit. Test physical writes only on disposable media.

## Development RAM layout

| Range | Bytes | Purpose |
| --- | ---: | --- |
| #2800 through #2BFF | 1,024 | Track header, disc header, source page and size code by sector ID during transfers. |
| #3000 through #3FFF | 4,096 | Optional readback buffer. Ends before the folder history. |
| #4A3F through #4A47 | 9 | Far addresses for GETPATH, SNA or CTRUP, and CTR. Only use an address after a successful lookup. |
| #4F00 through #6DFF | 7,936 | Source track data during transfers. Reuses sorted directory storage. |
| #6E42 through #6F19 | 216 | Copied from ROM at launch. Includes the disc read, write and format calls. |
| #6F1A through #6F8D | 116 | Writable format IDs. The copier fills one tuple per sector before formatting. A 256-byte track header holds at most 29 eight-byte sector entries after its 24-byte prefix. |
| #7000 through #708A | 139 | Dedicated cartridge handoff. Cleared on launcher entry and failed boot. Both the legacy and v1 layouts keep their original addresses. |
| #7100 through #7447 | 840 | Shared Mode 1 and Mode 2 glyph cache populated on entry. |

The browser uses READDIR directly and leaves the firmware UDIR hook at #BEA3 alone. The copied image is 18 bytes smaller than the original v3.2. The format IDs end 114 bytes below the cartridge handoff.

## Verification

Navigator v1.2 includes `check.py`, `check-files.py`, `check-icons.py`, `check-first-save.py`, `check-library.py`, `check-launch.py` and `check-download.py`. The first-save test needs the sibling SaveSDK folder. Other scripts mentioned here are historical or local tests. The launch test needs an M4-enabled CPCSyntaxError installation and your own ParaDOS ROM.

CAS reports file type `#16` for plain text, including ASCII BASIC loaders such as M4IRC.BAS. On Open, Navigator checks the selected entry's extension and passes BAS files to RUN. Other plain text opens in the viewer. **V** explicitly opens the viewer for either. The regression test includes a mixed-case long filename on a 6128 and an 8.3 filename on a 6128 Plus.

On the physical Plus, development build `4ea6f89` passed the browser text, arrow and icon checks, long filename display, Mode 2 viewer, BAS, DSK and CPR launches, and score retention in both Midnight Run GX and Hexagon GX. The intermittent return to BASIC on first launch after a ROM replacement remains open. The stable build removes the temporary trace and exits quietly on Q.

Run `python check-launch.py path/to/CPCSyntaxError.exe path/to/ParaDOS.rom` to generate and launch two ASCII BASIC loaders, two tokenised BASIC programs and an ordinary cartridge. The test checks RAM written by each program. A separate temporary ROM stops at the SNA far jump so the test can inspect the argument and CPU registers. Check actual snapshot restoration on hardware.

Run `python check-startup.py path/to/CPCSyntaxError.exe path/to/ParaDOS.rom` to check the 128 character codes, alias packets, different ROM slots, nonzero workspace, missing commands and returning to a parent without history. The script uses disposable SD folders and a temporary instrumented ROM for the error cases.

Run `python check-library.py path/to/CPCSyntaxError.exe path/to/ParaDOS.rom` to test both lists across fresh emulator sessions with a disposable SD folder. Add `--lowercase` to use a directory called `m4`. Add `--failed-open` to build a temporary ROM simulating a generic OPEN failure and verify exclusive creation and collision handling.

Run `python check-icons.py path/to/CPCSyntaxError.exe path/to/ParaDOS.rom` for the three-cartridge folder, stale metadata, incorrect file size and unavailable size. Each browser run checks that no file was modified.

Run `python check-pair.py path/to/CPCSyntaxError.exe path/to/ParaDOS.rom` to simulate Midnight Run receiving Hexagon metadata. The temporary ROM redirects one FSTAT query. The test uses Counter under a long filename by default and accepts `--game path/to/Midnight-Run-GX.cpr` for the release cartridge. It verifies the single icon, checks the correct handoff with both saves present and compares the unrelated file byte for byte.

Run `python check-first-save.py path/to/CPCSyntaxError.exe path/to/ParaDOS.rom` to test browsing without creation, a simulated false positive from FSTAT, and protection of wrong-size and foreign saves. Append paths to compatible CPRs to check creation on fresh temporary cards. For HGXS and MRGX v1 cartridges with 16-byte records the test also checks the blank save handoff in the game-specific RAM location. Only the simulation builds modify the FSTAT response in a temporary ROM.

Run `python check-ram.py path/to/CPCSyntaxError.exe path/to/ParaDOS.rom` to inspect the emulated RAM after folder navigation. The test checks the save area, the byte following it, and the launch flags for a folder and mixed-case extensions.

Run `python check-disc.py path/to/CPCSyntaxError.exe path/to/ParaDOS.rom` to write a generated 40-track DSK to a temporary virtual drive. The test compares all 360 sector payloads and the browser before and after transfer. Use `--tracks 2 --format --verify` to exercise the drive options on a short image. Use `--tracks 2 --format --truncate` to remove the last byte of a source image. The first track must transfer and the second must stay blank. Use `--tracks 2 --extended --interleave --verify` for a different sector order. Use `--tracks 2 --verify --fault verify` to change the last byte of the first readback sector in a temporary test ROM. The test expects verification to stop before the second track. Other fault options cover malformed images and simulated write and format errors. The emulator must support `--disk-writeback`. No physical drive is accessed.

On a physical Plus with M4 firmware 2.0.8, M4FE-DownloadFix.ROM successfully downloaded and launched Robocop 2 (CPR) and Arkanoid (DSK). The v3.1 release differs from that image in three bytes, covering the ROM version, BASIC banner and browser header. SNA display issues on the Plus remain possible.

Run `python check-download.py path/to/CPCSyntaxError.exe path/to/ParaDOS.rom` with the patched emulator and M4 ROM installed. This configures a loopback source on a disposable SD card and checks a live query in an empty DOWNLOAD subfolder, similar and mixed-case names, fresh snapshots, replacement, cancellation, occupied temporary and backup names, a short snapshot, an HTML response and an invalid ID. No public server or physical SD card is used for these tests.
