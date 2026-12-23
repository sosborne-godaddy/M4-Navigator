; DSK to disc. The browser rebuilds its cache after a transfer.
discFormat equ discOptionsBase
discVerify equ discFormat+1
discDrive equ discVerify+1
discTrack equ discDrive+1       ; DE = track, drive
discTracksTotal equ discTrack+1
discExtended equ discTracksTotal+1
discLimit equ discExtended+1
discStride equ discLimit+1
savedGeometry equ discStride+1

trackHeader equ #2800
discHeader equ #2900
sectorPage equ #2a00           ; indexed by sector ID, zero means absent
sectorCode equ #2b00
readback equ #3000
trackData equ #4f00
trackEnd equ #6e00
trackIds equ trackHeader+24
sectorCount equ trackHeader+21
    assert readback+4096 <= #4000
    assert trackEnd <= #6e42
    assert sectorCode == sectorPage+256
    assert (discHeader & 255) == 0
    assert savedGeometry+22 <= #4e60

transferDisk:
    ld a,3
    call TXT_STR_SELECT
    call clearDialog
    call dir_entry_addr
    ld de,17
    add hl,de
    ld a,(hl)
    cp 2
    ld hl,notDiskText
    jp nz,show_message_wait
    ld a,(#bc78)
    cp #a4
    ld hl,sdModeText
    jp nz,show_message_wait
    ld hl,ram_nm_cpm
    call KL_FIND_COMMAND
    jr c,openDiskImage
discRomMissing:
    ld hl,amsdosMissingText
    jp show_message_wait
openDiskImage:
    ld a,c
    ld (var_rom_cpm),a
    call openAlias
    ld hl,diskOpenText
    jp nc,show_message_wait
    ld de,discHeader
    call ramRead256
    jp nc,diskShortRead
    ld hl,discHeader
    ld de,dlStandard
    ld b,8
    call equalBlock
    ld a,0
    jr z,discStandard
    ld hl,discHeader
    ld de,dlExt
    ld b,16
    call equalBlock
    jr nz,invalidDisk
    ld a,1
    jr discGeometry
invalidDisk:
    ld hl,invalidText
    jp diskResult
discStandard:
    ld a,(discHeader+#32)
    or a
    jr nz,invalidDisk
discGeometry:
    ld (discExtended),a
    ld hl,(discHeader+#30)
    dec h                       ; single-sided BIOS path
    jr nz,invalidDisk
    ld a,l
    dec a
    cp 204                      ; available entries at #34..#ff
    jr nc,invalidDisk
    inc a
    ld (discTracksTotal),a
    jp diskOptions

    include "disc-panel.asm"
diskOptionKey:
    call waitUpper
    cp "E"
    jr z,closeDiskImage
    cp "S"
    jr z,startTransfer
    ld hl,discFormat
    cp "F"
    jr z,toggleOption
    inc hl
    cp "V"
    jr z,toggleOption
    inc hl
    cp "D"
    jr nz,diskOptionKey
toggleOption:
    ld a,(hl)
    xor 1
    ld (hl),a
    jp drawDiskOptions

; One 64-byte parameter block per drive. Keep its original geometry
; throughout the operation, including all failure paths after S.
driveTable:
    ld hl,(#be42)
    ld a,(discDrive)
    or a
    ret z
    ld de,64
    add hl,de
    ret
startTransfer:
    call driveTable
    ld de,savedGeometry
    ld bc,22
    ldir
    call diskBeginProgress
    xor a
    ld (discTrack),a
    call copyDisc
    push hl
    call driveTable
    ex de,hl
    ld hl,savedGeometry
    ld bc,22
    ldir
    pop hl
    jr diskResult
diskShortRead:
    ld hl,diskShortText
diskResult:
    call messagePanel
closeDiskImage:
    call CAS_IN_CLOSE
    xor a
    ld (sortValid),a
    jp repaintBrowser

; Return the result text in HL. No drive operation until the complete
; current track has been read, bounds checked and indexed.
copyDisc:
    ld a,(discTrack)
    inc a                       ; display the track being attempted
    call diskProgress
    ld a,(discExtended)
    or a
    ld a,(discHeader+#33)
    jr z,trackLength
    ld a,(discTrack)
    add a,#34
    ld l,a
    ld h,discHeader / 256
    ld a,(hl)
trackLength:
    sub 2                       ; header plus at least one data page
    cp (trackEnd-trackData)/256
    jr nc,badTrack
    add a,trackData/256+1
    ld (discLimit),a
    ld de,trackHeader
    call ramRead256
    jr nc,shortTrack
    call indexTrack
    jr nc,badTrack
    ld de,trackData
readTrackPage:
    call ramRead256
    jr nc,shortTrack
    ld a,(discLimit)
    cp d
    jr nz,readTrackPage

    call driveTable
    push hl
    pop ix
    ld a,(trackIds+2)
    ld (ix+15),a
    ld a,(sectorCount)
    ld (ix+16),a
    ld hl,(trackHeader+22)
    ld (ix+18),l
    ld (ix+19),h
    ld a,(discFormat)
    or a
    jr z,writeTrack
    ld a,(trackHeader+20)
    call configureSize
    ld de,(discDrive)
    ld hl,formatIds
    call ramFormatTrack
    jr nc,driveFailure
writeTrack:
    xor a
    call transferSectors
    jr nc,driveFailure
    ld a,(discVerify)
    or a
    jr z,trackDone
    call transferSectors
    ld hl,verifyErrorText
    ret nc
trackDone:
    ld hl,discTrack
    inc (hl)
    ld a,(discTracksTotal)
    cp (hl)
    jp nz,copyDisc
    ld hl,transferOkText
    ret
driveFailure:
    ld hl,driveErrorText
    ret
shortTrack:
    ld hl,diskShortText
    ret
badTrack:
    ld hl,invalidText
    ret

; N=1..5 gives 256..4096 bytes. Reject other values before using N
; to shift. No count can wrap and trigger a 256-iteration DJNZ.
sectorPages:
    dec a
    cp 5
    ret nc
    push bc
    ld b,a
    inc b
    ld a,#80
pagePower:
    rlca
    djnz pagePower
    pop bc
    scf
    ret
indexTrack:
    ld hl,trackHeader
    ld de,trackMagic
    ld b,12
    call equalBlock
    jr z,trackSignatureOK
trackRejected:
    or a
    ret
trackSignatureOK:
    ; XOR and OR clear carry on every rejected field.
    ld hl,(trackHeader+16)
    ld a,(discTrack)
    xor l
    or h
    ret nz
    ld a,(sectorCount)
    dec a
    cp maxTrackIds
    ret nc
    ld a,(trackHeader+20)
    call sectorPages
    ret nc
    ld (discStride),a
    xor a
    ld de,sectorPage
    ld b,0                      ; clear all 256 sector IDs
    call fillBytes
    ld ix,trackIds
    ld de,formatIds
    ld a,(sectorCount)
    ld b,a
    ld c,trackData / 256
indexSector:
    ld a,(discTrack)
    xor (ix+0)
    or (ix+1)
    or (ix+4)
    or (ix+5)
    ret nz
    ld l,(ix+2)
    ld h,sectorPage / 256
    ld a,(hl)
    or a
    ret nz                       ; duplicate ID
    ld (hl),c
    inc h
    ld a,(ix+3)
    ld (hl),a
    call sectorPages
    ret nc
    ld h,a
    ld a,(discExtended)
    or a
    jr z,standardStride
    ld a,(ix+6)
    or a
    ret nz
    ld a,(ix+7)
    cp h
    jr nz,trackRejected
    jr advanceSector
standardStride:
    ld a,(discStride)
    cp h
    jr c,trackRejected
advanceSector:
    add a,c
    ld c,a
    ld a,(discLimit)
    cp c
    jr c,trackRejected
    push ix
    pop hl
    push bc
    ld bc,4
    ldir
    ld bc,8
    add ix,bc
    pop bc
    djnz indexSector
    ld a,(discLimit)
    xor c
    ret nz
    scf
    ret

; Drive block size, records per sector, and records per track.
configureSize:
    ld (ix+20),a
    call sectorPages
    add a,a
    ld (ix+21),a
    ld b,a
    ld a,(sectorCount)
    ld c,a
    xor a
countRecords:
    add a,c
    djnz countRecords
    ld (ix+0),a
    ret

; A=0 writes the track. A=1 reads each sector into separate scratch
; and compares every byte against the retained source. Walk all 256 IDs.
transferSectors:
    ld b,a
    ld c,0
nextId:
    ld h,sectorPage / 256
    ld l,c
    ld a,(hl)
    or a
    jr z,skipId
    push bc
    push af
    inc h
    ld a,(hl)
    call configureSize
    pop af
    ld h,a
    ld l,0
    pop bc
    ld de,(discDrive)
    push bc
    ld a,b
    or a
    jr nz,verifySector
    call ramWriteSector
    jr sectorDone
verifySector:
    push hl
    ld hl,readback
    call ramReadSector
    pop hl
    jr nc,sectorDone
    ld de,readback
    ld a,(ix+21)
    rrca
    ld b,a
comparePage:
    ld a,(de)
    cp (hl)
    jr nz,mismatch
    inc de
    inc hl
    ld a,l
    or a
    jr nz,comparePage
    djnz comparePage
    scf
    jr sectorDone
mismatch:
    or a
sectorDone:
    pop bc
    ret nc
skipId:
    inc c
    jr nz,nextId
    scf
    ret

trackMagic: db "Track-Info",13,10
notDiskText: db "Select a DSK image to transfer",0
diskOpenText: db "Cannot open the DSK image",0
amsdosMissingText: db "Disc ROM unavailable",0
sdModeText: db "Switch the M4 to SD mode",0
driveErrorText: db "Drive failed to format or write",0
verifyErrorText: db "Disc read or comparison failed",0
transferOkText: db "Disc written successfully",0
diskShortText: db "DSK read failed or incomplete",0
invalidText: db "Invalid or unsupported DSK layout",0
