* MAINMEM.TRI.S - stage 2 HGR/SHR triangle rasterizer (65C02)
* GPLv3, Applecorn contribution.
* Input: CLIPPTS = current, previous logical points; TRIPREV = third.
* The vertex workspace is biased unsigned pixel coordinates:
* X = floor(logicalX*xscale)+$4000, Y = ymax-floor(logicalY*yscale)+$2000.
* Sorted by Y. Fill half-open [top,bottom), [ceil(left),ceil(right)).
* Each edge holds floor(X), error, signed quotient, remainder, divisor.
* No per-scanline multiplication/division or permanent ZP allocation.
TRIPTS        EQU   CLIPPTS         ; 8-byte CLIPPTS followed by 4-byte TRIPREV
TRIXADD       DS    1               ; high-byte correction after biased scaling
TRIYMAX       DS    1               ; 191 or 199
TRIYBASE      DS    1               ; high byte of Y inversion constant
TRIXNUM       DS    1
TRIXDEN       DS    1
TRIYNUM       DS    1
TRIYDEN       DS    1
TRIWIN        DS    6               ; left word, top, right word exclusive, bottom
TRIROW        DS    1
TRILIMIT      DS    1               ; exclusive
TRIHALF       DS    1               ; 0 or 4, start of short edge
TRIESLOT      DS    1
TRILEFT       DS    2
TRIRIGHT      DS    2
TRIEX         DS    20              ; two 10-byte edge records
TRIEERR       EQU   TRIEX+2
TRIESTEP      EQU   TRIEX+4
TRIEREM       EQU   TRIEX+6
TRIEDEN       EQU   TRIEX+8
*
TRIFILL       JSR   TRIGFXSETUP
              JSR   TRISETUP
              JMP   TRIGFXDONE
TRIGFXSETUP   LDA   SHRPIXELS
              CMP   #7
              BNE   :SHR
              BIT   CLIPMODE
              BMI   :QUERYHGR
              LDA   CLIPMODE
              STA   PLOTMODE
              JSR   SETCOLOR
:QUERYHGR
              JSR   CLIPHGRRECT
              LDX   #5
:COPYWIN      LDA   FDRAWADDR+6,X
              STA   TRIWIN,X
              DEX
              BPL   :COPYWIN
              LDX   #0
              RTS
:SHR          BIT   CLIPMODE
              BMI   :QUERYSHR
              LDA   CLIPMODE
              STA   SHRVDUQ+4
              JSR   SHRPLOTCOL
:QUERYSHR
              LDA   SHRWINLFT
              STA   TRIWIN
              LDA   SHRWINLFT+1
              STA   TRIWIN+1
              LDA   SHRWINRGT
              STA   TRIWIN+3
              LDA   SHRWINRGT+1
              STA   TRIWIN+4
              SEC
              LDA   #199
              SBC   SHRWINTOP
              STA   TRIWIN+2
              SEC
              LDA   #199
              SBC   SHRWINBTM
              STA   TRIWIN+5
              LDX   #7              ; SHR 640 parameter record
              LDA   SHRPIXELS
              CMP   #2
              BNE   :DRAW
              LDX   #14             ; SHR 320
:DRAW         RTS
TRIGFXDONE    LDA   SHRPIXELS
              CMP   #7
              BEQ   :DONE
              LDA   SHRGFXFGMSK2
              STA   SHRGFXFGMASK
              RTS
:DONE         RTS
* x bias always $4000, y bias always $2000; per-mode scale constants.
TRIPARAM      DB    $24,191,$38,7,32,3,16
              DB    $00,199,$39,1,2,25,128
              DB    $20,199,$39,1,4,25,128
TRISETUP      JSR   TRIPREP
              JMP   TRISORTPTS
