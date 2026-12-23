; Five sorted pages fit in the browser workspace on a 64K CPC. For a larger
; directory, scan again after the last retained key. Reuse these slots,
; never discard a tail of the directory just because the buffer filled.
sortSize equ 60
sortPool equ #4f00          ; 60 * 128 bytes, end #6d00 before RAM stub
sortAlias equ #3000         ; 60 * 32 bytes holding original 20-byte records
sortOrder equ #2a00         ; rank -> slot
scanOrder equ #2b00         ; same slots in physical READDIR order
sortValid equ #2c00
sortBase equ #2c01
sortCount equ #2c03
ordinal equ #2c04
pageOffset equ #2c06
sortInsert equ #2c07
sortSlot equ #2c08
sortQuery equ #2c09
sortExact equ #2c0d       ; follows pendingEnd
pivot equ #2d00
candidate equ #2800
ioPacket equ #2e80         ; 132 bytes including 128-byte WRITE payload
    assert sortPool + 128*sortSize <= ram_farcall_stub
    assert sortAlias + 32*sortSize <= #3800
    assert sortSize mod pageRows == 0

; The M4 returns aliases and long names via separate CAT and LS walks.
; Use the same directory/filter, and join records by ordinal before display.
requestStatus:
    call sortRequest
    ld a,(candidate+3)
    or a
    ret
sortRequest:
    ld de,candidate
    call requestM4Reply
    ld a,(candidate)
    cp 2
    ret
startScan:
    ld hl,#2503
    ld (ioPacket),hl
    ld hl,#0043
    ld (ioPacket+2),hl
    call sortRequest
    ld hl,0
    ld (ordinal),hl
    ld hl,#0602
    ld (ioPacket),hl
    ret

; A = slot. Each key is [16-bit directory ordinal, kind, name, zero].
slotKey:
    ld h,a
    ld l,0
    srl h
    rr l
    ld a,h
    add a,sortPool / 256
    ld h,a
    ret
slotAlias:
    ld l,a
    ld h,0
    repeat 5
        add hl,hl
    rend
    ld a,h
    add a,sortAlias / 256
    ld h,a
    ret
rankSlot:
    ld l,a
    ld h,sortOrder / 256
    ld a,(hl)
    ret
rankKey:
    call rankSlot
    jr slotKey

; Compare candidate against HL. Directories first, ASCII case folded.
; The ordinal breaks ties, including truncated or otherwise identical names.
compareKey:
    push bc
    push hl
    inc hl
    inc hl
    ld a,(candidate+2)
    cp (hl)
    jr nz,compared
    inc hl
    ld de,candidate+3
compareChar:
    ld a,(hl)
    call upperAscii
    ld b,a
    ld a,(de)
    call upperAscii
    cp b
    jr nz,compared
    inc hl
    inc de
    or a
    jr nz,compareChar
    pop hl
    ld e,(hl)
    inc hl
    ld d,(hl)
    ld hl,(candidate)
    or a
    sbc hl,de
    pop bc
    ret
compared:
    pop hl
    pop bc
    ret

; Binary insertion into the sorted slot numbers. When full, recycle
; only the largest retained entry. Deferred SAVs can arrive out of CAT order.
considerKey:
    ld hl,(sortBase)
    ld a,h
    or l
    jr z,findInsertion
    ld hl,pivot
    call compareKey
    ret c
    ret z
findInsertion:
    ld a,(sortCount)
    ld b,0
    ld c,a
bisect:
    ld a,b
    cp c
    jr z,insertHere
    add a,c
    srl a
    push af
    call rankKey
    call compareKey
    jr c,lowerHalf
    pop af
    inc a
    ld b,a
    jr bisect
lowerHalf:
    pop af
    ld c,a
    jr bisect
insertHere:
    cp sortSize
    ret nc
    ld (sortInsert),a
    ld a,(sortCount)
    cp sortSize
    jr c,newSlot
    ld a,(sortOrder+sortSize-1)
    ld (sortSlot),a
    ld hl,scanOrder
    ld bc,sortSize
    cpir
    ld a,c
    or a
    jr z,appendSlot
    ld d,h
    ld e,l
    dec de
    ldir
    jr appendSlot
newSlot:
    ld (sortSlot),a
    inc a
    ld (sortCount),a
appendSlot:
    ld a,(sortCount)
    dec a
    ld l,a
    ld h,scanOrder / 256
    ; Insert by physical ordinal for the CAT join. Normally this is
    ; just an append. An unpaired SAV can precede several other rows.
    push hl
    ld de,(candidate)
