; Library uses the pending-save area only after directory scanning has ended.
; Eight favourites followed by eight recent launches. Each record contains
; MFL1 and a zero-padded absolute path. Never truncate an existing file.
libData equ pendingSaves
libPath equ #4b50
libPage equ #4bd0
libRow equ libPage+1
libNew equ libRow+1
libCount equ libNew+1
libFirst equ libCount+1
libStage equ libFirst+2
libBad equ libStage+2
    assert libData+#800 == pendingLimit
    assert launchRows+20*pageRows <= libPath
    assert libBad+39 <= #4caa
libOpen:   db 16,1,#43,#81,"/M4/M4FE.LST",0
libMagic: db "MFL1"
libOpenErr: db "List open",0
libSizeErr: db "List size",0
libReadErr: db "List read",0
libDataErr: db "List format",0
libCreateErr: db "List create",0
libUpdateErr: db "List update",0
libSeekErr: db "List seek",0
libWriteErr: db "List write",0
libCloseErr: db "List close",0
libAdded: db "Favourite added",0
libRemoved: db "Favourite removed",0
libFull: db "8 favourites full. Remove one in Lists",0
libLong: db "Path too long for Lists",0
libOnly: db "Select a CPR, DSK, SNA, BAS or BIN",0
libGone: db "Entry missing. Check folder or file",0

; The read-only menu never creates a file. For an actual edit a failed
; OPEN is inconclusive. Only CREATE_NEW may establish that the path is free.
libLoadForEdit:
    ld a,1
    jr libTryRead
libLoad:
    xor a
libTryRead:
    push af
    xor a
    ld (libNew),a
    ld hl,libOpen
    call openPacket
    ld hl,(candidate+3)
    ld (libFirst),hl
    pop bc
    jr nc,libRead
    ld a,b
    or a
    jr nz,libBlank
    ld a,(candidate+4)
    cp 4
    jr z,libBlank
    ld hl,libOpenErr
    jp libReport
libBlank:
    ld a,1
    ld (libNew),a
    ld hl,libData
    ld b,16
libInit:
    call libClear
    djnz libInit
    xor a
    ret
libClear:
    push bc
    ex de,hl
    ld hl,libMagic
    ld bc,4
    ldir
    ld b,124
    xor a
    call fillBytes
    ex de,hl
    pop bc
    ret
libRead:
    ld hl,libSizeErr
    ld (libStage),hl
    call smallFileSize
    jr nz,libFail
    ld de,#800
    sbc hl,de
    jr nz,libFail
    ld de,libData
    ld b,16
libReadNext:
    ld hl,libReadErr
    ld (libStage),hl
    push bc
    push de
    ld a,128
    call handRead
    pop de
    pop bc
    jr nz,libFail
    ld hl,libDataErr
    ld (libStage),hl
    push bc
    push de
    ld hl,candidate+4
    ld bc,128
    ldir
    pop hl
    push de
    ld de,libMagic
    ld b,4
    call equalBlock
    pop de
    pop bc
    jr nz,libFail
    ld a,(hl)
    or a
    jr z,libValidate
    cp "/"
    jr nz,libFail
libValidate:
    push bc
    ld b,124
libChar:
    ld a,(hl)
    or a
    jr z,libValid
    cp 32
    jr c,libInvalid
    inc hl
    djnz libChar
libInvalid:
    pop bc
    jr libFail
libValid:
    pop bc
    djnz libReadNext
    jr libFinish
libFail:
    ld hl,(libStage)
    call libReport
    call handClose
    xor a
    inc a
    ret

; Existing files update only the selected half.
libStore:
    ld a,(libNew)
    or a
    jr z,libRewrite
    ld a,#86
    ld hl,libOpen
    call openWithMode
    ld hl,libCreateErr
    jr c,libReport
    xor a
    ld (sortValid),a
    ld hl,libData
    ld b,16
    jr libWrite