TRIPREP       LDY   #0
:PARAM        LDA   TRIPARAM,X
              STA   TRIXADD,Y
              INX
              INY
              CPY   #7
              BCC   :PARAM
              LDA   TRIWIN+1
              ORA   #$40
              STA   TRIWIN+1
              LDA   TRIWIN+4
              ORA   #$40
              STA   TRIWIN+4
              INC   TRIWIN+3         ; exclusive right edge
              BNE   :STARTSCALE
              INC   TRIWIN+4
:STARTSCALE
* Scale using biased logical coordinates: no signed multiply needed.
              LDX   #0
:SCALE        LDA   TRIXNUM
              LDY   TRIXDEN
              JSR   TRISCALE
              LDA   CLIPPROD
              STA   TRIPTS,X
              LDA   CLIPPROD+1
              CLC
              ADC   TRIXADD
              STA   TRIPTS+1,X
              INX
              INX
              LDA   TRIYNUM
              LDY   TRIYDEN
              JSR   TRISCALE
              SEC
              LDA   TRIYMAX
              SBC   CLIPPROD
              STA   TRIPTS,X
              LDA   TRIYBASE
              SBC   CLIPPROD+1
              STA   TRIPTS+1,X
              INX
              INX
              CPX   #12
              BCC   :SCALE
              RTS
* Three compare-exchanges sort the vertices by ascending screen Y.
TRISORTPTS
              LDX   #0
              JSR   TRISORT
              LDX   #4
              JSR   TRISORT
              LDX   #0
              JSR   TRISORT
              STZ   TRIHALF
              JSR   TRIDOHALF
              LDA   #4
              STA   TRIHALF
              JMP   TRIDOHALF
*
TRISCALE      STA   CLIPNUM
              STZ   CLIPNUM+1
              STY   CLIPDEN
              STZ   CLIPDEN+1
              LDA   TRIPTS,X
              STA   CLIPMAG
              LDA   TRIPTS+1,X
              EOR   #$80
              STA   CLIPMAG+1
              JMP   CLIPMULDIV
*
TRISORT       LDA   TRIPTS+6,X
              CMP   TRIPTS+2,X
              LDA   TRIPTS+7,X
              SBC   TRIPTS+3,X
              BCS   :DONE
:SWAP         LDA   TRIPTS,X
              LDY   TRIPTS+4,X
              STA   TRIPTS+4,X
              TYA
              STA   TRIPTS,X
              INX
              TXA
              AND   #3
              BNE   :SWAP
:DONE         RTS
*
* Clip the short edge's Y interval to the visible window, then initialise
* both edges directly at the first visible row (even for extreme vertices).
TRIDOHALF     LDX   TRIHALF
              LDA   TRIWIN+2
              STA   TRIROW
              LDA   TRIPTS+3,X
              CMP   #$20
              BCC   :ENDY
              BNE   :DONE            ; starts below screen
              LDA   TRIPTS+2,X
              CMP   TRIROW
              BCC   :ENDY
              STA   TRIROW
:ENDY         LDA   TRIWIN+5
              INC   A
              STA   TRILIMIT
              LDA   TRIPTS+7,X
              CMP   #$20
              BCC   :DONE            ; ends above screen
              BNE   :CHECK
              LDA   TRIPTS+6,X
              CMP   TRILIMIT
              BCS   :CHECK
              STA   TRILIMIT
:CHECK        LDA   TRIROW
              CMP   TRILIMIT
              BCS   :DONE            ; flat edge or invisible half
              LDX   #0
              LDY   #8
              LDA   #0
              JSR   TRIINIT          ; long edge
              LDX   TRIHALF
              TXA
              CLC
              ADC   #4
              TAY
              LDA   #10
              JSR   TRIINIT          ; short edge
:ROW          LDX   #0
              JSR   TRICEIL
              STA   TRILEFT
              STY   TRILEFT+1
              LDX   #10
              JSR   TRICEIL
              STA   TRIRIGHT
              STY   TRIRIGHT+1
              JSR   TRISPAN
              INC   TRIROW
              LDA   TRIROW
              CMP   TRILIMIT
              BCS   :DONE
              LDX   #0
              JSR   TRIADV
              LDX   #10
              JSR   TRIADV
              BRA   :ROW
