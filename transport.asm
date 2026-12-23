; M4 command transport. All code here runs in the copied RAM image.
m4ResponsePtr equ #ff02     ; word in the selected M4 ROM
m4WindowSize  equ 142       ; includes header and up to 128 file bytes

parentPacket:
    db 5
    dw #4308               ; C_CD
    db "..",0
readPacket:
    db 5
    dw #4312               ; C_READ2 returns a 16-bit byte count
    db 1                   ; CAS input handle
    dw 256

; HL points to [length, command lo, command hi, arguments...].
; Leave the current bank visible so CTRBOOT can send directly from ROM.
; Clobbers AF, BC, D and HL. A length of 255 takes 256 iterations.
sendM4Packet:
    ld bc,#fe00
    ld a,(hl)
    inc a
sendM4Byte:
    ld d,(hl)
    out (c),d
    inc hl
    dec a
    jr nz,sendM4Byte
    ld b,#fc
    out (c),c
    ret

; HL must point into RAM. Return HL at the reply with SD still mapped.
; Keep the destination across both the firmware call and the sender.
m4Exchange:
    push de
    push hl
    call selectSdRom
    pop hl
    call sendM4Packet
    ld hl,(m4ResponsePtr)
    pop de
    ret

ramParentFolder:
    ld hl,parentPacket
    jr changePath
ramChange:
    ld hl,ioPacket
changePath:
    call m4Exchange
    ld bc,3
    add hl,bc
    ld a,(hl)
    push af
    jp ramRestore

; Preserve BC for caller loops. Return DE just past the copied bytes.
; The one-byte reply length can wrap. Consumers decode their own headers.
requestM4Reply:
    push bc
    ld hl,ioPacket
    call m4Exchange
    ld bc,m4WindowSize
    ldir
    xor a
    ld (de),a
    jr transferComplete

; C_READ2 layout follows M4ROM.s CAS input refill. Reject a short
; sector before copying any bytes or advancing the destination.
ramRead256:
    push bc
    ld hl,readPacket
    call m4Exchange
    ld bc,3
    add hl,bc
    ld a,(hl)              ; status
    inc hl
    or (hl)                ; count low must also be zero
    jr nz,transferReturn   ; OR cleared carry
    inc hl
    ld a,(hl)
    dec a                  ; count high must be one
    jr nz,transferReturn   ; DEC preserves carry
    inc hl
    inc hl
    inc hl
    ld bc,256
    ldir
transferComplete:
    scf
transferReturn:
    push af
    push de
    call selectLauncherRom
    pop de
    pop af
    pop bc
    ret
