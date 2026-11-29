* MAINMEM.CLIP.S
* Cohen-Sutherland clipping in BBC logical coordinates.
* 65C02, no additional zero page. GPLv3 (Applecorn contribution).
* CLIPPTS: requested end (x,y), previous start (x,y), signed words.
* CLIPSTATUS: bit7 reject, bit1 line (load start), bit0 end clipped.
* CLIPWIN: inclusive logical left,bottom,right,top; set by VDU24/26.

CLIPWIN       DS    8
CLIPPTS       DS    8
TRIPREV       DS    4               ; adjacent third point for triangle rasterizer
CLIPMODE      DS    1
CLIPSTATUS    DS    1
CLIPCODE      DS    1
CLIPFLIP      DS    1
CLIPEDGE      DS    2
CLIPNUM       DS    2
CLIPDEN       DS    2
CLIPMAG       DS    2
CLIPPROD      DS    4
CLIPSIGN      DS    1

CLIPENTRY     >>>   ENTMAIN
              CLD
              LDA   CLIPMODE
              CMP   #$FF
              BEQ   :QUERY
              AND   #$E0
              BNE   :NORMAL
              LDA   SHRPIXELS
              CMP   #7
              BNE   :SPECIAL
              LDA   CLIPMODE
              AND   #$18
              BNE   :SPECIAL
              LDA   CLIPMODE
              AND   #3
              CMP   #2
              BNE   :NORMAL
:SPECIAL      JSR   LNSPECIAL
              BRA   :RENDERED
:NORMAL
              LDA   CLIPMODE
              AND   #$F8
              CMP   #$50
              BEQ   :TRIANGLE
              AND   #$EF
              CMP   #$48
              BNE   :LINE
              JSR   FILLHORIZ
              BRA   :STATUS
:TRIANGLE     JSR   TRIFILL
:RENDERED
              LDA   #$80            ; existing return path restores logical endpoint as MOVE
              STA   CLIPSTATUS
              BRA   :RETURN
:LINE         JSR   CLIPLINE
:STATUS       LDA   CLIPSTATUS
              BRA   :RETURN
:QUERY        JSR   POINTREAD
:RETURN
              >>>   XF2AUX,CLIPRET

* Can also call directly in main memory, 8-bit binary mode.
CLIPLINE      STZ   CLIPSTATUS
              STZ   CLIPFLIP
              LDX   #0
              JSR   CLIPOUT
              STA   CLIPCODE
              LDA   CLIPMODE
              AND   #$F0
              BEQ   CLIPISLINE
* Point: only the requested end matters.
              LDA   CLIPCODE
              BNE   CLIPREJECT
              RTS
CLIPISLINE    LDA   #2
              LDX   CLIPCODE
              BEQ   :S1
              ORA   #1
:S1           STA   CLIPSTATUS
CLIPLOOP      LDX   #4
              JSR   CLIPOUT
              TAY
              AND   CLIPCODE
              BNE   CLIPREJECT
              TYA
              ORA   CLIPCODE
              BEQ   CLIPACCEPT
              LDA   CLIPCODE
              BNE   :S2
* First point inside: work on the other one, then restore order.
              STY   CLIPCODE
              JSR   CLIPSWAP
:S2           JSR   CLIPHIT
              LDX   #0
              JSR   CLIPOUT
              STA   CLIPCODE
              BRA   CLIPLOOP
CLIPREJECT    LDA   #$80
              STA   CLIPSTATUS
              RTS
CLIPACCEPT    LDA   CLIPFLIP
              BEQ   :DONE
              JSR   CLIPSWAP
:DONE         RTS

CLIPSWAP      LDA   CLIPFLIP
              EOR   #1
              STA   CLIPFLIP
              LDX   #3
:L1           LDA   CLIPPTS,X
              LDY   CLIPPTS+4,X
              STA   CLIPPTS+4,X
              TYA
              STA   CLIPPTS,X
              DEX
              BPL   :L1
              RTS

* Outcode X=0 or 4. Left=1, right=2, bottom=4, top=8.
CLIPOUT       LDY   #0
              LDA   CLIPPTS+1,X
              BMI   :LEFT
              LDA   CLIPPTS,X
              CMP   CLIPWIN
              LDA   CLIPPTS+1,X
              SBC   CLIPWIN+1
              BCC   :LEFT
              LDA   CLIPWIN+4
              CMP   CLIPPTS,X
              LDA   CLIPWIN+5
              SBC   CLIPPTS+1,X
              BCS   :Y
              LDY   #2
              BRA   :Y
