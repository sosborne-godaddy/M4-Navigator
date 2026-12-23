; Local information only. No new directory walk or path changes.
showCredits:
    ld a,(rzActive)
    or a
    jp nz,browserLoop
    call initBrowser
    ld hl,creditHeader
    ld de,#4004
    call paint_onCyan
    ld hl,creditAuthor
    ld de,#0e2f
    call paint_goldText
    ld hl,creditBase
    ld de,#1050
    call paint_whiteText
    ld hl,creditLaunch
    ld de,#1a71
    call paint_cyanText
    jp returnToFiles
creditHeader: db "CREDITS",0
creditAuthor: db "M4 Navigator by Flibblesan",0
creditBase:   db "Based on M4FE by Abalore",0
creditLaunch: db "|NAV to launch",0

showInfo:
    ld a,(rzActive)
    or a
    jp nz,browserLoop
    call initBrowser
    ld hl,infoHeading
    ld de,#3804
    call paint_onCyan
    ld a,(visible)
    or a
    jr nz,infoEntry
    ld hl,emptyDirText
    ld de,#022d
    call paint_whiteText
    jp infoFree
infoEntry:
    call infoLeaf
    ld hl,infoName
    jr z,infoFull
    ld hl,infoClipped
infoFull:
    ld de,#0215
    call paint_cyanText
    call selectedName
    ld de,#0226
    ld c,4
    call fmLine
    call dir_entry_addr
    push hl
    pop ix
    ld a,(ix+17)
    cp 1
    jr nz,infoFile
    ld hl,infoFolder
    ld de,#0251
    call paint_whiteText
    jp infoFree
infoFile:
    ld de,ioPacket
    call packAlias
    ld hl,infoAlias
    ld de,#0251
    call paint_cyanText
    ld hl,ioPacket+3
    ld de,#1251
    call paint_whiteText
    call dir_entry_addr
    ld de,9
    add hl,de
    ld de,typeText
    ld bc,3
    ldir
    xor a
    ld (de),a
    ld hl,infoType
    ld de,#3651
    call paint_cyanText
    ld hl,typeText
    ld de,#4251
    call paint_whiteText
    ld hl,infoSize
    ld de,#0262
    call paint_cyanText
    call infoBytes
    ld de,#1262
    call paint_whiteText

    ; Slot +21 is the verified name match. +20 is the cached handle size check.
    ld a,(selectedRow)
    ld hl,pageOffset
    add a,(hl)
    call rankSlot
    call slotAlias
    ld de,19
    add hl,de
    ld a,(hl)
    cp 2
    jr nz,infoFree
    inc hl
    ld a,(hl)
    inc hl
    ld b,a
    ld a,(hl)
    or a
    ld a,b
    ld hl,infoMissing
    jr z,infoSave
    cp 8
    ld hl,infoFound
    jr z,infoSave
    cp "!"
    ld hl,infoCheck
    jr z,infoSave
    ld hl,infoUnverified
infoSave:
    ld de,#0273
    call paint_goldText
infoFree:
    ld hl,infoCard
    ld de,#029a
    call paint_cyanText
    ld hl,#0902               ; C_FREE replies with a line of text
    ld (ioPacket),hl
    ld a,#43
    ld (ioPacket+2),a
    call sortRequest
    call dlSaveReply
    ld hl,dlReply
    ld a,(hl)
    or a
    jr nz,infoShow
    ld hl,infoUnknown
infoShow:
    ld de,#02a7
    call paint_whiteText
returnToFiles:
    ld hl,returnHint
    call hintBar
    call KM_WAIT_CHAR
    jp repaintBrowser

; FSIZE on a read-only handle avoids stale FSTAT data. Reject clipped
; names before opening. The raw LS name is independent of screen glyphs.
infoLeaf:
    ld a,(selectedRow)
    call pageName
    push hl
    ld bc,119
    xor a
    cpir
    jr z,infoComplete
    inc hl                    ; byte 120 indicates a clipped LS key
    ld a,(hl)
    or a
infoComplete:
    pop hl
    ret
infoBytes:
    call infoLeaf
    jr nz,infoUnavailable
    ld de,dlCheck+4
    call copyString
    xor a
    ld (de),a
    ld a,e
    ld (dlCheck),a
    ld hl,#4301
    ld (dlCheck+1),hl
    ld hl,dlCheck
    ld a,#81
    call openWithMode
    jr c,infoUnavailable
    call handSize
    ld a,(candidate)
    cp 6
    jr nz,infoClose
    ld hl,(candidate+3)
    ld de,(candidate+5)
    call infoDecimal
    push hl
    call handClose
    pop hl
    ret z
    jr infoUnavailable
infoClose:
    call handClose
infoUnavailable:
    ld hl,infoUnknown
    ret

; Divide the unsigned DE:HL size by ten, emitting digits right to left.
infoDecimal:
    ld ix,dlCheck+10          ; reuse OPEN scratch after FSIZE
    ld (ix+0),0
infoDigit:
    xor a
    ld b,32
infoBit:
    add hl,hl
    rl e
    rl d
    rla
    cp 10
    jr c,infoNext
    sub 10
    inc l
infoNext:
    djnz infoBit
    add a,"0"
    dec ix
    ld (ix+0),a
    ld a,d
    or e
    or h
    or l
    jr nz,infoDigit
    push ix
    pop hl
    ret

infoHeading: db "INFORMATION",0
infoName: db "Name",0
infoClipped: db "Name (truncated)",0
infoFolder: db "Directory",0
infoAlias: db "8.3",0
infoType: db "Type",0
infoSize: db "Bytes",0
infoCard: db "SD card",0
infoMissing: db "No matching SAV",0
infoFound: db "Matching SAV (16K)",0
infoCheck: db "Matching SAV - wrong size",0
infoUnverified: db "Matching SAV - size unavailable",0
infoUnknown: db "Unavailable",0
    assert (dlCheck & 255) == 0
