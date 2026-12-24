# M4 Navigator changelog

## v1.3.0

M4SAVE v2 supports records anywhere in a 16 KiB save file. Existing M4SAVE v1 games and saves need no changes. Games must implement M4 support to save through either launcher.

On a physical Amstrad Plus, the v2 test builds exchanged two full 16 KiB patterns across power cycles. A dual-save game loaded an M4 save on PicoGX, saved a settings change there and restored it on M4 without conversion. The stable ROMs also passed the v1 counter and v2 full-file tests in CPCSyntaxError.

## v1.2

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