physicalInsert:
    ld a,l
    or a
    jr z,placePhysical
    dec l
    ld a,(hl)
    push hl
    push de
    call slotKey
    ld c,(hl)
    inc hl
    ld b,(hl)
    pop de
    pop hl
    ld a,d
    cp b
    jr c,shiftPhysical
    jr nz,afterPhysical
    ld a,e
    cp c
    jr nc,afterPhysical
shiftPhysical:
    ld a,(hl)
    inc l
    ld (hl),a
    dec l
    jr physicalInsert
afterPhysical:
    inc l
placePhysical:
    ld a,(sortSlot)
    ld (hl),a
    pop hl
    ld h,sortOrder / 256
    ld d,h
    ld e,l
    ld a,(sortInsert)
    ld c,a
    ld a,l
    sub c
    jr z,saveSlot
    ld c,a
    ld b,0
    dec hl
    lddr
saveSlot:
    ld a,(sortSlot)
    ld (de),a
    call slotKey
    ex de,hl
    ld hl,candidate
    ld bc,128
    ldir
    ret

firstGroup:
    ld hl,0
    ld (sortBase),hl
    jr readGroup
nextGroup:
    ld a,sortSize-1
    call rankKey
    ld de,pivot
    ld bc,128
    ldir
    ld hl,(sortBase)
    ld de,sortSize
    add hl,de
    ld (sortBase),hl
readGroup:
    xor a
    ld (folderHasSaves),a
    ld (sortValid),a
    ld (sortCount),a
    ld hl,0
    ld (entryCount),hl
    ld hl,pendingSaves
    ld (pendingEnd),hl
    call startLongScan
readLong:
    call sortRequest
    jr z,longDone
    ld hl,(ordinal)
    ld (candidate),hl
    inc hl
    ld (ordinal),hl
    ld a,(candidate+3)
    cp ">"
    ld a,1
    jr nz,haveKind
    ld hl,candidate+4
    ld de,candidate+3
    ld bc,119
    ldir
    xor a
haveKind:
    ld (candidate+2),a
    ld a,(candidate+122)
    ld (candidate+123),a   ; retain byte 120 to detect clipped CPR names
    xor a
    ld (candidate+122),a
    call processKey
    jr readLong
longDone:
    call flushSaves
    call startScan
    ld ix,scanOrder
    ld a,(sortCount)
    or a
    jr z,aliasesDone
    ld b,a
nextAlias:
    push bc
    ld a,(ix+0)
    call slotKey
    ld c,(hl)
    inc hl
    ld b,(hl)
scanAlias:
    call sortRequest
    jr z,shortScan
    ld hl,(ordinal)
    inc hl
    ld (ordinal),hl
    dec hl
    or a
    sbc hl,bc
    jr nz,scanAlias
    ld a,(ix+0)
    call slotAlias
    push ix
    call parseAlias
    pop ix
    inc ix
    pop bc
    djnz nextAlias
aliasesDone:
    call indexListedSaves
    ld a,1
    ld (sortValid),a
    ret
shortScan:
    ; Directory changed during enumeration. Avoid showing unmatched aliases.
    pop bc
    xor a
    ld (sortCount),a
    ld hl,0
    ld (entryCount),hl
    ret

; Seeking backward beyond the current group restarts from the first key.
; Only previously unseen CPRs need a metadata check within the cache.
sortedPage:
    ld a,(sortValid)
    or a
    jr z,restartGroup
    ld hl,(firstEntry)
    ld de,(sortBase)
    or a
    sbc hl,de
    jr nc,seekPage
restartGroup:
    call firstGroup
seekPage:
    ld hl,(firstEntry)
    ld de,(sortBase)
    or a
    sbc hl,de
    ld a,h
    or a
    jr nz,seekNext
    ld a,(sortCount)
    cp l
    jr z,seekNext
    jr nc,foundPage
seekNext:
    ld a,(sortCount)
    cp sortSize
    jr nz,stalePage
    call nextGroup
    jr seekPage
stalePage:
    ; Empty directory or a saved location that disappeared.
    ld hl,0
    ld (selectedRow),hl
    ld (firstEntry),hl
    ld hl,(sortBase)
    ld a,h
    or l
    call nz,firstGroup
    ld hl,0
foundPage:
    ld a,l
    ld (pageOffset),a
    ld c,a
    ld a,(sortCount)
    sub c
    ret z
    cp pageRows
    jr c,pageLength
    ld a,pageRows
pageLength:
    ld b,a
    ld de,launchRows
