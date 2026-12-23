; One absolute selection, separate from the fixed 2 KiB list format.
; The board owns the active directory. Never CD or open the saved path.
posOpen:   db 16,1,#43,#81,"/M4/M4FE.POS",0
posMagic:  db "MFP1/"

posQuit:
    ld a,(rzActive)
    or a
    jp nz,quitBrowser
    ld a,(visible)
    or a
    jp z,quitBrowser
    ld a,8
    ld (libPage),a
    call libBuild
    jp quitBrowser

; Only on initial entry. Keep the query outside pendingSaves during sorting.
posRestore:
    call posRead
    ret nz
    call getCurrentPath
    ld hl,libData+4
    ld de,#4900
    call comparePrefix
    ret nz
    dec hl
    ld a,(hl)
    inc hl
    cp "/"
    jr z,posLeaf
    ld a,(hl)
    cp "/"
    ret nz
    inc hl
posLeaf:
    ld a,(hl)
    or a
    ret z
    ld de,libPath
    call copyString
    xor a
    ld (de),a
    ld ix,libPath
    call sortedExact
    ret nz
    jp positionResult

; Reuse the list builder's zero-padded record. Skip unchanged writes.
; An ambiguous OPEN permits only exclusive creation. Never replace a
; malformed or unrelated file. Launch and quit tolerate all I/O failures.
posSave:
    ld a,"P"
    ld (libPath+2),a
    call posRead
    ld a,#86
    jr c,posWrite
    jr nz,posDone
    ld hl,libPath
    ld de,libData
    ld b,128
    call equalBlock
    jr z,posDone
    ld a,#83
posWrite:
    ld hl,posOpen
    call openWithMode
    jr c,posDone
    ld hl,libPath
    ld b,1
    call libWrite
posDone:
    ld a,"L"
    ld (libPath+2),a
    ret

; Return Z for a valid record, NZ+C for an open failure, NZ otherwise.
posRead:
    ld hl,posOpen
    call openPacket
    jr nc,posSize
    xor a
    inc a
    scf
    ret
posSize:
    call smallFileSize
    jr nz,posBad
    ld de,128
    sbc hl,de
    jr nz,posBad
    ld a,128
    call handRead
    jr nz,posBad
    ld hl,candidate+4
    ld de,libData
    ld bc,128
    ldir
    ld hl,libData
    ld de,posMagic
    ld b,5
    call equalBlock
    jr nz,posBad
    ld a,(libData+127)
    or a
    jp z,handClose
posBad:
    call handClose
    xor a
    inc a
    ret
