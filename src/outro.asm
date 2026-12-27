; Finale: pan to a full star field, jump to light speed, arrive, reset.
; Lives in gaps the crawl leaves and reuses the crawl's memory for tables.
finale .block
NS     = 112         ; as many as the pan can move every frame
p      = $30
q      = $32
dy     = $34
vel    = $35         ; pan speed, 8.8
yfrac  = $37
rnd    = $38
n      = $3a
t1     = $3b
t2     = $3c
den    = $3d
cnt    = $3e         ; 2 bytes
seen   = $40         ; last frame waited for
SONG   = $1900       ; frames: the tune has just died away
TAB    = $2000
rlow   = TAB         ; bitmap line addresses
rhigh  = TAB+$100
xlo    = TAB+$200    ; star arrays
xhi    = TAB+$300
ys     = TAB+$400
clo    = TAB+$500    ; x & $f8
dot    = TAB+$600
plo    = TAB+$700    ; where the star is plotted
phi    = TAB+$800
hue    = TAB+$900
wait   = TAB+$a00    ; lines until it enters from above
pace   = TAB+$b00    ; jump: speed, growing with distance
acc    = TAB+$c00
xf     = TAB+$d00
yf     = TAB+$e00
dxf    = TAB+$f00
dxi    = TAB+$1000
dyf    = TAB+$1100
dyi    = TAB+$1200
dist   = TAB+$1300   ; 1000 cells: distance from the centre

       lda #$08             ; $e000 from here on
       sta show
       lda #1
       sta pend
-      lda pend
       bne -
       jsr hush
       sta yfrac
       sta vel
       sta vel+1
       lda jiffy
       ora #1
       sta rnd

       ; bitmap line addresses
       lda #0
       sta p
       tay
       lda #$e0
       sta p+1
-      lda p
       sta rlow,y
       lda p+1
       sta rhigh,y
       inc p
       iny
       tya
       and #7
       bne -
       lda p                ; +320-8
       clc
       adc #$38
       sta p
       lda p+1
       adc #1
       sta p+1
       cpy #200
       bne -

       ; pick up the stars already in the sky
       ldx #0
       ldy #0
scan   lda rlow,y
       sta p
       lda rhigh,y
       sta p+1
       sty t1
       lda #0
       sta t2               ; x / 8
column ldy #0
       lda (p),y
       beq empty
       ldy #$ff
-      iny                  ; bit number
       asl
       bcc -
       sty n
       lda t2
       cmp #32
       lda #0
       rol
       sta xhi,x
       lda t2
       asl
       asl
       asl
       ora n
       sta xlo,x
       lda t1
       sta ys,x
       lda #0
       sta wait,x
       jsr derive
       jsr cell
       lda (q),y
       sta hue,x
       jsr plot
       inx
empty  lda p
       clc
       adc #8
       sta p
       bcc +
       inc p+1
+      inc t2
       lda t2
       cmp #40
       bne column
       ldy t1
       iny
       cpy #TOP*8
       bne scan

       ; the rest queue up above the screen
-      jsr place
       jsr random
       and #127
       cmp #200-TOP*8       ; what the pan has to fill
       bcs -
       adc #1
       sta wait,x
       inx
       cpx #NS
       bne -

       ; ease in, cruise, ease out
       ldx #0
       stx cnt
pan    jsr vsync
       lda cnt
       bmi cruise           ; frames 128-167
       lda #4
       jsr faster
       jmp +
cruise cmp #168
       bcc +
       lda #$fc
       jsr faster
+      jsr move
       inc cnt
       bne pan
-      jsr vsync            ; the last 40 frames of slowing down
       lda #$fc
       jsr faster
       jsr move
       lda vel
       ora vel+1
       bne -

panned jsr glint
       jsr distances
       lda #150
       jsr pause
       jsr hush

       ; aim every star away from the centre
       ldx #NS-1
aim    lda xlo,x
       sec
       sbc #160
       sta t1
       lda xhi,x
       sbc #0
       sta n                ; sign of dx
       bpl +
       lda #0
       sec
       sbc t1
       sta t1
+      lda ys,x
       sec
       sbc #100
       bcs +
       eor #$ff
       adc #1
+      sta t2
       lda #0
       sta xf,x
       sta yf,x
       sta acc,x
       lda ys,x
       cmp #100
       lda #0
       bcs +
       lda #$ff
+      sta cnt              ; sign of dy
       lda t1
       cmp t2
       bcc steep
       sta den
       jsr start
       lda t2
       jsr divide           ; minor/major, 0.8
       ldy cnt
       jsr signed
       sta dyi,x
       tya
       sta dyf,x
       ldy n
       jsr unit
       sta dxi,x
       lda #0
       sta dxf,x
       jmp +
steep  lda t2
       sta den
       jsr start
       lda t1
       jsr divide
       ldy n
       jsr signed
       sta dxi,x
       tya
       sta dxf,x
       ldy cnt
       jsr unit
       sta dyi,x
       lda #0
       sta dyf,x
