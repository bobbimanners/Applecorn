* MAINMEM.MENU.S
* (c) Bobbi 2021 GPL3
*
* Applecorn ROM menu.  Runs in main memory.

* 13-Nov-2021 List of selected ROMs kept locally.

             ORG   ENDSYSTEM+ENDVEC-AUXMOS+MOSEND-MOSAPI+2

ROMTOTL      EQU   $0382              ; Prevent name clash
ROMTHIS      EQU   $0383
ROMADDRS     EQU   $0384              ; List of ROM filename addresses

ROMMENU      STZ   USERSEL             ; BBC BASIC by default
             LDA   #$80                ; GS: no slot selector
             STA   MENUSLOT
             SEC
             JSR   IDROUTINE
             BCC   :SCREEN
             LDA   #$FF                ; //c: no slot selector
             STA   MENUSLOT
             LDA   MACHID
             AND   #$08
             BNE   :SCREEN
             LDA   #4                  ; //e: default to slot 4
             STA   MENUSLOT
:SCREEN      LDA   #$FF
             STA   $32                 ; Monitor INVFLG: normal
             JSR   HOME
             LDA   #$3F                ; Inverse title banner
             STA   $32
             LDX   #MENUTITLE-MENUTEXT
             JSR   MENUPRINT
             LDA   #$FF
             STA   $32
             LDX   #MENUHEAD-MENUTEXT
             JSR   MENUPRINT
             LDX   #0
:DRAW        PHX
             JSR   MENUROW
             PLX
             INX
             CPX   #9
             BCC   :DRAW
             LDA   MENUSLOT
             BMI   :FOOT
             JSR   MENUDRAWSLOT
             LDX   #MENUHELP2-MENUTEXT
             JSR   MENUPRINT
:FOOT        LDA   #18
             JSR   MENUGOTO
             LDX   #MENUHELP-MENUTEXT
             JSR   MENUPRINT

:KEYIN       LDA   KEYBOARD
             BPL   :KEYIN
             STA   KBDSTRB
             AND   #$7F
             CMP   #$0D                ; Return: start
             BEQ   :ACCEPT
             CMP   #$0B                ; Up arrow
             BEQ   :UP
             CMP   #$0A                ; Down arrow
             BEQ   :DOWN
             CMP   #$08                ; Left arrow
             BEQ   :LEFT
             CMP   #$15                ; Right arrow
             BEQ   :RIGHT
             JSR   BELL
             BRA   :KEYIN
:UP          LDX   USERSEL             ; X = previously selected row
             BEQ   :KEYIN
             DEC   USERSEL
             BRA   :REDRAW
:DOWN        LDX   USERSEL
             CPX   #8
             BEQ   :KEYIN
             INC   USERSEL
:REDRAW      JSR   MENUROW             ; Unhighlight previous row
             LDX   USERSEL
             JSR   MENUROW             ; Highlight new row
             BRA   :KEYIN
:LEFT        LDA   MENUSLOT
             BMI   :KEYIN              ; No selector on GS or //c
             DEC   A
             BRA   :SLOT
:RIGHT       LDA   MENUSLOT
             BMI   :KEYIN
             INC   A
:SLOT        AND   #7                  ; Wrap in range 0..7
             STA   MENUSLOT
             JSR   MENUDRAWSLOT
             BRA   :KEYIN
:ACCEPT      LDA   MENUSLOT
             CMP   #$80                ; GS shares MOCKSLOT with SHRZP
             BEQ   :READY              ; Leave its ZP alone
             AND   #7
             LDX   MENUSLOT
             BPL   :BASE
             LDA   #0                  ; //c: disabled
:BASE        ORA   #$C0
             STZ   MOCKSLOT
             STA   MOCKSLOT+1          ; $C000 = off, $Cx00 otherwise
:READY       LDA   #20
             JSR   MENUGOTO            ; Leave room for loading dots

* Make list of ROMs
             LDX   #63
             LDA   #0
:INITLP1     STA   ROMADDRS,X
             DEX
             BPL   :INITLP1
             STX   ROMTHIS            ; Current ROM=none
             LDY   USERSEL            ; Index to ROM to load
             LDA   #0                 ; Load it to bank 0
             CPY   #6
             BCC   :INITROM2          ; <=6, single ROM
             CPY   #8
             BEQ   :INITROM2          ; =8, also single ROM
             LDA   #1                 ; Load to bank 1 and 0
             CPY   #7
             BCC   :INITROM2          ; =7, two ROMs
             LDA   #7                 ; Load to bank 7 to 0
             LDY   #0                 ; Starting at ROM 0
:INITROM2    STA   ROMTOTL
             ASL   A
             TAX                      ; X=>ROM address table
             TYA
             ASL   A
             TAY                      ; Y=>ROM addresses
