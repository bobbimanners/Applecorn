* MAINMEM.POINT.S - OSWORD 9 and horizontal scan fills, GPLv3.
* Shared logical clipping/scaling, biased X and top-down Y from TRI.
* GETPIXEL: valid TRILEFT,TRIROW -> A=physical HGR or logical SHR colour.
* Clobbers monitor scratch A1L/H,A3L/H,A4L, A/X/Y.
* HGR reads an aligned two-bit colour cell, not an independent colour pixel.
FILLSEED      EQU   TRIEX
FILLBG        EQU   TRIEX+2
FILLTYPE      EQU   TRIEX+3
FILLLOGY      EQU   TRIEX+4
*
*
* Convert requested seed/query, first reject against logical window.
* C=1 outside or text mode. C=0 and TRILEFT/TRIROW are valid otherwise.
POINTPREP     LDA   SHRPIXELS
              BEQ   :BAD
              LDX   #0
              JSR   CLIPOUT
              BNE   :BAD
              JSR   TRIGFXSETUP
              JSR   TRIPREP
              LDA   CLIPPTS
              STA   TRILEFT
              LDA   CLIPPTS+1
              STA   TRILEFT+1
              LDA   CLIPPTS+2
              STA   TRIROW
              CLC
              RTS
:BAD          SEC
              RTS
*
* OSWORD 9 query; CLIPMODE=$FF means no change to drawing colours.
POINTREAD     JSR   POINTPREP
              BCS   :BAD
              JSR   GETPIXEL
              LDX   SHRPIXELS
              CPX   #7
              BNE   :DONE
              TAX
              LDA   HGRBBC,X          ; canonical inverse CLRTRANS8
:DONE         RTS
:BAD          LDA   #$FF
              RTS
HGRBBC        DB    0,2,5,7,0,1,4,7
*
* PLOT 72..79: fill a run of background pixels in both directions.
* PLOT 88..95: fill a run of non-background pixels rightwards.
* Scan first, then draw once (important for XOR and non-replace GCOL).
FILLHORIZ     LDA   #$80
              STA   CLIPSTATUS
              LDA   CLIPPTS+2
              STA   FILLLOGY
              LDA   CLIPPTS+3
              STA   FILLLOGY+1
              JSR   POINTPREP
              BCC   :VALID
              RTS
:VALID        JSR   LNINVERT
              LDA   SHRPIXELS
              CMP   #7
              BEQ   :HGR
              LDA   SHRGFXBGMASK
              LDX   SHRPIXELS
              CPX   #2
              BEQ   :MASK16
              AND   #3
              BRA   :BG
:MASK16       AND   #15
              BRA   :BG
:HGR          LDA   BGCOLOR
              AND   #7
              TAX
              LDA   HGRCANON,X
:BG           STA   FILLBG
              LDA   CLIPMODE
              AND   #$10
              STA   FILLTYPE
              JSR   FILLMATCH
              BNE   :DONE
              LDA   TRILEFT
              STA   FILLSEED
              LDA   TRILEFT+1
              STA   FILLSEED+1
:RIGHT        JSR   FILLINC
              LDA   TRILEFT
              CMP   TRIWIN+3
              LDA   TRILEFT+1
              SBC   TRIWIN+4
              BCS   :RIGHTEND
              JSR   FILLMATCH
              BEQ   :RIGHT
:RIGHTEND     LDA   TRILEFT
              STA   TRIRIGHT
              LDA   TRILEFT+1
              STA   TRIRIGHT+1
              LDA   FILLSEED
              STA   TRILEFT
              LDA   FILLSEED+1
              STA   TRILEFT+1
              LDA   FILLTYPE
              BNE   :DRAW
:LEFT         LDA   TRILEFT
              CMP   TRIWIN
              BNE   :DEC
              LDA   TRILEFT+1
              CMP   TRIWIN+1
              BEQ   :DRAW
:DEC          LDA   TRILEFT
              BNE   :DECLO
              DEC   TRILEFT+1
:DECLO        DEC   TRILEFT
              JSR   FILLMATCH
              BEQ   :LEFT
              JSR   FILLINC           ; exclude the stopping pixel
:DRAW         JSR   FILLBOUNDS
              LDA   CLIPMODE
              AND   #3
              BEQ   :DONE              ; search-only PLOT 72/76/88/92
              JSR   TRISPAN
:DONE         JMP   LNDONE             ; restore explicit invert/FG state
* Convert native run endpoints back to logical X coordinates. The
* lowest logical coordinate mapping to a pixel is ceil(x*den/num).
* Save the original logical Y; right is exclusive until rasterized.
FILLBOUNDS    LDA   TRIXDEN
              STA   CLIPNUM
              STZ   CLIPNUM+1
              LDA   TRIXNUM
              STA   CLIPDEN
              STZ   CLIPDEN+1
              SEC
              LDA   TRIRIGHT
              SBC   #1
              STA   CLIPMAG
              LDA   TRIRIGHT+1
              SBC   #$40
              STA   CLIPMAG+1
              LDX   #0                  ; current = rightmost included pixel
              JSR   FILLLOGX
              LDA   TRILEFT
              STA   CLIPMAG
              LDA   TRILEFT+1
              AND   #3
              STA   CLIPMAG+1
              LDX   #4                  ; previous = leftmost included pixel
              JSR   FILLLOGX
              LDA   #$C0
              STA   CLIPSTATUS
              RTS
