# M4 Navigator v1.0

**[Download v1.0 ZIP](https://github.com/sosborne-godaddy/M4-Navigator/releases/download/v1.0/M4-Navigator-v1.0.zip)** · [16 KiB expansion ROM](https://github.com/sosborne-godaddy/M4-Navigator/releases/download/v1.0/M4-Navigator-v1.0.ROM) · [Release notes](https://github.com/sosborne-godaddy/M4-Navigator/releases/tag/v1.0)

**By Flibblesan, based on M4FE by Abalore**

[Installation](#getting-started) · [Save compatibility](#cartridge-saves) · [Building from source](#building-from-source)

M4 Navigator is a file browser and game launcher for Amstrad CPC and Plus computers with an M4 WiFi board. Type `|NAV` at the BASIC prompt to browse your SD card, mount a disc image, launch a game or search for something new to download.

The launcher fits in one 16 KiB expansion ROM. You can browse and launch local games without a network connection.

Games that support saving on both M4 and PicoGX use the same [16 KiB save files](#cartridge-saves). You can take your progress from PicoGX to M4 Navigator and back again without converting the files.

[Browser controls](#browsing-the-sd-card) · [Favourites](#favourites-and-recently-played) · [Cartridge saves](#cartridge-saves) · [Wi-Fi downloads](#wi-fi-downloads) · [File management](#managing-files) · [Disc copier](#writing-a-dsk-to-disc)

![Navigator showing the Save Counter cartridge and its save icon](screenshots/browser.png)

## Getting started

1. Install [M4-Navigator-v1.0.ROM](M4-Navigator-v1.0.ROM) in a free expansion ROM slot using the M4 ROM manager. If you're upgrading from M4FE, you can reuse its slot. Leave the M4 board ROM enabled.
2. Reset the computer and enter BASIC. Look for `M4 Navigator v1.0 - |NAV to launch` in the startup messages.
3. Type `|NAV` and press **Enter**.
4. Use **↑** and **↓** to select a folder or game. Press **Enter** to open it and **Del** to go back.

On a Plus, one tested setup uses Navigator in slot 5, M4 ROM 2.0.8 in slot 6 and ParaDOS in slot 7. ParaDOS is optional. If the Plus startup menu appears, press **F1** for BASIC.

**Upgrading from M4FE Enhanced?** Keep your existing `M4FE.LST`, `M4FE.POS`, `M4FE.CFG` and game saves. Change any BASIC shortcuts from `|M4FE` to `|NAV`.

## Browsing the SD card

Navigator sorts names alphabetically and displays 12 entries per page. Long names appear in the list with the extension in a separate column. If a name is shortened to fit, press **I** to inspect it.

| Key | Joystick 0 | Action in the browser |
| --- | --- | --- |
| **↑ / ↓** | Up / Down | Move the highlight |
| **← / →** | Left / Right | Previous or next page |
| **Enter** or **X** | Fire 1 | Open the selection |
| **Del** or **Z** | Fire 2 | Return to the parent folder |
| **S** | | Find a file or folder |
| **F** | | Add or remove a favourite |
| **L** | | Open Favourites and Recently Played |
| **I** | | Show file information and free space |
| **V** | | Open the 80-column text viewer |
| **M** | | Create a folder, rename an entry or delete a file |
| **D** | | Open the DSK to Disc copier |
| **R** | | Open Wi-Fi Downloads |
| **C** | | Show credits |
| **Q** | | Remember the selection and return to BASIC |

**Find** matches the start of a long filename or its short 8.3 alias, ignoring case. Type up to 16 characters and press **Enter**. For example, `mid` finds `Midnight-Run-GX.cpr`. Press **Del** to erase a character or submit an empty search to cancel.

**Information** shows the long name, 8.3 alias, type, size in bytes and free space on the card. For cartridges it also shows the save status. You can check free space even in an empty folder.

**View** lets you read instructions and other text files without leaving Navigator. Press **Enter** or **Fire 1** for the next page and **Del** or **Fire 2** to return. At the end of the file, any key takes you back.

## Opening games

| File | What happens when you press Enter |
| --- | --- |
| `.BAS`, runnable `.BIN` | Navigator passes the program to BASIC's `RUN` command. Both plain-text and tokenised BASIC programs run. Press **V** to read a plain-text loader without running it. |
| `.DSK` | The M4 mounts the image so you can browse its contents. Select the program inside to run it. |
| `.SNA` | The M4 restores the snapshot. Some classic CPC snapshots show graphical glitches on a Plus. |
| `.CPR` | On a compatible Plus setup, the M4 uploads and boots the cartridge using `CTRUP` and `CTR`. |

The game still needs to suit your machine, available RAM and M4 configuration. If cartridge commands are missing on a Plus, check the M4 ROM slot. The tested slot 6 setup supports cartridge launching.

## Favourites and Recently Played

Highlight a CPR, DSK, SNA, BAS or BIN file and press **F**. For a game on a disc image, favourite the DSK itself. Press **L** to see Favourites, then **L** again or **Tab** to switch lists.

- Use **↑ / ↓** to select an entry and see its full path. **Enter** opens it.
- **F** removes the entry from the displayed list and leaves the file on the card. **Del** returns to the browser.
- Each list holds eight entries. When Favourites is full, remove an entry to make room. Recently Played moves the latest launch to the top and drops the oldest when necessary. A failed launch can still appear.

Navigator also remembers the highlighted name when you quit with **Q** or launch an eligible game. The M4 supplies the current folder. Navigator highlights the saved name if it is present there. Moving the highlight alone does not write to the card.

## Cartridge saves

**M4 Navigator uses PicoGX-compatible 16 KiB `.SAV` files.** For games that support both systems, you can load an existing PicoGX save on M4, play and save again, then continue on PicoGX with the updated file. The game must include M4 save support to use this feature through Navigator.

![File information for Save Counter showing a matching 16 KiB save](screenshots/info.png)

### Transferring saves between PicoGX and M4

Both systems use a single `/saves/` folder at the **root of the SD card**, wherever you keep the cartridge. The save takes the cartridge's filename with `.SAV` in place of `.cpr`. For example, `/Games/Hexagon-GX.cpr` uses `/saves/Hexagon-GX.SAV`.

1. Finish saving and switch off the machine before removing the card. Back up any existing save on the destination card.
2. Copy the game's `.SAV` file to the other card. Create the destination folder if needed.
   - **PicoGX to M4** — copy from the PicoGX card into `/saves/` on the M4 card.
   - **M4 to PicoGX** — copy the updated file from the M4 card into `/saves/` on the PicoGX card.
3. Launch the same game on the destination system and check your progress. Keep your backup until you've confirmed the save loads.

The cards do not sync automatically. Copy the latest save each time you switch systems. Replacing a file overwrites the progress in that copy.

### How Navigator finds a save

For a cartridge named `/Games/Hexagon-GX.cpr`, Navigator checks these locations in order.

1. `/saves/Hexagon-GX.SAV` — the shared location, following the PicoGX naming convention.
2. `/Games/Hexagon-GX.SAV` — an existing save alongside the cartridge remains usable in place.

**If both files exist, only the shared copy receives updates.** Navigator checks the selected save's size and game record before handing it to the game. A damaged or incompatible shared save stops the launch. Back up both copies before investigating a warning.

If neither file exists, Navigator creates `/saves/` if needed and a new 16 KiB save when you launch a compatible game. Browsing the card or launching an ordinary cartridge does not create a save.

If your only M4 save is beside the cartridge, use that file when transferring to PicoGX. Cartridges with identical filenames in different folders share the same central save. Give them distinct names if they need separate progress.

| Mark beside a CPR | Meaning |
| --- | --- |
| Floppy disc | A matching 16 KiB file exists. The icon alone cannot confirm the game's save support. |
| Blank | No matching save was found. |
| `!` | The matching save has the wrong size. |
| `?` | Navigator could not verify the name or size. |

The browser hides a matching local SAV beside its CPR. Unpaired saves remain visible. Keep cartridge filenames within 119 bytes including the extension so Navigator can verify the complete name.

## Wi-Fi Downloads

Press **R** to search CPC Rulez. If you add your own catalogues, Navigator offers a choice of sources first.

![Wi-Fi source menu with CPC Rulez and two example catalogues](screenshots/downloads.png)

*Screenshots captured in CPCSyntaxError with an example SD card. Games are shown for illustration.*

### Download a game from CPC Rulez

1. Connect the M4 to Wi-Fi and open the SD folder where you want the game saved.
2. Press **R**. If the source menu appears, choose **1** for CPC Rulez.
3. Type a search term such as `arkanoid` and press **Enter**. Searches accept up to 16 characters.
4. Select a result with the cursor keys. **Enter** or **Fire 1** opens its description. Press **D** in the list or description to download.
5. Wait for Navigator to return to the SD browser. The new file is highlighted. Press **Enter** to open it.

CPC Rulez results are filtered to gaming entries and exclude descriptions marked uncracked. Navigator estimates the format from the description. A **?** means the description is inconclusive. The downloader checks the actual image before saving it.

At the CPC Rulez search prompt, **Tab** opens an existing `SEARCH.TXT` in the current folder. You can browse these saved results offline. Live searches do not create this file. Downloads still require a connection.

### Download limits and replacement

Navigator requests the first attachment and accepts standard or extended DSK images, RIFF CPR cartridges and flat 64 or 128 KiB SNA snapshots. The downloader cannot unpack archives, tapes or compressed snapshots. Local snapshot loading uses the M4's own loader.

The progress bar shows transfer, checking and saving. It stays on the first stage until the board responds. If a file already exists, **Y** confirms replacement and any other key cancels. Leave `M4GET.TMP` and `M4GET.BAK` available in the destination. After an interrupted replacement, check for a backup before retrying.

### Custom HTTP catalogues

You can add up to seven catalogues alongside CPC Rulez. Use M4 Catalogue Builder to prepare a collection for an HTTP server. Put one line per source in `/M4/M4FE.CFG`. Navigator also checks `/M4FE.CFG` if it cannot open the file in the M4 folder.

```text
Home library|192.0.2.10:8080/games/|2
CPC demos|192.0.2.10:8080/demos/|1
```

The fields are the display name, server address and number of generated index files. Replace the example addresses with your own. Omit `http://` and keep the final slash. Use a plain ASCII file of at most 768 bytes, names up to 18 characters, addresses up to 80 characters and 1–999 indexes per source.

Press **R** in the browser and choose **2–8**. Use **P / N** to fetch the previous or next index and **← / →** to page within it. **R** returns to the source menu and **Del** returns to the SD card.

Use trusted sources. The M4 transfers searches and downloads over plain HTTP. HTTPS, redirects to HTTPS and authenticated sites are unsupported. Image checks cannot verify who supplied a file.

## Managing files

Press **M** in the browser. Choose **N** to create a folder, **R** to rename the selected file or folder, or **D** to delete a file. **Esc** cancels. In the name editor, **Del** erases a character, **Tab** clears the name and **Enter** accepts it. Include the extension when renaming a file.

- **Deletion is permanent.** Check the displayed filename before pressing **Y**. Any other key cancels. Navigator cannot delete directories.
- The editor accepts 1–96 printable ASCII characters. Avoid wildcards, path separators, leading or trailing spaces and a final dot. The M4 system folder is protected.
- Navigator blocks renaming a cartridge with a detected save. Rename the CPR and its SAV together on a PC. Deleting a CPR leaves the save intact.
- After moving or renaming a game, remove stale list entries and add the new path to Favourites.

## Writing a DSK to disc

To play from an image, press **Enter** on the DSK. To write it to a drive, select the DSK and press **D**. The copier requires a working disc interface, disc ROM and drive. It supports single-sided standard and extended DSK images with complete tracks and supported sector layouts.

**Pressing S immediately starts overwriting the target disc.** Use a spare disc and check the selected drive first. A failed transfer can leave a partially written disc.

| Copier key | Action |
| --- | --- |
| **D** | Change destination drive |
| **F** | Toggle formatting before writing |
| **V** | Toggle verification by reading the sectors back |
| **S** | Start transfer |
| **E** | Exit to the browser |

## Files on the SD card

Navigator retains the M4FE filenames so existing cards keep their settings. If you're setting up a blank virtual SD card, create the `M4` folder for lists and selection history.

| Path | Purpose |
| --- | --- |
| `/M4/M4FE.LST` | Favourites and Recently Played for this card |
| `/M4/M4FE.POS` | Last selection. Remove this file with Navigator closed to reset the highlight. |
| `/M4/M4FE.CFG` | Optional download sources |
| `/saves/*.SAV` | Shared cartridge saves |

Lists and selection history accept absolute paths up to 123 bytes, including the leading slash. Longer paths can still be browsed.

## Adding saves to your game

The M4 Save SDK shows how to add M4 Navigator support to a PicoGX game. It includes a working counter cartridge, RASM source, the bank zero declaration and a checklist for testing existing saves on both systems.

## Building from source

With RASM on your path, run this command in the source directory.

```sh
rasm M4FE-Enhanced.asm -ob M4-Navigator-v1.0.ROM
```

Run `python check.py` with Python 3 to rebuild in a temporary directory and compare the result byte for byte with the supplied ROM. The expected size is 16,384 bytes.

The main assembly file retains its original project name. See the [development notes](DEVELOPMENT.md#build) for build checks and the source map.

## Credits

M4 Navigator is developed by **Flibblesan** and builds on **M4FE by Abalore**. Press **C** in the browser to view the credits on your CPC.

Abalore has given permission to publish the M4 Navigator ROM and source. See [Source and credits](PROVENANCE.md) for the history of the project and the scope of that permission.
