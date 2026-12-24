; Static HTTP providers. During catalogue browsing the directory scan has
; finished, so its pending-save workspace is available until rzLeave.
pvConfig equ #4500
pvLimit equ 768
pvMax equ 8
pvTable equ #4880          ; name, address, index count or download pointer
pvCount equ pvTable+6*pvMax
pvSource equ pvCount+1     ; address of selected tuple
pvIndex equ pvSource+2
pvEnd equ pvIndex+2
pvCaption equ pvEnd+2
pvDigitText equ pvCaption+33
    assert dlCheck+43 <= pvConfig
    assert pvConfig+pvLimit+2 <= pvTable
    assert pvDigitText+2 <= pendingLimit
    assert 3+80+6+6+11 <= 132

; Only user-selected sources can initiate a request.
pvOpen:
    ld hl,pvBoardPacket
    call openPacket
    jr nc,pvOpened
    ld hl,pvPacket
    call openPacket
    ld hl,pvMissing
    jp c,show_message_wait
pvOpened:
    call smallFileSize
    jr nz,pvFileError
    ld de,pvLimit+1
    or a
    sbc hl,de
    jr nc,pvFileError
    add hl,de
    ld de,pvConfig
pvRead:
    ld a,h
    or l
    jr z,pvLoaded
    ld bc,120
    or a
    sbc hl,bc
    jr nc,pvChunk
    add hl,bc
    ld c,l
    ld hl,0
pvChunk:
    push hl
    push de
    push bc
    ld a,c
    call handRead
    pop bc
    pop de
    pop hl
    jr nz,pvFileError
    push hl
    ld hl,candidate+4
    ldir
    pop hl
    jr pvRead
pvFileError:
    call handClose
    jp pvInvalid
pvLoaded:
    ld (pvEnd),de
    xor a
    ld (de),a
    ld (pvCount),a
    call handClose
    jp nz,pvInvalid
    ld hl,pvConfig
    ld de,pvTable
; Parse in place. Reject invalid records as a unit, never use a partial URL.
pvLine:
    ld a,(hl)
    cp 13
    jr z,pvSkip
    cp 10
    jr nz,pvFirst
pvSkip:
    inc hl
    jr pvLine
pvFirst:
    or a
    jp z,pvDone
    ld a,(pvCount)
    cp pvMax
    jp nc,pvInvalid
    inc a
    ld (pvCount),a
    call pvPointer
    ld b,19
pvName:
    ld a,(hl)
    cp "|"
    jr z,pvBase
    cp 32
    jp c,pvInvalid
    cp 127
    jp nc,pvInvalid
    inc hl
    djnz pvName
    jp pvInvalid
pvBase:
    ld a,b
    cp 19
    jp z,pvInvalid
    ld (hl),0
    inc hl
    call pvPointer
    ld c,0
pvAddress:
    ld b,81            ; 80 address bytes plus the delimiter
pvURL:
    ld a,(hl)
    or a
    jr z,pvBaseEnd
    cp 13
    jr z,pvBaseEnd
    cp 10
    jr z,pvBaseEnd
    cp "|"
    jr z,pvBaseEnd
    cp "/"
    jr nz,pvChar
    ld a,b
    cp 81
    jp z,pvInvalid
    dec hl
    ld a,(hl)
    inc hl
    cp "/"
    jp z,pvInvalid
    cp ":"
    jp z,pvInvalid
    set 0,c
    jr pvCharOK
pvChar:
    cp "?"
    jr z,pvParam
    cp #3d
    jr z,pvAfterQuery
    cp "&"
    jr z,pvAfterQuery
    cp ":"
    jr z,pvCharOK
    cp "-"
    jr z,pvCharOK
    cp "_"
    jr z,pvCharOK
    cp "."
    jr z,pvCharOK
    cp "0"
    jp c,pvInvalid
    cp "9"+1
    jr c,pvCharOK
    call upperAscii
    cp "A"
    jp c,pvInvalid
    cp "Z"+1
    jp nc,pvInvalid
    jr pvCharOK
pvParam:
    bit 0,c
    jp z,pvInvalid
    set 1,c
pvAfterQuery:
    bit 1,c
    jp z,pvInvalid
pvCharOK:
    inc hl
    djnz pvURL
    jp pvInvalid
pvBaseEnd:
    ; C holds slash, query and final-field flags. A is the delimiter.
    bit 0,c
    jp z,pvInvalid
    ld b,a
    ld (hl),0
    dec hl
    ld a,(hl)
    inc hl
    bit 7,c
    jr nz,pvLast
    ld a,b
    cp "|"
    jp nz,pvInvalid
    dec hl
    ld a,(hl)
    inc hl
    inc hl
    bit 1,c
    jr z,pvStatic
    ; Store the download prefix pointer instead of an index count.
    cp #3d
    jp nz,pvInvalid
    call pvPointer
    ld c,#80
    jp pvAddress
pvLast:
    cp "/"
    jr z,pvLastOK
    bit 1,c
    jp z,pvInvalid
pvLastOK:
    ld a,b
    cp "|"
    jp z,pvInvalid
    or a
    jp z,pvDone
    inc hl
    jp pvLine
pvStatic:
    cp "/"
    jp nz,pvInvalid
    ; Decimal index count, 1..999.
    push de
    ex de,hl
    ld hl,0
    ld b,4
