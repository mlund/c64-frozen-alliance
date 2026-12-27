; Clock wipe, stars, logo zoom, then unpack and start the crawl.
        .include "../build/resident.asm"
s_    = $30          ; logo scale
sold  = $31          ; scale of the previous frame
thk   = $32          ; 1 = two-pixel lines
next  = $33          ; stars revealed so far
p     = $34
q     = $36
seg   = $38
xl    = $39
xh    = $3a
row   = $3b
count = $3c
left_ = $3d          ; rows until the line ends
tmp   = $3e
top   = $3f          ; band to paint
bot   = $40
areal = $41          ; region to repaint: what this buffer showed last
arear = $42
areat = $43
areab = $44
code  = $45          ; page offset of the painting code: 0 or 2
buf   = $46
thin  = $47          ; tables hold one-pixel lines
lm    = $48
base  = $49          ; frame the zoom starts, 2 bytes
level = $4b
glow  = $4c          ; logo still brightening
turn  = $c400        ; wipe position of every cell
edge  = $c800        ; glyph by distance from the wipe: solid, dither, 0 = not yet
night = $cc00        ; dusk colours by raster line, three pages
QUIET = 50           ; frames of music before anything moves
pos   = $0400        ; coordinate -> scaled coordinate
col   = $0700        ; x & $f8, built here to save a page in the file
lbuf  = $0500        ; one row of the logo, every eighth byte up to $0638
oldl  = $0501        ; per buffer, in the gaps of lbuf
oldr  = $0503
oldt  = $0505
oldb  = $0509
PACKED= $c000-(blobend-blob)
ROW0  = 84           ; scaled coordinate of the first logo line
ROWS  = 90
tint  = $dc00        ; colours sit at the foot of the second bitmap, clear of the logo
BOTTOM= 51+15*8-6    ; below here only $e000 is shown, so the tables fit in the other
bits  = $d400        ; tables by x, built here to keep the file small
bits1 = $d500
left  = $d600
right = $d700
right1= $d800
colr  = $d900        ; one cell further for thick lines
FLIP  = $e000+$e000+29*320+39*8+7   ; pixel address + that of its lower twin
FLIPC = tint+tint+1199              ; the same for colour cells
THEME = 377          ; frame the tune's main theme enters
DRAW  = 6            ; frames from here to the first logo on screen
LEFT  = 32           ; screen x of scaled coordinate 0
THINAT = 100         ; scale below which lines get thin

* = $0801
        .binary "../build/image.bin", $0801-$0400, $2000-$0801
* = $2000
        sei
        lda #$35
        sta $01
        lda #0
        ldx #$7e
-       sta $01,x
        dex
        cpx #1
        bne -
        lda #$7f            ; no interrupts until the logo: tick plays the music
        sta $dc0d
        sta $dd0d
        lda $dc0d
        lda $dd0d
        ; The wipe's soft edge needs glyphs of its own, so show a copy of the
        ; text screen at $c000 with the font at $e000.
        lda $d018           ; upper or lower case
        and #2
        asl
        asl
        ora #$d0
        sta p+1
        lda #$e0
        sta q+1
        lda #$33
        sta $01
        ldx #8
        ldy #0
-       lda (p),y
        sta (q),y
        iny
        bne -
        inc p+1
        inc q+1
        dex
        bne -
        lda #$35
        sta $01
        ldx #14*4+3         ; dither glyphs from $f0 on
-       txa
        pha
        and #3
        sta tmp
        txa
        and #$fc
        asl
        ora tmp
        tay
        lda dots,x
        sta $e000+$f0*8,y
        sta $e000+$f0*8+4,y
        pla
        tax
        dex
        bpl -
        ldx #0
        ldy #249
-       .for k = 0, k < 500, k += 250
        lda $0400+k,x
        sta screen+k,x
        lda $0400+500+k,x
        sta screen+500+k,x
        lda angle+k,x
        sta turn+k,x
        clc                 ; the opposite cell comes half a turn later
        adc #WIPE/2
        cmp #WIPE
        bcc +
        sbc #WIPE
