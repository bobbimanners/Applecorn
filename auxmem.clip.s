* AUXMEM.CLIP.S
* Shared full-screen clipping wrapper for VDU 25 lines and points.
* GFXPOSN/GFXLAST have already been updated by VDU25.
* Never replace logical cursor history with clipped endpoints.
* GPLv3 (Applecorn contribution).

GFXCLIPPLOT   LDA   VDUQ+4
              AND   #3
              BEQ   :OLD
              LDA   VDUQ+4
              AND   #$F0
              BEQ   :CLIP
              CMP   #$40
              BEQ   :CLIP
              LDA   VDUQ+4
              AND   #$F8
              CMP   #$50
              BNE   :OLD
              BIT   VDUSCREEN
              BMI   :CLIP           ; HGR triangle, SHR deferred
:OLD          JMP   GFXPLOTTER
:CLIP         LDX   #7
              >>>   WRTMAIN
:COPY         LDA   GFXPOSNX,X      ; Current point, then previous
              STA   CLIPPTS,X
              DEX
              BPL   :COPY
              LDX   #3
:THIRD        LDA   GFXPREVX,X
              STA   TRIPREV,X
              DEX
              BPL   :THIRD
              LDA   VDUQ+4
              STA   CLIPMODE
              >>>   WRTAUX
              >>>   XF2MAIN,CLIPENTRY
CLIPRET       >>>   ENTAUX
              >>>   RDMAIN
              LDA   CLIPSTATUS
              >>>   RDAUX
              CMP   #$80
              BCS   CLIPMOVEND
              PHA                   ; Status, across rasterizer calls
              AND   #2
              BEQ   :DRAW
* Establish explicit clipped starting point without drawing.
              LDA   VDUQ+4
              PHA
              STZ   VDUQ+4
              LDX   #7
              JSR   CLIPLOAD
              JSR   GFXPLOTTER
              PLA
              STA   VDUQ+4
:DRAW         LDX   #3
              JSR   CLIPLOAD
              JSR   GFXPLOTTER
              PLA
              AND   #1
              BNE   CLIPMOVEND
              RTS

* Restore original endpoint as a MOVE (also handles rejected plots).
* This keeps rasterizer cursor behaviour for subsequent non-line PLOTs.
CLIPMOVEND    LDA   VDUQ+4
              PHA
              STZ   VDUQ+4
              LDX   #3
:L1           LDA   GFXPOSNX,X
              STA   VDUQ+5,X
              DEX
              BPL   :L1
              JSR   GFXPLOTTER
              PLA
              STA   VDUQ+4
              RTS

* Read four bytes from main RAM. X=3 for end, 7 for start.
CLIPLOAD      LDY   #3
              >>>   RDMAIN
:L1           LDA   CLIPPTS,X
              STA   VDUQ+5,Y
              DEX
              DEY
              BPL   :L1
              >>>   RDAUX
              RTS
