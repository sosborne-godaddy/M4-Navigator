; Mode 2 keeps 80 columns. Each band uses two rows around 21 text rows.
viewerPage equ #4e72
viewerBreak equ #4e74       ; 1 after CR, 2 after wrapping at column 80
viewTextFile:
    call dir_entry_addr
    ld de,17
    add hl,de
    ld a,(hl)
    or a
    jp nz,viewerWrongType
    call TXT_INITIALISE
    ld a,2
    call #bd1c
    ld a,2
    call SCR_SET_MODE
    xor a
    ld bc,#0101
    call SCR_SET_INK
    ld a,1
    ld bc,#1a1a
    call SCR_SET_INK
    ld bc,#0101
    call SCR_SET_BORDER
    call openAlias
    jp nc,viewerOpenFailed
    call selectedName
    ld c,55
    call clipped
    xor a
    ld (viewerBreak),a
    ld hl,1
    ld (viewerPage),hl
viewerDraw:
    ld de,0
    ld bc,#0d50
    ld a,#ff
    call box
    ld hl,viewerTitle
    ld de,#0203
    call viewerLabel
    ld hl,titleBuf
    ld de,#0a03
    call viewerLabel
    ld hl,viewerPageLabel
    ld de,#4403
    call viewerLabel
    ld hl,(viewerPage)
    ld de,numberText
    call hl_to_decimal
    xor a
    ld (de),a
    ld hl,numberText
    ld de,#4903
    call viewerLabel
    ld de,#c0a0              ; first column, row 2
    ld bc,0
viewerRead:
    call CAS_IN_CHAR
    jp nc,viewerEnd
    cp #0d
    jr z,viewerCR
    cp #0a
    jr z,viewerLF
    cp 32
    jr c,viewerRead
    cp 127
    jr nc,viewerRead
    push bc
    ld c,0
    call viewerPrint
    pop bc
    xor a
    ld (viewerBreak),a
    inc b
    ld a,b
    cp 80
    jr c,viewerRead
    ld a,2
    ld (viewerBreak),a
    jr viewerNewLine
viewerCR:
    ld a,(viewerBreak)
    cp 2
    ld a,1
    ld (viewerBreak),a
    jr z,viewerRead
    jr viewerNewLine
viewerLF:
    ld a,(viewerBreak)
    or a
    ld a,0
    ld (viewerBreak),a
    jr nz,viewerRead
viewerNewLine:
    ld a,80
    sub b
    ld l,a
    ld h,0
    add hl,de
    ex de,hl
    ld b,0
    inc c
    ld a,c
    cp 21
    jr c,viewerRead
    ld hl,viewerMore
    call viewerBar
viewerWait:
    call KM_WAIT_CHAR
    cp 13
    jr z,viewerContinue
    cp #58
    jr z,viewerContinue
    cp #7f
    jr z,viewerExit
    cp #5a
    jr z,viewerExit
    jr viewerWait
viewerContinue:
    ld hl,(viewerPage)
    inc hl
    ld (viewerPage),hl
    ld de,#0010
    ld bc,#b850
    xor a
    call box
    jp viewerDraw
viewerEnd:
    ld hl,viewerDone
    call viewerBar
    call KM_WAIT_CHAR
viewerExit:
    call CAS_IN_CLOSE
    jp repaintBrowser
viewerOpenFailed:
    call initBrowser
    ld hl,viewerBadFile
    call messagePanel
    jp drawDirectory
viewerWrongType:
    ld hl,viewerFileOnly
    jp show_message_wait
viewerBar:
    ld de,#00bb
    ld bc,#0d50
    ld a,#ff
    call box
    ; Each record holds left text, the right column, then right text.
    ld de,#02be
    call viewerLabel
    inc hl
    ld d,(hl)
    inc hl
    ld e,#be
viewerLabel:
    call screenAddress
    ld c,#ff
viewerNext:
    ld a,(hl)
    or a
    ret z
    inc hl
    push hl
    call viewerPrint
    pop hl
    jr viewerNext

; One byte per raster, using the same 8x8 font as the browser.
viewerPrint:
    call glyphAddress
    push de
    ld b,8
viewerRaster:
    ld a,(hl)
    xor c
    ld (de),a
    inc hl
    ld a,d
    add a,8
    ld d,a
    jr nc,viewerStep
    ld a,e
    add a,80
    ld e,a
    ld a,d
    adc a,#c0
    ld d,a
viewerStep:
    djnz viewerRaster
    pop de
    inc de
    ret
viewerTitle: db 7,7," VIEW",0
viewerPageLabel: db "PAGE",0
viewerMore: db "Enter / Fire 1   Next page",0,57,"Del / Fire 2   Back",0
viewerDone: db "End of file",0,55,"Any key   Back to files",0
viewerBadFile: db "Could not open the selected file",0
viewerFileOnly: db "Select a file to view",0
