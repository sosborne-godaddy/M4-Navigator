; M4FE Enhanced save handoff. Supports a bank-zero declaration and
; variable-length records alongside legacy MRX4. No CTR or CTRUP override.
cartOpen equ #2c40
    assert folderHasSaves < cartOpen
activeFd equ #2c60
scoreRecord equ #2c61
contract equ #7000          ; dedicated handoff space, never executable
contractSize equ 11+128
    assert formatIds+formatIdBytes <= contract
    assert contract+contractSize == #708b
v1Info equ #2ce1            ; length and four-byte game ID
    assert scoreRecord+128 <= v1Info
    assert v1Info+5 <= pivot

fullFlag equ v1Info+5
prepareHandoff:
    xor a
    ld (fullFlag),a
    ; Other cartridges follow the existing two RSX calls with no update FD.
    ld a,(selectedRow)
    ld b,a
    ld a,(pageOffset)
    add a,b
    ld (saveRank),a
    ; Check the v1 marker or the legacy MRX4 consumer code in bank 4. It is
    ; illegal to infer support just from .CPR and .SAV sharing a stem.
    call dir_entry_addr
    ld de,cartOpen+1
    call packAlias
    inc a
    ld (cartOpen),a
    ld hl,#4301
    ld (cartOpen+1),hl
    ld a,1
    ld (cartOpen+3),a
    ld hl,cartOpen
    call openPacket
    jp c,cartError
    xor a
    ld (v1Info),a
    ld a,20
    call handRead
    jp nz,plainClose
    ld hl,bankHeader
    ld de,candidate+12
    ld b,12
    call equalBlock
    jp nz,plainClose
    ld hl,#4004
    ld de,0
    call handSeek
    jp nz,plainClose
    ld a,16
    call handRead
    jp nz,plainClose
    ld hl,v1Magic
    ld de,candidate+4
    ld b,6
    call equalBlock
    jr nz,legacyCheck
    inc hl
    ld a,(candidate+10)
    cp 1
    jr z,normalLength
    cp 2
    jr nz,plainClose
    ld a,(candidate+11)
    cp 128
    jp nz,plainClose
    ld (fullFlag),a
normalLength:
    ld de,candidate+16
    ld b,4
    call equalBlock
    jr nz,plainClose
    ld hl,candidate+11
    ld a,(hl)
    sub 16
    cp 113
    jr nc,plainClose
    ld de,v1Info
    ld bc,5
    ldir
    jr closeCompatible
legacyCheck:
    call handSize
    ld hl,(candidate+3)
    ld de,#010c
    or a
    sbc hl,de
    jr nz,plainClose
    ld hl,(candidate+5)
    ld de,8
    or a
    sbc hl,de
    jr nz,plainClose
    ld hl,#3041
    ld de,1
    call handSeek
    jr nz,plainClose
    ld a,signatureEnd-signature
    call handRead
    jr nz,plainClose
    ld hl,signature
    ld de,candidate+4
    ld b,signatureEnd-signature
    call equalBlock
    jr nz,plainClose
closeCompatible:
    call handClose
    jp nz,cartError
    jr compatible
plainClose:
    call handClose
    jp nz,cartError
    jp plainCart

compatible:
    ; Re-resolve the selected CPR, even if a different row was drawn last.
    ld a,(saveRank)
    call rankKey
    call saveName
    jp nz,saveError
    call sharedMark
    or a
    jr z,tryLocalSave
    call sharedTarget
    jr verifyListedSave
tryLocalSave:
    call saveListed
    or a
    jr nz,verifyListedSave
    ; MKDIR can report an existing directory. Only exclusive OPEN may
    ; create a save, and it must succeed at the requested absolute path.
    ld hl,sharedFolder
    ld de,ioPacket+3
    ld a,#10
    call dlCommand
    call sharedTarget
    ; The cartridge has opted in. CREATE_NEW must fail if the name
    ; exists, even after a failed stat or a change since browsing.
    ld hl,saveTarget
    call openPacket
    jp c,createError
    xor a
    ld (sortValid),a
    ld hl,ioPacket+4
    ld (hl),a
    ld de,ioPacket+5
    ld bc,127
    ldir
    ld hl,#0383          ; #4303 WRITE, descriptor and 128 zero bytes
    ld (ioPacket),hl
    ld b,128
