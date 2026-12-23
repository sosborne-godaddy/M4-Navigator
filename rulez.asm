; Live and offline CPC Rulez *02* catalogue. Reuse the directory sort pool while
; the file browser is suspended. Never treat result rows as launch records.
rzActive equ #2c13
rzOldPage equ #2c14
rzOldRow equ #2c16
rzCount equ #2c18
rzBuffer equ #4100       ; temporary field text, after folder history
rzStride equ 234
rzMax equ 32
    assert sortPool+rzStride*rzMax <= ram_farcall_stub
    assert rzBuffer+165 < #4900

    include "rulez-http.asm"
    include "rulez-format.asm"
    include "rulez-download.asm"
    include "providers.asm"

rzOpen:
    call clearPanel
    xor a
    ld (rzOnline),a
    ld hl,rzPacket
    call openPacket
    ld hl,rzMissing
    jp c,rzMessage
    call smallFileSize
    jp nz,rzBad
rzParse:
    ld de,4
    or a
    sbc hl,de
    jp c,rzBad
    ld de,rzStride
    ld b,0
rzSize:
    ld a,h
    or l
    jr z,rzHeader
    or a
    sbc hl,de
    jp c,rzBad
    inc b
    ld a,b
    cp rzMax+2
    jp nc,rzBad
    jr rzSize
rzHeader:
    ld a,b
    or a
    jp z,rzBad
    dec a
    ld (rzCount),a
    ld de,rzBuffer
    ld a,4
    call rzChunk
    jp nz,rzBad
    ld hl,rzMagic
    ld de,rzBuffer
    ld b,4
    call equalBlock
    jp nz,rzBad
    ; First record is a blank spacer. Each subsequent pair of 117-byte
    ; reads is one complete record and fits the existing M4 reply buffer.
    xor a
    ld (sortValid),a
    ld de,sortPool
    call rzReadRow
    jp nz,rzBad
    ld hl,sortPool
    ld b,rzStride
rzSpacer:
    ld a,(hl)
    cp " "
    jr nz,rzBad
    inc hl
    djnz rzSpacer
    ld a,(rzCount)
    or a
    jr z,rzEmpty
    ld b,a
    xor a
    ld (rzCount),a
    ld de,sortPool
rzLoad:
    push bc
    push de
    call rzReadRow
    pop hl
    pop bc
    jr nz,rzBad
    ; Empty slots and the server's no-match notice have a blank ID.
    ; Reuse that destination so selectable rows stay contiguous.
    ld a,(hl)
    cp " "
    jr nz,rzHasId
rzDiscard:
    ex de,hl
    jr rzNextRecord
rzHasId:
    cp "0"
    jr c,rzBad
    cp "9"+1
    jr c,rzKeep
    call upperAscii
    cp "A"
    jr c,rzBad
    cp "Z"+1
    jr nc,rzBad
rzKeep:
    push bc
    push de
    push hl
    call rzClassify
    pop hl
    pop de
    pop bc
    jr c,rzDiscard
    ld hl,rzCount
    inc (hl)
rzNextRecord:
    djnz rzLoad
    ld a,(rzCount)
    or a
    jr z,rzEmpty
    call rzClose
    jr nz,rzError
    ld a,(rzActive)
    or a
    jr nz,rzResetResult
    ld hl,(firstEntry)
    ld (rzOldPage),hl
    ld hl,(selectedRow)
    ld (rzOldRow),hl
rzResetResult:
    ld hl,0
    ld (firstEntry),hl
    ld (selectedRow),hl
    ld a,(rzCount)
    ld l,a
    ld (entryCount),hl
    ld a,1
    ld (rzActive),a
    jr rzListing
rzBad:
    call rzClose
rzError:
    ld hl,rzInvalid
    jr rzMessage
rzEmpty:
    call rzClose
    ld hl,rzNone
rzMessage:
    call messagePanel
    ld a,(rzActive)
    or a
    jp nz,rzLeave
    jp drawDirectory       ; rebuild any sort keys used for the response
rzClose:
    ld a,(rzOnline)
    or a
    jp z,handClose
    xor a
    ret

rzReadRow:
    call rzHalf
    ret nz
rzHalf:
    ld a,117
rzChunk:
    push de
    ld hl,rzOnline
    bit 0,(hl)
    jp nz,rzCopy
    ld (rzChunkSize),a
    call handRead
    pop de
    ret nz
    ld hl,candidate+4
rzTransfer:
    ld a,(rzChunkSize)
    ld c,a
    ld b,0
    ldir
    xor a
    ret

rzListing:
    call rzDrawList
    jp browserLoop
rzDrawList:
    call initBrowser
    ld a,(rzOnline)
    or a
    ld hl,rzHeading
    jr z,rzShowHeading
    cp 3
    ld hl,pvCaption
    jr z,rzShowHeading
    ld hl,rzLiveHeading
    ld de,#0215
    call paint_cyanText
    ld hl,rzTerm
    ld de,#1a15
    call paint_goldText
    jr rzDrawHeading
rzShowHeading:
    ld de,#0215
    call paint_cyanText
rzDrawHeading:
    ld hl,rzFormatLabel
    ld de,#4215
    call paint_cyanText
    call pageBanner
    jp listPage
rzPage:
    call pageBanner
    call listPage
    jp browserLoop

rzKey:
    cp "D"
    jp z,dlStart
    cp "R"
    jp z,rzPrompt
    cp 13
    jp z,rzDetails
    cp "X"
    jp z,rzDetails
    cp #7f
    jr z,rzLeave
    cp "Z"
    jr z,rzLeave
    cp "Q"
    jp nz,browserLoop
