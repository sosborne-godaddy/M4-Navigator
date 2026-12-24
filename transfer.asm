; File clipboard survives browsing, including viewer and disc scratch.
clipMode equ #708c
clipLeaf equ clipMode+1
clipPath equ clipLeaf+1
clipMax equ 106
    assert clipMode >= contract+contractSize
    assert clipPath+clipMax+1 <= markCount
    assert ioPacket+5+clipMax+fmMax <= rzTerm
trReadFd equ fmSource
trWriteFd equ trReadFd+1
trLeft equ trWriteFd+1
    assert trLeft+4 <= sortAlias

transferEntry:
    ld a,(fmMode)
    cp "X"
    jp z,trClear
    ; Build a bounded absolute folder prefix. Refuse mounted discs.
    ld hl,#4900
    ld a,(hl)
    cp "/"
    jp nz,trInvalid
    ld de,libPath+4
    ld b,clipMax
    call libAppend
    jp c,trInvalid
    ld a,b
    or a
    jp z,trInvalid
    cp clipMax-4
    jr nc,trSlash
    push bc
    push de
    ld hl,-4
    add hl,de
    ld de,libDsk
    call comparePrefix
    pop de
    pop bc
    jp z,trInvalid
trSlash:
    dec de
    ld a,(de)
    inc de
    cp "/"
    jr z,trFolder
    ld a,"/"
    ld (de),a
    inc de
    dec b
    jp z,trInvalid
trFolder:
    xor a
    ld (de),a
    ld a,(fmMode)
    cp "P"
    jp z,trPaste
    ; Keep the common folder once and rebuild the absolute name per item.
    ld a,clipMax
    sub b
    add a,clipPath & 255
    ld (clipLeaf),a
    ld hl,libPath+4
    ld de,clipPath
    call copyString
    ld (de),a
    ld (queueHead),a
    ld a,(markCount)
    ld (fmLen),a         ; distinguish implicit single selection
    or a
    jr nz,trCheck
    call appendMark
    jp c,toolsMessage
trCheck:
    ; Check every source length before arming the clipboard.
    call trPrepare
    ld hl,trBad
    jr c,trRefuse
    ld hl,queueHead
    inc (hl)
    ld a,(markCount)
    cp (hl)
    jr nz,trCheck
    xor a
    ld (queueHead),a
    ld a,(fmMode)
    ld (clipMode),a
    ld hl,trReady
    jr trRedraw
trRefuse:
    ; Keep explicit marks visible so the user can adjust the selection.
    ld a,(fmLen)
    or a
    jr nz,trRedraw
    ld (markCount),a
    jr trRedraw
trInvalid:
    ld hl,trBad
    jp toolsMessage
trClear:
    xor a
    ld (clipMode),a
    ld (markCount),a
    ld hl,trEmpty
trRedraw:
    call messagePanel
    jp toolsDraw

trPrepare:
    ld a,(queueHead)
    call markSlot
    inc hl
    ld de,fmName
    call copyString
    ld (de),a
    ld a,(clipLeaf)
    ld e,a
    ld d,clipPath >> 8
    ld a,clipPath+clipMax & 255
    sub e
    ld b,a
    ld hl,fmName
    call libAppend
    ret c
    xor a
    ld (de),a
    ret

trPaste:
    ld a,(clipMode)
    or a
    ld hl,trEmpty
    jp z,toolsMessage
    ; Compare folder prefixes exactly, including the trailing slash.
    ld a,(clipLeaf)
    ld l,a
    ld h,clipPath >> 8
    ld (hl),0
    ld hl,clipPath
    ld de,libPath+4
    call comparePrefix
    jr nz,trConfirm
    ld a,(hl)
    or a
    ld hl,trSame
    jp z,toolsMessage
trConfirm:
    call clearPanel
    ld a,(markCount)
    cp 1
    jr nz,trBatch
    call trPrepare
    ld hl,trCopyLabel
    ld a,(clipMode)
    cp "C"
    jr z,trHeading
    ld hl,trMoveLabel
    jr trHeading
trBatch:
    ; Count and operation are visible in the header above the destination.
    ld a,(clipMode)
    cp "C"
    ld hl,trMany
    jr z,trHeading
    ld hl,trMoveMany
