; Shared v2 reader. Entry with first 128 bytes already read and validated.
; A blank prefix is safe only if the entire file is uniformly 00 or FF.
fullRead:
    ld de,#4000
    ld b,128
blockReady:
    push bc
    push de
    call prefixPtr
    ld a,(hl)
    pop de
    or a
    jr z,blankPrefix
    cp #ff
    jr nz,copyChunk
blankPrefix:
    call chunkPtr
    ld b,128
verifyBlank:
    cp (hl)
    jr nz,streamFail
    inc hl
    djnz verifyBlank
copyChunk:
    call chunkPtr
ifdef NAVBUILD
    ; Defer blocks which cover Navigator globals, transport and glyphs.
    ld a,d
    cp #50
    jr nc,highChunk
    sub #10
    jr stageChunk
highChunk:
    cp #6e
    jr c,directChunk
    sub #5e
stageChunk:
    push de
    ld d,a
    ld bc,128
    ldir
    pop hl
    ld bc,128
    add hl,bc
    ex de,hl
    jr nextChunk
directChunk:
endif
    ld bc,128
    ldir
nextChunk:
    pop bc
    djnz readMore
    or a
    ret
readMore:
    push bc
    push de
    ld a,128
ifdef NAVBUILD
    call handRead
else
    call read
endif
    pop de
    pop bc
    jr z,blockReady
    scf
    ret
streamFail:
    pop bc
    scf
    ret

; The four-byte ID is part of the save, no private file wrapper.
publishFull:
    ld de,#8006
ifdef NAVBUILD
    ld hl,v1Info+1
else
    ld hl,gameID
    call address
endif
    ld bc,4
    ldir
    ld hl,#4000
    ld (#800a),hl
ifdef NAVBUILD
    ld a,(activeFd)
else
    ld a,(iy+fd)
endif
    ld (#8004),a
    cpl
    ld (#8005),a
    ld hl,#3253
    ld (#8002),hl
    ld hl,#344d
    ld (#8000),hl
    ret
ifdef NAVBUILD
prefixPtr:
    ld hl,scoreRecord
    ret
chunkPtr:
    ld hl,candidate+4
    ret
fullNav:
    call fullRead
    jr c,navReadError
    ld hl,(var_rom_m4fe)
    push hl
    ld hl,#3000
    ld de,#4000
    ld bc,#1000
    ldir
    ld hl,#1000
    ld de,#6e00
    ld bc,#1200
    ldir
    call publishFull
    ; CTRBOOT directly from resident ROM. RAM sender is now overwritten.
    ld bc,#fe00
    ld a,2
    out (c),a
    ld a,#2e
    out (c),a
    ld a,#43
    out (c),a
    ld b,#fc
    out (c),c
    ld bc,0
fullWait:
    dec bc
    ld a,b
    or c
    jr nz,fullWait
    ld (#8000),a
    pop hl
    ld (var_rom_m4fe),hl
    ld hl,ramImage
    ld de,ram_farcall_stub
    ld bc,ram_ext_end-ram_farcall_stub
    ldir
navReadError:
    call handClose
    call quitBrowser
    ld hl,fullError
    jp print_string
fullError: db "M4: 16K save transfer or boot failed",13,10,0
else
prefixPtr:
    jp recordPtr
chunkPtr:
    jp dataPtr
fullRun:
    call fullRead
    jp c,badSave
    call publishFull
    call bootCommandV2
    xor a
    ld (#8000),a
    call close
    ld hl,msgBoot
    jp showText
fullSpace:
    ; All staging bytes must be unused BASIC RAM, even on a failed CTR.
    push iy
    pop hl
    ld a,h
    cp #81
    jr c,noFullSpace
    ld hl,(#ae6c)
    ld a,h
    cp #3f
    jr nc,noFullSpace
    push ix
    push iy
    call #bc0b
    pop iy
    pop ix
    cp #c0
    jr nz,noFullSpace
    or a
    ret
noFullSpace:
    scf
    ret
endif
