; 32 independent records below the CAS buffer. Never hold pointers into
; the rotating sort cache. Byte 0 records save pairing, then the raw name.
markBase equ #1000
markLimit equ 32
markCount equ #70fa
queueHead equ markCount+1
    assert markBase+markLimit*128 <= #2000
    assert queueHead < #7100
markSlot:
    ld l,0
    add a,markBase >> 7
    srl a
    rr l
    ld h,a
    ret

; A = row. Z and HL = matching slot, NZ if absent or already staged.
findMark:
    ld c,a
    ld a,(clipMode)
    or a
    ret nz
    ld a,(markCount)
    or a
    jr z,markAbsent
    ld a,c
    call pageName
    ld de,markBase
    ld a,(markCount)
markScan:
    push af
    push hl
    push de
    inc de
    call comparePrefix
    jr nz,markMiss
    ld a,(hl)
    or a
    jr z,markFound
markMiss:
    pop hl
    ld de,128
    add hl,de
    ex de,hl
    pop hl
    pop af
    dec a
    jr nz,markScan
markAbsent:
    or 1
    ret
markFound:
    pop hl
    pop de
    pop bc
    ret

paintTick:
    push de
    ld a,(paintIndex)
    call findMark
    pop de
    ret nz
    push de
    ld d,4
    ld hl,tickText
    ld bc,goldText
    ld a,(highlight)
    or a
    jr z,tickReady
    ld bc,onGold
tickReady:
    call textAt
    pop de
    ret
tickText: db 31,0

markBanner:
    ld l,a
    ld h,0
    ld de,numberText
    call hl_to_decimal
    xor a
    ld (de),a
    ld a,(clipMode)
    or a
    ld hl,markedLabel
    jr z,markCaption
    ld hl,copyLabel
    cp "C"
    jr z,markCaption
    ld hl,moveLabel
markCaption:
    ld de,#2c04
    call paint_onCyan
    ld de,#3a04
    ld hl,numberText
    jp paint_onCyan
markedLabel: db "Marked",0
copyLabel: db "Copy",0
moveLabel: db "Move",0

toggleMark:
    ld a,(clipMode)
    or a
    ld hl,markArmed
    jp nz,show_message_wait
    ld hl,#4901
    call fmSystem
    jp z,fmProtected
    ld a,(selectedRow)
    call findMark
    jr nz,addMark
    ; Close the gap, keeping the user's order for batch operations.
    push hl
    ld hl,markCount
    dec (hl)
    pop de
    ld a,b
    dec a
    jr z,markChanged
    ld b,a
    ld c,0
    srl b
    rr c
    ld hl,128
    add hl,de
    ldir
    jr markChanged
addMark:
    call appendMark
    jp c,show_message_wait
markChanged:
    call pageBanner
    ld a,1
    ld (highlight),a
    ld a,(selectedRow)
    call paintLine
    jp browserLoop

appendMark:
    ld a,(markCount)
    cp markLimit
    ld hl,markFull
    jr nc,badMark
    ld a,(selectedRow)
    call pageName
    ld (fmSource),hl
    dec hl
    ld a,(hl)
    or a
    ld hl,markFiles
    jr z,badMark
    ld hl,(fmSource)
    call fmValidate
    ld hl,fmBad
    ret c
    call fmHasSave
    push af
    ld hl,markCount
    ld a,(hl)
    inc (hl)
    call markSlot
    pop af
    ld (hl),a
    ; Byte 127 is beyond the validated 96-character name.
    push hl
    call libEligible
    pop ix
    ld (ix+127),0
    jr nz,markTypeSet
    inc (ix+127)
markTypeSet:
    push ix
    pop hl
    inc hl
    ex de,hl
    ld hl,(fmSource)
    call copyString
    ld (de),a
    ret
badMark:
    scf
    ret
markFull: db "32 files marked. Unmark one first",0
markFiles: db "Only files can be marked",0
markArmed: db "Paste first or clear with M then X",0

; Stage all additions in libData, then store once. Reverse traversal keeps
; the new entries in marking order above the existing list.
favouriteMarks:
    xor a
    ld (libPage),a
    ld (fmLen),a             ; number of new entries
    call libLoadForEdit
    ld hl,libBad
    jp nz,show_message_wait
    ld a,(markCount)
    ld (libCount),a
favNext:
    ld hl,libCount
    dec (hl)
    ld a,(hl)
    call markSlot
    push hl
    pop ix
    ld a,(ix+127)
    or a
    ld hl,libOnly
    jp z,show_message_wait
    inc ix
    call libMakePath
    jp c,show_message_wait
    call libFind
    jr z,favSkip
    ld a,(libRow)
    cp 8
    ld hl,favNoRoom
    jp z,show_message_wait
    call libPrepend
    ld hl,fmLen
    inc (hl)
favSkip:
    ld a,(libCount)
    or a
    jr nz,favNext
    ld a,(fmLen)
    or a
    ld hl,favAlready
    jr z,favDone
    call libStore
    ld hl,libBad
    jp nz,show_message_wait
    ld hl,favSaved
favDone:
    xor a
    ld (markCount),a
    call messagePanel
    jp drawDirectory
favSaved: db "Marked files saved to Favourites",0
favAlready: db "All already in Favourites",0
favNoRoom: db "Not enough favourite slots. None added",0
