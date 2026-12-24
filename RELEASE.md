# M4 Navigator v1.2

Replace the previous Navigator ROM in its existing slot, reset and type `|NAV` from a fresh BASIC prompt. Your settings, favourites and saves carry over.

## Changelog

### File management

- Press **Space** to mark up to 32 files across pages in one folder. Use **M** to copy or move them, then **M** and **P** to paste in the destination.
- If a transfer stops, Navigator keeps the unfinished files on the clipboard so you can retry during the same session.
- Press **F** to add marked games to Favourites together. Existing favourites stay in place. The list holds eight games.

### Cartridge saves

- Fixed missing floppy icons and skipped rename prompts on real M4 boards. Navigator now checks the exact filename in `/saves`.
- Renaming a cartridge offers to rename its matching save. If no save is found, Navigator asks before renaming the cartridge alone.
- A save beside the cartridge travels with it when copied or moved. A shared save stays in `/saves` and remains available to cartridges with the same filename.

Back up important saves before renaming. Other copies using the old cartridge name will lose their link to a renamed shared save.

### ROM and build

The expanded file manager still fits in one 16 KiB ROM. Building from source now uses Python 3 and RASM with ZX0 support.

## Downloads

- **M4-Navigator-v1.2.ROM** is ready to install.
- **M4-Navigator-v1.2.zip** includes the ROM, instructions, changelog and source.
- **SHA256SUMS.txt** verifies both downloads.
