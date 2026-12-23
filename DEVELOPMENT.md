# M4 Navigator development notes

See the [user guide](README.md) for installation and everyday use. This file preserves the technical notes and test instructions for the local project.

M4 Navigator by Flibblesan, based on M4FE by Abalore.

Install [M4-Navigator-v1.0.ROM](M4-Navigator-v1.0.ROM) in your existing launcher slot and reset. BASIC shows `M4 Navigator v1.0 - |NAV to launch`. Type `|NAV` to open the browser. Press **C** in the local browser to see the credits, then press any key to return.

Keep your existing M4FE.LST, M4FE.POS, M4FE.CFG and game saves in place. The launcher command has changed from `|M4FE` to `|NAV`. Update any BASIC shortcuts accordingly.

The previous M4FE Enhanced v3.2 release remains available at Git tag `v3.2`. The [source review](PROVENANCE.md) describes the project's origins.

## Features carried over from M4FE Enhanced v3.2

- Press **F** to favourite a game. Press **L** to browse favourites and recent launches. Each SD card keeps its own lists.
- Press **M** to manage files and folders or **I** to inspect file details and SD free space.
- Quit with **Q** or launch a game to remember the highlighted name.
- Press **R** to use CPC Rulez or choose from up to seven optional HTTP catalogues.
- On M4 2.0.8, first launch of a compatible cartridge now checks the directory listing before creating a save. This fixes a false `Cannot verify SAV` error with no file present.
- The launcher copies 216 bytes of code and data into RAM at startup, down from 850. Everything still fits in one 16 KiB ROM.

For the release checksum, test coverage and a hardware catalogue check, see v3.2 release notes.

## Getting started

Search CPC Rulez from your CPC, inspect a listing and download a game into the current M4 SD folder. The browser selects the downloaded file so you can launch it with Enter. The catalogue filters out entries marked uncracked and shows estimated formats. Saved searches are available offline.

For a first download, open the destination folder, press **R**, type **arkanoid** and press **Enter**. Select a result and press **D**. Wait for the file browser to return, then press **Enter** to open the game.