copyAlias:
    push bc
    ld a,c
    call rankSlot
    call slotAlias
    ld bc,20
    ldir
    pop bc
    inc c
    djnz copyAlias
    jp clampRow
pageName:
    ld b,a
    ld a,(pageOffset)
    add a,b
    call rankKey
    inc hl
    inc hl
    inc hl
    ret

; Search the same sorted sequence as the screen. Also accept old 8.3
; prefixes for keyboard search and returning from a pre-existing path.
sortedSearch:
    xor a
    jr searchMode
sortedExact:
    ld a,1
searchMode:
    ld (sortExact),a
    ld (sortQuery),ix
    ld hl,(sortBase)
    ld a,(sortValid)
    or a
    jr z,searchStart
    ld a,h
    or l
    jr z,searchGroup
searchStart:
    call firstGroup
searchGroup:
    xor a
searchRank:
    ld c,a
    ld a,(sortCount)
    cp c
    jr z,searchMore
    ld a,c
    push bc
    call rankKey
    inc hl
    inc hl
    inc hl
    ld de,(sortQuery)
    ; A completed download must match the whole long name, never an
    ; alias or a longer file with the same prefix.
    call comparePrefix
    pop bc
    ld a,(sortExact)
    jr nz,searchAlias
    or a
    jr z,searchHit
    ld a,(hl)
    or a
    jr z,searchHit
    jr searchSkip
searchAlias:
    or a
    jr nz,searchSkip
    push bc
    ld a,c
    call rankSlot
    call slotAlias
    ld de,(sortQuery)
    call comparePrefix
    pop bc
    jr z,searchHit
searchSkip:
    ld a,c
    inc a
    jr searchRank
searchMore:
    cp sortSize
    jr nz,searchMiss
    ld hl,(sortBase)
    ld de,sortSize
    add hl,de
    ld de,(entryCount)
    or a
    sbc hl,de
    jr nc,searchMiss
    call nextGroup
    jr searchGroup
searchMiss:
    xor a
    inc a
    ret
searchHit:
    ld hl,(sortBase)
    ld b,0
    add hl,bc
    ld b,h
    ld c,l
    xor a
    ret

; The whole short-name reply is already in candidate and M4FE is selected.
; Fill the 20-byte launch record directly, including flags on recycled slots.
; HL = slot, IX and BC saved by caller. CAT supplies 16 bytes after optional >.
parseAlias:
    push hl
    pop ix
    ex de,hl
    ld hl,candidate+3
    ld a,(hl)
    cp ">"
    ld a,0
    jr nz,copyAliasRecord
    inc hl
    inc a
copyAliasRecord:
    ld bc,16
    ldir
    ld (ix+16),b
    ld (ix+17),a
    ld (ix+18),b
    ld (ix+19),b
    ld (ix+21),b            ; exact SAV name seen in this group
    ld (ix+20),#ff          ; save status not probed yet
    or a
    jr nz,padAlias
    ; AMSDOS attribute bits live in the extension. Keep the system flag.
    ld a,(ix+10)
    rlca
    and 1
    ld (ix+18),a
    res 7,(ix+9)
    res 7,(ix+10)
    res 7,(ix+11)
    ld (ix+12),b
    ld de,aliasTypes
aliasType:
    push ix
    pop hl
    ld bc,9
    add hl,bc
    push de
    call comparePrefix
    pop de
    jr z,aliasMatched
    ld hl,5
    add hl,de
    ex de,hl
    ld a,(de)
    or a
    jr nz,aliasType
    jr padAlias
aliasMatched:
    ld hl,4
    add hl,de
    ld a,(hl)
    cp 3
    jr nz,aliasImage
    ld (ix+17),2           ; DSK
    jr padAlias
aliasImage:
    ld (ix+19),a           ; 1 = SNA, 2 = CPR
padAlias:
    push ix
    pop hl
    ld b,16
aliasEnd:
    ld a,(hl)
    or a
    jr z,aliasSpaces
    inc hl
    djnz aliasEnd
    ret
aliasSpaces:
    ex de,hl
    ld a," "
    jp fillBytes
aliasTypes:
    db "DSK",0,3,"SNA",0,1,"CPR",0,2,0

; Match a zero-terminated DE against HL. Leave HL on the first unmatched byte.
comparePrefix:
    ld a,(de)
    or a
    ret z
    call upperAscii
    ld b,a
    ld a,(hl)
    call upperAscii
    cp b
    ret nz
    inc hl
    inc de
    jr comparePrefix
