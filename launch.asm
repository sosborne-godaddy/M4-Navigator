; Dispatch the selected 20-byte row. Byte 17 distinguishes folders and
; mounted discs. Byte 19 identifies images handled by expansion commands.
KL_FAR_PCHL equ #001b
basicArgs equ ioPacket+2
openSelection:
    ld a,3
    call TXT_STR_SELECT
    call clearDialog
    call dir_entry_addr
    push hl
    pop ix
    ld a,(ix+17)
    or a
    jr nz,openFolder
    ld a,(ix+19)
    dec a
    jr z,launchSnapshot
    dec a
    jr z,launchCartridge

    ; Use the same CAS buffer and unpadded alias as View and DSK>Disc.
    call openAlias
    jp nc,launchFailed
    push af
    call CAS_IN_CLOSE
    pop af
    cp #16
    jr nz,runProgram
    ; CAS reports ASCII BASIC loaders as text too. Only override the
    ; default viewer for a BAS extension. V still opens the source.
    call dir_entry_addr
    ld de,9
    add hl,de
    ld de,libBas
    call comparePrefix
    jp nz,viewTextFile
runProgram:
    call libRecent
    call quitBrowser
    call launchAlias
    ; packAlias clears the tail. Surround the actual alias with quotes,
    ; never the padding between an eight-character stem and its dot.
    ld hl,basicArgs
    ld (hl),#22
    inc hl
    ld b,0
    add hl,bc
    ld (hl),#22
    inc hl
    ld (hl),0

    ; KL PROBE ROM returns the version in H. Preserve the release's
    ; fallback for versions beyond 1. RUN takes a quoted name in HL.
    ld c,0
    call KL_PROBE_ROM
    ld a,h
    ld hl,#e9bd
    or a
    jr z,runBasic
    ld hl,#ea7d
    dec a
    jr z,runBasic
    ld hl,#ea78
runBasic:
    ld (basicTarget),hl
    ld hl,basicArgs
    jp ram_farcall_stub

openFolder:
    cp 2
    call z,libRecent
    call enterFolder
    jp reloadDirectory

launchSnapshot:
    ld hl,ram_nm_sna
    call bindFileCommand
    jr nc,snapshotMissing
    call invokeFileCommand
    jp browserLoop

launchCartridge:
    ld hl,ram_nm_ctrup
    call bindFileCommand
    jr nc,cart_cmds_missing
    ld hl,ram_nm_ctr
    ld de,var_far_ctr
    call bindCommand
    jr nc,cart_cmds_missing
    jp prepareHandoff

; prepareHandoff closes its probe handle before returning here for a
; cartridge without a save declaration. CTR takes no parameters.
plainCart:
    call invokeFileCommand
    ld hl,(var_far_ctr)
    ld a,(var_far_ctr+2)
    ld c,a
    xor a
    call KL_FAR_PCHL
    jp browserLoop

bindFileCommand:
    ld de,var_far_file
    jp bindCommand

; SNA and CTRUP both take one alias. List updates use ioPacket, so build
; the argument only after those updates and consume it immediately.
launchAlias:
    call dir_entry_addr
    ld de,ioPacket
    jp packAlias
invokeFileCommand:
    call libRecent
    call launchAlias
    ld a,c
    ld (fileString),a
    ld ix,fileArgs
    ld hl,(var_far_file)
    ld a,(var_far_file+2)
    ld c,a
    ld a,1
    jp KL_FAR_PCHL

launchFailed:
    ld hl,runErrorText
    jp show_message_wait
snapshotMissing:
    ld hl,noSnapshotText
    jp show_message_wait
cart_cmds_missing:
    ld hl,txt_no_cart
    jp show_message_wait
runErrorText: db "Cannot open the selected file",0
noSnapshotText: db "|SNA not available",0
txt_no_cart: db "|CTRUP / |CTR not available",0