FILLLOGX      JSR   CLIPMULDIV
              LDA   CLIPPROD+2
              ORA   CLIPPROD+3
              BEQ   :COPY
              INC   CLIPPROD
              BNE   :COPY
              INC   CLIPPROD+1
:COPY         LDA   CLIPPROD
              CMP   CLIPWIN
              LDA   CLIPPROD+1
              SBC   CLIPWIN+1
              BCS   :STORE
              LDA   CLIPWIN
              STA   CLIPPROD
              LDA   CLIPWIN+1
              STA   CLIPPROD+1
:STORE        LDA   CLIPPROD
              STA   CLIPPTS,X
              LDA   CLIPPROD+1
              STA   CLIPPTS+1,X
              LDA   FILLLOGY
              STA   CLIPPTS+2,X
              LDA   FILLLOGY+1
              STA   CLIPPTS+3,X
              RTS
FILLINC       INC   TRILEFT
              BNE   :DONE
              INC   TRILEFT+1
:DONE         RTS
FILLMATCH     JSR   GETPIXEL
              CMP   FILLBG
              BEQ   :BG
              LDA   #$10
              BRA   :TEST
:BG           LDA   #0
:TEST         EOR   FILLTYPE           ; Z if this pixel belongs to the run
              RTS
*
GETPIXEL      LDA   SHRPIXELS
              CMP   #7
              BEQ   HGRGETPIXEL
* SHR reads $E1:2000..9CFF; tables are indexed bottom-up.
* Long indirect addressing works in 65816 emulation mode as well.
              SEC
              LDA   #199
              SBC   TRIROW
              TAX
              JSR   SHRROWADDR
              LDA   TRILEFT+1
              AND   #3
              STA   A1H
              LDA   TRILEFT
              TAX
              LSR   A1H
              ROR   A
              LDY   SHRPIXELS
              CPY   #2
              BNE   :GET640
              TAY
              TXA
              AND   #1
              TAX
              LDA   [A3L],Y
              CPX   #0
              BNE   :LO4
              LSR   A
              LSR   A
              LSR   A
              LSR   A
:LO4          AND   #15
              RTS
:GET640       LSR   A1H
              ROR   A
              TAY
              TXA
              AND   #3
              TAX
              LDA   [A3L],Y
:SHIFT        CPX   #3
              BEQ   :LO2
              LSR   A
              LSR   A
              INX
              BRA   :SHIFT
:LO2          AND   #3
              RTS
*
* Main-memory HGR page 1: row = $2000+(y&7)*$400+
* ((y>>3)&7)*$80+(y>>6)*$28. Read aligned even/odd pair.
HGRGETPIXEL   LDA   TRIROW
              AND   #7
              ASL   A
              ASL   A
              STA   A1H
              LDA   TRIROW
              AND   #$30
              LSR   A
              LSR   A
              LSR   A
              LSR   A
              ORA   A1H
              ORA   #$20
              STA   A1H
              LDA   TRIROW
              LSR   A
              LSR   A
              LSR   A
              LSR   A
              LSR   A
              LSR   A
              TAX
              LDA   HGRROWBASE,X
              STA   A1L
              LDA   TRIROW
              AND   #8
              BEQ   :XPOS
              LDA   A1L
              ORA   #$80
              STA   A1L
:XPOS         LDA   TRILEFT+1
              AND   #1
              TAX
              LDA   TRILEFT
              AND   #$FE              ; pair starts at even X
              LDY   #0
:DIV          SEC
              SBC   #7
              BCS   :NEXT
              CPX   #0
              BEQ   :REM
              DEX
:NEXT         INY
              BRA   :DIV
:REM          CLC
              ADC   #7
              TAX                    ; bit offset 0..6
              LDA   (A1L),Y
              PHA                    ; phase bit from first byte
              CPX   #6
              BNE   :SHIFTS
* At bit 6 the second member is bit 0 of the following byte.
              ASL   A
              ASL   A                ; carry = first bit
              LDA   #0
              ROL   A
              STA   A3L
              INY
              LDA   (A1L),Y
              AND   #1
              ASL   A
              ORA   A3L
              BRA   :PAIR
:SHIFTS       CPX   #0
              BEQ   :MASK
              LSR   A
              DEX
              BRA   :SHIFTS
:MASK         AND   #3
:PAIR         TAX
              PLA
              AND   #$80
              BEQ   :CANON
              TXA
              ORA   #4
              TAX
:CANON        LDA   HGRPAIRCOL,X
              RTS
HGRROWBASE    DB    0,40,80
HGRPAIRCOL    DB    0,2,1,7,0,6,5,7
HGRCANON      DB    0,1,2,7,0,5,6,7
POINTEND