:LEFT         LDY   #1
:Y            LDA   CLIPPTS+3,X
              BMI   :BOTTOM
              LDA   CLIPPTS+2,X
              CMP   CLIPWIN+2
              LDA   CLIPPTS+3,X
              SBC   CLIPWIN+3
              BCC   :BOTTOM
              LDA   CLIPWIN+6
              CMP   CLIPPTS+2,X
              LDA   CLIPWIN+7
              SBC   CLIPPTS+3,X
              BCS   :DONE
              TYA
              ORA   #8
              RTS
:BOTTOM       TYA
              ORA   #4
              RTS
:DONE         TYA
              RTS

* Clip point 0 to one edge. The distance ratio is unsigned:
* N = abs(edge-p0), D = abs(p1-p0), 0 < N <= D <= 65535.
* Other axis becomes p0 +/- floor(abs(p1-p0)*N/D).
CLIPHIT       LDX   #0
              LDY   #0
              LDA   CLIPCODE
              AND   #3
              BNE   :XEDGE
              LDX   #2
              LDY   #2
              LDA   CLIPCODE
              AND   #4
              BNE   :LOW
              BRA   :HIGH
:XEDGE        AND   #1
              BNE   :LOW
:HIGH         TYA
              CLC
              ADC   #4
              TAY
              JSR   CLIPGETEDGE
* High edge: p0 > edge >= p1.
              SEC
              LDA   CLIPPTS,X
              SBC   CLIPEDGE
              STA   CLIPNUM
              LDA   CLIPPTS+1,X
              SBC   CLIPEDGE+1
              STA   CLIPNUM+1
              SEC
              LDA   CLIPPTS,X
              SBC   CLIPPTS+4,X
              STA   CLIPDEN
              LDA   CLIPPTS+1,X
              SBC   CLIPPTS+5,X
              STA   CLIPDEN+1
              BRA   :SNAP
* Low edge: p0 < edge <= p1.
:LOW          JSR   CLIPGETEDGE
              SEC
              LDA   CLIPEDGE
              SBC   CLIPPTS,X
              STA   CLIPNUM
              LDA   CLIPEDGE+1
              SBC   CLIPPTS+1,X
              STA   CLIPNUM+1
              SEC
              LDA   CLIPPTS+4,X
              SBC   CLIPPTS,X
              STA   CLIPDEN
              LDA   CLIPPTS+5,X
              SBC   CLIPPTS+1,X
              STA   CLIPDEN+1
:SNAP         LDA   CLIPEDGE
              STA   CLIPPTS,X
              LDA   CLIPEDGE+1
              STA   CLIPPTS+1,X
              TXA
              EOR   #2
              TAX
* Signed comparison via N xor V on high-byte subtraction.
* The absolute difference may be 65535, so keep unsigned magnitude.
              STZ   CLIPSIGN
              SEC
              LDA   CLIPPTS+4,X
              SBC   CLIPPTS,X
              STA   CLIPMAG
              LDA   CLIPPTS+5,X
              SBC   CLIPPTS+1,X
              STA   CLIPMAG+1
              BVC   :SIGN
              EOR   #$80
:SIGN         BPL   :CALC
              INC   CLIPSIGN
              SEC
              LDA   #0
              SBC   CLIPMAG
              STA   CLIPMAG
              LDA   #0
              SBC   CLIPMAG+1
              STA   CLIPMAG+1
:CALC         JSR   CLIPMULDIV       ; X preserved
              LDA   CLIPSIGN
              BNE   :SUB
              CLC
              LDA   CLIPPTS,X
              ADC   CLIPPROD
              STA   CLIPPTS,X
              LDA   CLIPPTS+1,X
              ADC   CLIPPROD+1
              STA   CLIPPTS+1,X
              RTS
:SUB          SEC
              LDA   CLIPPTS,X
              SBC   CLIPPROD
              STA   CLIPPTS,X
              LDA   CLIPPTS+1,X
              SBC   CLIPPROD+1
              STA   CLIPPTS+1,X
              RTS

CLIPGETEDGE   LDA   CLIPWIN,Y
              STA   CLIPEDGE
              LDA   CLIPWIN+1,Y
              STA   CLIPEDGE+1
              RTS

