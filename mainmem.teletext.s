* MAINMEM.TELETEXT.S
* IIgs MODE 7, phase 4 -- double height, conceal and palette flash.
* The 40x25 raw buffer in main RAM is authoritative.
* Reuse the 320-mode expanded font at $E1:A000, but not the mutable
* global SHR colour masks. No additional ZP allocations.
*
* Entry A=absolute row, Y=first column (bit 7 = single cell only).
* XFER preserves A,Y, but uses X for stack/bank switching.
TTRENDERM     >>>   ENTMAIN
              SEI                    ; Native glyph loop and private state
              CLD
              STA   TTROW5
              TYA
              AND   #$3F
              STA   TTSTART
              CPY   #$40
              BCS   :SINGLE
              LDA   #39
:SINGLE       STA   TTEND
TTROWBEGIN    LDA   TTROW5
              ASL
              ASL
              CLC
              ADC   TTROW5           ; row*5 (0..120)
              PHA
              CLC
              ADC   #$20
              STA   TTDST+1          ; row*$500+$2000
              STZ   TTDST
              PLA
              CLC
              XCE                    ; native, 8-bit indexes
              REP   #$20
              MX    %01
              AND   #$00FF
              ASL
              ASL
              ASL                    ; row*40
              CLC
              ADC   #TTBUFFER
              STA   TTREAD+1         ; patch absolute read base
              STA   TTLOOKHOLD+1
              SEC
              XCE                    ; emulation, 8-bit A,X,Y
              MX    %11
* For a printable write, check whether held graphics can depend on it.
* Y=$40+column: write; Y=$80+column: cursor redraw; Y=column: suffix.
* A row without HOLD retains the fast single-cell path.
              CPY   #$40
              BCC   TTSCANSTART
              CPY   #$80
              BCS   TTSCANSTART
              LDX   #39
TTLOOKHOLD    LDA   TTBUFFER,X       ; operand patched with TTREAD
              AND   #$7F
              CMP   #$1E
              BEQ   :FOUND
              DEX
              BPL   TTLOOKHOLD
              BRA   TTSCANSTART
:FOUND        LDA   #39
              STA   TTEND
TTSCANSTART   LDA   #$77
              STA   TTFG
              LDX   TTROW5
              LDA   TTROWFLAGS,X
              STA   TTLOWER
              STZ   TTHEIGHT
              STZ   TTWASDH
              STZ   TTCONCEAL
              STZ   TTFLASH
              STZ   TTBG
              STZ   TTGFX
              STZ   TTSEP
              STZ   TTHOLD
              LDA   #$20
              STA   TTHELD
              LDX   #0

* Decode every cell from column zero, even when it is not being drawn.
* Bit 7 is ignored by the character generator (raw RAM is unchanged).
TTREAD        LDA   TTBUFFER,X       ; operand patched above
              AND   #$7F
              CMP   #$20
              BCC   :CTRL
              BIT   #$20             ; $20-$3F/$60-$7F are mosaics
              BEQ   :ALPHA
              LDY   TTGFX
              BEQ   :ALPHA
              ORA   TTSEP            ; remember separation with held glyph
              STA   TTHELD
              JSR   TTMAYMOSAIC
              BRA   :NEXT
:ALPHA        LDY   TTGFX            ; $40-$5F blast through in graphics
              BNE   :TEXT
              LDY   #$20
              STY   TTHELD
:TEXT         JSR   TTMAYDRAW
              BRA   :NEXT
:CTRL         JSR   TTCONTROL
:NEXT         CPX   TTEND
              BEQ   :DONE
              INX
              LDA   TTDST
              CLC
              ADC   #4
              STA   TTDST
              BRA   TTREAD
:DONE         LDA   TTEND
              CMP   #39
              BNE   :RETURN
              LDX   TTROW5
              CPX   #24
              BEQ   :RETURN
              INX
              LDA   TTLOWER
              EOR   #1
              AND   TTWASDH
              CMP   TTROWFLAGS,X
              BEQ   :RETURN
              STA   TTROWFLAGS,X
              STX   TTROW5
              STZ   TTSTART
              LDY   #0
              JMP   TTROWBEGIN
:RETURN       >>>   XF2AUX,TTRENDERRET

* A=7-bit control code. Background and HOLD take effect in this cell;
* foreground, graphics/alpha, separation and RELEASE affect later cells.
* Held glyphs retain the separation mode in which they were received.
TTCONTROL     PHA
              CMP   #$09
              BNE   :CONCEAL
              STZ   TTFLASH           ; steady is set-at
:CONCEAL      CMP   #$18
              BNE   :BLACK
              STA   TTCONCEAL        ; conceal is set-at
:BLACK        CMP   #$1C
              BNE   :NEWBG
              STZ   TTBG