+       sta turn+750-k,y
        .next
        dey
        inx
        cpx #250
        bne -
        ldx #WIPE-1
-       lda #$a0
        sta edge,x
        lda #0
        sta edge+WIPE+SOFT,x
        dex
        cpx #$ff
        bne -
        ldx #SOFT-1
-       txa
        lsr
        eor #$ff
        sec
        adc #$f0+14
        sta edge+WIPE,x
        dex
        bpl -

        lda #0
        jsr music
        jsr tick
        lda $dd00           ; VIC bank 3
        and #$fc
        sta $dd00
        lda #$08
        sta $d018
        ldx #1              ; first frames repaint everything. Set here: this was the visible text screen
-       lda #8
        sta oldl,x
        lda #$f8
        sta oldr,x
        lda #ROW0
        sta oldt,x
        lda #ROW0+ROWS-1
        sta oldb,x
        dex
        bpl -

        ldx #0
-       txa
        and #$f8
        sta col,x
        inx
        bne -
        ldx #QUIET
        jsr ticks

        ; clock wipe: cover the text screen in the border colour
        lda #0
        sta level
wipe1   jsr tick
        ldx level
        lda ease,x
        sta near1+1
        sta near2+1
        sta near3+1
        sta near4+1
        txa
        ldx #0
        lsr                 ; half the cells per frame
        bcs odd
even    ldy turn+0,x
near1   lda edge,y
        beq +
        sta screen+0,x
        lda $d020
        sta $d800+0,x
+       ldy turn+500,x
near2   lda edge,y
        beq +
        sta screen+500,x
        lda $d020
        sta $d800+500,x
+       inx
        cpx #250
        bne even
        beq swept
odd     ldy turn+250,x
near3   lda edge,y
        beq +
        sta screen+250,x
        lda $d020
        sta $d800+250,x
+       ldy turn+750,x
near4   lda edge,y
        beq +
        sta screen+750,x
        lda $d020
        sta $d800+750,x
+       inx
        cpx #250
        bne odd
swept   inc level
        lda level
        cmp #SWEEP+1
        bne wipe1

        ldx #6
        jsr ticks
        ; Dusk: night falls from the top. There are no shades between the two
        ; blues and black, so mix them line by line: 256 lines of black, 256 of
        ; mixture, 256 of border colour, and a window sliding up through them.
        ldx #0
-       lda #0
        sta night,x
        lda $d020
        sta night+$200,x
        txa
        lsr
        lsr
        lsr
        lsr
        and #7
        sta tmp
        txa
        and #7
        tay
        lda order8,y
        cmp tmp             ; carry clear: the lighter of the two
        txa
        bmi +
        lda #0
        bcs ++
        lda #6
        bcc ++
+       lda #6
        bcs +
        lda $d020
+       sta night+$100,x
        inx
        bne -
        lda #$0b            ; display off: the border colour fills the screen
        sta $d011
        lda #0
        sta $d021
        sta $d015
        sta p
        lda #<night+$200-8
        sta seg
        lda #>night+$200-8
        sta seg+1
dusk    lda #278-256        ; below the window; the music has to wait for it
        jsr play
        ldy seg
        lda seg+1
        sta p+1
        iny                 ; above the window: the prevailing shade
        lda (p),y
        sta $d020
        dey
        lda #278-256-1
-       cmp $d012
        bne -
        jsr shade
        lda seg
        sec
        sbc #8              ; the pattern's height, so it stands still
        sta seg
        bcs dusk
        dec seg+1
        lda seg+1
        cmp #>night
        bcs dusk
        lda #278-256
        jsr play

        lda #$c0            ; clear both bitmaps, a few pages per frame
        sta p+1
        lda #0
        sta p
        ldx #$3f
        ldy #0
