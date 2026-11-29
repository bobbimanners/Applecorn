* AUXMEM.TELETEXT.S
* Applecorn MODE 7 on the IIgs -- phase 2 (alpha colours).
* Raw 40x25 screen in MAIN RAM. The SHR bitmap is only a rendering.
* $4000 is in the original, now dead, main-memory MOS staging image.
* No use of the GS-only path on the //e or //c.

TTBUFFER      EQU   $4000
TTBUFEND      EQU   TTBUFFER+1000

* A = absolute row (0..24); X preserved; Y = absolute text column.
* VDUADDR = TTBUFFER+40*A. Leave VDUBANK alone (GS machine flag).
TTROWADDR     STA   VDUADDR
              ASL
              ASL
              CLC
              ADC   VDUADDR          ; row*5 fits in 8 bits
              STZ   VDUADDR+1
              ASL
              ROL   VDUADDR+1
              ASL
              ROL   VDUADDR+1
              ASL
              ROL   VDUADDR+1        ; row*40, 16 bits
              STA   VDUADDR
              LDA   VDUADDR+1
              ORA   #>TTBUFFER       ; buffer aligned at $4000
              STA   VDUADDR+1
              LDY   VDUTEXTX
              RTS

* A = original character. Retain all eight bits for subsequent phases.
* Store original byte. An attribute change can affect the rest of the row.
TTPUTCHAR     PHA
              LDA   VDUTEXTY
              JSR   TTROWADDR
              >>>   RDMAIN
              LDA   (VDUADDR),Y
              >>>   RDAUX
              AND   #$60
              TAX                    ; Zero for a control code
              PLA
              >>>   WRTMAIN
              STA   (VDUADDR),Y
              >>>   WRTAUX
              CPX   #0
              BEQ   TTREDRAW
              AND   #$60
              BEQ   TTREDRAW
              LDA   VDUTEXTX
              ORA   #$40
              TAY
              BRA   TTROWRENDER

* Cursor removal also enters here. Ignore A, use authoritative RAM.
* Y bit 7 = render exactly one cell; otherwise redraw to column 39.
TTDRAWCHAR    LDA   VDUTEXTX
              ORA   #$80
              TAY
              BRA   TTROWRENDER
TTREDRAW      LDY   VDUTEXTX
TTROWRENDER   LDA   VDUTEXTY
TTRUN         >>>   XF2MAIN,TTRENDERM
TTRENDERRET   >>>   ENTAUX
              RTS

* Match GETCHRC/OSBYTE &87 return convention: A=X=raw char, Y=mode.
TTGETCHAR     LDA   VDUTEXTY
              JSR   TTROWADDR
              >>>   RDMAIN
              LDA   (VDUADDR),Y
              >>>   RDAUX
              LDY   VDUMODE
              TAX
              SEC                    ; same carry as 40-col main screen
              RTS

* Clear to the right edge of the text window, inclusive.
* Bitmap clear uses the same current row and column as raw RAM clear.
TTCLEAR       LDA   VDUTEXTY
              JSR   TTROWADDR
              CPY   TXTWINRGT
              BCC   :CLEAR
              BNE   :DONE
:CLEAR        >>>   WRTMAIN
              LDA   #$20
:LOOP         STA   (VDUADDR),Y
              CPY   TXTWINRGT
              BEQ   :LAST
              INY
              BRA   :LOOP
:LAST         >>>   WRTAUX
:DONE         JMP   TTREDRAW

* DOSCR1LINE has set up both row pointers and incremented TXTWINRGT.
* Copy just the active window. Existing SHR bitmap scroll follows.
* SCR1LNDONE restores the original row number from the stack.
TTCOPYLINE    LDY   TXTWINLFT
              >>>   WRTMAIN
              STZ   RDMAINRAM
:LOOP         LDA   (VDUADDR),Y
              STA   (VDUADDR2),Y
              INY
              CPY   TXTWINRGT
              BCC   :LOOP
              STZ   RDCARDRAM
              >>>   WRTAUX
              JMP   SCR1LNDONE

* VDU31 coordinates are relative to the active text window.
* Reject both coordinates if either is outside it. No partial move.
TTTAB         LDA   VDUQ+8
              CLC
              ADC   TXTWINTOP
              BCS   :DONE
              CMP   TXTWINBOT
              BCC   :YOK
              BNE   :DONE
:YOK          TAY
              LDA   VDUQ+7
              CLC
              ADC   TXTWINLFT
              BCS   :DONE
              CMP   TXTWINRGT
              BCC   :XOK
              BNE   :DONE
:XOK          STA   VDUTEXTX
              STY   VDUTEXTY
:DONE         RTS

* OSBYTE &86: POS/VPOS relative to the text window.
TTGETPOS      LDA   VDUTEXTY
              SEC
              SBC   TXTWINTOP
              TAY
              LDA   VDUTEXTX
              SEC
              SBC   TXTWINLFT
              TAX
              SEC
              RTS

* Full-width scroll can copy the pixels: row attributes remain identical.
* A partial scroll changes the attribute context on the destination row.
* Return carry set only for a partial-width GS MODE 7 scroll.
TTSCROLLCHECK LDA   VDUSCREEN
              CMP   #$60
              BNE   :NO
              LDA   TXTWINLFT
              BNE   :YES
              LDA   TXTWINRGT
              CMP   #39
              BNE   :YES
:NO           CLC
              RTS
:YES          SEC
              RTS

* A=destination row. Redraw suffix from left edge of window, not just
* the window itself; attributes can affect cells beyond its right edge.
TTSCROLLROW   PHX
              PHY
              LDY   TXTWINLFT
              JSR   TTRUN
              PLY
              PLX
              RTS