:NEWBG        CMP   #$1D
              BNE   :HOLD
              LDA   TTFG
              STA   TTBG
              BRA   :DISPLAY
:HOLD         CMP   #$1E
              BNE   :DISPLAY
              INC   A
              STA   TTHOLD
:DISPLAY      PLA
              PHA
              CMP   #$0C
              BEQ   :HEIGHTTEST
              CMP   #$0D
              BNE   :HELD
:HEIGHTTEST   AND   #1
              CMP   TTHEIGHT
              BNE   :BLANK          ; changing height cancels held glyph
:HELD         LDA   TTGFX
              BEQ   :BLANK
              LDA   TTHOLD
              BEQ   :BLANK
              LDA   TTHELD
              JSR   TTMAYMOSAIC
              BRA   :AFTER
:BLANK        LDA   #$20
              STA   TTHELD
              JSR   TTMAYDRAW
:AFTER        PLA
              CMP   #1
              BCC   :OTHER
              CMP   #8
              BCC   :COLOUR
              CMP   #$11
              BCC   :OTHER
              CMP   #$18
              BCS   :OTHER
:COLOUR       PHA
              AND   #$10
              STA   TTGFX
              PLA
              AND   #7
              TAY
              LDA   TTCOLOURS,Y
              STA   TTFG
              STZ   TTCONCEAL
              RTS
:OTHER        CMP   #8
              BNE   :NORMAL
              STA   TTFLASH
              RTS
:NORMAL       CMP   #$0C
              BNE   :DOUBLE
              STZ   TTHEIGHT
              RTS
:DOUBLE       CMP   #$0D
              BNE   :SEP0
              LDA   #1
              STA   TTHEIGHT
              STA   TTWASDH
              RTS
:SEP0         CMP   #$19
              BNE   :SEP
              STZ   TTSEP
              RTS
:SEP          CMP   #$1A
              BNE   :RELEASE
              LDA   #$80
              STA   TTSEP
              RTS
:RELEASE      CMP   #$1F
              BNE   :DONE
              STZ   TTHOLD
:DONE         RTS

* Shared visible-cell dispatcher. Preserve the serial foreground while
* substituting background for concealed cells or a flash palette index.
TTMAYDRAW     CLC
              BRA   TTMCELL
TTMAYMOSAIC   SEC
TTMCELL       PHP
              CPX   TTSTART
              BCS   :DRAW
              PLP
              RTS
:DRAW         PHA
              LDA   TTFG
              PHA
              LDA   TTCONCEAL
              BNE   :HIDE
              LDA   TTLOWER
              BEQ   :FLASH
              LDA   TTHEIGHT
              BNE   :FLASH
:HIDE         LDA   TTBG
              STA   TTFG
              BRA   :GO
:FLASH        LDA   TTFLASH
              BEQ   :GO
              JSR   TTFLASHFG
:GO           PLA
              TAY                    ; save original FG across draw
              PLA                    ; glyph
              PLP                    ; original kind, carry preserved below
              PHY
              BCS   :MOSAIC
              JSR   TTDRAWGLYPH
              BRA   :RESTORE
:MOSAIC       JSR   TTDRAWMOSAIC
:RESTORE      PLA
              STA   TTFG
              LDA   TTHEIGHT
              BEQ   :DONE
              JSR   TTSTRETCH
:DONE         RTS

* Render double height by expanding four scanlines in place. For the
* upper half copy bottom-up; for the lower half copy top-down, so no
* unread source pixels are overwritten. No font duplication.
TTSTRETCH     PHX
              LDA   TTLOWER
              CLC
              XCE
              REP   #$30
              MX    %00
              AND   #$00FF
              BNE   :BOTTOM
              LDA   #$FEC0           ; destination step -320
              STA   TTSTRDX+1
              LDA   #$FF60           ; source step -160
              STA   TTSTRDY+1
              LDA   TTDST
              CLC
              ADC   #480             ; source scanline 3
              TAY
              CLC
              ADC   #480             ; destination scanline 6
              TAX
              BRA   :READY
:BOTTOM       LDA   #320
              STA   TTSTRDX+1
              LDA   #160
              STA   TTSTRDY+1
              LDX   TTDST
              TXA
              CLC
              ADC   #640             ; source scanline 4
              TAY
:READY        PHB
              PEA   #$E1E1
              PLB
              PLB
              LDA   #4
              PHA
TTSTRLOOP     LDA   $0000,Y
              STAL  $E10000,X
              STAL  $E100A0,X
              LDA   $0002,Y
              STAL  $E10002,X
              STAL  $E100A2,X
              TXA
              CLC
TTSTRDX       ADC   #320
              TAX
              TYA
              CLC
TTSTRDY       ADC   #160
              TAY
              PLA
              DEC   A
              BEQ   TTSTRDONE
              PHA
              BRA   TTSTRLOOP