clear   txa
        and #3
        bne +
        jsr tick
+       lda #$34
        sta $01
        lda #0
-       sta (p),y
        iny
        bne -
        lda #$35
        sta $01
        inc p+1
        dex
        bne clear
        lda #0
        ldy #$3f
-       sta $ff00,y
        dey
        bpl -

        ; all stars, black for now
        ldx #NSTAR-1
        ldy #0
-       lda stlo,x
        sta p
        lda sthi,x
        sta p+1
        lda stbit,x
        sta (p),y
        dex
        bpl -
        ldx #NTWINK+TWINS-1 ; some again below, turned half a circle
-       sec
        lda #<FLIP
        sbc stlo,x
        sta p
        lda #>FLIP
        sbc sthi,x
        sta p+1
        lda stbit,x
        sta tmp
        lda #0
        ldy #8
-       lsr tmp
        rol
        dey
        bne -
        sta (p),y
        dex
        cpx #NTWINK
        bcs --

        jsr tick
        lda #$34
        sta $01
        ldx #0
-       txa
        and #7
        tay
        .for t = 0, t < 3, t += 1
        lda pats+t*8,y
        sta bits+t*$100,x
        .next
        inx
        bne -
        lda #$35
        sta $01
        jsr tick
        lda #$34
        sta $01
-       txa
        and #7
        tay
        .for t = 3, t < 5, t += 1
        lda pats+t*8,y
        sta bits+t*$100,x
        .next
        lda col+1,x
        sta colr,x
        inx
        bne -
        lda #$f8
        sta colr+255
        lda #$35
        sta $01
        lda #$78            ; screen $dc00, bitmap $e000
        sta $d018
        sta show
        sta cur
        sta sky
        jsr swap
        lda #$c8
        sta $d016
        jsr tick
        lda #$3b
        sta $d011

        lda #0              ; the stars come out one by one
        sta level
        ; meanwhile, park the packed crawl right below $c000. Top first: the
        ; two places may overlap.
        ldy #0
        lda #<blobend-$100
        sta seg
        lda #>blobend-$100
        sta seg+1
        lda #<$bf00
        sta q
        lda #>$bf00
        sta q+1
        ldx #>(blobend-blob+$ff)
park    txa
        and #1
        bne +
        jsr tick
        stx count
        jsr dawn
        ldx count
+       ldy #$ff
        cpx #1
        beq last
-       lda (seg),y
        sta (q),y
        dey
        bne -
        lda (seg),y
        sta (q),y
        jmp +
last    lda (seg),y         ; stop at the first byte: the logo's code may
        sta (q),y           ; start right below
        cpy #<PACKED
        beq +
        dey
        bcs last
+       dec seg+1
        dec q+1
        dex
        bne park
-       jsr tick
        jsr dawn
        lda level
        cmp #64
        bne -

        jsr tick            ; the next loop takes most of a frame
        ldx #0              ; the logo starts out brown; stars bring their own shade
        lda #$34
        sta $01
paper   .for k = 0, k < 1000, k += 200
        lda tint+k,x
        bne +
        lda #k < 600 ? $90 : $70
        sta tint+k,x
+
        .next
        inx
        cpx #200
        bne paper
        lda #$35
        sta $01

-       jsr tick            ; hold the stars until the theme is due
        lda jiffy
        cmp #<THEME-DRAW
        bne -
        lda jiffy+1
        cmp #>THEME-DRAW
        bne -

        lda #$20
        sta back
        lda #<irq
        sta $fffe
        lda #>irq
        sta $ffff
        lda #<nmi
        sta $fffa
        lda #>nmi
        sta $fffb
        lda #BOTTOM
        sta split
        sta $d012
        lda #1
        sta rate
        lda #240            ; stars beside the full-size logo stay
        sta sold
        lda #1
        sta thk
        lda jiffy
        clc
        adc #HOLD
        sta base
        lda jiffy+1
        adc #0
        sta base+1
        lda #1
        sta $d01a
        sta $d019
        lda #$34
        sta $01
        cli
        jsr stars

