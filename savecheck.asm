; Read-only save detection. The sorted slot binds the
; original launch record to its unmodified LS name across all five pages.
; +20 (icon) and +21 (0 absent, 1 local, 2 shared) are private to the cache.
paintSaveMark:
    push de
    ld a,(paintIndex)
    ld b,a
    ld a,(pageOffset)
    add a,b
    ld (saveRank),a
    call rankSlot
    push af
    call slotAlias
    ld de,20
    add hl,de
    pop af
    ld b,a
    ld a,(hl)
    cp #ff
    jr nz,markReady
    push hl
    dec hl
    ld a,(hl)
    cp 2                 ; same CPR flag used by the launcher
    ld a,0
    jr nz,cacheMark
    ld a,b
    call slotKey
    call probeSave
cacheMark:
    pop hl
    ld (hl),a
markReady:
    pop de
    or a
    ret z
    ld hl,markText
    ld (hl),a
    inc hl
    ld (hl),0
    dec hl
    ld d,69
    ld a,(highlight)
    or a
    ld bc,goldText
    jp z,textAt
    jp paint_onGold

markText equ #2c10
; On M4 2.0.8 FSTAT uses the same scratch area as READDIR's open
; directory. Never resume a READDIR cursor after a metadata request.
; Queue 16 complete LS keys between folder history and the path buffer.
pendingSaves equ #4100
pendingLimit equ #4900
pendingEnd equ #2c0b
    assert history+256 <= pendingSaves
    assert pendingEnd+2 <= markText
    assert ioPacket+132 <= sortAlias
cprSuffix: db "CPR"
savSuffix: db "SAV"

startLongScan:
    call startScan
longReplies:
    ld a,3
    ld (ioPacket),a
    ld a,120
    ld (ioPacket+3),a
    ret

sharedPattern: db "/saves/"
sharedFolder: db "/saves",0

; Prefix the validated OPEN packet once. Preserve the whole ASCIIZ name.
sharedTarget:
    ld hl,saveTarget
    ld a,(hl)
    add a,7
    ld (hl),a
    ld hl,saveTarget+123
    ld de,saveTarget+130
    ld bc,120
    lddr
    ld hl,sharedPattern
    ld de,saveTarget+4
    ld c,7
    ldir
    ret

listedCartName:
    ld hl,candidate
    ld de,savSuffix
    ld bc,cprSuffix
    jp partnerName
processKey:
    ld a,(candidate+2)
    dec a
    jr nz,visibleKey
    call listedCartName
    jr nz,visibleKey
    ld a,1
    ld (folderHasSaves),a
    ld hl,candidate
    ld de,(pendingEnd)
    ld bc,128
    ldir
    ld (pendingEnd),de
    ld a,d
    cp pendingLimit / 256
    ret c

    ; Full batch. Invalidate the old cursor, resolve saves and restart
    ; at the same physical position. Do not count the replayed entries.
    ld hl,(ordinal)
    push hl
    call startScan
    call flushSaves
    call startLongScan
    pop bc
    ld (ordinal),bc
replayRows:
    call sortRequest
    ret z
    dec bc
    ld a,b
    or c
    jr nz,replayRows
    ret

visibleKey:
    ld hl,(entryCount)
    inc hl
    ld (entryCount),hl
    jp considerKey

flushSaves:
    ld hl,pendingSaves
nextPending:
    ld de,(pendingEnd)
    ld a,h
    cp d
    jr nz,checkPending
    ld a,l
    cp e
    jr z,pendingDone
checkPending:
    push hl
    ld de,savSuffix
    ld bc,cprSuffix
    call partnerName
    call statPartner
    pop hl
    cp 8
    jr z,pairedSave
    ld de,candidate
    ld bc,128
    ldir
    push hl
    call visibleKey
    pop hl
    jr nextPending
pairedSave:
    ld bc,128
    add hl,bc
    jr nextPending
pendingDone:
    ld hl,pendingSaves
    ld (pendingEnd),hl
    ret

; HL key, DE expected suffix, BC replacement. Build an exclusive OPEN
; packet for later use, but issue no writes while browsing.
partnerName:
    push bc
    push de
    inc hl
    inc hl
    inc hl
    ld de,saveTarget+4
    ld b,120
copyStem:
    ld a,(hl)
    ld (de),a
    or a
    jr z,stemEnd
    inc hl
    inc de
    djnz copyStem
badStem:
    pop de
    pop bc
    xor a
    inc a
    ret
stemEnd:
    ld a,b
    cp 1
    jr nz,checkSuffix
    inc hl
    ld a,(hl)
    or a
    jr nz,badStem
checkSuffix:
    ld a,120
    sub b
    cp 5
    jr c,badStem
    add a,4
    ld (saveTarget),a
    ld hl,-4
    add hl,de
    pop de
    pop bc
    ld a,(hl)
    cp "."
    ret nz
    inc hl
    push bc
    push hl
    ld b,3
suffixChar:
    ld a,(hl)
    call upperAscii
    ld c,a
    ld a,(de)
    cp c
    jr nz,suffixDone
    inc de
    inc hl
    djnz suffixChar
suffixDone:
    pop de
    pop hl
    ret nz
    ld bc,3
    ldir
    ld hl,#4301
    ld (saveTarget+1),hl
    ld a,#86
    ld (saveTarget+3),a
    xor a
    ret

