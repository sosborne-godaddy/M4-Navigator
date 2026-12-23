; Runtime code and descriptors must survive upper ROM changes.
ramImage:
    org #6E42,ramImage
ram_farcall_stub:
    rst #18
    dw basicTarget         ; fixed pointer, only the RUN address varies
    ret
basicTarget:
    dw 0
    db 0                   ; BASIC occupies ROM 0
; IX points to a word pointing to a counted BASIC string.
fileArgs:
    dw fileString
fileString:
    db 0
    dw ioPacket+3
ram_nm_getpath:
    defb "GETPAT","H"+#80
ram_nm_sna:
    defb "SN","A"+#80
ram_nm_sd:
    defb "S","D"+#80
ram_nm_nav:
    defb "NA","V"+#80
ram_nm_cpm:
    defb "CP","M"+#80
    include "transport.asm"

; AMSDOS sector calls take the drive and track in DE, sector in C and
; buffer in HL. Preserve the inputs while mapping the CPM command ROM.
selectDiscRom:
    push bc
    ld a,(var_rom_cpm)
    ld c,a
    call KL_ROM_SELECT
    pop bc
    ret
ramReadSector:
    push ix
    call selectDiscRom
    call #c03c
    jr discReturnRam
ramWriteSector:
    push ix
    call selectDiscRom
    call #c03f
    jr discReturnRam
ramFormatTrack:
    push ix
    call selectDiscRom
    call #c042
discReturnRam:
    pop ix                  ; track geometry pointer
    push af                 ; carry and BIOS error code survive the switch
ramRestore:
    call selectLauncherRom
    pop af
    ret
selectLauncherRom:
    ld a,(var_rom_m4fe)
    ld c,a
    jp KL_ROM_SELECT
selectSdRom:
    ld a,(var_rom_sd)
    ld c,a
    jp KL_ROM_SELECT
ram_nm_ctrup:
    defb "CTRU","P"+#80 ; |CTRUP name for KL FIND COMMAND (must live in RAM)
ram_nm_ctr:
    defb "CT","R"+#80   ; |CTR name
ram_ext_end:
    ; Each of up to 29 sector descriptors in a 256-byte track header
    ; contributes a four-byte C/H/R/N tuple. Allocate only in RAM.
maxTrackIds equ (256-24)/8
formatIds equ ram_ext_end
formatIdBytes equ maxTrackIds*4
    assert formatIds+formatIdBytes <= #7000
    org ramImage+(ram_ext_end-ram_farcall_stub)

; ----------------------------------------------------------------------