frame   lda jiffy+1
        ldx jiffy
        cmp jiffy+1
        bne frame
        tay
        txa
        sec
        sbc base
        tax
        tya
        sbc base+1
        bcs +
        ldx #0
        txa
+       lsr
        txa
        ror
        cmp #STEPS
        bcs done
        tax
        lda zoom,x
        sta s_
        jsr scale
        jsr area
        jsr bands
        jsr lines
        jsr stars           ; after painting, or this buffer would lose them
        jsr fade
        lda s_
        sta sold
        jsr flip
        jsr warm
        lda level
        bne +
        jmp frame
+
        lda #0              ; first logo on screen: drop the stars it covers
        sta level
        jsr hide
        lda #4
        sta glow
        jmp frame

; the logo brightens a shade on every other frame drawn: brown, orange, yellow
warm    lda glow
        beq warmed
        dec glow
        lsr
        bcs warmed
        tay
        ldx #0
-       .for k = 0, k < 600, k += 200
        lda tint+k,x
        cmp ember,y
        bne +
        lda ember-1,y
        sta tint+k,x
+
        .next
        inx
        cpx #200
        bne -
warmed  rts
ember   .byte $70,$80,$90

done    jsr wipe            ; both buffers empty, ending on $e000
        jsr flip
        jsr wipe
        jsr flip
        lda back
        bne +
        jsr flip
+       lda #0
        sta sold
        jsr stars
        ldx #0              ; colours to where the crawl wants them
-       .for k = 0, k < 1000, k += 250
        lda tint+k,x
        sta screen+k,x
        .next
        inx
        cpx #250
        bne -
        sei
        lda #$08
        sta show
        sta cur
        sta sky
        jsr swap
        cli
        lda #<PACKED
        sta src
        lda #>PACKED
        sta src+1
        jmp unpack

; without the interrupt: wait for the lower border and play the music
ticks   jsr tick
        dex
        bne ticks
        rts
tick    lda #251
play    cmp $d012           ; a = raster line to play at
        bne play
        txa
        pha
        tya
        pha
        jsr music+3
        inc jiffy
        bne +
        inc jiffy+1
+       pla
        tay
        pla
        tax
nap     rts

dawn    lda #$34            ; one frame of the stars coming out
        sta $01
        ldx #NSTAR-1
-       lda ccelo,x
        sta p
        lda ccehi,x
        sta p+1
        txa
        and #31
        sta tmp
        lda level
        sec
        sbc tmp
        bcs +
        lda #0
+       lsr
        lsr
        lsr
        cmp strank,x
        bcc +
        lda strank,x
+       tay
        lda shades,y
        ldy #0
        sta (p),y
        cpx #NTWINK+TWINS
        bcs +
        cpx #NTWINK
        bcc +
        sta tmp             ; its twin below
        lda #<FLIPC
        sbc p
        sta p
        lda #>FLIPC
        sbc p+1
        sta p+1
        lda tmp
        sta (p),y
+       dex
        bpl -
        lda #$35
        sta $01
        inc level
        rts

hide    ldx next
-       cpx #NSTAR
        beq +
        ldy order,x
        lda stlo,y
        sta p
        lda sthi,y
        sta p+1
        lda ccelo,y
        sta q
        lda ccehi,y
        sta q+1
        ldy #0
        tya
        sta (p),y
        lda #$90
        sta (q),y
        inx
        bne -
+       rts

; Trade places: normally the top of the screen is fixed and the bottom flips;
; the logo needs it the other way round. Also moves the twinkling cells.
swap    ldx #1
-       lda noflip+1,x
        tay
        lda irqtop+1,x
        sta noflip+1,x
        tya
        sta irqtop+1,x
        dex
        bpl -
        ldx #NTWINK-1
