* MAINMEM.MENU.S
* (c) Bobbi 2021 GPL3
*
* Applecorn ROM menu.  Runs in main memory.

* 13-Nov-2021 List of selected ROMs kept locally.

                    ORG   ENDSYSTEM+ENDVEC-AUXMOS+MOSEND-MOSAPI+2

ROMTOTL             EQU   $0382                ; Prevent name clash
ROMTHIS             EQU   $0383
ROMADDRS            EQU   $0384                ; List of ROM filename addresses

ROMMENU             STZ   USERSEL              ; BBC BASIC by default
                    LDA   #$80                 ; GS: no slot selector
                    STA   MENUSLOT
                    SEC
                    JSR   IDROUTINE
                    BCC   _SCREEN
                    LDA   #$FF                 ; //c: no slot selector
                    STA   MENUSLOT
                    LDA   MACHID
                    AND   #$08
                    BNE   _SCREEN
                    LDA   #4                   ; //e: default to slot 4
                    STA   MENUSLOT
_SCREEN             LDA   #$FF
                    STA   $32                  ; Monitor INVFLG: normal
                    JSR   HOME
                    STA   SETALTCHAR           ; $C00F: inverse lowercase
                    LDA   #$3F                 ; Inverse title banner
                    STA   $32
                    LDX   #<MENUTITLE
                    LDA   #>MENUTITLE
                    JSR   MENUPRINT
                    LDA   #$FF
                    STA   $32
                    LDX   #<MENUHEAD
                    LDA   #>MENUHEAD
                    JSR   MENUPRINT
                    LDX   #0
MENULISTLOOP          PHX
                    JSR   MENUROW
                    PLX
                    INX
                    CPX   #9
                    BCC   MENULISTLOOP
                    LDA   MENUSLOT
                    BMI   _FOOT
                    JSR   MENUDRAWSLOT
_FOOT               LDA   #18
                    JSR   MENUGOTO
                    LDX   #<MENUHELP
                    LDA   #>MENUHELP
                    JSR   MENUPRINT

_KEYIN              LDA   KEYBOARD
                    BPL   _KEYIN
                    STA   KBDSTRB
                    AND   #$7F
                    CMP   #$0D                 ; Return: start
                    BEQ   _ACCEPT
                    CMP   #$0B                 ; Up arrow
                    BEQ   _UP
                    CMP   #$0A                 ; Down arrow
                    BEQ   _DOWN
                    CMP   #$08                 ; Left arrow
                    BEQ   MENULEFTKEY
                    CMP   #$15                 ; Right arrow
                    BEQ   _RIGHT
                    JSR   BELL
                    BRA   _KEYIN
_UP                 LDX   USERSEL              ; X = previously selected row
                    BEQ   _KEYIN
                    DEC   USERSEL
                    BRA   _REDRAW
_DOWN               LDX   USERSEL
                    CPX   #8
                    BEQ   _KEYIN
                    INC   USERSEL
_REDRAW             JSR   MENUROW              ; Unhighlight previous row
                    LDX   USERSEL
                    JSR   MENUROW              ; Highlight new row
                    BRA   _KEYIN
MENULEFTKEY          LDA   MENUSLOT
                    BMI   _KEYIN               ; No selector on GS or //c
                    DEC   A
                    BRA   _SLOT
_RIGHT              LDA   MENUSLOT
                    BMI   _KEYIN
                    INC   A
_SLOT               AND   #7                   ; Wrap in range 0..7
                    STA   MENUSLOT
                    JSR   MENUDRAWSLOT
                    BRA   _KEYIN
_ACCEPT             LDA   MENUSLOT
                    CMP   #$80                 ; GS shares MOCKSLOT with SHRZP
                    BEQ   _READY               ; Leave its ZP alone
                    AND   #7
                    LDX   MENUSLOT
                    BPL   _BASE
                    LDA   #0                   ; //c: disabled
_BASE               ORA   #$C0
                    STZ   MOCKSLOT
                    STA   MOCKSLOT+1            ; $C000 = off, $Cx00 otherwise
_READY              LDA   #20
                    JSR   MENUGOTO             ; Leave room for loading dots