The v1.0 source release includes the current Navigator assembly, ROM and build checks. The historical tags, comparison builds and hardware notes below refer to the original development workspace. See [distribution permission](PROVENANCE.md#distribution-permission).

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

The manager protects the M4 system folder. A cartridge with a detected companion SAV cannot be renamed here. Rename both files together on a PC to maintain the pairing. Deleting a cartridge keeps its save, which can then appear in the browser. Favourites and recent paths are unchanged, so remove any stale entries manually. Avoid simultaneous changes through the web interface.

Run `python check-files.py path/to/CPCSyntaxError.exe path/to/ParaDOS.rom` to exercise the development ROM with disposable cards.

## Remembered selection

Quit the local browser with **Q** or launch a game that qualifies for Recently Played. On the next `|NAV`, the browser uses the M4's current directory and highlights the saved name if it is present there. The highlight follows the name across page changes after sorting. A missing entry or different directory leaves the cursor at the first row. The saved path never triggers a directory change or automatically runs a file.

The card holds one selection in `/M4/M4FE.POS`, a 128-byte record containing `MFP1` and a zero-padded absolute path of up to 123 bytes. The separate record keeps `M4FE.LST` compatible with earlier v3.2 builds. An unchanged selection skips the write. To clear the selection, remove only `M4FE.POS` while M4FE is closed.

Moving the highlight alone does not write to the SD card. Powering off while browsing leaves the previous selection in place. Empty folders, Wi-Fi results, programs within mounted DSKs and paths too long for the record do not replace it. A failed position update does not block exit or launch.

Run `python check-position.py path/to/CPCSyntaxError.exe path/to/ParaDOS.rom` for cold starts, nested paths, sorting, missing entries and list preservation. The emulator tests use `|CD` to simulate the active directory on the physical board.

## Favourites and Recently Played

Highlight a CPR, DSK, SNA, BAS or BIN and press **F** to add or remove a favourite. For a game inside a disc image, favourite the DSK itself. Press **L** in the browser to see Favourites. Press **L** again or **Tab** to switch between Favourites and Recently Played.

Use **Up/Down** to select an entry. Its path appears below the list. **Enter** opens it through the normal launcher. **F** removes the selected entry from that list only. **Del** returns to the browser. If you move a game, remove the old entry and favourite it again at its new location.

Each list holds eight paths of up to 123 bytes including the leading slash. A full Favourites list stays intact until you remove an entry. Recently Played records launch requests, so a game that fails during startup can still appear. Reopening a game moves it to the top. The oldest entry drops off when a ninth game opens.

The first change creates the 2 KiB file `/M4/M4FE.LST` on that SD card. Leave the M4's own files in place. For an emulator with a bare SD directory, create the `M4` folder to enable lists. Viewing an empty list does not create the file. A list error does not block opening a game from the browser. If the file has an invalid size or header, back it up and move it aside before trying again.

When adding a favourite or recording a launch, a failed read-open now leads to an exclusive creation attempt. An existing file cannot be replaced by this command. The lists screen itself never creates a file. If an error appears, record the complete message. The first pair of hex bytes comes from the named operation and the second pair from the initial OPEN. For OPEN the bytes are the descriptor and result. For commands returning one status byte, only the first byte is meaningful.

## Wi-Fi Downloads

Press **R** to open Wi-Fi Downloads. Without a configuration file this goes directly to CPC Rulez. The launcher supports up to seven static HTTP catalogues alongside CPC Rulez. Use M4 Catalogue Builder to prepare them.

**D** shows a three-stage bar during download, image checks and saving. HTTPGET blocks until the M4 returns, so the bar stays on stage 1 throughout the network transfer. The last two stages may pass quickly. A replacement still requires confirmation.

### Custom HTTP catalogues

Place a plain ASCII file at `/M4/M4FE.CFG`. If M4FE cannot open it, it also looks for the original `/M4FE.CFG` at the root. Enter one provider per line, with a name, HTTP base address and number of index files separated by vertical bars. For example, a server hosting a 33-game collection under /games/ and a smaller collection under /demos/ could use

    Home library|192.0.2.10:8080/games/|2
    CPC demos|192.0.2.10:8080/demos/|1

- Use 1 to 18 printable characters for the name. The address takes up to 80 characters with letters, digits, dots, hyphens, underscores, colons and slashes. Omit the scheme and include the final slash. Use the port if different from 80.
- Count the generated index files, from 1 to 999. Update the count when rebuilding the site. Each index holds up to 32 games.
- Keep the entire file within 768 bytes, without a BOM. LF and CRLF line endings work. A format error displays a warning before opening CPC Rulez.
- Press **1** or Enter for CPC Rulez or **2** through **8** for a listed source. **Del** cancels. The file is read when opening Wi-Fi Downloads from the SD browser.
- In a custom catalogue, **P** and **N** fetch the previous and next index. The number beside the provider name identifies the index. Left and Right turn pages within that index. **R** returns to the provider menu. **D** downloads to the current SD folder using the selected provider. **Del** returns to SD.

Only use trusted HTTP sources. HTTPS, redirects to HTTPS and login credentials are unsupported. An HTTP download can be altered in transit. Image checks validate file structure only.

### CPC Rulez

Type up to 16 printable ASCII characters and press **Enter** to search. **Del** erases a character. **Esc** or an empty submission cancels. Try `arkanoid` first.

For offline use, press **R** then **Tab** to open `SEARCH.TXT` in the current directory. The previous offline build is also available.

Both search modes keep descriptions starting with `Gaming related stuff` and skip those containing the word `uncracked`, ignoring case and punctuation. Titles do not affect this test. Unlabelled games can be missed and an unmarked release may still fail to run. Filtering applies only to the returned records. The previous format build shows all categories.

RulezCharge 0.9b3m4 (English DSK) uses Ctrl+U to toggle the first character of `w=aa` and Ctrl+G to toggle the second between `a` and `k`. The search sets the input flag at #2235, then the editor clears it at #212B before the key test at #2180. Direct queries with aa, ak, ka and kk all returned the same Arkanoid IDs and the same Snapshot Loader utility in testing. M4FE uses the default query and filters locally.

Live search sends the encoded query over plain HTTP to `m4.cpcrulez.fr/index.php?w=aa&s=...`. Use public search terms only. The M4 handles the request synchronously, so the UI waits for the board to respond. The ROM reads the response directly into RAM. Searching leaves the SD card unchanged.

- Up and Down select results. Left and Right change pages. The FORMAT column estimates the medium from the description. A question mark means missing or conflicting clues.
- Enter or Fire 1 shows the estimated format, database ID, title and description. Press **D** to download or any other key to return to the selected result.
- Del or Fire 2 returns to the original SD page and row. Q also leaves the results list.

`rulez.asm` accepts the observed `*02*` layout with one blank 234-byte spacer and up to 32 results. Each result has a six-byte ID field, a 64-byte title and a 164-byte description. These widths come from the Arkanoid capture. The file contains no separate format field. `rulez-format.asm` recognises DSK, CPR, SNA and CDT as whole words, plus `Cartridge file`, `Snapshot file` and disk geometry such as `40 tracks` or `8 Cyls`. It caches one byte per result during parsing. These hints require no additional requests and cannot verify the contents of a game file. A description can end mid-word in the source data. Display names use spaces in place of underscores.

Blank ID slots, including the server no-match message, are excluded. The response temporarily occupies the directory sort pool. The launcher rebuilds the directory cache on return. The original scan fix remains available as a fallback.

## Downloading games

Open the destination SD folder before searching. Press **D** in the result list or details view. Saved searches also need a working M4 connection to download. The M4 waits for the HTTP transfer. On success the SD browser selects the new file. Press Enter to open it. In the SD browser D still means DSK to disc.

The launcher requests attachment 001 only. It checks the header and expected length of standard and extended DSK, RIFF CPR and flat 64/128 KiB SNA files. This works even for a listing marked `?`. Other attachments, archives, chunked snapshots and tapes are outside this build. These checks cannot authenticate downloads over plain HTTP or guarantee compatibility with the Plus.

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
2. If no shared match is listed, Navigator uses an existing `/Games/Game.SAV` in place.
3. If neither exists, Navigator creates `/saves` as needed and creates a zero-filled 16,384-byte file there. The SD card must be writable.

To migrate, back up your saves and copy only the matching cartridge saves into the root `saves` folder. Keep their names. If both copies exist, only the shared file receives updates. A wrong size or foreign record in the selected shared file stops launch. Navigator never synchronises the copies. Cartridges with the same filename in different folders use the same shared save. Use distinct filenames for independent progress.

Version 3.2 checks the actual long-name listing before deciding whether to create a save. On a Plus with M4 2.0.8 we saw a size warning even in the absence of a SAV. A metadata response alone cannot establish that the file exists. The launcher finishes the directory walk before requesting metadata and never uses a cached icon to authorise a write. An existing file still has to pass size and game-record checks.

For each group of up to 60 entries, Navigator scans /saves/ and also checks the current folder if it contains local saves. A separate flag in each cached row records an exact, ASCII case-insensitive match. Only confirmed names qualify for the size check that draws a floppy icon. This can add browsing time in large folders. Launch repeats the listing independently and opens the full SAV name directly, first with #81 for validation and then #83 for update. The short name from FSTAT is never used to open a save. The launcher rechecks size and contents before passing the writable handle to the game.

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

From this directory with RASM on PATH run

    rasm M4FE-Enhanced.asm -ob M4-Navigator-v1.0.ROM
    python check.py

The Python check rebuilds the Navigator ROM and checks padding, glyphs, firmware entries and RAM installation. Navigator v1.0 uses 16,367 bytes and has 17 bytes free at #FFEF through #FFFF. Insert new code before romUsedEnd.

The optimisation after `864382c` recovered 634 bytes while keeping the 217-byte RAM image identical. Shared routines handle file modes, seeks, small file sizes, status replies, folder changes and common screen drawing. The viewer positions the right caption by column. Footer records store X, Y and key width, then the key and caption as zero-terminated strings. A zero width omits the key. X=0 ends the table.

Run `python check-panels.py path/to/CPCSyntaxError.exe path/to/ParaDOS.rom` for a byte-for-byte comparison of eleven emulator screens against the local Git build at `864382c`. The reference includes Files and remembered selection. The comparison excludes the Navigator header and the updated Back and Info key area on the local browser. Use `--reference REVISION` to compare with another build that has the same controls.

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
* files.asm implements local file management and shares the M4 rename and erase commands with rulez-download.asm.
* library.asm stores favourites and recent launches. providers.asm reads optional catalogue settings and handles source selection.
* rulez-http.asm builds the query, sends HTTPGETMEM (#4328) and reads COPYBUF (#4329) in chunks of up to 117 bytes. rulez.asm validates and displays both live and saved responses.

* rulez-download.asm requests attachment 001 via HTTPGET (#4320), validates the staged image and publishes it with RENAME (#430F). sort.asm provides exact long-name selection.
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

Navigator v1.0 includes `check.py` and `check-launch.py`. Other scripts mentioned here are historical or local tests. The launch test needs an M4-enabled CPCSyntaxError installation and your own ParaDOS ROM.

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

Run `python check-download.py path/to/CPCSyntaxError.exe path/to/ParaDOS.rom` with the patched emulator and M4 ROM installed. This redirects a temporary ROM copy to a loopback server and checks a live query in an empty DOWNLOAD subfolder, similar and mixed-case names, fresh snapshots, replacement, cancellation, occupied temporary and backup names, a short snapshot, an HTML response and an invalid ID. No public server or physical SD card is used for these tests.

CPCSyntaxError also downloaded Arkanoid 128 as both CPR and standard DSK, and the unknown-format entry 16211 as extended DSK. The launcher selected the new file even on page six next to a similarly named backup. Replacement of an existing file has been tested in the emulator only.

CPCSyntaxError returned 25 Arkanoid records matching the hardware capture byte for byte, 24 Batman records and two Hexagon records. A search from an empty virtual card left it empty. Tests covered a blank ID response, an unavailable server simulated with an invalid hostname, truncated local data, returning to the original SD selection, and M4 and PicoGX counter reloads. Live catalogue counts may change. Filtering removed five marked uncracked releases from 25 Arkanoid results. The live and saved searches retained the same 20 records, with 17 estimated DSK, two CPR and one unknown.

The patched emulator created saves for Hexagon Dual, legacy Midnight Run and the SDK counter. Hexagon recovered 4 seconds after a restart. The counter advanced on a second launch, including with a 119-byte filename. Tests covered a subfolder, a sixth page, different CPR and SAV aliases, an alias collision, a wrong file size, a foreign record and a PicoGX-only CPR. The original counter also passed first-save creation and cold reload on the Plus.

CPCSyntaxError 0.25.0 with the M4 patches, M4 ROM 2.0.8 and ParaDOS completed a 40-track transfer to a disposable virtual drive. All 360 sector payloads matched. Only six padding bytes in the DSK creator field differed. The browser then matched the original page 2 screenshot pixel for pixel. A malformed track also returned to the same page. These checks do not verify a physical floppy drive.
