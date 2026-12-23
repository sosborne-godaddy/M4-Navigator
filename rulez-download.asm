; CPC Rulez attachment 001. Keep the result pool intact until publication.
dlName equ #2fc0          ; also used while rebuilding the sorted directory
dlHeader equ #4200
dlBytes equ #4300
dlId equ #4304
    assert rzFormats+rzMax <= dlName
    assert dlName+39 <= sortAlias
dlCheck equ #4400
dlFlags equ #430b
dlIssue equ #430c
dlReply equ #4310
    assert dlId+7 <= dlFlags
    assert dlReply+39 <= dlCheck
    assert dlCheck+43 <= pendingLimit

dlStart:
    ld a,(selectedRow)
    call rzRecord
    ld de,dlId
    ld b,6
dlIdLoop:
    ld a,(hl)
    cp " "
    jr z,dlIdPad
    cp "0"
    jp c,dlInvalidId
    cp "9"+1
    jr c,dlIdPut
    call upperAscii
    cp "A"
    jp c,dlInvalidId
    cp "Z"+1
    jp nc,dlInvalidId
dlIdPut:
    ld (de),a
    inc de
    inc hl
    djnz dlIdLoop
    jr dlIdEnd
dlIdPad:
    ld a,(hl)
    cp " "
    jp nz,dlInvalidId
    inc hl
    djnz dlIdPad
dlIdEnd:
    xor a
    ld (de),a
    ld a,(dlId)
    or a
    jp z,dlInvalidId

    ; Reserve a fresh file. Never allow HTTPGET to pick the server's name.
    ld a,#86
    ld hl,dlRead
    call openWithMode
    jp c,dlBlocked
    call handClose
    jp nz,dlCloseError
    ld hl,dlBusy
    ld c,24
    call dlActivity
    ld hl,#4320
    ld (ioPacket+1),hl
    ld de,ioPacket+3
    call pvDownload
    ld hl,dlId
    call copyString
    ld a,">"
    ld (de),a
    inc de
    ld hl,dlTemp
    call dlSend
    ; Retain the first printable line before OPEN replaces the reply.
    call dlSaveReply
    ld hl,dlChecking
    ld c,50
    call dlActivity
    ld hl,dlOpenError
    ld (dlIssue),hl
    ld hl,dlRead
    call openPacket
    jp c,dlBadFile
    call dlInspect
    push hl
    call handClose
    pop hl
    jp nz,dlCloseError
    ld a,h
    or l
    jp z,dlBadFile
    call dlMakeName

    ; Check actual LS names. A zero FSTAT status alone produced false
    ; positives for both the target and M4GET.BAK on a physical Plus.
    call dlScan
    bit 0,a
    jp z,dlScanFailed
    bit 1,a
    jr nz,dlExisting
dlPublish:
    call dlSaving
    ld hl,dlTemp
    ld de,dlName
    call dlRename
    jp nz,dlRenameFailed
    jp dlSuccess

dlExisting:
    ; Confirm the matched file is writable without creating or truncating.
    ld hl,#4301
    ld (dlCheck+1),hl
    ld a,#83
    ld (dlCheck+3),a
    ld hl,dlName
    ld de,dlCheck+4
    call copyString
    xor a
    ld (de),a
    ld a,e
    sub dlCheck & 255
    ld (dlCheck),a
    ld hl,dlCheck
    call openPacket
    jp c,dlRenameFailed
    call handClose
    jp nz,dlCloseError
    call clearPanel
    ld hl,dlReplace
    ld de,#029b
    call paint_cyanText
    ld hl,dlName
    ld de,#02ab
    call paint_goldText
    ld hl,dlKeys
    call hintBar
    call waitUpper
    cp "Y"
    jp nz,dlCancel
    ; FatFs rename refuses an existing destination. Do not erase the
    ; original until the replacement has been renamed successfully.
    ld a,(dlFlags)
    bit 2,a
    jp nz,dlBackupBusy
dlMoveOld:
    call dlSaving
    ld hl,dlName
    ld de,dlBackup
    call dlRename
    jp nz,dlRenameFailed
    ld hl,dlTemp
    ld de,dlName
    call dlRename
    jr z,dlReplaced
    ld hl,dlBackup
    ld de,dlName
    call dlRename
    jr nz,dlRecover
    jp dlRenameFailed
dlReplaced:
    ld hl,dlBackup
    call dlErase
    jr z,dlSuccess
    ld hl,dlKept
    call messagePanel
dlSuccess:
    xor a
    ld (rzActive),a
    call resetDirectory
    ld ix,dlName
    call sortedExact
    call z,positionResult
    jp z,repaintBrowser
    ld hl,dlNotFound
    call messagePanel
    jp repaintBrowser

; HTTPGET is synchronous. Show real stages, not an estimated byte count.
dlSaving:
    ld hl,dlWriting
    ld c,76
dlActivity:
    push bc
    push hl
    call clearPanel
    pop hl
    ld de,#029e
    call paint_goldText
    pop bc
    ld b,3
    ld de,#02ae
    ld a,#0f
    jp box

