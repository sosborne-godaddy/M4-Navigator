; One ROM label offset per retained result. The catalogue has no type field.
rzFormats equ #2f80
    assert rzTerm+17 <= rzFormats
    assert rzFormats+rzMax <= sortAlias
    assert rzBuffer+166 < #4900

rzGetFormat:
    ld hl,firstEntry
    add a,(hl)
    ld hl,rzFormats
    ld e,a
    ld d,0
    add hl,de
    ld e,(hl)
    ld hl,rzLabels
    add hl,de
    ret

; HL = record. Carry rejects the row. Only inspect the description.
; Collapse separators and represent digit runs by # for disk geometry.
rzClassify:
    ld de,70
    add hl,de
    ld de,rzBuffer
    ld b,164
    ld c," "
rzFold:
    ld a,(hl)
    inc hl
    cp "0"
    jr c,rzSeparator
    cp "9"+1
    jr nc,rzLetter
    ld a,"#"
    jr rzCollapse
rzLetter:
    call upperAscii
    cp "A"
    jr c,rzSeparator
    cp "Z"+1
    jr c,rzEmit
rzSeparator:
    ld a," "
rzCollapse:
    cp c
    jr z,rzFoldNext
rzEmit:
    ld (de),a
    inc de
    ld c,a
rzFoldNext:
    djnz rzFold
    ld a," "
    ld (de),a
    inc de
    xor a
    ld (de),a
    ld c,a
    ; Require the catalogue category at the start. equalBlock leaves
    ; HL on the first word after the category on success.
    ld hl,rzBuffer
    ld de,rzGaming
    ld b,rzGamingEnd-rzGaming
    call equalBlock
    scf
    ret nz
rzWordStart:
    ld a,(hl)
    or a
    jr z,rzRemember
    cp "U"
    jr nz,rzCheckFormat
    push hl
    ld de,rzUncracked
    ld b,rzUncrackedEnd-rzUncracked
    call equalBlock
    pop hl
    scf
    ret z
rzCheckFormat:
    ld de,rzPatterns
rzTryPattern:
    ld a,(de)
    or a
    jr z,rzAdvance
    ld b,a
    inc de
    push hl
rzCompare:
    ld a,(de)
    inc de
    or a
    jr z,rzFound
    cp (hl)
    inc hl
    jr z,rzCompare
    pop hl
    ; Skip to the next pattern.
rzSkipPattern:
    ld a,(de)
    inc de
    or a
    jr nz,rzSkipPattern
    jr rzTryPattern
rzFound:
    pop hl
    ld a,c
    or a
    jr z,rzAccept
    cp b
    jr z,rzAdvance
    ld c,#ff               ; conflicting clues, keep checking for uncracked
    jr rzAdvance
rzAccept:
    ld c,b
rzAdvance:
    ld a,(hl)
    inc hl
    cp " "
    jr nz,rzAdvance
    jr rzWordStart
rzRemember:
    ld a,c
    cp #ff
    jr nz,rzStoreFormat
    ld c,0
rzStoreFormat:
    ld a,(rzCount)
    ld hl,rzFormats
    ld e,a
    ld d,0
    add hl,de
    ld (hl),c
    or a                    ; keep row
    ret

rzGaming: db "GAMING RELATED STUFF "
rzGamingEnd:
rzUncracked: db "UNCRACKED "
rzUncrackedEnd:
rzLabels: db " ? ",0
rzDsk equ $-rzLabels
    db "DSK",0
rzCpr equ $-rzLabels
    db "CPR",0
rzSna equ $-rzLabels
    db "SNA",0
rzCdt equ $-rzLabels
    db "CDT",0
; Include the trailing separator to require a complete word.
rzPatterns:
    db rzDsk,"DSK ",0
    db rzDsk,"# CYLS ",0
    db rzDsk,"# TRACKS ",0
    db rzCpr,"CARTRIDGE FILE ",0
    db rzCpr,"CPR ",0
    db rzSna,"SNA ",0
    db rzSna,"SNAPSHOT FILE ",0
    db rzCdt,"CDT ",0
    db 0
