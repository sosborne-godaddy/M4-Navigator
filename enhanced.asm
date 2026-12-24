    include "sort.asm"
    include "marks.asm"
; Enhanced Mode 1 renderer. D = byte column, E = scanline.
; B = background, C = bit planes to toggle for set font pixels.
whiteText equ #00ff
cyanText equ #000f
goldText equ #00f0
onGold equ #f0f0
onCyan equ #0f0f
namesCache equ #3800       ; 12 x 128 bytes, visible, printable long names
dirtyFooter equ #2e00
lastRow equ #2e01
visible equ #2e02
paintIndex equ #2e03
highlight equ #2e04
typeText equ #2e05
nameWidth equ #2e09
numberText equ #2e10
titleBuf equ #2e30
; Build one packed table above the handoff. Both display modes can
; read it with low RAM visible, including while viewing a text file.
glyphs equ #7100
glyphEnd equ glyphs+105*8
cacheGlyphs:
    xor a
    ld de,glyphs
    ld b,8
    call fillBytes
    ; KL L ROM ENABLE returns the prior ROM state in A. LDIR preserves A.
    call KL_L_ROM_ENABLE
    ld hl,#3f80               ; OS characters 240..243, navigation arrows
    ld bc,32
    ldir
    ld hl,localIcons
    ld bc,32
    ldir
    ld hl,#3900               ; OS characters 32..127
    ld bc,768
    ldir
    jp KL_ROM_RESTORE
localIcons:
    db #70,#00,#fe,#00,#fe,#fe,#fe,#00  ; folder
    db #40,#60,#70,#78,#70,#60,#40,#00  ; pointer
    db #33,#33,#66,#66,#cc,#cc,#99,#99  ; stripe
    db #fe,#93,#93,#ff,#81,#bd,#81,#ff  ; floppy
    assert $-localIcons == 32

screenAddress:
    push bc
    push hl
    ld a,e
    and 7
    add a,a
    add a,a
    add a,a
    add a,#c0
    ld b,a
    ld c,d
    ld a,e
    and #f8
    ld l,a
    ld h,0
    add hl,hl
    ld d,h
    ld e,l
    add hl,hl
    add hl,hl
    add hl,de
    add hl,bc
    ex de,hl
    pop hl
    pop bc
    ret

; 8x8 glyph, two Mode 1 bytes per scanline. Never read the screen
; through the upper ROM. Advance to the next CRTC row on raster wrap.
textAt:
    call screenAddress
nextChar:
    ld a,(hl)
    or a
    ret z
    inc hl
    push hl
    push de
    cp 128
    jr c,validChar
    ld a,"?"
validChar:
    call glyphAddress
    ld a,8
glyphLine:
    push af
    push bc
    ld a,(hl)
    and #f0
    ld b,a
    rrca
    rrca
    rrca
    rrca
    or b
    pop bc
    and c
    xor b
    ld (de),a
    inc de
    ld a,(hl)
    and #0f
    push bc
    ld b,a
    rlca
    rlca
    rlca
    rlca
    or b
    pop bc
    and c
    xor b
    ld (de),a
    dec de
    inc hl
    ld a,d
    add a,8
    ld d,a
    jr nc,nextRaster
    ld a,e
    add a,80
    ld e,a
    ld a,d
    adc a,#c0
    ld d,a
nextRaster:
    pop af
    dec a
    jr nz,glyphLine
    pop de
    pop hl
    inc de
    inc de
    jr nextChar

; DE = x/y, B = height, C = byte width, A = packed colour.
box:
    push de
    push af
    call screenAddress
    pop af
    push bc
    ld b,c
    call fillBytes
    pop bc
    pop de
    inc e
    djnz box
    ret

paintBrand:
    ld de,#0000
    ld bc,#0f50
    ld a,#0f
    call box
    ld hl,brand
    ld de,#0204
    jp paint_onCyan
