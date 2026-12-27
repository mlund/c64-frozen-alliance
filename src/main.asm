; Perspective crawl, PAL C64. build/render.asm comes from tools/gen.py.
; Everything from $2000 up is packed while src/intro.asm runs in its place.

head  = $02          ; newest ring row
tptr  = $04          ; fillrow arguments
idp   = $06
ptr   = $08
back  = $0a          ; $00 = draw to $e000, $20 = draw to $c000
show  = $0b          ; $d018 for the crawl window
pend  = $0c          ; 1 = flip requested
phase = $0d
age   = $0e          ; frames since the last flip
late  = $0f          ; flips that missed the two-frame deadline
near  = $10          ; cursor: text pointer, row within the line
far   = $13
star  = $16          ; twinkle: next star, colour cell
cellp = $17
split = $19          ; raster line where the lower screen starts
rate  = $1a          ; frames per flip
jiffy = $1b          ; frame count, 2 bytes
src   = $20          ; unpacker
dst   = $22
copy  = $24
                     ; $fc/$fd belong to the music
screen= $c000
bitmap= $e000
ring  = $b000        ; 16 columns x 256 rows of slice ids: the index wraps itself
RATE  = 2            ; frames per scroll step

* = $0801
        .word nxt, 2026
        .byte $9e
        .text "2064"
        .byte 0
nxt     .word 0

* = $0810
start   jmp $2000           ; intro, or the crawl if built without one

; the intro ends here, with src set
unpack  lda #<$2000
        sta dst
        lda #>$2000
        sta dst+1
        jsr stream
        lda #<$c400
        sta dst
        lda #>$c400
        sta dst+1
        jsr stream
        lda #<$0400
        sta dst
        lda #>$0400
        sta dst+1
        jsr stream
        jmp crawl

getsrc  ldy #0
        lda (src),y
        inc src
        bne +
        inc src+1
+       tax                 ; sets Z, keeps A
        rts

stream  jsr getsrc
        beq eof
        bmi match
-       jsr put1            ; x = literals left
        dex
        bne -
        beq stream
match   and #$3f
        clc
        adc #2
        sta copy+2
        txa
        pha
        jsr getsrc
        eor #$ff            ; copy = dst - offset
        sec
        adc dst
        sta copy
        lda #$ff
        adc dst+1
        sta copy+1
        pla
        and #$40
        beq +
        jsr getsrc
        eor #$ff
        sec
        adc copy+1
        sta copy+1
+       ldy #0
-       lda (copy),y
        sta (dst),y
        iny
        cpy copy+2
        bne -
        tya
        clc
        adc dst
        sta dst
        bcc stream
        inc dst+1
        bcs stream
put1    ldy #0
        lda (src),y
        sta (dst),y
        inc src
        bne +
        inc src+1
+       inc dst
        bne eof
        inc dst+1
eof     rts

main    jsr newrow
        lda near            ; the text wrapped: its last line is long gone
        eor #<text
        sta ptr
        lda near+1
        eor #>text
        ora ptr
        ora near+2
        bne +
        jmp finale
+
        jsr patch1
        jsr patch2
        jsr render
drawn   lda #$08
        ldx back
        beq +
        lda #$00
+       sta show
        lda #1
        sta pend
-       lda pend
        bne -
        lda back
        eor #$20
        sta back
        inc head
        jmp main

irq     pha
        lda $01
        pha
        lda #$35
        sta $01
        lda phase
        bne irqtop
        inc jiffy
        bne +
        inc jiffy+1
+       inc age
        lda pend
        beq noflip
        lda age
        cmp rate
        bcc noflip          ; early: hold, so the speed stays constant
        beq +
        inc late
+       lda #0
        sta pend
        sta age
        lda show
        sta cur
noflip  lda cur
        sta $d018
        inc phase
        lda #0
        sta $d012
        lda #1
        sta $d019
        txa
        pha
        tya
        pha
        jsr music+3
        jmp restore
irqtop  lda sky             ; the intro swaps this and the split's source
        sta $d018
        lda split
        sta $d012
        dec phase
        lda #1
        sta $d019
        txa
        pha
        tya
        pha
        jsr spark
        lda #$34            ; the intro keeps its colours under the I/O area
        sta $01
        jsr twinkle
        jsr twinkle
restore pla
        tay
        pla
        tax
        pla
        sta $01
        pla