TTSTRDONE     PLB
              SEC
              XCE
              MX    %11
              PLX
              RTS

* Reset at GS MODE 7 entry, before VDU12. Clear old raw screen too.
TTRESET       LDA   TTACTIVE
              CMP   #$60
              BNE   :DONE
              PHP
              SEI
              STZ   TTTICK
              LDX   #24
:FLAGS        STZ   TTROWFLAGS,X
              DEX
              BPL   :FLAGS
              LDX   #14
              LDA   #$FF
:PAIRS        STA   TTFPAIR,X
              DEX
              DEX
              BPL   :PAIRS
              CLC
              XCE
              REP   #$30
              MX    %00
              LDA   #$2020
              LDX   #998
:BUF          STA   TTBUFFER,X
              DEX
              DEX
              BPL   :BUF
              SEC
              XCE
              MX    %11
              PLP
:DONE         RTS

* 8 extra SHR palette entries, allocated by (FG,BG) pair. Entries are
* never reassigned until MODE 7 is reselected; this avoids changing
* the colours of existing pixels. Overflow falls back to steady.
* X is the serial column and must be preserved.
TTFLASHFG     PHX
              LDA   TTFG
              AND   #$70
              STA   TTPAIR
              LDA   TTBG
              AND   #7
              ORA   TTPAIR
              STA   TTPAIR
              LDX   #0
:LOOK         LDA   TTFPAIR,X
              CMP   TTPAIR
              BEQ   :GOT
              CMP   #$FF
              BEQ   :NEW
              INX
              INX
              CPX   #16
              BCC   :LOOK
              BRA   :DONE
:NEW          LDA   TTPAIR
              STA   TTFPAIR,X
              JSR   TTFLASHPAL
:GOT          TXA
              LSR
              TAY
              LDA   TTFCOLOURS,Y
              STA   TTFG
:DONE         PLX
              RTS

* X=even offset into palette/pair table. Main bank, emulation mode.
TTFLASHPAL    LDA   TTFPAIR,X
              CMP   #$FF
              BEQ   :DONE
              LDY   TTTICK
              CPY   #96
              BCS   :BG
              LSR
              LSR
              LSR
              LSR
:BG           AND   #7
              ASL
              TAY
              LDA   PALETTE320,Y
              STAL  $E19E10,X
              LDA   PALETTE320+1,Y
              STAL  $E19E11,X
:DONE         RTS

* Called from the GS 100 Hz Ensoniq interrupt only. No bank transfers,
* no screen redraw, no renderer state touched. 96 on / 32 off ticks.
TTFLASHTICK   LDA   TTACTIVE
              CMP   #$60
              BNE   :DONE
              INC   TTTICK
              LDA   TTTICK
              AND   #$7F
              STA   TTTICK
              BEQ   :UPDATE
              CMP   #96
              BNE   :DONE
:UPDATE       LDX   #14
:LOOP         JSR   TTFLASHPAL
              DEX
              DEX
              BPL   :LOOP
:DONE         RTS

TTROWFLAGS    EQU   $4400+0  ; Reclaimed main-memory workspace
TTLOWER       EQU   $4400+25  ; Reclaimed main-memory workspace
TTHEIGHT      EQU   $4400+26  ; Reclaimed main-memory workspace
TTWASDH       EQU   $4400+27  ; Reclaimed main-memory workspace
TTFLASH       EQU   $4400+28  ; Reclaimed main-memory workspace
TTCONCEAL     EQU   $4400+29  ; Reclaimed main-memory workspace
TTACTIVE      DB    0
TTTICK        DB    0
TTPAIR        EQU   $4400+30  ; Reclaimed main-memory workspace
TTFPAIR       EQU   $4400+31  ; Reclaimed main-memory workspace
TTFCOLOURS    HEX   8899AABBCCDDEEFF

* For each exploded-font word P:
*    result = (P AND (foreground XOR background)) XOR background
* Patch two immediate operands in the pixel loop. They live in MAIN,
* so they are still fetched correctly when DBR is switched to $E1.
TTDRAWGLYPH   PHA
              LDA   TTFG
              EOR   TTBG
              STA   TTPIXAND+1
              STA   TTPIXAND+2
              LDA   TTBG
              STA   TTPIXXOR+1
              STA   TTPIXXOR+2
              PLA                    ; printable byte
              PHX                    ; preserve index through native loop
              SEC
              SBC   #32
              CLC
              XCE
              REP   #$30
              MX    %00
              AND   #$00FF
              ASL
              ASL
              ASL
              ASL
              ASL                    ; glyph index * 32
              TAX
              LDY   TTDST
              PHB
              PEA   #$E1E1
              PLB
              PLB
              LDA   #8
              PHA                    ; 16-bit scanline count