dlInvalidId:
    ld hl,dlInvalid
    jr dlReport
dlBlocked:
    ld hl,dlInUse
    jr dlReport
dlCloseError:
    ld hl,dlCloseMsg
    jr dlReport
dlRecover:
    ld hl,dlRecovery
    jr dlReport
dlBadFile:
    ld hl,dlTemp
    call dlErase
    jr nz,dlCleanupError
    call clearPanel
    ld hl,(dlIssue)
    ld de,#029b
    call paint_goldText
    ld hl,dlReply
    ld de,#02ab
    call paint_whiteText
    ld hl,returnHint
    call hintBar
    call KM_WAIT_CHAR
    jp rzListing
dlScanFailed:
    ld hl,dlScanError
    jr dlClean
dlBackupBusy:
    ld hl,dlBusyBackup
    jr dlClean
dlRenameFailed:
    ld hl,dlFailed
dlClean:
    push hl
    ld hl,dlTemp
    call dlErase
    pop hl
    jr z,dlReport
dlCleanupError:
    ld hl,dlLeft
dlReport:
    call messagePanel
    jp rzListing
dlCancel:
    ld hl,dlTemp
    call dlErase
    jr nz,dlCleanupError
    jp rzListing

; No metadata requests during enumeration. The temporary file must be
; visible, and a longer name sharing a prefix is never an exact match.
dlScan:
    xor a
    ld (dlFlags),a
    call startLongScan
dlScanNext:
    call sortRequest
    ld a,(dlFlags)
    ret z
    ld de,dlTemp
    call matchListedName
    ld hl,dlFlags
    jr nz,dlScanName
    set 0,(hl)
    jr dlScanNext
dlScanName:
    ld de,dlName
    call matchListedName
    ld hl,dlFlags
    jr nz,dlScanBackup
    set 1,(hl)
    jr dlScanNext
dlScanBackup:
    ld de,dlBackup
    call matchListedName
    jr nz,dlScanNext
    ld hl,dlFlags
    set 2,(hl)
    jr dlScanNext
matchListedName:
    ld hl,candidate+3
    call comparePrefix
    ret nz
    ld a,(hl)
    or a
    ret

dlSaveReply:
    ld hl,candidate+3
    ld de,dlReply
    ld b,38
dlSkipLine:
    ld a,(hl)
    inc hl
    cp 13
    jr z,dlSkipLine
    cp 10
    jr z,dlSkipLine
dlCopyLine:
    cp 32
    jr c,dlReplyEnd
    cp 127
    jr nc,dlReplyEnd
    ld (de),a
    inc de
    ld a,(hl)
    inc hl
    djnz dlCopyLine
dlReplyEnd:
    xor a
    ld (de),a
    ret

; C_RENAME follows M4ROM |REN packet order, old name then new name.
dlRename:
    push de
    ld de,ioPacket+3
    call copyString
    xor a
    ld (de),a
    inc de
    pop hl
    ld a,#0f
    jr dlCommand
dlErase:
    ld a,#0e
    ld de,ioPacket+3
dlCommand:
    ld (ioPacket+1),a
    ld a,#43
    ld (ioPacket+2),a
dlSend:
    call copyString
    xor a
    ld (de),a
    ld a,e
    sub ioPacket & 255
    ld (ioPacket),a
    jp requestStatus

; At most 25 safe title characters, space, [six-character ID], dot, type.
dlMakeName:
    push hl
    ld a,(selectedRow)
    call browserName
    ld de,dlName
    ld b,25
    ld c," "
dlChar:
    ld a,(hl)
    inc hl
    or a
    jr z,dlEndStem
    cp "-"
    jr z,dlPut
    cp "0"
    jr c,dlSpace
    cp "9"+1
    jr c,dlPut
    push af
    call upperAscii
    cp "A"
    jr c,dlPunct
    cp "Z"+1
    jr nc,dlPunct
    pop af
    jr dlPut
dlPunct:
    pop af
dlSpace:
    ld a," "
    cp c
    jr z,dlChar
dlPut:
    ld (de),a
    inc de
    ld c,a
    djnz dlChar
dlEndStem:
    ld a," "
    cp c
    jr z,dlBracket
    ld (de),a
    inc de
dlBracket:
    ld a,"["
    ld (de),a
    inc de
    ld hl,dlId
    call copyString
    ld a,"]"
    ld (de),a
    inc de
    ld a,"."
    ld (de),a
    inc de
    pop hl
    ld bc,4
    ldir
    ret

; Return HL = extension or zero. Compare lengths in 256-byte units for
; disks and snapshots. A plain HTTP error page must never become a game.
dlInspect:
    ld hl,dlSizeError
    ld (dlIssue),hl
    call handSize
    ld a,(candidate)
    cp 6
    jp nz,dlReject
    ld hl,candidate+3
    ld de,dlBytes
    ld bc,4
    ldir
    ld a,(dlBytes+3)
    or a
    jp nz,dlReject
    ld hl,dlEmptyFile
    ld (dlIssue),hl
    ld hl,(dlBytes+1)
    ld a,h
    or l
    jr nz,dlReadHeader
    ld a,(dlBytes)
    or a
    jp z,dlReject
    ld hl,dlShortFile
    ld (dlIssue),hl
    jp dlReject
