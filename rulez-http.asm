; CPC Rulez public search. The M4 holds the HTTP body in its own 16 KiB
; buffer. Fetch only bounded pieces, using the same decoder as SEARCH.TXT.
rzEditing equ #2c19
rzOnline equ #2c1a
rzChunkSize equ #2c1b
rzTerm equ #2f50
    assert rzChunkSize < folderHasSaves
    assert folderHasSaves < cartOpen
    assert rzTerm+17 <= sortAlias

rzPrompt:
    call clearPanel
    xor a
    ld (findLength),a
    ld (findQuery),a
    inc a
    ld (rzEditing),a
    ld hl,rzLabel
    ld de,#029b
    call paint_cyanText
    ld hl,rzHost
    ld de,#02ab
    call paint_whiteText
    ld hl,rzKeys
    call hintBar
    jp paintQuery
rzCancel:
    call clearPanel
    jp browserLoop

rzFetch:
    ld hl,findQuery
rzTrim:
    ld a,(hl)
    or a
    jp z,browserLoop
    cp " "
    jr nz,rzStartTerm
    inc hl
    jr rzTrim
rzStartTerm:
    ld a,1
    ld (rzOnline),a
    ld de,rzTerm
    call copyString
rzTrimEnd:
    xor a
    ld (de),a
    dec de
    ld a,(de)
    cp " "
    jr z,rzTrimEnd
    ld hl,rzBusy
    ld de,#029b
    call paint_cyanText
    ld hl,rzTerm
    call startHttpQuery
    ld hl,rzUrl
    ld bc,rzUrlEnd-rzUrl
    ldir
    ld hl,rzTerm
rzEncode:
    ld a,(hl)
    inc hl
    or a
    jr z,rzSend
    cp " "
    jr nz,rzCheckSafe
    ld a,"+"
    jr rzPut
rzCheckSafe:
    cp "-"
    jr z,rzPut
    cp "_"
    jr z,rzPut
    cp "."
    jr z,rzPut
    cp "0"
    jr c,rzEscape
    cp "9"+1
    jr c,rzPut
    ld c,a
    call upperAscii
    cp "A"
    jr c,rzPunct
    cp "Z"+1
    ld a,c
    jr c,rzPut
rzPunct:
    ld a,c
rzEscape:
    ld c,a
    ld a,"%"
    ld (de),a
    inc de
    ld a,c
    rrca
    rrca
    rrca
    rrca
    call rzHex
    ld (de),a
    inc de
    ld a,c
    call rzHex
rzPut:
    ld (de),a
    inc de
    jr rzEncode
rzHex:
    and 15
    add a,"0"
    cp "9"+1
    ret c
    add a,7
    ret
rzSend:
    ld (de),a
    ld a,e
    sub ioPacket & 255
    ld (ioPacket),a
    call sortRequest
    ld hl,rzUnavailable
    ld a,(candidate)
    cp 4
    jp nz,rzMessage
    ld de,(candidate+3)
    ld a,d
    or e
    jp z,rzMessage
    ld hl,#2906
    ld (ioPacket),hl
    ld hl,0
    ld (ioPacket+3),hl
    ex de,hl
    jp rzParse

; rzChunk saved the destination. On hardware COPYBUF reports length 3
; regardless of chunk size. The validated HTTP body size bounds all reads.
rzCopy:
    ld (rzChunkSize),a
    ld (ioPacket+5),a
    xor a
    ld (ioPacket+6),a
    call sortRequest
    ld hl,(ioPacket+3)
    ld bc,(ioPacket+5)
    add hl,bc
    ld (ioPacket+3),hl
    pop de
    ld hl,candidate+3
    jp rzTransfer

; Paint the search term or catalogue caption, then request up to 16 KiB.
startHttpQuery:
    ld de,#02ab
    call paint_goldText
    ld hl,#4328
    ld (ioPacket+1),hl
    ld hl,#4000
    ld (ioPacket+3),hl
    ld de,ioPacket+5
    ret

rzUrl: db "m4.cpcrulez.fr/index.php?w=aa&s="
rzUrlEnd:
    assert ioPacket+5+rzUrlEnd-rzUrl+16*3+1 <= rzTerm
rzLabel: db "Query",0
rzHost: db "CPC Rulez   Enter a title or keyword",0
rzKeys:
    db 2,188,10,"Enter",0,"Search",0
    db 30,188,6,"Tab",0,"Saved",0
    db 54,188,6,"Esc",0,"Back",0,0
rzBusy: db "Searching m4.cpcrulez.fr ...",0
rzUnavailable: db "No response. Check M4 Wi-Fi or server",0
rzLiveHeading: db "CPC Rulez /",0
