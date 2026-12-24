; Only active inside the tools overlay. Reuse pending-save RAM after LS.
pairOld equ pendingSaves
pairNew equ pairOld+128
pairKind equ pairNew+128
pairSource equ pairKind+1
copyDest equ pairSource+2
    assert copyDest+2 < pendingLimit
    assert ioPacket+5+2*(fmMax+7) <= fmName

pairRename:
    ld hl,(fmSource)
    ld (pairSource),hl
    dec hl
    ld a,(hl)
    or a
    jp z,pairPlain
    call fmHasSave
    ld (pairKind),a
    ld hl,(pairSource)
    call pairName
    jr nz,pairNoCart
    ; The cached association must still be the only matching save.
    call pairListed
    ld hl,pairKind
    cp (hl)
    jp nz,pairReject
    or a
    jr z,pairUnmatched
    call pairRemember
    jp nz,pairReject
    ld hl,fmName
    call pairName
    jp nz,pairReject
    call pairListed
    or a
    jp nz,pairReject
    call pairDestination
    call clearPanel
    ld a,(pairKind)
    cp 2
    ld hl,pairLocal
    jr nz,pairPrompt
    ld hl,pairShared
pairPrompt:
    call fmTitle
    ld hl,pairNew
    ld de,#02a0
    call fmShow
    ld hl,trYes
    call hintBar
    call waitUpper
    cp "Y"
    jp nz,toolsDraw
    call pairMove
    jr pairResult

pairUnmatched:
    call clearPanel
    ld hl,pairOnly
    call fmTitle
    ld hl,fmName
    ld de,#02a0
    call fmShow
    ld hl,trYes
    call hintBar
    call waitUpper
    cp "Y"
    jp nz,toolsDraw
pairNoCart:
    ; Even an unpaired file must not adopt somebody else's save.
    ld hl,fmName
    call pairName
    jr nz,pairPlain
    call pairListed
    or a
    jr nz,pairReject
pairPlain:
    call pairRenameFile
pairResult:
    jp z,trSelect
    call messagePanel
    call resetDirectory
    jp toolsRepaint
pairReject:
    ld hl,pairConflict
    jp toolsMessage

; Adapt a NUL-terminated path to saveName's sort-key interface.
pairName:
    dec hl
    dec hl
    dec hl
    jp saveName

; Finish local LS before opening the shared file. Bits 0/1 are local/shared.
pairListed:
    call saveListed
    and 1
    push af
    call sharedMark
    or a
    jr z,pairListedDone
    ld a,2
pairListedDone:
    pop bc
    or b
    ret
pairPrefix:
    ld a,(pairKind)
    cp 2
    ret nz
    jp sharedTarget
pairRemember:
    call pairPrefix
    call saveMetadata
    cp 8
    ret nz
    ld de,pairOld
    jr pairKeep
pairDestination:
    call pairPrefix
    ld de,pairNew
pairKeep:
    ld hl,saveTarget+4
    call copyString
    ld (de),a
    ret

pairRenameFile:
    ld hl,(pairSource)
    ld de,fmName
    call dlRename
    ld hl,fmFailed
    ret

; Move the CPR first. On a rejected second rename, restore its old path.
; Never try to erase a save, even if rollback itself fails.
pairMove:
    call pairRenameFile
    ret nz
    ld hl,pairOld
    ld de,pairNew
    call dlRename
    ret z
    ld hl,fmName
    ld de,(pairSource)
    call dlRename
    ld hl,pairSplit
    jr nz,pairFail
    ld hl,pairRestored
pairFail:
    or 1
    ret

pairTransfer:
    ld hl,clipPath
    ld (pairSource),hl
    ld hl,fmName
    call pairName
    jp nz,pairSingle
    ld a,(queueHead)
    call markSlot
    ld a,(hl)
    ld (pairKind),a
    ; Shared saves stay in /saves. Refuse a new local or shared conflict.
    call pairListed
    ld hl,pairKind
    ld b,(hl)
    res 0,b
    cp b
    jr nz,pairBlocked
    ld a,(hl)
    cp 1
    jp nz,pairSingle
    call pairDestination
    ld hl,clipPath
    call pairName
    jr nz,pairBlocked
    call pairRemember
    jr nz,pairBlocked
    ld a,(clipMode)
    cp "M"
    jr z,pairMove
    ; Reject an occupied CPR before creating a temporary save. The
    ; destination still uses CREATE_NEW, including after an OPEN error.
    ld hl,fmName
    ld a,#81
    call trOpen
    jr c,pairStage
    call handClose
    ld hl,fmFailed
    jp pairFail
pairStage:
    ; Copy the save to a new temporary file before publishing it. Never
    ; write a partial stream under the name that the game will load.
    ld hl,pairOld
    ld de,pairTemp
    call trCopy
    ret nz
    ; Reopen and verify 16 KiB before giving the new file a SAV name.
    ld hl,pairTemp
    ld a,#81
    call trOpen
    jr c,pairLeft
    call handSize
    call sizeMark
    push af
    call handClose
    pop bc
    jr nz,pairLeft
    ld a,b
    cp 8
    jr nz,pairLeft
    call pairSingle
    jr nz,pairLeft
    ld hl,pairTemp
    ld de,pairNew
    call dlRename
    ret z
pairLeft:
    ld hl,pairTempLeft
    jp pairFail
pairBlocked:
    ld hl,pairConflict
    jp pairFail
pairSingle:
    ld a,(clipMode)
    cp "M"
    jp z,pairRenameFile
    ld hl,clipPath
    ld de,fmName
    jp trCopy

pairOnly: db "NO SAV FOUND. RENAME CPR ONLY?",0
pairLocal: db "RENAME CPR AND LOCAL SAVE?",0
pairShared: db "RENAME SHARED SAV FOR ALL COPIES?",0
pairConflict: db "Check .CPR name and both SAV locations",0
pairRestored: db "SAV rename failed. CPR restored",0
pairSplit: db "Check SD: CPR rollback failed",0
pairTemp: db "M4PAIR.TMP",0
pairTempLeft: db "Save copy left as M4PAIR.TMP",0
