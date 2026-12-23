; Shared Mode 1 panels. Leave the listing and its bottom rule intact.
repaintBrowser:
    call initBrowser
    jp drawDirectory

clearPanel:
    ld de,#0095
    ld bc,#3350
    xor a
    call box
    ld a,1
    ld (dirtyFooter),a
    ret

; HL points at a zero-terminated string of at most 38 characters.
show_message_wait:
    call messagePanel
    jp browserLoop
messagePanel:
    push hl
    call clearPanel
    pop hl
    ld de,#02a0
    call paint_goldText
    ld hl,returnHint
    call hintBar
    call KM_WAIT_CHAR
    jr clearPanel
returnHint:
    db 2,188,14,"Any key",0,"Return to browser",0,0
hintBar:
    ld de,#00b8
    ld bc,#1050
    ld a,#0f
    call box
    jp nextControl

; Keep a terminator even when the field contains 16 characters.
findQuery equ #4a22
findLength equ #4e70
    assert findQuery+16 < #4a33
searchPrompt:
    xor a
    ld (rzEditing),a
    call clearPanel
    xor a
    ld (findLength),a
    ld (findQuery),a
    ld hl,findLabel
    ld de,#029b
    call paint_cyanText
    ld hl,findHelp
    ld de,#02ab
    call paint_whiteText
    ld hl,findKeys
    call hintBar
paintQuery:
    ld de,#0e98
    ld bc,#0e24
    ld a,#f0
    call box
    ld de,#109b
    ld hl,findQuery
    call paint_onGold
    ; DE is the first unused screen column. Draw a non-blinking caret.
    ld hl,findCaret
    call nextChar
readSearchKey:
    call KM_WAIT_CHAR
    ld hl,rzEditing
    bit 0,(hl)
    jr z,ordinarySearchKey
    cp 9
    jp z,rzOpen
    cp #fc
    jp z,rzCancel
    cp 27
    jp z,rzCancel
ordinarySearchKey:
    cp #7f
    jr z,eraseSearchChar
    cp #0d
    jr z,submitSearch
    cp 32
    jr c,readSearchKey
    cp 127
    jr nc,readSearchKey
    ld c,a
    ld a,(findLength)
    cp 16
    jr nc,readSearchKey
    ld hl,findQuery
    ld e,a
    ld d,0
    add hl,de
    ld (hl),c
    inc hl
    ld (hl),0
    inc a
    ld (findLength),a
    jr paintQuery
eraseSearchChar:
    ld a,(findLength)
    or a
    jr z,readSearchKey
    dec a
    ld (findLength),a
    ld hl,findQuery
    ld e,a
    ld d,0
    add hl,de
    ld (hl),0
    jr paintQuery
submitSearch:
    call clearPanel
    ld a,(findLength)
    or a
    jp z,browserLoop
    ld a,(rzEditing)
    or a
    jp nz,rzFetch
    ld ix,findQuery
    call findEntry
    jp z,drawDirectory
    ; A miss may have advanced the sort cache to a later group.
    ld hl,findMiss
    call messagePanel
    jp drawDirectory
findLabel: db "FIND",0
findHelp: db "Type the start of a name or 8.3 alias",0
findKeys:
    db 2,188,10,"Enter",0,"Find",0
    db 24,188,6,"Del",0,"Erase",0
    db 44,188,22,"Blank+Enter",0,"Back",0,0
findCaret: db "_",0
findMiss: db "No matching file or folder",0

; CAS and expansion commands share the selected row's unpadded alias.
openAlias:
    call launchAlias
    ld hl,ioPacket+3
    ld b,c
    ld de,#2000
    jp CAS_IN_OPEN