libRewrite:
    ld a,#83
    ld hl,libOpen
    call openWithMode
    ld hl,libUpdateErr
    jr c,libReport
libSeek:
    ld hl,libSeekErr
    ld (libStage),hl
    ld de,0
    ld a,(libPage)
    ld h,a
    ld l,e
    call handSeek
    jr nz,libFail
    call libBase
    ld b,8
libWrite:
    push hl
    ld hl,libWriteErr
    ld (libStage),hl
    pop hl
    push bc
    ld de,ioPacket+4
    ld bc,128
    ldir
    push hl
    ld hl,#0383
    ld (ioPacket),hl
    call sortRequest
    pop hl
    pop bc
    ld a,(candidate+3)
    or a
    jr nz,libFail
    djnz libWrite
libFinish:
    call handClose
    ret z
    ld hl,libCloseErr
; Preserve the failing reply before CLOSE takes over the response buffer.
; Show payload bytes 0/1 first for the failed step, then the initial OPEN.
libReport:
    ld de,libBad
    call copyString
    ld hl,candidate+3
    call libPair
    ld hl,libOpenLabel
    call copyString
    ld hl,libFirst
    call libPair
    xor a
    ld (de),a
    inc a
    ret
libOpenLabel: db " open",0
libPair:
    ld b,2
libByte:
    ld a," "
    ld (de),a
    inc de
    ld a,(hl)
    rrca
    rrca
    rrca
    rrca
    call rzHex
    ld (de),a
    inc de
    ld a,(hl)
    call rzHex
    ld (de),a
    inc de
    inc hl
    djnz libByte
    ret

libBase:
    ld a,(libPage)
    add a,libData / 256
    ld h,a
    ld l,0
    ret
libRecord:
    call libBase
    ld a,(libRow)
    srl a
    jr nc,libEven
    ld l,#80
libEven:
    add a,h
    ld h,a
    ret
libName:
    call libRecord
    ld de,4
    add hl,de
    ret

; Record launch requests before control passes to a cartridge, BASIC or DSK.
; A list error must never prevent a launch.
libRecent:
    ld a,4
    ld (libPage),a
    jr libToggle
libFavourite:
    ld a,(clipMode)
    or a
    jr nz,libSingle
    ld a,(markCount)
    or a
    jp nz,favouriteMarks
libSingle:
    xor a
    ld (libPage),a
    call libToggle
    jp show_message_wait
libToggle:
    call libEligible
    ld hl,libOnly
    ret nz
    jp libBuild

; Z for the launchable types. Cache this when marking, while the row's
; launch descriptor is still in the visible page.
libEligible:
    call dir_entry_addr
    push hl
    pop ix
    ld a,(ix+17)
    cp 1
    jr z,libUnsupported
    or (ix+19)
    jr z,libCheckBasic
    xor a
    ret
libUnsupported:
    or 1
    ret
libCheckBasic:
    push ix
    pop hl
    ld de,9
    add hl,de
    push hl
    ld de,libBas
    call comparePrefix
    pop hl
    ret z
    ld de,libBin
    jp comparePrefix

; IX points to the complete leaf. Return carry and a message on failure.
libMakePath:
    ld hl,libPath
    call libClear
    ld de,libPath+4
    ld hl,#4900
    ld b,123
    call libAppend
    jp c,libTooLong
    ld a,b
    or a
    jp z,libTooLong
    ; A mounted DSK redirects M4 file commands to the image. Only the
    ; outer DSK belongs in the lists, never a program inside it.
    ld a,e
    sub (libPath+4) & 255
    cp 5
    jr c,libSlash
    push de
    push bc
    ld hl,-4
    add hl,de
    ld de,libDsk
    call comparePrefix
    pop bc
    pop de
    ld hl,libDisc
    jr z,libPathError
libSlash:
    dec de
    ld a,(de)
    inc de
    cp "/"
    jr z,libLeaf
    ld a,"/"
    ld (de),a
    inc de
    dec b
    jr z,libTooLong