* Unsigned 16x16 -> 32, then 32/16 -> 16.
* Preconditions: denominator nonzero, numerator <= denominator.
* Product upper word is then strictly less than denominator.
* X preserved. Y destroyed. Result low word of CLIPPROD.
CLIPMULDIV    LDA   CLIPNUM
              STA   CLIPPROD
              LDA   CLIPNUM+1
              STA   CLIPPROD+1
              STZ   CLIPPROD+2
              STZ   CLIPPROD+3
              LDY   #16
:MUL          LDA   CLIPPROD
              LSR   A
              BCC   :SHIFT
              CLC
              LDA   CLIPPROD+2
              ADC   CLIPMAG
              STA   CLIPPROD+2
              LDA   CLIPPROD+3
              ADC   CLIPMAG+1
              STA   CLIPPROD+3
:SHIFT        ROR   CLIPPROD+3
              ROR   CLIPPROD+2
              ROR   CLIPPROD+1
              ROR   CLIPPROD
              DEY
              BNE   :MUL
              LDY   #16
:DIV          ASL   CLIPPROD
              ROL   CLIPPROD+1
              ROL   CLIPPROD+2
              ROL   CLIPPROD+3
* Carry here is the 17th bit of the remainder.
              BCS   :TAKE
              LDA   CLIPPROD+3
              CMP   CLIPDEN+1
              BCC   :NEXT
              BNE   :TAKE
              LDA   CLIPPROD+2
              CMP   CLIPDEN
              BCC   :NEXT
:TAKE         SEC
              LDA   CLIPPROD+2
              SBC   CLIPDEN
              STA   CLIPPROD+2
              LDA   CLIPPROD+3
              SBC   CLIPDEN+1
              STA   CLIPPROD+3
              INC   CLIPPROD
:NEXT         DEY
              BNE   :DIV
              RTS
* Validate VDU24 absolute logical coordinates, in SHRVDUQ+0..7.
* Unsigned tests also reject negative endpoints. Carry set on success.
* Commit only a valid rectangle. Does not alter SHRVDUQ.
CLIPSETWIN    CLD
              LDA   SHRVDUQ+5
              CMP   #5
              BCS   :BAD
              LDA   SHRVDUQ+7
              CMP   #4
              BCS   :BAD
              LDA   SHRVDUQ+4
              CMP   SHRVDUQ
              LDA   SHRVDUQ+5
              SBC   SHRVDUQ+1
              BCC   :BAD
              LDA   SHRVDUQ+6
              CMP   SHRVDUQ+2
              LDA   SHRVDUQ+7
              SBC   SHRVDUQ+3
              BCC   :BAD
              LDX   #7
:COPY         LDA   SHRVDUQ,X
              STA   CLIPWIN,X
              DEX
              BPL   :COPY
              SEC
              RTS
:BAD          CLC
              RTS

* Reset on VDU26 and MODE in both graphics backends.
CLIPRESET     LDX   #7
:COPY         LDA   CLIPDEFAULT,X
              STA   CLIPWIN,X
              DEX
              BPL   :COPY
              RTS
CLIPDEFAULT   DW    0,0,1279,1023

* HGR CLG: set FDRAW rectangle to the logical window, in screen pixels.
* Same floor scaling as HGRCOORD. Y increases upwards logically.
* Main memory, 65C02 binary arithmetic. Uses clipping scratch only.
CLIPHGRRECT   CLD
              LDX   #0
              JSR   CLIPHGRX
              LDA   CLIPPROD
              STA   FDRAWADDR+6
              LDA   CLIPPROD+1
              STA   FDRAWADDR+7
              LDX   #4
              JSR   CLIPHGRX
              LDA   CLIPPROD
              STA   FDRAWADDR+9
              LDA   CLIPPROD+1
              STA   FDRAWADDR+10
              LDX   #6
              JSR   CLIPHGRY
              STA   FDRAWADDR+8
              LDX   #2
              JSR   CLIPHGRY
              STA   FDRAWADDR+11
              RTS
CLIPHGRX      LDA   #7
              LDY   #32
              BRA   CLIPHGRSCALE
CLIPHGRY      LDA   #3
              LDY   #16
              JSR   CLIPHGRSCALE
              SEC
              LDA   #191
              SBC   CLIPPROD
              RTS
CLIPHGRSCALE  STA   CLIPNUM
              STZ   CLIPNUM+1
              STY   CLIPDEN
              STZ   CLIPDEN+1
              LDA   CLIPWIN,X
              STA   CLIPMAG
              LDA   CLIPWIN+1,X
              STA   CLIPMAG+1
              JMP   CLIPMULDIV
CLIPEND
