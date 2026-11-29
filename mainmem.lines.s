* MAINMEM.LINES.S - PLOT 8..31, common HGR/SHR path.
* 65C02, GPLv3. Uses triangle setup and one-pixel spans.
* Walk original pixel line, not the clipped endpoints: preserve dot phase.
* Work coordinates use triangle biases ($4000 X, $2000 Y, top-down).
LNCUR         EQU   CLIPPTS+4
LNEND         EQU   CLIPPTS
LNDELTA       EQU   TRIEX+0               ; |dx|, |dy|
LNSIGN        EQU   TRIEX+4               ; +1/-1 at offsets 0,2
LNMAJOR       EQU   TRIEX+8               ; 0=X, 2=Y
LNERROR       EQU   TRIEX+9
LNLEFT        EQU   TRIEX+11               ; major steps remaining
LNSAVEACT     EQU   TRIEX+13               ; SHR action saved for explicit invert
LNFLAGS       EQU   TRIEX+14               ; bit0 skip alternate, bit1 omit final
*
LNSPECIAL     LDX   #0
              JSR   CLIPOUT
              STA   CLIPCODE
              LDX   #4
              JSR   CLIPOUT
              AND   CLIPCODE
              BEQ   :SETUP
              RTS                   ; common exterior half-plane
:SETUP        JSR   TRIGFXSETUP
              JSR   TRIPREP
              STZ   LNFLAGS
              JSR   LNINVERT
* PLOT bit 3 suppresses endpoint only for XOR/INVERT.
              LDA   CLIPMODE
              AND   #8
              BEQ   :ACTION
              LDA   CLIPMODE
              AND   #3
              CMP   #2
              BEQ   :OMIT
              LDA   SHRPIXELS
              CMP   #7
              BNE   :SHRACT
              LDA   LINETYPE
              BEQ   :ACTION
              BRA   :OMIT
:SHRACT       LDA   SHRGFXACTION
              CMP   #3
              BEQ   :OMIT
              CMP   #4
              BNE   :ACTION
:OMIT         LDA   #2
              STA   LNFLAGS
:ACTION
* Keep existing backend colour/action selection for this patch.
              LDX   #0
:DELTA        LDA   #1
              STA   LNSIGN,X
              SEC
              LDA   LNEND,X
              SBC   LNCUR,X
              STA   LNDELTA,X
              LDA   LNEND+1,X
              SBC   LNCUR+1,X
              STA   LNDELTA+1,X
              BCS   :NEXT
              LDA   #$FF
              STA   LNSIGN,X
              SEC
              LDA   #0
              SBC   LNDELTA,X
              STA   LNDELTA,X
              LDA   #0
              SBC   LNDELTA+1,X
              STA   LNDELTA+1,X
:NEXT         INX
              INX
              CPX   #4
              BCC   :DELTA
              LDX   #0
              LDA   LNDELTA
              CMP   LNDELTA+2
              LDA   LNDELTA+1
              SBC   LNDELTA+3
              BCS   :MAJOR
              LDX   #2
:MAJOR        STX   LNMAJOR
              LDA   LNDELTA,X
              STA   LNLEFT
              LDA   LNDELTA+1,X
              STA   LNLEFT+1
              LSR   A
              STA   LNERROR+1
              LDA   LNLEFT
              ROR   A
              STA   LNERROR
* Remaining count includes no final step: draw first, step until zero.
LNLOOP        LDA   LNLEFT
              ORA   LNLEFT+1
              BNE   :DOT
              LDA   LNFLAGS
              AND   #2
              BNE   LNDONE
:DOT          LDA   LNFLAGS
              AND   #1
              BNE   :ADV
              JSR   LNPIXEL
:ADV          LDA   LNLEFT
              ORA   LNLEFT+1
              BEQ   LNDONE
              LDA   CLIPMODE
              AND   #$10
              BEQ   :STEP
              LDA   LNFLAGS
              EOR   #1
              STA   LNFLAGS
:STEP         LDX   LNMAJOR
              JSR   LNSTEP
              TXA
              EOR   #2
              TAX
              SEC
              LDA   LNERROR
              SBC   LNDELTA,X
              STA   LNERROR
              LDA   LNERROR+1
              SBC   LNDELTA+1,X
              STA   LNERROR+1
              BCS   :COUNT
              JSR   LNSTEP
              LDX   LNMAJOR
              CLC
              LDA   LNERROR
              ADC   LNDELTA,X
              STA   LNERROR
              LDA   LNERROR+1
              ADC   LNDELTA+1,X
              STA   LNERROR+1
:COUNT        LDA   LNLEFT
              BNE   :LOW
              DEC   LNLEFT+1
:LOW          DEC   LNLEFT
              BRA   LNLOOP
LNDONE        LDA   CLIPMODE
              AND   #3
              CMP   #2
              BNE   :DONE
              LDA   SHRPIXELS
              CMP   #7
              BNE   :SHR
              LDA   LINETYPE
              STA   FDRAWADDR+5
              JSR   FDRAWADDR+43
              BRA   :DONE
:SHR          LDA   LNSAVEACT
              STA   SHRGFXACTION
:DONE         JMP   TRIGFXDONE
*
LNSTEP        LDA   LNSIGN,X
              BMI   :NEG
              INC   LNCUR,X
              BNE   :DONE
              INC   LNCUR+1,X
              RTS
:NEG          LDA   LNCUR,X
              BNE   :DEC
              DEC   LNCUR+1,X
:DEC          DEC   LNCUR,X
:DONE         RTS
*
* Single-pixel span. TRISPAN clamps X; reject Y before it is truncated.
LNPIXEL       LDA   LNCUR+3
              CMP   #$20
              BNE   :DONE
              LDA   LNCUR+2
              CMP   TRIWIN+2
              BCC   :DONE
              CMP   TRIWIN+5
              BEQ   :ROW
              BCS   :DONE
:ROW          STA   TRIROW
              LDA   LNCUR
              STA   TRILEFT
              CLC
              ADC   #1
              STA   TRIRIGHT
              LDA   LNCUR+1
              STA   TRILEFT+1
              ADC   #0
              STA   TRIRIGHT+1
              JMP   TRISPAN
:DONE         RTS
LNINVERT
              LDA   CLIPMODE
              AND   #3
              CMP   #2
              BNE   :DONE
              LDA   SHRPIXELS
              CMP   #7
              BNE   :SHRINV
              LDA   #1
              STA   FDRAWADDR+5
              JSR   FDRAWADDR+43
              LDA   #7
              STA   FDRAWADDR+5
              JSR   FDRAWADDR+16
              BRA   :DONE
:SHRINV       LDA   SHRGFXACTION
              STA   LNSAVEACT
              LDA   #4
              STA   SHRGFXACTION
:DONE         RTS
LINEEND