libLeaf:
    push ix
    pop hl
    ld c,b
    call libAppend
    jr c,libTooLong
    ld a,c
    sub b
    cp 119
    jr nz,libPathReady
    inc hl
    ld a,(hl)
    or a
    jr nz,libTooLong
libPathReady:
    or a
    ret
libTooLong:
    ld hl,libLong
libPathError:
    scf
    ret
libBuild:
    ld a,(selectedRow)
    call pageName
    push hl
    pop ix
    call libMakePath
    ret c
libReady:
    ; Page 8 is a Q exit. Page 4 is a launch. Favourites never move the cursor.
    ld a,(libPage)
    or a
    call nz,posSave
    ld a,(libPage)
    cp 8
    ret z
    call libLoadForEdit
    ld hl,libBad
    ret nz
    call libFind
    jr z,libMatched
    ld a,(libRow)
    cp 8
    jr nz,libInsert
    ld a,(libPage)
    or a
    ld hl,libFull
    ret z
    jr libInsert

; Z if already present. Otherwise libRow is the free index, or 8 if full.
libFind:
    xor a
    ld (libRow),a
libMatch:
    call libName
    ld a,(hl)
    or a
    jr z,libAbsent
    ld de,libPath+4
    call comparePrefix
    jr nz,libNext
    ld a,(hl)
    or a
    ret z
libNext:
    ld hl,libRow
    inc (hl)
    ld a,(hl)
    cp 8
    jr nz,libMatch
libAbsent:
    or 1
    ret
libAppend:
    ld a,(hl)
    or a
    ret z
    ld (de),a
    inc de
    inc hl
    djnz libAppend
    ld a,(hl)
    or a
    ret z
    scf
    ret
libMatched:
    ld a,(libPage)
    or a
    jr z,libToggleOff
    ld a,(libRow)
    or a
    ret z
    call libRemove
libInsert:
    call libPrepend
    ld hl,libAdded
    jr libSave
libPrepend:
    call libBase
    push hl
    ld de,1023
    add hl,de
    ex de,hl
    ld hl,-128
    add hl,de
    ld bc,896
    lddr
    pop de
    ld hl,libPath
    ld bc,128
    ldir
    ret
libToggleOff:
    call libRemove
    ld hl,libRemoved
libSave:
    push hl
    call libStore
    pop hl
    ret z
    ld hl,libBad
    ret
libRemove:
    call libRecord
    ex de,hl
    ld a,(libRow)
    ld b,a
    ld a,7
    sub b
    jr z,libLast
    srl a
    ld b,a
    ld c,0
    rr c
    ld hl,128
    add hl,de
    ldir
libLast:
    ex de,hl
    jp libClear
libBas: db "BAS",0
libBin: db "BIN",0
libDsk: db ".DSK",0
libDisc: db "Go back and favourite the DSK file",0

libMenu:
    ld a,(rzActive)
    or a
    jp nz,browserLoop
    call libLoad
    ld hl,libBad
    jp nz,show_message_wait
    xor a
libTab:
    ld (libPage),a
    xor a
    ld (libRow),a
libPaint:
    call initBrowser
    ld hl,libTabs
    ld de,#3204
    call paint_onCyan
    ld a,(libPage)
    or a
    ld hl,libFavTitle
    jr z,libHeading
    ld hl,libRecentTitle
libHeading:
    ld de,#0214
    call paint_cyanText
    ld a,(libRow)
    push af
    xor a
    ld (libRow),a
    ld e,38
libLine:
    push de
    call libName
    ld a,(hl)
    or a
    jr z,libEndLines
    call pathLeaf
    ld c,36
    call clipped
    pop de
    push de
    ld d,6
    ld hl,titleBuf
    call paint_whiteText
    pop de
    ld a,e
    add a,13
    ld e,a
    ld hl,libRow
    inc (hl)
    ld a,(hl)
    cp 8
    jr nz,libLine
    push de