; 8 = found, 0 = absent, ? = ambiguous or failed.
statPartner:
    ld a,(saveTarget)
    dec a
    ld (ioPacket),a
    sub 2
    ld c,a
    ld b,0
    ld hl,#4316
    ld (ioPacket+1),hl
    ld hl,saveTarget+4
    ld de,ioPacket+3
    ldir
    call sortRequest
    ld a,(candidate+3)
    cp 4
    jr z,absent
    cp #ff                ; real 2.0.8 reports a generic stat failure
    jr z,absent           ; only CREATE_NEW can establish absence
    or a
    jp nz,unknownSave
    ld a,(candidate+12)
    and #10
    jp nz,unknownSave
    ; Only names fitting 8.3 could resolve via another file's alias.
    ld a,(saveTarget)
    cp 17
    jr nc,partnerFound
    ld hl,candidate+26
    ld a,(hl)
    or a
    jr nz,comparePartner
    ld hl,candidate+13
comparePartner:
    ld de,saveTarget+4
partnerChar:
    ld a,(hl)
    call upperAscii
    ld b,a
    ld a,(de)
    call upperAscii
    cp b
    jp nz,unknownSave
    inc hl
    inc de
    or a
    jr nz,partnerChar
partnerFound:
    ld a,8
    ret
absent:
    xor a
    ret

; Build the target before any new directory walk. A clipped CPR is never
; eligible for creation. No FSTAT is needed for marks in a save-free folder.
saveName:
    ld de,cprSuffix
    ld bc,savSuffix
    jp partnerName
probeSave:
    call saveName
    jp nz,unknownSave
    ld a,(saveRank)
    call rankSlot
    call slotAlias
    ld de,21
    add hl,de
    push hl
    call sharedMark
    pop hl
    or a
    jr z,checkLocalMark
    ld (hl),2
    ret
checkLocalMark:
    ld a,(hl)
    or a
    ret z
    jp saveMetadata

; Only index local entries. Probe shared files when each CPR first appears.
indexListedSaves:
    ld a,(sortCount)
    or a
    ret z
    ld a,(folderHasSaves)
    or a
    ret z
    call startLongScan
nextListedSave:
    call sortRequest
    ret z
    ld a,(candidate+3)
    cp ">"
    jr z,nextListedSave
    xor a
    ld (candidate+123),a    ; no cached truncation flag in a raw LS reply
    call listedCartName
    jr nz,nextListedSave
    ld a,(sortCount)
findSaveSlot:
    dec a
    push af
    call slotKey
    inc hl
    inc hl
    inc hl
    ld de,saveTarget+4
    call comparePrefix
    jr nz,skipSaveSlot
    ld a,(hl)
    or a
    jr nz,skipSaveSlot
    pop af
    call slotAlias
    ld de,21
    add hl,de
    ld (hl),1
    jr nextListedSave
skipSaveSlot:
    pop af
    jr nz,findSaveSlot
    jr nextListedSave

; Verify local names with a fresh LS, independent of cached marks and FSTAT.
; Finish the entire scan before any metadata call (shared M4 workspace).
; A missed entry still cannot be overwritten: creation uses #86 exclusively.
saveListed:
    call startLongScan
    ld b,0
saveListNext:
    call sortRequest
    ld a,b
    ret z
    push bc
    ld de,saveTarget+4
    call matchListedName
    pop bc
    jr nz,saveListNext
    ld b,#ff
    jr saveListNext

; Build the absolute read-only OPEN directly in ioPacket. Keep saveTarget
; intact for a legacy local save or exclusive creation. No DIRSET wildcard.
sharedMark:
    ld a,(saveTarget)
    add a,7
    ld (ioPacket),a
    ld hl,#4301
    ld (ioPacket+1),hl
    ld a,#81
    ld (ioPacket+3),a
    ld hl,sharedPattern
    ld de,ioPacket+4
    ld bc,7
    ldir
    ld a,(saveTarget)
    sub 3
    ld c,a
    ld hl,saveTarget+4
    ldir
    call sendOpen
    jr nc,openedMetadata
    ld a,(candidate+4)
    cp 4                    ; file missing
    jp z,absent
    cp 5                    ; /saves missing
    jp z,absent
    cp #ff                  ; generic failure on M4 2.0.8
    jp z,absent
    jr unknownSave

saveMetadata:
    ; The exact SAV was listed and the directory walk has finished.
    ; Use the same handle-based size check as launch. Override the
    ; exclusive-create template in the RAM packet with read-only #81.
    ld hl,saveTarget
    ld a,#81
    call openWithMode
    jr c,unknownSave
openedMetadata:
    call handSize
    call sizeMark
    push af
    call handClose
    jr nz,markCloseFailed
    pop af
    ret
markCloseFailed:
    pop af
unknownSave:
    ld a,"?"
    ret

; The two command bytes count towards the reply length. Only issue
; a size warning when FSIZE actually returned a complete size.
sizeMark:
    ld a,(candidate)
    cp 6
    jr nz,unknownSave
    ld a,(candidate+4)
    xor #40
    ld hl,candidate+3
    or (hl)
    ld hl,candidate+5
    or (hl)
    inc hl
    or (hl)
    ld a,"!"
    ret nz
    ld a,8
    ret

saveRank equ #2c12
saveTarget equ #2900
    assert saveTarget+131 <= sortOrder
folderHasSaves equ #2c1c