rzLeave:
    xor a
    ld (rzActive),a
    ld hl,(rzOldPage)
    ld (firstEntry),hl
    ld hl,(rzOldRow)
    ld (selectedRow),hl
    jp repaintBrowser

; A is the page-relative row. Return a pointer to its six-byte ID field.
rzRecord:
    ld hl,firstEntry
    add a,(hl)
    ld hl,sortPool
    ret z
    ld b,a
    ld de,rzStride
rzOffset:
    add hl,de
    djnz rzOffset
    ret
browserName:
    ld hl,rzActive
    bit 0,(hl)
    jp z,pageName
    call rzRecord
    ld de,6
    add hl,de
    ld b,64
    call rzField
    ; Make names readable, keeping the original metadata untouched.
    ld de,rzBuffer
    ld c," "
rzSpaces:
    ld a,(hl)
    inc hl
    cp "_"
    jr nz,rzSpaceCheck
    ld a," "
rzSpaceCheck:
    cp " "
    jr nz,rzNextChar
    cp c
    jr z,rzSpaces
rzNextChar:
    ld (de),a
    inc de
    ld c,a
    or a
    jr nz,rzSpaces
    ld hl,rzBuffer
    ret

; Copy a bounded field to RAM, neutralise control bytes and trim padding.
rzField:
    ld de,rzBuffer
    push de
rzChar:
    ld a,(hl)
    inc hl
    cp 32
    jr c,rzReplace
    cp 127
    jr c,rzStore
rzReplace:
    ld a,"?"
rzStore:
    ld (de),a
    inc de
    cp " "
    jr z,rzSkip
    cp 96
    jr z,rzSkip
    pop af
    push de
rzSkip:
    djnz rzChar
    pop hl
    ld (hl),0
    ld hl,rzBuffer
    ret

rzLine:
    ld a,(paintIndex)
    call cachedName
    ld c,31
    call clipped
    jp titleReady
rzPaintFormat:
    push de
    ld a,(paintIndex)
    call rzGetFormat
    pop de
    ld d,72
    jp typeColour

rzDetails:
    ld de,#0010
    ld bc,#9650
    xor a
    call box
    ld hl,rzLiveHeading
    ld a,(rzOnline)
    cp 3
    jr nz,rzDetailHeader
    ld hl,pvInfo
rzDetailHeader:
    push hl
    ld hl,rzIdLabel
    ld de,#3c16
    call paint_cyanText
    pop hl
    ld de,#0216
    call paint_cyanText
    ld a,(selectedRow)
    call rzGetFormat
    ld de,#1a16
    call paint_goldText
    ld a,(selectedRow)
    call rzRecord
    push hl
    ld b,6
    call rzField
    ld de,#4216
    call paint_goldText
    call selectedName
    ld e,39
    ld bc,goldText
    call rzWrap
    ld de,#024b
    ld bc,#014c
    ld a,#0f
    call box
    pop hl
    ld de,70
    add hl,de
    ld b,164
    call rzField
    ; Separate description fields and skip empty sections between arrows.
    push hl
rzSections:
    ld a,(hl)
    or a
    jr z,rzNotes
    cp ">"
    jr nz,rzSectionNext
    ld (hl),10
rzSectionNext:
    inc hl
    jr rzSections
rzNotes:
    pop hl
    ld e,84
    ld bc,whiteText
    call rzWrap
    call clearFooter
    ld hl,rzInfoControls
    call nextControl
    call waitUpper
    cp "D"
    jp nz,rzListing
    call rzDrawList
    call moveHighlight
    jp dlStart

; Wrap at the last space in 38 columns, breaking long words if needed.
rzWrap:
    ld a,(hl)
    or a
    ret z
    cp 10
    jr z,rzBlank
    cp " "
    jr nz,rzStart
rzBlank:
    inc hl
    jr rzWrap
rzStart:
    push bc
    push de
    push hl
    ld b,38
rzMeasure:
    ld a,(hl)
    or a
    jr z,rzPrint
    cp 10
    jr z,rzPrint
    inc hl
    djnz rzMeasure
    ld a,(hl)
    cp 10
    jr z,rzPrint
    or a
    jr z,rzPrint
    push hl
    ld b,38
rzWord:
    ld a,(hl)
    cp " "
    jr z,rzBoundary
    dec hl
    djnz rzWord
    pop hl
    jr rzPrint
rzBoundary:
    pop de
rzPrint:
    ld a,(hl)
    ld (hl),0
    ex (sp),hl
    pop ix
    pop de
    pop bc
    push de
    push af
    ld d,2
    call textAt
    pop af
    pop de
    ld (ix+0),a
    push ix
    pop hl
    ld a,e
    add a,11
    ld e,a
    cp 158
    jr c,rzWrap
    ret

rzPacket: db 14,1,#43,#81,"SEARCH.TXT",0
rzMagic: db "*02*"
rzMissing: db "Cannot open SEARCH.TXT in this folder",0
rzInvalid: db "Invalid or incomplete catalogue",0
rzNone: db "No matching games after filtering",0
rzHeading: db "CPC Rulez / Saved results",0
rzFormatLabel: db "FORMAT",0
rzIdLabel: db "ID",0
resultControls:
    db 23,170,4,3,4,0,"Page",0
    db 2,180,22,"Enter/Fire1",0,"Details",0
    db 43,180,18,"Del/Fire2",0,"Back",0
    db 2,190,2,"D",0,"Download",0,0
rzControls:
    db 43,170,2,"R",0,"New search",0
    db 29,190,0,"Games / No uncracked",0,0
rzInfoControls:
    db 2,170,0,"Format estimated from catalogue text",0
    db 2,186,2,"D",0,"Download",0,26,186,18,"Other key",0,"Results",0,0