-       lda celhi,x
        eor #(>screen) ^ (>tint)
        sta celhi,x
        dex
        bpl -
        rts

flip    lda #$78
        ldx back
        beq +
        lda #$70
+       sta show
        lda #1
        sta pend
-       lda pend
        bne -
        lda back
        eor #$20
        sta back
        rts

; light the stars the logo no longer covers in either buffer
stars   ldx next
        cpx #NSTAR
        beq +
        lda reveal,x
        cmp sold
        bcc +
        inc next
        ldy order,x
        lda stlo,y
        sta p
        lda sthi,y
        sta p+1
        ldx #0
        lda (p,x)
        ora stbit,y
        sta (p,x)
        lda p+1
        eor #$20
        sta p+1
        lda (p,x)
        ora stbit,y
        sta (p,x)
        lda ccelo,y
        sta p
        lda ccehi,y
        sta p+1
        ldx strank,y
        lda shades,x
        ldx #0
        sta (p,x)
        cpy #NTWINK
        bcs stars
        lda twphase,y
        and #$7f
        sta twphase,y
        bpl stars
+       rts

; pos[128 +- i] = 128 +- i*scale/256
scale   lda s_
        cmp #THINAT
        bcs +
        lda thin
        bne +
        inc thin            ; once: switch the tables to one-pixel lines
        dec thk
        ldx #0
-       lda bits1,x
        sta bits,x
        lda right1,x
        sta right,x
        lda col,x
        sta colr,x
        inx
        bne -
+       ldx #0
        ldy #128
        sty top             ; 128 + i*scale/256
        sty bot             ; 128 - i*scale/256
        lda #128            ; rounding
        sta xl
-       lda top
        sta pos+128,x
        lda bot
        sta pos,y
        lda xl
        clc
        adc s_
        sta xl
        bcc +
        inc top
        dec bot
+       inx
        dey
        bne -
        rts

; repaint what this buffer showed; it covers the new, smaller logo
area    ldx #0
        lda back
        beq +
        inx
+       stx buf
        txa
        asl
        sta code
        lda oldl,x
        sta areal
        lda oldr,x
        sta arear
        lda oldt,x
        sta areat
        lda oldb,x
        sta areab
        ldy pos+2
        lda col,y
        sta oldl,x
        ldy pos+254
        lda colr,y
        sta oldr,x
        lda pos+84
        sta oldt,x
        lda pos+172
        clc
        adc thk
        sta oldb,x
        rts

wipe    jsr area
        jsr zero
        lda areat
        sta top
        lda areab
        sta bot
        jmp run

zero    lda #0
        .for c = 0, c < 256, c += 8
        sta lbuf+c
        .next
        rts

; horizontal line from x to y in the row buffer
span    lda left,x
        sta lm
        lda col,x
        cmp colr,y
        beq short
        tax
        lda lm
        ora lbuf,x
        sta lbuf,x
        lda colr,y
        sta tmp
        lda right,y
        ldy tmp
        ora lbuf,y
        sta lbuf,y
-       txa
        clc
        adc #8
        tax
        cpx tmp
        bcs +
        lda #$ff
        sta lbuf,x
        bcc -
+       rts
short   tax
        lda right,y
        and lm
        ora lbuf,x
        sta lbuf,x
        rts

; stamp the row buffer on lines top..bot
run     ldy bot
        cpy top
        bcs +
        rts
+       lda clrlo+1-ROW0,y
        sta p
        lda clrhi+1-ROW0,y
        clc
        adc code
        sta p+1
        ldx top
        lda clrlo-ROW0,x
        sta enter+1
        lda clrhi-ROW0,x
        clc
        adc code
        sta enter+2
        ldy #0              ; leave after the last line
        lda #$4c
        sta (p),y
        iny
        lda #<leave
        sta (p),y
        iny
        lda #>leave
        sta (p),y
        ldx arear
        sec