initBrowser:
    call screen_init
    call paintBrand
    ld de,#0220
    ld bc,#014c
    ld a,#0f
    call box
    ld de,#0293
    ld b,1
    call box
    ld a,1
    ld (dirtyFooter),a
    ret
clearDialog:
    ld a,1
    ld (dirtyFooter),a
    jp TXT_CLEAR_WINDOW
refreshFooter:
    ld a,(dirtyFooter)
    or a
    ret z
    xor a
    ld (dirtyFooter),a
    call clearFooter
    ld hl,commonControls
    call nextControl
    ld hl,controls
    ld a,(rzActive)
    or a
    jr z,nextControl
    ld hl,resultControls
    call nextControl
    ld hl,rzControls
    ld a,(rzOnline)
    cp 3
    jr nz,nextControl
    ld hl,pvControls
; Each control has X, Y and key width in screen bytes. A key is
; followed by its caption one character later. Width 0 is caption only.
; X=0 ends the table. This keeps all text zero terminated.
nextControl:
    ld a,(hl)
    or a
    ret z
    ld d,a
    inc hl
    ld e,(hl)
    inc hl
    ld a,(hl)
    inc hl
    or a
    jr z,paintControl
    push de
    dec e
    ld c,a
    ld b,9
    xor a
    call box
    pop de
    ld a,d
    add a,c
    inc a
    inc a
    push de
    push af
    call paint_whiteText
    pop af
    pop de
    ld d,a
    inc hl
paintControl:
    call paint_onCyan
    inc hl
    jr nextControl
clearFooter:
    ld de,#00a6
    ld bc,#2250
    ld a,#0f
    jp box
brand:
    db 7,7," M4 Navigator v1.3",0
commonControls:
    db 2,170,4,1,2,0,"Select",0
    db 0
controls:
    db 22,170,4,3,4,0,"Page",0
    db 38,170,2,"F",0,"Fav",0
    db 50,170,2,"L",0,"Lists",0
    db 66,170,2,"M",0,"Files",0
    db 2,180,22,"Enter/Fire1",0,"Open",0
    db 36,180,18,"Del/Fire2",0,"Back",0
    db 66,180,2,"I",0,"Info",0
    db 2,190,2,"S",0,"Find",0
    db 16,190,2,"V",0,"View",0
    db 30,190,2,"D",0,"DSK>Disc",0
    db 52,190,2,"R",0,"Wi-Fi",0
    db 68,190,2,"Q",0,"Quit",0
    db 0

; Search returns a zero-based word in BC. Split it into page start and cursor.
positionResult:
    ld h,b
    ld l,c
    call dividePage
    ld (selectedRow),hl
    ex de,hl
    ld h,b
    ld l,c
    or a
    sbc hl,de
    ld (firstEntry),hl
    xor a
    ret
dividePage:
    push bc
    ld bc,pageRows
    ld de,0
divideAgain:
    or a
    sbc hl,bc
    jr c,divideDone
    inc de
    jr divideAgain
divideDone:
    add hl,bc
    pop bc
    ret
pageNumber:
    push de
    call dividePage
    ex de,hl
    inc hl
    pop de
    ld a,h
    or a
    jr nz,pageDigits
    ld a,l
    cp 10
    jr nc,pageDigits
    ld a,"0"
    ld (de),a
    inc de
pageDigits:
    jp hl_to_decimal
showPath:
    ld de,#0010
    ld bc,#1050
    xor a
    call box
    ld hl,#4900
    ld c,38
    call clipped
    ld de,#0215
    ld bc,cyanText
    ld hl,titleBuf
    call textAt
pageBanner:
    ld de,#2c00          ; leave the version visible when refreshing the page
    ld bc,#0f24
    ld a,#0f
    call box
    ld hl,(firstEntry)
    ld de,numberText
    call pageNumber
    ld a,"/"
    ld (de),a
    inc de
    ld hl,(entryCount)
    ld a,h
    or l
    jr z,zeroPage
    dec hl
