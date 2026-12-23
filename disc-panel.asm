; DSK panel. Text scratch stays outside the track and readback buffers.
diskNumber equ #4e80
diskOptions:
    ld de,0
    ld bc,#c850
    xor a
    call box
    call paintBrand
    ld hl,discHeading
    ld de,#3e04
    call paint_onCyan
    call selectedName
    ld c,38
    call clipped
    ld hl,titleBuf
    ld de,#0216
    call paint_goldText
    ld hl,discTracks
    ld de,#0224
    call paint_cyanText
    ld a,(discTracksTotal)
    call diskDecimal
    ld de,#1224
    call paint_whiteText
    ; The image creator string is a fixed, untrusted 14-byte field.
    ld hl,discHeader+#22
    ld de,diskNumber
    ld b,14
discCreatorByte:
    ld a,(hl)
    inc hl
    cp 32
    jr c,discBlank
    cp 127
    jr c,discCopy
discBlank:
    ld a,32
discCopy:
    ld (de),a
    inc de
    djnz discCreatorByte
    xor a
    ld (de),a
    ld hl,diskNumber
    ld de,#3224
    call paint_whiteText
    ld de,#0231
    call discRule
    ld de,#0280
    call discRule
    ld e,62
    ld hl,destLabel
    call discOption
    ld e,86
    ld hl,formatLabel
    call discOption
    ld e,110
    ld hl,verifyLabel
    call discOption
    ld hl,discWarning
    ld de,#028c
    call paint_goldText
    ld hl,discNote
    ld de,#029a
    call paint_whiteText
    ld hl,discCommands
    call hintBar
drawDiskOptions:
    ld a,(discDrive)
    add a,"A"
    ld (diskNumber),a
    xor a
    ld (diskNumber+1),a
    ld de,#423e
    ld hl,diskNumber
    call drawDiscValue
    ld a,(discFormat)
    ld de,#4256
    call drawDiscSwitch
    ld a,(discVerify)
    ld de,#426e
    call drawDiscSwitch
    jp diskOptionKey
discOption:
    ld d,2
    push de
    call paint_onCyan
    inc hl
    pop de
    ld d,10
    jp paint_whiteText
drawDiscSwitch:
    or a
    ld hl,discOff
    jr z,drawDiscValue
    ld hl,discOn
drawDiscValue:
    push de
    ld d,62
    dec e
    dec e
    ld bc,#0c10
    ld a,#f0
    call box
    pop de
    jp paint_onGold
discRule:
    ld bc,#014c
    ld a,#0f
    jp box
diskDecimal:
    ld l,a
    ld h,0
    ld de,diskNumber
    call hl_to_decimal
    xor a
    ld (de),a
    ld hl,diskNumber
    ret

; Keep the selected settings on screen. S is the only way to get here.
diskBeginProgress:
    ld de,#0084
    ld bc,#4450
    xor a
    call box
    ld hl,discWriting
    ld de,#028e
    call paint_goldText
    ld hl,discBusy
    jp hintBar
diskProgress:
    call diskDecimal
    ld a,"/"
    ld (de),a
    inc de
    ld a,(discTracksTotal)
    ld l,a
    ld h,0
    call hl_to_decimal
    xor a
    ld (de),a
    ld hl,diskNumber
    ld de,#3c8e
    jp paint_whiteText

discHeading: db "DSK>DISC",0
discTracks: db "Tracks",0
destLabel: db " D ",0,"Destination drive",0
formatLabel: db " F ",0,"Format before writing",0
verifyLabel: db " V ",0,"Verify after writing",0
discCommands:
    db 2,188,2,"E",0,"Exit",0
    db 48,188,2,"S",0,"Start transfer",0,0
discWarning: db "!  This overwrites the target disc",0
discNote: db "Check the drive before pressing S.",0
discOff: db "OFF",0
discOn: db "ON ",0
discWriting: db "Writing disc           Track",0
discBusy: db 2,188,0,"Please wait. Leave the disc in place.",0,0
