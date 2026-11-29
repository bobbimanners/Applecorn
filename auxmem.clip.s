* AUXMEM.CLIP.S
* Shared full-screen clipping wrapper for VDU 25 lines and points.
* GFXPOSN/GFXLAST have already been updated by VDU25.
* Never replace logical cursor history with clipped endpoints.
* GPLv3 (Applecorn contribution).

GFXCLIPPLOT   LDA   VDUQ+4
              AND   #$E8
              CMP   #$48
              BEQ   :CLIP              ; include search-only fills
              LDA   VDUQ+4
              AND   #3
              BEQ   :OLD
              LDA   VDUQ+4
              AND   #$E0
              BEQ   :CLIP
              CMP   #$40                ; point, both fills, triangle
              BEQ   :CLIP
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
              JSR   CLIPCALL
              CMP   #$C0
              BEQ   CLIPFILLEND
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
CLIPFILLEND   LDX   #7
              >>>   RDMAIN
:LOOP         LDA   CLIPPTS,X
              STA   GFXPOSNX,X         ; replace current and previous endpoints
              DEX
              BPL   :LOOP
              >>>   RDAUX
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

* Shared transfer also returns A to OSWORD 9.
CLIPCALL      >>>   XF2MAIN,CLIPENTRY
CLIPRET       >>>   ENTAUX
              RTS