libEndLines:
    pop de
    ld a,(libRow)
    ld (libCount),a
    pop af
    ld (libRow),a
    ld hl,libHints
    call hintBar
    ld hl,libInfo
    ld de,#02aa
    call paint_whiteText
    ld a,(libCount)
    or a
    jr nz,libCursor
    ld hl,libEmpty
    ld de,#0630
    call paint_whiteText
    jr libKey
libCursor:
    ld a,#f0
    call libHighlight
    ld de,#0098
    ld bc,#0950
    xor a
    call box
    call libName
    ld c,38
    call clipped
    ld hl,titleBuf
    ld de,#0299
    call paint_goldText
    jr libKey
libErase:
    xor a
libHighlight:
    push af
    call libRowY
    pop af
    push af
    push de
    dec e
    ld bc,#0a4c
    call box
    call libName
    call pathLeaf
    ld c,36
    call clipped
    pop de
    pop af
    or a
    jr z,libPlain
    push de
    ld hl,pointer
    call paint_onGold
    pop de
    ld d,6
    ld hl,titleBuf
    jp paint_onGold
libPlain:
    ld d,6
    ld hl,titleBuf
    jp paint_whiteText
libRowY:
    ld a,(libRow)
    ld b,a
    ld a,38
    inc b
libY:
    dec b
    jr z,libArrow
    add a,13
    jr libY
libArrow:
    ld e,a
    ld d,2
    ret
libKey:
    call waitUpper
    cp 9
    jr z,libSwitch
    cp "L"
    jr z,libSwitch
    cp #7f
    jp z,repaintBrowser
    cp #fc
    jp z,repaintBrowser
    cp 27
    jp z,repaintBrowser
    cp "Z"
    jp z,repaintBrowser
    ld b,a
    ld a,(libCount)
    or a
    jr z,libKey
    ld a,b
    cp #0d
    jr z,libGo
    cp "X"
    jr z,libGo
    cp "F"
    jr z,libForget
    cp #f0
    jr z,libUp
    cp 11
    jr z,libUp
    cp #f1
    jr z,libDown
    cp 10
    jr nz,libKey
libDown:
    ld hl,libRow
    ld a,(libCount)
    dec a
    cp (hl)
    jr z,libKey
    call libErase
    ld hl,libRow
    inc (hl)
    jp libCursor
libUp:
    ld hl,libRow
    ld a,(hl)
    or a
    jr z,libKey
    call libErase
    ld hl,libRow
    dec (hl)
    jp libCursor
libSwitch:
    ld a,(libPage)
    xor 4
    jp libTab
libForget:
    call libRemove
    call libStore
    ld hl,libBad
    jr nz,libMessage
    ld a,(libPage)
    jp libTab

libGo:
    call libName
    ld de,libPath
    call copyString
    xor a
    ld (de),a
    ld hl,libPath
    call pathLeaf
    ld a,(hl)
    or a
    jr z,libMissing
    push hl
    dec hl
    ld de,libPath
    or a
    sbc hl,de
    jr z,libRoot
    add hl,de
    ld (hl),0
    jr libCd
libRoot:
    ld de,libRootName
libCd:
    ex de,hl
    call changeDirectory
    pop ix
    or a
    jr nz,libMissing
    xor a
    ld (depth),a
    push ix
    call resetDirectory
    pop ix
    call sortedExact
    jr nz,libMissing
    call positionResult
    call initBrowser
    call paintDirectory
    jp openSelection
libMissing:
    ld hl,libGone
    call messagePanel
    call initBrowser
    jp reloadDirectory
libMessage:
    call messagePanel
    jp repaintBrowser

libRootName: db "/",0
libTabs: db "GAME LISTS",0
libFavTitle: db "Favourites",0
libRecentTitle: db "Recently played",0
libEmpty: db "No entries yet",0
libInfo: db "L Switch lists    F Remove from list",0
libHints: db 2,188,4,1,2,0,"Select",0,25,188,10,"Enter",0,"Open",0,53,188,6,"Del",0,"Back",0,0
