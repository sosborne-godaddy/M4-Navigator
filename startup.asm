; Background ROM initialisation prints the banner without reserving BASIC RAM.
rom_init:
    push de
    push hl
    ld hl,msg_banner
    call print_string
    pop hl
    pop de
    scf
    ret

; KL FIND COMMAND pages expansion ROMs while reading the command name.
; Copy names and bank-switching code into RAM before the first lookup.
; Resolve both ends of the bank switch on every |NAV invocation.
rsx_nav:
    ; Refuse to unpack through a lowered stack. Leave room for firmware calls.
    ld hl,#10000-unpackEnd-512
    add hl,sp
    jr c,installNavigator
    ld hl,lowStackText
    call print_string
    jp printNewline
lowStackText: db "Not enough RAM for |NAV",0
installNavigator:
    ld hl,ramImage
    ld de,ram_farcall_stub
    ld bc,ram_ext_end-ram_farcall_stub
    ldir
    call clearContract
    ld hl,ram_nm_nav
    call KL_FIND_COMMAND
    jr nc,boardMissing
    ld a,c
    ld (var_rom_m4fe),a
    ld hl,ram_nm_sd
    call KL_FIND_COMMAND
    jr nc,boardMissing
    ld a,c
    ld (var_rom_sd),a
    ld hl,ram_nm_getpath
    ld de,var_far_getpath
    call bindCommand
    jr nc,boardMissing

    ; resetDirectory already invalidates the sorted cache and resets page,
    ; row and count. Scratch buffers are populated by their respective users.
    xor a
    ld (clipMode),a
    ld (depth),a
    ld (rzActive),a
    ld de,discOptionsBase
    ld b,3
    call fillBytes
    ld a,"/"
    ld (#4900),a          ; GETPATH supplies a terminated path without its root
    call cacheGlyphs
    call reset_firmware
    call loadBrowser
    jp restartBrowser

boardMissing:
    ld hl,missingBoardText
    call print_string
    jp printNewline

; HL points to a firmware command in RAM, DE to a three-byte far address.
; Carry must be checked by every caller before using the destination.
bindCommand:
    push de
    call KL_FIND_COMMAND
    pop de
    ret nc
    ld a,l
    ld (de),a
    inc de
    ld a,h
    ld (de),a
    inc de
    ld a,c
    ld (de),a
    ret