paint   lda lbuf,x
enter   jmp $ffff
leave   txa
        sbc #8              ; carry is always set here
        tax
        cpx areal
        bcs paint
        ldx bot
        ldy #0
        lda #$9d            ; sta abs,x
        sta (p),y
        iny
        lda rowlo+1-ROW0,x
        sta (p),y
        iny
        lda rowhi+1-ROW0,x
        eor back
        sta (p),y
        rts

; sloped lines, one pixel pair per screen line, cell by cell
lines   ldx #ND-1
dloop   stx seg
        lda dslope,x
        sta slope+1
        lda dstep,x
        sta step
        ldy dx0,x
        lda pos,y
        sta xh
        ldy dy0,x
        lda pos,y
        sta row
        ldy dy1,x
        lda pos,y
        sec
        sbc row
        sta left_
        inc left_
        lda #$80
        sta xl
dcell   ldx row
        lda rowlo-ROW0,x
        sta p
        lda rowhi-ROW0,x
        eor back
        sta p+1
        lda p               ; lines left in this cell
        and #7
        eor #7
        clc
        adc #1
        cmp left_
        bcc +
        lda left_
+       sta count
        clc
        adc row
        sta row
        lda left_
        sec
        sbc count
        sta left_
dline   ldx xh
        ldy col,x
        lda (p),y
        ora bits,x
        sta (p),y
        lda xl
        clc
slope   adc #0
        sta xl
        bcc +
step    inc xh
+       inc p
        dec count
        bne dline
        lda left_
        bne dcell
        ldx seg
        dex
        bpl dloop
        rts

; the last few sizes burn out
fade    lda s_
        cmp #26
        bcs ++
        ldx #$80
        cmp #17
        bcs +
        ldx #$90
        cmp #11
        bcs +
        ldx #$b0
+       txa
        ldx #9
-       sta tint+(MIDROW-1)*40+15,x
        sta tint+(MIDROW+0)*40+15,x
        sta tint+(MIDROW+1)*40+15,x
        dex
        bpl -
+       rts

shades  .byte $00,$b0,$c0,$f0,$10
order8  .byte 0,4,2,6,1,5,3,7

LINE    .function r
        .endf $e000+(BOXTOP+r)/8*320+(BOXTOP+r)%8+LEFT
clrlo   .byte <(ccode+range(ROWS+1)*3)
clrhi   .byte >(ccode+range(ROWS+1)*3)
        .include "../build/logo.asm"

        .align 256
pats    .byte $c0,$60,$30,$18,$0c,$06,$03,$03   ; the pair never straddles
        .byte $80,$40,$20,$10,$08,$04,$02,$01
        .byte $ff,$7f,$3f,$1f,$0f,$07,$03,$01
        .byte $c0,$e0,$f0,$f8,$fc,$fe,$ff,$80
        .byte $80,$c0,$e0,$f0,$f8,$fc,$fe,$ff

        .align 256
; One store per logo line; the copy $200 on serves the other bitmap.
ccode   .for r = 0, r <= ROWS, r += 1
        sta LINE(r),x
        .next
rowlo   .byte <LINE(range(ROWS+1))
rowhi   .byte >LINE(range(ROWS+1))
shade   ldx #9              ; put the colour change between two lines
-       dex
        bne -
        ldx #0
line    lda (p),y           ; 63 cycles, one raster line
        sta $d020
        jsr nap
        jsr nap
        nop
        nop
        nop
        nop
        nop
        bit p
        iny
        bne +
        inc p+1
        jmp ++
+       nop
        nop
        bit p
+       dex
        bne line
        iny                 ; and below it
        lda (p),y
        sta $d020
        rts
        .cerror (>shade) != (>(*-1)), "dusk loop crosses a page"
        .fill ccode+$200-*
        .for r = 0, r <= ROWS, r += 1
        sta LINE(r)-$2000,x
        .next

blob    .binary "../build/crawl.lz"
blobend
        .cerror blob > PACKED, "intro overlaps the packed crawl"