+      dex
       cpx #$ff
       beq jump
       jmp aim

       ; the trails stay, so stepping the stars draws the streaks
jump   ldy #0               ; streak colours by distance
       jsr rings
       lda #40              ; one pass a frame, then two, then flat out
       sta cnt
-      jsr vsync
       jsr pass
       dec cnt
       bne -
       lda #30
       sta cnt
-      jsr vsync
       jsr pass
       jsr pass
       dec cnt
       bne -
       lda #240
       sta cnt
-      jsr pass
       dec cnt
       bne -

tunnel lda #160
       sta cnt
-      jsr vsync
       lda cnt              ; falling index: the rings run outwards
       and #31
       clc
       adc #32
       tay
       jsr rings
       dec cnt
       bne -

       ldx #0               ; one glow, swelling and fading
flash  stx cnt
       lda glare,x
       tay
       lda #$35
       sta $01
       sty $d020
       lda #$34
       sta $01
       tya
       ldx #0
-      sta screen,x
       sta screen+250,x
       sta screen+500,x
       sta screen+750,x
       inx
       cpx #250
       bne -
       lda #5
       jsr pause
       ldx cnt
       inx
       cpx #GLARES
       bne flash

       ; black on black now: wipe the streaks, then light new stars
       lda #$e0
       sta p+1
       ldy #0
       sty p
       ldx #$1f
       tya
-      sta (p),y
       iny
       bne -
       inc p+1
       dex
       bne -
-      sta $ff00,y
       iny
       cpy #$40
       bne -
       ldx #0
arrive jsr vsync
       jsr place
-      jsr random
       cmp #200
       bcs -
       sta ys,x
       jsr plot
       jsr cell
       lda hue,x
       sta (q),y
       inx
       cpx #NS
       bne arrive
       jsr glint
rest   jsr vsync
       lda jiffy+1
       cmp #>SONG
       bcc rest
       jmp close

vsync  lda seen             ; a slightly late caller catches up here
-      cmp jiffy
       beq -
       lda jiffy
       sta seen
       rts
pause  tay
-      jsr vsync
       dey
       bne -
       rts

; stop the interrupt from colouring cells
hush   ldy #NTWINK-1
-      lda twphase,y
       ora #$80
       sta twphase,y
       dey
       bpl -
       lda #0
       rts
; let the first stars twinkle where they are now
glint  ldx #NTWINK-1
-      jsr cell
       lda q
       sta cello,x
       lda q+1
       sta celhi,x
       lda twphase,x
       and #$7f
       sta twphase,x
       dex
       bpl -
       rts

random ldy #5               ; several shifts per call, or x and y correlate
-      lda rnd
       asl
       rol rnd+1
       bcc +
       eor #$2d
+      sta rnd
       dey
       bne -
       rts

faster clc                  ; a = signed change of speed
       tay
       adc vel
       sta vel
       tya
       bmi +
       lda #0
       .byte $2c
+      lda #$ff
       adc vel+1
       sta vel+1
       rts

move   lda yfrac
       clc
       adc vel
       sta yfrac
       lda vel+1
       adc #0
       beq still
       sta dy
       ldx #NS-1
mloop  lda wait,x
       beq active
       sec
       sbc dy
       beq enter
       bcc enter
       sta wait,x
       bcs mnext
enter  lda #0
       sta wait,x
       beq fresh
active lda plo,x
       sta p
       lda phi,x
       sta p+1
       ldy #0
       tya
       sta (p),y
       lda ys,x
       clc
       adc dy
       cmp #200
       bcs wrap
       sta ys,x
       tay
       and #7
       cmp dy
       bcc tint             ; entered another colour cell
draw   lda rlow,y           ; plot, inline: this has to fit one frame
       clc
       adc clo,x
       sta p
       sta plo,x
       lda rhigh,y
       adc xhi,x
       sta p+1
       sta phi,x
       ldy #0
       lda dot,x
       sta (p),y
mnext  dex
       bpl mloop
       rts
wrap   jsr place
fresh
tint   jsr cell
       lda hue,x
       sta (q),y
       ldy ys,x
       jmp draw
still  rts

unit   lda #1
       cpy #$80
       bcc +
       lda #$ff
+      rts
start  cmp #6               ; the innermost stars must move too
       bcs +
       lda #6
+      sta pace,x
       rts

; colour the screen by distance; y = offset into the palettes
rings  tya
       clc
       adc #<palette
       .for k = 0, k < 4, k += 1
       sta ring1+k*9+4
       .next
       lda #>palette
       adc #0
       .for k = 0, k < 4, k += 1
       sta ring1+k*9+5
       .next
       ldx #0
ring1
       .for k = 0, k < 1000, k += 250
       ldy dist+k,x
       lda palette,y
       sta screen+k,x
       .next
       inx
       cpx #250
       bne ring1
       rts

; The rest goes where BASIC had its screen, leaving room for a longer text.
here   = *
* = $0400
; fade every cell to black, then restart the machine
close  jsr hush
       lda #5
       sta cnt