* Make list of ROMs
                    LDX   #63
                    LDA   #0
_INITLP1            STA   ROMADDRS,X
                    DEX
                    BPL   _INITLP1
                    STX   ROMTHIS              ; Current ROM=none
                    LDY   USERSEL              ; Index to ROM to load
                    LDA   #0                   ; Load it to bank 0
                    CPY   #6
                    BCC   _INITROM2            ; <=6, single ROM
                    CPY   #8
                    BEQ   _INITROM2            ; =8, also single ROM
                    LDA   #1                   ; Load to bank 1 and 0
                    CPY   #7
                    BCC   _INITROM2            ; =7, two ROMs
                    LDA   #7                   ; Load to bank 7 to 0
                    LDY   #0                   ; Starting at ROM 0
_INITROM2           STA   ROMTOTL
                    ASL   A
                    TAX                        ; X=>ROM address table
                    TYA
                    ASL   A
                    TAY                        ; Y=>ROM addresses
_INITROM3           LDA   ROMLIST+0,Y
                    STA   ROMADDRS+0,X
                    LDA   ROMLIST+1,Y
                    STA   ROMADDRS+1,X
                    INY
                    INY
                    DEX
                    DEX
                    BPL   _INITROM3
                    RTS

SELECTROM           >>>   ENTMAIN
                    CMP   ROMTHIS
                    BEQ   _SELECTDONE          ; Already selected
                    CMP   ROMTOTL
                    BCC   _GETROM
                    BNE   _SELECTDONE          ; Out of range
_GETROM             PHA
                    ASL   A
                    TAX
                    LDA   ROMADDRS+0,X          ; ROM filename
                    STA   OPENPL+1
                    LDA   ROMADDRS+1,X
                    STA   OPENPL+2
                    LDA   #$80                 ; Load address $8000
                    LDX   #$00
                    SEC                        ; Aux memory
                    JSR   LOADCODE             ; Try and fetch it
                    PLA                        ; Get bank back
                    BCS   _SELECTDONE          ; Failed
                    STA   ROMTHIS              ; It is paged in
_SELECTDONE         >>>   XF2AUX,ROMSELDONE


* Menu rendering.  Every line ends with CR, so both the monitor
* and 80-column firmware are at column zero before MENUGOTO.
* No screen buffer, and only the two affected rows are redrawn.
MENUGOTO            STA   $25                  ; Monitor CV (vertical cursor)
                    JMP   $FC22                ; VTAB: update screen row address

* X = zero-based ROM choice
MENUROW             PHX
                    TXA
                    CLC
                    ADC   #5                   ; ROM rows 5..13
                    JSR   MENUGOTO
                    PLX
                    LDA   #$FF
                    CPX   USERSEL
                    BNE   _MODE
                    LDA   #$3F                 ; Selected row: inverse
_MODE               STA   $32
                    TXA
                    ASL   A
                    TAY
                    LDA   MENUOFFS+1,Y
                    LDX   MENUOFFS,Y
                    JSR   MENUPRINT
                    CPY   #0                   ; No padding if bar already full
                    BEQ   MENUPADEND
_PAD                LDA   #$A0                 ; Fill to full bar width
                    JSR   COUT1
                    DEY
                    BNE   _PAD
MENUPADEND          LDA   #$FF
                    STA   $32                  ; CR always in normal mode
                    JMP   CROUT

MENUDRAWSLOT        LDA   #15
                    JSR   MENUGOTO
                    LDX   #<MENUSOUND
                    LDA   #>MENUSOUND
                    JSR   MENUPRINT
                    LDA   MENUSLOT
                    ORA   #$B0                 ; Slot digit (high ASCII)
                    PHA
                    LDA   #$3F
                    STA   $32
                    PLA
                    JSR   COUT1
                    LDA   #$FF
                    STA   $32
                    LDX   #<MENUSUFFIX
                    LDA   #>MENUSUFFIX
                    JSR   MENUPRINT
                    JMP   CROUT