:DONE         RTS
*
* X = start vertex offset, Y = end vertex offset, A = edge record offset.
* Both ends sorted by Y; start <= row < end. CLIPMULDIV preserves X.
TRIINIT       STA   TRIESLOT
              SEC
              LDA   TRIPTS+2,Y
              SBC   TRIPTS+2,X
              STA   CLIPDEN
              LDA   TRIPTS+3,Y
              SBC   TRIPTS+3,X
              STA   CLIPDEN+1
              SEC
              LDA   TRIROW
              SBC   TRIPTS+2,X
              STA   CLIPNUM
              LDA   #$20
              SBC   TRIPTS+3,X
              STA   CLIPNUM+1
              STZ   CLIPSIGN
              SEC
              LDA   TRIPTS,Y
              SBC   TRIPTS,X
              STA   CLIPMAG
              LDA   TRIPTS+1,Y
              SBC   TRIPTS+1,X
              STA   CLIPMAG+1
              BPL   :START           ; biased X difference fits signed word
              INC   CLIPSIGN
              SEC
              LDA   #0
              SBC   CLIPMAG
              STA   CLIPMAG
              LDA   #0
              SBC   CLIPMAG+1
              STA   CLIPMAG+1
:START        JSR   CLIPMULDIV
              JSR   TRIFLOOR
              LDY   TRIESLOT
              CLC
              LDA   TRIPTS,X
              ADC   CLIPPROD
              STA   TRIEX,Y
              LDA   TRIPTS+1,X
              ADC   CLIPPROD+1
              STA   TRIEX+1,Y
              LDA   CLIPPROD+2
              STA   TRIEERR,Y
              LDA   CLIPPROD+3
              STA   TRIEERR+1,Y
              LDA   #1
              STA   CLIPNUM
              STZ   CLIPNUM+1
              JSR   CLIPMULDIV       ; quotient and remainder per row
              JSR   TRIFLOOR
              LDY   TRIESLOT
              LDA   CLIPPROD
              STA   TRIESTEP,Y
              LDA   CLIPPROD+1
              STA   TRIESTEP+1,Y
              LDA   CLIPPROD+2
              STA   TRIEREM,Y
              LDA   CLIPPROD+3
              STA   TRIEREM+1,Y
              LDA   CLIPDEN
              STA   TRIEDEN,Y
              LDA   CLIPDEN+1
              STA   TRIEDEN+1,Y
              RTS
*
* Convert unsigned quotient/remainder to signed floor quotient with
* nonnegative remainder, such that N/D = Q + R/D and 0 <= R < D.
TRIFLOOR      LDA   CLIPSIGN
              BEQ   :DONE
              SEC
              LDA   #0
              SBC   CLIPPROD
              STA   CLIPPROD
              LDA   #0
              SBC   CLIPPROD+1
              STA   CLIPPROD+1
              LDA   CLIPPROD+2
              ORA   CLIPPROD+3
              BEQ   :DONE
              LDA   CLIPPROD
              BNE   :DEC
              DEC   CLIPPROD+1
:DEC          DEC   CLIPPROD
              SEC
              LDA   CLIPDEN
              SBC   CLIPPROD+2
              STA   CLIPPROD+2
              LDA   CLIPDEN+1
              SBC   CLIPPROD+3
              STA   CLIPPROD+3
:DONE         RTS
*
* X=edge slot. Return ceil(X) in A (low), Y (high).
TRICEIL       LDA   TRIEERR,X
              ORA   TRIEERR+1,X
              BEQ   :EXACT
              SEC
              BRA   :ADD
:EXACT        CLC
:ADD          LDA   TRIEX,X
              ADC   #0
              PHA
              LDA   TRIEX+1,X
              ADC   #0
              TAY
              PLA
              RTS