dim    ldx #0
-      .for k = 0, k < 1000, k += 250
       lda screen+k,x
       lsr
       lsr
       lsr
       lsr
       tay
       lda darker,y
       sta screen+k,x
       .next
       inx
       cpx #250
       bne -
       lda #12
       jsr pause
       dec cnt
       bne dim
       lda #25
       jsr pause
       sei
       lda #$37
       sta $01
       lda #0
       sta $d01a
       sta $d011            ; black during the reset's memory test
       jmp $fce2
darker .byte $00,$f0,$00,$e0,$00,$00,$00,$00,$00,$00,$00,$00,$b0,$30,$60,$c0

; advance the stars; far ones step more often, and speed up as they go
pass   ldx #NS-1
ploop  lda acc,x
       clc
       adc pace,x
       sta acc,x
       bcc pnext
       lda xf,x
       clc
       adc dxf,x
       sta xf,x
       lda xlo,x
       adc dxi,x
       sta xlo,x
       lda dxi,x
       and #$80
       beq +
       lda #$ff
+      adc xhi,x
       sta xhi,x
       beq +
       cmp #2
       bcs gone
       lda xlo,x
       cmp #64
       bcs gone
+      lda yf,x
       clc
       adc dyf,x
       sta yf,x
       lda ys,x
       adc dyi,x
       sta ys,x
       cmp #200
       bcs gone
       inc pace,x
       bne +
       dec pace,x
+      jsr derive
       jsr plot
pnext  dex
       cpx #$ff
       bne ploop
       rts
gone   lda #0
       sta pace,x
       beq pnext

; star x: random column and colour, at the top
place  jsr random
       and #1
       sta xhi,x
       jsr random
       ldy xhi,x
       beq +
       cmp #64              ; 320 and up: draw again
       bcs place
+      sta xlo,x
       jsr random
       and #7
       tay
       lda hues,y
       sta hue,x
       lda #0
       sta ys,x
       sta wait,x
derive lda xlo,x
       and #$f8
       sta clo,x
       lda xlo,x
       and #7
       tay
       lda mask,y
       sta dot,x
       rts

plot   ldy ys,x
       lda rlow,y
       clc
       adc clo,x
       sta p
       sta plo,x
       lda rhigh,y
       adc xhi,x
       sta p+1
       sta phi,x
       ldy #0
       lda (p),y
       ora dot,x
       sta (p),y
       rts

; q = colour cell of star x, y = 0. Bitmap offset / 8 is the cell number.
cell   ldy ys,x
       lda rlow,y
       and #$f8
       clc
       adc clo,x
       sta q
       lda rhigh,y
       adc xhi,x
       and #$1f
       lsr
       ror q
       lsr
       ror q
       lsr
       ror q
       ora #>screen
       sta q+1
       ldy #0
       rts

; a*256/den, for a <= den
divide sta p
       lda #0
       sta p+1
       ldy #8
-      asl p
       lda p
       bcs +
       cmp den
       bcc ++
+      sbc den
       sta p
       sec
+      rol p+1
       dey
       bne -
       lda p+1
       rts
; fraction a, negated if y is negative: high byte in a, low in y
signed cpy #$80
       bcs +
       tay
       lda #0
       rts
+      eor #$ff
       clc
       adc #1
       tay
       beq +
       lda #$ff
       rts
+      lda #0
       rts
; dist = max(dx,dy) + min(dx,dy)/2 in cells
distances
       lda #<dist
       sta p
       lda #>dist
       sta p+1
       ldx #0               
drow   txa
       sec
       sbc #12
       bcs +
       eor #$ff
       adc #1
+      sta t1
       ldy #0
dcol   tya
       sec
       sbc #20
       bcs +
       eor #$ff
       adc #1
+      cmp t1
       bcs +
       pha                  
       lda t1
       sta t2
       pla
       lsr
       clc
       adc t2
       bcc ++
+      sta t2
       lda t1
       lsr
       clc
       adc t2
+      sta (p),y
       iny
       cpy #40
       bne dcol
       tya
       clc
       adc p
       sta p
       bcc +
       inc p+1
+      inx
       cpx #25
       bne drow
       rts
mask   .byte $80,$40,$20,$10,$08,$04,$02,$01
hues   .byte $10,$10,$10,$f0,$f0,$c0,$c0,$b0
glare  .byte $16,$1e,$13,$11,$11,$33,$33,$ee,$ee,$44,$66,$00
GLARES = *-glare
palette
       .byte $60,$60,$60,$60,$e0,$e0,$e0,$30,$30,$30,$10,$10,$10,$10,$10,$10
       .byte $10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10,$10
       .rept 2
       .byte $60,$60,$60,$60,$60,$60,$e0,$e0,$e0,$e0,$30,$30,$30,$10,$10,$10
       .byte $10,$10,$10,$30,$30,$30,$e0,$e0,$e0,$e0,$60,$60,$60,$60,$60,$60
       .endrept
       .cerror * > $0800, "finale part too big"
* = here
       .endblock