:INITROM3    LDA   ROMLIST+0,Y
             STA   ROMADDRS+0,X
             LDA   ROMLIST+1,Y
             STA   ROMADDRS+1,X
             INY
             INY
             DEX
             DEX
             BPL   :INITROM3
             RTS

SELECTROM    >>>   ENTMAIN
             CMP   ROMTHIS
             BEQ   :SELECTDONE        ; Already selected
             CMP   ROMTOTL
             BCC   :GETROM
             BNE   :SELECTDONE        ; Out of range
:GETROM      PHA
             ASL   A
             TAX
             LDA   ROMADDRS+0,X       ; ROM filename
             STA   OPENPL+1
             LDA   ROMADDRS+1,X
             STA   OPENPL+2
             LDA   #$80               ; Load address $8000
             LDX   #$00
             SEC                      ; Aux memory
             JSR   LOADCODE           ; Try and fetch it
             PLA                      ; Get bank back
             BCS   :SELECTDONE        ; Failed
             STA   ROMTHIS            ; It is paged in
:SELECTDONE  >>>   XF2AUX,ROMSELDONE


* Menu rendering.  Every line ends with CR, so both the monitor
* and 80-column firmware are at column zero before MENUGOTO.
* No screen buffer, and only the two affected rows are redrawn.
MENUGOTO     STA   $25                 ; Monitor CV (vertical cursor)
             JMP   $FC22               ; VTAB: update screen row address

* X = zero-based ROM choice
MENUROW      PHX
             TXA
             CLC
             ADC   #5                  ; ROM rows 5..13
             JSR   MENUGOTO
             PLX
             LDA   #$FF
             CPX   USERSEL
             BNE   :MODE
             LDA   #$3F                ; Selected row: inverse
:MODE        STA   $32
             LDA   MENUOFFS,X
             TAX
             JSR   MENUPRINT
:PAD         LDA   #$A0                ; Fill to full bar width
             JSR   COUT1
             DEY
             BNE   :PAD
             LDA   #$FF
             STA   $32                 ; CR always in normal mode
             JMP   CROUT

MENUDRAWSLOT LDA   #15
             JSR   MENUGOTO
             LDX   #MENUSOUND-MENUTEXT
             JSR   MENUPRINT
             LDA   MENUSLOT
             ORA   #$B0                ; Slot digit (high ASCII)
             PHA
             LDA   #$3F
             STA   $32
             PLA
             JSR   COUT1
             LDA   #$FF
             STA   $32
             LDX   #MENUSUFFIX-MENUTEXT
             JSR   MENUPRINT
             JMP   CROUT

* X = byte offset into MENUTEXT; Y returns unused bar columns.
MENUPRINT    LDY   #34
:LP          LDA   MENUTEXT,X
             BEQ   :DONE
             JSR   COUT1
             INX
             DEY
             BRA   :LP
:DONE        RTS

MENUOFFS     DB    MENUROM0-MENUTEXT
             DB    MENUROM1-MENUTEXT
             DB    MENUROM2-MENUTEXT
             DB    MENUROM3-MENUTEXT
             DB    MENUROM4-MENUTEXT
             DB    MENUROM5-MENUTEXT
             DB    MENUROM6-MENUTEXT
             DB    MENUROM7-MENUTEXT
             DB    MENUROM8-MENUTEXT

MENUTEXT
MENUTITLE    ASC   "  A P P L E C O R N               "
             DB    $8D,$00
MENUHEAD     ASC   "  BBC MICRO"
             DB    $8D,$8D
             ASC   "  SELECT ROM"
             DB    $8D,$00
MENUROM0     ASC   "  BBC BASIC"
             DB    $00
MENUROM1     ASC   "  COMAL"
             DB    $00
MENUROM2     ASC   "  LISP"
             DB    $00
MENUROM3     ASC   "  FORTH"
             DB    $00
MENUROM4     ASC   "  MICROPROLOG"
             DB    $00
MENUROM5     ASC   "  BCPL"
             DB    $00
MENUROM6     ASC   "  ISO PASCAL (2 ROMS)"
             DB    $00
MENUROM7     ASC   "  ALL ABOVE (8 ROMS)"
             DB    $00
MENUROM8     ASC   "  VIEW"
             DB    $00
MENUSOUND    ASC   "  MOCKINGBOARD SLOT: < "
             DB    $00
MENUSUFFIX   ASC   " >  (0=OFF)"
             DB    $00
MENUHELP2    ASC   "  LEFT/RIGHT: SLOT"
             DB    $8D,$00
MENUHELP     ASC   "  UP/DOWN: ROM  RETURN: GO"
             DB    $8D,$00

MENUSLOT     DB    $04                ; 0..7, $80=GS, $FF=//c