* A = high byte of string address; X = low byte.
* Y returns unused bar columns (zero if string is 34 chars or longer).
MENUPRINT           STX   MENUCHAR+1
                    STA   MENUCHAR+2
                    LDX   #0
                    LDY   #34
MENUCHAR            LDA   $FFFF,X              ; Address patched above
                    BEQ   MENUPRINTDONE
                    JSR   MENUCOUT
                    INX
                    CPY   #0
                    BEQ   MENUCHAR
                    DEY
                    BRA   MENUCHAR
MENUPRINTDONE       RTS

* Preserve uppercase inverse (avoid MouseText) while allowing
* inverse lowercase and the remaining $60-$7F characters.
* A = high-ASCII character; X and Y preserved by COUT1.
MENUCOUT            BIT   $32                  ; Normal video?
                    BMI   MENUCOUTNORMAL
                    CMP   #$E0                 ; Lowercase / ASCII $60-$7F?
                    BCC   MENUCOUTNORMAL
                    PHA
                    LDA   #$7F                 ; Preserve bit 6 for lowercase
                    STA   $32
                    PLA
                    JSR   COUT1
                    LDA   #$3F                 ; Restore inverse mask
                    STA   $32
                    RTS
MENUCOUTNORMAL      JMP   COUT1

MENUOFFS            DW    MENUROM0
                    DW    MENUROM1
                    DW    MENUROM2
                    DW    MENUROM3
                    DW    MENUROM4
                    DW    MENUROM5
                    DW    MENUROM6
                    DW    MENUROM7
                    DW    MENUROM8

MENUTEXT
MENUTITLE           ASC   "  A P P L E C O R N               "
                    DB    $8D,$00
MENUHEAD            ASC   "  BBC Microcomputer"
                    DB    $8D,$8D
                    ASC   "  Select ROM [Up/Down]:"
                    DB    $8D,$00
MENUROM0            ASC   "  BBC BASIC"
                    DB    $00
MENUROM1            ASC   "  COMAL"
                    DB    $00
MENUROM2            ASC   "  LISP"
                    DB    $00
MENUROM3            ASC   "  FORTH"
                    DB    $00
MENUROM4            ASC   "  MicroProlog"
                    DB    $00
MENUROM5            ASC   "  BCPL"
                    DB    $00
MENUROM6            ASC   "  ISO Pascal (2 ROMs)"
                    DB    $00
MENUROM7            ASC   "  All the above (8 ROMs)"
                    DB    $00
MENUROM8            ASC   "  View wordprocessor"
                    DB    $00
MENUSOUND           ASC   "  Mockingboard [Left/Right]: <"
                    DB    $00
MENUSUFFIX          ASC   "> (0=Off)"
                    DB    $00
MENUHELP            ASC   "  Up/Down: ROM,  Return: Go"
                    DB    $8D,$00

MENUSLOT            DB    $04                  ; 0..7, $80=GS, $FF=//c

ROMLIST             DW    ROM1
                    DW    ROM2
                    DW    ROM3
                    DW    ROM4
                    DW    ROM5
                    DW    ROM6
                    DW    ROM7
                    DW    ROM8
                    DW    ROM9

ROM1                STR   "BASIC2.ROM"
ROM2                STR   "COMAL.ROM"
ROM3                STR   "LISP501.ROM"
ROM4                STR   "FORTH103.ROM"
ROM5                STR   "MPROLOG310.ROM"
ROM6                STR   "BCPL700.ROM"
ROM7                STR   "PASCAL110A.ROM"
ROM8                STR   "PASCAL110B.ROM"
ROM9                STR   "VIEWA3.0.ROM"

USERSEL             DB    $00

* Load image from file into memory
* On entry: OPENPL set up to point to leafname of file to load
*           Loads file from directory applecorn started from
*           Uses BLKBUF at loading buffer
*           Load address in A,X
*           Carry set->load to aux, carry clear->load to main
LOADCODE            PHP                        ; Save carry flag
                    STA   _ADDRH               ; MSB of load address
                    STX   _ADDRL               ; LSB of load address
                    STZ   MENUBLOCKCOUNT

                    LDX   #0