pvDigit:
    ld a,(de)
    or a
    jr z,pvNumber
    cp 13
    jr z,pvNumber
    cp 10
    jr z,pvNumber
    sub "0"
    cp 10
    jr nc,pvBadDigit
    push bc
    add hl,hl
    ld b,h
    ld c,l
    add hl,hl
    add hl,hl
    add hl,bc
    ld c,a
    ld b,0
    add hl,bc
    pop bc
    inc de
    djnz pvDigit
pvBadDigit:
    pop de
    jp pvInvalid
pvNumber:
    ld a,h
    or l
    jr z,pvBadDigit
    ex (sp),hl
    ex de,hl
    pop bc
    ld a,c
    ld (de),a
    inc de
    ld a,b
    ld (de),a
    inc de
    jp pvLine
pvPointer:
    ld a,l
    ld (de),a
    inc de
    ld a,h
    ld (de),a
    inc de
    ret
pvDone:
    ld de,(pvEnd)
    or a
    sbc hl,de
    jr nz,pvInvalid
    ld a,(pvCount)
    or a
    ld hl,pvMissing
    jp z,show_message_wait
    jr pvMenu
pvInvalid:
    ld hl,pvError
    jp show_message_wait
pvMenu:
    call clearPanel
    ld hl,pvKeys
    call hintBar
    ld a,(pvCount)
    ld b,a
    ld c,"1"
    ld hl,pvTable
    ld de,#0096
pvMenuLine:
    ; Four rows per column. Preserve 18-char names.
    ld a,c
    cp "5"
    jr nz,pvMenuDigit
    ld de,#2896
pvMenuDigit:
    push bc
    push hl
    push de
    ld a,c
    ld (pvDigitText),a
    xor a
    ld (pvDigitText+1),a
    ld hl,pvDigitText
    call paint_onGold
    pop de
    pop hl
    push hl
    push de
    call pvWord
    ld a,d
    add a,4
    ld d,a
    call paint_whiteText
    pop de
    ld a,e
    add a,8
    ld e,a
    pop hl
    ld bc,6
    add hl,bc
    pop bc
    inc c
    djnz pvMenuLine
pvKey:
    call KM_WAIT_CHAR
    cp 27
    jp z,rzCancel
    cp #fc
    jp z,rzCancel
    cp #7f
    jp z,rzCancel
    sub "1"
    ld b,a
    ld a,(pvCount)
    cp b
    jr c,pvKey
    jr z,pvKey
    ld l,b
    ld h,0
    add hl,hl
    ld d,h
    ld e,l
    add hl,hl
    add hl,de
    ld de,pvTable
    add hl,de
    ld (pvSource),hl
    call pvTotal
    ld a,h
    cp #40              ; A count is <=999. Config pointers start at #4500.
    jp nc,rzPrompt
    ld hl,1
    jr pvFetch
pvWord:
    ld a,(hl)
    inc hl
    ld h,(hl)
    ld l,a
    ret
pvRoot:
    ld hl,(pvSource)
    inc hl
    inc hl
    call pvWord
    jp copyString
pvTotal:
    ld hl,(pvSource)
    ld de,4
    add hl,de
    jr pvWord

pvResultKey:
    ld hl,rzOnline
    bit 1,(hl)
    jp z,rzKey
    cp "R"
    jp z,pvMenu
    cp "N"
    jr z,pvNext
    cp "P"
    jp nz,rzKey
    ld hl,(pvIndex)
    dec hl
    ld a,h
    or l
    jp z,browserLoop
    jr pvFetch
pvNext:
    call pvTotal
    ld de,(pvIndex)
    or a
    sbc hl,de
    jp z,browserLoop
    ex de,hl
    inc hl
pvFetch:
    ld (pvIndex),hl
    call clearPanel
    ld hl,pvLoading
    ld de,#029b
    call paint_cyanText
    ld hl,(pvSource)
    call pvWord
    ld de,pvCaption
    call copyString
    ld hl,pvSpace
    call copyString
    ld hl,(pvIndex)
    call hl_to_decimal
    ld a,"/"
    ld (de),a
    inc de
    push de
    call pvTotal
    pop de
    call hl_to_decimal
    xor a
    ld (de),a
    ld hl,pvCaption
    call startHttpQuery
    call pvRoot
    ld hl,pvFile
    call copyString
    ld hl,(pvIndex)
    dec hl
    ld a,h
    or l
    jr z,pvSuffix
    inc hl
    call hl_to_decimal
pvSuffix:
    ld hl,pvExt
    call copyString
    ld a,3
    ld (rzOnline),a
    xor a
    jp rzSend

pvDownload:
    ld a,(rzOnline)
    cp 3
    jr z,pvStaticFile
    push de
    call pvTotal
    pop de
    jp copyString
pvStaticFile:
    call pvRoot
    ld hl,pvFiles
    jp copyString

pvPacket: db 13,1,#43,#81,"/M4FE.CFG",0
pvBoardPacket: db 16,1,#43,#81,"/M4/M4FE.CFG",0
pvError: db "Invalid /M4/M4FE.CFG",0
pvMissing: db "Add sources in /M4/M4FE.CFG",0
pvKeys: db 2,188,12,"Number",0,"Choose source",0,54,188,6,"Del",0,"Back",0,0
pvLoading: db "Loading catalogue ...",0
pvSpace: db "  ",0
pvFile: db "index",0
pvExt: db ".m4",0
pvFiles: db "files/",0
pvInfo: db "Catalogue /",0
pvControls:
    db 43,170,2,"R",0,"Sources",0
    db 29,190,6,"P/N",0,"Prev/Next index",0,0