ROMLIST      DW    ROM1
             DW    ROM2
             DW    ROM3
             DW    ROM4
             DW    ROM5
             DW    ROM6
             DW    ROM7
             DW    ROM8
             DW    ROM9

ROM1         STR   "BASIC2.ROM"
ROM2         STR   "COMAL.ROM"
ROM3         STR   "LISP501.ROM"
ROM4         STR   "FORTH103.ROM"
ROM5         STR   "MPROLOG310.ROM"
ROM6         STR   "BCPL700.ROM"
ROM7         STR   "PASCAL110A.ROM"
ROM8         STR   "PASCAL110B.ROM"
ROM9         STR   "VIEWA3.0.ROM"

USERSEL      DB    $00

* Load image from file into memory
* On entry: OPENPL set up to point to leafname of file to load
*           Loads file from directory applecorn started from
*           Uses BLKBUF at loading buffer
*           Load address in A,X
*           Carry set->load to aux, carry clear->load to main
LOADCODE    PHP                    ; Save carry flag
            STA   :ADDRH           ; MSB of load address
            STX   :ADDRL           ; LSB of load address
            STZ   :BLOCKS

            LDX   #0
:LP1        LDA   CMDPATH+1,X      ; Copy Applecorn path to MOSFILE
            STA   MOSFILE2+1,X
            INX
            CPX   CMDPATH
            BCC   :LP1
:LP2        DEX
            LDA   MOSFILE2+1,X
            CMP   #'/'
            BNE   :LP2
            LDA   OPENPL+1
            STA   A1L
            LDA   OPENPL+2
            STA   A1H
            LDY   #1
            LDA   (A1L),Y
            CMP   #'/'
            BEQ   :L4              ; Already absolute path
:LP3        LDA   (A1L),Y
            STA   MOSFILE2+2,X
            INX
            INY
            TYA
            CMP   (A1L)
            BCC   :LP3
            BEQ   :LP3
            INX
            STX   MOSFILE2+0
            LDA   #<MOSFILE2       ; Point to absolute path
            STA   OPENPL+1
            LDA   #>MOSFILE2
            STA   OPENPL+2

:L4         JSR   OPENFILE         ; Open ROM file
            BCC   :S1
            PLP
            BCC   :L1A             ; Load to main, report error
            RTS                    ; Load to aux, return CS=Failed
:L1A        LDX   #$00
:L1B        LDA   :CANTOPEN,X      ; Part one of error msg
            BEQ   :S0
            JSR   COUT1
            INX
            BRA   :L1B
:S0         LDA   OPENPL+1         ; Print filename
            STA   A1L
            LDA   OPENPL+2
            STA   A1H
            LDY   #$00
            LDA   (A1L),Y
            STA   :LEN
:L1C        CPY   :LEN
            BEQ   :ERR1
            INY
            LDA   (A1L),Y
            JSR   COUT1
            BRA   :L1C
:ERR1       JSR   CROUT
            JSR   BELL
:SPIN       BRA   :SPIN
:S1         LDA   OPENPL+5         ; File reference number
            STA   READPL+1
:L2         PLP
            PHP
            BCS   :L2A             ; Loading to aux, skip dots
            LDA   #'.'+$80         ; Print progress dots
            JSR   COUT1
:L2A        JSR   RDFILE           ; Read file block by block
            BCS   :CLOSE           ; EOF (0 bytes left) or some error
            LDA   #<BLKBUF         ; Source start addr -> A1L,A1H
            STA   A1L
            LDA   #>BLKBUF
            STA   A1H
            LDA   #<BLKBUFEND      ; Source end addr -> A2L,A2H
            STA   A2L
            LDA   #>BLKBUFEND
            STA   A2H
            LDA   :ADDRL           ; Dest in aux -> A4L, A4H
            STA   A4L
            LDA   :ADDRH
            LDX   :BLOCKS
:L3         CPX   #$00
            BEQ   :S2
            INC
            INC
            DEX
            BRA   :L3
:S2         STA   A4H
            PLP                    ; Recover carry flag
            PHP
            BCS   :TOAUX
            JSR   MEMCPY           ; Destination in main mem
            BRA   :S3
:TOAUX      JSR   AUXMOVE          ; Carry already set (so to aux)
:S3         INC   :BLOCKS
            BRA   :L2
:CLOSE      LDA   OPENPL+5         ; File reference number
            STA   CLSPL+1
            JSR   CLSFILE
            JSR   CROUT
            PLP
            CLC                    ; CC=Ok
            RTS
:ADDRL      DB    $00              ; Destination address (LSB)
:ADDRH      DB    $00              ; Destination address (MSB)
:BLOCKS     DB    $00              ; Counter for blocks read
:LEN        DB    $00              ; Length of filename
:CANTOPEN   ASC   "Unable to open "
            DB    $00