zeroPage:
    call pageNumber
    xor a
    ld (de),a
    ld a,e
    sub numberText & 255
    add a,a
    ld d,a
    ld a,(rzActive)
    or a
    jr nz,onlinePages
    ld a,78
    sub d
    ld d,a
    ld e,4
    ld hl,numberText
    push de
    call paint_onCyan
    pop de
    ld a,(markCount)
    or a
    jp nz,markBanner
    ld hl,creditControl
    ld a,d
    cp 63
    jr nc,nextCredit
    ld hl,shortCredit
nextCredit:
    jp nextControl
shortCredit: db 44,4,2,"C",0,"About",0,0
creditControl:
    db 44,4,2,"C",0,"Credits",0,0
onlinePages:
    ld a,68
    sub d
    ld d,a
    ld e,4
    ld bc,onCyan
    ld hl,pageTitle
    call textAt
    ld hl,numberText
    jp nextChar
pageTitle:
    db "PAGE ",0

listPage:
    ld a,255
    ld (lastRow),a
    ld de,#0022
    ld bc,#7050
    xor a
    call box
    ld hl,(entryCount)
    ld bc,(firstEntry)
    or a
    sbc hl,bc
    jr c,emptyList
    jr z,emptyList
    ld a,h
    or a
    ld a,pageRows
    jr nz,countReady
    cp l
    jr c,countReady
    ld a,l
countReady:
    ld (visible),a
    xor a
    ld (highlight),a
fillPage:
    push af
    call browserName
    pop af
    push af
    push hl
    call cachedName
    ex de,hl
    pop hl
    ld b,119
copyName:
    ld a,(hl)
    or a
    jr z,nameDone
    cp 32
    jr c,replaceChar
    cp 127
    jr c,nameChar
replaceChar:
    ld a,"?"
nameChar:
    ld (de),a
    inc hl
    inc de
    djnz copyName
nameDone:
    xor a
    ld (de),a
    pop af
    push af
    call paintLine
    pop af
    inc a
    ld b,a
    ld a,(visible)
    cp b
    ld a,b
    jr nz,fillPage
    ret
emptyList:
    xor a
    ld (visible),a
    ld de,#0625
    ld hl,emptyDirText
    jp paint_cyanText

paintDirectory:
    call sortedPage
    call listPage
    call getCurrentPath
    jp showPath
selectedName:
    ld a,(selectedRow)
cachedName:
    ld h,a
    ld l,0
    srl h
    rr l
    ld de,namesCache
    add hl,de
    ret

moveHighlight:
    ld a,(visible)
    or a
    ret z
    ld b,a
    ld a,(lastRow)
    cp b
    jr nc,newHighlight
    ld b,a
    ld a,(selectedRow)
    cp b
    ret z
    xor a
    ld (highlight),a
    ld a,b
    call paintLine
newHighlight:
    ld a,1
    ld (highlight),a
    ld a,(selectedRow)
    ld (lastRow),a
    jr paintLine

; Split on the final dot only for a one-to-three-character extension.
; Directories retain dots, DSK entries remain files in this display.
paintLine:
    ld (paintIndex),a
    ld a,(rzActive)
    or a
    jp nz,rzLine
    ld a,(paintIndex)
    ld l,a
    ld h,0
    add hl,hl
    add hl,hl
    ld b,h
    ld c,l
    add hl,hl
    add hl,hl
    add hl,bc
    ld de,launchRows+17
    add hl,de
    ld a,(hl)
    cp 1
    jr nz,fileLine
    ld hl,folderType
    ld de,typeText
    ld bc,4
    ldir
    ld a,(paintIndex)
    call cachedName
    ld c,31
    call clipped
    ld hl,folderIcon
    ld bc,cyanText
    jr lineReady
fileLine:
    ld a,(paintIndex)
    call cachedName
    push hl
    xor a
    ld (typeText),a
    ld de,0