_LP1                LDA   CMDPATH+1,X          ; Copy Applecorn path to MOSFILE
                    STA   MOSFILE2+1,X
                    INX
                    CPX   CMDPATH
                    BCC   _LP1
_LP2                DEX
                    LDA   MOSFILE2+1,X
                    CMP   #'/'
                    BNE   _LP2
                    LDA   OPENPL+1
                    STA   A1L
                    LDA   OPENPL+2
                    STA   A1H
                    LDY   #1
                    LDA   (A1L),Y
                    CMP   #'/'
                    BEQ   MENULOADOPEN           ; Already absolute path
_LP3                LDA   (A1L),Y
                    STA   MOSFILE2+2,X
                    INX
                    INY
                    TYA
                    CMP   (A1L)
                    BCC   _LP3
                    BEQ   _LP3
                    INX
                    STX   MOSFILE2+0
                    LDA   #<MOSFILE2            ; Point to absolute path
                    STA   OPENPL+1
                    LDA   #>MOSFILE2
                    STA   OPENPL+2

MENULOADOPEN          JSR   OPENFILE             ; Open ROM file
                    BCC   MENULOADREAD
                    PLP
                    BCC   _L1A                 ; Load to main, report error
                    RTS                        ; Load to aux, return CS=Failed
_L1A                LDX   #$00
_L1B                LDA   _CANTOPEN,X          ; Part one of error msg
                    BEQ   MENUPRINTFILE
                    JSR   COUT1
                    INX
                    BRA   _L1B
MENUPRINTFILE          LDA   OPENPL+1             ; Print filename
                    STA   A1L
                    LDA   OPENPL+2
                    STA   A1H
                    LDY   #$00
                    LDA   (A1L),Y
                    STA   _LEN
_L1C                CPY   _LEN
                    BEQ   _ERR1
                    INY
                    LDA   (A1L),Y
                    JSR   COUT1
                    BRA   _L1C
_ERR1               JSR   CROUT
                    JSR   BELL
_SPIN               BRA   _SPIN
MENULOADREAD          LDA   OPENPL+5             ; File reference number
                    STA   READPL+1
MENULOADLOOP          PLP
                    PHP
                    BCS   _L2A                 ; Loading to aux, skip dots
                    LDA   #'.'+$80             ; Print progress dots
                    JSR   COUT1
_L2A                JSR   RDFILE               ; Read file block by block
                    BCS   MENULOADDONE           ; EOF (0 bytes left) or some error
                    LDA   #<BLKBUF            ; Source start addr -> A1L,A1H
                    STA   A1L
                    LDA   #>BLKBUF
                    STA   A1H
                    LDA   #<BLKBUFEND            ; Source end addr -> A2L,A2H
                    STA   A2L
                    LDA   #>BLKBUFEND
                    STA   A2H
                    LDA   _ADDRL               ; Dest in aux -> A4L, A4H
                    STA   A4L
                    LDA   _ADDRH
                    LDX   MENUBLOCKCOUNT
MENUBLOCKLOOP          CPX   #$00
                    BEQ   MENUBLOCKDONE
                    INC
                    INC
                    DEX
                    BRA   MENUBLOCKLOOP
MENUBLOCKDONE          STA   A4H
                    PLP                        ; Recover carry flag
                    PHP
                    BCS   _TOAUX
                    JSR   MEMCPY               ; Destination in main mem
                    BRA   MENUNEXTBLOCK
_TOAUX              JSR   AUXMOVE              ; Carry already set (so to aux)
MENUNEXTBLOCK          INC   MENUBLOCKCOUNT
                    BRA   MENULOADLOOP
MENULOADDONE          LDA   OPENPL+5             ; File reference number
                    STA   CLSPL+1
                    JSR   CLSFILE
                    JSR   CROUT
                    PLP
                    CLC                        ; CC=Ok
                    RTS
_ADDRL              DB    $00                  ; Destination address (LSB)
_ADDRH              DB    $00                  ; Destination address (MSB)
MENUBLOCKCOUNT          DB    $00                  ; Counter for blocks read
_LEN                DB    $00                  ; Length of filename
_CANTOPEN           ASC   "Unable to open "
                    DB    $00