*
* Advance one scanline. Positive remainder accumulator, signed step.
TRIADV        CLC
              LDA   TRIEX,X
              ADC   TRIESTEP,X
              STA   TRIEX,X
              LDA   TRIEX+1,X
              ADC   TRIESTEP+1,X
              STA   TRIEX+1,X
              CLC
              LDA   TRIEERR,X
              ADC   TRIEREM,X
              STA   TRIEERR,X
              LDA   TRIEERR+1,X
              ADC   TRIEREM+1,X
              STA   TRIEERR+1,X
              LDA   TRIEERR,X
              CMP   TRIEDEN,X
              LDA   TRIEERR+1,X
              SBC   TRIEDEN+1,X
              BCC   :DONE
              STA   TRIEERR+1,X
              SEC
              LDA   TRIEERR,X
              SBC   TRIEDEN,X
              STA   TRIEERR,X
              INC   TRIEX,X
              BNE   :DONE
              INC   TRIEX+1,X
:DONE         RTS
*
* Order intersections, intersect with the pixel window, convert from
* biased coordinates to FDraw's inclusive endpoints. Never draw an empty span.
TRISPAN       LDA   TRIRIGHT
              CMP   TRILEFT
              LDA   TRIRIGHT+1
              SBC   TRILEFT+1
              BCS   :ORDERED
              LDX   #1
:SWAP         LDA   TRILEFT,X
              LDY   TRIRIGHT,X
              STA   TRIRIGHT,X
              TYA
              STA   TRILEFT,X
              DEX
              BPL   :SWAP
:ORDERED      LDA   TRILEFT
              CMP   TRIWIN
              LDA   TRILEFT+1
              SBC   TRIWIN+1
              BCS   :RIGHT
              LDA   TRIWIN
              STA   TRILEFT
              LDA   TRIWIN+1
              STA   TRILEFT+1
:RIGHT        LDA   TRIWIN+3
              CMP   TRIRIGHT
              LDA   TRIWIN+4
              SBC   TRIRIGHT+1
              BCS   :CHECK
              LDA   TRIWIN+3
              STA   TRIRIGHT
              LDA   TRIWIN+4
              STA   TRIRIGHT+1
:CHECK        LDA   TRILEFT
              CMP   TRIRIGHT
              LDA   TRILEFT+1
              SBC   TRIRIGHT+1
              BCS   :DONE
              LDA   SHRPIXELS
              CMP   #7
              BNE   TRISHRSPAN
              LDA   TRILEFT
              STA   FDRAWADDR+6
              LDA   TRILEFT+1
              AND   #1
              STA   FDRAWADDR+7
              SEC
              LDA   TRIRIGHT
              SBC   #1
              STA   FDRAWADDR+9
              LDA   TRIRIGHT+1
              SBC   #$40
              STA   FDRAWADDR+10
              LDA   TRIROW
              STA   FDRAWADDR+8
              STA   FDRAWADDR+11
              JMP   FDRAWADDR+28      ; horizontal line, honours line mode
:DONE         RTS
* SHRPOINTFAST uses native 8-bit M/X and destroys A1L/H, X and Y.
* Keep the biased cursor in TRILEFT; Y is bottom-up in SHR.
TRISHRSPAN    SEC
              LDA   #199
              SBC   TRIROW
              STA   A2L
              STZ   A2H
              CLC
              XCE
              MX    %11
:PIXEL        LDA   TRILEFT
              STA   A1L
              LDA   TRILEFT+1
              AND   #3
              STA   A1H
              JSR   SHRPOINTFAST
              INC   TRILEFT
              BNE   :TEST
              INC   TRILEFT+1
:TEST         LDA   TRILEFT
              CMP   TRIRIGHT
              LDA   TRILEFT+1
              SBC   TRIRIGHT+1
              BCC   :PIXEL
              SEC
              XCE
              RTS
TRIEND