dlReadHeader:
    ld hl,dlReadError
    ld (dlIssue),hl
    ld de,dlHeader
    call dlHalf
    jp nz,dlReject
    call dlHalf
    jp nz,dlReject
    ld hl,dlUnsupported
    ld (dlIssue),hl
    ld de,dlRiff
    ld b,4
    call dlMagic
    jr nz,dlDisk
    ld de,dlAms
    ld hl,dlHeader+8
    ld b,6
    call equalBlock
    jp nz,dlReject
    ld hl,(dlHeader+4)
    ld de,8
    add hl,de
    ld (dlHeader+4),hl
    ld hl,(dlHeader+6)
    ld de,0
    adc hl,de
    jp c,dlReject
    ld (dlHeader+6),hl
    ld hl,dlHeader+4
    ld de,dlBytes
    ld b,4
    call equalBlock
    jp nz,dlReject
    ld hl,rzLabels+rzCpr
    ret
dlDisk:
    ld a,(dlBytes)
    or a
    jp nz,dlReject
    ld de,dlSnapshot
    ld b,8
    call dlMagic
    jr nz,dlGeometry
    ld hl,(dlHeader+#6b)
    ld a,h
    or a
    jr nz,dlReject
    ld a,l
    cp 64
    jr z,dlSnapSize
    cp 128
    jr nz,dlReject
dlSnapSize:
    add hl,hl
    add hl,hl
    inc hl
    ld de,rzLabels+rzSna
    jr dlCompareSize
dlGeometry:
    ld a,(dlHeader+#30)
    or a
    jr z,dlReject
    cp 103
    jr nc,dlReject
    ld c,a
    ld a,(dlHeader+#31)
    dec a
    jr z,dlOneSide
    dec a
    jr nz,dlReject
    sla c
dlOneSide:
    push bc
    ld de,dlStandard
    ld b,8
    call dlMagic
    pop bc
    jr nz,dlExtended
    ld a,(dlHeader+#32)
    or a
    jr nz,dlReject
    ld a,(dlHeader+#33)
    or a
    jr z,dlReject
    ld e,a
    ld d,0
    ld b,c
    ld hl,1
dlStandardSize:
    add hl,de
    djnz dlStandardSize
    jr dlDiskSize
dlExtended:
    push bc
    ld de,dlExt
    ld b,16
    call dlMagic
    pop bc
    jr nz,dlReject
    ld b,c
    ld de,dlHeader+#34
    ld hl,1
dlAddTrack:
    ld a,(de)
    inc de
    add a,l
    ld l,a
    jr nc,dlNoCarry
    inc h
dlNoCarry:
    djnz dlAddTrack
    dec hl
    ld a,h
    or l
    jr z,dlReject
    inc hl
dlDiskSize:
    ld de,rzLabels+rzDsk
dlCompareSize:
    ld bc,(dlBytes+1)
    or a
    sbc hl,bc
    ex de,hl
    ret z
dlReject:
    ld hl,0
    ret
dlMagic:
    ld hl,dlHeader
    jp equalBlock
dlHalf:
    push de
    ld a,128
    call handRead
    pop de
    ret nz
    ld hl,candidate+4
    ld bc,128
    ldir
    xor a
    ret

dlRiff: db "RIFF"
dlAms: db "AMS!cb"
dlStandard: db "MV - CPC"
dlExt: db "EXTENDED CPC DSK"
dlSnapshot: db "MV - SNA"
dlRead: db 13,1,#43,#81
dlTemp: db "M4GET.TMP",0
dlUrl: db "m4.cpcrulez.fr/index.php?d=001",0
dlBackup: db "M4GET.BAK",0
dlBusy: db "1/3  Downloading to SD card",0
dlChecking: db "2/3  Checking game image",0
dlWriting: db "3/3  Saving file",0
dlReplace: db "Replace this file?",0
dlKeys: db 2,188,2,"Y",0,"Replace",0,26,188,18,"Other key",0,"Cancel",0,0
dlInvalid: db "Invalid catalogue ID",0
dlInUse: db "Cannot create M4GET.TMP. Check SD",0
dlCloseMsg: db "Close failed. Check M4GET.TMP",0
dlRecovery: db "Restore original from M4GET.BAK",0
dlScanError: db "Folder check failed. TMP not listed",0
dlOpenError: db "Cannot open downloaded M4GET.TMP",0
dlSizeError: db "Cannot verify download size",0
dlEmptyFile: db "No data in M4GET.TMP",0
dlShortFile: db "Download shorter than 256 bytes",0
dlReadError: db "Cannot read download header",0
dlUnsupported: db "Unknown image or incorrect length",0
dlBusyBackup: db "M4GET.BAK in use. Original kept",0
dlFailed: db "Cannot rename. Check SD folder",0
dlLeft: db "Cleanup failed. Check M4GET.TMP",0
dlKept: db "Saved. Original left in M4GET.BAK",0
dlNotFound: db "Saved. Cannot locate in browser",0