blankBlock:
    call requestStatus
    jr nz,blankFailed
    djnz blankBlock
    call handClose
    jp nz,createError
    ld a,1
    ld (folderHasSaves),a
    jr verifyListedSave
blankFailed:
    call handClose
    jp createError
verifyListedSave:
    ; Use the same full name for creation, verification and update.
    ; An unrelated FSTAT alias must never choose the file for a game.
    ld a,#81               ; read-only FatFs handle
    ld (saveTarget+3),a
    ld hl,saveTarget
    call openPacket
    jp c,saveError
    call handSize
    call sizeMark
    cp 8
    ld hl,msgSize
    jp nz,readerError
    call recordLength
    call handRead
    ld hl,msgRead
    jp nz,readerError
    call validateRecord
    ld hl,msgRecord
    jp nz,readerError
    call handClose
    jp nz,saveError
    ; Update history only after validating the save and closing its reader.
    ; The final writable game handle is opened after the upload.
    call libRecent

    ; Send the same upload as CTRUP but check the board's text reply.
    ; The stock RSX prints that reply and returns the same flags on error.
    ld hl,cartOpen+1
    ld de,ioPacket
    ld bc,20
    ldir
    ld a,(cartOpen)
    dec a
    ld (ioPacket),a
    ld hl,#432f
    ld (ioPacket+1),hl
    call sortRequest
    ld hl,boardOK
    ld b,boardEnd-boardOK
    ld de,candidate+3
    call equalBlock
    jr z,uploaded
    ld hl,emuOK
    ld b,emuEnd-emuOK
    ld de,candidate+3
    call equalBlock
    jp nz,uploadError
uploaded:
    ; Existing file only. No create, truncate, rename or backup flags.
    ld a,#83
    ld (saveTarget+3),a
    ld hl,saveTarget
    call openPacket
    jp c,updateError
    call handSize
    call sizeMark
    cp 8
    jr nz,changed
    call recordLength
    call handRead
    jr nz,changed
    ld hl,scoreRecord
    ld de,candidate+4
    call recordLength
    ld b,a
    call equalBlock
    jr nz,changed

    ld a,(fullFlag)
    or a
    jp nz,fullNav
    ; Publish the token last. The cartridge seeks to 0 before every write.
    ld a,(v1Info)
    or a
    jr z,publishLegacy
    ld hl,v1Info
    ld de,contract+6
    ld bc,5
    ldir
    ld hl,scoreRecord
    ld c,a
    ldir
    ld hl,#3153
    ld (contract+2),hl
    ld hl,#344d
    jr publishHandle
publishLegacy:
    ld hl,scoreRecord
    ld de,contract+6
    ld bc,16
    ldir
    ld hl,#3458
    ld (contract+2),hl
    ld hl,#524d
publishHandle:
    ld a,(activeFd)
    ld (contract+4),a
    cpl
    ld (contract+5),a
    ld (contract),hl
    ld hl,bootCommand
    call sendM4Packet
    ; If the board did not reset the machine, reclaim the descriptor.
    ld bc,0
bootWait:
    dec bc
    ld a,b
    or c
    jr nz,bootWait
    call clearContract
    call handClose
    ld hl,msgBoot
    jp launchProblem
changed:
    call handClose
    jp updateError

; All requests use the M4 slot found by the front end.
openPacket:
    xor a
; A=0 keeps the packet mode. Override only the RAM copy on writes.
openWithMode:
    ld de,ioPacket
    ld c,(hl)
    inc c
    ld b,0
    ldir
    or a
    jr z,sendOpen
    ld (ioPacket+3),a
sendOpen:
    call sortRequest
    ld a,(candidate+4)
    or a
    jr nz,openFailed
    ld a,(candidate+3)
    cp #ff
    jr z,openFailed
    ld (activeFd),a
    ld (ioPacket+3),a
    or a
    ret
openFailed:
    scf
    ret
