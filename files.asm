; Local file manager. Reuse network scratch only outside download results.
fmName equ #2f80
fmMax equ 96
fmLen equ fmName+fmMax+1
fmMode equ fmLen+1
fmSource equ fmMode+1
    assert ioPacket+3+2*(fmMax+1) <= rzTerm
    assert fmSource+2 <= sortAlias

fileMenu:
    ld a,(rzActive)
    or a
    jp nz,browserLoop
    ld hl,#4901
    call fmSystem
    jp z,fmProtected
    call clearPanel
    ld a,(clipMode)
    or a
    ld hl,fmStagedKeys
    jr nz,fmOptions
    ld a,(markCount)
    or a
    ld hl,fmMarkedKeys
    jr nz,fmOptions
    ld a,(visible)
    or a
    ld hl,fmEmptyKeys
    jr z,fmOptions
    ld a,(selectedRow)
    call pageName             ; raw LS name, never the printable fallback
    ld (fmSource),hl
    ld de,#0298
    call fmShow
    ld de,#02b0
    ld hl,fmMarkHint
    call paint_cyanText
    ld hl,fmKeys
fmOptions:
    call hintBar
    call waitUpper
    cp "F"
    jr nz,fmOther
    ld a,(markCount)
    or a
    jp z,fmCancel
    ld a,(clipMode)
    or a
    jp nz,fmCancel
    jp libFavourite
fmOther:
    cp "P"
    jr z,fmTransfer
    cp "X"
    jr z,fmTransfer
    ld b,a
    cp "N"
    jr nz,fmNotNew
    ld a,(clipMode)
    or a
    jp nz,fmNew
    ld a,(markCount)
    or a
    jp z,fmNew
    jp fmCancel
fmNotNew:
    ld a,(clipMode)
    or a
    jp nz,fmCancel
    ld a,(visible)
    or a
    jp z,fmCancel
    ld a,b
    cp "C"
    jr z,fmTransfer
    cp "M"
    jr nz,fmRegular
fmTransfer:
    ld (fmMode),a
    call loadTools
    jp transferEntry
fmRegular:
    ld b,a
    ld a,(markCount)
    or a
    jp nz,fmCancel
    ld a,b
    cp "D"
    jr z,fmChosen
    cp "R"
    jp nz,fmCancel
fmChosen:
    ld (fmMode),a
    ld hl,(fmSource)
    call fmSystem
    jp z,fmProtected
    ld hl,(fmSource)
    call fmValidate
    jp c,fmInvalid
    ld a,(fmMode)
    cp "D"
    jr nz,fmRename
    ld hl,(fmSource)
    dec hl
    ld a,(hl)                 ; key kind 0 is a directory
    or a
    ld hl,fmFileOnly
    jp z,show_message_wait
    call clearPanel
    ld hl,fmDeleteTitle
    call fmTitle
    ld hl,(fmSource)
    ld de,#02a0
    call fmShow
    ld hl,fmConfirm
    call hintBar
    call waitUpper
    cp "Y"
    jp nz,fmCancel
    ld hl,(fmSource)
    call dlErase
    jp nz,fmError
    xor a
    ld (sortValid),a
    jp repaintBrowser

fmHasSave:
    ld a,(pageOffset)
    ld b,a
    ld a,(selectedRow)
    add a,b
    call rankSlot
    call slotAlias
    ld de,21                  ; confirmed companion SAV
    add hl,de
    ld a,(hl)
    or a
    ret
fmRename:
    ld hl,(fmSource)
    ld de,fmName
    call copyString
    ld a,e
    sub fmName & 255
    jr fmLength
fmNew:
    xor a
    ld (fmMode),a
fmClear:
    xor a
fmLength:
    ld (fmLen),a
    ld hl,fmName
    ld e,a
    ld d,0
    add hl,de
    ld (hl),0
    call clearPanel
    ld a,(fmMode)
    or a
    ld hl,fmNewTitle
    jr z,fmHeading
    ld hl,fmRenameTitle
fmHeading:
    call fmTitle
    ld de,#02a0
    ld hl,fmName
    call fmShow
    ld hl,findCaret
    call nextChar
    ld hl,fmEditKeys
    call hintBar
fmRead:
    call KM_WAIT_CHAR
    cp 27
    jr z,fmCancel
    cp #fc
    jr z,fmCancel
    cp 9
    jr z,fmClear
    cp 13
    jr z,fmSubmit
    cp #7f
    jr nz,fmAdd
    ld a,(fmLen)
    or a
    jr z,fmRead
    dec a
    jr fmLength