scanTitle:
    ld a,(hl)
    or a
    jr z,endTitle
    cp "."
    jr nz,noDot
    ld d,h
    ld e,l
noDot:
    inc hl
    jr scanTitle
endTitle:
    ld a,d
    or e
    jr z,wholeTitle
    or a
    sbc hl,de
    ld a,l
    cp 5
    jr nc,wholeTitle
    cp 2
    jr c,wholeTitle
    dec a
    ld b,a
    ex de,hl
    push hl
    inc hl
    ld de,typeText
copyType:
    ld a,(hl)
    call upperAscii
    ld (de),a
    inc hl
    inc de
    djnz copyType
    xor a
    ld (de),a
    pop hl
    ld (hl),0
    pop de
    push hl
    ex de,hl
    ld c,31
    call clipped
    pop hl
    ld (hl),"."
    jr titleReady
wholeTitle:
    pop hl
    ld c,31
    call clipped
titleReady:
    ld hl,noIcon
    ld bc,whiteText
lineReady:
    push bc
    ld a,(paintIndex)
    ld e,a
    add a,a
    add a,a
    add a,a
    add a,e
    add a,36
    ld e,a
    ld d,1
    push de
    ld bc,#094e
    ld a,(highlight)
    or a
    jr z,noBar
    ld a,#f0
noBar:
    call box
    pop de
    pop bc
    inc e
    inc d
    ld a,(highlight)
    or a
    jr z,drawLine
    ld hl,pointer
    ld bc,onGold
drawLine:
    push de
    call textAt
    pop de
    ld d,6
    push de
    ld hl,titleBuf
    call textAt
    pop de
    ld a,(rzActive)
    or a
    jp nz,rzPaintFormat
    push de
    call paintTick
    call paintSaveMark
    pop de
    ld d,72
    ld hl,typeText
typeColour:
    ; paintSaveMark uses BC even when there's no icon to draw.
    ld bc,onGold
    ld a,(highlight)
    or a
    jr nz,paintType
    ld bc,cyanText
paintType:
    jp textAt
folderIcon: db 5,0
pointer: db 6,0
noIcon: db 0
folderType: db "DIR",0

; Copy up to C chars to a safe, terminated display buffer. Preserve suffix.
clipped:
    ld de,titleBuf
    push hl
    ld b,0
countChars:
    ld a,(hl)
    or a
    jr z,haveLength
    inc hl
    inc b
    jr nz,countChars
haveLength:
    ld a,c
    cp b
    jr c,clipLong
    pop hl
    ld a,b
    or a
    jr z,clipDone
    ld c,b
    ld b,0
    ldir
    jr clipDone
clipLong:
    ex (sp),hl
    sub 11
    ld c,a
    ld b,0
    ldir
    ld a,"."
    repeat 3
        ld (de),a
        inc de
    rend
    pop hl
    ld bc,-8
    add hl,bc
    ld bc,8
    ldir
clipDone:
    xor a
    ld (de),a
    ret
drawStatus:
    ld de,#0098
    ld bc,#0950
    xor a
    call box
    ld a,(visible)
    or a
    ret z
    ld hl,(firstEntry)
    ld bc,(selectedRow)
    add hl,bc
    inc hl
    ld de,numberText
    call hl_to_decimal
    ld a,"/"
    ld (de),a
    inc de
    ld hl,(entryCount)
    call hl_to_decimal
    xor a
    ld (de),a
    ld a,e
    sub numberText & 255
    ld b,a
    ld a,37
    sub b
    ld (nameWidth),a
    push af
    add a,a
    add a,4
    ld d,a
    ld e,153
    ld bc,whiteText
    ld hl,numberText
    call textAt
    call selectedName
    pop af
    ld c,a
    call clipped
    ld hl,titleBuf
    ld de,#0299
    jp paint_goldText
; Only the detail line moves. Leave the title and list still while reading.
scrollLeft equ #2e0a
scrollDelay equ #2e0c
browserKey:
    ld a,(visible)
    or a
    jp z,KM_WAIT_CHAR
    call selectedName
    ld (scrollLeft),hl
    ld a,(nameWidth)
    ld b,a
checkWidth:
    ld a,(hl)
    or a
    jp z,KM_WAIT_CHAR
    inc hl
    djnz checkWidth
    ld a,(hl)
    or a
    jp z,KM_WAIT_CHAR
    ld a,65
waitScroll:
    ld (scrollDelay),a
pollKey:
    call #bb09             ; KM READ CHAR
    ret c
    call #bd19             ; MC WAIT FLYBACK
    ld hl,scrollDelay
    dec (hl)
    jr nz,pollKey
    ld hl,(scrollLeft)
    ld a,(nameWidth)
    ld c,a
    ld b,0
    ld de,titleBuf
    ldir
    xor a
    ld (de),a
    ld a,(hl)
    or a
    push af
    ld hl,titleBuf
    ld de,#0299
    call paint_goldText
    pop af
    jr z,scrollEnd
    ld hl,(scrollLeft)
    inc hl
    ld (scrollLeft),hl
    ld a,10
    jr waitScroll
scrollEnd:
    call selectedName
    ld (scrollLeft),hl
    ld a,70
    jr waitScroll

; Save a page-relative selection for each successful descent. CAT may
; truncate a folder alias to seven characters to make room for '>'.
cdPacket equ ioPacket
depth equ #2e0d
history equ #4000
changeDirectory:
    ld de,cdPacket+3
    call copyString
    xor a
    ld (de),a
    ld a,e
    sub cdPacket & 255
    ld (cdPacket),a
    ld hl,#4308
    ld (cdPacket+1),hl
    jp ramChange
enterFolder:
    call selectedName
    call changeDirectory
    cp #ff
    jr nz,savePosition
    ; Fall back to the original alias packet for firmware accepting only 8.3.
    call dir_entry_addr
    ld de,cdPacket
    call packAlias
    call ramChange
    cp #ff
    ret z
savePosition:
    ld a,(depth)
    cp 128
    ret nc
    add a,a
    ld l,a
    ld h,history / 256
    ld de,(firstEntry)
    ld bc,(selectedRow)
    ex de,hl
    add hl,bc
    ex de,hl
    ld (hl),e
    inc hl
    ld (hl),d
    ld hl,depth
    inc (hl)
    ret
leaveFolder:
    call ramParentFolder
    or a
    ret nz
    call resetDirectory
    ld a,(depth)
    or a
    jr z,findParent
    dec a
    ld (depth),a
    add a,a
    ld l,a
    ld h,history / 256
    ld c,(hl)
    inc hl
    ld b,(hl)
    jp positionResult
findParent:
    ; Entry via BASIC or a game list has no folder stack. The displayed
    ; path still describes the child until getCurrentPath refreshes it.
    ld hl,#4900
    call pathLeaf
    push hl
    pop ix
    call sortedExact
    ret nz
    jp positionResult
    include "savecheck.asm"
endBrowser:

paint_goldText:
    ld bc,goldText
    jp textAt

paint_whiteText:
    ld bc,whiteText
    jp textAt

paint_cyanText:
    ld bc,cyanText
    jp textAt

paint_onCyan:
    ld bc,onCyan
    jp textAt

paint_onGold:
    ld bc,onGold
    jp textAt

; Keep icons 0..8, map blank control glyphs to space, pack ASCII against icons.
tickBits: db 0,2,6,#0c,#d8,#70,#20,0
glyphAddress:
    cp 31
    ld hl,tickBits
    ret z
    cp 32
    jr nc,glyphAscii
    cp 9
    jr c,glyphPacked
    ld a,32
glyphAscii:
    sub 23
glyphPacked:
    ld l,a
    ld h,0
    add hl,hl
    add hl,hl
    add hl,hl
    push de
    ld de,glyphs
    add hl,de
    pop de
    ret
