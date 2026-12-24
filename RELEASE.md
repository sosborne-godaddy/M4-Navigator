# M4 Navigator v1.3.0

M4SAVE v2 supports records anywhere in a 16 KiB save file. Existing M4SAVE v1 games and saves need no changes. Games must implement M4 support to save through either launcher.

Back up saves and replace the existing launcher in its slot with M4-Navigator-v1.3.0.ROM. Keep the M4 ROM enabled. Reset to a fresh BASIC prompt. Use only one copy of each launcher.

On a physical Amstrad Plus, the v2 test builds exchanged two full 16 KiB patterns across power cycles. A dual-save game loaded an M4 save on PicoGX, saved a settings change there and restored it on M4 without conversion. The stable ROMs also passed the v1 counter and v2 full-file tests in CPCSyntaxError.

Related downloads include [M4RUN](https://github.com/sosborne-godaddy/M4RUN/releases/tag/v1.1.0) and [M4-Save-SDK](https://github.com/sosborne-godaddy/M4-Save-SDK/releases/tag/v2.0.0).