fmAdd:
    cp 32
    jr c,fmRead
    cp 127
    jr nc,fmRead
    ld c,a
    ld a,(fmLen)
    cp fmMax
    jr nc,fmFull
    ld hl,fmName
    ld e,a
    ld d,0
    add hl,de
    ld (hl),c
    inc a
    jr fmLength
fmFull:
    ld hl,fmBad
    call messagePanel
    ld a,(fmLen)
    jr fmLength
fmSubmit:
    ld hl,fmName
    call fmValidate
    jr c,fmFull
    ld a,(fmMode)
    or a
    ld hl,fmName
    jr z,fmMake
    call loadTools
    jp pairRename
fmMake:
    ld de,ioPacket+3
    ld a,#10                  ; C_MAKEDIR
    call dlCommand
fmResult:
    jr nz,fmError
    call resetDirectory
    ld ix,fmName
    call sortedExact
    call z,positionResult
    jp repaintBrowser
fmError:
    ld hl,fmFailed
    call messagePanel
    jp reloadDirectory
fmCancel:
    call clearPanel
    jp browserLoop
fmProtected:
    ld hl,fmLocked
    jp show_message_wait
fmInvalid:
    ld hl,fmBad
    jp show_message_wait

; Z if the first component is M4, including descendants of /m4.
fmSystem:
    ld a,(hl)
    call upperAscii
    cp "M"
    ret nz
    inc hl
    ld a,(hl)
    cp "4"
    ret nz
    inc hl
    ld a,(hl)
    or a
    ret z
    cp "/"
    ret

; C on ambiguous, clipped or unsafe leaves. ERASE accepts wildcards.
fmValidate:
    ld a,(hl)
    cp 33
    ret c
    ld b,fmMax
fmCheck:
    ld a,(hl)
    or a
    jr z,fmEnd
    cp 32
    ret c
    cp 127
    jr nc,fmUnsafe
    push hl
    push bc
    ld hl,fmForbidden
    ld bc,fmForbiddenEnd-fmForbidden
    cpir
    pop bc
    pop hl
    jr z,fmUnsafe
    inc hl
    djnz fmCheck
    ld a,(hl)
    or a
    jr nz,fmUnsafe
fmEnd:
    dec hl
    ld a,(hl)
    cp "."
    jr z,fmUnsafe
    cp " "
    ret nz
fmUnsafe:
    scf
    ret
fmForbidden: db 34,92,"/:*?<>|"
fmForbiddenEnd:

fmTitle:
    ld de,#0296
    jp paint_cyanText
; Wrap a complete name into three 38-column lines. Temporarily terminate
; each line in writable RAM, restoring the source before accepting input.
fmShow:
    ld c,3
fmLine:
    push bc
    push de
    push hl
    ld b,38
fmCount:
    ld a,(hl)
    or a
    jr z,fmBreak
    inc hl
    djnz fmCount
fmBreak:
    ld a,(hl)
    ld (hl),0
    ex (sp),hl
    push af
    call paint_goldText
    pop af
    pop hl
    ld (hl),a
    pop ix
    pop bc
    or a
    jr nz,fmMore
    ld bc,goldText
    ret
fmMore:
    push ix
    pop de
    ld a,e
    add a,8
    ld e,a
    dec c
    jr nz,fmLine
    ret

fmMarkHint: db "Space in browser marks files",0
fmStagedKeys: db 2,188,0,"P Paste  N Folder  X Clear  Esc Back",0,0
fmMarkedKeys: db 2,188,0,"C Copy  M Move  F Fav  X Clear  Esc",0,0
fmKeys: db 2,184,0,"R Rename  D Delete  C Copy  M Move",0
fmEmptyKeys: db 2,192,0,"N Folder  P Paste  X Clear  Esc Back",0,0
fmEditKeys: db 2,188,0,"Enter OK  Del Edit  Tab Clear  Esc",0,0
fmConfirm: db 2,188,0,"Y Delete file    Other key Cancel",0,0
fmNewTitle: db "NEW FOLDER",0
fmRenameTitle: db "RENAME",0
fmDeleteTitle: db "DELETE FILE?  Separate saves stay.",0
fmFileOnly: db "Only files can be deleted",0
fmLocked: db "M4 system folder protected",0
fmBad: db "Invalid name or over 96 characters",0
fmFailed: db "Name in use or SD operation failed",0