; Return size in HL with Z set and carry clear for a valid 16-bit size.
smallFileSize:
    call handSize
    ld a,(candidate)
    cp 6
    ret nz
    ld hl,(candidate+5)
    ld a,h
    or l
    ld hl,(candidate+3)
    ret
; DE:HL is the absolute offset. Keep #43 and the current handle.
handSeek:
    ld (ioPacket+4),hl
    ld (ioPacket+6),de
    ld hl,#0507
    ld (ioPacket),hl
    jp requestStatus
handSize:
    ld hl,#1103
    ld (ioPacket),hl
    jp sortRequest
handRead:
    ld (ioPacket+4),a
    xor a
    ld (ioPacket+5),a
    ld hl,#0205
    ld (ioPacket),hl
    call requestStatus
    ret nz
    ld a,(ioPacket+4)
    add a,3
    ld hl,candidate
    cp (hl)
    ret
handClose:
    ld hl,#0403
    ld (ioPacket),hl
    ld a,#43
    ld (ioPacket+2),a
    ld a,(activeFd)
    ld (ioPacket+3),a
    jp requestStatus
bankHeader: db "AMS!cb00",0,#40,0,0
v1Magic: db "M4SAVE",1,"M4OK"
recordLength:
    ld a,(v1Info)
    or a
    ret nz
    ld a,16
    ret
validateRecord:
    ld hl,candidate+4
    ld de,scoreRecord
    call recordLength
    ld c,a
    ld b,0
    ldir
    ld hl,scoreRecord
    ld a,(v1Info)
    or a
    jr z,legacyRecord
    ld de,v1Info+1
    ld b,4
    call equalBlock
    ret z
    ld hl,scoreRecord
    ld a,(v1Info)
    ld b,a
    ld a,(hl)
    or a
    jr z,uniformByte
    cp #ff
    jr z,uniformByte
    ret
legacyRecord:
    ld a,(hl)
    or a
    jr z,uniform
    cp #ff
    jr z,uniform
    ld de,recordHeader
    ld b,5
    call equalBlock
    ret nz
    ld de,scoreRecord+10
    ld b,5
verifyDigits:
    ld a,(hl)
    cp 10
    jr nc,recordBad
    ld a,(de)
    cpl
    cp (hl)
    ret nz
    inc hl
    inc de
    djnz verifyDigits
    ld a,(de)
    cp #a5
    ret
uniform:
    ld b,16
uniformByte:
    cp (hl)
    ret nz
    inc hl
    djnz uniformByte
    ret
recordBad:
    xor a
    inc a
    ret

createError:
    ld hl,msgCreate
    jr launchProblem
readerError:
    push hl
    call handClose
    pop hl
    jr z,launchProblem
saveError:
    ld hl,msgSave
    jr launchProblem
cartError:
    ld hl,msgCart
    jr launchProblem
uploadError:
    ld hl,msgUpload
    jr launchProblem
updateError:
    ld hl,msgUpdate
launchProblem:
    jp show_message_wait

signature:
    ; First 33 bytes of the MRX4 check at file offset #13041 in both
    ; MRAUTO.CPR and the older MRGX.CPR. Absent from the PicoGX build.
    db #2a,0,#70,#32,0,#70,#11,#4d,#52,#b7,#ed,#52,#c0
    db #2a,2,#70,#11,#58,#34,#b7,#ed,#52,#c0
    db #2a,4,#70,#7c,#2f,#bd,#c0,#fe,#ff,#c8
signatureEnd:
recordHeader: db "MRGX",1
bootCommand: db 2,#2e,#43
boardOK: db "Successfully flashed."
boardEnd:
emuOK: db "Cartridge uploaded."
emuEnd:
msgCreate: db "M4: Cannot create 16K SAV",0
msgCart: db "M4: Cannot check CPR",0
msgSave: db "M4: Cannot verify SAV",0
msgSize: db "M4: Cannot confirm 16K SAV",0
msgRead: db "M4: SAV read failed or short",0
msgRecord: db "M4: Wrong save record",0
msgUpload: db "M4: Upload not confirmed",0
msgUpdate: db "M4: Cannot update SAV",0
msgBoot: db "M4: Cartridge did not start",0
handoffEnd:
