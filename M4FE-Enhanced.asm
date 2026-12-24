; M4 Navigator by Flibblesan, based on M4FE by Abalore (with CPR patch).
; Assemble with RASM. ROM labels relocate. Keep the RAM block at its fixed execution address.
; File actions use the original aliases. See enhanced.asm for directory handling.

    org #C000
pageRows equ 12
; Shared directory state. Positions are words even on a 12-row page.
entryCount  equ #4a35
selectedRow equ #4a37
firstEntry  equ #4a3b
launchRows  equ #4a55


; ---- Firmware entry points used (standard jump block) ----
KL_L_ROM_ENABLE equ #B906
KL_ROM_RESTORE  equ #B90C
KL_ROM_SELECT   equ #B90F
KL_PROBE_ROM    equ #B915
KM_INITIALISE   equ #BB00
KM_RESET    equ #BB03
KM_WAIT_CHAR    equ #BB06
KM_SET_TRANSLATE    equ #BB27
TXT_INITIALISE  equ #BB4E
TXT_OUTPUT  equ #BB5A
TXT_WIN_ENABLE  equ #BB66
TXT_CLEAR_WINDOW    equ #BB6C
TXT_SET_PAPER   equ #BB96
TXT_STR_SELECT  equ #BBB4
SCR_INITIALISE  equ #BBFF
SCR_SET_MODE    equ #BC0E
SCR_SET_INK equ #BC32
SCR_SET_BORDER  equ #BC38
CAS_INITIALISE  equ #BC65
CAS_IN_OPEN equ #BC77
CAS_IN_CLOSE    equ #BC7A
CAS_IN_CHAR equ #BC80
KL_FIND_COMMAND equ #BCD4

; Far addresses are written only after a successful command lookup.
var_far_getpath equ #4a3f
var_far_file    equ var_far_getpath+3  ; SNA or CTRUP
var_far_ctr     equ var_far_file+3
var_rom_m4fe equ #4a52
    assert var_far_ctr+3 <= var_rom_m4fe
var_rom_sd   equ #4a53
var_rom_cpm  equ #4a54
discOptionsBase equ #4caa         ; format, verify, drive

; ---- ROM header ----
    defb #01,#01,#03,#00    ; M4 Navigator v1.3, save protocols v1 and v2
    defw rsx_name_table ; pointer to RSX name table
; jump block: 1st entry belongs to the ROM name (init), 2nd to |NAV
    jp rom_init
    jp rsx_nav
    include "startup.asm"

reset_firmware:
    call SCR_INITIALISE
    call TXT_INITIALISE
    call KM_INITIALISE
    call CAS_INITIALISE
    ; CPC joystick 0 occupies six consecutive firmware keys.
    ; KM_SET_TRANSLATE takes the key number in A and character in B.
    ld hl,joystickKeys
    ld a,72
bindJoystick:
    ld b,(hl)
    push hl
    push af
    call KM_SET_TRANSLATE
    pop af
    pop hl
    inc hl
    inc a
    cp 72+joystickEnd-joystickKeys
    jr nz,bindJoystick
    ret
joystickKeys:
    db 11,10,8,9,"X","Z"  ; up, down, left, right, open, back
joystickEnd:
restartBrowser:
    call initBrowser
    call resetDirectory
    call posRestore
    jr drawDirectory
reloadDirectory:
    call resetDirectory
restoreDirectory:
    ld a,(rzActive)
    or a
    jp nz,rzPage
drawDirectory:
    xor a
    ld (rzActive),a       ; disc transfers can overwrite the scratch area
    call paintDirectory
    call KM_RESET
browserLoop:
    call refreshFooter
    call moveHighlight
    call drawStatus
    call browserKey
    call upperAscii
    ld d,a
    ld bc,(entryCount)
    ld a,b
    or c
    ld a,d
    jr z,generalKeys
    cp #F3
    jp z,nextPage
    cp #09
    jp z,nextPage
    cp #F2
    jp z,previousPageKey
    cp #08
    jp z,previousPageKey
    cp #F1
    jp z,cursorDown
    cp #0A
    jp z,cursorDown
    cp #F0
    jp z,cursorUp
    cp #0B
    jp z,cursorUp
    ld d,a
    ld a,(rzActive)
    or a
    ld a,d
    jp nz,pvResultKey
    cp " "
    jp z,toggleMark
    cp "F"
    jp z,libFavourite
    cp #0D
    jp z,openSelection
    cp #58
    jp z,openSelection
    cp #53
    jp z,searchPrompt
    cp #56
    jp z,viewTextFile
    cp #44
    jp z,transferDisk
generalKeys:
    cp "C"
    jp z,showCredits
    cp "I"
    jp z,showInfo
    cp "M"
    jp z,fileMenu
    cp "L"
    jp z,libMenu
    cp "R"
    jp z,pvOpen
    cp #7F
    jp z,parentFolder
    cp #5A
    jp z,parentFolder
    cp #51
    jp z,posQuit
    jp browserLoop
    ; These tools run instead of the browser overlay. All exits must
    ; restore the browser before resuming navigation or launching a file.
transferDisk:
    call loadTools
    jp discEntry
viewTextFile:
    call loadTools
    jp viewerEntry
loadTools:
    ld hl,(packed)
    jr loadOverlay
loadBrowser:
    ld hl,packed+2
loadOverlay:
    ld de,payload
    jp unpackZX0
toolsMessage:
    call messagePanel
    call loadBrowser
    jp browserLoop
toolsRepaint:
    call loadBrowser
    jp repaintBrowser
toolsDraw:
    call loadBrowser
    jp drawDirectory

; Both the downloader and disc copier validate these signatures.
dlStandard: db "MV - CPC"
dlExt: db "EXTENDED CPC DSK"

fillBytes:
    ld (de),a
    inc de
    djnz fillBytes
    ret
copyString:
    ld a,(hl)
    or a
    ret z
    ld (de),a
    inc hl
    inc de
    jr copyString
    include "panels.asm"

findEntry:
    call sortedSearch
    ret nz
    jp positionResult

; Return the leaf after the last slash. Keep the path intact for display.
pathLeaf:
    ld d,h
    ld e,l
scanPath:
    ld a,(hl)
    or a
    jr z,leafFound
    inc hl
    cp "/"
    jr nz,scanPath
    ld d,h
    ld e,l
    jr scanPath
leafFound:
    ex de,hl
    ret
waitUpper:
    call KM_WAIT_CHAR
upperAscii:
    cp #7B
    ret nc
    cp #61
    ret c
    sub #20
    ret
cursorDown:
    ld hl,(selectedRow)
    ld a,l
    cp pageRows-1
    jr z,nextPage
    inc hl
    ld (selectedRow),hl
    call clampRow
    jp browserLoop
clampRow:
    ; Last valid row is min(remaining - 1, pageRows - 1).
    ld hl,(entryCount)
    ld de,(firstEntry)
    or a
    sbc hl,de
    dec hl
    ld a,h
    or a
    jr nz,fullPage
    ld a,l
    cp pageRows
    jr c,rowLimit
fullPage:
    ld a,pageRows-1
rowLimit:
    ld hl,selectedRow+1
    ld b,(hl)
    ld (hl),0
    dec hl
    inc b
    dec b
    jr nz,reduceRow
    cp (hl)
    ret nc
reduceRow:
    ld (hl),a
    ret
cursorUp:
    ld hl,(selectedRow)
    ld a,h
    or l
    jr z,previousPageKey
    dec hl
    ld (selectedRow),hl
    jp browserLoop
nextPage:
    ld hl,(entryCount)
    ld de,pageRows
    ld bc,(firstEntry)
    or a
    sbc hl,bc
    or a
    sbc hl,de
    jr c,lastPageEnd
    jr z,lastPageEnd
    ld hl,0
    ld (selectedRow),hl
    ex de,hl             ; DE still holds pageRows
    add hl,bc
    ld (firstEntry),hl
    jp restoreDirectory
lastPageEnd:
    ld hl,pageRows
    ld (selectedRow),hl
    call clampRow
    jp browserLoop
previousPageKey:
    ld hl,(firstEntry)
    ld a,h
    or l
    jr z,firstPageStart
    ld bc,pageRows
    or a
    sbc hl,bc
    ld (firstEntry),hl
    ld hl,pageRows-1
    ld (selectedRow),hl
    jp restoreDirectory
firstPageStart:
    ld hl,0
    ld (selectedRow),hl
    jp browserLoop
; HL = selected 20-byte launch record, DE preserved for firmware callers.
; The row index is local to the visible page, so its byte offset fits in A.
    assert (pageRows-1)*20 < 256
dir_entry_addr:
    ld a,(selectedRow)
    ld l,a
    add a,a
    add a,a
    add a,l             ; five bytes per quarter-record
    add a,a
    add a,a
    ld l,a
    ld h,0
    ld bc,launchRows
    add hl,bc
    ret
print_string:
    ld a,(hl)
    or a
    ret z
    push hl
    call TXT_OUTPUT
    pop hl
    inc hl
    jr print_string
hl_to_decimal:
    ; A stays zero until the first nonzero digit. Always emit units.
    xor a
    ld bc,-10000
    call decimalPlace
    ld bc,-1000
    call decimalPlace
    ld bc,-100
    call decimalPlace
    ld bc,-10
    call decimalPlace
    ld a,l
    add a,"0"
    ld hl,0
    ld bc,-1
writeDigit:
    ld (de),a
    inc de
    ret
decimalPlace:
    push af
    ld a,"0"-1
countDigit:
    inc a
    add hl,bc
    jr c,countDigit
    sbc hl,bc
    pop bc
    cp "0"
    jr nz,writeDigit
    ld a,b
    or a
    ret z
    ld a,"0"
    jr writeDigit
getCurrentPath:
    ld hl,(var_far_getpath)
    ld a,(var_far_getpath+2)
    ld c,a
    ld de,#4901
    ld a,#FF
    jp KL_FAR_PCHL
resetDirectory:
    ; Marks are local to a folder. Only an armed clipboard can travel.
    ld a,(clipMode)
    or a
    jr nz,keepQueue
    ld (markCount),a
keepQueue:
    xor a
    ld (sortValid),a
    ld hl,0
    ld (entryCount),hl
    ld (selectedRow),hl
    ld (firstEntry),hl
    ret

; ----------------------------------------------------------------------
    include "launch.asm"
parentFolder:
    ld a,(#4901)
    or a
    jp z,browserLoop
    call leaveFolder
    jp restoreDirectory
quitBrowser:
    call SCR_INITIALISE
    call TXT_INITIALISE
    jp KM_INITIALISE
printNewline:
    ld a,#0D
    call TXT_OUTPUT
    ld a,#0A
    jp TXT_OUTPUT
; HL = 16-byte CAT alias, DE = packet base. Keep the command word.
; C tracks the end of the last component, within the packet's page.
; Spaces inside a component survive. Discard padding before a dot and
; the final dot of extensionless names. Return C = name length, A = wire
; length (command, name and terminator). Never copy the row flags.
packAlias:
    push de
    inc de
    inc de
    inc de
    ld c,e
    ld b,16
aliasNext:
    ld a,(hl)
    inc hl
    or a
    jr z,aliasFinish
    cp "."
    jr nz,aliasChar
    ld e,c
    jr aliasEmit
aliasChar:
    cp " "
    jr z,aliasEmit
    ld c,e
    inc c
aliasEmit:
    ld (de),a
    inc de
    djnz aliasNext
aliasFinish:
    ld e,c
    pop hl
    ld a,c
    sub l
    ld (hl),a
    sub 3
    ld c,a
    ld a,17
    sub c
    ld b,a
    xor a
    call fillBytes
    ld a,(hl)
    ret
screen_init:
    call TXT_INITIALISE
    ld a,1
    call #BD1C
    ld a,1
    call SCR_SET_MODE
    xor a
    ld bc,#0101
    call SCR_SET_INK
    ld a,1
    ld bc,#1818
    call SCR_SET_INK
    ld a,2
    ld bc,#1414
    call SCR_SET_INK
    ld a,3
    ld bc,#1A1A
    call SCR_SET_INK
    ld bc,#0101
    call SCR_SET_BORDER
    xor a
    call TXT_SET_PAPER
    call clearDialog
    ld a,3
    call TXT_STR_SELECT
    ld hl,#0015
    ld de,#2718
    call TXT_WIN_ENABLE
    xor a
    jp TXT_SET_PAPER
; ----------------------------------------------------------------------
; RSX name table, banner, UI text records and tables
; ----------------------------------------------------------------------
rsx_name_table:
    defb "M4 NAVIGATO","R"+#80
    defb "NA","V"+#80
    defb #00
msg_banner:
    defb #0F,2,"M4 Navigator v1.3",#0F,1," - |NAV to launch",13,10,0
missingBoardText:
    defb "Navigator needs the M4 SD commands",#00
emptyDirText:
    defb "This folder is empty",#00
    include "ram.asm"
ramImageEnd:

    include "enhanced.asm"
clearContract:
    xor a
    ld de,contract
    ld b,contractSize
    jp fillBytes
equalBlock:
    ld a,(de)
    cp (hl)
    ret nz
    inc hl
    inc de
    djnz equalBlock
    ret
    define NAVBUILD
    include "full.asm"
    include "unpack.asm"
payload equ #7450
packed:
    org payload
    include "catalogue.asm"
; The tools overlay displaces only the catalogue. Both images can use
; the file commands, handle helpers and browser state below this label.
sharedStart:
matchListedName:
    ld hl,candidate+3
    call comparePrefix
    ret nz
    ld a,(hl)
    or a
    ret

; C_RENAME follows M4ROM |REN packet order, old name then new name.
dlRename:
    push de
    ld de,ioPacket+3
    call copyString
    xor a
    ld (de),a
    inc de
    pop hl
    ld a,#0f
    jr dlCommand
dlErase:
    ld a,#0e
    ld de,ioPacket+3
dlCommand:
    ld (ioPacket+1),a
    ld a,#43
    ld (ioPacket+2),a
dlSend:
    call copyString
    xor a
    ld (de),a
    ld a,e
    sub ioPacket & 255
    ld (ioPacket),a
    jp requestStatus

    include "m4handoff.asm"
    include "library.asm"
    include "files.asm"
    include "position.asm"
    include "info.asm"
unpackEnd:
    assert unpackEnd <= #9a00
    assert (ioPacket & 255)+20 <= 256
    assert ((cartOpen+1) & 255)+20 <= 256
    assert contract+contractSize < glyphs
    assert glyphEnd <= payload
    save "build/core.bin",#c000,packed-#c000
    save "build/payload.bin",payload,unpackEnd-payload

    bank 1
    org payload
    include "disk.asm"
    include "viewer.asm"
    include "transfer.asm"
    include "pairs.asm"
toolsEnd:
    assert toolsEnd <= sharedStart
    save "build/tools.bin",payload,toolsEnd-payload