nmi     rti

; the same for sprites with a single star; the others would blink in step
spark   dec alnext
        bpl +
        lda #11
        sta alnext
+       ldx alnext
        cpx #NALONE
        bcs +
        lda alphase,x
        adc #2              ; carry is clear
        and #31
        sta alphase,x
        tay
        lda glow,y
        lsr
        lsr
        lsr
        lsr
        ldy alone,x
        sta $d027,y
+       rts
alnext  .byte 0
cur     .byte $08           ; buffer on display
sky     .byte $08           ; the part that never flips

; Add the newest row, and swap the row turning "far" for its filtered slices.
newrow  ldy near+2
        lda idlo0,y
        sta idp
        lda idhi0,y
        sta idp+1
        lda near
        sta tptr
        lda near+1
        sta tptr+1
        ldx head
        jsr fillrow
        ldx #near
        jsr advance
        ldy far+2
        lda idlo1,y
        sta idp
        lda idhi1,y
        sta idp+1
        lda far
        sta tptr
        lda far+1
        sta tptr+1
        lda head
        sec
        sbc #FAR
        tax
        jsr fillrow
        ldx #far

advance inc 2,x
        lda 2,x
        cmp #CELL
        bne +
        lda #0
        sta 2,x
        lda 0,x
        clc
        adc #COLS
        sta 0,x
        bcc +
        inc 1,x
+       lda 0,x
        cmp #<textend
        lda 1,x
        sbc #>textend
        bcc +
        lda #<text
        sta 0,x
        lda #>text
        sta 1,x
+       rts
        .include "../build/angle.asm"    ; the intro's, parked here to fill the gap
        .cerror * > $0c00, "main runs into the music"

* = $0c00
music   .binary SIDFILE, $7e    ; PSID header + load address

        .include "../build/twinkle.asm"
; one star per call, so the cost stays flat
twinkle ldx star
        bne +
        ldx #NTWINK
+       dex
        stx star
        lda twphase,x
        bmi +               ; the logo still covers it
        lda cello,x
        sta cellp
        lda celhi,x
        sta cellp+1
        lda twphase,x
        clc
        adc twspeed,x
        and #31
        sta twphase,x
        tay
        lda glow,y
        ldy #0
        sta (cellp),y
+       rts
glow    .byte $10,$10,$10,$10,$10,$10,$f0,$f0,$c0,$c0,$b0,$b0,$b0,$c0,$f0,$10
        .byte $10,$10,$10,$d0,$30,$e0,$60,$b0,$60,$e0,$30,$10,$10,$f0,$10,$10

        .cerror * > $2000, "resident data too big"

* = $2000
SPLIT = 51+TOP*8-8          ; in the blank row above the crawl
; set up the crawl; the display, music and stars are already running
crawl   ldx #0
        txa
-       .for p = 0, p < $10, p += 1
        sta ring+p*$100,x
        .next
        inx
        bne -
        ldx #$2e            ; sprites for the stars behind the text
-       ldy #$34
        sty $01
        ldy sprites,x
        lda #$35
        sta $01
        lda usable,x
        beq +
        tya
        sta $d000,x
+       dex
        bpl -
        lda #$34
        sta $01
        jsr under
        lda #0
        ldx #far+2-head
-       cpx #back-head
        bcc +
        cpx #near-head
        bcc skip            ; leave the interrupt's state alone
+       sta head,x
skip    dex
        bpl -
        lda #<text
        sta near
        lda #>text
        sta near+1
        lda #<FARTEXT
        sta far
        lda #>FARTEXT
        sta far+1
        lda #FARROW
        sta far+2
        ldx #28             ; the text's width up there
-       lda #$90            ; far rows fade out
        sta screen+TOP*40,x
        lda #$80
        sta screen+TOP*40+40,x
        dex
        cpx #11
        bcs -
        lda #$20            ; $e000 is shown, so draw $c000 first
        sta back
        lda #RATE
        sta rate
        lda #SPLIT
        sta split
        ldx #2              ; two frames for step one, counted from the new split
-       lda jiffy           ; line; the first one may still be the logo's
-       cmp jiffy
        beq -
        dex
        bne --
        lda #0
        sta age
        sta late
        jmp main
        .include "../build/usable.asm"
        .include "../build/render.asm"
        .cerror crawlend > ring, "finale runs into the ring by ", crawlend-ring