trHeading:
    call fmTitle
    ld hl,clipPath
    ld de,#02a0
    call fmShow
    ld hl,trYes
    call hintBar
    call waitUpper
    cp "Y"
    jp nz,toolsDraw
trRun:
    call trPrepare
    call pairTransfer
    jp nz,trFailed
trDone:
    ld hl,queueHead
    inc (hl)
    ld hl,markCount
    dec (hl)
    jr nz,trRun
    xor a
    ld (clipMode),a
trSelect:
    call resetDirectory
    ld ix,fmName
    call sortedExact
    call z,positionResult
    jp toolsRepaint

; Avoid COPYF overwrite behaviour. Open the source before CREATE_NEW.
; On error leave any partial destination visible and preserve the source.
; Copy HL to DE, returning NZ and a message on error.
trCopy:
    ld (copyDest),de
    push hl
    call clearPanel
    ld hl,trBusy
    call fmTitle
    pop hl
    ld a,#81
    call trOpen
    ld hl,trMissing
    jr c,trSourceError
    ld (trReadFd),a
    call handSize
    ld a,(candidate)
    cp 6
    jr nz,trNoTarget
    ld hl,candidate+3
    ld de,trLeft
    ld bc,4
    ldir
    ld hl,(copyDest)
    ld a,#86
    call trOpen
    jr nc,trCreated
trNoTarget:
    ld a,(trReadFd)
    ld (activeFd),a
    call handClose
    ld hl,fmFailed
trSourceError:
    or 1
    ret
trCreated:
    ld (trWriteFd),a
trNext:
    ld hl,(trLeft)
    ld de,(trLeft+2)
    ld a,d
    or e
    or h
    jr nz,trFull
    ld a,l
    or a
    jr z,trFinish
    cp 128
    jr c,trChunk
trFull:
    ld a,128
trChunk:
    ld b,0
    ld c,a
    or a
    sbc hl,bc
    jr nc,trCount
    dec de
trCount:
    ld (trLeft),hl
    ld (trLeft+2),de
    ld a,(trReadFd)
    ld (ioPacket+3),a
    ld a,c
    call handRead
    jr nz,trFinish
    ld a,(ioPacket+4)
    ld c,a
    ld b,0
    add a,3
    ld (ioPacket),a
    ld a,3
    ld (ioPacket+1),a
    ld a,(trWriteFd)
    ld (ioPacket+3),a
    ld hl,candidate+4
    ld de,ioPacket+4
    ldir
    call requestStatus
    jr z,trNext
trFinish:
    ; Save the final I/O and write-close flags. Require Z from all three
    ; operations, including the read-close. F bit 6 is the zero flag.
    push af
    call handClose
    push af
    ld a,(trReadFd)
    ld (activeFd),a
    call handClose
    pop bc
    pop de
    jr nz,trPartial
    bit 6,c
    jr z,trPartial
    bit 6,e
    jr z,trPartial
    xor a
    ret
trPartial:
    ld hl,trIncomplete
    or 1
    ret
trFailed:
    ; Only successful entries have left the queue. Show the failed leaf.
    push hl
    call clearPanel
    pop hl
    call fmTitle
    ld hl,fmName
    ld de,#02a0
    call fmShow
    ld hl,trRetry
    call hintBar
    call KM_WAIT_CHAR
    call resetDirectory
    jp toolsRepaint

trOpen:
    ld (ioPacket+3),a
    ld de,ioPacket+4
    call copyString
    ld (de),a
    ld a,e
    sub ioPacket & 255
    ld (ioPacket),a
    ld hl,#4301
    ld (ioPacket+1),hl
    jp sendOpen

trReady: db "Browse to destination, then M and P",0
trEmpty: db "Clipboard empty",0
trSame: db "Choose a different folder",0
trBad: db "Use SD folders and paths <=106 chars",0
trMany: db "COPY FILES HERE FROM",0
trMoveMany: db "MOVE FILES HERE FROM",0
trRetry: db 2,188,0,"Stopped. M P retries remaining files",0,0
trCopyLabel: db "COPY FILE HERE?",0
trMoveLabel: db "MOVE FILE HERE?",0
trYes: db 2,188,0,"Y Confirm   Other key Cancel",0,0
trBusy: db "Copying file...",0
trMissing: db "Cannot open source file",0
trIncomplete: db "Copy failed. Check destination file",0