:LOOP         LDA   $A000,X
              JSR   TTPIXEL
              STA   $0000,Y
              LDA   $A002,X
              JSR   TTPIXEL
              STA   $0002,Y
              INX
              INX
              INX
              INX
              TYA
              CLC
              ADC   #$00A0
              TAY
              PLA
              DEC   A
              BEQ   :DONE
              PHA
              BRA   :LOOP
:DONE         PLB
              SEC
              XCE
              MX    %11
              PLX
              RTS

* Called only with 16-bit accumulator in native mode.
              MX    %00
TTPIXEL
TTPIXAND      AND   #$7777
TTPIXXOR      EOR   #$0000
              RTS
              MX    %11

TTCOLOURS     HEX   0011223344556677
TTROW5        EQU   $4400+47  ; Reclaimed main-memory workspace
TTSTART       EQU   $4400+48  ; Reclaimed main-memory workspace
TTEND         EQU   $4400+49  ; Reclaimed main-memory workspace
TTFG          EQU   $4400+50  ; Reclaimed main-memory workspace
TTBG          EQU   $4400+51  ; Reclaimed main-memory workspace
TTDST         EQU   $4400+52  ; Reclaimed main-memory workspace
* Render six mosaic blocks directly to SHR, no expanded mosaic font.
* Input bits 0,1 / 2,3 / 4,6 select left,right blocks; bit 7 = separated.
* 8x8 approximation: bands of 3,2,3 scanlines; separated mode leaves
* one background pixel at the left and one scanline at the bottom.
* Main DBR stays unchanged. Long indexed stores address bank $E1.
TTDRAWMOSAIC  PHX                    ; save column (8-bit index)
              STA   TTMCODE
              AND   #$80
              STA   TTMSPLIT
              STZ   TTMSPLIT+1
              LDA   TTMCODE
              AND   #$40
              LSR                    ; move original bit 6 down to bit 5
              STA   TTMBITS
              LDA   TTMCODE
              AND   #$1F
              ORA   TTMBITS
              STA   TTMBITS          ; packed six bits, row-major order
              STZ   TTMBITS+1
              LDA   TTBG
              STA   TTMBACK
              STA   TTMBACK+1
              LDA   TTFG
              STA   TTMLIVE
              STA   TTMLIVE+1
              LDA   TTMSPLIT
              BEQ   :READY
              LDA   TTBG
              AND   #$F0
              STA   TTMLIVE          ; first pixel is background
              LDA   TTFG
              AND   #$0F
              ORA   TTMLIVE
              STA   TTMLIVE
:READY        CLC
              XCE
              REP   #$30
              MX    %00
              LDX   TTDST
              LDY   #3
              JSR   TTMBAND
              LDY   #2
              JSR   TTMBAND
              LDY   #3
              JSR   TTMBAND
              SEC
              XCE
              MX    %11
              PLX
              RTS

* Native mode, A/X/Y 16-bit; X=destination, Y=band height.
* Choose two 4-pixel words from the next pair of bits.
              MX    %00
TTMBAND       LSR   TTMBITS
              LDA   TTMBACK
              BCC   :LEFT
              LDA   TTMLIVE
:LEFT         STA   TTMLEFT
              LSR   TTMBITS
              LDA   TTMBACK
              BCC   :RIGHT
              LDA   TTMLIVE
:RIGHT        STA   TTMRIGHT
:LOOP         LDA   TTMSPLIT         ; word, high byte always zero
              BEQ   :DRAW
              CPY   #1
              BNE   :DRAW
              LDA   TTMBACK          ; bottom gap in separated blocks
              STA   TTMLEFT
              STA   TTMRIGHT
:DRAW         LDA   TTMLEFT
              STAL  $E10000,X
              LDA   TTMRIGHT
              STAL  $E10002,X
              TXA
              CLC
              ADC   #$00A0
              TAX
              DEY
              BNE   :LOOP
              RTS
              MX    %11

TTGFX         EQU   $4400+54  ; Reclaimed main-memory workspace
TTSEP         EQU   $4400+55  ; Reclaimed main-memory workspace
TTHOLD        EQU   $4400+56  ; Reclaimed main-memory workspace
TTHELD        EQU   $4400+57  ; Reclaimed main-memory workspace
TTMCODE       EQU   $4400+58  ; Reclaimed main-memory workspace
TTMBITS       EQU   $4400+59  ; Reclaimed main-memory workspace
TTMSPLIT      EQU   $4400+61  ; Reclaimed main-memory workspace
TTMBACK       EQU   $4400+63  ; Reclaimed main-memory workspace
TTMLIVE       EQU   $4400+65  ; Reclaimed main-memory workspace
TTMLEFT       EQU   $4400+67  ; Reclaimed main-memory workspace
TTMRIGHT      EQU   $4400+69  ; Reclaimed main-memory workspace
TTMAINEND
