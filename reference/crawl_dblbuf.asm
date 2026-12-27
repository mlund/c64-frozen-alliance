
ptr   = $fb
head  = $02
frow  = $03          ; 0..11: font row within text line
tptr  = $04          ; current text line
dst   = $06
bits  = $08
back  = $09          ; $00 = draw to $e000, $20 = draw to $c000
show  = $0a          ; $d018 value for the crawl window
pend  = $0b          ; 1 = flip requested
phase = $0c
font  = $0400        ; RAM copy of chargen
screen= $c000
bitmap= $e000
buf   = $a000        ; 64 rows x 128 bytes, one byte per pixel

* = $0801
        .word nxt, 2026
        .byte $9e
        .text "2064"
        .byte 0
nxt     .word 0

* = $0810
start   sei
        lda #$33            ; map character ROM at $d000
        sta $01
        ldx #0
-       lda $d000,x
        sta font,x
        lda $d100,x
        sta font+$100,x
        inx
        bne -
        lda #$35            ; all RAM + I/O
        sta $01
        lda #0
        sta $d020
        sta $d021
        sta head
        sta frow
        sta $d015
        lda #<text
        sta tptr
        lda #>text
        sta tptr+1

        ; clear $a000-$bfff and $e000-$ff3f
        lda #$a0
        ldx #$20
        jsr clear
        lda #$e0
        ldx #$1f
        jsr clear
        lda #$34
        sta $01
        lda #$d0
        ldx #$10
        jsr clear
        lda #$35
        sta $01
        ldy #$3f
        lda #0
-       sta $ff00,y
        dey
        bpl -

        ldx #0              ; colours: yellow on black
        lda #$70
-       sta screen,x
        sta screen+$100,x
        sta screen+$200,x
        sta screen+$2e8,x
        inx
        bne -
        ldx #39             ; depth fade on the far rows
-       lda #$90
        sta screen+TOP*40,x
        lda #$80
        sta screen+TOP*40+40,x
        lda #$10            ; white stars in the sky
        .for r = 0, r < TOP, r += 1
        sta screen+r*40,x
        .next
        dex
        bpl -
        ldx #NSTAR-1
-       lda stlo,x
        sta ptr
        lda sthi,x
        sta ptr+1
        ldy #0
        lda stbit,x
        sta (ptr),y
        dex
        bpl -

        lda $dd00           ; VIC bank 3 ($c000-$ffff)
        and #$fc
        sta $dd00
        lda #$08            ; screen $c000, bitmap $e000
        sta $d018
        sta show
        lda #$3b            ; bitmap mode, raster bit 8 = 0
        sta $d011
        lda #0
        sta pend
        sta phase
        lda #$20            ; A is shown, so draw B first
        sta back
        lda #<irq
        sta $fffe
        lda #>irq
        sta $ffff
        lda #<nmi
        sta $fffa
        lda #>nmi
        sta $fffb
        lda #$7f            ; CIA interrupts off
        sta $dc0d
        sta $dd0d
        lda $dc0d
        lda $dd0d
        lda #171            ; somewhere in char row 15
        sta $d012
        lda #1
        sta $d01a
        sta $d019
        lda #$34            ; all RAM; the IRQ maps I/O itself
        sta $01
        cli

main    jsr newrow
        jsr patch1
        jsr patch2
        jsr render
        lda #$08            ; show the buffer just drawn
        ldx back
        beq +
        lda #$00
+       sta show
        lda #1
        sta pend
wait    lda pend            ; until the split IRQ has flipped
        bne wait
        lda back
        eor #$20
        sta back
        lda head
        clc
        adc #1
        and #63
        sta head
        jmp main

irq     pha
        lda $01
        pha
        lda #$35
        sta $01
        lda phase
        bne irqtop
        lda show            ; split: crawl window
        sta $d018
        lda #0
        sta pend
        sta $d012           ; next IRQ at line 0
        inc phase
        bne ack
irqtop  lda #$08            ; top of frame: stars from buffer A
        sta $d018
        lda #171
        sta $d012
        dec phase
ack     lda #1
        sta $d019
        pla
        sta $01
        pla
nmi     rti

clear   sta ptr+1
        lda #0
        sta ptr
        tay
-       sta (ptr),y
        iny
        bne -
        inc ptr+1
        dex
        bne -
        rts

; rasterise one row of text into buf[head]
newrow  ldx head
        lda rlo,x
        sta dst
        lda rhi,x
        sta dst+1
        ldy #127
        lda #0
-       sta (dst),y
        dey
        bpl -
        lda frow
        cmp #8
        bcs advance         ; rows 8..11 are line spacing
        ldx #0              ; x = character column
chr     txa
        tay
        lda (tptr),y
        sta ptr
        lda #0
        sta ptr+1
        asl ptr
        rol ptr+1
        asl ptr
        rol ptr+1
        asl ptr
        rol ptr+1           ; code*8
        lda ptr
        clc
        adc frow            ; no carry: low 3 bits are 0
        sta ptr
        lda ptr+1
        adc #>font
        sta ptr+1
        ldy #0
        lda (ptr),y
        sta bits
        txa
        asl
        asl
        asl
        tay                 ; pixel column
-       asl bits
        lda #0
        rol
        sta (dst),y
        iny
        tya
        and #7
        bne -
        inx
        cpx #16
        bne chr
advance inc frow
        lda frow
        cmp #12
        bne done
        lda #0
        sta frow
        lda tptr
        clc
        adc #16
        sta tptr
        bcc +
        inc tptr+1
+       lda tptr
        cmp #<textend
        lda tptr+1
        sbc #>textend
        bcc done
        lda #<text
        sta tptr
        lda #>text
        sta tptr+1
done    rts

TOP = 16
render
 lda head
 sec
 sbc #63
 and #63
 tax
 lda rlo,x
 sta ptr
 lda rhi,x
 sta ptr+1
 ldy #1
 lda (ptr),y
 asl
 ldy #3
 ora (ptr),y
 asl
 ldy #5
 ora (ptr),y
 asl
 ldy #8
 ora (ptr),y
 tax
 lda double,x
s0 sta $f468
 ldy #10
 lda (ptr),y
 asl
 ldy #12
 ora (ptr),y
 asl
 ldy #14
 ora (ptr),y
 asl
 ldy #17
 ora (ptr),y
 tax
 lda double,x
s1 sta $f470
 ldy #19
 lda (ptr),y
 asl
 ldy #21
 ora (ptr),y
 asl
 ldy #24
 ora (ptr),y
 asl
 ldy #26
 ora (ptr),y
 tax
 lda double,x
s2 sta $f478
 ldy #28
 lda (ptr),y
 asl
 ldy #30
 ora (ptr),y
 asl
 ldy #33
 ora (ptr),y
 asl
 ldy #35
 ora (ptr),y
 tax
 lda double,x
s3 sta $f480
 ldy #37
 lda (ptr),y
 asl
 ldy #40
 ora (ptr),y
 asl
 ldy #42
 ora (ptr),y
 asl
 ldy #44
 ora (ptr),y
 tax
 lda double,x
s4 sta $f488
 ldy #46
 lda (ptr),y
 asl
 ldy #49
 ora (ptr),y
 asl
 ldy #51
 ora (ptr),y
 asl
 ldy #53
 ora (ptr),y
 tax
 lda double,x
s5 sta $f490
 ldy #56
 lda (ptr),y
 asl
 ldy #58
 ora (ptr),y
 asl
 ldy #60
 ora (ptr),y
 asl
 ldy #62
 ora (ptr),y
 tax
 lda double,x
s6 sta $f498
 ldy #65
 lda (ptr),y
 asl
 ldy #67
 ora (ptr),y
 asl
 ldy #69
 ora (ptr),y
 asl
 ldy #72
 ora (ptr),y
 tax
 lda double,x
s7 sta $f4a0
 ldy #74
 lda (ptr),y
 asl
 ldy #76
 ora (ptr),y
 asl
 ldy #78
 ora (ptr),y
 asl
 ldy #81
 ora (ptr),y
 tax
 lda double,x
s8 sta $f4a8
 ldy #83
 lda (ptr),y
 asl
 ldy #85
 ora (ptr),y
 asl
 ldy #88
 ora (ptr),y
 asl
 ldy #90
 ora (ptr),y
 tax
 lda double,x
s9 sta $f4b0
 ldy #92
 lda (ptr),y
 asl
 ldy #94
 ora (ptr),y
 asl
 ldy #97
 ora (ptr),y
 asl
 ldy #99
 ora (ptr),y
 tax
 lda double,x
s10 sta $f4b8
 ldy #101
 lda (ptr),y
 asl
 ldy #104
 ora (ptr),y
 asl
 ldy #106
 ora (ptr),y
 asl
 ldy #108
 ora (ptr),y
 tax
 lda double,x
s11 sta $f4c0
 ldy #110
 lda (ptr),y
 asl
 ldy #113
 ora (ptr),y
 asl
 ldy #115
 ora (ptr),y
 asl
 ldy #117
 ora (ptr),y
 tax
 lda double,x
s12 sta $f4c8
 ldy #120
 lda (ptr),y
 asl
 ldy #122
 ora (ptr),y
 asl
 ldy #124
 ora (ptr),y
 asl
 ldy #126
 ora (ptr),y
 tax
 lda double,x
s13 sta $f4d0
 lda head
 sec
 sbc #60
 and #63
 tax
 lda rlo,x
 sta ptr
 lda rhi,x
 sta ptr+1
 ldy #0
 lda (ptr),y
 tax
 lda double,x
s14 sta $f461
 ldy #2
 lda (ptr),y
 asl
 ldy #4
 ora (ptr),y
 asl
 ldy #7
 ora (ptr),y
 asl
 ldy #9
 ora (ptr),y
 tax
 lda double,x
s15 sta $f469
 ldy #11
 lda (ptr),y
 asl
 ldy #13
 ora (ptr),y
 asl
 ldy #15
 ora (ptr),y
 asl
 ldy #18
 ora (ptr),y
 tax
 lda double,x
s16 sta $f471
 ldy #20
 lda (ptr),y
 asl
 ldy #22
 ora (ptr),y
 asl
 ldy #24
 ora (ptr),y
 asl
 ldy #27
 ora (ptr),y
 tax
 lda double,x
s17 sta $f479
 ldy #29
 lda (ptr),y
 asl
 ldy #31
 ora (ptr),y
 asl
 ldy #33
 ora (ptr),y
 asl
 ldy #36
 ora (ptr),y
 tax
 lda double,x
s18 sta $f481
 ldy #38
 lda (ptr),y
 asl
 ldy #40
 ora (ptr),y
 asl
 ldy #42
 ora (ptr),y
 asl
 ldy #45
 ora (ptr),y
 tax
 lda double,x
s19 sta $f489
 ldy #47
 lda (ptr),y
 asl
 ldy #49
 ora (ptr),y
 asl
 ldy #51
 ora (ptr),y
 asl
 ldy #53
 ora (ptr),y
 tax
 lda double,x
s20 sta $f491
 ldy #56
 lda (ptr),y
 asl
 ldy #58
 ora (ptr),y
 asl
 ldy #60
 ora (ptr),y
 asl
 ldy #62
 ora (ptr),y
 tax
 lda double,x
s21 sta $f499
 ldy #65
 lda (ptr),y
 asl
 ldy #67
 ora (ptr),y
 asl
 ldy #69
 ora (ptr),y
 asl
 ldy #71
 ora (ptr),y
 tax
 lda double,x
s22 sta $f4a1
 ldy #74
 lda (ptr),y
 asl
 ldy #76
 ora (ptr),y
 asl
 ldy #78
 ora (ptr),y
 asl
 ldy #80
 ora (ptr),y
 tax
 lda double,x
s23 sta $f4a9
 ldy #82
 lda (ptr),y
 asl
 ldy #85
 ora (ptr),y
 asl
 ldy #87
 ora (ptr),y
 asl
 ldy #89
 ora (ptr),y
 tax
 lda double,x
s24 sta $f4b1
 ldy #91
 lda (ptr),y
 asl
 ldy #94
 ora (ptr),y
 asl
 ldy #96
 ora (ptr),y
 asl
 ldy #98
 ora (ptr),y
 tax
 lda double,x
s25 sta $f4b9
 ldy #100
 lda (ptr),y
 asl
 ldy #103
 ora (ptr),y
 asl
 ldy #105
 ora (ptr),y
 asl
 ldy #107
 ora (ptr),y
 tax
 lda double,x
s26 sta $f4c1
 ldy #109
 lda (ptr),y
 asl
 ldy #112
 ora (ptr),y
 asl
 ldy #114
 ora (ptr),y
 asl
 ldy #116
 ora (ptr),y
 tax
 lda double,x
s27 sta $f4c9
 ldy #118
 lda (ptr),y
 asl
 ldy #120
 ora (ptr),y
 asl
 ldy #123
 ora (ptr),y
 asl
 ldy #125
 ora (ptr),y
 tax
 lda double,x
s28 sta $f4d1
 ldy #127
 lda (ptr),y
 asl
 asl
 asl
 tax
 lda double,x
s29 sta $f4d9
 lda head
 sec
 sbc #58
 and #63
 tax
 lda rlo,x
 sta ptr
 lda rhi,x
 sta ptr+1
 ldy #1
 lda (ptr),y
 tax
 lda double,x
s30 sta $f462
 ldy #3
 lda (ptr),y
 asl
 ldy #6
 ora (ptr),y
 asl
 ldy #8
 ora (ptr),y
 asl
 ldy #10
 ora (ptr),y
 tax
 lda double,x
s31 sta $f46a
 ldy #12
 lda (ptr),y
 asl
 ldy #14
 ora (ptr),y
 asl
 ldy #17
 ora (ptr),y
 asl
 ldy #19
 ora (ptr),y
 tax
 lda double,x
s32 sta $f472
 ldy #21
 lda (ptr),y
 asl
 ldy #23
 ora (ptr),y
 asl
 ldy #25
 ora (ptr),y
 asl
 ldy #27
 ora (ptr),y
 tax
 lda double,x
s33 sta $f47a
 ldy #30
 lda (ptr),y
 asl
 ldy #32
 ora (ptr),y
 asl
 ldy #34
 ora (ptr),y
 asl
 ldy #36
 ora (ptr),y
 tax
 lda double,x
s34 sta $f482
 ldy #38
 lda (ptr),y
 asl
 ldy #41
 ora (ptr),y
 asl
 ldy #43
 ora (ptr),y
 asl
 ldy #45
 ora (ptr),y
 tax
 lda double,x
s35 sta $f48a
 ldy #47
 lda (ptr),y
 asl
 ldy #49
 ora (ptr),y
 asl
 ldy #51
 ora (ptr),y
 asl
 ldy #54
 ora (ptr),y
 tax
 lda double,x
s36 sta $f492
 ldy #56
 lda (ptr),y
 asl
 ldy #58
 ora (ptr),y
 asl
 ldy #60
 ora (ptr),y
 asl
 ldy #62
 ora (ptr),y
 tax
 lda double,x
s37 sta $f49a
 ldy #65
 lda (ptr),y
 asl
 ldy #67
 ora (ptr),y
 asl
 ldy #69
 ora (ptr),y
 asl
 ldy #71
 ora (ptr),y
 tax
 lda double,x
s38 sta $f4a2
 ldy #73
 lda (ptr),y
 asl
 ldy #76
 ora (ptr),y
 asl
 ldy #78
 ora (ptr),y
 asl
 ldy #80
 ora (ptr),y
 tax
 lda double,x
s39 sta $f4aa
 ldy #82
 lda (ptr),y
 asl
 ldy #84
 ora (ptr),y
 asl
 ldy #86
 ora (ptr),y
 asl
 ldy #89
 ora (ptr),y
 tax
 lda double,x
s40 sta $f4b2
 ldy #91
 lda (ptr),y
 asl
 ldy #93
 ora (ptr),y
 asl
 ldy #95
 ora (ptr),y
 asl
 ldy #97
 ora (ptr),y
 tax
 lda double,x
s41 sta $f4ba
 ldy #100
 lda (ptr),y
 asl
 ldy #102
 ora (ptr),y
 asl
 ldy #104
 ora (ptr),y
 asl
 ldy #106
 ora (ptr),y
 tax
 lda double,x
s42 sta $f4c2
 ldy #108
 lda (ptr),y
 asl
 ldy #110
 ora (ptr),y
 asl
 ldy #113
 ora (ptr),y
 asl
 ldy #115
 ora (ptr),y
 tax
 lda double,x
s43 sta $f4ca
 ldy #117
 lda (ptr),y
 asl
 ldy #119
 ora (ptr),y
 asl
 ldy #121
 ora (ptr),y
 asl
 ldy #124
 ora (ptr),y
 tax
 lda double,x
s44 sta $f4d2
 ldy #126
 lda (ptr),y
 asl
 asl
 asl
 tax
 lda double,x
s45 sta $f4da
 lda head
 sec
 sbc #56
 and #63
 tax
 lda rlo,x
 sta ptr
 lda rhi,x
 sta ptr+1
 ldy #0
 lda (ptr),y
 asl
 ldy #3
 ora (ptr),y
 tax
 lda double,x
s46 sta $f463
 ldy #5
 lda (ptr),y
 asl
 ldy #7
 ora (ptr),y
 asl
 ldy #9
 ora (ptr),y
 asl
 ldy #11
 ora (ptr),y
 tax
 lda double,x
s47 sta $f46b
 ldy #13
 lda (ptr),y
 asl
 ldy #15
 ora (ptr),y
 asl
 ldy #18
 ora (ptr),y
 asl
 ldy #20
 ora (ptr),y
 tax
 lda double,x
s48 sta $f473
 ldy #22
 lda (ptr),y
 asl
 ldy #24
 ora (ptr),y
 asl
 ldy #26
 ora (ptr),y
 asl
 ldy #28
 ora (ptr),y
 tax
 lda double,x
s49 sta $f47b
 ldy #30
 lda (ptr),y
 asl
 ldy #33
 ora (ptr),y
 asl
 ldy #35
 ora (ptr),y
 asl
 ldy #37
 ora (ptr),y
 tax
 lda double,x
s50 sta $f483
 ldy #39
 lda (ptr),y
 asl
 ldy #41
 ora (ptr),y
 asl
 ldy #43
 ora (ptr),y
 asl
 ldy #45
 ora (ptr),y
 tax
 lda double,x
s51 sta $f48b
 ldy #47
 lda (ptr),y
 asl
 ldy #50
 ora (ptr),y
 asl
 ldy #52
 ora (ptr),y
 asl
 ldy #54
 ora (ptr),y
 tax
 lda double,x
s52 sta $f493
 ldy #56
 lda (ptr),y
 asl
 ldy #58
 ora (ptr),y
 asl
 ldy #60
 ora (ptr),y
 asl
 ldy #62
 ora (ptr),y
 tax
 lda double,x
s53 sta $f49b
 ldy #65
 lda (ptr),y
 asl
 ldy #67
 ora (ptr),y
 asl
 ldy #69
 ora (ptr),y
 asl
 ldy #71
 ora (ptr),y
 tax
 lda double,x
s54 sta $f4a3
 ldy #73
 lda (ptr),y
 asl
 ldy #75
 ora (ptr),y
 asl
 ldy #77
 ora (ptr),y
 asl
 ldy #80
 ora (ptr),y
 tax
 lda double,x
s55 sta $f4ab
 ldy #82
 lda (ptr),y
 asl
 ldy #84
 ora (ptr),y
 asl
 ldy #86
 ora (ptr),y
 asl
 ldy #88
 ora (ptr),y
 tax
 lda double,x
s56 sta $f4b3
 ldy #90
 lda (ptr),y
 asl
 ldy #92
 ora (ptr),y
 asl
 ldy #94
 ora (ptr),y
 asl
 ldy #97
 ora (ptr),y
 tax
 lda double,x
s57 sta $f4bb
 ldy #99
 lda (ptr),y
 asl
 ldy #101
 ora (ptr),y
 asl
 ldy #103
 ora (ptr),y
 asl
 ldy #105
 ora (ptr),y
 tax
 lda double,x
s58 sta $f4c3
 ldy #107
 lda (ptr),y
 asl
 ldy #109
 ora (ptr),y
 asl
 ldy #112
 ora (ptr),y
 asl
 ldy #114
 ora (ptr),y
 tax
 lda double,x
s59 sta $f4cb
 ldy #116
 lda (ptr),y
 asl
 ldy #118
 ora (ptr),y
 asl
 ldy #120
 ora (ptr),y
 asl
 ldy #122
 ora (ptr),y
 tax
 lda double,x
s60 sta $f4d3
 ldy #124
 lda (ptr),y
 asl
 ldy #127
 ora (ptr),y
 asl
 asl
 tax
 lda double,x
s61 sta $f4db
 lda head
 sec
 sbc #53
 and #63
 tax
 lda rlo,x
 sta ptr
 lda rhi,x
 sta ptr+1
 ldy #0
 lda (ptr),y
 asl
 ldy #2
 ora (ptr),y
 asl
 ldy #4
 ora (ptr),y
 tax
 lda double,x
s62 sta $f464
 ldy #6
 lda (ptr),y
 asl
 ldy #8
 ora (ptr),y
 asl
 ldy #10
 ora (ptr),y
 asl
 ldy #12
 ora (ptr),y
 tax
 lda double,x
s63 sta $f46c
 ldy #14
 lda (ptr),y
 asl
 ldy #16
 ora (ptr),y
 asl
 ldy #19
 ora (ptr),y
 asl
 ldy #21
 ora (ptr),y
 tax
 lda double,x
s64 sta $f474
 ldy #23
 lda (ptr),y
 asl
 ldy #25
 ora (ptr),y
 asl
 ldy #27
 ora (ptr),y
 asl
 ldy #29
 ora (ptr),y
 tax
 lda double,x
s65 sta $f47c
 ldy #31
 lda (ptr),y
 asl
 ldy #33
 ora (ptr),y
 asl
 ldy #35
 ora (ptr),y
 asl
 ldy #37
 ora (ptr),y
 tax
 lda double,x
s66 sta $f484
 ldy #39
 lda (ptr),y
 asl
 ldy #42
 ora (ptr),y
 asl
 ldy #44
 ora (ptr),y
 asl
 ldy #46
 ora (ptr),y
 tax
 lda double,x
s67 sta $f48c
 ldy #48
 lda (ptr),y
 asl
 ldy #50
 ora (ptr),y
 asl
 ldy #52
 ora (ptr),y
 asl
 ldy #54
 ora (ptr),y
 tax
 lda double,x
s68 sta $f494
 ldy #56
 lda (ptr),y
 asl
 ldy #58
 ora (ptr),y
 asl
 ldy #60
 ora (ptr),y
 asl
 ldy #62
 ora (ptr),y
 tax
 lda double,x
s69 sta $f49c
 ldy #65
 lda (ptr),y
 asl
 ldy #67
 ora (ptr),y
 asl
 ldy #69
 ora (ptr),y
 asl
 ldy #71
 ora (ptr),y
 tax
 lda double,x
s70 sta $f4a4
 ldy #73
 lda (ptr),y
 asl
 ldy #75
 ora (ptr),y
 asl
 ldy #77
 ora (ptr),y
 asl
 ldy #79
 ora (ptr),y
 tax
 lda double,x
s71 sta $f4ac
 ldy #81
 lda (ptr),y
 asl
 ldy #83
 ora (ptr),y
 asl
 ldy #85
 ora (ptr),y
 asl
 ldy #88
 ora (ptr),y
 tax
 lda double,x
s72 sta $f4b4
 ldy #90
 lda (ptr),y
 asl
 ldy #92
 ora (ptr),y
 asl
 ldy #94
 ora (ptr),y
 asl
 ldy #96
 ora (ptr),y
 tax
 lda double,x
s73 sta $f4bc
 ldy #98
 lda (ptr),y
 asl
 ldy #100
 ora (ptr),y
 asl
 ldy #102
 ora (ptr),y
 asl
 ldy #104
 ora (ptr),y
 tax
 lda double,x
s74 sta $f4c4
 ldy #106
 lda (ptr),y
 asl
 ldy #108
 ora (ptr),y
 asl
 ldy #111
 ora (ptr),y
 asl
 ldy #113
 ora (ptr),y
 tax
 lda double,x
s75 sta $f4cc
 ldy #115
 lda (ptr),y
 asl
 ldy #117
 ora (ptr),y
 asl
 ldy #119
 ora (ptr),y
 asl
 ldy #121
 ora (ptr),y
 tax
 lda double,x
s76 sta $f4d4
 ldy #123
 lda (ptr),y
 asl
 ldy #125
 ora (ptr),y
 asl
 ldy #127
 ora (ptr),y
 asl
 tax
 lda double,x
s77 sta $f4dc
 lda head
 sec
 sbc #51
 and #63
 tax
 lda rlo,x
 sta ptr
 lda rhi,x
 sta ptr+1
 ldy #1
 lda (ptr),y
 asl
 ldy #3
 ora (ptr),y
 asl
 ldy #5
 ora (ptr),y
 tax
 lda double,x
s78 sta $f465
 ldy #7
 lda (ptr),y
 asl
 ldy #9
 ora (ptr),y
 asl
 ldy #11
 ora (ptr),y
 asl
 ldy #13
 ora (ptr),y
 tax
 lda double,x
s79 sta $f46d
 ldy #15
 lda (ptr),y
 asl
 ldy #17
 ora (ptr),y
 asl
 ldy #20
 ora (ptr),y
 asl
 ldy #22
 ora (ptr),y
 tax
 lda double,x
s80 sta $f475
 ldy #24
 lda (ptr),y
 asl
 ldy #26
 ora (ptr),y
 asl
 ldy #28
 ora (ptr),y
 asl
 ldy #30
 ora (ptr),y
 tax
 lda double,x
s81 sta $f47d
 ldy #32
 lda (ptr),y
 asl
 ldy #34
 ora (ptr),y
 asl
 ldy #36
 ora (ptr),y
 asl
 ldy #38
 ora (ptr),y
 tax
 lda double,x
s82 sta $f485
 ldy #40
 lda (ptr),y
 asl
 ldy #42
 ora (ptr),y
 asl
 ldy #44
 ora (ptr),y
 asl
 ldy #46
 ora (ptr),y
 tax
 lda double,x
s83 sta $f48d
 ldy #48
 lda (ptr),y
 asl
 ldy #50
 ora (ptr),y
 asl
 ldy #52
 ora (ptr),y
 asl
 ldy #54
 ora (ptr),y
 tax
 lda double,x
s84 sta $f495
 ldy #56
 lda (ptr),y
 asl
 ldy #58
 ora (ptr),y
 asl
 ldy #60
 ora (ptr),y
 asl
 ldy #62
 ora (ptr),y
 tax
 lda double,x
s85 sta $f49d
 ldy #65
 lda (ptr),y
 asl
 ldy #67
 ora (ptr),y
 asl
 ldy #69
 ora (ptr),y
 asl
 ldy #71
 ora (ptr),y
 tax
 lda double,x
s86 sta $f4a5
 ldy #73
 lda (ptr),y
 asl
 ldy #75
 ora (ptr),y
 asl
 ldy #77
 ora (ptr),y
 asl
 ldy #79
 ora (ptr),y
 tax
 lda double,x
s87 sta $f4ad
 ldy #81
 lda (ptr),y
 asl
 ldy #83
 ora (ptr),y
 asl
 ldy #85
 ora (ptr),y
 asl
 ldy #87
 ora (ptr),y
 tax
 lda double,x
s88 sta $f4b5
 ldy #89
 lda (ptr),y
 asl
 ldy #91
 ora (ptr),y
 asl
 ldy #93
 ora (ptr),y
 asl
 ldy #95
 ora (ptr),y
 tax
 lda double,x
s89 sta $f4bd
 ldy #97
 lda (ptr),y
 asl
 ldy #99
 ora (ptr),y
 asl
 ldy #101
 ora (ptr),y
 asl
 ldy #103
 ora (ptr),y
 tax
 lda double,x
s90 sta $f4c5
 ldy #105
 lda (ptr),y
 asl
 ldy #108
 ora (ptr),y
 asl
 ldy #110
 ora (ptr),y
 asl
 ldy #112
 ora (ptr),y
 tax
 lda double,x
s91 sta $f4cd
 ldy #114
 lda (ptr),y
 asl
 ldy #116
 ora (ptr),y
 asl
 ldy #118
 ora (ptr),y
 asl
 ldy #120
 ora (ptr),y
 tax
 lda double,x
s92 sta $f4d5
 ldy #122
 lda (ptr),y
 asl
 ldy #124
 ora (ptr),y
 asl
 ldy #126
 ora (ptr),y
 asl
 tax
 lda double,x
s93 sta $f4dd
 lda head
 sec
 sbc #49
 and #63
 tax
 lda rlo,x
 sta ptr
 lda rhi,x
 sta ptr+1
 ldy #0
 lda (ptr),y
 asl
 ldy #2
 ora (ptr),y
 asl
 ldy #4
 ora (ptr),y
 asl
 ldy #6
 ora (ptr),y
 tax
 lda double,x
s94 sta $f466
 ldy #8
 lda (ptr),y
 asl
 ldy #10
 ora (ptr),y
 asl
 ldy #12
 ora (ptr),y
 asl
 ldy #14
 ora (ptr),y
 tax
 lda double,x
s95 sta $f46e
 ldy #16
 lda (ptr),y
 asl
 ldy #18
 ora (ptr),y
 asl
 ldy #20
 ora (ptr),y
 asl
 ldy #22
 ora (ptr),y
 tax
 lda double,x
s96 sta $f476
 ldy #24
 lda (ptr),y
 asl
 ldy #26
 ora (ptr),y
 asl
 ldy #28
 ora (ptr),y
 asl
 ldy #30
 ora (ptr),y
 tax
 lda double,x
s97 sta $f47e
 ldy #32
 lda (ptr),y
 asl
 ldy #34
 ora (ptr),y
 asl
 ldy #36
 ora (ptr),y
 asl
 ldy #38
 ora (ptr),y
 tax
 lda double,x
s98 sta $f486
 ldy #40
 lda (ptr),y
 asl
 ldy #42
 ora (ptr),y
 asl
 ldy #44
 ora (ptr),y
 asl
 ldy #46
 ora (ptr),y
 tax
 lda double,x
s99 sta $f48e
 ldy #48
 lda (ptr),y
 asl
 ldy #50
 ora (ptr),y
 asl
 ldy #52
 ora (ptr),y
 asl
 ldy #54
 ora (ptr),y
 tax
 lda double,x
s100 sta $f496
 ldy #56
 lda (ptr),y
 asl
 ldy #58
 ora (ptr),y
 asl
 ldy #60
 ora (ptr),y
 asl
 ldy #62
 ora (ptr),y
 tax
 lda double,x
s101 sta $f49e
 ldy #65
 lda (ptr),y
 asl
 ldy #67
 ora (ptr),y
 asl
 ldy #69
 ora (ptr),y
 asl
 ldy #71
 ora (ptr),y
 tax
 lda double,x
s102 sta $f4a6
 ldy #73
 lda (ptr),y
 asl
 ldy #75
 ora (ptr),y
 asl
 ldy #77
 ora (ptr),y
 asl
 ldy #79
 ora (ptr),y
 tax
 lda double,x
s103 sta $f4ae
 ldy #81
 lda (ptr),y
 asl
 ldy #83
 ora (ptr),y
 asl
 ldy #85
 ora (ptr),y
 asl
 ldy #87
 ora (ptr),y
 tax
 lda double,x
s104 sta $f4b6
 ldy #89
 lda (ptr),y
 asl
 ldy #91
 ora (ptr),y
 asl
 ldy #93
 ora (ptr),y
 asl
 ldy #95
 ora (ptr),y
 tax
 lda double,x
s105 sta $f4be
 ldy #97
 lda (ptr),y
 asl
 ldy #99
 ora (ptr),y
 asl
 ldy #101
 ora (ptr),y
 asl
 ldy #103
 ora (ptr),y
 tax
 lda double,x
s106 sta $f4c6
 ldy #105
 lda (ptr),y
 asl
 ldy #107
 ora (ptr),y
 asl
 ldy #109
 ora (ptr),y
 asl
 ldy #111
 ora (ptr),y
 tax
 lda double,x
s107 sta $f4ce
 ldy #113
 lda (ptr),y
 asl
 ldy #115
 ora (ptr),y
 asl
 ldy #117
 ora (ptr),y
 asl
 ldy #119
 ora (ptr),y
 tax
 lda double,x
s108 sta $f4d6
 ldy #121
 lda (ptr),y
 asl
 ldy #123
 ora (ptr),y
 asl
 ldy #125
 ora (ptr),y
 asl
 ldy #127
 ora (ptr),y
 tax
 lda double,x
s109 sta $f4de
 lda head
 sec
 sbc #47
 and #63
 tax
 lda rlo,x
 sta ptr
 lda rhi,x
 sta ptr+1
 ldy #0
 lda (ptr),y
 tax
 lda double,x
s110 sta $f45f
 ldy #2
 lda (ptr),y
 asl
 ldy #4
 ora (ptr),y
 asl
 ldy #6
 ora (ptr),y
 asl
 ldy #8
 ora (ptr),y
 tax
 lda double,x
s111 sta $f467
 ldy #9
 lda (ptr),y
 asl
 ldy #11
 ora (ptr),y
 asl
 ldy #13
 ora (ptr),y
 asl
 ldy #15
 ora (ptr),y
 tax
 lda double,x
s112 sta $f46f
 ldy #17
 lda (ptr),y
 asl
 ldy #19
 ora (ptr),y
 asl
 ldy #21
 ora (ptr),y
 asl
 ldy #23
 ora (ptr),y
 tax
 lda double,x
s113 sta $f477
 ldy #25
 lda (ptr),y
 asl
 ldy #27
 ora (ptr),y
 asl
 ldy #29
 ora (ptr),y
 asl
 ldy #31
 ora (ptr),y
 tax
 lda double,x
s114 sta $f47f
 ldy #33
 lda (ptr),y
 asl
 ldy #35
 ora (ptr),y
 asl
 ldy #37
 ora (ptr),y
 asl
 ldy #39
 ora (ptr),y
 tax
 lda double,x
s115 sta $f487
 ldy #41
 lda (ptr),y
 asl
 ldy #43
 ora (ptr),y
 asl
 ldy #45
 ora (ptr),y
 asl
 ldy #47
 ora (ptr),y
 tax
 lda double,x
s116 sta $f48f
 ldy #49
 lda (ptr),y
 asl
 ldy #51
 ora (ptr),y
 asl
 ldy #53
 ora (ptr),y
 asl
 ldy #55
 ora (ptr),y
 tax
 lda double,x
s117 sta $f497
 ldy #57
 lda (ptr),y
 asl
 ldy #59
 ora (ptr),y
 asl
 ldy #61
 ora (ptr),y
 asl
 ldy #63
 ora (ptr),y
 tax
 lda double,x
s118 sta $f49f
 ldy #64
 lda (ptr),y
 asl
 ldy #66
 ora (ptr),y
 asl
 ldy #68
 ora (ptr),y
 asl
 ldy #70
 ora (ptr),y
 tax
 lda double,x
s119 sta $f4a7
 ldy #72
 lda (ptr),y
 asl
 ldy #74
 ora (ptr),y
 asl
 ldy #76
 ora (ptr),y
 asl
 ldy #78
 ora (ptr),y
 tax
 lda double,x
s120 sta $f4af
 ldy #80
 lda (ptr),y
 asl
 ldy #82
 ora (ptr),y
 asl
 ldy #84
 ora (ptr),y
 asl
 ldy #86
 ora (ptr),y
 tax
 lda double,x
s121 sta $f4b7
 ldy #88
 lda (ptr),y
 asl
 ldy #90
 ora (ptr),y
 asl
 ldy #92
 ora (ptr),y
 asl
 ldy #94
 ora (ptr),y
 tax
 lda double,x
s122 sta $f4bf
 ldy #96
 lda (ptr),y
 asl
 ldy #98
 ora (ptr),y
 asl
 ldy #100
 ora (ptr),y
 asl
 ldy #102
 ora (ptr),y
 tax
 lda double,x
s123 sta $f4c7
 ldy #104
 lda (ptr),y
 asl
 ldy #106
 ora (ptr),y
 asl
 ldy #108
 ora (ptr),y
 asl
 ldy #110
 ora (ptr),y
 tax
 lda double,x
s124 sta $f4cf
 ldy #112
 lda (ptr),y
 asl
 ldy #114
 ora (ptr),y
 asl
 ldy #116
 ora (ptr),y
 asl
 ldy #118
 ora (ptr),y
 tax
 lda double,x
s125 sta $f4d7
 ldy #119
 lda (ptr),y
 asl
 ldy #121
 ora (ptr),y
 asl
 ldy #123
 ora (ptr),y
 asl
 ldy #125
 ora (ptr),y
 tax
 lda double,x
s126 sta $f4df
 ldy #127
 lda (ptr),y
 asl
 asl
 asl
 tax
 lda double,x
s127 sta $f4e7
 lda head
 sec
 sbc #45
 and #63
 tax
 lda rlo,x
 sta ptr
 lda rhi,x
 sta ptr+1
 ldy #1
 lda (ptr),y
 tax
 lda double,x
s128 sta $f598
 ldy #3
 lda (ptr),y
 asl
 ldy #5
 ora (ptr),y
 asl
 ldy #7
 ora (ptr),y
 asl
 ldy #9
 ora (ptr),y
 tax
 lda double,x
s129 sta $f5a0
 ldy #11
 lda (ptr),y
 asl
 ldy #12
 ora (ptr),y
 asl
 ldy #14
 ora (ptr),y
 asl
 ldy #16
 ora (ptr),y
 tax
 lda double,x
s130 sta $f5a8
 ldy #18
 lda (ptr),y
 asl
 ldy #20
 ora (ptr),y
 asl
 ldy #22
 ora (ptr),y
 asl
 ldy #24
 ora (ptr),y
 tax
 lda double,x
s131 sta $f5b0
 ldy #26
 lda (ptr),y
 asl
 ldy #28
 ora (ptr),y
 asl
 ldy #30
 ora (ptr),y
 asl
 ldy #32
 ora (ptr),y
 tax
 lda double,x
s132 sta $f5b8
 ldy #34
 lda (ptr),y
 asl
 ldy #36
 ora (ptr),y
 asl
 ldy #38
 ora (ptr),y
 asl
 ldy #39
 ora (ptr),y
 tax
 lda double,x
s133 sta $f5c0
 ldy #41
 lda (ptr),y
 asl
 ldy #43
 ora (ptr),y
 asl
 ldy #45
 ora (ptr),y
 asl
 ldy #47
 ora (ptr),y
 tax
 lda double,x
s134 sta $f5c8
 ldy #49
 lda (ptr),y
 asl
 ldy #51
 ora (ptr),y
 asl
 ldy #53
 ora (ptr),y
 asl
 ldy #55
 ora (ptr),y
 tax
 lda double,x
s135 sta $f5d0
 ldy #57
 lda (ptr),y
 asl
 ldy #59
 ora (ptr),y
 asl
 ldy #61
 ora (ptr),y
 asl
 ldy #63
 ora (ptr),y
 tax
 lda double,x
s136 sta $f5d8
 ldy #64
 lda (ptr),y
 asl
 ldy #66
 ora (ptr),y
 asl
 ldy #68
 ora (ptr),y
 asl
 ldy #70
 ora (ptr),y
 tax
 lda double,x
s137 sta $f5e0
 ldy #72
 lda (ptr),y
 asl
 ldy #74
 ora (ptr),y
 asl
 ldy #76
 ora (ptr),y
 asl
 ldy #78
 ora (ptr),y
 tax
 lda double,x
s138 sta $f5e8
 ldy #80
 lda (ptr),y
 asl
 ldy #82
 ora (ptr),y
 asl
 ldy #84
 ora (ptr),y
 asl
 ldy #86
 ora (ptr),y
 tax
 lda double,x
s139 sta $f5f0
 ldy #88
 lda (ptr),y
 asl
 ldy #89
 ora (ptr),y
 asl
 ldy #91
 ora (ptr),y
 asl
 ldy #93
 ora (ptr),y
 tax
 lda double,x
s140 sta $f5f8
 ldy #95
 lda (ptr),y
 asl
 ldy #97
 ora (ptr),y
 asl
 ldy #99
 ora (ptr),y
 asl
 ldy #101
 ora (ptr),y
 tax
 lda double,x
s141 sta $f600
 ldy #103
 lda (ptr),y
 asl
 ldy #105
 ora (ptr),y
 asl
 ldy #107
 ora (ptr),y
 asl
 ldy #109
 ora (ptr),y
 tax
 lda double,x
s142 sta $f608
 ldy #111
 lda (ptr),y
 asl
 ldy #113
 ora (ptr),y
 asl
 ldy #115
 ora (ptr),y
 asl
 ldy #116
 ora (ptr),y
 tax
 lda double,x
s143 sta $f610
 ldy #118
 lda (ptr),y
 asl
 ldy #120
 ora (ptr),y
 asl
 ldy #122
 ora (ptr),y
 asl
 ldy #124
 ora (ptr),y
 tax
 lda double,x
s144 sta $f618
 ldy #126
 lda (ptr),y
 asl
 asl
 asl
 tax
 lda double,x
s145 sta $f620
 lda head
 sec
 sbc #44
 and #63
 tax
 lda rlo,x
 sta ptr
 lda rhi,x
 sta ptr+1
 ldy #0
 lda (ptr),y
 asl
 ldy #2
 ora (ptr),y
 tax
 lda double,x
s146 sta $f599
 ldy #4
 lda (ptr),y
 asl
 ldy #6
 ora (ptr),y
 asl
 ldy #8
 ora (ptr),y
 asl
 ldy #10
 ora (ptr),y
 tax
 lda double,x
s147 sta $f5a1
 ldy #12
 lda (ptr),y
 asl
 ldy #13
 ora (ptr),y
 asl
 ldy #15
 ora (ptr),y
 asl
 ldy #17
 ora (ptr),y
 tax
 lda double,x
s148 sta $f5a9
 ldy #19
 lda (ptr),y
 asl
 ldy #21
 ora (ptr),y
 asl
 ldy #23
 ora (ptr),y
 asl
 ldy #25
 ora (ptr),y
 tax
 lda double,x
s149 sta $f5b1
 ldy #27
 lda (ptr),y
 asl
 ldy #29
 ora (ptr),y
 asl
 ldy #30
 ora (ptr),y
 asl
 ldy #32
 ora (ptr),y
 tax
 lda double,x
s150 sta $f5b9
 ldy #34
 lda (ptr),y
 asl
 ldy #36
 ora (ptr),y
 asl
 ldy #38
 ora (ptr),y
 asl
 ldy #40
 ora (ptr),y
 tax
 lda double,x
s151 sta $f5c1
 ldy #42
 lda (ptr),y
 asl
 ldy #44
 ora (ptr),y
 asl
 ldy #46
 ora (ptr),y
 asl
 ldy #47
 ora (ptr),y
 tax
 lda double,x
s152 sta $f5c9
 ldy #49
 lda (ptr),y
 asl
 ldy #51
 ora (ptr),y
 asl
 ldy #53
 ora (ptr),y
 asl
 ldy #55
 ora (ptr),y
 tax
 lda double,x
s153 sta $f5d1
 ldy #57
 lda (ptr),y
 asl
 ldy #59
 ora (ptr),y
 asl
 ldy #61
 ora (ptr),y
 asl
 ldy #63
 ora (ptr),y
 tax
 lda double,x
s154 sta $f5d9
 ldy #64
 lda (ptr),y
 asl
 ldy #66
 ora (ptr),y
 asl
 ldy #68
 ora (ptr),y
 asl
 ldy #70
 ora (ptr),y
 tax
 lda double,x
s155 sta $f5e1
 ldy #72
 lda (ptr),y
 asl
 ldy #74
 ora (ptr),y
 asl
 ldy #76
 ora (ptr),y
 asl
 ldy #78
 ora (ptr),y
 tax
 lda double,x
s156 sta $f5e9
 ldy #80
 lda (ptr),y
 asl
 ldy #81
 ora (ptr),y
 asl
 ldy #83
 ora (ptr),y
 asl
 ldy #85
 ora (ptr),y
 tax
 lda double,x
s157 sta $f5f1
 ldy #87
 lda (ptr),y
 asl
 ldy #89
 ora (ptr),y
 asl
 ldy #91
 ora (ptr),y
 asl
 ldy #93
 ora (ptr),y
 tax
 lda double,x
s158 sta $f5f9
 ldy #95
 lda (ptr),y
 asl
 ldy #97
 ora (ptr),y
 asl
 ldy #98
 ora (ptr),y
 asl
 ldy #100
 ora (ptr),y
 tax
 lda double,x
s159 sta $f601
 ldy #102
 lda (ptr),y
 asl
 ldy #104
 ora (ptr),y
 asl
 ldy #106
 ora (ptr),y
 asl
 ldy #108
 ora (ptr),y
 tax
 lda double,x
s160 sta $f609
 ldy #110
 lda (ptr),y
 asl
 ldy #112
 ora (ptr),y
 asl
 ldy #114
 ora (ptr),y
 asl
 ldy #115
 ora (ptr),y
 tax
 lda double,x
s161 sta $f611
 ldy #117
 lda (ptr),y
 asl
 ldy #119
 ora (ptr),y
 asl
 ldy #121
 ora (ptr),y
 asl
 ldy #123
 ora (ptr),y
 tax
 lda double,x
s162 sta $f619
 ldy #125
 lda (ptr),y
 asl
 ldy #127
 ora (ptr),y
 asl
 asl
 tax
 lda double,x
s163 sta $f621
 lda head
 sec
 sbc #42
 and #63
 tax
 lda rlo,x
 sta ptr
 lda rhi,x
 sta ptr+1
 ldy #0
 lda (ptr),y
 asl
 ldy #1
 ora (ptr),y
 asl
 ldy #3
 ora (ptr),y
 tax
 lda double,x
s164 sta $f59a
 ldy #5
 lda (ptr),y
 asl
 ldy #7
 ora (ptr),y
 asl
 ldy #9
 ora (ptr),y
 asl
 ldy #11
 ora (ptr),y
 tax
 lda double,x
s165 sta $f5a2
 ldy #13
 lda (ptr),y
 asl
 ldy #14
 ora (ptr),y
 asl
 ldy #16
 ora (ptr),y
 asl
 ldy #18
 ora (ptr),y
 tax
 lda double,x
s166 sta $f5aa
 ldy #20
 lda (ptr),y
 asl
 ldy #22
 ora (ptr),y
 asl
 ldy #24
 ora (ptr),y
 asl
 ldy #26
 ora (ptr),y
 tax
 lda double,x
s167 sta $f5b2
 ldy #27
 lda (ptr),y
 asl
 ldy #29
 ora (ptr),y
 asl
 ldy #31
 ora (ptr),y
 asl
 ldy #33
 ora (ptr),y
 tax
 lda double,x
s168 sta $f5ba
 ldy #35
 lda (ptr),y
 asl
 ldy #37
 ora (ptr),y
 asl
 ldy #38
 ora (ptr),y
 asl
 ldy #40
 ora (ptr),y
 tax
 lda double,x
s169 sta $f5c2
 ldy #42
 lda (ptr),y
 asl
 ldy #44
 ora (ptr),y
 asl
 ldy #46
 ora (ptr),y
 asl
 ldy #48
 ora (ptr),y
 tax
 lda double,x
s170 sta $f5ca
 ldy #50
 lda (ptr),y
 asl
 ldy #51
 ora (ptr),y
 asl
 ldy #53
 ora (ptr),y
 asl
 ldy #55
 ora (ptr),y
 tax
 lda double,x
s171 sta $f5d2
 ldy #57
 lda (ptr),y
 asl
 ldy #59
 ora (ptr),y
 asl
 ldy #61
 ora (ptr),y
 asl
 ldy #63
 ora (ptr),y
 tax
 lda double,x
s172 sta $f5da
 ldy #64
 lda (ptr),y
 asl
 ldy #66
 ora (ptr),y
 asl
 ldy #68
 ora (ptr),y
 asl
 ldy #70
 ora (ptr),y
 tax
 lda double,x
s173 sta $f5e2
 ldy #72
 lda (ptr),y
 asl
 ldy #74
 ora (ptr),y
 asl
 ldy #76
 ora (ptr),y
 asl
 ldy #77
 ora (ptr),y
 tax
 lda double,x
s174 sta $f5ea
 ldy #79
 lda (ptr),y
 asl
 ldy #81
 ora (ptr),y
 asl
 ldy #83
 ora (ptr),y
 asl
 ldy #85
 ora (ptr),y
 tax
 lda double,x
s175 sta $f5f2
 ldy #87
 lda (ptr),y
 asl
 ldy #89
 ora (ptr),y
 asl
 ldy #90
 ora (ptr),y
 asl
 ldy #92
 ora (ptr),y
 tax
 lda double,x
s176 sta $f5fa
 ldy #94
 lda (ptr),y
 asl
 ldy #96
 ora (ptr),y
 asl
 ldy #98
 ora (ptr),y
 asl
 ldy #100
 ora (ptr),y
 tax
 lda double,x
s177 sta $f602
 ldy #101
 lda (ptr),y
 asl
 ldy #103
 ora (ptr),y
 asl
 ldy #105
 ora (ptr),y
 asl
 ldy #107
 ora (ptr),y
 tax
 lda double,x
s178 sta $f60a
 ldy #109
 lda (ptr),y
 asl
 ldy #111
 ora (ptr),y
 asl
 ldy #113
 ora (ptr),y
 asl
 ldy #114
 ora (ptr),y
 tax
 lda double,x
s179 sta $f612
 ldy #116
 lda (ptr),y
 asl
 ldy #118
 ora (ptr),y
 asl
 ldy #120
 ora (ptr),y
 asl
 ldy #122
 ora (ptr),y
 tax
 lda double,x
s180 sta $f61a
 ldy #124
 lda (ptr),y
 asl
 ldy #126
 ora (ptr),y
 asl
 ldy #127
 ora (ptr),y
 asl
 tax
 lda double,x
s181 sta $f622
 lda head
 sec
 sbc #40
 and #63
 tax
 lda rlo,x
 sta ptr
 lda rhi,x
 sta ptr+1
 ldy #1
 lda (ptr),y
 asl
 ldy #3
 ora (ptr),y
 asl
 ldy #4
 ora (ptr),y
 tax
 lda double,x
s182 sta $f59b
 ldy #6
 lda (ptr),y
 asl
 ldy #8
 ora (ptr),y
 asl
 ldy #10
 ora (ptr),y
 asl
 ldy #12
 ora (ptr),y
 tax
 lda double,x
s183 sta $f5a3
 ldy #14
 lda (ptr),y
 asl
 ldy #15
 ora (ptr),y
 asl
 ldy #17
 ora (ptr),y
 asl
 ldy #19
 ora (ptr),y
 tax
 lda double,x
s184 sta $f5ab
 ldy #21
 lda (ptr),y
 asl
 ldy #23
 ora (ptr),y
 asl
 ldy #24
 ora (ptr),y
 asl
 ldy #26
 ora (ptr),y
 tax
 lda double,x
s185 sta $f5b3
 ldy #28
 lda (ptr),y
 asl
 ldy #30
 ora (ptr),y
 asl
 ldy #32
 ora (ptr),y
 asl
 ldy #34
 ora (ptr),y
 tax
 lda double,x
s186 sta $f5bb
 ldy #35
 lda (ptr),y
 asl
 ldy #37
 ora (ptr),y
 asl
 ldy #39
 ora (ptr),y
 asl
 ldy #41
 ora (ptr),y
 tax
 lda double,x
s187 sta $f5c3
 ldy #43
 lda (ptr),y
 asl
 ldy #44
 ora (ptr),y
 asl
 ldy #46
 ora (ptr),y
 asl
 ldy #48
 ora (ptr),y
 tax
 lda double,x
s188 sta $f5cb
 ldy #50
 lda (ptr),y
 asl
 ldy #52
 ora (ptr),y
 asl
 ldy #54
 ora (ptr),y
 asl
 ldy #55
 ora (ptr),y
 tax
 lda double,x
s189 sta $f5d3
 ldy #57
 lda (ptr),y
 asl
 ldy #59
 ora (ptr),y
 asl
 ldy #61
 ora (ptr),y
 asl
 ldy #63
 ora (ptr),y
 tax
 lda double,x
s190 sta $f5db
 ldy #64
 lda (ptr),y
 asl
 ldy #66
 ora (ptr),y
 asl
 ldy #68
 ora (ptr),y
 asl
 ldy #70
 ora (ptr),y
 tax
 lda double,x
s191 sta $f5e3
 ldy #72
 lda (ptr),y
 asl
 ldy #74
 ora (ptr),y
 asl
 ldy #75
 ora (ptr),y
 asl
 ldy #77
 ora (ptr),y
 tax
 lda double,x
s192 sta $f5eb
 ldy #79
 lda (ptr),y
 asl
 ldy #81
 ora (ptr),y
 asl
 ldy #83
 ora (ptr),y
 asl
 ldy #84
 ora (ptr),y
 tax
 lda double,x
s193 sta $f5f3
 ldy #86
 lda (ptr),y
 asl
 ldy #88
 ora (ptr),y
 asl
 ldy #90
 ora (ptr),y
 asl
 ldy #92
 ora (ptr),y
 tax
 lda double,x
s194 sta $f5fb
 ldy #94
 lda (ptr),y
 asl
 ldy #95
 ora (ptr),y
 asl
 ldy #97
 ora (ptr),y
 asl
 ldy #99
 ora (ptr),y
 tax
 lda double,x
s195 sta $f603
 ldy #101
 lda (ptr),y
 asl
 ldy #103
 ora (ptr),y
 asl
 ldy #104
 ora (ptr),y
 asl
 ldy #106
 ora (ptr),y
 tax
 lda double,x
s196 sta $f60b
 ldy #108
 lda (ptr),y
 asl
 ldy #110
 ora (ptr),y
 asl
 ldy #112
 ora (ptr),y
 asl
 ldy #114
 ora (ptr),y
 tax
 lda double,x
s197 sta $f613
 ldy #115
 lda (ptr),y
 asl
 ldy #117
 ora (ptr),y
 asl
 ldy #119
 ora (ptr),y
 asl
 ldy #121
 ora (ptr),y
 tax
 lda double,x
s198 sta $f61b
 ldy #123
 lda (ptr),y
 asl
 ldy #124
 ora (ptr),y
 asl
 ldy #126
 ora (ptr),y
 asl
 tax
 lda double,x
s199 sta $f623
 lda head
 sec
 sbc #38
 and #63
 tax
 lda rlo,x
 sta ptr
 lda rhi,x
 sta ptr+1
 ldy #0
 lda (ptr),y
 asl
 ldy #2
 ora (ptr),y
 asl
 ldy #4
 ora (ptr),y
 asl
 ldy #5
 ora (ptr),y
 tax
 lda double,x
s200 sta $f59c
 ldy #7
 lda (ptr),y
 asl
 ldy #9
 ora (ptr),y
 asl
 ldy #11
 ora (ptr),y
 asl
 ldy #13
 ora (ptr),y
 tax
 lda double,x
s201 sta $f5a4
 ldy #14
 lda (ptr),y
 asl
 ldy #16
 ora (ptr),y
 asl
 ldy #18
 ora (ptr),y
 asl
 ldy #20
 ora (ptr),y
 tax
 lda double,x
s202 sta $f5ac
 ldy #22
 lda (ptr),y
 asl
 ldy #23
 ora (ptr),y
 asl
 ldy #25
 ora (ptr),y
 asl
 ldy #27
 ora (ptr),y
 tax
 lda double,x
s203 sta $f5b4
 ldy #29
 lda (ptr),y
 asl
 ldy #30
 ora (ptr),y
 asl
 ldy #32
 ora (ptr),y
 asl
 ldy #34
 ora (ptr),y
 tax
 lda double,x
s204 sta $f5bc
 ldy #36
 lda (ptr),y
 asl
 ldy #38
 ora (ptr),y
 asl
 ldy #39
 ora (ptr),y
 asl
 ldy #41
 ora (ptr),y
 tax
 lda double,x
s205 sta $f5c4
 ldy #43
 lda (ptr),y
 asl
 ldy #45
 ora (ptr),y
 asl
 ldy #47
 ora (ptr),y
 asl
 ldy #48
 ora (ptr),y
 tax
 lda double,x
s206 sta $f5cc
 ldy #50
 lda (ptr),y
 asl
 ldy #52
 ora (ptr),y
 asl
 ldy #54
 ora (ptr),y
 asl
 ldy #55
 ora (ptr),y
 tax
 lda double,x
s207 sta $f5d4
 ldy #57
 lda (ptr),y
 asl
 ldy #59
 ora (ptr),y
 asl
 ldy #61
 ora (ptr),y
 asl
 ldy #63
 ora (ptr),y
 tax
 lda double,x
s208 sta $f5dc
 ldy #64
 lda (ptr),y
 asl
 ldy #66
 ora (ptr),y
 asl
 ldy #68
 ora (ptr),y
 asl
 ldy #70
 ora (ptr),y
 tax
 lda double,x
s209 sta $f5e4
 ldy #72
 lda (ptr),y
 asl
 ldy #73
 ora (ptr),y
 asl
 ldy #75
 ora (ptr),y
 asl
 ldy #77
 ora (ptr),y
 tax
 lda double,x
s210 sta $f5ec
 ldy #79
 lda (ptr),y
 asl
 ldy #80
 ora (ptr),y
 asl
 ldy #82
 ora (ptr),y
 asl
 ldy #84
 ora (ptr),y
 tax
 lda double,x
s211 sta $f5f4
 ldy #86
 lda (ptr),y
 asl
 ldy #88
 ora (ptr),y
 asl
 ldy #89
 ora (ptr),y
 asl
 ldy #91
 ora (ptr),y
 tax
 lda double,x
s212 sta $f5fc
 ldy #93
 lda (ptr),y
 asl
 ldy #95
 ora (ptr),y
 asl
 ldy #97
 ora (ptr),y
 asl
 ldy #98
 ora (ptr),y
 tax
 lda double,x
s213 sta $f604
 ldy #100
 lda (ptr),y
 asl
 ldy #102
 ora (ptr),y
 asl
 ldy #104
 ora (ptr),y
 asl
 ldy #105
 ora (ptr),y
 tax
 lda double,x
s214 sta $f60c
 ldy #107
 lda (ptr),y
 asl
 ldy #109
 ora (ptr),y
 asl
 ldy #111
 ora (ptr),y
 asl
 ldy #113
 ora (ptr),y
 tax
 lda double,x
s215 sta $f614
 ldy #114
 lda (ptr),y
 asl
 ldy #116
 ora (ptr),y
 asl
 ldy #118
 ora (ptr),y
 asl
 ldy #120
 ora (ptr),y
 tax
 lda double,x
s216 sta $f61c
 ldy #122
 lda (ptr),y
 asl
 ldy #123
 ora (ptr),y
 asl
 ldy #125
 ora (ptr),y
 asl
 ldy #127
 ora (ptr),y
 tax
 lda double,x
s217 sta $f624
 lda head
 sec
 sbc #37
 and #63
 tax
 lda rlo,x
 sta ptr
 lda rhi,x
 sta ptr+1
 ldy #0
 lda (ptr),y
 tax
 lda double,x
s218 sta $f595
 ldy #1
 lda (ptr),y
 asl
 ldy #3
 ora (ptr),y
 asl
 ldy #5
 ora (ptr),y
 asl
 ldy #7
 ora (ptr),y
 tax
 lda double,x
s219 sta $f59d
 ldy #8
 lda (ptr),y
 asl
 ldy #10
 ora (ptr),y
 asl
 ldy #12
 ora (ptr),y
 asl
 ldy #14
 ora (ptr),y
 tax
 lda double,x
s220 sta $f5a5
 ldy #15
 lda (ptr),y
 asl
 ldy #17
 ora (ptr),y
 asl
 ldy #19
 ora (ptr),y
 asl
 ldy #21
 ora (ptr),y
 tax
 lda double,x
s221 sta $f5ad
 ldy #22
 lda (ptr),y
 asl
 ldy #24
 ora (ptr),y
 asl
 ldy #26
 ora (ptr),y
 asl
 ldy #28
 ora (ptr),y
 tax
 lda double,x
s222 sta $f5b5
 ldy #29
 lda (ptr),y
 asl
 ldy #31
 ora (ptr),y
 asl
 ldy #33
 ora (ptr),y
 asl
 ldy #35
 ora (ptr),y
 tax
 lda double,x
s223 sta $f5bd
 ldy #36
 lda (ptr),y
 asl
 ldy #38
 ora (ptr),y
 asl
 ldy #40
 ora (ptr),y
 asl
 ldy #42
 ora (ptr),y
 tax
 lda double,x
s224 sta $f5c5
 ldy #43
 lda (ptr),y
 asl
 ldy #45
 ora (ptr),y
 asl
 ldy #47
 ora (ptr),y
 asl
 ldy #49
 ora (ptr),y
 tax
 lda double,x
s225 sta $f5cd
 ldy #50
 lda (ptr),y
 asl
 ldy #52
 ora (ptr),y
 asl
 ldy #54
 ora (ptr),y
 asl
 ldy #56
 ora (ptr),y
 tax
 lda double,x
s226 sta $f5d5
 ldy #57
 lda (ptr),y
 asl
 ldy #59
 ora (ptr),y
 asl
 ldy #61
 ora (ptr),y
 asl
 ldy #63
 ora (ptr),y
 tax
 lda double,x
s227 sta $f5dd
 ldy #64
 lda (ptr),y
 asl
 ldy #66
 ora (ptr),y
 asl
 ldy #68
 ora (ptr),y
 asl
 ldy #70
 ora (ptr),y
 tax
 lda double,x
s228 sta $f5e5
 ldy #71
 lda (ptr),y
 asl
 ldy #73
 ora (ptr),y
 asl
 ldy #75
 ora (ptr),y
 asl
 ldy #77
 ora (ptr),y
 tax
 lda double,x
s229 sta $f5ed
 ldy #78
 lda (ptr),y
 asl
 ldy #80
 ora (ptr),y
 asl
 ldy #82
 ora (ptr),y
 asl
 ldy #84
 ora (ptr),y
 tax
 lda double,x
s230 sta $f5f5
 ldy #85
 lda (ptr),y
 asl
 ldy #87
 ora (ptr),y
 asl
 ldy #89
 ora (ptr),y
 asl
 ldy #91
 ora (ptr),y
 tax
 lda double,x
s231 sta $f5fd
 ldy #92
 lda (ptr),y
 asl
 ldy #94
 ora (ptr),y
 asl
 ldy #96
 ora (ptr),y
 asl
 ldy #98
 ora (ptr),y
 tax
 lda double,x
s232 sta $f605
 ldy #99
 lda (ptr),y
 asl
 ldy #101
 ora (ptr),y
 asl
 ldy #103
 ora (ptr),y
 asl
 ldy #105
 ora (ptr),y
 tax
 lda double,x
s233 sta $f60d
 ldy #106
 lda (ptr),y
 asl
 ldy #108
 ora (ptr),y
 asl
 ldy #110
 ora (ptr),y
 asl
 ldy #112
 ora (ptr),y
 tax
 lda double,x
s234 sta $f615
 ldy #113
 lda (ptr),y
 asl
 ldy #115
 ora (ptr),y
 asl
 ldy #117
 ora (ptr),y
 asl
 ldy #119
 ora (ptr),y
 tax
 lda double,x
s235 sta $f61d
 ldy #120
 lda (ptr),y
 asl
 ldy #122
 ora (ptr),y
 asl
 ldy #124
 ora (ptr),y
 asl
 ldy #126
 ora (ptr),y
 tax
 lda double,x
s236 sta $f625
 ldy #127
 lda (ptr),y
 asl
 asl
 asl
 tax
 lda double,x
s237 sta $f62d
 lda head
 sec
 sbc #35
 and #63
 tax
 lda rlo,x
 sta ptr
 lda rhi,x
 sta ptr+1
 ldy #1
 lda (ptr),y
 tax
 lda double,x
s238 sta $f596
 ldy #2
 lda (ptr),y
 asl
 ldy #4
 ora (ptr),y
 asl
 ldy #6
 ora (ptr),y
 asl
 ldy #8
 ora (ptr),y
 tax
 lda double,x
s239 sta $f59e
 ldy #9
 lda (ptr),y
 asl
 ldy #11
 ora (ptr),y
 asl
 ldy #13
 ora (ptr),y
 asl
 ldy #14
 ora (ptr),y
 tax
 lda double,x
s240 sta $f5a6
 ldy #16
 lda (ptr),y
 asl
 ldy #18
 ora (ptr),y
 asl
 ldy #20
 ora (ptr),y
 asl
 ldy #21
 ora (ptr),y
 tax
 lda double,x
s241 sta $f5ae
 ldy #23
 lda (ptr),y
 asl
 ldy #25
 ora (ptr),y
 asl
 ldy #26
 ora (ptr),y
 asl
 ldy #28
 ora (ptr),y
 tax
 lda double,x
s242 sta $f5b6
 ldy #30
 lda (ptr),y
 asl
 ldy #32
 ora (ptr),y
 asl
 ldy #33
 ora (ptr),y
 asl
 ldy #35
 ora (ptr),y
 tax
 lda double,x
s243 sta $f5be
 ldy #37
 lda (ptr),y
 asl
 ldy #39
 ora (ptr),y
 asl
 ldy #40
 ora (ptr),y
 asl
 ldy #42
 ora (ptr),y
 tax
 lda double,x
s244 sta $f5c6
 ldy #44
 lda (ptr),y
 asl
 ldy #45
 ora (ptr),y
 asl
 ldy #47
 ora (ptr),y
 asl
 ldy #49
 ora (ptr),y
 tax
 lda double,x
s245 sta $f5ce
 ldy #51
 lda (ptr),y
 asl
 ldy #52
 ora (ptr),y
 asl
 ldy #54
 ora (ptr),y
 asl
 ldy #56
 ora (ptr),y
 tax
 lda double,x
s246 sta $f5d6
 ldy #57
 lda (ptr),y
 asl
 ldy #59
 ora (ptr),y
 asl
 ldy #61
 ora (ptr),y
 asl
 ldy #63
 ora (ptr),y
 tax
 lda double,x
s247 sta $f5de
 ldy #64
 lda (ptr),y
 asl
 ldy #66
 ora (ptr),y
 asl
 ldy #68
 ora (ptr),y
 asl
 ldy #70
 ora (ptr),y
 tax
 lda double,x
s248 sta $f5e6
 ldy #71
 lda (ptr),y
 asl
 ldy #73
 ora (ptr),y
 asl
 ldy #75
 ora (ptr),y
 asl
 ldy #76
 ora (ptr),y
 tax
 lda double,x
s249 sta $f5ee
 ldy #78
 lda (ptr),y
 asl
 ldy #80
 ora (ptr),y
 asl
 ldy #82
 ora (ptr),y
 asl
 ldy #83
 ora (ptr),y
 tax
 lda double,x
s250 sta $f5f6
 ldy #85
 lda (ptr),y
 asl
 ldy #87
 ora (ptr),y
 asl
 ldy #88
 ora (ptr),y
 asl
 ldy #90
 ora (ptr),y
 tax
 lda double,x
s251 sta $f5fe
 ldy #92
 lda (ptr),y
 asl
 ldy #94
 ora (ptr),y
 asl
 ldy #95
 ora (ptr),y
 asl
 ldy #97
 ora (ptr),y
 tax
 lda double,x
s252 sta $f606
 ldy #99
 lda (ptr),y
 asl
 ldy #101
 ora (ptr),y
 asl
 ldy #102
 ora (ptr),y
 asl
 ldy #104
 ora (ptr),y
 tax
 lda double,x
s253 sta $f60e
 ldy #106
 lda (ptr),y
 asl
 ldy #107
 ora (ptr),y
 asl
 ldy #109
 ora (ptr),y
 asl
 ldy #111
 ora (ptr),y
 tax
 lda double,x
s254 sta $f616
 ldy #113
 lda (ptr),y
 asl
 ldy #114
 ora (ptr),y
 asl
 ldy #116
 ora (ptr),y
 asl
 ldy #118
 ora (ptr),y
 tax
 lda double,x
s255 sta $f61e
 ldy #119
 lda (ptr),y
 asl
 ldy #121
 ora (ptr),y
 asl
 ldy #123
 ora (ptr),y
 asl
 ldy #125
 ora (ptr),y
 tax
 lda double,x
s256 sta $f626
 ldy #126
 lda (ptr),y
 asl
 asl
 asl
 tax
 lda double,x
s257 sta $f62e
 lda head
 sec
 sbc #34
 and #63
 tax
 lda rlo,x
 sta ptr
 lda rhi,x
 sta ptr+1
 ldy #0
 lda (ptr),y
 asl
 ldy #2
 ora (ptr),y
 tax
 lda double,x
s258 sta $f597
 ldy #3
 lda (ptr),y
 asl
 ldy #5
 ora (ptr),y
 asl
 ldy #7
 ora (ptr),y
 asl
 ldy #9
 ora (ptr),y
 tax
 lda double,x
s259 sta $f59f
 ldy #10
 lda (ptr),y
 asl
 ldy #12
 ora (ptr),y
 asl
 ldy #14
 ora (ptr),y
 asl
 ldy #15
 ora (ptr),y
 tax
 lda double,x
s260 sta $f5a7
 ldy #17
 lda (ptr),y
 asl
 ldy #19
 ora (ptr),y
 asl
 ldy #20
 ora (ptr),y
 asl
 ldy #22
 ora (ptr),y
 tax
 lda double,x
s261 sta $f5af
 ldy #24
 lda (ptr),y
 asl
 ldy #25
 ora (ptr),y
 asl
 ldy #27
 ora (ptr),y
 asl
 ldy #29
 ora (ptr),y
 tax
 lda double,x
s262 sta $f5b7
 ldy #31
 lda (ptr),y
 asl
 ldy #32
 ora (ptr),y
 asl
 ldy #34
 ora (ptr),y
 asl
 ldy #36
 ora (ptr),y
 tax
 lda double,x
s263 sta $f5bf
 ldy #37
 lda (ptr),y
 asl
 ldy #39
 ora (ptr),y
 asl
 ldy #41
 ora (ptr),y
 asl
 ldy #42
 ora (ptr),y
 tax
 lda double,x
s264 sta $f5c7
 ldy #44
 lda (ptr),y
 asl
 ldy #46
 ora (ptr),y
 asl
 ldy #47
 ora (ptr),y
 asl
 ldy #49
 ora (ptr),y
 tax
 lda double,x
s265 sta $f5cf
 ldy #51
 lda (ptr),y
 asl
 ldy #53
 ora (ptr),y
 asl
 ldy #54
 ora (ptr),y
 asl
 ldy #56
 ora (ptr),y
 tax
 lda double,x
s266 sta $f5d7
 ldy #58
 lda (ptr),y
 asl
 ldy #59
 ora (ptr),y
 asl
 ldy #61
 ora (ptr),y
 asl
 ldy #63
 ora (ptr),y
 tax
 lda double,x
s267 sta $f5df
 ldy #64
 lda (ptr),y
 asl
 ldy #66
 ora (ptr),y
 asl
 ldy #68
 ora (ptr),y
 asl
 ldy #69
 ora (ptr),y
 tax
 lda double,x
s268 sta $f5e7
 ldy #71
 lda (ptr),y
 asl
 ldy #73
 ora (ptr),y
 asl
 ldy #75
 ora (ptr),y
 asl
 ldy #76
 ora (ptr),y
 tax
 lda double,x
s269 sta $f5ef
 ldy #78
 lda (ptr),y
 asl
 ldy #80
 ora (ptr),y
 asl
 ldy #81
 ora (ptr),y
 asl
 ldy #83
 ora (ptr),y
 tax
 lda double,x
s270 sta $f5f7
 ldy #85
 lda (ptr),y
 asl
 ldy #86
 ora (ptr),y
 asl
 ldy #88
 ora (ptr),y
 asl
 ldy #90
 ora (ptr),y
 tax
 lda double,x
s271 sta $f5ff
 ldy #91
 lda (ptr),y
 asl
 ldy #93
 ora (ptr),y
 asl
 ldy #95
 ora (ptr),y
 asl
 ldy #97
 ora (ptr),y
 tax
 lda double,x
s272 sta $f607
 ldy #98
 lda (ptr),y
 asl
 ldy #100
 ora (ptr),y
 asl
 ldy #102
 ora (ptr),y
 asl
 ldy #103
 ora (ptr),y
 tax
 lda double,x
s273 sta $f60f
 ldy #105
 lda (ptr),y
 asl
 ldy #107
 ora (ptr),y
 asl
 ldy #108
 ora (ptr),y
 asl
 ldy #110
 ora (ptr),y
 tax
 lda double,x
s274 sta $f617
 ldy #112
 lda (ptr),y
 asl
 ldy #113
 ora (ptr),y
 asl
 ldy #115
 ora (ptr),y
 asl
 ldy #117
 ora (ptr),y
 tax
 lda double,x
s275 sta $f61f
 ldy #119
 lda (ptr),y
 asl
 ldy #120
 ora (ptr),y
 asl
 ldy #122
 ora (ptr),y
 asl
 ldy #124
 ora (ptr),y
 tax
 lda double,x
s276 sta $f627
 ldy #125
 lda (ptr),y
 asl
 ldy #127
 ora (ptr),y
 asl
 asl
 tax
 lda double,x
s277 sta $f62f
 lda head
 sec
 sbc #33
 and #63
 tax
 lda rlo,x
 sta ptr
 lda rhi,x
 sta ptr+1
 ldy #1
 lda (ptr),y
 asl
 ldy #3
 ora (ptr),y
 tax
 lda double,x
s278 sta $f6d0
 ldy #4
 lda (ptr),y
 asl
 ldy #6
 ora (ptr),y
 asl
 ldy #8
 ora (ptr),y
 asl
 ldy #9
 ora (ptr),y
 tax
 lda double,x
s279 sta $f6d8
 ldy #11
 lda (ptr),y
 asl
 ldy #13
 ora (ptr),y
 asl
 ldy #14
 ora (ptr),y
 asl
 ldy #16
 ora (ptr),y
 tax
 lda double,x
s280 sta $f6e0
 ldy #18
 lda (ptr),y
 asl
 ldy #19
 ora (ptr),y
 asl
 ldy #21
 ora (ptr),y
 asl
 ldy #23
 ora (ptr),y
 tax
 lda double,x
s281 sta $f6e8
 ldy #24
 lda (ptr),y
 asl
 ldy #26
 ora (ptr),y
 asl
 ldy #28
 ora (ptr),y
 asl
 ldy #29
 ora (ptr),y
 tax
 lda double,x
s282 sta $f6f0
 ldy #31
 lda (ptr),y
 asl
 ldy #33
 ora (ptr),y
 asl
 ldy #34
 ora (ptr),y
 asl
 ldy #36
 ora (ptr),y
 tax
 lda double,x
s283 sta $f6f8
 ldy #38
 lda (ptr),y
 asl
 ldy #39
 ora (ptr),y
 asl
 ldy #41
 ora (ptr),y
 asl
 ldy #43
 ora (ptr),y
 tax
 lda double,x
s284 sta $f700
 ldy #44
 lda (ptr),y
 asl
 ldy #46
 ora (ptr),y
 asl
 ldy #48
 ora (ptr),y
 asl
 ldy #49
 ora (ptr),y
 tax
 lda double,x
s285 sta $f708
 ldy #51
 lda (ptr),y
 asl
 ldy #53
 ora (ptr),y
 asl
 ldy #54
 ora (ptr),y
 asl
 ldy #56
 ora (ptr),y
 tax
 lda double,x
s286 sta $f710
 ldy #58
 lda (ptr),y
 asl
 ldy #59
 ora (ptr),y
 asl
 ldy #61
 ora (ptr),y
 asl
 ldy #63
 ora (ptr),y
 tax
 lda double,x
s287 sta $f718
 ldy #64
 lda (ptr),y
 asl
 ldy #66
 ora (ptr),y
 asl
 ldy #68
 ora (ptr),y
 asl
 ldy #69
 ora (ptr),y
 tax
 lda double,x
s288 sta $f720
 ldy #71
 lda (ptr),y
 asl
 ldy #73
 ora (ptr),y
 asl
 ldy #74
 ora (ptr),y
 asl
 ldy #76
 ora (ptr),y
 tax
 lda double,x
s289 sta $f728
 ldy #78
 lda (ptr),y
 asl
 ldy #79
 ora (ptr),y
 asl
 ldy #81
 ora (ptr),y
 asl
 ldy #83
 ora (ptr),y
 tax
 lda double,x
s290 sta $f730
 ldy #84
 lda (ptr),y
 asl
 ldy #86
 ora (ptr),y
 asl
 ldy #88
 ora (ptr),y
 asl
 ldy #89
 ora (ptr),y
 tax
 lda double,x
s291 sta $f738
 ldy #91
 lda (ptr),y
 asl
 ldy #93
 ora (ptr),y
 asl
 ldy #94
 ora (ptr),y
 asl
 ldy #96
 ora (ptr),y
 tax
 lda double,x
s292 sta $f740
 ldy #98
 lda (ptr),y
 asl
 ldy #99
 ora (ptr),y
 asl
 ldy #101
 ora (ptr),y
 asl
 ldy #103
 ora (ptr),y
 tax
 lda double,x
s293 sta $f748
 ldy #104
 lda (ptr),y
 asl
 ldy #106
 ora (ptr),y
 asl
 ldy #108
 ora (ptr),y
 asl
 ldy #109
 ora (ptr),y
 tax
 lda double,x
s294 sta $f750
 ldy #111
 lda (ptr),y
 asl
 ldy #113
 ora (ptr),y
 asl
 ldy #114
 ora (ptr),y
 asl
 ldy #116
 ora (ptr),y
 tax
 lda double,x
s295 sta $f758
 ldy #118
 lda (ptr),y
 asl
 ldy #119
 ora (ptr),y
 asl
 ldy #121
 ora (ptr),y
 asl
 ldy #123
 ora (ptr),y
 tax
 lda double,x
s296 sta $f760
 ldy #124
 lda (ptr),y
 asl
 ldy #126
 ora (ptr),y
 asl
 asl
 tax
 lda double,x
s297 sta $f768
 lda head
 sec
 sbc #31
 and #63
 tax
 lda rlo,x
 sta ptr
 lda rhi,x
 sta ptr+1
 ldy #1
 lda (ptr),y
 asl
 ldy #2
 ora (ptr),y
 asl
 ldy #4
 ora (ptr),y
 tax
 lda double,x
s298 sta $f6d1
 ldy #5
 lda (ptr),y
 asl
 ldy #7
 ora (ptr),y
 asl
 ldy #9
 ora (ptr),y
 asl
 ldy #10
 ora (ptr),y
 tax
 lda double,x
s299 sta $f6d9
 ldy #12
 lda (ptr),y
 asl
 ldy #14
 ora (ptr),y
 asl
 ldy #15
 ora (ptr),y
 asl
 ldy #17
 ora (ptr),y
 tax
 lda double,x
s300 sta $f6e1
 ldy #19
 lda (ptr),y
 asl
 ldy #20
 ora (ptr),y
 asl
 ldy #22
 ora (ptr),y
 asl
 ldy #23
 ora (ptr),y
 tax
 lda double,x
s301 sta $f6e9
 ldy #25
 lda (ptr),y
 asl
 ldy #27
 ora (ptr),y
 asl
 ldy #28
 ora (ptr),y
 asl
 ldy #30
 ora (ptr),y
 tax
 lda double,x
s302 sta $f6f1
 ldy #32
 lda (ptr),y
 asl
 ldy #33
 ora (ptr),y
 asl
 ldy #35
 ora (ptr),y
 asl
 ldy #37
 ora (ptr),y
 tax
 lda double,x
s303 sta $f6f9
 ldy #38
 lda (ptr),y
 asl
 ldy #40
 ora (ptr),y
 asl
 ldy #41
 ora (ptr),y
 asl
 ldy #43
 ora (ptr),y
 tax
 lda double,x
s304 sta $f701
 ldy #45
 lda (ptr),y
 asl
 ldy #46
 ora (ptr),y
 asl
 ldy #48
 ora (ptr),y
 asl
 ldy #50
 ora (ptr),y
 tax
 lda double,x
s305 sta $f709
 ldy #51
 lda (ptr),y
 asl
 ldy #53
 ora (ptr),y
 asl
 ldy #55
 ora (ptr),y
 asl
 ldy #56
 ora (ptr),y
 tax
 lda double,x
s306 sta $f711
 ldy #58
 lda (ptr),y
 asl
 ldy #59
 ora (ptr),y
 asl
 ldy #61
 ora (ptr),y
 asl
 ldy #63
 ora (ptr),y
 tax
 lda double,x
s307 sta $f719
 ldy #64
 lda (ptr),y
 asl
 ldy #66
 ora (ptr),y
 asl
 ldy #68
 ora (ptr),y
 asl
 ldy #69
 ora (ptr),y
 tax
 lda double,x
s308 sta $f721
 ldy #71
 lda (ptr),y
 asl
 ldy #72
 ora (ptr),y
 asl
 ldy #74
 ora (ptr),y
 asl
 ldy #76
 ora (ptr),y
 tax
 lda double,x
s309 sta $f729
 ldy #77
 lda (ptr),y
 asl
 ldy #79
 ora (ptr),y
 asl
 ldy #81
 ora (ptr),y
 asl
 ldy #82
 ora (ptr),y
 tax
 lda double,x
s310 sta $f731
 ldy #84
 lda (ptr),y
 asl
 ldy #86
 ora (ptr),y
 asl
 ldy #87
 ora (ptr),y
 asl
 ldy #89
 ora (ptr),y
 tax
 lda double,x
s311 sta $f739
 ldy #90
 lda (ptr),y
 asl
 ldy #92
 ora (ptr),y
 asl
 ldy #94
 ora (ptr),y
 asl
 ldy #95
 ora (ptr),y
 tax
 lda double,x
s312 sta $f741
 ldy #97
 lda (ptr),y
 asl
 ldy #99
 ora (ptr),y
 asl
 ldy #100
 ora (ptr),y
 asl
 ldy #102
 ora (ptr),y
 tax
 lda double,x
s313 sta $f749
 ldy #104
 lda (ptr),y
 asl
 ldy #105
 ora (ptr),y
 asl
 ldy #107
 ora (ptr),y
 asl
 ldy #108
 ora (ptr),y
 tax
 lda double,x
s314 sta $f751
 ldy #110
 lda (ptr),y
 asl
 ldy #112
 ora (ptr),y
 asl
 ldy #113
 ora (ptr),y
 asl
 ldy #115
 ora (ptr),y
 tax
 lda double,x
s315 sta $f759
 ldy #117
 lda (ptr),y
 asl
 ldy #118
 ora (ptr),y
 asl
 ldy #120
 ora (ptr),y
 asl
 ldy #122
 ora (ptr),y
 tax
 lda double,x
s316 sta $f761
 ldy #123
 lda (ptr),y
 asl
 ldy #125
 ora (ptr),y
 asl
 ldy #126
 ora (ptr),y
 asl
 tax
 lda double,x
s317 sta $f769
 lda head
 sec
 sbc #30
 and #63
 tax
 lda rlo,x
 sta ptr
 lda rhi,x
 sta ptr+1
 ldy #0
 lda (ptr),y
 asl
 ldy #2
 ora (ptr),y
 asl
 ldy #3
 ora (ptr),y
 asl
 ldy #5
 ora (ptr),y
 tax
 lda double,x
s318 sta $f6d2
 ldy #6
 lda (ptr),y
 asl
 ldy #8
 ora (ptr),y
 asl
 ldy #10
 ora (ptr),y
 asl
 ldy #11
 ora (ptr),y
 tax
 lda double,x
s319 sta $f6da
 ldy #13
 lda (ptr),y
 asl
 ldy #14
 ora (ptr),y
 asl
 ldy #16
 ora (ptr),y
 asl
 ldy #18
 ora (ptr),y
 tax
 lda double,x
s320 sta $f6e2
 ldy #19
 lda (ptr),y
 asl
 ldy #21
 ora (ptr),y
 asl
 ldy #22
 ora (ptr),y
 asl
 ldy #24
 ora (ptr),y
 tax
 lda double,x
s321 sta $f6ea
 ldy #26
 lda (ptr),y
 asl
 ldy #27
 ora (ptr),y
 asl
 ldy #29
 ora (ptr),y
 asl
 ldy #31
 ora (ptr),y
 tax
 lda double,x
s322 sta $f6f2
 ldy #32
 lda (ptr),y
 asl
 ldy #34
 ora (ptr),y
 asl
 ldy #35
 ora (ptr),y
 asl
 ldy #37
 ora (ptr),y
 tax
 lda double,x
s323 sta $f6fa
 ldy #39
 lda (ptr),y
 asl
 ldy #40
 ora (ptr),y
 asl
 ldy #42
 ora (ptr),y
 asl
 ldy #43
 ora (ptr),y
 tax
 lda double,x
s324 sta $f702
 ldy #45
 lda (ptr),y
 asl
 ldy #47
 ora (ptr),y
 asl
 ldy #48
 ora (ptr),y
 asl
 ldy #50
 ora (ptr),y
 tax
 lda double,x
s325 sta $f70a
 ldy #51
 lda (ptr),y
 asl
 ldy #53
 ora (ptr),y
 asl
 ldy #55
 ora (ptr),y
 asl
 ldy #56
 ora (ptr),y
 tax
 lda double,x
s326 sta $f712
 ldy #58
 lda (ptr),y
 asl
 ldy #59
 ora (ptr),y
 asl
 ldy #61
 ora (ptr),y
 asl
 ldy #63
 ora (ptr),y
 tax
 lda double,x
s327 sta $f71a
 ldy #64
 lda (ptr),y
 asl
 ldy #66
 ora (ptr),y
 asl
 ldy #68
 ora (ptr),y
 asl
 ldy #69
 ora (ptr),y
 tax
 lda double,x
s328 sta $f722
 ldy #71
 lda (ptr),y
 asl
 ldy #72
 ora (ptr),y
 asl
 ldy #74
 ora (ptr),y
 asl
 ldy #76
 ora (ptr),y
 tax
 lda double,x
s329 sta $f72a
 ldy #77
 lda (ptr),y
 asl
 ldy #79
 ora (ptr),y
 asl
 ldy #80
 ora (ptr),y
 asl
 ldy #82
 ora (ptr),y
 tax
 lda double,x
s330 sta $f732
 ldy #84
 lda (ptr),y
 asl
 ldy #85
 ora (ptr),y
 asl
 ldy #87
 ora (ptr),y
 asl
 ldy #88
 ora (ptr),y
 tax
 lda double,x
s331 sta $f73a
 ldy #90
 lda (ptr),y
 asl
 ldy #92
 ora (ptr),y
 asl
 ldy #93
 ora (ptr),y
 asl
 ldy #95
 ora (ptr),y
 tax
 lda double,x
s332 sta $f742
 ldy #96
 lda (ptr),y
 asl
 ldy #98
 ora (ptr),y
 asl
 ldy #100
 ora (ptr),y
 asl
 ldy #101
 ora (ptr),y
 tax
 lda double,x
s333 sta $f74a
 ldy #103
 lda (ptr),y
 asl
 ldy #105
 ora (ptr),y
 asl
 ldy #106
 ora (ptr),y
 asl
 ldy #108
 ora (ptr),y
 tax
 lda double,x
s334 sta $f752
 ldy #109
 lda (ptr),y
 asl
 ldy #111
 ora (ptr),y
 asl
 ldy #113
 ora (ptr),y
 asl
 ldy #114
 ora (ptr),y
 tax
 lda double,x
s335 sta $f75a
 ldy #116
 lda (ptr),y
 asl
 ldy #117
 ora (ptr),y
 asl
 ldy #119
 ora (ptr),y
 asl
 ldy #121
 ora (ptr),y
 tax
 lda double,x
s336 sta $f762
 ldy #122
 lda (ptr),y
 asl
 ldy #124
 ora (ptr),y
 asl
 ldy #125
 ora (ptr),y
 asl
 ldy #127
 ora (ptr),y
 tax
 lda double,x
s337 sta $f76a
 lda head
 sec
 sbc #29
 and #63
 tax
 lda rlo,x
 sta ptr
 lda rhi,x
 sta ptr+1
 ldy #1
 lda (ptr),y
 asl
 ldy #3
 ora (ptr),y
 asl
 ldy #4
 ora (ptr),y
 asl
 ldy #6
 ora (ptr),y
 tax
 lda double,x
s338 sta $f6d3
 ldy #7
 lda (ptr),y
 asl
 ldy #9
 ora (ptr),y
 asl
 ldy #10
 ora (ptr),y
 asl
 ldy #12
 ora (ptr),y
 tax
 lda double,x
s339 sta $f6db
 ldy #14
 lda (ptr),y
 asl
 ldy #15
 ora (ptr),y
 asl
 ldy #17
 ora (ptr),y
 asl
 ldy #18
 ora (ptr),y
 tax
 lda double,x
s340 sta $f6e3
 ldy #20
 lda (ptr),y
 asl
 ldy #22
 ora (ptr),y
 asl
 ldy #23
 ora (ptr),y
 asl
 ldy #25
 ora (ptr),y
 tax
 lda double,x
s341 sta $f6eb
 ldy #26
 lda (ptr),y
 asl
 ldy #28
 ora (ptr),y
 asl
 ldy #29
 ora (ptr),y
 asl
 ldy #31
 ora (ptr),y
 tax
 lda double,x
s342 sta $f6f3
 ldy #33
 lda (ptr),y
 asl
 ldy #34
 ora (ptr),y
 asl
 ldy #36
 ora (ptr),y
 asl
 ldy #37
 ora (ptr),y
 tax
 lda double,x
s343 sta $f6fb
 ldy #39
 lda (ptr),y
 asl
 ldy #41
 ora (ptr),y
 asl
 ldy #42
 ora (ptr),y
 asl
 ldy #44
 ora (ptr),y
 tax
 lda double,x
s344 sta $f703
 ldy #45
 lda (ptr),y
 asl
 ldy #47
 ora (ptr),y
 asl
 ldy #48
 ora (ptr),y
 asl
 ldy #50
 ora (ptr),y
 tax
 lda double,x
s345 sta $f70b
 ldy #52
 lda (ptr),y
 asl
 ldy #53
 ora (ptr),y
 asl
 ldy #55
 ora (ptr),y
 asl
 ldy #56
 ora (ptr),y
 tax
 lda double,x
s346 sta $f713
 ldy #58
 lda (ptr),y
 asl
 ldy #60
 ora (ptr),y
 asl
 ldy #61
 ora (ptr),y
 asl
 ldy #63
 ora (ptr),y
 tax
 lda double,x
s347 sta $f71b
 ldy #64
 lda (ptr),y
 asl
 ldy #66
 ora (ptr),y
 asl
 ldy #67
 ora (ptr),y
 asl
 ldy #69
 ora (ptr),y
 tax
 lda double,x
s348 sta $f723
 ldy #71
 lda (ptr),y
 asl
 ldy #72
 ora (ptr),y
 asl
 ldy #74
 ora (ptr),y
 asl
 ldy #75
 ora (ptr),y
 tax
 lda double,x
s349 sta $f72b
 ldy #77
 lda (ptr),y
 asl
 ldy #79
 ora (ptr),y
 asl
 ldy #80
 ora (ptr),y
 asl
 ldy #82
 ora (ptr),y
 tax
 lda double,x
s350 sta $f733
 ldy #83
 lda (ptr),y
 asl
 ldy #85
 ora (ptr),y
 asl
 ldy #86
 ora (ptr),y
 asl
 ldy #88
 ora (ptr),y
 tax
 lda double,x
s351 sta $f73b
 ldy #90
 lda (ptr),y
 asl
 ldy #91
 ora (ptr),y
 asl
 ldy #93
 ora (ptr),y
 asl
 ldy #94
 ora (ptr),y
 tax
 lda double,x
s352 sta $f743
 ldy #96
 lda (ptr),y
 asl
 ldy #98
 ora (ptr),y
 asl
 ldy #99
 ora (ptr),y
 asl
 ldy #101
 ora (ptr),y
 tax
 lda double,x
s353 sta $f74b
 ldy #102
 lda (ptr),y
 asl
 ldy #104
 ora (ptr),y
 asl
 ldy #105
 ora (ptr),y
 asl
 ldy #107
 ora (ptr),y
 tax
 lda double,x
s354 sta $f753
 ldy #109
 lda (ptr),y
 asl
 ldy #110
 ora (ptr),y
 asl
 ldy #112
 ora (ptr),y
 asl
 ldy #113
 ora (ptr),y
 tax
 lda double,x
s355 sta $f75b
 ldy #115
 lda (ptr),y
 asl
 ldy #117
 ora (ptr),y
 asl
 ldy #118
 ora (ptr),y
 asl
 ldy #120
 ora (ptr),y
 tax
 lda double,x
s356 sta $f763
 ldy #121
 lda (ptr),y
 asl
 ldy #123
 ora (ptr),y
 asl
 ldy #124
 ora (ptr),y
 asl
 ldy #126
 ora (ptr),y
 tax
 lda double,x
s357 sta $f76b
 lda head
 sec
 sbc #27
 and #63
 tax
 lda rlo,x
 sta ptr
 lda rhi,x
 sta ptr+1
 ldy #0
 lda (ptr),y
 tax
 lda double,x
s358 sta $f6cc
 ldy #2
 lda (ptr),y
 asl
 ldy #4
 ora (ptr),y
 asl
 ldy #5
 ora (ptr),y
 asl
 ldy #7
 ora (ptr),y
 tax
 lda double,x
s359 sta $f6d4
 ldy #8
 lda (ptr),y
 asl
 ldy #10
 ora (ptr),y
 asl
 ldy #11
 ora (ptr),y
 asl
 ldy #13
 ora (ptr),y
 tax
 lda double,x
s360 sta $f6dc
 ldy #14
 lda (ptr),y
 asl
 ldy #16
 ora (ptr),y
 asl
 ldy #18
 ora (ptr),y
 asl
 ldy #19
 ora (ptr),y
 tax
 lda double,x
s361 sta $f6e4
 ldy #21
 lda (ptr),y
 asl
 ldy #22
 ora (ptr),y
 asl
 ldy #24
 ora (ptr),y
 asl
 ldy #25
 ora (ptr),y
 tax
 lda double,x
s362 sta $f6ec
 ldy #27
 lda (ptr),y
 asl
 ldy #28
 ora (ptr),y
 asl
 ldy #30
 ora (ptr),y
 asl
 ldy #32
 ora (ptr),y
 tax
 lda double,x
s363 sta $f6f4
 ldy #33
 lda (ptr),y
 asl
 ldy #35
 ora (ptr),y
 asl
 ldy #36
 ora (ptr),y
 asl
 ldy #38
 ora (ptr),y
 tax
 lda double,x
s364 sta $f6fc
 ldy #39
 lda (ptr),y
 asl
 ldy #41
 ora (ptr),y
 asl
 ldy #42
 ora (ptr),y
 asl
 ldy #44
 ora (ptr),y
 tax
 lda double,x
s365 sta $f704
 ldy #46
 lda (ptr),y
 asl
 ldy #47
 ora (ptr),y
 asl
 ldy #49
 ora (ptr),y
 asl
 ldy #50
 ora (ptr),y
 tax
 lda double,x
s366 sta $f70c
 ldy #52
 lda (ptr),y
 asl
 ldy #53
 ora (ptr),y
 asl
 ldy #55
 ora (ptr),y
 asl
 ldy #56
 ora (ptr),y
 tax
 lda double,x
s367 sta $f714
 ldy #58
 lda (ptr),y
 asl
 ldy #60
 ora (ptr),y
 asl
 ldy #61
 ora (ptr),y
 asl
 ldy #63
 ora (ptr),y
 tax
 lda double,x
s368 sta $f71c
 ldy #64
 lda (ptr),y
 asl
 ldy #66
 ora (ptr),y
 asl
 ldy #67
 ora (ptr),y
 asl
 ldy #69
 ora (ptr),y
 tax
 lda double,x
s369 sta $f724
 ldy #71
 lda (ptr),y
 asl
 ldy #72
 ora (ptr),y
 asl
 ldy #74
 ora (ptr),y
 asl
 ldy #75
 ora (ptr),y
 tax
 lda double,x
s370 sta $f72c
 ldy #77
 lda (ptr),y
 asl
 ldy #78
 ora (ptr),y
 asl
 ldy #80
 ora (ptr),y
 asl
 ldy #81
 ora (ptr),y
 tax
 lda double,x
s371 sta $f734
 ldy #83
 lda (ptr),y
 asl
 ldy #85
 ora (ptr),y
 asl
 ldy #86
 ora (ptr),y
 asl
 ldy #88
 ora (ptr),y
 tax
 lda double,x
s372 sta $f73c
 ldy #89
 lda (ptr),y
 asl
 ldy #91
 ora (ptr),y
 asl
 ldy #92
 ora (ptr),y
 asl
 ldy #94
 ora (ptr),y
 tax
 lda double,x
s373 sta $f744
 ldy #95
 lda (ptr),y
 asl
 ldy #97
 ora (ptr),y
 asl
 ldy #99
 ora (ptr),y
 asl
 ldy #100
 ora (ptr),y
 tax
 lda double,x
s374 sta $f74c
 ldy #102
 lda (ptr),y
 asl
 ldy #103
 ora (ptr),y
 asl
 ldy #105
 ora (ptr),y
 asl
 ldy #106
 ora (ptr),y
 tax
 lda double,x
s375 sta $f754
 ldy #108
 lda (ptr),y
 asl
 ldy #109
 ora (ptr),y
 asl
 ldy #111
 ora (ptr),y
 asl
 ldy #113
 ora (ptr),y
 tax
 lda double,x
s376 sta $f75c
 ldy #114
 lda (ptr),y
 asl
 ldy #116
 ora (ptr),y
 asl
 ldy #117
 ora (ptr),y
 asl
 ldy #119
 ora (ptr),y
 tax
 lda double,x
s377 sta $f764
 ldy #120
 lda (ptr),y
 asl
 ldy #122
 ora (ptr),y
 asl
 ldy #123
 ora (ptr),y
 asl
 ldy #125
 ora (ptr),y
 tax
 lda double,x
s378 sta $f76c
 ldy #127
 lda (ptr),y
 asl
 asl
 asl
 tax
 lda double,x
s379 sta $f774
 lda head
 sec
 sbc #26
 and #63
 tax
 lda rlo,x
 sta ptr
 lda rhi,x
 sta ptr+1
 ldy #0
 lda (ptr),y
 asl
 ldy #1
 ora (ptr),y
 tax
 lda double,x
s380 sta $f6cd
 ldy #3
 lda (ptr),y
 asl
 ldy #4
 ora (ptr),y
 asl
 ldy #6
 ora (ptr),y
 asl
 ldy #8
 ora (ptr),y
 tax
 lda double,x
s381 sta $f6d5
 ldy #9
 lda (ptr),y
 asl
 ldy #11
 ora (ptr),y
 asl
 ldy #12
 ora (ptr),y
 asl
 ldy #14
 ora (ptr),y
 tax
 lda double,x
s382 sta $f6dd
 ldy #15
 lda (ptr),y
 asl
 ldy #17
 ora (ptr),y
 asl
 ldy #18
 ora (ptr),y
 asl
 ldy #20
 ora (ptr),y
 tax
 lda double,x
s383 sta $f6e5
 ldy #21
 lda (ptr),y
 asl
 ldy #23
 ora (ptr),y
 asl
 ldy #24
 ora (ptr),y
 asl
 ldy #26
 ora (ptr),y
 tax
 lda double,x
s384 sta $f6ed
 ldy #27
 lda (ptr),y
 asl
 ldy #29
 ora (ptr),y
 asl
 ldy #31
 ora (ptr),y
 asl
 ldy #32
 ora (ptr),y
 tax
 lda double,x
s385 sta $f6f5
 ldy #34
 lda (ptr),y
 asl
 ldy #35
 ora (ptr),y
 asl
 ldy #37
 ora (ptr),y
 asl
 ldy #38
 ora (ptr),y
 tax
 lda double,x
s386 sta $f6fd
 ldy #40
 lda (ptr),y
 asl
 ldy #41
 ora (ptr),y
 asl
 ldy #43
 ora (ptr),y
 asl
 ldy #44
 ora (ptr),y
 tax
 lda double,x
s387 sta $f705
 ldy #46
 lda (ptr),y
 asl
 ldy #47
 ora (ptr),y
 asl
 ldy #49
 ora (ptr),y
 asl
 ldy #50
 ora (ptr),y
 tax
 lda double,x
s388 sta $f70d
 ldy #52
 lda (ptr),y
 asl
 ldy #54
 ora (ptr),y
 asl
 ldy #55
 ora (ptr),y
 asl
 ldy #57
 ora (ptr),y
 tax
 lda double,x
s389 sta $f715
 ldy #58
 lda (ptr),y
 asl
 ldy #60
 ora (ptr),y
 asl
 ldy #61
 ora (ptr),y
 asl
 ldy #63
 ora (ptr),y
 tax
 lda double,x
s390 sta $f71d
 ldy #64
 lda (ptr),y
 asl
 ldy #66
 ora (ptr),y
 asl
 ldy #67
 ora (ptr),y
 asl
 ldy #69
 ora (ptr),y
 tax
 lda double,x
s391 sta $f725
 ldy #70
 lda (ptr),y
 asl
 ldy #72
 ora (ptr),y
 asl
 ldy #73
 ora (ptr),y
 asl
 ldy #75
 ora (ptr),y
 tax
 lda double,x
s392 sta $f72d
 ldy #77
 lda (ptr),y
 asl
 ldy #78
 ora (ptr),y
 asl
 ldy #80
 ora (ptr),y
 asl
 ldy #81
 ora (ptr),y
 tax
 lda double,x
s393 sta $f735
 ldy #83
 lda (ptr),y
 asl
 ldy #84
 ora (ptr),y
 asl
 ldy #86
 ora (ptr),y
 asl
 ldy #87
 ora (ptr),y
 tax
 lda double,x
s394 sta $f73d
 ldy #89
 lda (ptr),y
 asl
 ldy #90
 ora (ptr),y
 asl
 ldy #92
 ora (ptr),y
 asl
 ldy #93
 ora (ptr),y
 tax
 lda double,x
s395 sta $f745
 ldy #95
 lda (ptr),y
 asl
 ldy #96
 ora (ptr),y
 asl
 ldy #98
 ora (ptr),y
 asl
 ldy #100
 ora (ptr),y
 tax
 lda double,x
s396 sta $f74d
 ldy #101
 lda (ptr),y
 asl
 ldy #103
 ora (ptr),y
 asl
 ldy #104
 ora (ptr),y
 asl
 ldy #106
 ora (ptr),y
 tax
 lda double,x
s397 sta $f755
 ldy #107
 lda (ptr),y
 asl
 ldy #109
 ora (ptr),y
 asl
 ldy #110
 ora (ptr),y
 asl
 ldy #112
 ora (ptr),y
 tax
 lda double,x
s398 sta $f75d
 ldy #113
 lda (ptr),y
 asl
 ldy #115
 ora (ptr),y
 asl
 ldy #116
 ora (ptr),y
 asl
 ldy #118
 ora (ptr),y
 tax
 lda double,x
s399 sta $f765
 ldy #119
 lda (ptr),y
 asl
 ldy #121
 ora (ptr),y
 asl
 ldy #123
 ora (ptr),y
 asl
 ldy #124
 ora (ptr),y
 tax
 lda double,x
s400 sta $f76d
 ldy #126
 lda (ptr),y
 asl
 ldy #127
 ora (ptr),y
 asl
 asl
 tax
 lda double,x
s401 sta $f775
 lda head
 sec
 sbc #25
 and #63
 tax
 lda rlo,x
 sta ptr
 lda rhi,x
 sta ptr+1
 ldy #1
 lda (ptr),y
 asl
 ldy #2
 ora (ptr),y
 tax
 lda double,x
s402 sta $f6ce
 ldy #4
 lda (ptr),y
 asl
 ldy #5
 ora (ptr),y
 asl
 ldy #7
 ora (ptr),y
 asl
 ldy #8
 ora (ptr),y
 tax
 lda double,x
s403 sta $f6d6
 ldy #10
 lda (ptr),y
 asl
 ldy #11
 ora (ptr),y
 asl
 ldy #13
 ora (ptr),y
 asl
 ldy #14
 ora (ptr),y
 tax
 lda double,x
s404 sta $f6de
 ldy #16
 lda (ptr),y
 asl
 ldy #17
 ora (ptr),y
 asl
 ldy #19
 ora (ptr),y
 asl
 ldy #20
 ora (ptr),y
 tax
 lda double,x
s405 sta $f6e6
 ldy #22
 lda (ptr),y
 asl
 ldy #24
 ora (ptr),y
 asl
 ldy #25
 ora (ptr),y
 asl
 ldy #27
 ora (ptr),y
 tax
 lda double,x
s406 sta $f6ee
 ldy #28
 lda (ptr),y
 asl
 ldy #30
 ora (ptr),y
 asl
 ldy #31
 ora (ptr),y
 asl
 ldy #33
 ora (ptr),y
 tax
 lda double,x
s407 sta $f6f6
 ldy #34
 lda (ptr),y
 asl
 ldy #36
 ora (ptr),y
 asl
 ldy #37
 ora (ptr),y
 asl
 ldy #39
 ora (ptr),y
 tax
 lda double,x
s408 sta $f6fe
 ldy #40
 lda (ptr),y
 asl
 ldy #42
 ora (ptr),y
 asl
 ldy #43
 ora (ptr),y
 asl
 ldy #45
 ora (ptr),y
 tax
 lda double,x
s409 sta $f706
 ldy #46
 lda (ptr),y
 asl
 ldy #48
 ora (ptr),y
 asl
 ldy #49
 ora (ptr),y
 asl
 ldy #51
 ora (ptr),y
 tax
 lda double,x
s410 sta $f70e
 ldy #52
 lda (ptr),y
 asl
 ldy #54
 ora (ptr),y
 asl
 ldy #55
 ora (ptr),y
 asl
 ldy #57
 ora (ptr),y
 tax
 lda double,x
s411 sta $f716
 ldy #58
 lda (ptr),y
 asl
 ldy #60
 ora (ptr),y
 asl
 ldy #61
 ora (ptr),y
 asl
 ldy #63
 ora (ptr),y
 tax
 lda double,x
s412 sta $f71e
 ldy #64
 lda (ptr),y
 asl
 ldy #66
 ora (ptr),y
 asl
 ldy #67
 ora (ptr),y
 asl
 ldy #69
 ora (ptr),y
 tax
 lda double,x
s413 sta $f726
 ldy #70
 lda (ptr),y
 asl
 ldy #72
 ora (ptr),y
 asl
 ldy #73
 ora (ptr),y
 asl
 ldy #75
 ora (ptr),y
 tax
 lda double,x
s414 sta $f72e
 ldy #76
 lda (ptr),y
 asl
 ldy #78
 ora (ptr),y
 asl
 ldy #79
 ora (ptr),y
 asl
 ldy #81
 ora (ptr),y
 tax
 lda double,x
s415 sta $f736
 ldy #82
 lda (ptr),y
 asl
 ldy #84
 ora (ptr),y
 asl
 ldy #85
 ora (ptr),y
 asl
 ldy #87
 ora (ptr),y
 tax
 lda double,x
s416 sta $f73e
 ldy #88
 lda (ptr),y
 asl
 ldy #90
 ora (ptr),y
 asl
 ldy #91
 ora (ptr),y
 asl
 ldy #93
 ora (ptr),y
 tax
 lda double,x
s417 sta $f746
 ldy #94
 lda (ptr),y
 asl
 ldy #96
 ora (ptr),y
 asl
 ldy #97
 ora (ptr),y
 asl
 ldy #99
 ora (ptr),y
 tax
 lda double,x
s418 sta $f74e
 ldy #100
 lda (ptr),y
 asl
 ldy #102
 ora (ptr),y
 asl
 ldy #104
 ora (ptr),y
 asl
 ldy #105
 ora (ptr),y
 tax
 lda double,x
s419 sta $f756
 ldy #107
 lda (ptr),y
 asl
 ldy #108
 ora (ptr),y
 asl
 ldy #110
 ora (ptr),y
 asl
 ldy #111
 ora (ptr),y
 tax
 lda double,x
s420 sta $f75e
 ldy #113
 lda (ptr),y
 asl
 ldy #114
 ora (ptr),y
 asl
 ldy #116
 ora (ptr),y
 asl
 ldy #117
 ora (ptr),y
 tax
 lda double,x
s421 sta $f766
 ldy #119
 lda (ptr),y
 asl
 ldy #120
 ora (ptr),y
 asl
 ldy #122
 ora (ptr),y
 asl
 ldy #123
 ora (ptr),y
 tax
 lda double,x
s422 sta $f76e
 ldy #125
 lda (ptr),y
 asl
 ldy #126
 ora (ptr),y
 asl
 asl
 tax
 lda double,x
s423 sta $f776
 lda head
 sec
 sbc #24
 and #63
 tax
 lda rlo,x
 sta ptr
 lda rhi,x
 sta ptr+1
 ldy #0
 lda (ptr),y
 asl
 ldy #2
 ora (ptr),y
 asl
 ldy #3
 ora (ptr),y
 tax
 lda double,x
s424 sta $f6cf
 ldy #5
 lda (ptr),y
 asl
 ldy #6
 ora (ptr),y
 asl
 ldy #8
 ora (ptr),y
 asl
 ldy #9
 ora (ptr),y
 tax
 lda double,x
s425 sta $f6d7
 ldy #11
 lda (ptr),y
 asl
 ldy #12
 ora (ptr),y
 asl
 ldy #14
 ora (ptr),y
 asl
 ldy #15
 ora (ptr),y
 tax
 lda double,x
s426 sta $f6df
 ldy #17
 lda (ptr),y
 asl
 ldy #18
 ora (ptr),y
 asl
 ldy #20
 ora (ptr),y
 asl
 ldy #21
 ora (ptr),y
 tax
 lda double,x
s427 sta $f6e7
 ldy #23
 lda (ptr),y
 asl
 ldy #24
 ora (ptr),y
 asl
 ldy #26
 ora (ptr),y
 asl
 ldy #27
 ora (ptr),y
 tax
 lda double,x
s428 sta $f6ef
 ldy #29
 lda (ptr),y
 asl
 ldy #30
 ora (ptr),y
 asl
 ldy #32
 ora (ptr),y
 asl
 ldy #33
 ora (ptr),y
 tax
 lda double,x
s429 sta $f6f7
 ldy #35
 lda (ptr),y
 asl
 ldy #36
 ora (ptr),y
 asl
 ldy #37
 ora (ptr),y
 asl
 ldy #39
 ora (ptr),y
 tax
 lda double,x
s430 sta $f6ff
 ldy #40
 lda (ptr),y
 asl
 ldy #42
 ora (ptr),y
 asl
 ldy #43
 ora (ptr),y
 asl
 ldy #45
 ora (ptr),y
 tax
 lda double,x
s431 sta $f707
 ldy #46
 lda (ptr),y
 asl
 ldy #48
 ora (ptr),y
 asl
 ldy #49
 ora (ptr),y
 asl
 ldy #51
 ora (ptr),y
 tax
 lda double,x
s432 sta $f70f
 ldy #52
 lda (ptr),y
 asl
 ldy #54
 ora (ptr),y
 asl
 ldy #55
 ora (ptr),y
 asl
 ldy #57
 ora (ptr),y
 tax
 lda double,x
s433 sta $f717
 ldy #58
 lda (ptr),y
 asl
 ldy #60
 ora (ptr),y
 asl
 ldy #61
 ora (ptr),y
 asl
 ldy #63
 ora (ptr),y
 tax
 lda double,x
s434 sta $f71f
 ldy #64
 lda (ptr),y
 asl
 ldy #66
 ora (ptr),y
 asl
 ldy #67
 ora (ptr),y
 asl
 ldy #69
 ora (ptr),y
 tax
 lda double,x
s435 sta $f727
 ldy #70
 lda (ptr),y
 asl
 ldy #72
 ora (ptr),y
 asl
 ldy #73
 ora (ptr),y
 asl
 ldy #75
 ora (ptr),y
 tax
 lda double,x
s436 sta $f72f
 ldy #76
 lda (ptr),y
 asl
 ldy #78
 ora (ptr),y
 asl
 ldy #79
 ora (ptr),y
 asl
 ldy #81
 ora (ptr),y
 tax
 lda double,x
s437 sta $f737
 ldy #82
 lda (ptr),y
 asl
 ldy #84
 ora (ptr),y
 asl
 ldy #85
 ora (ptr),y
 asl
 ldy #87
 ora (ptr),y
 tax
 lda double,x
s438 sta $f73f
 ldy #88
 lda (ptr),y
 asl
 ldy #90
 ora (ptr),y
 asl
 ldy #91
 ora (ptr),y
 asl
 ldy #92
 ora (ptr),y
 tax
 lda double,x
s439 sta $f747
 ldy #94
 lda (ptr),y
 asl
 ldy #95
 ora (ptr),y
 asl
 ldy #97
 ora (ptr),y
 asl
 ldy #98
 ora (ptr),y
 tax
 lda double,x
s440 sta $f74f
 ldy #100
 lda (ptr),y
 asl
 ldy #101
 ora (ptr),y
 asl
 ldy #103
 ora (ptr),y
 asl
 ldy #104
 ora (ptr),y
 tax
 lda double,x
s441 sta $f757
 ldy #106
 lda (ptr),y
 asl
 ldy #107
 ora (ptr),y
 asl
 ldy #109
 ora (ptr),y
 asl
 ldy #110
 ora (ptr),y
 tax
 lda double,x
s442 sta $f75f
 ldy #112
 lda (ptr),y
 asl
 ldy #113
 ora (ptr),y
 asl
 ldy #115
 ora (ptr),y
 asl
 ldy #116
 ora (ptr),y
 tax
 lda double,x
s443 sta $f767
 ldy #118
 lda (ptr),y
 asl
 ldy #119
 ora (ptr),y
 asl
 ldy #121
 ora (ptr),y
 asl
 ldy #122
 ora (ptr),y
 tax
 lda double,x
s444 sta $f76f
 ldy #124
 lda (ptr),y
 asl
 ldy #125
 ora (ptr),y
 asl
 ldy #127
 ora (ptr),y
 asl
 tax
 lda double,x
s445 sta $f777
 lda head
 sec
 sbc #23
 and #63
 tax
 lda rlo,x
 sta ptr
 lda rhi,x
 sta ptr+1
 ldy #0
 lda (ptr),y
 asl
 ldy #1
 ora (ptr),y
 asl
 ldy #3
 ora (ptr),y
 asl
 ldy #4
 ora (ptr),y
 tax
 lda double,x
s446 sta $f808
 ldy #6
 lda (ptr),y
 asl
 ldy #7
 ora (ptr),y
 asl
 ldy #9
 ora (ptr),y
 asl
 ldy #10
 ora (ptr),y
 tax
 lda double,x
s447 sta $f810
 ldy #12
 lda (ptr),y
 asl
 ldy #13
 ora (ptr),y
 asl
 ldy #14
 ora (ptr),y
 asl
 ldy #16
 ora (ptr),y
 tax
 lda double,x
s448 sta $f818
 ldy #17
 lda (ptr),y
 asl
 ldy #19
 ora (ptr),y
 asl
 ldy #20
 ora (ptr),y
 asl
 ldy #22
 ora (ptr),y
 tax
 lda double,x
s449 sta $f820
 ldy #23
 lda (ptr),y
 asl
 ldy #25
 ora (ptr),y
 asl
 ldy #26
 ora (ptr),y
 asl
 ldy #28
 ora (ptr),y
 tax
 lda double,x
s450 sta $f828
 ldy #29
 lda (ptr),y
 asl
 ldy #31
 ora (ptr),y
 asl
 ldy #32
 ora (ptr),y
 asl
 ldy #33
 ora (ptr),y
 tax
 lda double,x
s451 sta $f830
 ldy #35
 lda (ptr),y
 asl
 ldy #36
 ora (ptr),y
 asl
 ldy #38
 ora (ptr),y
 asl
 ldy #39
 ora (ptr),y
 tax
 lda double,x
s452 sta $f838
 ldy #41
 lda (ptr),y
 asl
 ldy #42
 ora (ptr),y
 asl
 ldy #44
 ora (ptr),y
 asl
 ldy #45
 ora (ptr),y
 tax
 lda double,x
s453 sta $f840
 ldy #47
 lda (ptr),y
 asl
 ldy #48
 ora (ptr),y
 asl
 ldy #50
 ora (ptr),y
 asl
 ldy #51
 ora (ptr),y
 tax
 lda double,x
s454 sta $f848
 ldy #53
 lda (ptr),y
 asl
 ldy #54
 ora (ptr),y
 asl
 ldy #55
 ora (ptr),y
 asl
 ldy #57
 ora (ptr),y
 tax
 lda double,x
s455 sta $f850
 ldy #58
 lda (ptr),y
 asl
 ldy #60
 ora (ptr),y
 asl
 ldy #61
 ora (ptr),y
 asl
 ldy #63
 ora (ptr),y
 tax
 lda double,x
s456 sta $f858
 ldy #64
 lda (ptr),y
 asl
 ldy #66
 ora (ptr),y
 asl
 ldy #67
 ora (ptr),y
 asl
 ldy #69
 ora (ptr),y
 tax
 lda double,x
s457 sta $f860
 ldy #70
 lda (ptr),y
 asl
 ldy #72
 ora (ptr),y
 asl
 ldy #73
 ora (ptr),y
 asl
 ldy #74
 ora (ptr),y
 tax
 lda double,x
s458 sta $f868
 ldy #76
 lda (ptr),y
 asl
 ldy #77
 ora (ptr),y
 asl
 ldy #79
 ora (ptr),y
 asl
 ldy #80
 ora (ptr),y
 tax
 lda double,x
s459 sta $f870
 ldy #82
 lda (ptr),y
 asl
 ldy #83
 ora (ptr),y
 asl
 ldy #85
 ora (ptr),y
 asl
 ldy #86
 ora (ptr),y
 tax
 lda double,x
s460 sta $f878
 ldy #88
 lda (ptr),y
 asl
 ldy #89
 ora (ptr),y
 asl
 ldy #91
 ora (ptr),y
 asl
 ldy #92
 ora (ptr),y
 tax
 lda double,x
s461 sta $f880
 ldy #94
 lda (ptr),y
 asl
 ldy #95
 ora (ptr),y
 asl
 ldy #96
 ora (ptr),y
 asl
 ldy #98
 ora (ptr),y
 tax
 lda double,x
s462 sta $f888
 ldy #99
 lda (ptr),y
 asl
 ldy #101
 ora (ptr),y
 asl
 ldy #102
 ora (ptr),y
 asl
 ldy #104
 ora (ptr),y
 tax
 lda double,x
s463 sta $f890
 ldy #105
 lda (ptr),y
 asl
 ldy #107
 ora (ptr),y
 asl
 ldy #108
 ora (ptr),y
 asl
 ldy #110
 ora (ptr),y
 tax
 lda double,x
s464 sta $f898
 ldy #111
 lda (ptr),y
 asl
 ldy #113
 ora (ptr),y
 asl
 ldy #114
 ora (ptr),y
 asl
 ldy #115
 ora (ptr),y
 tax
 lda double,x
s465 sta $f8a0
 ldy #117
 lda (ptr),y
 asl
 ldy #118
 ora (ptr),y
 asl
 ldy #120
 ora (ptr),y
 asl
 ldy #121
 ora (ptr),y
 tax
 lda double,x
s466 sta $f8a8
 ldy #123
 lda (ptr),y
 asl
 ldy #124
 ora (ptr),y
 asl
 ldy #126
 ora (ptr),y
 asl
 ldy #127
 ora (ptr),y
 tax
 lda double,x
s467 sta $f8b0
 lda head
 sec
 sbc #22
 and #63
 tax
 lda rlo,x
 sta ptr
 lda rhi,x
 sta ptr+1
 ldy #1
 lda (ptr),y
 asl
 ldy #2
 ora (ptr),y
 asl
 ldy #4
 ora (ptr),y
 asl
 ldy #5
 ora (ptr),y
 tax
 lda double,x
s468 sta $f809
 ldy #7
 lda (ptr),y
 asl
 ldy #8
 ora (ptr),y
 asl
 ldy #9
 ora (ptr),y
 asl
 ldy #11
 ora (ptr),y
 tax
 lda double,x
s469 sta $f811
 ldy #12
 lda (ptr),y
 asl
 ldy #14
 ora (ptr),y
 asl
 ldy #15
 ora (ptr),y
 asl
 ldy #17
 ora (ptr),y
 tax
 lda double,x
s470 sta $f819
 ldy #18
 lda (ptr),y
 asl
 ldy #19
 ora (ptr),y
 asl
 ldy #21
 ora (ptr),y
 asl
 ldy #22
 ora (ptr),y
 tax
 lda double,x
s471 sta $f821
 ldy #24
 lda (ptr),y
 asl
 ldy #25
 ora (ptr),y
 asl
 ldy #27
 ora (ptr),y
 asl
 ldy #28
 ora (ptr),y
 tax
 lda double,x
s472 sta $f829
 ldy #30
 lda (ptr),y
 asl
 ldy #31
 ora (ptr),y
 asl
 ldy #32
 ora (ptr),y
 asl
 ldy #34
 ora (ptr),y
 tax
 lda double,x
s473 sta $f831
 ldy #35
 lda (ptr),y
 asl
 ldy #37
 ora (ptr),y
 asl
 ldy #38
 ora (ptr),y
 asl
 ldy #40
 ora (ptr),y
 tax
 lda double,x
s474 sta $f839
 ldy #41
 lda (ptr),y
 asl
 ldy #43
 ora (ptr),y
 asl
 ldy #44
 ora (ptr),y
 asl
 ldy #45
 ora (ptr),y
 tax
 lda double,x
s475 sta $f841
 ldy #47
 lda (ptr),y
 asl
 ldy #48
 ora (ptr),y
 asl
 ldy #50
 ora (ptr),y
 asl
 ldy #51
 ora (ptr),y
 tax
 lda double,x
s476 sta $f849
 ldy #53
 lda (ptr),y
 asl
 ldy #54
 ora (ptr),y
 asl
 ldy #56
 ora (ptr),y
 asl
 ldy #57
 ora (ptr),y
 tax
 lda double,x
s477 sta $f851
 ldy #58
 lda (ptr),y
 asl
 ldy #60
 ora (ptr),y
 asl
 ldy #61
 ora (ptr),y
 asl
 ldy #63
 ora (ptr),y
 tax
 lda double,x
s478 sta $f859
 ldy #64
 lda (ptr),y
 asl
 ldy #66
 ora (ptr),y
 asl
 ldy #67
 ora (ptr),y
 asl
 ldy #69
 ora (ptr),y
 tax
 lda double,x
s479 sta $f861
 ldy #70
 lda (ptr),y
 asl
 ldy #71
 ora (ptr),y
 asl
 ldy #73
 ora (ptr),y
 asl
 ldy #74
 ora (ptr),y
 tax
 lda double,x
s480 sta $f869
 ldy #76
 lda (ptr),y
 asl
 ldy #77
 ora (ptr),y
 asl
 ldy #79
 ora (ptr),y
 asl
 ldy #80
 ora (ptr),y
 tax
 lda double,x
s481 sta $f871
 ldy #82
 lda (ptr),y
 asl
 ldy #83
 ora (ptr),y
 asl
 ldy #84
 ora (ptr),y
 asl
 ldy #86
 ora (ptr),y
 tax
 lda double,x
s482 sta $f879
 ldy #87
 lda (ptr),y
 asl
 ldy #89
 ora (ptr),y
 asl
 ldy #90
 ora (ptr),y
 asl
 ldy #92
 ora (ptr),y
 tax
 lda double,x
s483 sta $f881
 ldy #93
 lda (ptr),y
 asl
 ldy #95
 ora (ptr),y
 asl
 ldy #96
 ora (ptr),y
 asl
 ldy #97
 ora (ptr),y
 tax
 lda double,x
s484 sta $f889
 ldy #99
 lda (ptr),y
 asl
 ldy #100
 ora (ptr),y
 asl
 ldy #102
 ora (ptr),y
 asl
 ldy #103
 ora (ptr),y
 tax
 lda double,x
s485 sta $f891
 ldy #105
 lda (ptr),y
 asl
 ldy #106
 ora (ptr),y
 asl
 ldy #108
 ora (ptr),y
 asl
 ldy #109
 ora (ptr),y
 tax
 lda double,x
s486 sta $f899
 ldy #110
 lda (ptr),y
 asl
 ldy #112
 ora (ptr),y
 asl
 ldy #113
 ora (ptr),y
 asl
 ldy #115
 ora (ptr),y
 tax
 lda double,x
s487 sta $f8a1
 ldy #116
 lda (ptr),y
 asl
 ldy #118
 ora (ptr),y
 asl
 ldy #119
 ora (ptr),y
 asl
 ldy #120
 ora (ptr),y
 tax
 lda double,x
s488 sta $f8a9
 ldy #122
 lda (ptr),y
 asl
 ldy #123
 ora (ptr),y
 asl
 ldy #125
 ora (ptr),y
 asl
 ldy #126
 ora (ptr),y
 tax
 lda double,x
s489 sta $f8b1
 lda head
 sec
 sbc #21
 and #63
 tax
 lda rlo,x
 sta ptr
 lda rhi,x
 sta ptr+1
 ldy #0
 lda (ptr),y
 tax
 lda double,x
s490 sta $f802
 ldy #2
 lda (ptr),y
 asl
 ldy #3
 ora (ptr),y
 asl
 ldy #5
 ora (ptr),y
 asl
 ldy #6
 ora (ptr),y
 tax
 lda double,x
s491 sta $f80a
 ldy #7
 lda (ptr),y
 asl
 ldy #9
 ora (ptr),y
 asl
 ldy #10
 ora (ptr),y
 asl
 ldy #12
 ora (ptr),y
 tax
 lda double,x
s492 sta $f812
 ldy #13
 lda (ptr),y
 asl
 ldy #14
 ora (ptr),y
 asl
 ldy #16
 ora (ptr),y
 asl
 ldy #17
 ora (ptr),y
 tax
 lda double,x
s493 sta $f81a
 ldy #19
 lda (ptr),y
 asl
 ldy #20
 ora (ptr),y
 asl
 ldy #22
 ora (ptr),y
 asl
 ldy #23
 ora (ptr),y
 tax
 lda double,x
s494 sta $f822
 ldy #24
 lda (ptr),y
 asl
 ldy #26
 ora (ptr),y
 asl
 ldy #27
 ora (ptr),y
 asl
 ldy #29
 ora (ptr),y
 tax
 lda double,x
s495 sta $f82a
 ldy #30
 lda (ptr),y
 asl
 ldy #32
 ora (ptr),y
 asl
 ldy #33
 ora (ptr),y
 asl
 ldy #34
 ora (ptr),y
 tax
 lda double,x
s496 sta $f832
 ldy #36
 lda (ptr),y
 asl
 ldy #37
 ora (ptr),y
 asl
 ldy #39
 ora (ptr),y
 asl
 ldy #40
 ora (ptr),y
 tax
 lda double,x
s497 sta $f83a
 ldy #41
 lda (ptr),y
 asl
 ldy #43
 ora (ptr),y
 asl
 ldy #44
 ora (ptr),y
 asl
 ldy #46
 ora (ptr),y
 tax
 lda double,x
s498 sta $f842
 ldy #47
 lda (ptr),y
 asl
 ldy #49
 ora (ptr),y
 asl
 ldy #50
 ora (ptr),y
 asl
 ldy #51
 ora (ptr),y
 tax
 lda double,x
s499 sta $f84a
 ldy #53
 lda (ptr),y
 asl
 ldy #54
 ora (ptr),y
 asl
 ldy #56
 ora (ptr),y
 asl
 ldy #57
 ora (ptr),y
 tax
 lda double,x
s500 sta $f852
 ldy #59
 lda (ptr),y
 asl
 ldy #60
 ora (ptr),y
 asl
 ldy #61
 ora (ptr),y
 asl
 ldy #63
 ora (ptr),y
 tax
 lda double,x
s501 sta $f85a
 ldy #64
 lda (ptr),y
 asl
 ldy #66
 ora (ptr),y
 asl
 ldy #67
 ora (ptr),y
 asl
 ldy #68
 ora (ptr),y
 tax
 lda double,x
s502 sta $f862
 ldy #70
 lda (ptr),y
 asl
 ldy #71
 ora (ptr),y
 asl
 ldy #73
 ora (ptr),y
 asl
 ldy #74
 ora (ptr),y
 tax
 lda double,x
s503 sta $f86a
 ldy #76
 lda (ptr),y
 asl
 ldy #77
 ora (ptr),y
 asl
 ldy #78
 ora (ptr),y
 asl
 ldy #80
 ora (ptr),y
 tax
 lda double,x
s504 sta $f872
 ldy #81
 lda (ptr),y
 asl
 ldy #83
 ora (ptr),y
 asl
 ldy #84
 ora (ptr),y
 asl
 ldy #86
 ora (ptr),y
 tax
 lda double,x
s505 sta $f87a
 ldy #87
 lda (ptr),y
 asl
 ldy #88
 ora (ptr),y
 asl
 ldy #90
 ora (ptr),y
 asl
 ldy #91
 ora (ptr),y
 tax
 lda double,x
s506 sta $f882
 ldy #93
 lda (ptr),y
 asl
 ldy #94
 ora (ptr),y
 asl
 ldy #95
 ora (ptr),y
 asl
 ldy #97
 ora (ptr),y
 tax
 lda double,x
s507 sta $f88a
 ldy #98
 lda (ptr),y
 asl
 ldy #100
 ora (ptr),y
 asl
 ldy #101
 ora (ptr),y
 asl
 ldy #103
 ora (ptr),y
 tax
 lda double,x
s508 sta $f892
 ldy #104
 lda (ptr),y
 asl
 ldy #105
 ora (ptr),y
 asl
 ldy #107
 ora (ptr),y
 asl
 ldy #108
 ora (ptr),y
 tax
 lda double,x
s509 sta $f89a
 ldy #110
 lda (ptr),y
 asl
 ldy #111
 ora (ptr),y
 asl
 ldy #113
 ora (ptr),y
 asl
 ldy #114
 ora (ptr),y
 tax
 lda double,x
s510 sta $f8a2
 ldy #115
 lda (ptr),y
 asl
 ldy #117
 ora (ptr),y
 asl
 ldy #118
 ora (ptr),y
 asl
 ldy #120
 ora (ptr),y
 tax
 lda double,x
s511 sta $f8aa
 ldy #121
 lda (ptr),y
 asl
 ldy #122
 ora (ptr),y
 asl
 ldy #124
 ora (ptr),y
 asl
 ldy #125
 ora (ptr),y
 tax
 lda double,x
s512 sta $f8b2
 ldy #127
 lda (ptr),y
 asl
 asl
 asl
 tax
 lda double,x
s513 sta $f8ba
 lda head
 sec
 sbc #20
 and #63
 tax
 lda rlo,x
 sta ptr
 lda rhi,x
 sta ptr+1
 ldy #0
 lda (ptr),y
 asl
 ldy #1
 ora (ptr),y
 tax
 lda double,x
s514 sta $f803
 ldy #3
 lda (ptr),y
 asl
 ldy #4
 ora (ptr),y
 asl
 ldy #5
 ora (ptr),y
 asl
 ldy #7
 ora (ptr),y
 tax
 lda double,x
s515 sta $f80b
 ldy #8
 lda (ptr),y
 asl
 ldy #10
 ora (ptr),y
 asl
 ldy #11
 ora (ptr),y
 asl
 ldy #12
 ora (ptr),y
 tax
 lda double,x
s516 sta $f813
 ldy #14
 lda (ptr),y
 asl
 ldy #15
 ora (ptr),y
 asl
 ldy #17
 ora (ptr),y
 asl
 ldy #18
 ora (ptr),y
 tax
 lda double,x
s517 sta $f81b
 ldy #19
 lda (ptr),y
 asl
 ldy #21
 ora (ptr),y
 asl
 ldy #22
 ora (ptr),y
 asl
 ldy #24
 ora (ptr),y
 tax
 lda double,x
s518 sta $f823
 ldy #25
 lda (ptr),y
 asl
 ldy #26
 ora (ptr),y
 asl
 ldy #28
 ora (ptr),y
 asl
 ldy #29
 ora (ptr),y
 tax
 lda double,x
s519 sta $f82b
 ldy #31
 lda (ptr),y
 asl
 ldy #32
 ora (ptr),y
 asl
 ldy #33
 ora (ptr),y
 asl
 ldy #35
 ora (ptr),y
 tax
 lda double,x
s520 sta $f833
 ldy #36
 lda (ptr),y
 asl
 ldy #38
 ora (ptr),y
 asl
 ldy #39
 ora (ptr),y
 asl
 ldy #40
 ora (ptr),y
 tax
 lda double,x
s521 sta $f83b
 ldy #42
 lda (ptr),y
 asl
 ldy #43
 ora (ptr),y
 asl
 ldy #45
 ora (ptr),y
 asl
 ldy #46
 ora (ptr),y
 tax
 lda double,x
s522 sta $f843
 ldy #47
 lda (ptr),y
 asl
 ldy #49
 ora (ptr),y
 asl
 ldy #50
 ora (ptr),y
 asl
 ldy #52
 ora (ptr),y
 tax
 lda double,x
s523 sta $f84b
 ldy #53
 lda (ptr),y
 asl
 ldy #54
 ora (ptr),y
 asl
 ldy #56
 ora (ptr),y
 asl
 ldy #57
 ora (ptr),y
 tax
 lda double,x
s524 sta $f853
 ldy #59
 lda (ptr),y
 asl
 ldy #60
 ora (ptr),y
 asl
 ldy #61
 ora (ptr),y
 asl
 ldy #63
 ora (ptr),y
 tax
 lda double,x
s525 sta $f85b
 ldy #64
 lda (ptr),y
 asl
 ldy #66
 ora (ptr),y
 asl
 ldy #67
 ora (ptr),y
 asl
 ldy #68
 ora (ptr),y
 tax
 lda double,x
s526 sta $f863
 ldy #70
 lda (ptr),y
 asl
 ldy #71
 ora (ptr),y
 asl
 ldy #73
 ora (ptr),y
 asl
 ldy #74
 ora (ptr),y
 tax
 lda double,x
s527 sta $f86b
 ldy #75
 lda (ptr),y
 asl
 ldy #77
 ora (ptr),y
 asl
 ldy #78
 ora (ptr),y
 asl
 ldy #80
 ora (ptr),y
 tax
 lda double,x
s528 sta $f873
 ldy #81
 lda (ptr),y
 asl
 ldy #82
 ora (ptr),y
 asl
 ldy #84
 ora (ptr),y
 asl
 ldy #85
 ora (ptr),y
 tax
 lda double,x
s529 sta $f87b
 ldy #87
 lda (ptr),y
 asl
 ldy #88
 ora (ptr),y
 asl
 ldy #89
 ora (ptr),y
 asl
 ldy #91
 ora (ptr),y
 tax
 lda double,x
s530 sta $f883
 ldy #92
 lda (ptr),y
 asl
 ldy #94
 ora (ptr),y
 asl
 ldy #95
 ora (ptr),y
 asl
 ldy #96
 ora (ptr),y
 tax
 lda double,x
s531 sta $f88b
 ldy #98
 lda (ptr),y
 asl
 ldy #99
 ora (ptr),y
 asl
 ldy #101
 ora (ptr),y
 asl
 ldy #102
 ora (ptr),y
 tax
 lda double,x
s532 sta $f893
 ldy #103
 lda (ptr),y
 asl
 ldy #105
 ora (ptr),y
 asl
 ldy #106
 ora (ptr),y
 asl
 ldy #108
 ora (ptr),y
 tax
 lda double,x
s533 sta $f89b
 ldy #109
 lda (ptr),y
 asl
 ldy #110
 ora (ptr),y
 asl
 ldy #112
 ora (ptr),y
 asl
 ldy #113
 ora (ptr),y
 tax
 lda double,x
s534 sta $f8a3
 ldy #115
 lda (ptr),y
 asl
 ldy #116
 ora (ptr),y
 asl
 ldy #117
 ora (ptr),y
 asl
 ldy #119
 ora (ptr),y
 tax
 lda double,x
s535 sta $f8ab
 ldy #120
 lda (ptr),y
 asl
 ldy #122
 ora (ptr),y
 asl
 ldy #123
 ora (ptr),y
 asl
 ldy #124
 ora (ptr),y
 tax
 lda double,x
s536 sta $f8b3
 ldy #126
 lda (ptr),y
 asl
 ldy #127
 ora (ptr),y
 asl
 asl
 tax
 lda double,x
s537 sta $f8bb
 lda head
 sec
 sbc #19
 and #63
 tax
 lda rlo,x
 sta ptr
 lda rhi,x
 sta ptr+1
 ldy #1
 lda (ptr),y
 asl
 ldy #2
 ora (ptr),y
 tax
 lda double,x
s538 sta $f804
 ldy #3
 lda (ptr),y
 asl
 ldy #5
 ora (ptr),y
 asl
 ldy #6
 ora (ptr),y
 asl
 ldy #8
 ora (ptr),y
 tax
 lda double,x
s539 sta $f80c
 ldy #9
 lda (ptr),y
 asl
 ldy #10
 ora (ptr),y
 asl
 ldy #12
 ora (ptr),y
 asl
 ldy #13
 ora (ptr),y
 tax
 lda double,x
s540 sta $f814
 ldy #14
 lda (ptr),y
 asl
 ldy #16
 ora (ptr),y
 asl
 ldy #17
 ora (ptr),y
 asl
 ldy #19
 ora (ptr),y
 tax
 lda double,x
s541 sta $f81c
 ldy #20
 lda (ptr),y
 asl
 ldy #21
 ora (ptr),y
 asl
 ldy #23
 ora (ptr),y
 asl
 ldy #24
 ora (ptr),y
 tax
 lda double,x
s542 sta $f824
 ldy #26
 lda (ptr),y
 asl
 ldy #27
 ora (ptr),y
 asl
 ldy #28
 ora (ptr),y
 asl
 ldy #30
 ora (ptr),y
 tax
 lda double,x
s543 sta $f82c
 ldy #31
 lda (ptr),y
 asl
 ldy #32
 ora (ptr),y
 asl
 ldy #34
 ora (ptr),y
 asl
 ldy #35
 ora (ptr),y
 tax
 lda double,x
s544 sta $f834
 ldy #37
 lda (ptr),y
 asl
 ldy #38
 ora (ptr),y
 asl
 ldy #39
 ora (ptr),y
 asl
 ldy #41
 ora (ptr),y
 tax
 lda double,x
s545 sta $f83c
 ldy #42
 lda (ptr),y
 asl
 ldy #43
 ora (ptr),y
 asl
 ldy #45
 ora (ptr),y
 asl
 ldy #46
 ora (ptr),y
 tax
 lda double,x
s546 sta $f844
 ldy #48
 lda (ptr),y
 asl
 ldy #49
 ora (ptr),y
 asl
 ldy #50
 ora (ptr),y
 asl
 ldy #52
 ora (ptr),y
 tax
 lda double,x
s547 sta $f84c
 ldy #53
 lda (ptr),y
 asl
 ldy #55
 ora (ptr),y
 asl
 ldy #56
 ora (ptr),y
 asl
 ldy #57
 ora (ptr),y
 tax
 lda double,x
s548 sta $f854
 ldy #59
 lda (ptr),y
 asl
 ldy #60
 ora (ptr),y
 asl
 ldy #61
 ora (ptr),y
 asl
 ldy #63
 ora (ptr),y
 tax
 lda double,x
s549 sta $f85c
 ldy #64
 lda (ptr),y
 asl
 ldy #66
 ora (ptr),y
 asl
 ldy #67
 ora (ptr),y
 asl
 ldy #68
 ora (ptr),y
 tax
 lda double,x
s550 sta $f864
 ldy #70
 lda (ptr),y
 asl
 ldy #71
 ora (ptr),y
 asl
 ldy #72
 ora (ptr),y
 asl
 ldy #74
 ora (ptr),y
 tax
 lda double,x
s551 sta $f86c
 ldy #75
 lda (ptr),y
 asl
 ldy #77
 ora (ptr),y
 asl
 ldy #78
 ora (ptr),y
 asl
 ldy #79
 ora (ptr),y
 tax
 lda double,x
s552 sta $f874
 ldy #81
 lda (ptr),y
 asl
 ldy #82
 ora (ptr),y
 asl
 ldy #84
 ora (ptr),y
 asl
 ldy #85
 ora (ptr),y
 tax
 lda double,x
s553 sta $f87c
 ldy #86
 lda (ptr),y
 asl
 ldy #88
 ora (ptr),y
 asl
 ldy #89
 ora (ptr),y
 asl
 ldy #90
 ora (ptr),y
 tax
 lda double,x
s554 sta $f884
 ldy #92
 lda (ptr),y
 asl
 ldy #93
 ora (ptr),y
 asl
 ldy #95
 ora (ptr),y
 asl
 ldy #96
 ora (ptr),y
 tax
 lda double,x
s555 sta $f88c
 ldy #97
 lda (ptr),y
 asl
 ldy #99
 ora (ptr),y
 asl
 ldy #100
 ora (ptr),y
 asl
 ldy #101
 ora (ptr),y
 tax
 lda double,x
s556 sta $f894
 ldy #103
 lda (ptr),y
 asl
 ldy #104
 ora (ptr),y
 asl
 ldy #106
 ora (ptr),y
 asl
 ldy #107
 ora (ptr),y
 tax
 lda double,x
s557 sta $f89c
 ldy #108
 lda (ptr),y
 asl
 ldy #110
 ora (ptr),y
 asl
 ldy #111
 ora (ptr),y
 asl
 ldy #113
 ora (ptr),y
 tax
 lda double,x
s558 sta $f8a4
 ldy #114
 lda (ptr),y
 asl
 ldy #115
 ora (ptr),y
 asl
 ldy #117
 ora (ptr),y
 asl
 ldy #118
 ora (ptr),y
 tax
 lda double,x
s559 sta $f8ac
 ldy #119
 lda (ptr),y
 asl
 ldy #121
 ora (ptr),y
 asl
 ldy #122
 ora (ptr),y
 asl
 ldy #124
 ora (ptr),y
 tax
 lda double,x
s560 sta $f8b4
 ldy #125
 lda (ptr),y
 asl
 ldy #126
 ora (ptr),y
 asl
 asl
 tax
 lda double,x
s561 sta $f8bc
 lda head
 sec
 sbc #18
 and #63
 tax
 lda rlo,x
 sta ptr
 lda rhi,x
 sta ptr+1
 ldy #0
 lda (ptr),y
 asl
 ldy #2
 ora (ptr),y
 asl
 ldy #3
 ora (ptr),y
 tax
 lda double,x
s562 sta $f805
 ldy #4
 lda (ptr),y
 asl
 ldy #6
 ora (ptr),y
 asl
 ldy #7
 ora (ptr),y
 asl
 ldy #8
 ora (ptr),y
 tax
 lda double,x
s563 sta $f80d
 ldy #10
 lda (ptr),y
 asl
 ldy #11
 ora (ptr),y
 asl
 ldy #12
 ora (ptr),y
 asl
 ldy #14
 ora (ptr),y
 tax
 lda double,x
s564 sta $f815
 ldy #15
 lda (ptr),y
 asl
 ldy #17
 ora (ptr),y
 asl
 ldy #18
 ora (ptr),y
 asl
 ldy #19
 ora (ptr),y
 tax
 lda double,x
s565 sta $f81d
 ldy #21
 lda (ptr),y
 asl
 ldy #22
 ora (ptr),y
 asl
 ldy #23
 ora (ptr),y
 asl
 ldy #25
 ora (ptr),y
 tax
 lda double,x
s566 sta $f825
 ldy #26
 lda (ptr),y
 asl
 ldy #27
 ora (ptr),y
 asl
 ldy #29
 ora (ptr),y
 asl
 ldy #30
 ora (ptr),y
 tax
 lda double,x
s567 sta $f82d
 ldy #31
 lda (ptr),y
 asl
 ldy #33
 ora (ptr),y
 asl
 ldy #34
 ora (ptr),y
 asl
 ldy #36
 ora (ptr),y
 tax
 lda double,x
s568 sta $f835
 ldy #37
 lda (ptr),y
 asl
 ldy #38
 ora (ptr),y
 asl
 ldy #40
 ora (ptr),y
 asl
 ldy #41
 ora (ptr),y
 tax
 lda double,x
s569 sta $f83d
 ldy #42
 lda (ptr),y
 asl
 ldy #44
 ora (ptr),y
 asl
 ldy #45
 ora (ptr),y
 asl
 ldy #46
 ora (ptr),y
 tax
 lda double,x
s570 sta $f845
 ldy #48
 lda (ptr),y
 asl
 ldy #49
 ora (ptr),y
 asl
 ldy #51
 ora (ptr),y
 asl
 ldy #52
 ora (ptr),y
 tax
 lda double,x
s571 sta $f84d
 ldy #53
 lda (ptr),y
 asl
 ldy #55
 ora (ptr),y
 asl
 ldy #56
 ora (ptr),y
 asl
 ldy #57
 ora (ptr),y
 tax
 lda double,x
s572 sta $f855
 ldy #59
 lda (ptr),y
 asl
 ldy #60
 ora (ptr),y
 asl
 ldy #61
 ora (ptr),y
 asl
 ldy #63
 ora (ptr),y
 tax
 lda double,x
s573 sta $f85d
 ldy #64
 lda (ptr),y
 asl
 ldy #66
 ora (ptr),y
 asl
 ldy #67
 ora (ptr),y
 asl
 ldy #68
 ora (ptr),y
 tax
 lda double,x
s574 sta $f865
 ldy #70
 lda (ptr),y
 asl
 ldy #71
 ora (ptr),y
 asl
 ldy #72
 ora (ptr),y
 asl
 ldy #74
 ora (ptr),y
 tax
 lda double,x
s575 sta $f86d
 ldy #75
 lda (ptr),y
 asl
 ldy #76
 ora (ptr),y
 asl
 ldy #78
 ora (ptr),y
 asl
 ldy #79
 ora (ptr),y
 tax
 lda double,x
s576 sta $f875
 ldy #81
 lda (ptr),y
 asl
 ldy #82
 ora (ptr),y
 asl
 ldy #83
 ora (ptr),y
 asl
 ldy #85
 ora (ptr),y
 tax
 lda double,x
s577 sta $f87d
 ldy #86
 lda (ptr),y
 asl
 ldy #87
 ora (ptr),y
 asl
 ldy #89
 ora (ptr),y
 asl
 ldy #90
 ora (ptr),y
 tax
 lda double,x
s578 sta $f885
 ldy #91
 lda (ptr),y
 asl
 ldy #93
 ora (ptr),y
 asl
 ldy #94
 ora (ptr),y
 asl
 ldy #96
 ora (ptr),y
 tax
 lda double,x
s579 sta $f88d
 ldy #97
 lda (ptr),y
 asl
 ldy #98
 ora (ptr),y
 asl
 ldy #100
 ora (ptr),y
 asl
 ldy #101
 ora (ptr),y
 tax
 lda double,x
s580 sta $f895
 ldy #102
 lda (ptr),y
 asl
 ldy #104
 ora (ptr),y
 asl
 ldy #105
 ora (ptr),y
 asl
 ldy #106
 ora (ptr),y
 tax
 lda double,x
s581 sta $f89d
 ldy #108
 lda (ptr),y
 asl
 ldy #109
 ora (ptr),y
 asl
 ldy #110
 ora (ptr),y
 asl
 ldy #112
 ora (ptr),y
 tax
 lda double,x
s582 sta $f8a5
 ldy #113
 lda (ptr),y
 asl
 ldy #115
 ora (ptr),y
 asl
 ldy #116
 ora (ptr),y
 asl
 ldy #117
 ora (ptr),y
 tax
 lda double,x
s583 sta $f8ad
 ldy #119
 lda (ptr),y
 asl
 ldy #120
 ora (ptr),y
 asl
 ldy #121
 ora (ptr),y
 asl
 ldy #123
 ora (ptr),y
 tax
 lda double,x
s584 sta $f8b5
 ldy #124
 lda (ptr),y
 asl
 ldy #125
 ora (ptr),y
 asl
 ldy #127
 ora (ptr),y
 asl
 tax
 lda double,x
s585 sta $f8bd
 lda head
 sec
 sbc #17
 and #63
 tax
 lda rlo,x
 sta ptr
 lda rhi,x
 sta ptr+1
 ldy #0
 lda (ptr),y
 asl
 ldy #1
 ora (ptr),y
 asl
 ldy #2
 ora (ptr),y
 asl
 ldy #4
 ora (ptr),y
 tax
 lda double,x
s586 sta $f806
 ldy #5
 lda (ptr),y
 asl
 ldy #6
 ora (ptr),y
 asl
 ldy #8
 ora (ptr),y
 asl
 ldy #9
 ora (ptr),y
 tax
 lda double,x
s587 sta $f80e
 ldy #10
 lda (ptr),y
 asl
 ldy #12
 ora (ptr),y
 asl
 ldy #13
 ora (ptr),y
 asl
 ldy #14
 ora (ptr),y
 tax
 lda double,x
s588 sta $f816
 ldy #16
 lda (ptr),y
 asl
 ldy #17
 ora (ptr),y
 asl
 ldy #18
 ora (ptr),y
 asl
 ldy #20
 ora (ptr),y
 tax
 lda double,x
s589 sta $f81e
 ldy #21
 lda (ptr),y
 asl
 ldy #23
 ora (ptr),y
 asl
 ldy #24
 ora (ptr),y
 asl
 ldy #25
 ora (ptr),y
 tax
 lda double,x
s590 sta $f826
 ldy #27
 lda (ptr),y
 asl
 ldy #28
 ora (ptr),y
 asl
 ldy #29
 ora (ptr),y
 asl
 ldy #31
 ora (ptr),y
 tax
 lda double,x
s591 sta $f82e
 ldy #32
 lda (ptr),y
 asl
 ldy #33
 ora (ptr),y
 asl
 ldy #35
 ora (ptr),y
 asl
 ldy #36
 ora (ptr),y
 tax
 lda double,x
s592 sta $f836
 ldy #37
 lda (ptr),y
 asl
 ldy #39
 ora (ptr),y
 asl
 ldy #40
 ora (ptr),y
 asl
 ldy #41
 ora (ptr),y
 tax
 lda double,x
s593 sta $f83e
 ldy #43
 lda (ptr),y
 asl
 ldy #44
 ora (ptr),y
 asl
 ldy #45
 ora (ptr),y
 asl
 ldy #47
 ora (ptr),y
 tax
 lda double,x
s594 sta $f846
 ldy #48
 lda (ptr),y
 asl
 ldy #49
 ora (ptr),y
 asl
 ldy #51
 ora (ptr),y
 asl
 ldy #52
 ora (ptr),y
 tax
 lda double,x
s595 sta $f84e
 ldy #53
 lda (ptr),y
 asl
 ldy #55
 ora (ptr),y
 asl
 ldy #56
 ora (ptr),y
 asl
 ldy #57
 ora (ptr),y
 tax
 lda double,x
s596 sta $f856
 ldy #59
 lda (ptr),y
 asl
 ldy #60
 ora (ptr),y
 asl
 ldy #61
 ora (ptr),y
 asl
 ldy #63
 ora (ptr),y
 tax
 lda double,x
s597 sta $f85e
 ldy #64
 lda (ptr),y
 asl
 ldy #66
 ora (ptr),y
 asl
 ldy #67
 ora (ptr),y
 asl
 ldy #68
 ora (ptr),y
 tax
 lda double,x
s598 sta $f866
 ldy #70
 lda (ptr),y
 asl
 ldy #71
 ora (ptr),y
 asl
 ldy #72
 ora (ptr),y
 asl
 ldy #74
 ora (ptr),y
 tax
 lda double,x
s599 sta $f86e
 ldy #75
 lda (ptr),y
 asl
 ldy #76
 ora (ptr),y
 asl
 ldy #78
 ora (ptr),y
 asl
 ldy #79
 ora (ptr),y
 tax
 lda double,x
s600 sta $f876
 ldy #80
 lda (ptr),y
 asl
 ldy #82
 ora (ptr),y
 asl
 ldy #83
 ora (ptr),y
 asl
 ldy #84
 ora (ptr),y
 tax
 lda double,x
s601 sta $f87e
 ldy #86
 lda (ptr),y
 asl
 ldy #87
 ora (ptr),y
 asl
 ldy #88
 ora (ptr),y
 asl
 ldy #90
 ora (ptr),y
 tax
 lda double,x
s602 sta $f886
 ldy #91
 lda (ptr),y
 asl
 ldy #92
 ora (ptr),y
 asl
 ldy #94
 ora (ptr),y
 asl
 ldy #95
 ora (ptr),y
 tax
 lda double,x
s603 sta $f88e
 ldy #96
 lda (ptr),y
 asl
 ldy #98
 ora (ptr),y
 asl
 ldy #99
 ora (ptr),y
 asl
 ldy #100
 ora (ptr),y
 tax
 lda double,x
s604 sta $f896
 ldy #102
 lda (ptr),y
 asl
 ldy #103
 ora (ptr),y
 asl
 ldy #104
 ora (ptr),y
 asl
 ldy #106
 ora (ptr),y
 tax
 lda double,x
s605 sta $f89e
 ldy #107
 lda (ptr),y
 asl
 ldy #109
 ora (ptr),y
 asl
 ldy #110
 ora (ptr),y
 asl
 ldy #111
 ora (ptr),y
 tax
 lda double,x
s606 sta $f8a6
 ldy #113
 lda (ptr),y
 asl
 ldy #114
 ora (ptr),y
 asl
 ldy #115
 ora (ptr),y
 asl
 ldy #117
 ora (ptr),y
 tax
 lda double,x
s607 sta $f8ae
 ldy #118
 lda (ptr),y
 asl
 ldy #119
 ora (ptr),y
 asl
 ldy #121
 ora (ptr),y
 asl
 ldy #122
 ora (ptr),y
 tax
 lda double,x
s608 sta $f8b6
 ldy #123
 lda (ptr),y
 asl
 ldy #125
 ora (ptr),y
 asl
 ldy #126
 ora (ptr),y
 asl
 ldy #127
 ora (ptr),y
 tax
 lda double,x
s609 sta $f8be
 lda head
 sec
 sbc #16
 and #63
 tax
 lda rlo,x
 sta ptr
 lda rhi,x
 sta ptr+1
 ldy #1
 lda (ptr),y
 asl
 ldy #2
 ora (ptr),y
 asl
 ldy #3
 ora (ptr),y
 asl
 ldy #5
 ora (ptr),y
 tax
 lda double,x
s610 sta $f807
 ldy #6
 lda (ptr),y
 asl
 ldy #7
 ora (ptr),y
 asl
 ldy #9
 ora (ptr),y
 asl
 ldy #10
 ora (ptr),y
 tax
 lda double,x
s611 sta $f80f
 ldy #11
 lda (ptr),y
 asl
 ldy #12
 ora (ptr),y
 asl
 ldy #14
 ora (ptr),y
 asl
 ldy #15
 ora (ptr),y
 tax
 lda double,x
s612 sta $f817
 ldy #16
 lda (ptr),y
 asl
 ldy #18
 ora (ptr),y
 asl
 ldy #19
 ora (ptr),y
 asl
 ldy #20
 ora (ptr),y
 tax
 lda double,x
s613 sta $f81f
 ldy #22
 lda (ptr),y
 asl
 ldy #23
 ora (ptr),y
 asl
 ldy #24
 ora (ptr),y
 asl
 ldy #26
 ora (ptr),y
 tax
 lda double,x
s614 sta $f827
 ldy #27
 lda (ptr),y
 asl
 ldy #28
 ora (ptr),y
 asl
 ldy #30
 ora (ptr),y
 asl
 ldy #31
 ora (ptr),y
 tax
 lda double,x
s615 sta $f82f
 ldy #32
 lda (ptr),y
 asl
 ldy #34
 ora (ptr),y
 asl
 ldy #35
 ora (ptr),y
 asl
 ldy #36
 ora (ptr),y
 tax
 lda double,x
s616 sta $f837
 ldy #38
 lda (ptr),y
 asl
 ldy #39
 ora (ptr),y
 asl
 ldy #40
 ora (ptr),y
 asl
 ldy #42
 ora (ptr),y
 tax
 lda double,x
s617 sta $f83f
 ldy #43
 lda (ptr),y
 asl
 ldy #44
 ora (ptr),y
 asl
 ldy #46
 ora (ptr),y
 asl
 ldy #47
 ora (ptr),y
 tax
 lda double,x
s618 sta $f847
 ldy #48
 lda (ptr),y
 asl
 ldy #50
 ora (ptr),y
 asl
 ldy #51
 ora (ptr),y
 asl
 ldy #52
 ora (ptr),y
 tax
 lda double,x
s619 sta $f84f
 ldy #54
 lda (ptr),y
 asl
 ldy #55
 ora (ptr),y
 asl
 ldy #56
 ora (ptr),y
 asl
 ldy #58
 ora (ptr),y
 tax
 lda double,x
s620 sta $f857
 ldy #59
 lda (ptr),y
 asl
 ldy #60
 ora (ptr),y
 asl
 ldy #62
 ora (ptr),y
 asl
 ldy #63
 ora (ptr),y
 tax
 lda double,x
s621 sta $f85f
 ldy #64
 lda (ptr),y
 asl
 ldy #65
 ora (ptr),y
 asl
 ldy #67
 ora (ptr),y
 asl
 ldy #68
 ora (ptr),y
 tax
 lda double,x
s622 sta $f867
 ldy #69
 lda (ptr),y
 asl
 ldy #71
 ora (ptr),y
 asl
 ldy #72
 ora (ptr),y
 asl
 ldy #73
 ora (ptr),y
 tax
 lda double,x
s623 sta $f86f
 ldy #75
 lda (ptr),y
 asl
 ldy #76
 ora (ptr),y
 asl
 ldy #77
 ora (ptr),y
 asl
 ldy #79
 ora (ptr),y
 tax
 lda double,x
s624 sta $f877
 ldy #80
 lda (ptr),y
 asl
 ldy #81
 ora (ptr),y
 asl
 ldy #83
 ora (ptr),y
 asl
 ldy #84
 ora (ptr),y
 tax
 lda double,x
s625 sta $f87f
 ldy #85
 lda (ptr),y
 asl
 ldy #87
 ora (ptr),y
 asl
 ldy #88
 ora (ptr),y
 asl
 ldy #89
 ora (ptr),y
 tax
 lda double,x
s626 sta $f887
 ldy #91
 lda (ptr),y
 asl
 ldy #92
 ora (ptr),y
 asl
 ldy #93
 ora (ptr),y
 asl
 ldy #95
 ora (ptr),y
 tax
 lda double,x
s627 sta $f88f
 ldy #96
 lda (ptr),y
 asl
 ldy #97
 ora (ptr),y
 asl
 ldy #99
 ora (ptr),y
 asl
 ldy #100
 ora (ptr),y
 tax
 lda double,x
s628 sta $f897
 ldy #101
 lda (ptr),y
 asl
 ldy #103
 ora (ptr),y
 asl
 ldy #104
 ora (ptr),y
 asl
 ldy #105
 ora (ptr),y
 tax
 lda double,x
s629 sta $f89f
 ldy #107
 lda (ptr),y
 asl
 ldy #108
 ora (ptr),y
 asl
 ldy #109
 ora (ptr),y
 asl
 ldy #111
 ora (ptr),y
 tax
 lda double,x
s630 sta $f8a7
 ldy #112
 lda (ptr),y
 asl
 ldy #113
 ora (ptr),y
 asl
 ldy #115
 ora (ptr),y
 asl
 ldy #116
 ora (ptr),y
 tax
 lda double,x
s631 sta $f8af
 ldy #117
 lda (ptr),y
 asl
 ldy #119
 ora (ptr),y
 asl
 ldy #120
 ora (ptr),y
 asl
 ldy #121
 ora (ptr),y
 tax
 lda double,x
s632 sta $f8b7
 ldy #122
 lda (ptr),y
 asl
 ldy #124
 ora (ptr),y
 asl
 ldy #125
 ora (ptr),y
 asl
 ldy #126
 ora (ptr),y
 tax
 lda double,x
s633 sta $f8bf
 lda head
 sec
 sbc #15
 and #63
 tax
 lda rlo,x
 sta ptr
 lda rhi,x
 sta ptr+1
 ldy #0
 lda (ptr),y
 tax
 lda double,x
s634 sta $f938
 ldy #1
 lda (ptr),y
 asl
 ldy #3
 ora (ptr),y
 asl
 ldy #4
 ora (ptr),y
 asl
 ldy #5
 ora (ptr),y
 tax
 lda double,x
s635 sta $f940
 ldy #7
 lda (ptr),y
 asl
 ldy #8
 ora (ptr),y
 asl
 ldy #9
 ora (ptr),y
 asl
 ldy #11
 ora (ptr),y
 tax
 lda double,x
s636 sta $f948
 ldy #12
 lda (ptr),y
 asl
 ldy #13
 ora (ptr),y
 asl
 ldy #14
 ora (ptr),y
 asl
 ldy #16
 ora (ptr),y
 tax
 lda double,x
s637 sta $f950
 ldy #17
 lda (ptr),y
 asl
 ldy #18
 ora (ptr),y
 asl
 ldy #20
 ora (ptr),y
 asl
 ldy #21
 ora (ptr),y
 tax
 lda double,x
s638 sta $f958
 ldy #22
 lda (ptr),y
 asl
 ldy #24
 ora (ptr),y
 asl
 ldy #25
 ora (ptr),y
 asl
 ldy #26
 ora (ptr),y
 tax
 lda double,x
s639 sta $f960
 ldy #28
 lda (ptr),y
 asl
 ldy #29
 ora (ptr),y
 asl
 ldy #30
 ora (ptr),y
 asl
 ldy #31
 ora (ptr),y
 tax
 lda double,x
s640 sta $f968
 ldy #33
 lda (ptr),y
 asl
 ldy #34
 ora (ptr),y
 asl
 ldy #35
 ora (ptr),y
 asl
 ldy #37
 ora (ptr),y
 tax
 lda double,x
s641 sta $f970
 ldy #38
 lda (ptr),y
 asl
 ldy #39
 ora (ptr),y
 asl
 ldy #41
 ora (ptr),y
 asl
 ldy #42
 ora (ptr),y
 tax
 lda double,x
s642 sta $f978
 ldy #43
 lda (ptr),y
 asl
 ldy #45
 ora (ptr),y
 asl
 ldy #46
 ora (ptr),y
 asl
 ldy #47
 ora (ptr),y
 tax
 lda double,x
s643 sta $f980
 ldy #48
 lda (ptr),y
 asl
 ldy #50
 ora (ptr),y
 asl
 ldy #51
 ora (ptr),y
 asl
 ldy #52
 ora (ptr),y
 tax
 lda double,x
s644 sta $f988
 ldy #54
 lda (ptr),y
 asl
 ldy #55
 ora (ptr),y
 asl
 ldy #56
 ora (ptr),y
 asl
 ldy #58
 ora (ptr),y
 tax
 lda double,x
s645 sta $f990
 ldy #59
 lda (ptr),y
 asl
 ldy #60
 ora (ptr),y
 asl
 ldy #62
 ora (ptr),y
 asl
 ldy #63
 ora (ptr),y
 tax
 lda double,x
s646 sta $f998
 ldy #64
 lda (ptr),y
 asl
 ldy #65
 ora (ptr),y
 asl
 ldy #67
 ora (ptr),y
 asl
 ldy #68
 ora (ptr),y
 tax
 lda double,x
s647 sta $f9a0
 ldy #69
 lda (ptr),y
 asl
 ldy #71
 ora (ptr),y
 asl
 ldy #72
 ora (ptr),y
 asl
 ldy #73
 ora (ptr),y
 tax
 lda double,x
s648 sta $f9a8
 ldy #75
 lda (ptr),y
 asl
 ldy #76
 ora (ptr),y
 asl
 ldy #77
 ora (ptr),y
 asl
 ldy #79
 ora (ptr),y
 tax
 lda double,x
s649 sta $f9b0
 ldy #80
 lda (ptr),y
 asl
 ldy #81
 ora (ptr),y
 asl
 ldy #82
 ora (ptr),y
 asl
 ldy #84
 ora (ptr),y
 tax
 lda double,x
s650 sta $f9b8
 ldy #85
 lda (ptr),y
 asl
 ldy #86
 ora (ptr),y
 asl
 ldy #88
 ora (ptr),y
 asl
 ldy #89
 ora (ptr),y
 tax
 lda double,x
s651 sta $f9c0
 ldy #90
 lda (ptr),y
 asl
 ldy #92
 ora (ptr),y
 asl
 ldy #93
 ora (ptr),y
 asl
 ldy #94
 ora (ptr),y
 tax
 lda double,x
s652 sta $f9c8
 ldy #96
 lda (ptr),y
 asl
 ldy #97
 ora (ptr),y
 asl
 ldy #98
 ora (ptr),y
 asl
 ldy #99
 ora (ptr),y
 tax
 lda double,x
s653 sta $f9d0
 ldy #101
 lda (ptr),y
 asl
 ldy #102
 ora (ptr),y
 asl
 ldy #103
 ora (ptr),y
 asl
 ldy #105
 ora (ptr),y
 tax
 lda double,x
s654 sta $f9d8
 ldy #106
 lda (ptr),y
 asl
 ldy #107
 ora (ptr),y
 asl
 ldy #109
 ora (ptr),y
 asl
 ldy #110
 ora (ptr),y
 tax
 lda double,x
s655 sta $f9e0
 ldy #111
 lda (ptr),y
 asl
 ldy #113
 ora (ptr),y
 asl
 ldy #114
 ora (ptr),y
 asl
 ldy #115
 ora (ptr),y
 tax
 lda double,x
s656 sta $f9e8
 ldy #116
 lda (ptr),y
 asl
 ldy #118
 ora (ptr),y
 asl
 ldy #119
 ora (ptr),y
 asl
 ldy #120
 ora (ptr),y
 tax
 lda double,x
s657 sta $f9f0
 ldy #122
 lda (ptr),y
 asl
 ldy #123
 ora (ptr),y
 asl
 ldy #124
 ora (ptr),y
 asl
 ldy #126
 ora (ptr),y
 tax
 lda double,x
s658 sta $f9f8
 ldy #127
 lda (ptr),y
 asl
 asl
 asl
 tax
 lda double,x
s659 sta $fa00
 lda head
 sec
 sbc #14
 and #63
 tax
 lda rlo,x
 sta ptr
 lda rhi,x
 sta ptr+1
 ldy #0
 lda (ptr),y
 asl
 ldy #1
 ora (ptr),y
 tax
 lda double,x
s660 sta $f939
 ldy #2
 lda (ptr),y
 asl
 ldy #4
 ora (ptr),y
 asl
 ldy #5
 ora (ptr),y
 asl
 ldy #6
 ora (ptr),y
 tax
 lda double,x
s661 sta $f941
 ldy #7
 lda (ptr),y
 asl
 ldy #9
 ora (ptr),y
 asl
 ldy #10
 ora (ptr),y
 asl
 ldy #11
 ora (ptr),y
 tax
 lda double,x
s662 sta $f949
 ldy #13
 lda (ptr),y
 asl
 ldy #14
 ora (ptr),y
 asl
 ldy #15
 ora (ptr),y
 asl
 ldy #16
 ora (ptr),y
 tax
 lda double,x
s663 sta $f951
 ldy #18
 lda (ptr),y
 asl
 ldy #19
 ora (ptr),y
 asl
 ldy #20
 ora (ptr),y
 asl
 ldy #22
 ora (ptr),y
 tax
 lda double,x
s664 sta $f959
 ldy #23
 lda (ptr),y
 asl
 ldy #24
 ora (ptr),y
 asl
 ldy #25
 ora (ptr),y
 asl
 ldy #27
 ora (ptr),y
 tax
 lda double,x
s665 sta $f961
 ldy #28
 lda (ptr),y
 asl
 ldy #29
 ora (ptr),y
 asl
 ldy #31
 ora (ptr),y
 asl
 ldy #32
 ora (ptr),y
 tax
 lda double,x
s666 sta $f969
 ldy #33
 lda (ptr),y
 asl
 ldy #34
 ora (ptr),y
 asl
 ldy #36
 ora (ptr),y
 asl
 ldy #37
 ora (ptr),y
 tax
 lda double,x
s667 sta $f971
 ldy #38
 lda (ptr),y
 asl
 ldy #40
 ora (ptr),y
 asl
 ldy #41
 ora (ptr),y
 asl
 ldy #42
 ora (ptr),y
 tax
 lda double,x
s668 sta $f979
 ldy #44
 lda (ptr),y
 asl
 ldy #45
 ora (ptr),y
 asl
 ldy #46
 ora (ptr),y
 asl
 ldy #47
 ora (ptr),y
 tax
 lda double,x
s669 sta $f981
 ldy #49
 lda (ptr),y
 asl
 ldy #50
 ora (ptr),y
 asl
 ldy #51
 ora (ptr),y
 asl
 ldy #53
 ora (ptr),y
 tax
 lda double,x
s670 sta $f989
 ldy #54
 lda (ptr),y
 asl
 ldy #55
 ora (ptr),y
 asl
 ldy #56
 ora (ptr),y
 asl
 ldy #58
 ora (ptr),y
 tax
 lda double,x
s671 sta $f991
 ldy #59
 lda (ptr),y
 asl
 ldy #60
 ora (ptr),y
 asl
 ldy #62
 ora (ptr),y
 asl
 ldy #63
 ora (ptr),y
 tax
 lda double,x
s672 sta $f999
 ldy #64
 lda (ptr),y
 asl
 ldy #65
 ora (ptr),y
 asl
 ldy #67
 ora (ptr),y
 asl
 ldy #68
 ora (ptr),y
 tax
 lda double,x
s673 sta $f9a1
 ldy #69
 lda (ptr),y
 asl
 ldy #71
 ora (ptr),y
 asl
 ldy #72
 ora (ptr),y
 asl
 ldy #73
 ora (ptr),y
 tax
 lda double,x
s674 sta $f9a9
 ldy #74
 lda (ptr),y
 asl
 ldy #76
 ora (ptr),y
 asl
 ldy #77
 ora (ptr),y
 asl
 ldy #78
 ora (ptr),y
 tax
 lda double,x
s675 sta $f9b1
 ldy #80
 lda (ptr),y
 asl
 ldy #81
 ora (ptr),y
 asl
 ldy #82
 ora (ptr),y
 asl
 ldy #84
 ora (ptr),y
 tax
 lda double,x
s676 sta $f9b9
 ldy #85
 lda (ptr),y
 asl
 ldy #86
 ora (ptr),y
 asl
 ldy #87
 ora (ptr),y
 asl
 ldy #89
 ora (ptr),y
 tax
 lda double,x
s677 sta $f9c1
 ldy #90
 lda (ptr),y
 asl
 ldy #91
 ora (ptr),y
 asl
 ldy #93
 ora (ptr),y
 asl
 ldy #94
 ora (ptr),y
 tax
 lda double,x
s678 sta $f9c9
 ldy #95
 lda (ptr),y
 asl
 ldy #96
 ora (ptr),y
 asl
 ldy #98
 ora (ptr),y
 asl
 ldy #99
 ora (ptr),y
 tax
 lda double,x
s679 sta $f9d1
 ldy #100
 lda (ptr),y
 asl
 ldy #102
 ora (ptr),y
 asl
 ldy #103
 ora (ptr),y
 asl
 ldy #104
 ora (ptr),y
 tax
 lda double,x
s680 sta $f9d9
 ldy #105
 lda (ptr),y
 asl
 ldy #107
 ora (ptr),y
 asl
 ldy #108
 ora (ptr),y
 asl
 ldy #109
 ora (ptr),y
 tax
 lda double,x
s681 sta $f9e1
 ldy #111
 lda (ptr),y
 asl
 ldy #112
 ora (ptr),y
 asl
 ldy #113
 ora (ptr),y
 asl
 ldy #114
 ora (ptr),y
 tax
 lda double,x
s682 sta $f9e9
 ldy #116
 lda (ptr),y
 asl
 ldy #117
 ora (ptr),y
 asl
 ldy #118
 ora (ptr),y
 asl
 ldy #120
 ora (ptr),y
 tax
 lda double,x
s683 sta $f9f1
 ldy #121
 lda (ptr),y
 asl
 ldy #122
 ora (ptr),y
 asl
 ldy #124
 ora (ptr),y
 asl
 ldy #125
 ora (ptr),y
 tax
 lda double,x
s684 sta $f9f9
 ldy #126
 lda (ptr),y
 asl
 ldy #127
 ora (ptr),y
 asl
 asl
 tax
 lda double,x
s685 sta $fa01
 lda head
 sec
 sbc #13
 and #63
 tax
 lda rlo,x
 sta ptr
 lda rhi,x
 sta ptr+1
 ldy #0
 lda (ptr),y
 asl
 ldy #2
 ora (ptr),y
 tax
 lda double,x
s686 sta $f93a
 ldy #3
 lda (ptr),y
 asl
 ldy #4
 ora (ptr),y
 asl
 ldy #6
 ora (ptr),y
 asl
 ldy #7
 ora (ptr),y
 tax
 lda double,x
s687 sta $f942
 ldy #8
 lda (ptr),y
 asl
 ldy #9
 ora (ptr),y
 asl
 ldy #11
 ora (ptr),y
 asl
 ldy #12
 ora (ptr),y
 tax
 lda double,x
s688 sta $f94a
 ldy #13
 lda (ptr),y
 asl
 ldy #14
 ora (ptr),y
 asl
 ldy #16
 ora (ptr),y
 asl
 ldy #17
 ora (ptr),y
 tax
 lda double,x
s689 sta $f952
 ldy #18
 lda (ptr),y
 asl
 ldy #20
 ora (ptr),y
 asl
 ldy #21
 ora (ptr),y
 asl
 ldy #22
 ora (ptr),y
 tax
 lda double,x
s690 sta $f95a
 ldy #23
 lda (ptr),y
 asl
 ldy #25
 ora (ptr),y
 asl
 ldy #26
 ora (ptr),y
 asl
 ldy #27
 ora (ptr),y
 tax
 lda double,x
s691 sta $f962
 ldy #28
 lda (ptr),y
 asl
 ldy #30
 ora (ptr),y
 asl
 ldy #31
 ora (ptr),y
 asl
 ldy #32
 ora (ptr),y
 tax
 lda double,x
s692 sta $f96a
 ldy #34
 lda (ptr),y
 asl
 ldy #35
 ora (ptr),y
 asl
 ldy #36
 ora (ptr),y
 asl
 ldy #37
 ora (ptr),y
 tax
 lda double,x
s693 sta $f972
 ldy #39
 lda (ptr),y
 asl
 ldy #40
 ora (ptr),y
 asl
 ldy #41
 ora (ptr),y
 asl
 ldy #42
 ora (ptr),y
 tax
 lda double,x
s694 sta $f97a
 ldy #44
 lda (ptr),y
 asl
 ldy #45
 ora (ptr),y
 asl
 ldy #46
 ora (ptr),y
 asl
 ldy #48
 ora (ptr),y
 tax
 lda double,x
s695 sta $f982
 ldy #49
 lda (ptr),y
 asl
 ldy #50
 ora (ptr),y
 asl
 ldy #51
 ora (ptr),y
 asl
 ldy #53
 ora (ptr),y
 tax
 lda double,x
s696 sta $f98a
 ldy #54
 lda (ptr),y
 asl
 ldy #55
 ora (ptr),y
 asl
 ldy #56
 ora (ptr),y
 asl
 ldy #58
 ora (ptr),y
 tax
 lda double,x
s697 sta $f992
 ldy #59
 lda (ptr),y
 asl
 ldy #60
 ora (ptr),y
 asl
 ldy #62
 ora (ptr),y
 asl
 ldy #63
 ora (ptr),y
 tax
 lda double,x
s698 sta $f99a
 ldy #64
 lda (ptr),y
 asl
 ldy #65
 ora (ptr),y
 asl
 ldy #67
 ora (ptr),y
 asl
 ldy #68
 ora (ptr),y
 tax
 lda double,x
s699 sta $f9a2
 ldy #69
 lda (ptr),y
 asl
 ldy #71
 ora (ptr),y
 asl
 ldy #72
 ora (ptr),y
 asl
 ldy #73
 ora (ptr),y
 tax
 lda double,x
s700 sta $f9aa
 ldy #74
 lda (ptr),y
 asl
 ldy #76
 ora (ptr),y
 asl
 ldy #77
 ora (ptr),y
 asl
 ldy #78
 ora (ptr),y
 tax
 lda double,x
s701 sta $f9b2
 ldy #79
 lda (ptr),y
 asl
 ldy #81
 ora (ptr),y
 asl
 ldy #82
 ora (ptr),y
 asl
 ldy #83
 ora (ptr),y
 tax
 lda double,x
s702 sta $f9ba
 ldy #85
 lda (ptr),y
 asl
 ldy #86
 ora (ptr),y
 asl
 ldy #87
 ora (ptr),y
 asl
 ldy #88
 ora (ptr),y
 tax
 lda double,x
s703 sta $f9c2
 ldy #90
 lda (ptr),y
 asl
 ldy #91
 ora (ptr),y
 asl
 ldy #92
 ora (ptr),y
 asl
 ldy #93
 ora (ptr),y
 tax
 lda double,x
s704 sta $f9ca
 ldy #95
 lda (ptr),y
 asl
 ldy #96
 ora (ptr),y
 asl
 ldy #97
 ora (ptr),y
 asl
 ldy #99
 ora (ptr),y
 tax
 lda double,x
s705 sta $f9d2
 ldy #100
 lda (ptr),y
 asl
 ldy #101
 ora (ptr),y
 asl
 ldy #102
 ora (ptr),y
 asl
 ldy #104
 ora (ptr),y
 tax
 lda double,x
s706 sta $f9da
 ldy #105
 lda (ptr),y
 asl
 ldy #106
 ora (ptr),y
 asl
 ldy #107
 ora (ptr),y
 asl
 ldy #109
 ora (ptr),y
 tax
 lda double,x
s707 sta $f9e2
 ldy #110
 lda (ptr),y
 asl
 ldy #111
 ora (ptr),y
 asl
 ldy #113
 ora (ptr),y
 asl
 ldy #114
 ora (ptr),y
 tax
 lda double,x
s708 sta $f9ea
 ldy #115
 lda (ptr),y
 asl
 ldy #116
 ora (ptr),y
 asl
 ldy #118
 ora (ptr),y
 asl
 ldy #119
 ora (ptr),y
 tax
 lda double,x
s709 sta $f9f2
 ldy #120
 lda (ptr),y
 asl
 ldy #121
 ora (ptr),y
 asl
 ldy #123
 ora (ptr),y
 asl
 ldy #124
 ora (ptr),y
 tax
 lda double,x
s710 sta $f9fa
 ldy #125
 lda (ptr),y
 asl
 ldy #127
 ora (ptr),y
 asl
 asl
 tax
 lda double,x
s711 sta $fa02
 ldy #0
 lda (ptr),y
 asl
 ldy #1
 ora (ptr),y
 asl
 ldy #3
 ora (ptr),y
 tax
 lda double,x
s712 sta $f93b
 ldy #4
 lda (ptr),y
 asl
 ldy #5
 ora (ptr),y
 asl
 ldy #6
 ora (ptr),y
 asl
 ldy #8
 ora (ptr),y
 tax
 lda double,x
s713 sta $f943
 ldy #9
 lda (ptr),y
 asl
 ldy #10
 ora (ptr),y
 asl
 ldy #11
 ora (ptr),y
 asl
 ldy #13
 ora (ptr),y
 tax
 lda double,x
s714 sta $f94b
 ldy #14
 lda (ptr),y
 asl
 ldy #15
 ora (ptr),y
 asl
 ldy #16
 ora (ptr),y
 asl
 ldy #18
 ora (ptr),y
 tax
 lda double,x
s715 sta $f953
 ldy #19
 lda (ptr),y
 asl
 ldy #20
 ora (ptr),y
 asl
 ldy #21
 ora (ptr),y
 asl
 ldy #23
 ora (ptr),y
 tax
 lda double,x
s716 sta $f95b
 ldy #24
 lda (ptr),y
 asl
 ldy #25
 ora (ptr),y
 asl
 ldy #26
 ora (ptr),y
 asl
 ldy #28
 ora (ptr),y
 tax
 lda double,x
s717 sta $f963
 ldy #29
 lda (ptr),y
 asl
 ldy #30
 ora (ptr),y
 asl
 ldy #31
 ora (ptr),y
 asl
 ldy #33
 ora (ptr),y
 tax
 lda double,x
s718 sta $f96b
 ldy #34
 lda (ptr),y
 asl
 ldy #35
 ora (ptr),y
 asl
 ldy #36
 ora (ptr),y
 asl
 ldy #38
 ora (ptr),y
 tax
 lda double,x
s719 sta $f973
 ldy #39
 lda (ptr),y
 asl
 ldy #40
 ora (ptr),y
 asl
 ldy #42
 ora (ptr),y
 asl
 ldy #43
 ora (ptr),y
 tax
 lda double,x
s720 sta $f97b
 ldy #44
 lda (ptr),y
 asl
 ldy #45
 ora (ptr),y
 asl
 ldy #47
 ora (ptr),y
 asl
 ldy #48
 ora (ptr),y
 tax
 lda double,x
s721 sta $f983
 ldy #49
 lda (ptr),y
 asl
 ldy #50
 ora (ptr),y
 asl
 ldy #52
 ora (ptr),y
 asl
 ldy #53
 ora (ptr),y
 tax
 lda double,x
s722 sta $f98b
 ldy #54
 lda (ptr),y
 asl
 ldy #55
 ora (ptr),y
 asl
 ldy #57
 ora (ptr),y
 asl
 ldy #58
 ora (ptr),y
 tax
 lda double,x
s723 sta $f993
 ldy #59
 lda (ptr),y
 asl
 ldy #60
 ora (ptr),y
 asl
 ldy #62
 ora (ptr),y
 asl
 ldy #63
 ora (ptr),y
 tax
 lda double,x
s724 sta $f99b
 ldy #64
 lda (ptr),y
 asl
 ldy #65
 ora (ptr),y
 asl
 ldy #67
 ora (ptr),y
 asl
 ldy #68
 ora (ptr),y
 tax
 lda double,x
s725 sta $f9a3
 ldy #69
 lda (ptr),y
 asl
 ldy #70
 ora (ptr),y
 asl
 ldy #72
 ora (ptr),y
 asl
 ldy #73
 ora (ptr),y
 tax
 lda double,x
s726 sta $f9ab
 ldy #74
 lda (ptr),y
 asl
 ldy #75
 ora (ptr),y
 asl
 ldy #77
 ora (ptr),y
 asl
 ldy #78
 ora (ptr),y
 tax
 lda double,x
s727 sta $f9b3
 ldy #79
 lda (ptr),y
 asl
 ldy #80
 ora (ptr),y
 asl
 ldy #82
 ora (ptr),y
 asl
 ldy #83
 ora (ptr),y
 tax
 lda double,x
s728 sta $f9bb
 ldy #84
 lda (ptr),y
 asl
 ldy #86
 ora (ptr),y
 asl
 ldy #87
 ora (ptr),y
 asl
 ldy #88
 ora (ptr),y
 tax
 lda double,x
s729 sta $f9c3
 ldy #89
 lda (ptr),y
 asl
 ldy #91
 ora (ptr),y
 asl
 ldy #92
 ora (ptr),y
 asl
 ldy #93
 ora (ptr),y
 tax
 lda double,x
s730 sta $f9cb
 ldy #94
 lda (ptr),y
 asl
 ldy #96
 ora (ptr),y
 asl
 ldy #97
 ora (ptr),y
 asl
 ldy #98
 ora (ptr),y
 tax
 lda double,x
s731 sta $f9d3
 ldy #99
 lda (ptr),y
 asl
 ldy #101
 ora (ptr),y
 asl
 ldy #102
 ora (ptr),y
 asl
 ldy #103
 ora (ptr),y
 tax
 lda double,x
s732 sta $f9db
 ldy #104
 lda (ptr),y
 asl
 ldy #106
 ora (ptr),y
 asl
 ldy #107
 ora (ptr),y
 asl
 ldy #108
 ora (ptr),y
 tax
 lda double,x
s733 sta $f9e3
 ldy #109
 lda (ptr),y
 asl
 ldy #111
 ora (ptr),y
 asl
 ldy #112
 ora (ptr),y
 asl
 ldy #113
 ora (ptr),y
 tax
 lda double,x
s734 sta $f9eb
 ldy #114
 lda (ptr),y
 asl
 ldy #116
 ora (ptr),y
 asl
 ldy #117
 ora (ptr),y
 asl
 ldy #118
 ora (ptr),y
 tax
 lda double,x
s735 sta $f9f3
 ldy #119
 lda (ptr),y
 asl
 ldy #121
 ora (ptr),y
 asl
 ldy #122
 ora (ptr),y
 asl
 ldy #123
 ora (ptr),y
 tax
 lda double,x
s736 sta $f9fb
 ldy #124
 lda (ptr),y
 asl
 ldy #126
 ora (ptr),y
 asl
 ldy #127
 ora (ptr),y
 asl
 tax
 lda double,x
s737 sta $fa03
 lda head
 sec
 sbc #12
 and #63
 tax
 lda rlo,x
 sta ptr
 lda rhi,x
 sta ptr+1
 ldy #0
 lda (ptr),y
 asl
 ldy #1
 ora (ptr),y
 asl
 ldy #2
 ora (ptr),y
 asl
 ldy #3
 ora (ptr),y
 tax
 lda double,x
s738 sta $f93c
 ldy #5
 lda (ptr),y
 asl
 ldy #6
 ora (ptr),y
 asl
 ldy #7
 ora (ptr),y
 asl
 ldy #8
 ora (ptr),y
 tax
 lda double,x
s739 sta $f944
 ldy #10
 lda (ptr),y
 asl
 ldy #11
 ora (ptr),y
 asl
 ldy #12
 ora (ptr),y
 asl
 ldy #13
 ora (ptr),y
 tax
 lda double,x
s740 sta $f94c
 ldy #14
 lda (ptr),y
 asl
 ldy #16
 ora (ptr),y
 asl
 ldy #17
 ora (ptr),y
 asl
 ldy #18
 ora (ptr),y
 tax
 lda double,x
s741 sta $f954
 ldy #19
 lda (ptr),y
 asl
 ldy #21
 ora (ptr),y
 asl
 ldy #22
 ora (ptr),y
 asl
 ldy #23
 ora (ptr),y
 tax
 lda double,x
s742 sta $f95c
 ldy #24
 lda (ptr),y
 asl
 ldy #26
 ora (ptr),y
 asl
 ldy #27
 ora (ptr),y
 asl
 ldy #28
 ora (ptr),y
 tax
 lda double,x
s743 sta $f964
 ldy #29
 lda (ptr),y
 asl
 ldy #31
 ora (ptr),y
 asl
 ldy #32
 ora (ptr),y
 asl
 ldy #33
 ora (ptr),y
 tax
 lda double,x
s744 sta $f96c
 ldy #34
 lda (ptr),y
 asl
 ldy #36
 ora (ptr),y
 asl
 ldy #37
 ora (ptr),y
 asl
 ldy #38
 ora (ptr),y
 tax
 lda double,x
s745 sta $f974
 ldy #39
 lda (ptr),y
 asl
 ldy #41
 ora (ptr),y
 asl
 ldy #42
 ora (ptr),y
 asl
 ldy #43
 ora (ptr),y
 tax
 lda double,x
s746 sta $f97c
 ldy #44
 lda (ptr),y
 asl
 ldy #46
 ora (ptr),y
 asl
 ldy #47
 ora (ptr),y
 asl
 ldy #48
 ora (ptr),y
 tax
 lda double,x
s747 sta $f984
 ldy #49
 lda (ptr),y
 asl
 ldy #50
 ora (ptr),y
 asl
 ldy #52
 ora (ptr),y
 asl
 ldy #53
 ora (ptr),y
 tax
 lda double,x
s748 sta $f98c
 ldy #54
 lda (ptr),y
 asl
 ldy #55
 ora (ptr),y
 asl
 ldy #57
 ora (ptr),y
 asl
 ldy #58
 ora (ptr),y
 tax
 lda double,x
s749 sta $f994
 ldy #59
 lda (ptr),y
 asl
 ldy #60
 ora (ptr),y
 asl
 ldy #62
 ora (ptr),y
 asl
 ldy #63
 ora (ptr),y
 tax
 lda double,x
s750 sta $f99c
 ldy #64
 lda (ptr),y
 asl
 ldy #65
 ora (ptr),y
 asl
 ldy #67
 ora (ptr),y
 asl
 ldy #68
 ora (ptr),y
 tax
 lda double,x
s751 sta $f9a4
 ldy #69
 lda (ptr),y
 asl
 ldy #70
 ora (ptr),y
 asl
 ldy #72
 ora (ptr),y
 asl
 ldy #73
 ora (ptr),y
 tax
 lda double,x
s752 sta $f9ac
 ldy #74
 lda (ptr),y
 asl
 ldy #75
 ora (ptr),y
 asl
 ldy #77
 ora (ptr),y
 asl
 ldy #78
 ora (ptr),y
 tax
 lda double,x
s753 sta $f9b4
 ldy #79
 lda (ptr),y
 asl
 ldy #80
 ora (ptr),y
 asl
 ldy #81
 ora (ptr),y
 asl
 ldy #83
 ora (ptr),y
 tax
 lda double,x
s754 sta $f9bc
 ldy #84
 lda (ptr),y
 asl
 ldy #85
 ora (ptr),y
 asl
 ldy #86
 ora (ptr),y
 asl
 ldy #88
 ora (ptr),y
 tax
 lda double,x
s755 sta $f9c4
 ldy #89
 lda (ptr),y
 asl
 ldy #90
 ora (ptr),y
 asl
 ldy #91
 ora (ptr),y
 asl
 ldy #93
 ora (ptr),y
 tax
 lda double,x
s756 sta $f9cc
 ldy #94
 lda (ptr),y
 asl
 ldy #95
 ora (ptr),y
 asl
 ldy #96
 ora (ptr),y
 asl
 ldy #98
 ora (ptr),y
 tax
 lda double,x
s757 sta $f9d4
 ldy #99
 lda (ptr),y
 asl
 ldy #100
 ora (ptr),y
 asl
 ldy #101
 ora (ptr),y
 asl
 ldy #103
 ora (ptr),y
 tax
 lda double,x
s758 sta $f9dc
 ldy #104
 lda (ptr),y
 asl
 ldy #105
 ora (ptr),y
 asl
 ldy #106
 ora (ptr),y
 asl
 ldy #108
 ora (ptr),y
 tax
 lda double,x
s759 sta $f9e4
 ldy #109
 lda (ptr),y
 asl
 ldy #110
 ora (ptr),y
 asl
 ldy #111
 ora (ptr),y
 asl
 ldy #113
 ora (ptr),y
 tax
 lda double,x
s760 sta $f9ec
 ldy #114
 lda (ptr),y
 asl
 ldy #115
 ora (ptr),y
 asl
 ldy #116
 ora (ptr),y
 asl
 ldy #117
 ora (ptr),y
 tax
 lda double,x
s761 sta $f9f4
 ldy #119
 lda (ptr),y
 asl
 ldy #120
 ora (ptr),y
 asl
 ldy #121
 ora (ptr),y
 asl
 ldy #122
 ora (ptr),y
 tax
 lda double,x
s762 sta $f9fc
 ldy #124
 lda (ptr),y
 asl
 ldy #125
 ora (ptr),y
 asl
 ldy #126
 ora (ptr),y
 asl
 ldy #127
 ora (ptr),y
 tax
 lda double,x
s763 sta $fa04
 lda head
 sec
 sbc #11
 and #63
 tax
 lda rlo,x
 sta ptr
 lda rhi,x
 sta ptr+1
 ldy #0
 lda (ptr),y
 asl
 ldy #2
 ora (ptr),y
 asl
 ldy #3
 ora (ptr),y
 asl
 ldy #4
 ora (ptr),y
 tax
 lda double,x
s764 sta $f93d
 ldy #5
 lda (ptr),y
 asl
 ldy #7
 ora (ptr),y
 asl
 ldy #8
 ora (ptr),y
 asl
 ldy #9
 ora (ptr),y
 tax
 lda double,x
s765 sta $f945
 ldy #10
 lda (ptr),y
 asl
 ldy #11
 ora (ptr),y
 asl
 ldy #13
 ora (ptr),y
 asl
 ldy #14
 ora (ptr),y
 tax
 lda double,x
s766 sta $f94d
 ldy #15
 lda (ptr),y
 asl
 ldy #16
 ora (ptr),y
 asl
 ldy #18
 ora (ptr),y
 asl
 ldy #19
 ora (ptr),y
 tax
 lda double,x
s767 sta $f955
 ldy #20
 lda (ptr),y
 asl
 ldy #21
 ora (ptr),y
 asl
 ldy #22
 ora (ptr),y
 asl
 ldy #24
 ora (ptr),y
 tax
 lda double,x
s768 sta $f95d
 ldy #25
 lda (ptr),y
 asl
 ldy #26
 ora (ptr),y
 asl
 ldy #27
 ora (ptr),y
 asl
 ldy #29
 ora (ptr),y
 tax
 lda double,x
s769 sta $f965
 ldy #30
 lda (ptr),y
 asl
 ldy #31
 ora (ptr),y
 asl
 ldy #32
 ora (ptr),y
 asl
 ldy #33
 ora (ptr),y
 tax
 lda double,x
s770 sta $f96d
 ldy #35
 lda (ptr),y
 asl
 ldy #36
 ora (ptr),y
 asl
 ldy #37
 ora (ptr),y
 asl
 ldy #38
 ora (ptr),y
 tax
 lda double,x
s771 sta $f975
 ldy #40
 lda (ptr),y
 asl
 ldy #41
 ora (ptr),y
 asl
 ldy #42
 ora (ptr),y
 asl
 ldy #43
 ora (ptr),y
 tax
 lda double,x
s772 sta $f97d
 ldy #45
 lda (ptr),y
 asl
 ldy #46
 ora (ptr),y
 asl
 ldy #47
 ora (ptr),y
 asl
 ldy #48
 ora (ptr),y
 tax
 lda double,x
s773 sta $f985
 ldy #49
 lda (ptr),y
 asl
 ldy #51
 ora (ptr),y
 asl
 ldy #52
 ora (ptr),y
 asl
 ldy #53
 ora (ptr),y
 tax
 lda double,x
s774 sta $f98d
 ldy #54
 lda (ptr),y
 asl
 ldy #56
 ora (ptr),y
 asl
 ldy #57
 ora (ptr),y
 asl
 ldy #58
 ora (ptr),y
 tax
 lda double,x
s775 sta $f995
 ldy #59
 lda (ptr),y
 asl
 ldy #60
 ora (ptr),y
 asl
 ldy #62
 ora (ptr),y
 asl
 ldy #63
 ora (ptr),y
 tax
 lda double,x
s776 sta $f99d
 ldy #64
 lda (ptr),y
 asl
 ldy #65
 ora (ptr),y
 asl
 ldy #67
 ora (ptr),y
 asl
 ldy #68
 ora (ptr),y
 tax
 lda double,x
s777 sta $f9a5
 ldy #69
 lda (ptr),y
 asl
 ldy #70
 ora (ptr),y
 asl
 ldy #71
 ora (ptr),y
 asl
 ldy #73
 ora (ptr),y
 tax
 lda double,x
s778 sta $f9ad
 ldy #74
 lda (ptr),y
 asl
 ldy #75
 ora (ptr),y
 asl
 ldy #76
 ora (ptr),y
 asl
 ldy #78
 ora (ptr),y
 tax
 lda double,x
s779 sta $f9b5
 ldy #79
 lda (ptr),y
 asl
 ldy #80
 ora (ptr),y
 asl
 ldy #81
 ora (ptr),y
 asl
 ldy #82
 ora (ptr),y
 tax
 lda double,x
s780 sta $f9bd
 ldy #84
 lda (ptr),y
 asl
 ldy #85
 ora (ptr),y
 asl
 ldy #86
 ora (ptr),y
 asl
 ldy #87
 ora (ptr),y
 tax
 lda double,x
s781 sta $f9c5
 ldy #89
 lda (ptr),y
 asl
 ldy #90
 ora (ptr),y
 asl
 ldy #91
 ora (ptr),y
 asl
 ldy #92
 ora (ptr),y
 tax
 lda double,x
s782 sta $f9cd
 ldy #94
 lda (ptr),y
 asl
 ldy #95
 ora (ptr),y
 asl
 ldy #96
 ora (ptr),y
 asl
 ldy #97
 ora (ptr),y
 tax
 lda double,x
s783 sta $f9d5
 ldy #98
 lda (ptr),y
 asl
 ldy #100
 ora (ptr),y
 asl
 ldy #101
 ora (ptr),y
 asl
 ldy #102
 ora (ptr),y
 tax
 lda double,x
s784 sta $f9dd
 ldy #103
 lda (ptr),y
 asl
 ldy #105
 ora (ptr),y
 asl
 ldy #106
 ora (ptr),y
 asl
 ldy #107
 ora (ptr),y
 tax
 lda double,x
s785 sta $f9e5
 ldy #108
 lda (ptr),y
 asl
 ldy #109
 ora (ptr),y
 asl
 ldy #111
 ora (ptr),y
 asl
 ldy #112
 ora (ptr),y
 tax
 lda double,x
s786 sta $f9ed
 ldy #113
 lda (ptr),y
 asl
 ldy #114
 ora (ptr),y
 asl
 ldy #116
 ora (ptr),y
 asl
 ldy #117
 ora (ptr),y
 tax
 lda double,x
s787 sta $f9f5
 ldy #118
 lda (ptr),y
 asl
 ldy #119
 ora (ptr),y
 asl
 ldy #120
 ora (ptr),y
 asl
 ldy #122
 ora (ptr),y
 tax
 lda double,x
s788 sta $f9fd
 ldy #123
 lda (ptr),y
 asl
 ldy #124
 ora (ptr),y
 asl
 ldy #125
 ora (ptr),y
 asl
 ldy #127
 ora (ptr),y
 tax
 lda double,x
s789 sta $fa05
 lda head
 sec
 sbc #10
 and #63
 tax
 lda rlo,x
 sta ptr
 lda rhi,x
 sta ptr+1
 ldy #0
 lda (ptr),y
 tax
 lda double,x
s790 sta $f936
 ldy #1
 lda (ptr),y
 asl
 ldy #2
 ora (ptr),y
 asl
 ldy #4
 ora (ptr),y
 asl
 ldy #5
 ora (ptr),y
 tax
 lda double,x
s791 sta $f93e
 ldy #6
 lda (ptr),y
 asl
 ldy #7
 ora (ptr),y
 asl
 ldy #8
 ora (ptr),y
 asl
 ldy #10
 ora (ptr),y
 tax
 lda double,x
s792 sta $f946
 ldy #11
 lda (ptr),y
 asl
 ldy #12
 ora (ptr),y
 asl
 ldy #13
 ora (ptr),y
 asl
 ldy #14
 ora (ptr),y
 tax
 lda double,x
s793 sta $f94e
 ldy #16
 lda (ptr),y
 asl
 ldy #17
 ora (ptr),y
 asl
 ldy #18
 ora (ptr),y
 asl
 ldy #19
 ora (ptr),y
 tax
 lda double,x
s794 sta $f956
 ldy #21
 lda (ptr),y
 asl
 ldy #22
 ora (ptr),y
 asl
 ldy #23
 ora (ptr),y
 asl
 ldy #24
 ora (ptr),y
 tax
 lda double,x
s795 sta $f95e
 ldy #25
 lda (ptr),y
 asl
 ldy #27
 ora (ptr),y
 asl
 ldy #28
 ora (ptr),y
 asl
 ldy #29
 ora (ptr),y
 tax
 lda double,x
s796 sta $f966
 ldy #30
 lda (ptr),y
 asl
 ldy #31
 ora (ptr),y
 asl
 ldy #33
 ora (ptr),y
 asl
 ldy #34
 ora (ptr),y
 tax
 lda double,x
s797 sta $f96e
 ldy #35
 lda (ptr),y
 asl
 ldy #36
 ora (ptr),y
 asl
 ldy #37
 ora (ptr),y
 asl
 ldy #39
 ora (ptr),y
 tax
 lda double,x
s798 sta $f976
 ldy #40
 lda (ptr),y
 asl
 ldy #41
 ora (ptr),y
 asl
 ldy #42
 ora (ptr),y
 asl
 ldy #44
 ora (ptr),y
 tax
 lda double,x
s799 sta $f97e
 ldy #45
 lda (ptr),y
 asl
 ldy #46
 ora (ptr),y
 asl
 ldy #47
 ora (ptr),y
 asl
 ldy #48
 ora (ptr),y
 tax
 lda double,x
s800 sta $f986
 ldy #50
 lda (ptr),y
 asl
 ldy #51
 ora (ptr),y
 asl
 ldy #52
 ora (ptr),y
 asl
 ldy #53
 ora (ptr),y
 tax
 lda double,x
s801 sta $f98e
 ldy #54
 lda (ptr),y
 asl
 ldy #56
 ora (ptr),y
 asl
 ldy #57
 ora (ptr),y
 asl
 ldy #58
 ora (ptr),y
 tax
 lda double,x
s802 sta $f996
 ldy #59
 lda (ptr),y
 asl
 ldy #60
 ora (ptr),y
 asl
 ldy #62
 ora (ptr),y
 asl
 ldy #63
 ora (ptr),y
 tax
 lda double,x
s803 sta $f99e
 ldy #64
 lda (ptr),y
 asl
 ldy #65
 ora (ptr),y
 asl
 ldy #67
 ora (ptr),y
 asl
 ldy #68
 ora (ptr),y
 tax
 lda double,x
s804 sta $f9a6
 ldy #69
 lda (ptr),y
 asl
 ldy #70
 ora (ptr),y
 asl
 ldy #71
 ora (ptr),y
 asl
 ldy #73
 ora (ptr),y
 tax
 lda double,x
s805 sta $f9ae
 ldy #74
 lda (ptr),y
 asl
 ldy #75
 ora (ptr),y
 asl
 ldy #76
 ora (ptr),y
 asl
 ldy #77
 ora (ptr),y
 tax
 lda double,x
s806 sta $f9b6
 ldy #79
 lda (ptr),y
 asl
 ldy #80
 ora (ptr),y
 asl
 ldy #81
 ora (ptr),y
 asl
 ldy #82
 ora (ptr),y
 tax
 lda double,x
s807 sta $f9be
 ldy #83
 lda (ptr),y
 asl
 ldy #85
 ora (ptr),y
 asl
 ldy #86
 ora (ptr),y
 asl
 ldy #87
 ora (ptr),y
 tax
 lda double,x
s808 sta $f9c6
 ldy #88
 lda (ptr),y
 asl
 ldy #90
 ora (ptr),y
 asl
 ldy #91
 ora (ptr),y
 asl
 ldy #92
 ora (ptr),y
 tax
 lda double,x
s809 sta $f9ce
 ldy #93
 lda (ptr),y
 asl
 ldy #94
 ora (ptr),y
 asl
 ldy #96
 ora (ptr),y
 asl
 ldy #97
 ora (ptr),y
 tax
 lda double,x
s810 sta $f9d6
 ldy #98
 lda (ptr),y
 asl
 ldy #99
 ora (ptr),y
 asl
 ldy #100
 ora (ptr),y
 asl
 ldy #102
 ora (ptr),y
 tax
 lda double,x
s811 sta $f9de
 ldy #103
 lda (ptr),y
 asl
 ldy #104
 ora (ptr),y
 asl
 ldy #105
 ora (ptr),y
 asl
 ldy #106
 ora (ptr),y
 tax
 lda double,x
s812 sta $f9e6
 ldy #108
 lda (ptr),y
 asl
 ldy #109
 ora (ptr),y
 asl
 ldy #110
 ora (ptr),y
 asl
 ldy #111
 ora (ptr),y
 tax
 lda double,x
s813 sta $f9ee
 ldy #113
 lda (ptr),y
 asl
 ldy #114
 ora (ptr),y
 asl
 ldy #115
 ora (ptr),y
 asl
 ldy #116
 ora (ptr),y
 tax
 lda double,x
s814 sta $f9f6
 ldy #117
 lda (ptr),y
 asl
 ldy #119
 ora (ptr),y
 asl
 ldy #120
 ora (ptr),y
 asl
 ldy #121
 ora (ptr),y
 tax
 lda double,x
s815 sta $f9fe
 ldy #122
 lda (ptr),y
 asl
 ldy #123
 ora (ptr),y
 asl
 ldy #125
 ora (ptr),y
 asl
 ldy #126
 ora (ptr),y
 tax
 lda double,x
s816 sta $fa06
 ldy #127
 lda (ptr),y
 asl
 asl
 asl
 tax
 lda double,x
s817 sta $fa0e
 ldy #0
 lda (ptr),y
 asl
 ldy #1
 ora (ptr),y
 tax
 lda double,x
s818 sta $f937
 ldy #2
 lda (ptr),y
 asl
 ldy #3
 ora (ptr),y
 asl
 ldy #4
 ora (ptr),y
 asl
 ldy #6
 ora (ptr),y
 tax
 lda double,x
s819 sta $f93f
 ldy #7
 lda (ptr),y
 asl
 ldy #8
 ora (ptr),y
 asl
 ldy #9
 ora (ptr),y
 asl
 ldy #10
 ora (ptr),y
 tax
 lda double,x
s820 sta $f947
 ldy #11
 lda (ptr),y
 asl
 ldy #13
 ora (ptr),y
 asl
 ldy #14
 ora (ptr),y
 asl
 ldy #15
 ora (ptr),y
 tax
 lda double,x
s821 sta $f94f
 ldy #16
 lda (ptr),y
 asl
 ldy #17
 ora (ptr),y
 asl
 ldy #19
 ora (ptr),y
 asl
 ldy #20
 ora (ptr),y
 tax
 lda double,x
s822 sta $f957
 ldy #21
 lda (ptr),y
 asl
 ldy #22
 ora (ptr),y
 asl
 ldy #23
 ora (ptr),y
 asl
 ldy #25
 ora (ptr),y
 tax
 lda double,x
s823 sta $f95f
 ldy #26
 lda (ptr),y
 asl
 ldy #27
 ora (ptr),y
 asl
 ldy #28
 ora (ptr),y
 asl
 ldy #29
 ora (ptr),y
 tax
 lda double,x
s824 sta $f967
 ldy #31
 lda (ptr),y
 asl
 ldy #32
 ora (ptr),y
 asl
 ldy #33
 ora (ptr),y
 asl
 ldy #34
 ora (ptr),y
 tax
 lda double,x
s825 sta $f96f
 ldy #35
 lda (ptr),y
 asl
 ldy #37
 ora (ptr),y
 asl
 ldy #38
 ora (ptr),y
 asl
 ldy #39
 ora (ptr),y
 tax
 lda double,x
s826 sta $f977
 ldy #40
 lda (ptr),y
 asl
 ldy #41
 ora (ptr),y
 asl
 ldy #43
 ora (ptr),y
 asl
 ldy #44
 ora (ptr),y
 tax
 lda double,x
s827 sta $f97f
 ldy #45
 lda (ptr),y
 asl
 ldy #46
 ora (ptr),y
 asl
 ldy #47
 ora (ptr),y
 asl
 ldy #49
 ora (ptr),y
 tax
 lda double,x
s828 sta $f987
 ldy #50
 lda (ptr),y
 asl
 ldy #51
 ora (ptr),y
 asl
 ldy #52
 ora (ptr),y
 asl
 ldy #53
 ora (ptr),y
 tax
 lda double,x
s829 sta $f98f
 ldy #55
 lda (ptr),y
 asl
 ldy #56
 ora (ptr),y
 asl
 ldy #57
 ora (ptr),y
 asl
 ldy #58
 ora (ptr),y
 tax
 lda double,x
s830 sta $f997
 ldy #59
 lda (ptr),y
 asl
 ldy #61
 ora (ptr),y
 asl
 ldy #62
 ora (ptr),y
 asl
 ldy #63
 ora (ptr),y
 tax
 lda double,x
s831 sta $f99f
 ldy #64
 lda (ptr),y
 asl
 ldy #65
 ora (ptr),y
 asl
 ldy #66
 ora (ptr),y
 asl
 ldy #68
 ora (ptr),y
 tax
 lda double,x
s832 sta $f9a7
 ldy #69
 lda (ptr),y
 asl
 ldy #70
 ora (ptr),y
 asl
 ldy #71
 ora (ptr),y
 asl
 ldy #72
 ora (ptr),y
 tax
 lda double,x
s833 sta $f9af
 ldy #74
 lda (ptr),y
 asl
 ldy #75
 ora (ptr),y
 asl
 ldy #76
 ora (ptr),y
 asl
 ldy #77
 ora (ptr),y
 tax
 lda double,x
s834 sta $f9b7
 ldy #78
 lda (ptr),y
 asl
 ldy #80
 ora (ptr),y
 asl
 ldy #81
 ora (ptr),y
 asl
 ldy #82
 ora (ptr),y
 tax
 lda double,x
s835 sta $f9bf
 ldy #83
 lda (ptr),y
 asl
 ldy #84
 ora (ptr),y
 asl
 ldy #86
 ora (ptr),y
 asl
 ldy #87
 ora (ptr),y
 tax
 lda double,x
s836 sta $f9c7
 ldy #88
 lda (ptr),y
 asl
 ldy #89
 ora (ptr),y
 asl
 ldy #90
 ora (ptr),y
 asl
 ldy #92
 ora (ptr),y
 tax
 lda double,x
s837 sta $f9cf
 ldy #93
 lda (ptr),y
 asl
 ldy #94
 ora (ptr),y
 asl
 ldy #95
 ora (ptr),y
 asl
 ldy #96
 ora (ptr),y
 tax
 lda double,x
s838 sta $f9d7
 ldy #98
 lda (ptr),y
 asl
 ldy #99
 ora (ptr),y
 asl
 ldy #100
 ora (ptr),y
 asl
 ldy #101
 ora (ptr),y
 tax
 lda double,x
s839 sta $f9df
 ldy #102
 lda (ptr),y
 asl
 ldy #104
 ora (ptr),y
 asl
 ldy #105
 ora (ptr),y
 asl
 ldy #106
 ora (ptr),y
 tax
 lda double,x
s840 sta $f9e7
 ldy #107
 lda (ptr),y
 asl
 ldy #108
 ora (ptr),y
 asl
 ldy #110
 ora (ptr),y
 asl
 ldy #111
 ora (ptr),y
 tax
 lda double,x
s841 sta $f9ef
 ldy #112
 lda (ptr),y
 asl
 ldy #113
 ora (ptr),y
 asl
 ldy #114
 ora (ptr),y
 asl
 ldy #116
 ora (ptr),y
 tax
 lda double,x
s842 sta $f9f7
 ldy #117
 lda (ptr),y
 asl
 ldy #118
 ora (ptr),y
 asl
 ldy #119
 ora (ptr),y
 asl
 ldy #120
 ora (ptr),y
 tax
 lda double,x
s843 sta $f9ff
 ldy #121
 lda (ptr),y
 asl
 ldy #123
 ora (ptr),y
 asl
 ldy #124
 ora (ptr),y
 asl
 ldy #125
 ora (ptr),y
 tax
 lda double,x
s844 sta $fa07
 ldy #126
 lda (ptr),y
 asl
 ldy #127
 ora (ptr),y
 asl
 asl
 tax
 lda double,x
s845 sta $fa0f
 lda head
 sec
 sbc #9
 and #63
 tax
 lda rlo,x
 sta ptr
 lda rhi,x
 sta ptr+1
 ldy #0
 lda (ptr),y
 asl
 ldy #1
 ora (ptr),y
 tax
 lda double,x
s846 sta $fa70
 ldy #3
 lda (ptr),y
 asl
 ldy #4
 ora (ptr),y
 asl
 ldy #5
 ora (ptr),y
 asl
 ldy #6
 ora (ptr),y
 tax
 lda double,x
s847 sta $fa78
 ldy #7
 lda (ptr),y
 asl
 ldy #9
 ora (ptr),y
 asl
 ldy #10
 ora (ptr),y
 asl
 ldy #11
 ora (ptr),y
 tax
 lda double,x
s848 sta $fa80
 ldy #12
 lda (ptr),y
 asl
 ldy #13
 ora (ptr),y
 asl
 ldy #14
 ora (ptr),y
 asl
 ldy #16
 ora (ptr),y
 tax
 lda double,x
s849 sta $fa88
 ldy #17
 lda (ptr),y
 asl
 ldy #18
 ora (ptr),y
 asl
 ldy #19
 ora (ptr),y
 asl
 ldy #20
 ora (ptr),y
 tax
 lda double,x
s850 sta $fa90
 ldy #22
 lda (ptr),y
 asl
 ldy #23
 ora (ptr),y
 asl
 ldy #24
 ora (ptr),y
 asl
 ldy #25
 ora (ptr),y
 tax
 lda double,x
s851 sta $fa98
 ldy #26
 lda (ptr),y
 asl
 ldy #27
 ora (ptr),y
 asl
 ldy #29
 ora (ptr),y
 asl
 ldy #30
 ora (ptr),y
 tax
 lda double,x
s852 sta $faa0
 ldy #31
 lda (ptr),y
 asl
 ldy #32
 ora (ptr),y
 asl
 ldy #33
 ora (ptr),y
 asl
 ldy #35
 ora (ptr),y
 tax
 lda double,x
s853 sta $faa8
 ldy #36
 lda (ptr),y
 asl
 ldy #37
 ora (ptr),y
 asl
 ldy #38
 ora (ptr),y
 asl
 ldy #39
 ora (ptr),y
 tax
 lda double,x
s854 sta $fab0
 ldy #40
 lda (ptr),y
 asl
 ldy #42
 ora (ptr),y
 asl
 ldy #43
 ora (ptr),y
 asl
 ldy #44
 ora (ptr),y
 tax
 lda double,x
s855 sta $fab8
 ldy #45
 lda (ptr),y
 asl
 ldy #46
 ora (ptr),y
 asl
 ldy #48
 ora (ptr),y
 asl
 ldy #49
 ora (ptr),y
 tax
 lda double,x
s856 sta $fac0
 ldy #50
 lda (ptr),y
 asl
 ldy #51
 ora (ptr),y
 asl
 ldy #52
 ora (ptr),y
 asl
 ldy #53
 ora (ptr),y
 tax
 lda double,x
s857 sta $fac8
 ldy #55
 lda (ptr),y
 asl
 ldy #56
 ora (ptr),y
 asl
 ldy #57
 ora (ptr),y
 asl
 ldy #58
 ora (ptr),y
 tax
 lda double,x
s858 sta $fad0
 ldy #59
 lda (ptr),y
 asl
 ldy #61
 ora (ptr),y
 asl
 ldy #62
 ora (ptr),y
 asl
 ldy #63
 ora (ptr),y
 tax
 lda double,x
s859 sta $fad8
 ldy #64
 lda (ptr),y
 asl
 ldy #65
 ora (ptr),y
 asl
 ldy #66
 ora (ptr),y
 asl
 ldy #68
 ora (ptr),y
 tax
 lda double,x
s860 sta $fae0
 ldy #69
 lda (ptr),y
 asl
 ldy #70
 ora (ptr),y
 asl
 ldy #71
 ora (ptr),y
 asl
 ldy #72
 ora (ptr),y
 tax
 lda double,x
s861 sta $fae8
 ldy #74
 lda (ptr),y
 asl
 ldy #75
 ora (ptr),y
 asl
 ldy #76
 ora (ptr),y
 asl
 ldy #77
 ora (ptr),y
 tax
 lda double,x
s862 sta $faf0
 ldy #78
 lda (ptr),y
 asl
 ldy #79
 ora (ptr),y
 asl
 ldy #81
 ora (ptr),y
 asl
 ldy #82
 ora (ptr),y
 tax
 lda double,x
s863 sta $faf8
 ldy #83
 lda (ptr),y
 asl
 ldy #84
 ora (ptr),y
 asl
 ldy #85
 ora (ptr),y
 asl
 ldy #87
 ora (ptr),y
 tax
 lda double,x
s864 sta $fb00
 ldy #88
 lda (ptr),y
 asl
 ldy #89
 ora (ptr),y
 asl
 ldy #90
 ora (ptr),y
 asl
 ldy #91
 ora (ptr),y
 tax
 lda double,x
s865 sta $fb08
 ldy #92
 lda (ptr),y
 asl
 ldy #94
 ora (ptr),y
 asl
 ldy #95
 ora (ptr),y
 asl
 ldy #96
 ora (ptr),y
 tax
 lda double,x
s866 sta $fb10
 ldy #97
 lda (ptr),y
 asl
 ldy #98
 ora (ptr),y
 asl
 ldy #100
 ora (ptr),y
 asl
 ldy #101
 ora (ptr),y
 tax
 lda double,x
s867 sta $fb18
 ldy #102
 lda (ptr),y
 asl
 ldy #103
 ora (ptr),y
 asl
 ldy #104
 ora (ptr),y
 asl
 ldy #105
 ora (ptr),y
 tax
 lda double,x
s868 sta $fb20
 ldy #107
 lda (ptr),y
 asl
 ldy #108
 ora (ptr),y
 asl
 ldy #109
 ora (ptr),y
 asl
 ldy #110
 ora (ptr),y
 tax
 lda double,x
s869 sta $fb28
 ldy #111
 lda (ptr),y
 asl
 ldy #113
 ora (ptr),y
 asl
 ldy #114
 ora (ptr),y
 asl
 ldy #115
 ora (ptr),y
 tax
 lda double,x
s870 sta $fb30
 ldy #116
 lda (ptr),y
 asl
 ldy #117
 ora (ptr),y
 asl
 ldy #118
 ora (ptr),y
 asl
 ldy #120
 ora (ptr),y
 tax
 lda double,x
s871 sta $fb38
 ldy #121
 lda (ptr),y
 asl
 ldy #122
 ora (ptr),y
 asl
 ldy #123
 ora (ptr),y
 asl
 ldy #124
 ora (ptr),y
 tax
 lda double,x
s872 sta $fb40
 ldy #126
 lda (ptr),y
 asl
 ldy #127
 ora (ptr),y
 asl
 asl
 tax
 lda double,x
s873 sta $fb48
 lda head
 sec
 sbc #8
 and #63
 tax
 lda rlo,x
 sta ptr
 lda rhi,x
 sta ptr+1
 ldy #0
 lda (ptr),y
 asl
 ldy #1
 ora (ptr),y
 asl
 ldy #2
 ora (ptr),y
 tax
 lda double,x
s874 sta $fa71
 ldy #3
 lda (ptr),y
 asl
 ldy #5
 ora (ptr),y
 asl
 ldy #6
 ora (ptr),y
 asl
 ldy #7
 ora (ptr),y
 tax
 lda double,x
s875 sta $fa79
 ldy #8
 lda (ptr),y
 asl
 ldy #9
 ora (ptr),y
 asl
 ldy #10
 ora (ptr),y
 asl
 ldy #12
 ora (ptr),y
 tax
 lda double,x
s876 sta $fa81
 ldy #13
 lda (ptr),y
 asl
 ldy #14
 ora (ptr),y
 asl
 ldy #15
 ora (ptr),y
 asl
 ldy #16
 ora (ptr),y
 tax
 lda double,x
s877 sta $fa89
 ldy #17
 lda (ptr),y
 asl
 ldy #19
 ora (ptr),y
 asl
 ldy #20
 ora (ptr),y
 asl
 ldy #21
 ora (ptr),y
 tax
 lda double,x
s878 sta $fa91
 ldy #22
 lda (ptr),y
 asl
 ldy #23
 ora (ptr),y
 asl
 ldy #24
 ora (ptr),y
 asl
 ldy #26
 ora (ptr),y
 tax
 lda double,x
s879 sta $fa99
 ldy #27
 lda (ptr),y
 asl
 ldy #28
 ora (ptr),y
 asl
 ldy #29
 ora (ptr),y
 asl
 ldy #30
 ora (ptr),y
 tax
 lda double,x
s880 sta $faa1
 ldy #31
 lda (ptr),y
 asl
 ldy #33
 ora (ptr),y
 asl
 ldy #34
 ora (ptr),y
 asl
 ldy #35
 ora (ptr),y
 tax
 lda double,x
s881 sta $faa9
 ldy #36
 lda (ptr),y
 asl
 ldy #37
 ora (ptr),y
 asl
 ldy #38
 ora (ptr),y
 asl
 ldy #40
 ora (ptr),y
 tax
 lda double,x
s882 sta $fab1
 ldy #41
 lda (ptr),y
 asl
 ldy #42
 ora (ptr),y
 asl
 ldy #43
 ora (ptr),y
 asl
 ldy #44
 ora (ptr),y
 tax
 lda double,x
s883 sta $fab9
 ldy #45
 lda (ptr),y
 asl
 ldy #47
 ora (ptr),y
 asl
 ldy #48
 ora (ptr),y
 asl
 ldy #49
 ora (ptr),y
 tax
 lda double,x
s884 sta $fac1
 ldy #50
 lda (ptr),y
 asl
 ldy #51
 ora (ptr),y
 asl
 ldy #52
 ora (ptr),y
 asl
 ldy #54
 ora (ptr),y
 tax
 lda double,x
s885 sta $fac9
 ldy #55
 lda (ptr),y
 asl
 ldy #56
 ora (ptr),y
 asl
 ldy #57
 ora (ptr),y
 asl
 ldy #58
 ora (ptr),y
 tax
 lda double,x
s886 sta $fad1
 ldy #59
 lda (ptr),y
 asl
 ldy #61
 ora (ptr),y
 asl
 ldy #62
 ora (ptr),y
 asl
 ldy #63
 ora (ptr),y
 tax
 lda double,x
s887 sta $fad9
 ldy #64
 lda (ptr),y
 asl
 ldy #65
 ora (ptr),y
 asl
 ldy #66
 ora (ptr),y
 asl
 ldy #68
 ora (ptr),y
 tax
 lda double,x
s888 sta $fae1
 ldy #69
 lda (ptr),y
 asl
 ldy #70
 ora (ptr),y
 asl
 ldy #71
 ora (ptr),y
 asl
 ldy #72
 ora (ptr),y
 tax
 lda double,x
s889 sta $fae9
 ldy #73
 lda (ptr),y
 asl
 ldy #75
 ora (ptr),y
 asl
 ldy #76
 ora (ptr),y
 asl
 ldy #77
 ora (ptr),y
 tax
 lda double,x
s890 sta $faf1
 ldy #78
 lda (ptr),y
 asl
 ldy #79
 ora (ptr),y
 asl
 ldy #80
 ora (ptr),y
 asl
 ldy #82
 ora (ptr),y
 tax
 lda double,x
s891 sta $faf9
 ldy #83
 lda (ptr),y
 asl
 ldy #84
 ora (ptr),y
 asl
 ldy #85
 ora (ptr),y
 asl
 ldy #86
 ora (ptr),y
 tax
 lda double,x
s892 sta $fb01
 ldy #87
 lda (ptr),y
 asl
 ldy #89
 ora (ptr),y
 asl
 ldy #90
 ora (ptr),y
 asl
 ldy #91
 ora (ptr),y
 tax
 lda double,x
s893 sta $fb09
 ldy #92
 lda (ptr),y
 asl
 ldy #93
 ora (ptr),y
 asl
 ldy #94
 ora (ptr),y
 asl
 ldy #96
 ora (ptr),y
 tax
 lda double,x
s894 sta $fb11
 ldy #97
 lda (ptr),y
 asl
 ldy #98
 ora (ptr),y
 asl
 ldy #99
 ora (ptr),y
 asl
 ldy #100
 ora (ptr),y
 tax
 lda double,x
s895 sta $fb19
 ldy #101
 lda (ptr),y
 asl
 ldy #103
 ora (ptr),y
 asl
 ldy #104
 ora (ptr),y
 asl
 ldy #105
 ora (ptr),y
 tax
 lda double,x
s896 sta $fb21
 ldy #106
 lda (ptr),y
 asl
 ldy #107
 ora (ptr),y
 asl
 ldy #108
 ora (ptr),y
 asl
 ldy #110
 ora (ptr),y
 tax
 lda double,x
s897 sta $fb29
 ldy #111
 lda (ptr),y
 asl
 ldy #112
 ora (ptr),y
 asl
 ldy #113
 ora (ptr),y
 asl
 ldy #114
 ora (ptr),y
 tax
 lda double,x
s898 sta $fb31
 ldy #115
 lda (ptr),y
 asl
 ldy #117
 ora (ptr),y
 asl
 ldy #118
 ora (ptr),y
 asl
 ldy #119
 ora (ptr),y
 tax
 lda double,x
s899 sta $fb39
 ldy #120
 lda (ptr),y
 asl
 ldy #121
 ora (ptr),y
 asl
 ldy #122
 ora (ptr),y
 asl
 ldy #124
 ora (ptr),y
 tax
 lda double,x
s900 sta $fb41
 ldy #125
 lda (ptr),y
 asl
 ldy #126
 ora (ptr),y
 asl
 ldy #127
 ora (ptr),y
 asl
 tax
 lda double,x
s901 sta $fb49
 ldy #1
 lda (ptr),y
 asl
 ldy #2
 ora (ptr),y
 asl
 ldy #3
 ora (ptr),y
 tax
 lda double,x
s902 sta $fa72
 ldy #4
 lda (ptr),y
 asl
 ldy #5
 ora (ptr),y
 asl
 ldy #6
 ora (ptr),y
 asl
 ldy #8
 ora (ptr),y
 tax
 lda double,x
s903 sta $fa7a
 ldy #9
 lda (ptr),y
 asl
 ldy #10
 ora (ptr),y
 asl
 ldy #11
 ora (ptr),y
 asl
 ldy #12
 ora (ptr),y
 tax
 lda double,x
s904 sta $fa82
 ldy #13
 lda (ptr),y
 asl
 ldy #14
 ora (ptr),y
 asl
 ldy #16
 ora (ptr),y
 asl
 ldy #17
 ora (ptr),y
 tax
 lda double,x
s905 sta $fa8a
 ldy #18
 lda (ptr),y
 asl
 ldy #19
 ora (ptr),y
 asl
 ldy #20
 ora (ptr),y
 asl
 ldy #21
 ora (ptr),y
 tax
 lda double,x
s906 sta $fa92
 ldy #23
 lda (ptr),y
 asl
 ldy #24
 ora (ptr),y
 asl
 ldy #25
 ora (ptr),y
 asl
 ldy #26
 ora (ptr),y
 tax
 lda double,x
s907 sta $fa9a
 ldy #27
 lda (ptr),y
 asl
 ldy #28
 ora (ptr),y
 asl
 ldy #29
 ora (ptr),y
 asl
 ldy #31
 ora (ptr),y
 tax
 lda double,x
s908 sta $faa2
 ldy #32
 lda (ptr),y
 asl
 ldy #33
 ora (ptr),y
 asl
 ldy #34
 ora (ptr),y
 asl
 ldy #35
 ora (ptr),y
 tax
 lda double,x
s909 sta $faaa
 ldy #36
 lda (ptr),y
 asl
 ldy #38
 ora (ptr),y
 asl
 ldy #39
 ora (ptr),y
 asl
 ldy #40
 ora (ptr),y
 tax
 lda double,x
s910 sta $fab2
 ldy #41
 lda (ptr),y
 asl
 ldy #42
 ora (ptr),y
 asl
 ldy #43
 ora (ptr),y
 asl
 ldy #44
 ora (ptr),y
 tax
 lda double,x
s911 sta $faba
 ldy #46
 lda (ptr),y
 asl
 ldy #47
 ora (ptr),y
 asl
 ldy #48
 ora (ptr),y
 asl
 ldy #49
 ora (ptr),y
 tax
 lda double,x
s912 sta $fac2
 ldy #50
 lda (ptr),y
 asl
 ldy #51
 ora (ptr),y
 asl
 ldy #53
 ora (ptr),y
 asl
 ldy #54
 ora (ptr),y
 tax
 lda double,x
s913 sta $faca
 ldy #55
 lda (ptr),y
 asl
 ldy #56
 ora (ptr),y
 asl
 ldy #57
 ora (ptr),y
 asl
 ldy #58
 ora (ptr),y
 tax
 lda double,x
s914 sta $fad2
 ldy #59
 lda (ptr),y
 asl
 ldy #61
 ora (ptr),y
 asl
 ldy #62
 ora (ptr),y
 asl
 ldy #63
 ora (ptr),y
 tax
 lda double,x
s915 sta $fada
 ldy #64
 lda (ptr),y
 asl
 ldy #65
 ora (ptr),y
 asl
 ldy #66
 ora (ptr),y
 asl
 ldy #68
 ora (ptr),y
 tax
 lda double,x
s916 sta $fae2
 ldy #69
 lda (ptr),y
 asl
 ldy #70
 ora (ptr),y
 asl
 ldy #71
 ora (ptr),y
 asl
 ldy #72
 ora (ptr),y
 tax
 lda double,x
s917 sta $faea
 ldy #73
 lda (ptr),y
 asl
 ldy #74
 ora (ptr),y
 asl
 ldy #76
 ora (ptr),y
 asl
 ldy #77
 ora (ptr),y
 tax
 lda double,x
s918 sta $faf2
 ldy #78
 lda (ptr),y
 asl
 ldy #79
 ora (ptr),y
 asl
 ldy #80
 ora (ptr),y
 asl
 ldy #81
 ora (ptr),y
 tax
 lda double,x
s919 sta $fafa
 ldy #83
 lda (ptr),y
 asl
 ldy #84
 ora (ptr),y
 asl
 ldy #85
 ora (ptr),y
 asl
 ldy #86
 ora (ptr),y
 tax
 lda double,x
s920 sta $fb02
 ldy #87
 lda (ptr),y
 asl
 ldy #88
 ora (ptr),y
 asl
 ldy #89
 ora (ptr),y
 asl
 ldy #91
 ora (ptr),y
 tax
 lda double,x
s921 sta $fb0a
 ldy #92
 lda (ptr),y
 asl
 ldy #93
 ora (ptr),y
 asl
 ldy #94
 ora (ptr),y
 asl
 ldy #95
 ora (ptr),y
 tax
 lda double,x
s922 sta $fb12
 ldy #96
 lda (ptr),y
 asl
 ldy #98
 ora (ptr),y
 asl
 ldy #99
 ora (ptr),y
 asl
 ldy #100
 ora (ptr),y
 tax
 lda double,x
s923 sta $fb1a
 ldy #101
 lda (ptr),y
 asl
 ldy #102
 ora (ptr),y
 asl
 ldy #103
 ora (ptr),y
 asl
 ldy #104
 ora (ptr),y
 tax
 lda double,x
s924 sta $fb22
 ldy #106
 lda (ptr),y
 asl
 ldy #107
 ora (ptr),y
 asl
 ldy #108
 ora (ptr),y
 asl
 ldy #109
 ora (ptr),y
 tax
 lda double,x
s925 sta $fb2a
 ldy #110
 lda (ptr),y
 asl
 ldy #111
 ora (ptr),y
 asl
 ldy #113
 ora (ptr),y
 asl
 ldy #114
 ora (ptr),y
 tax
 lda double,x
s926 sta $fb32
 ldy #115
 lda (ptr),y
 asl
 ldy #116
 ora (ptr),y
 asl
 ldy #117
 ora (ptr),y
 asl
 ldy #118
 ora (ptr),y
 tax
 lda double,x
s927 sta $fb3a
 ldy #119
 lda (ptr),y
 asl
 ldy #121
 ora (ptr),y
 asl
 ldy #122
 ora (ptr),y
 asl
 ldy #123
 ora (ptr),y
 tax
 lda double,x
s928 sta $fb42
 ldy #124
 lda (ptr),y
 asl
 ldy #125
 ora (ptr),y
 asl
 ldy #126
 ora (ptr),y
 asl
 tax
 lda double,x
s929 sta $fb4a
 lda head
 sec
 sbc #7
 and #63
 tax
 lda rlo,x
 sta ptr
 lda rhi,x
 sta ptr+1
 ldy #0
 lda (ptr),y
 asl
 ldy #1
 ora (ptr),y
 asl
 ldy #3
 ora (ptr),y
 asl
 ldy #4
 ora (ptr),y
 tax
 lda double,x
s930 sta $fa73
 ldy #5
 lda (ptr),y
 asl
 ldy #6
 ora (ptr),y
 asl
 ldy #7
 ora (ptr),y
 asl
 ldy #8
 ora (ptr),y
 tax
 lda double,x
s931 sta $fa7b
 ldy #9
 lda (ptr),y
 asl
 ldy #10
 ora (ptr),y
 asl
 ldy #12
 ora (ptr),y
 asl
 ldy #13
 ora (ptr),y
 tax
 lda double,x
s932 sta $fa83
 ldy #14
 lda (ptr),y
 asl
 ldy #15
 ora (ptr),y
 asl
 ldy #16
 ora (ptr),y
 asl
 ldy #17
 ora (ptr),y
 tax
 lda double,x
s933 sta $fa8b
 ldy #18
 lda (ptr),y
 asl
 ldy #20
 ora (ptr),y
 asl
 ldy #21
 ora (ptr),y
 asl
 ldy #22
 ora (ptr),y
 tax
 lda double,x
s934 sta $fa93
 ldy #23
 lda (ptr),y
 asl
 ldy #24
 ora (ptr),y
 asl
 ldy #25
 ora (ptr),y
 asl
 ldy #26
 ora (ptr),y
 tax
 lda double,x
s935 sta $fa9b
 ldy #28
 lda (ptr),y
 asl
 ldy #29
 ora (ptr),y
 asl
 ldy #30
 ora (ptr),y
 asl
 ldy #31
 ora (ptr),y
 tax
 lda double,x
s936 sta $faa3
 ldy #32
 lda (ptr),y
 asl
 ldy #33
 ora (ptr),y
 asl
 ldy #34
 ora (ptr),y
 asl
 ldy #36
 ora (ptr),y
 tax
 lda double,x
s937 sta $faab
 ldy #37
 lda (ptr),y
 asl
 ldy #38
 ora (ptr),y
 asl
 ldy #39
 ora (ptr),y
 asl
 ldy #40
 ora (ptr),y
 tax
 lda double,x
s938 sta $fab3
 ldy #41
 lda (ptr),y
 asl
 ldy #42
 ora (ptr),y
 asl
 ldy #44
 ora (ptr),y
 asl
 ldy #45
 ora (ptr),y
 tax
 lda double,x
s939 sta $fabb
 ldy #46
 lda (ptr),y
 asl
 ldy #47
 ora (ptr),y
 asl
 ldy #48
 ora (ptr),y
 asl
 ldy #49
 ora (ptr),y
 tax
 lda double,x
s940 sta $fac3
 ldy #50
 lda (ptr),y
 asl
 ldy #52
 ora (ptr),y
 asl
 ldy #53
 ora (ptr),y
 asl
 ldy #54
 ora (ptr),y
 tax
 lda double,x
s941 sta $facb
 ldy #55
 lda (ptr),y
 asl
 ldy #56
 ora (ptr),y
 asl
 ldy #57
 ora (ptr),y
 asl
 ldy #58
 ora (ptr),y
 tax
 lda double,x
s942 sta $fad3
 ldy #60
 lda (ptr),y
 asl
 ldy #61
 ora (ptr),y
 asl
 ldy #62
 ora (ptr),y
 asl
 ldy #63
 ora (ptr),y
 tax
 lda double,x
s943 sta $fadb
 ldy #64
 lda (ptr),y
 asl
 ldy #65
 ora (ptr),y
 asl
 ldy #66
 ora (ptr),y
 asl
 ldy #67
 ora (ptr),y
 tax
 lda double,x
s944 sta $fae3
 ldy #69
 lda (ptr),y
 asl
 ldy #70
 ora (ptr),y
 asl
 ldy #71
 ora (ptr),y
 asl
 ldy #72
 ora (ptr),y
 tax
 lda double,x
s945 sta $faeb
 ldy #73
 lda (ptr),y
 asl
 ldy #74
 ora (ptr),y
 asl
 ldy #75
 ora (ptr),y
 asl
 ldy #77
 ora (ptr),y
 tax
 lda double,x
s946 sta $faf3
 ldy #78
 lda (ptr),y
 asl
 ldy #79
 ora (ptr),y
 asl
 ldy #80
 ora (ptr),y
 asl
 ldy #81
 ora (ptr),y
 tax
 lda double,x
s947 sta $fafb
 ldy #82
 lda (ptr),y
 asl
 ldy #83
 ora (ptr),y
 asl
 ldy #85
 ora (ptr),y
 asl
 ldy #86
 ora (ptr),y
 tax
 lda double,x
s948 sta $fb03
 ldy #87
 lda (ptr),y
 asl
 ldy #88
 ora (ptr),y
 asl
 ldy #89
 ora (ptr),y
 asl
 ldy #90
 ora (ptr),y
 tax
 lda double,x
s949 sta $fb0b
 ldy #91
 lda (ptr),y
 asl
 ldy #93
 ora (ptr),y
 asl
 ldy #94
 ora (ptr),y
 asl
 ldy #95
 ora (ptr),y
 tax
 lda double,x
s950 sta $fb13
 ldy #96
 lda (ptr),y
 asl
 ldy #97
 ora (ptr),y
 asl
 ldy #98
 ora (ptr),y
 asl
 ldy #99
 ora (ptr),y
 tax
 lda double,x
s951 sta $fb1b
 ldy #101
 lda (ptr),y
 asl
 ldy #102
 ora (ptr),y
 asl
 ldy #103
 ora (ptr),y
 asl
 ldy #104
 ora (ptr),y
 tax
 lda double,x
s952 sta $fb23
 ldy #105
 lda (ptr),y
 asl
 ldy #106
 ora (ptr),y
 asl
 ldy #107
 ora (ptr),y
 asl
 ldy #109
 ora (ptr),y
 tax
 lda double,x
s953 sta $fb2b
 ldy #110
 lda (ptr),y
 asl
 ldy #111
 ora (ptr),y
 asl
 ldy #112
 ora (ptr),y
 asl
 ldy #113
 ora (ptr),y
 tax
 lda double,x
s954 sta $fb33
 ldy #114
 lda (ptr),y
 asl
 ldy #115
 ora (ptr),y
 asl
 ldy #117
 ora (ptr),y
 asl
 ldy #118
 ora (ptr),y
 tax
 lda double,x
s955 sta $fb3b
 ldy #119
 lda (ptr),y
 asl
 ldy #120
 ora (ptr),y
 asl
 ldy #121
 ora (ptr),y
 asl
 ldy #122
 ora (ptr),y
 tax
 lda double,x
s956 sta $fb43
 ldy #123
 lda (ptr),y
 asl
 ldy #124
 ora (ptr),y
 asl
 ldy #126
 ora (ptr),y
 asl
 ldy #127
 ora (ptr),y
 tax
 lda double,x
s957 sta $fb4b
 lda head
 sec
 sbc #6
 and #63
 tax
 lda rlo,x
 sta ptr
 lda rhi,x
 sta ptr+1
 ldy #0
 lda (ptr),y
 tax
 lda double,x
s958 sta $fa6c
 ldy #1
 lda (ptr),y
 asl
 ldy #2
 ora (ptr),y
 asl
 ldy #3
 ora (ptr),y
 asl
 ldy #4
 ora (ptr),y
 tax
 lda double,x
s959 sta $fa74
 ldy #5
 lda (ptr),y
 asl
 ldy #7
 ora (ptr),y
 asl
 ldy #8
 ora (ptr),y
 asl
 ldy #9
 ora (ptr),y
 tax
 lda double,x
s960 sta $fa7c
 ldy #10
 lda (ptr),y
 asl
 ldy #11
 ora (ptr),y
 asl
 ldy #12
 ora (ptr),y
 asl
 ldy #13
 ora (ptr),y
 tax
 lda double,x
s961 sta $fa84
 ldy #14
 lda (ptr),y
 asl
 ldy #16
 ora (ptr),y
 asl
 ldy #17
 ora (ptr),y
 asl
 ldy #18
 ora (ptr),y
 tax
 lda double,x
s962 sta $fa8c
 ldy #19
 lda (ptr),y
 asl
 ldy #20
 ora (ptr),y
 asl
 ldy #21
 ora (ptr),y
 asl
 ldy #22
 ora (ptr),y
 tax
 lda double,x
s963 sta $fa94
 ldy #24
 lda (ptr),y
 asl
 ldy #25
 ora (ptr),y
 asl
 ldy #26
 ora (ptr),y
 asl
 ldy #27
 ora (ptr),y
 tax
 lda double,x
s964 sta $fa9c
 ldy #28
 lda (ptr),y
 asl
 ldy #29
 ora (ptr),y
 asl
 ldy #30
 ora (ptr),y
 asl
 ldy #31
 ora (ptr),y
 tax
 lda double,x
s965 sta $faa4
 ldy #33
 lda (ptr),y
 asl
 ldy #34
 ora (ptr),y
 asl
 ldy #35
 ora (ptr),y
 asl
 ldy #36
 ora (ptr),y
 tax
 lda double,x
s966 sta $faac
 ldy #37
 lda (ptr),y
 asl
 ldy #38
 ora (ptr),y
 asl
 ldy #39
 ora (ptr),y
 asl
 ldy #40
 ora (ptr),y
 tax
 lda double,x
s967 sta $fab4
 ldy #42
 lda (ptr),y
 asl
 ldy #43
 ora (ptr),y
 asl
 ldy #44
 ora (ptr),y
 asl
 ldy #45
 ora (ptr),y
 tax
 lda double,x
s968 sta $fabc
 ldy #46
 lda (ptr),y
 asl
 ldy #47
 ora (ptr),y
 asl
 ldy #48
 ora (ptr),y
 asl
 ldy #49
 ora (ptr),y
 tax
 lda double,x
s969 sta $fac4
 ldy #51
 lda (ptr),y
 asl
 ldy #52
 ora (ptr),y
 asl
 ldy #53
 ora (ptr),y
 asl
 ldy #54
 ora (ptr),y
 tax
 lda double,x
s970 sta $facc
 ldy #55
 lda (ptr),y
 asl
 ldy #56
 ora (ptr),y
 asl
 ldy #57
 ora (ptr),y
 asl
 ldy #58
 ora (ptr),y
 tax
 lda double,x
s971 sta $fad4
 ldy #60
 lda (ptr),y
 asl
 ldy #61
 ora (ptr),y
 asl
 ldy #62
 ora (ptr),y
 asl
 ldy #63
 ora (ptr),y
 tax
 lda double,x
s972 sta $fadc
 ldy #64
 lda (ptr),y
 asl
 ldy #65
 ora (ptr),y
 asl
 ldy #66
 ora (ptr),y
 asl
 ldy #67
 ora (ptr),y
 tax
 lda double,x
s973 sta $fae4
 ldy #69
 lda (ptr),y
 asl
 ldy #70
 ora (ptr),y
 asl
 ldy #71
 ora (ptr),y
 asl
 ldy #72
 ora (ptr),y
 tax
 lda double,x
s974 sta $faec
 ldy #73
 lda (ptr),y
 asl
 ldy #74
 ora (ptr),y
 asl
 ldy #75
 ora (ptr),y
 asl
 ldy #76
 ora (ptr),y
 tax
 lda double,x
s975 sta $faf4
 ldy #78
 lda (ptr),y
 asl
 ldy #79
 ora (ptr),y
 asl
 ldy #80
 ora (ptr),y
 asl
 ldy #81
 ora (ptr),y
 tax
 lda double,x
s976 sta $fafc
 ldy #82
 lda (ptr),y
 asl
 ldy #83
 ora (ptr),y
 asl
 ldy #84
 ora (ptr),y
 asl
 ldy #85
 ora (ptr),y
 tax
 lda double,x
s977 sta $fb04
 ldy #87
 lda (ptr),y
 asl
 ldy #88
 ora (ptr),y
 asl
 ldy #89
 ora (ptr),y
 asl
 ldy #90
 ora (ptr),y
 tax
 lda double,x
s978 sta $fb0c
 ldy #91
 lda (ptr),y
 asl
 ldy #92
 ora (ptr),y
 asl
 ldy #93
 ora (ptr),y
 asl
 ldy #94
 ora (ptr),y
 tax
 lda double,x
s979 sta $fb14
 ldy #96
 lda (ptr),y
 asl
 ldy #97
 ora (ptr),y
 asl
 ldy #98
 ora (ptr),y
 asl
 ldy #99
 ora (ptr),y
 tax
 lda double,x
s980 sta $fb1c
 ldy #100
 lda (ptr),y
 asl
 ldy #101
 ora (ptr),y
 asl
 ldy #102
 ora (ptr),y
 asl
 ldy #104
 ora (ptr),y
 tax
 lda double,x
s981 sta $fb24
 ldy #105
 lda (ptr),y
 asl
 ldy #106
 ora (ptr),y
 asl
 ldy #107
 ora (ptr),y
 asl
 ldy #108
 ora (ptr),y
 tax
 lda double,x
s982 sta $fb2c
 ldy #109
 lda (ptr),y
 asl
 ldy #110
 ora (ptr),y
 asl
 ldy #111
 ora (ptr),y
 asl
 ldy #113
 ora (ptr),y
 tax
 lda double,x
s983 sta $fb34
 ldy #114
 lda (ptr),y
 asl
 ldy #115
 ora (ptr),y
 asl
 ldy #116
 ora (ptr),y
 asl
 ldy #117
 ora (ptr),y
 tax
 lda double,x
s984 sta $fb3c
 ldy #118
 lda (ptr),y
 asl
 ldy #119
 ora (ptr),y
 asl
 ldy #120
 ora (ptr),y
 asl
 ldy #122
 ora (ptr),y
 tax
 lda double,x
s985 sta $fb44
 ldy #123
 lda (ptr),y
 asl
 ldy #124
 ora (ptr),y
 asl
 ldy #125
 ora (ptr),y
 asl
 ldy #126
 ora (ptr),y
 tax
 lda double,x
s986 sta $fb4c
 ldy #127
 lda (ptr),y
 asl
 asl
 asl
 tax
 lda double,x
s987 sta $fb54
 ldy #1
 lda (ptr),y
 tax
 lda double,x
s988 sta $fa6d
 ldy #2
 lda (ptr),y
 asl
 ldy #3
 ora (ptr),y
 asl
 ldy #4
 ora (ptr),y
 asl
 ldy #5
 ora (ptr),y
 tax
 lda double,x
s989 sta $fa75
 ldy #6
 lda (ptr),y
 asl
 ldy #7
 ora (ptr),y
 asl
 ldy #8
 ora (ptr),y
 asl
 ldy #9
 ora (ptr),y
 tax
 lda double,x
s990 sta $fa7d
 ldy #11
 lda (ptr),y
 asl
 ldy #12
 ora (ptr),y
 asl
 ldy #13
 ora (ptr),y
 asl
 ldy #14
 ora (ptr),y
 tax
 lda double,x
s991 sta $fa85
 ldy #15
 lda (ptr),y
 asl
 ldy #16
 ora (ptr),y
 asl
 ldy #17
 ora (ptr),y
 asl
 ldy #18
 ora (ptr),y
 tax
 lda double,x
s992 sta $fa8d
 ldy #20
 lda (ptr),y
 asl
 ldy #21
 ora (ptr),y
 asl
 ldy #22
 ora (ptr),y
 asl
 ldy #23
 ora (ptr),y
 tax
 lda double,x
s993 sta $fa95
 ldy #24
 lda (ptr),y
 asl
 ldy #25
 ora (ptr),y
 asl
 ldy #26
 ora (ptr),y
 asl
 ldy #27
 ora (ptr),y
 tax
 lda double,x
s994 sta $fa9d
 ldy #28
 lda (ptr),y
 asl
 ldy #30
 ora (ptr),y
 asl
 ldy #31
 ora (ptr),y
 asl
 ldy #32
 ora (ptr),y
 tax
 lda double,x
s995 sta $faa5
 ldy #33
 lda (ptr),y
 asl
 ldy #34
 ora (ptr),y
 asl
 ldy #35
 ora (ptr),y
 asl
 ldy #36
 ora (ptr),y
 tax
 lda double,x
s996 sta $faad
 ldy #37
 lda (ptr),y
 asl
 ldy #38
 ora (ptr),y
 asl
 ldy #40
 ora (ptr),y
 asl
 ldy #41
 ora (ptr),y
 tax
 lda double,x
s997 sta $fab5
 ldy #42
 lda (ptr),y
 asl
 ldy #43
 ora (ptr),y
 asl
 ldy #44
 ora (ptr),y
 asl
 ldy #45
 ora (ptr),y
 tax
 lda double,x
s998 sta $fabd
 ldy #46
 lda (ptr),y
 asl
 ldy #47
 ora (ptr),y
 asl
 ldy #48
 ora (ptr),y
 asl
 ldy #50
 ora (ptr),y
 tax
 lda double,x
s999 sta $fac5
 ldy #51
 lda (ptr),y
 asl
 ldy #52
 ora (ptr),y
 asl
 ldy #53
 ora (ptr),y
 asl
 ldy #54
 ora (ptr),y
 tax
 lda double,x
s1000 sta $facd
 ldy #55
 lda (ptr),y
 asl
 ldy #56
 ora (ptr),y
 asl
 ldy #57
 ora (ptr),y
 asl
 ldy #58
 ora (ptr),y
 tax
 lda double,x
s1001 sta $fad5
 ldy #60
 lda (ptr),y
 asl
 ldy #61
 ora (ptr),y
 asl
 ldy #62
 ora (ptr),y
 asl
 ldy #63
 ora (ptr),y
 tax
 lda double,x
s1002 sta $fadd
 ldy #64
 lda (ptr),y
 asl
 ldy #65
 ora (ptr),y
 asl
 ldy #66
 ora (ptr),y
 asl
 ldy #67
 ora (ptr),y
 tax
 lda double,x
s1003 sta $fae5
 ldy #69
 lda (ptr),y
 asl
 ldy #70
 ora (ptr),y
 asl
 ldy #71
 ora (ptr),y
 asl
 ldy #72
 ora (ptr),y
 tax
 lda double,x
s1004 sta $faed
 ldy #73
 lda (ptr),y
 asl
 ldy #74
 ora (ptr),y
 asl
 ldy #75
 ora (ptr),y
 asl
 ldy #76
 ora (ptr),y
 tax
 lda double,x
s1005 sta $faf5
 ldy #77
 lda (ptr),y
 asl
 ldy #79
 ora (ptr),y
 asl
 ldy #80
 ora (ptr),y
 asl
 ldy #81
 ora (ptr),y
 tax
 lda double,x
s1006 sta $fafd
 ldy #82
 lda (ptr),y
 asl
 ldy #83
 ora (ptr),y
 asl
 ldy #84
 ora (ptr),y
 asl
 ldy #85
 ora (ptr),y
 tax
 lda double,x
s1007 sta $fb05
 ldy #86
 lda (ptr),y
 asl
 ldy #87
 ora (ptr),y
 asl
 ldy #89
 ora (ptr),y
 asl
 ldy #90
 ora (ptr),y
 tax
 lda double,x
s1008 sta $fb0d
 ldy #91
 lda (ptr),y
 asl
 ldy #92
 ora (ptr),y
 asl
 ldy #93
 ora (ptr),y
 asl
 ldy #94
 ora (ptr),y
 tax
 lda double,x
s1009 sta $fb15
 ldy #95
 lda (ptr),y
 asl
 ldy #96
 ora (ptr),y
 asl
 ldy #97
 ora (ptr),y
 asl
 ldy #99
 ora (ptr),y
 tax
 lda double,x
s1010 sta $fb1d
 ldy #100
 lda (ptr),y
 asl
 ldy #101
 ora (ptr),y
 asl
 ldy #102
 ora (ptr),y
 asl
 ldy #103
 ora (ptr),y
 tax
 lda double,x
s1011 sta $fb25
 ldy #104
 lda (ptr),y
 asl
 ldy #105
 ora (ptr),y
 asl
 ldy #106
 ora (ptr),y
 asl
 ldy #108
 ora (ptr),y
 tax
 lda double,x
s1012 sta $fb2d
 ldy #109
 lda (ptr),y
 asl
 ldy #110
 ora (ptr),y
 asl
 ldy #111
 ora (ptr),y
 asl
 ldy #112
 ora (ptr),y
 tax
 lda double,x
s1013 sta $fb35
 ldy #113
 lda (ptr),y
 asl
 ldy #114
 ora (ptr),y
 asl
 ldy #115
 ora (ptr),y
 asl
 ldy #116
 ora (ptr),y
 tax
 lda double,x
s1014 sta $fb3d
 ldy #118
 lda (ptr),y
 asl
 ldy #119
 ora (ptr),y
 asl
 ldy #120
 ora (ptr),y
 asl
 ldy #121
 ora (ptr),y
 tax
 lda double,x
s1015 sta $fb45
 ldy #122
 lda (ptr),y
 asl
 ldy #123
 ora (ptr),y
 asl
 ldy #124
 ora (ptr),y
 asl
 ldy #125
 ora (ptr),y
 tax
 lda double,x
s1016 sta $fb4d
 ldy #126
 lda (ptr),y
 asl
 asl
 asl
 tax
 lda double,x
s1017 sta $fb55
 lda head
 sec
 sbc #5
 and #63
 tax
 lda rlo,x
 sta ptr
 lda rhi,x
 sta ptr+1
 ldy #0
 lda (ptr),y
 asl
 ldy #1
 ora (ptr),y
 tax
 lda double,x
s1018 sta $fa6e
 ldy #2
 lda (ptr),y
 asl
 ldy #3
 ora (ptr),y
 asl
 ldy #5
 ora (ptr),y
 asl
 ldy #6
 ora (ptr),y
 tax
 lda double,x
s1019 sta $fa76
 ldy #7
 lda (ptr),y
 asl
 ldy #8
 ora (ptr),y
 asl
 ldy #9
 ora (ptr),y
 asl
 ldy #10
 ora (ptr),y
 tax
 lda double,x
s1020 sta $fa7e
 ldy #11
 lda (ptr),y
 asl
 ldy #12
 ora (ptr),y
 asl
 ldy #13
 ora (ptr),y
 asl
 ldy #14
 ora (ptr),y
 tax
 lda double,x
s1021 sta $fa86
 ldy #16
 lda (ptr),y
 asl
 ldy #17
 ora (ptr),y
 asl
 ldy #18
 ora (ptr),y
 asl
 ldy #19
 ora (ptr),y
 tax
 lda double,x
s1022 sta $fa8e
 ldy #20
 lda (ptr),y
 asl
 ldy #21
 ora (ptr),y
 asl
 ldy #22
 ora (ptr),y
 asl
 ldy #23
 ora (ptr),y
 tax
 lda double,x
s1023 sta $fa96
 ldy #24
 lda (ptr),y
 asl
 ldy #26
 ora (ptr),y
 asl
 ldy #27
 ora (ptr),y
 asl
 ldy #28
 ora (ptr),y
 tax
 lda double,x
s1024 sta $fa9e
 ldy #29
 lda (ptr),y
 asl
 ldy #30
 ora (ptr),y
 asl
 ldy #31
 ora (ptr),y
 asl
 ldy #32
 ora (ptr),y
 tax
 lda double,x
s1025 sta $faa6
 ldy #33
 lda (ptr),y
 asl
 ldy #34
 ora (ptr),y
 asl
 ldy #35
 ora (ptr),y
 asl
 ldy #37
 ora (ptr),y
 tax
 lda double,x
s1026 sta $faae
 ldy #38
 lda (ptr),y
 asl
 ldy #39
 ora (ptr),y
 asl
 ldy #40
 ora (ptr),y
 asl
 ldy #41
 ora (ptr),y
 tax
 lda double,x
s1027 sta $fab6
 ldy #42
 lda (ptr),y
 asl
 ldy #43
 ora (ptr),y
 asl
 ldy #44
 ora (ptr),y
 asl
 ldy #45
 ora (ptr),y
 tax
 lda double,x
s1028 sta $fabe
 ldy #46
 lda (ptr),y
 asl
 ldy #48
 ora (ptr),y
 asl
 ldy #49
 ora (ptr),y
 asl
 ldy #50
 ora (ptr),y
 tax
 lda double,x
s1029 sta $fac6
 ldy #51
 lda (ptr),y
 asl
 ldy #52
 ora (ptr),y
 asl
 ldy #53
 ora (ptr),y
 asl
 ldy #54
 ora (ptr),y
 tax
 lda double,x
s1030 sta $face
 ldy #55
 lda (ptr),y
 asl
 ldy #56
 ora (ptr),y
 asl
 ldy #57
 ora (ptr),y
 asl
 ldy #59
 ora (ptr),y
 tax
 lda double,x
s1031 sta $fad6
 ldy #60
 lda (ptr),y
 asl
 ldy #61
 ora (ptr),y
 asl
 ldy #62
 ora (ptr),y
 asl
 ldy #63
 ora (ptr),y
 tax
 lda double,x
s1032 sta $fade
 ldy #64
 lda (ptr),y
 asl
 ldy #65
 ora (ptr),y
 asl
 ldy #66
 ora (ptr),y
 asl
 ldy #67
 ora (ptr),y
 tax
 lda double,x
s1033 sta $fae6
 ldy #68
 lda (ptr),y
 asl
 ldy #70
 ora (ptr),y
 asl
 ldy #71
 ora (ptr),y
 asl
 ldy #72
 ora (ptr),y
 tax
 lda double,x
s1034 sta $faee
 ldy #73
 lda (ptr),y
 asl
 ldy #74
 ora (ptr),y
 asl
 ldy #75
 ora (ptr),y
 asl
 ldy #76
 ora (ptr),y
 tax
 lda double,x
s1035 sta $faf6
 ldy #77
 lda (ptr),y
 asl
 ldy #78
 ora (ptr),y
 asl
 ldy #79
 ora (ptr),y
 asl
 ldy #81
 ora (ptr),y
 tax
 lda double,x
s1036 sta $fafe
 ldy #82
 lda (ptr),y
 asl
 ldy #83
 ora (ptr),y
 asl
 ldy #84
 ora (ptr),y
 asl
 ldy #85
 ora (ptr),y
 tax
 lda double,x
s1037 sta $fb06
 ldy #86
 lda (ptr),y
 asl
 ldy #87
 ora (ptr),y
 asl
 ldy #88
 ora (ptr),y
 asl
 ldy #89
 ora (ptr),y
 tax
 lda double,x
s1038 sta $fb0e
 ldy #90
 lda (ptr),y
 asl
 ldy #92
 ora (ptr),y
 asl
 ldy #93
 ora (ptr),y
 asl
 ldy #94
 ora (ptr),y
 tax
 lda double,x
s1039 sta $fb16
 ldy #95
 lda (ptr),y
 asl
 ldy #96
 ora (ptr),y
 asl
 ldy #97
 ora (ptr),y
 asl
 ldy #98
 ora (ptr),y
 tax
 lda double,x
s1040 sta $fb1e
 ldy #99
 lda (ptr),y
 asl
 ldy #100
 ora (ptr),y
 asl
 ldy #101
 ora (ptr),y
 asl
 ldy #103
 ora (ptr),y
 tax
 lda double,x
s1041 sta $fb26
 ldy #104
 lda (ptr),y
 asl
 ldy #105
 ora (ptr),y
 asl
 ldy #106
 ora (ptr),y
 asl
 ldy #107
 ora (ptr),y
 tax
 lda double,x
s1042 sta $fb2e
 ldy #108
 lda (ptr),y
 asl
 ldy #109
 ora (ptr),y
 asl
 ldy #110
 ora (ptr),y
 asl
 ldy #111
 ora (ptr),y
 tax
 lda double,x
s1043 sta $fb36
 ldy #113
 lda (ptr),y
 asl
 ldy #114
 ora (ptr),y
 asl
 ldy #115
 ora (ptr),y
 asl
 ldy #116
 ora (ptr),y
 tax
 lda double,x
s1044 sta $fb3e
 ldy #117
 lda (ptr),y
 asl
 ldy #118
 ora (ptr),y
 asl
 ldy #119
 ora (ptr),y
 asl
 ldy #120
 ora (ptr),y
 tax
 lda double,x
s1045 sta $fb46
 ldy #121
 lda (ptr),y
 asl
 ldy #122
 ora (ptr),y
 asl
 ldy #124
 ora (ptr),y
 asl
 ldy #125
 ora (ptr),y
 tax
 lda double,x
s1046 sta $fb4e
 ldy #126
 lda (ptr),y
 asl
 ldy #127
 ora (ptr),y
 asl
 asl
 tax
 lda double,x
s1047 sta $fb56
 lda head
 sec
 sbc #4
 and #63
 tax
 lda rlo,x
 sta ptr
 lda rhi,x
 sta ptr+1
 ldy #0
 lda (ptr),y
 asl
 ldy #1
 ora (ptr),y
 asl
 ldy #2
 ora (ptr),y
 tax
 lda double,x
s1048 sta $fa6f
 ldy #3
 lda (ptr),y
 asl
 ldy #4
 ora (ptr),y
 asl
 ldy #5
 ora (ptr),y
 asl
 ldy #6
 ora (ptr),y
 tax
 lda double,x
s1049 sta $fa77
 ldy #7
 lda (ptr),y
 asl
 ldy #9
 ora (ptr),y
 asl
 ldy #10
 ora (ptr),y
 asl
 ldy #11
 ora (ptr),y
 tax
 lda double,x
s1050 sta $fa7f
 ldy #12
 lda (ptr),y
 asl
 ldy #13
 ora (ptr),y
 asl
 ldy #14
 ora (ptr),y
 asl
 ldy #15
 ora (ptr),y
 tax
 lda double,x
s1051 sta $fa87
 ldy #16
 lda (ptr),y
 asl
 ldy #17
 ora (ptr),y
 asl
 ldy #18
 ora (ptr),y
 asl
 ldy #19
 ora (ptr),y
 tax
 lda double,x
s1052 sta $fa8f
 ldy #20
 lda (ptr),y
 asl
 ldy #22
 ora (ptr),y
 asl
 ldy #23
 ora (ptr),y
 asl
 ldy #24
 ora (ptr),y
 tax
 lda double,x
s1053 sta $fa97
 ldy #25
 lda (ptr),y
 asl
 ldy #26
 ora (ptr),y
 asl
 ldy #27
 ora (ptr),y
 asl
 ldy #28
 ora (ptr),y
 tax
 lda double,x
s1054 sta $fa9f
 ldy #29
 lda (ptr),y
 asl
 ldy #30
 ora (ptr),y
 asl
 ldy #31
 ora (ptr),y
 asl
 ldy #32
 ora (ptr),y
 tax
 lda double,x
s1055 sta $faa7
 ldy #34
 lda (ptr),y
 asl
 ldy #35
 ora (ptr),y
 asl
 ldy #36
 ora (ptr),y
 asl
 ldy #37
 ora (ptr),y
 tax
 lda double,x
s1056 sta $faaf
 ldy #38
 lda (ptr),y
 asl
 ldy #39
 ora (ptr),y
 asl
 ldy #40
 ora (ptr),y
 asl
 ldy #41
 ora (ptr),y
 tax
 lda double,x
s1057 sta $fab7
 ldy #42
 lda (ptr),y
 asl
 ldy #43
 ora (ptr),y
 asl
 ldy #44
 ora (ptr),y
 asl
 ldy #46
 ora (ptr),y
 tax
 lda double,x
s1058 sta $fabf
 ldy #47
 lda (ptr),y
 asl
 ldy #48
 ora (ptr),y
 asl
 ldy #49
 ora (ptr),y
 asl
 ldy #50
 ora (ptr),y
 tax
 lda double,x
s1059 sta $fac7
 ldy #51
 lda (ptr),y
 asl
 ldy #52
 ora (ptr),y
 asl
 ldy #53
 ora (ptr),y
 asl
 ldy #54
 ora (ptr),y
 tax
 lda double,x
s1060 sta $facf
 ldy #55
 lda (ptr),y
 asl
 ldy #56
 ora (ptr),y
 asl
 ldy #58
 ora (ptr),y
 asl
 ldy #59
 ora (ptr),y
 tax
 lda double,x
s1061 sta $fad7
 ldy #60
 lda (ptr),y
 asl
 ldy #61
 ora (ptr),y
 asl
 ldy #62
 ora (ptr),y
 asl
 ldy #63
 ora (ptr),y
 tax
 lda double,x
s1062 sta $fadf
 ldy #64
 lda (ptr),y
 asl
 ldy #65
 ora (ptr),y
 asl
 ldy #66
 ora (ptr),y
 asl
 ldy #67
 ora (ptr),y
 tax
 lda double,x
s1063 sta $fae7
 ldy #68
 lda (ptr),y
 asl
 ldy #69
 ora (ptr),y
 asl
 ldy #71
 ora (ptr),y
 asl
 ldy #72
 ora (ptr),y
 tax
 lda double,x
s1064 sta $faef
 ldy #73
 lda (ptr),y
 asl
 ldy #74
 ora (ptr),y
 asl
 ldy #75
 ora (ptr),y
 asl
 ldy #76
 ora (ptr),y
 tax
 lda double,x
s1065 sta $faf7
 ldy #77
 lda (ptr),y
 asl
 ldy #78
 ora (ptr),y
 asl
 ldy #79
 ora (ptr),y
 asl
 ldy #80
 ora (ptr),y
 tax
 lda double,x
s1066 sta $faff
 ldy #81
 lda (ptr),y
 asl
 ldy #83
 ora (ptr),y
 asl
 ldy #84
 ora (ptr),y
 asl
 ldy #85
 ora (ptr),y
 tax
 lda double,x
s1067 sta $fb07
 ldy #86
 lda (ptr),y
 asl
 ldy #87
 ora (ptr),y
 asl
 ldy #88
 ora (ptr),y
 asl
 ldy #89
 ora (ptr),y
 tax
 lda double,x
s1068 sta $fb0f
 ldy #90
 lda (ptr),y
 asl
 ldy #91
 ora (ptr),y
 asl
 ldy #92
 ora (ptr),y
 asl
 ldy #93
 ora (ptr),y
 tax
 lda double,x
s1069 sta $fb17
 ldy #95
 lda (ptr),y
 asl
 ldy #96
 ora (ptr),y
 asl
 ldy #97
 ora (ptr),y
 asl
 ldy #98
 ora (ptr),y
 tax
 lda double,x
s1070 sta $fb1f
 ldy #99
 lda (ptr),y
 asl
 ldy #100
 ora (ptr),y
 asl
 ldy #101
 ora (ptr),y
 asl
 ldy #102
 ora (ptr),y
 tax
 lda double,x
s1071 sta $fb27
 ldy #103
 lda (ptr),y
 asl
 ldy #104
 ora (ptr),y
 asl
 ldy #105
 ora (ptr),y
 asl
 ldy #107
 ora (ptr),y
 tax
 lda double,x
s1072 sta $fb2f
 ldy #108
 lda (ptr),y
 asl
 ldy #109
 ora (ptr),y
 asl
 ldy #110
 ora (ptr),y
 asl
 ldy #111
 ora (ptr),y
 tax
 lda double,x
s1073 sta $fb37
 ldy #112
 lda (ptr),y
 asl
 ldy #113
 ora (ptr),y
 asl
 ldy #114
 ora (ptr),y
 asl
 ldy #115
 ora (ptr),y
 tax
 lda double,x
s1074 sta $fb3f
 ldy #116
 lda (ptr),y
 asl
 ldy #117
 ora (ptr),y
 asl
 ldy #119
 ora (ptr),y
 asl
 ldy #120
 ora (ptr),y
 tax
 lda double,x
s1075 sta $fb47
 ldy #121
 lda (ptr),y
 asl
 ldy #122
 ora (ptr),y
 asl
 ldy #123
 ora (ptr),y
 asl
 ldy #124
 ora (ptr),y
 tax
 lda double,x
s1076 sta $fb4f
 ldy #125
 lda (ptr),y
 asl
 ldy #126
 ora (ptr),y
 asl
 ldy #127
 ora (ptr),y
 asl
 tax
 lda double,x
s1077 sta $fb57
 ldy #0
 lda (ptr),y
 asl
 ldy #2
 ora (ptr),y
 asl
 ldy #3
 ora (ptr),y
 tax
 lda double,x
s1078 sta $fba8
 ldy #4
 lda (ptr),y
 asl
 ldy #5
 ora (ptr),y
 asl
 ldy #6
 ora (ptr),y
 asl
 ldy #7
 ora (ptr),y
 tax
 lda double,x
s1079 sta $fbb0
 ldy #8
 lda (ptr),y
 asl
 ldy #9
 ora (ptr),y
 asl
 ldy #10
 ora (ptr),y
 asl
 ldy #11
 ora (ptr),y
 tax
 lda double,x
s1080 sta $fbb8
 ldy #12
 lda (ptr),y
 asl
 ldy #13
 ora (ptr),y
 asl
 ldy #14
 ora (ptr),y
 asl
 ldy #16
 ora (ptr),y
 tax
 lda double,x
s1081 sta $fbc0
 ldy #17
 lda (ptr),y
 asl
 ldy #18
 ora (ptr),y
 asl
 ldy #19
 ora (ptr),y
 asl
 ldy #20
 ora (ptr),y
 tax
 lda double,x
s1082 sta $fbc8
 ldy #21
 lda (ptr),y
 asl
 ldy #22
 ora (ptr),y
 asl
 ldy #23
 ora (ptr),y
 asl
 ldy #24
 ora (ptr),y
 tax
 lda double,x
s1083 sta $fbd0
 ldy #25
 lda (ptr),y
 asl
 ldy #26
 ora (ptr),y
 asl
 ldy #27
 ora (ptr),y
 asl
 ldy #28
 ora (ptr),y
 tax
 lda double,x
s1084 sta $fbd8
 ldy #30
 lda (ptr),y
 asl
 ldy #31
 ora (ptr),y
 asl
 ldy #32
 ora (ptr),y
 asl
 ldy #33
 ora (ptr),y
 tax
 lda double,x
s1085 sta $fbe0
 ldy #34
 lda (ptr),y
 asl
 ldy #35
 ora (ptr),y
 asl
 ldy #36
 ora (ptr),y
 asl
 ldy #37
 ora (ptr),y
 tax
 lda double,x
s1086 sta $fbe8
 ldy #38
 lda (ptr),y
 asl
 ldy #39
 ora (ptr),y
 asl
 ldy #40
 ora (ptr),y
 asl
 ldy #41
 ora (ptr),y
 tax
 lda double,x
s1087 sta $fbf0
 ldy #42
 lda (ptr),y
 asl
 ldy #44
 ora (ptr),y
 asl
 ldy #45
 ora (ptr),y
 asl
 ldy #46
 ora (ptr),y
 tax
 lda double,x
s1088 sta $fbf8
 ldy #47
 lda (ptr),y
 asl
 ldy #48
 ora (ptr),y
 asl
 ldy #49
 ora (ptr),y
 asl
 ldy #50
 ora (ptr),y
 tax
 lda double,x
s1089 sta $fc00
 ldy #51
 lda (ptr),y
 asl
 ldy #52
 ora (ptr),y
 asl
 ldy #53
 ora (ptr),y
 asl
 ldy #54
 ora (ptr),y
 tax
 lda double,x
s1090 sta $fc08
 ldy #55
 lda (ptr),y
 asl
 ldy #56
 ora (ptr),y
 asl
 ldy #58
 ora (ptr),y
 asl
 ldy #59
 ora (ptr),y
 tax
 lda double,x
s1091 sta $fc10
 ldy #60
 lda (ptr),y
 asl
 ldy #61
 ora (ptr),y
 asl
 ldy #62
 ora (ptr),y
 asl
 ldy #63
 ora (ptr),y
 tax
 lda double,x
s1092 sta $fc18
 ldy #64
 lda (ptr),y
 asl
 ldy #65
 ora (ptr),y
 asl
 ldy #66
 ora (ptr),y
 asl
 ldy #67
 ora (ptr),y
 tax
 lda double,x
s1093 sta $fc20
 ldy #68
 lda (ptr),y
 asl
 ldy #69
 ora (ptr),y
 asl
 ldy #71
 ora (ptr),y
 asl
 ldy #72
 ora (ptr),y
 tax
 lda double,x
s1094 sta $fc28
 ldy #73
 lda (ptr),y
 asl
 ldy #74
 ora (ptr),y
 asl
 ldy #75
 ora (ptr),y
 asl
 ldy #76
 ora (ptr),y
 tax
 lda double,x
s1095 sta $fc30
 ldy #77
 lda (ptr),y
 asl
 ldy #78
 ora (ptr),y
 asl
 ldy #79
 ora (ptr),y
 asl
 ldy #80
 ora (ptr),y
 tax
 lda double,x
s1096 sta $fc38
 ldy #81
 lda (ptr),y
 asl
 ldy #82
 ora (ptr),y
 asl
 ldy #83
 ora (ptr),y
 asl
 ldy #85
 ora (ptr),y
 tax
 lda double,x
s1097 sta $fc40
 ldy #86
 lda (ptr),y
 asl
 ldy #87
 ora (ptr),y
 asl
 ldy #88
 ora (ptr),y
 asl
 ldy #89
 ora (ptr),y
 tax
 lda double,x
s1098 sta $fc48
 ldy #90
 lda (ptr),y
 asl
 ldy #91
 ora (ptr),y
 asl
 ldy #92
 ora (ptr),y
 asl
 ldy #93
 ora (ptr),y
 tax
 lda double,x
s1099 sta $fc50
 ldy #94
 lda (ptr),y
 asl
 ldy #95
 ora (ptr),y
 asl
 ldy #96
 ora (ptr),y
 asl
 ldy #97
 ora (ptr),y
 tax
 lda double,x
s1100 sta $fc58
 ldy #99
 lda (ptr),y
 asl
 ldy #100
 ora (ptr),y
 asl
 ldy #101
 ora (ptr),y
 asl
 ldy #102
 ora (ptr),y
 tax
 lda double,x
s1101 sta $fc60
 ldy #103
 lda (ptr),y
 asl
 ldy #104
 ora (ptr),y
 asl
 ldy #105
 ora (ptr),y
 asl
 ldy #106
 ora (ptr),y
 tax
 lda double,x
s1102 sta $fc68
 ldy #107
 lda (ptr),y
 asl
 ldy #108
 ora (ptr),y
 asl
 ldy #109
 ora (ptr),y
 asl
 ldy #110
 ora (ptr),y
 tax
 lda double,x
s1103 sta $fc70
 ldy #111
 lda (ptr),y
 asl
 ldy #113
 ora (ptr),y
 asl
 ldy #114
 ora (ptr),y
 asl
 ldy #115
 ora (ptr),y
 tax
 lda double,x
s1104 sta $fc78
 ldy #116
 lda (ptr),y
 asl
 ldy #117
 ora (ptr),y
 asl
 ldy #118
 ora (ptr),y
 asl
 ldy #119
 ora (ptr),y
 tax
 lda double,x
s1105 sta $fc80
 ldy #120
 lda (ptr),y
 asl
 ldy #121
 ora (ptr),y
 asl
 ldy #122
 ora (ptr),y
 asl
 ldy #123
 ora (ptr),y
 tax
 lda double,x
s1106 sta $fc88
 ldy #124
 lda (ptr),y
 asl
 ldy #125
 ora (ptr),y
 asl
 ldy #127
 ora (ptr),y
 asl
 tax
 lda double,x
s1107 sta $fc90
 lda head
 sec
 sbc #3
 and #63
 tax
 lda rlo,x
 sta ptr
 lda rhi,x
 sta ptr+1
 ldy #0
 lda (ptr),y
 asl
 ldy #1
 ora (ptr),y
 asl
 ldy #2
 ora (ptr),y
 asl
 ldy #3
 ora (ptr),y
 tax
 lda double,x
s1108 sta $fba9
 ldy #4
 lda (ptr),y
 asl
 ldy #5
 ora (ptr),y
 asl
 ldy #7
 ora (ptr),y
 asl
 ldy #8
 ora (ptr),y
 tax
 lda double,x
s1109 sta $fbb1
 ldy #9
 lda (ptr),y
 asl
 ldy #10
 ora (ptr),y
 asl
 ldy #11
 ora (ptr),y
 asl
 ldy #12
 ora (ptr),y
 tax
 lda double,x
s1110 sta $fbb9
 ldy #13
 lda (ptr),y
 asl
 ldy #14
 ora (ptr),y
 asl
 ldy #15
 ora (ptr),y
 asl
 ldy #16
 ora (ptr),y
 tax
 lda double,x
s1111 sta $fbc1
 ldy #17
 lda (ptr),y
 asl
 ldy #18
 ora (ptr),y
 asl
 ldy #19
 ora (ptr),y
 asl
 ldy #20
 ora (ptr),y
 tax
 lda double,x
s1112 sta $fbc9
 ldy #21
 lda (ptr),y
 asl
 ldy #22
 ora (ptr),y
 asl
 ldy #24
 ora (ptr),y
 asl
 ldy #25
 ora (ptr),y
 tax
 lda double,x
s1113 sta $fbd1
 ldy #26
 lda (ptr),y
 asl
 ldy #27
 ora (ptr),y
 asl
 ldy #28
 ora (ptr),y
 asl
 ldy #29
 ora (ptr),y
 tax
 lda double,x
s1114 sta $fbd9
 ldy #30
 lda (ptr),y
 asl
 ldy #31
 ora (ptr),y
 asl
 ldy #32
 ora (ptr),y
 asl
 ldy #33
 ora (ptr),y
 tax
 lda double,x
s1115 sta $fbe1
 ldy #34
 lda (ptr),y
 asl
 ldy #35
 ora (ptr),y
 asl
 ldy #36
 ora (ptr),y
 asl
 ldy #37
 ora (ptr),y
 tax
 lda double,x
s1116 sta $fbe9
 ldy #38
 lda (ptr),y
 asl
 ldy #40
 ora (ptr),y
 asl
 ldy #41
 ora (ptr),y
 asl
 ldy #42
 ora (ptr),y
 tax
 lda double,x
s1117 sta $fbf1
 ldy #43
 lda (ptr),y
 asl
 ldy #44
 ora (ptr),y
 asl
 ldy #45
 ora (ptr),y
 asl
 ldy #46
 ora (ptr),y
 tax
 lda double,x
s1118 sta $fbf9
 ldy #47
 lda (ptr),y
 asl
 ldy #48
 ora (ptr),y
 asl
 ldy #49
 ora (ptr),y
 asl
 ldy #50
 ora (ptr),y
 tax
 lda double,x
s1119 sta $fc01
 ldy #51
 lda (ptr),y
 asl
 ldy #52
 ora (ptr),y
 asl
 ldy #53
 ora (ptr),y
 asl
 ldy #54
 ora (ptr),y
 tax
 lda double,x
s1120 sta $fc09
 ldy #56
 lda (ptr),y
 asl
 ldy #57
 ora (ptr),y
 asl
 ldy #58
 ora (ptr),y
 asl
 ldy #59
 ora (ptr),y
 tax
 lda double,x
s1121 sta $fc11
 ldy #60
 lda (ptr),y
 asl
 ldy #61
 ora (ptr),y
 asl
 ldy #62
 ora (ptr),y
 asl
 ldy #63
 ora (ptr),y
 tax
 lda double,x
s1122 sta $fc19
 ldy #64
 lda (ptr),y
 asl
 ldy #65
 ora (ptr),y
 asl
 ldy #66
 ora (ptr),y
 asl
 ldy #67
 ora (ptr),y
 tax
 lda double,x
s1123 sta $fc21
 ldy #68
 lda (ptr),y
 asl
 ldy #69
 ora (ptr),y
 asl
 ldy #70
 ora (ptr),y
 asl
 ldy #71
 ora (ptr),y
 tax
 lda double,x
s1124 sta $fc29
 ldy #73
 lda (ptr),y
 asl
 ldy #74
 ora (ptr),y
 asl
 ldy #75
 ora (ptr),y
 asl
 ldy #76
 ora (ptr),y
 tax
 lda double,x
s1125 sta $fc31
 ldy #77
 lda (ptr),y
 asl
 ldy #78
 ora (ptr),y
 asl
 ldy #79
 ora (ptr),y
 asl
 ldy #80
 ora (ptr),y
 tax
 lda double,x
s1126 sta $fc39
 ldy #81
 lda (ptr),y
 asl
 ldy #82
 ora (ptr),y
 asl
 ldy #83
 ora (ptr),y
 asl
 ldy #84
 ora (ptr),y
 tax
 lda double,x
s1127 sta $fc41
 ldy #85
 lda (ptr),y
 asl
 ldy #86
 ora (ptr),y
 asl
 ldy #87
 ora (ptr),y
 asl
 ldy #89
 ora (ptr),y
 tax
 lda double,x
s1128 sta $fc49
 ldy #90
 lda (ptr),y
 asl
 ldy #91
 ora (ptr),y
 asl
 ldy #92
 ora (ptr),y
 asl
 ldy #93
 ora (ptr),y
 tax
 lda double,x
s1129 sta $fc51
 ldy #94
 lda (ptr),y
 asl
 ldy #95
 ora (ptr),y
 asl
 ldy #96
 ora (ptr),y
 asl
 ldy #97
 ora (ptr),y
 tax
 lda double,x
s1130 sta $fc59
 ldy #98
 lda (ptr),y
 asl
 ldy #99
 ora (ptr),y
 asl
 ldy #100
 ora (ptr),y
 asl
 ldy #101
 ora (ptr),y
 tax
 lda double,x
s1131 sta $fc61
 ldy #102
 lda (ptr),y
 asl
 ldy #103
 ora (ptr),y
 asl
 ldy #105
 ora (ptr),y
 asl
 ldy #106
 ora (ptr),y
 tax
 lda double,x
s1132 sta $fc69
 ldy #107
 lda (ptr),y
 asl
 ldy #108
 ora (ptr),y
 asl
 ldy #109
 ora (ptr),y
 asl
 ldy #110
 ora (ptr),y
 tax
 lda double,x
s1133 sta $fc71
 ldy #111
 lda (ptr),y
 asl
 ldy #112
 ora (ptr),y
 asl
 ldy #113
 ora (ptr),y
 asl
 ldy #114
 ora (ptr),y
 tax
 lda double,x
s1134 sta $fc79
 ldy #115
 lda (ptr),y
 asl
 ldy #116
 ora (ptr),y
 asl
 ldy #117
 ora (ptr),y
 asl
 ldy #118
 ora (ptr),y
 tax
 lda double,x
s1135 sta $fc81
 ldy #119
 lda (ptr),y
 asl
 ldy #120
 ora (ptr),y
 asl
 ldy #122
 ora (ptr),y
 asl
 ldy #123
 ora (ptr),y
 tax
 lda double,x
s1136 sta $fc89
 ldy #124
 lda (ptr),y
 asl
 ldy #125
 ora (ptr),y
 asl
 ldy #126
 ora (ptr),y
 asl
 ldy #127
 ora (ptr),y
 tax
 lda double,x
s1137 sta $fc91
 ldy #0
 lda (ptr),y
 tax
 lda double,x
s1138 sta $fba2
 ldy #1
 lda (ptr),y
 asl
 ldy #2
 ora (ptr),y
 asl
 ldy #3
 ora (ptr),y
 asl
 ldy #4
 ora (ptr),y
 tax
 lda double,x
s1139 sta $fbaa
 ldy #5
 lda (ptr),y
 asl
 ldy #6
 ora (ptr),y
 asl
 ldy #7
 ora (ptr),y
 asl
 ldy #8
 ora (ptr),y
 tax
 lda double,x
s1140 sta $fbb2
 ldy #9
 lda (ptr),y
 asl
 ldy #10
 ora (ptr),y
 asl
 ldy #11
 ora (ptr),y
 asl
 ldy #12
 ora (ptr),y
 tax
 lda double,x
s1141 sta $fbba
 ldy #13
 lda (ptr),y
 asl
 ldy #14
 ora (ptr),y
 asl
 ldy #16
 ora (ptr),y
 asl
 ldy #17
 ora (ptr),y
 tax
 lda double,x
s1142 sta $fbc2
 ldy #18
 lda (ptr),y
 asl
 ldy #19
 ora (ptr),y
 asl
 ldy #20
 ora (ptr),y
 asl
 ldy #21
 ora (ptr),y
 tax
 lda double,x
s1143 sta $fbca
 ldy #22
 lda (ptr),y
 asl
 ldy #23
 ora (ptr),y
 asl
 ldy #24
 ora (ptr),y
 asl
 ldy #25
 ora (ptr),y
 tax
 lda double,x
s1144 sta $fbd2
 ldy #26
 lda (ptr),y
 asl
 ldy #27
 ora (ptr),y
 asl
 ldy #28
 ora (ptr),y
 asl
 ldy #29
 ora (ptr),y
 tax
 lda double,x
s1145 sta $fbda
 ldy #30
 lda (ptr),y
 asl
 ldy #31
 ora (ptr),y
 asl
 ldy #32
 ora (ptr),y
 asl
 ldy #33
 ora (ptr),y
 tax
 lda double,x
s1146 sta $fbe2
 ldy #35
 lda (ptr),y
 asl
 ldy #36
 ora (ptr),y
 asl
 ldy #37
 ora (ptr),y
 asl
 ldy #38
 ora (ptr),y
 tax
 lda double,x
s1147 sta $fbea
 ldy #39
 lda (ptr),y
 asl
 ldy #40
 ora (ptr),y
 asl
 ldy #41
 ora (ptr),y
 asl
 ldy #42
 ora (ptr),y
 tax
 lda double,x
s1148 sta $fbf2
 ldy #43
 lda (ptr),y
 asl
 ldy #44
 ora (ptr),y
 asl
 ldy #45
 ora (ptr),y
 asl
 ldy #46
 ora (ptr),y
 tax
 lda double,x
s1149 sta $fbfa
 ldy #47
 lda (ptr),y
 asl
 ldy #48
 ora (ptr),y
 asl
 ldy #49
 ora (ptr),y
 asl
 ldy #50
 ora (ptr),y
 tax
 lda double,x
s1150 sta $fc02
 ldy #51
 lda (ptr),y
 asl
 ldy #52
 ora (ptr),y
 asl
 ldy #53
 ora (ptr),y
 asl
 ldy #55
 ora (ptr),y
 tax
 lda double,x
s1151 sta $fc0a
 ldy #56
 lda (ptr),y
 asl
 ldy #57
 ora (ptr),y
 asl
 ldy #58
 ora (ptr),y
 asl
 ldy #59
 ora (ptr),y
 tax
 lda double,x
s1152 sta $fc12
 ldy #60
 lda (ptr),y
 asl
 ldy #61
 ora (ptr),y
 asl
 ldy #62
 ora (ptr),y
 asl
 ldy #63
 ora (ptr),y
 tax
 lda double,x
s1153 sta $fc1a
 ldy #64
 lda (ptr),y
 asl
 ldy #65
 ora (ptr),y
 asl
 ldy #66
 ora (ptr),y
 asl
 ldy #67
 ora (ptr),y
 tax
 lda double,x
s1154 sta $fc22
 ldy #68
 lda (ptr),y
 asl
 ldy #69
 ora (ptr),y
 asl
 ldy #70
 ora (ptr),y
 asl
 ldy #71
 ora (ptr),y
 tax
 lda double,x
s1155 sta $fc2a
 ldy #72
 lda (ptr),y
 asl
 ldy #74
 ora (ptr),y
 asl
 ldy #75
 ora (ptr),y
 asl
 ldy #76
 ora (ptr),y
 tax
 lda double,x
s1156 sta $fc32
 ldy #77
 lda (ptr),y
 asl
 ldy #78
 ora (ptr),y
 asl
 ldy #79
 ora (ptr),y
 asl
 ldy #80
 ora (ptr),y
 tax
 lda double,x
s1157 sta $fc3a
 ldy #81
 lda (ptr),y
 asl
 ldy #82
 ora (ptr),y
 asl
 ldy #83
 ora (ptr),y
 asl
 ldy #84
 ora (ptr),y
 tax
 lda double,x
s1158 sta $fc42
 ldy #85
 lda (ptr),y
 asl
 ldy #86
 ora (ptr),y
 asl
 ldy #87
 ora (ptr),y
 asl
 ldy #88
 ora (ptr),y
 tax
 lda double,x
s1159 sta $fc4a
 ldy #89
 lda (ptr),y
 asl
 ldy #90
 ora (ptr),y
 asl
 ldy #91
 ora (ptr),y
 asl
 ldy #92
 ora (ptr),y
 tax
 lda double,x
s1160 sta $fc52
 ldy #94
 lda (ptr),y
 asl
 ldy #95
 ora (ptr),y
 asl
 ldy #96
 ora (ptr),y
 asl
 ldy #97
 ora (ptr),y
 tax
 lda double,x
s1161 sta $fc5a
 ldy #98
 lda (ptr),y
 asl
 ldy #99
 ora (ptr),y
 asl
 ldy #100
 ora (ptr),y
 asl
 ldy #101
 ora (ptr),y
 tax
 lda double,x
s1162 sta $fc62
 ldy #102
 lda (ptr),y
 asl
 ldy #103
 ora (ptr),y
 asl
 ldy #104
 ora (ptr),y
 asl
 ldy #105
 ora (ptr),y
 tax
 lda double,x
s1163 sta $fc6a
 ldy #106
 lda (ptr),y
 asl
 ldy #107
 ora (ptr),y
 asl
 ldy #108
 ora (ptr),y
 asl
 ldy #109
 ora (ptr),y
 tax
 lda double,x
s1164 sta $fc72
 ldy #110
 lda (ptr),y
 asl
 ldy #111
 ora (ptr),y
 asl
 ldy #113
 ora (ptr),y
 asl
 ldy #114
 ora (ptr),y
 tax
 lda double,x
s1165 sta $fc7a
 ldy #115
 lda (ptr),y
 asl
 ldy #116
 ora (ptr),y
 asl
 ldy #117
 ora (ptr),y
 asl
 ldy #118
 ora (ptr),y
 tax
 lda double,x
s1166 sta $fc82
 ldy #119
 lda (ptr),y
 asl
 ldy #120
 ora (ptr),y
 asl
 ldy #121
 ora (ptr),y
 asl
 ldy #122
 ora (ptr),y
 tax
 lda double,x
s1167 sta $fc8a
 ldy #123
 lda (ptr),y
 asl
 ldy #124
 ora (ptr),y
 asl
 ldy #125
 ora (ptr),y
 asl
 ldy #126
 ora (ptr),y
 tax
 lda double,x
s1168 sta $fc92
 ldy #127
 lda (ptr),y
 asl
 asl
 asl
 tax
 lda double,x
s1169 sta $fc9a
 lda head
 sec
 sbc #2
 and #63
 tax
 lda rlo,x
 sta ptr
 lda rhi,x
 sta ptr+1
 ldy #0
 lda (ptr),y
 tax
 lda double,x
s1170 sta $fba3
 ldy #1
 lda (ptr),y
 asl
 ldy #3
 ora (ptr),y
 asl
 ldy #4
 ora (ptr),y
 asl
 ldy #5
 ora (ptr),y
 tax
 lda double,x
s1171 sta $fbab
 ldy #6
 lda (ptr),y
 asl
 ldy #7
 ora (ptr),y
 asl
 ldy #8
 ora (ptr),y
 asl
 ldy #9
 ora (ptr),y
 tax
 lda double,x
s1172 sta $fbb3
 ldy #10
 lda (ptr),y
 asl
 ldy #11
 ora (ptr),y
 asl
 ldy #12
 ora (ptr),y
 asl
 ldy #13
 ora (ptr),y
 tax
 lda double,x
s1173 sta $fbbb
 ldy #14
 lda (ptr),y
 asl
 ldy #15
 ora (ptr),y
 asl
 ldy #16
 ora (ptr),y
 asl
 ldy #17
 ora (ptr),y
 tax
 lda double,x
s1174 sta $fbc3
 ldy #18
 lda (ptr),y
 asl
 ldy #19
 ora (ptr),y
 asl
 ldy #20
 ora (ptr),y
 asl
 ldy #21
 ora (ptr),y
 tax
 lda double,x
s1175 sta $fbcb
 ldy #22
 lda (ptr),y
 asl
 ldy #23
 ora (ptr),y
 asl
 ldy #24
 ora (ptr),y
 asl
 ldy #25
 ora (ptr),y
 tax
 lda double,x
s1176 sta $fbd3
 ldy #26
 lda (ptr),y
 asl
 ldy #28
 ora (ptr),y
 asl
 ldy #29
 ora (ptr),y
 asl
 ldy #30
 ora (ptr),y
 tax
 lda double,x
s1177 sta $fbdb
 ldy #31
 lda (ptr),y
 asl
 ldy #32
 ora (ptr),y
 asl
 ldy #33
 ora (ptr),y
 asl
 ldy #34
 ora (ptr),y
 tax
 lda double,x
s1178 sta $fbe3
 ldy #35
 lda (ptr),y
 asl
 ldy #36
 ora (ptr),y
 asl
 ldy #37
 ora (ptr),y
 asl
 ldy #38
 ora (ptr),y
 tax
 lda double,x
s1179 sta $fbeb
 ldy #39
 lda (ptr),y
 asl
 ldy #40
 ora (ptr),y
 asl
 ldy #41
 ora (ptr),y
 asl
 ldy #42
 ora (ptr),y
 tax
 lda double,x
s1180 sta $fbf3
 ldy #43
 lda (ptr),y
 asl
 ldy #44
 ora (ptr),y
 asl
 ldy #45
 ora (ptr),y
 asl
 ldy #46
 ora (ptr),y
 tax
 lda double,x
s1181 sta $fbfb
 ldy #47
 lda (ptr),y
 asl
 ldy #48
 ora (ptr),y
 asl
 ldy #49
 ora (ptr),y
 asl
 ldy #50
 ora (ptr),y
 tax
 lda double,x
s1182 sta $fc03
 ldy #52
 lda (ptr),y
 asl
 ldy #53
 ora (ptr),y
 asl
 ldy #54
 ora (ptr),y
 asl
 ldy #55
 ora (ptr),y
 tax
 lda double,x
s1183 sta $fc0b
 ldy #56
 lda (ptr),y
 asl
 ldy #57
 ora (ptr),y
 asl
 ldy #58
 ora (ptr),y
 asl
 ldy #59
 ora (ptr),y
 tax
 lda double,x
s1184 sta $fc13
 ldy #60
 lda (ptr),y
 asl
 ldy #61
 ora (ptr),y
 asl
 ldy #62
 ora (ptr),y
 asl
 ldy #63
 ora (ptr),y
 tax
 lda double,x
s1185 sta $fc1b
 ldy #64
 lda (ptr),y
 asl
 ldy #65
 ora (ptr),y
 asl
 ldy #66
 ora (ptr),y
 asl
 ldy #67
 ora (ptr),y
 tax
 lda double,x
s1186 sta $fc23
 ldy #68
 lda (ptr),y
 asl
 ldy #69
 ora (ptr),y
 asl
 ldy #70
 ora (ptr),y
 asl
 ldy #71
 ora (ptr),y
 tax
 lda double,x
s1187 sta $fc2b
 ldy #72
 lda (ptr),y
 asl
 ldy #73
 ora (ptr),y
 asl
 ldy #74
 ora (ptr),y
 asl
 ldy #75
 ora (ptr),y
 tax
 lda double,x
s1188 sta $fc33
 ldy #77
 lda (ptr),y
 asl
 ldy #78
 ora (ptr),y
 asl
 ldy #79
 ora (ptr),y
 asl
 ldy #80
 ora (ptr),y
 tax
 lda double,x
s1189 sta $fc3b
 ldy #81
 lda (ptr),y
 asl
 ldy #82
 ora (ptr),y
 asl
 ldy #83
 ora (ptr),y
 asl
 ldy #84
 ora (ptr),y
 tax
 lda double,x
s1190 sta $fc43
 ldy #85
 lda (ptr),y
 asl
 ldy #86
 ora (ptr),y
 asl
 ldy #87
 ora (ptr),y
 asl
 ldy #88
 ora (ptr),y
 tax
 lda double,x
s1191 sta $fc4b
 ldy #89
 lda (ptr),y
 asl
 ldy #90
 ora (ptr),y
 asl
 ldy #91
 ora (ptr),y
 asl
 ldy #92
 ora (ptr),y
 tax
 lda double,x
s1192 sta $fc53
 ldy #93
 lda (ptr),y
 asl
 ldy #94
 ora (ptr),y
 asl
 ldy #95
 ora (ptr),y
 asl
 ldy #96
 ora (ptr),y
 tax
 lda double,x
s1193 sta $fc5b
 ldy #97
 lda (ptr),y
 asl
 ldy #98
 ora (ptr),y
 asl
 ldy #99
 ora (ptr),y
 asl
 ldy #101
 ora (ptr),y
 tax
 lda double,x
s1194 sta $fc63
 ldy #102
 lda (ptr),y
 asl
 ldy #103
 ora (ptr),y
 asl
 ldy #104
 ora (ptr),y
 asl
 ldy #105
 ora (ptr),y
 tax
 lda double,x
s1195 sta $fc6b
 ldy #106
 lda (ptr),y
 asl
 ldy #107
 ora (ptr),y
 asl
 ldy #108
 ora (ptr),y
 asl
 ldy #109
 ora (ptr),y
 tax
 lda double,x
s1196 sta $fc73
 ldy #110
 lda (ptr),y
 asl
 ldy #111
 ora (ptr),y
 asl
 ldy #112
 ora (ptr),y
 asl
 ldy #113
 ora (ptr),y
 tax
 lda double,x
s1197 sta $fc7b
 ldy #114
 lda (ptr),y
 asl
 ldy #115
 ora (ptr),y
 asl
 ldy #116
 ora (ptr),y
 asl
 ldy #117
 ora (ptr),y
 tax
 lda double,x
s1198 sta $fc83
 ldy #118
 lda (ptr),y
 asl
 ldy #119
 ora (ptr),y
 asl
 ldy #120
 ora (ptr),y
 asl
 ldy #121
 ora (ptr),y
 tax
 lda double,x
s1199 sta $fc8b
 ldy #122
 lda (ptr),y
 asl
 ldy #123
 ora (ptr),y
 asl
 ldy #124
 ora (ptr),y
 asl
 ldy #126
 ora (ptr),y
 tax
 lda double,x
s1200 sta $fc93
 ldy #127
 lda (ptr),y
 asl
 asl
 asl
 tax
 lda double,x
s1201 sta $fc9b
 ldy #0
 lda (ptr),y
 asl
 ldy #1
 ora (ptr),y
 tax
 lda double,x
s1202 sta $fba4
 ldy #2
 lda (ptr),y
 asl
 ldy #3
 ora (ptr),y
 asl
 ldy #4
 ora (ptr),y
 asl
 ldy #5
 ora (ptr),y
 tax
 lda double,x
s1203 sta $fbac
 ldy #6
 lda (ptr),y
 asl
 ldy #7
 ora (ptr),y
 asl
 ldy #8
 ora (ptr),y
 asl
 ldy #9
 ora (ptr),y
 tax
 lda double,x
s1204 sta $fbb4
 ldy #10
 lda (ptr),y
 asl
 ldy #11
 ora (ptr),y
 asl
 ldy #12
 ora (ptr),y
 asl
 ldy #13
 ora (ptr),y
 tax
 lda double,x
s1205 sta $fbbc
 ldy #14
 lda (ptr),y
 asl
 ldy #16
 ora (ptr),y
 asl
 ldy #17
 ora (ptr),y
 asl
 ldy #18
 ora (ptr),y
 tax
 lda double,x
s1206 sta $fbc4
 ldy #19
 lda (ptr),y
 asl
 ldy #20
 ora (ptr),y
 asl
 ldy #21
 ora (ptr),y
 asl
 ldy #22
 ora (ptr),y
 tax
 lda double,x
s1207 sta $fbcc
 ldy #23
 lda (ptr),y
 asl
 ldy #24
 ora (ptr),y
 asl
 ldy #25
 ora (ptr),y
 asl
 ldy #26
 ora (ptr),y
 tax
 lda double,x
s1208 sta $fbd4
 ldy #27
 lda (ptr),y
 asl
 ldy #28
 ora (ptr),y
 asl
 ldy #29
 ora (ptr),y
 asl
 ldy #30
 ora (ptr),y
 tax
 lda double,x
s1209 sta $fbdc
 ldy #31
 lda (ptr),y
 asl
 ldy #32
 ora (ptr),y
 asl
 ldy #33
 ora (ptr),y
 asl
 ldy #34
 ora (ptr),y
 tax
 lda double,x
s1210 sta $fbe4
 ldy #35
 lda (ptr),y
 asl
 ldy #36
 ora (ptr),y
 asl
 ldy #37
 ora (ptr),y
 asl
 ldy #38
 ora (ptr),y
 tax
 lda double,x
s1211 sta $fbec
 ldy #39
 lda (ptr),y
 asl
 ldy #40
 ora (ptr),y
 asl
 ldy #41
 ora (ptr),y
 asl
 ldy #42
 ora (ptr),y
 tax
 lda double,x
s1212 sta $fbf4
 ldy #43
 lda (ptr),y
 asl
 ldy #44
 ora (ptr),y
 asl
 ldy #45
 ora (ptr),y
 asl
 ldy #46
 ora (ptr),y
 tax
 lda double,x
s1213 sta $fbfc
 ldy #48
 lda (ptr),y
 asl
 ldy #49
 ora (ptr),y
 asl
 ldy #50
 ora (ptr),y
 asl
 ldy #51
 ora (ptr),y
 tax
 lda double,x
s1214 sta $fc04
 ldy #52
 lda (ptr),y
 asl
 ldy #53
 ora (ptr),y
 asl
 ldy #54
 ora (ptr),y
 asl
 ldy #55
 ora (ptr),y
 tax
 lda double,x
s1215 sta $fc0c
 ldy #56
 lda (ptr),y
 asl
 ldy #57
 ora (ptr),y
 asl
 ldy #58
 ora (ptr),y
 asl
 ldy #59
 ora (ptr),y
 tax
 lda double,x
s1216 sta $fc14
 ldy #60
 lda (ptr),y
 asl
 ldy #61
 ora (ptr),y
 asl
 ldy #62
 ora (ptr),y
 asl
 ldy #63
 ora (ptr),y
 tax
 lda double,x
s1217 sta $fc1c
 ldy #64
 lda (ptr),y
 asl
 ldy #65
 ora (ptr),y
 asl
 ldy #66
 ora (ptr),y
 asl
 ldy #67
 ora (ptr),y
 tax
 lda double,x
s1218 sta $fc24
 ldy #68
 lda (ptr),y
 asl
 ldy #69
 ora (ptr),y
 asl
 ldy #70
 ora (ptr),y
 asl
 ldy #71
 ora (ptr),y
 tax
 lda double,x
s1219 sta $fc2c
 ldy #72
 lda (ptr),y
 asl
 ldy #73
 ora (ptr),y
 asl
 ldy #74
 ora (ptr),y
 asl
 ldy #75
 ora (ptr),y
 tax
 lda double,x
s1220 sta $fc34
 ldy #76
 lda (ptr),y
 asl
 ldy #77
 ora (ptr),y
 asl
 ldy #78
 ora (ptr),y
 asl
 ldy #79
 ora (ptr),y
 tax
 lda double,x
s1221 sta $fc3c
 ldy #81
 lda (ptr),y
 asl
 ldy #82
 ora (ptr),y
 asl
 ldy #83
 ora (ptr),y
 asl
 ldy #84
 ora (ptr),y
 tax
 lda double,x
s1222 sta $fc44
 ldy #85
 lda (ptr),y
 asl
 ldy #86
 ora (ptr),y
 asl
 ldy #87
 ora (ptr),y
 asl
 ldy #88
 ora (ptr),y
 tax
 lda double,x
s1223 sta $fc4c
 ldy #89
 lda (ptr),y
 asl
 ldy #90
 ora (ptr),y
 asl
 ldy #91
 ora (ptr),y
 asl
 ldy #92
 ora (ptr),y
 tax
 lda double,x
s1224 sta $fc54
 ldy #93
 lda (ptr),y
 asl
 ldy #94
 ora (ptr),y
 asl
 ldy #95
 ora (ptr),y
 asl
 ldy #96
 ora (ptr),y
 tax
 lda double,x
s1225 sta $fc5c
 ldy #97
 lda (ptr),y
 asl
 ldy #98
 ora (ptr),y
 asl
 ldy #99
 ora (ptr),y
 asl
 ldy #100
 ora (ptr),y
 tax
 lda double,x
s1226 sta $fc64
 ldy #101
 lda (ptr),y
 asl
 ldy #102
 ora (ptr),y
 asl
 ldy #103
 ora (ptr),y
 asl
 ldy #104
 ora (ptr),y
 tax
 lda double,x
s1227 sta $fc6c
 ldy #105
 lda (ptr),y
 asl
 ldy #106
 ora (ptr),y
 asl
 ldy #107
 ora (ptr),y
 asl
 ldy #108
 ora (ptr),y
 tax
 lda double,x
s1228 sta $fc74
 ldy #109
 lda (ptr),y
 asl
 ldy #110
 ora (ptr),y
 asl
 ldy #111
 ora (ptr),y
 asl
 ldy #113
 ora (ptr),y
 tax
 lda double,x
s1229 sta $fc7c
 ldy #114
 lda (ptr),y
 asl
 ldy #115
 ora (ptr),y
 asl
 ldy #116
 ora (ptr),y
 asl
 ldy #117
 ora (ptr),y
 tax
 lda double,x
s1230 sta $fc84
 ldy #118
 lda (ptr),y
 asl
 ldy #119
 ora (ptr),y
 asl
 ldy #120
 ora (ptr),y
 asl
 ldy #121
 ora (ptr),y
 tax
 lda double,x
s1231 sta $fc8c
 ldy #122
 lda (ptr),y
 asl
 ldy #123
 ora (ptr),y
 asl
 ldy #124
 ora (ptr),y
 asl
 ldy #125
 ora (ptr),y
 tax
 lda double,x
s1232 sta $fc94
 ldy #126
 lda (ptr),y
 asl
 ldy #127
 ora (ptr),y
 asl
 asl
 tax
 lda double,x
s1233 sta $fc9c
 lda head
 sec
 sbc #1
 and #63
 tax
 lda rlo,x
 sta ptr
 lda rhi,x
 sta ptr+1
 ldy #0
 lda (ptr),y
 asl
 ldy #1
 ora (ptr),y
 asl
 ldy #2
 ora (ptr),y
 tax
 lda double,x
s1234 sta $fba5
 ldy #3
 lda (ptr),y
 asl
 ldy #4
 ora (ptr),y
 asl
 ldy #5
 ora (ptr),y
 asl
 ldy #6
 ora (ptr),y
 tax
 lda double,x
s1235 sta $fbad
 ldy #7
 lda (ptr),y
 asl
 ldy #8
 ora (ptr),y
 asl
 ldy #9
 ora (ptr),y
 asl
 ldy #10
 ora (ptr),y
 tax
 lda double,x
s1236 sta $fbb5
 ldy #11
 lda (ptr),y
 asl
 ldy #12
 ora (ptr),y
 asl
 ldy #13
 ora (ptr),y
 asl
 ldy #14
 ora (ptr),y
 tax
 lda double,x
s1237 sta $fbbd
 ldy #15
 lda (ptr),y
 asl
 ldy #16
 ora (ptr),y
 asl
 ldy #17
 ora (ptr),y
 asl
 ldy #18
 ora (ptr),y
 tax
 lda double,x
s1238 sta $fbc5
 ldy #19
 lda (ptr),y
 asl
 ldy #20
 ora (ptr),y
 asl
 ldy #21
 ora (ptr),y
 asl
 ldy #22
 ora (ptr),y
 tax
 lda double,x
s1239 sta $fbcd
 ldy #23
 lda (ptr),y
 asl
 ldy #24
 ora (ptr),y
 asl
 ldy #25
 ora (ptr),y
 asl
 ldy #26
 ora (ptr),y
 tax
 lda double,x
s1240 sta $fbd5
 ldy #27
 lda (ptr),y
 asl
 ldy #28
 ora (ptr),y
 asl
 ldy #29
 ora (ptr),y
 asl
 ldy #30
 ora (ptr),y
 tax
 lda double,x
s1241 sta $fbdd
 ldy #31
 lda (ptr),y
 asl
 ldy #32
 ora (ptr),y
 asl
 ldy #33
 ora (ptr),y
 asl
 ldy #34
 ora (ptr),y
 tax
 lda double,x
s1242 sta $fbe5
 ldy #35
 lda (ptr),y
 asl
 ldy #36
 ora (ptr),y
 asl
 ldy #37
 ora (ptr),y
 asl
 ldy #38
 ora (ptr),y
 tax
 lda double,x
s1243 sta $fbed
 ldy #40
 lda (ptr),y
 asl
 ldy #41
 ora (ptr),y
 asl
 ldy #42
 ora (ptr),y
 asl
 ldy #43
 ora (ptr),y
 tax
 lda double,x
s1244 sta $fbf5
 ldy #44
 lda (ptr),y
 asl
 ldy #45
 ora (ptr),y
 asl
 ldy #46
 ora (ptr),y
 asl
 ldy #47
 ora (ptr),y
 tax
 lda double,x
s1245 sta $fbfd
 ldy #48
 lda (ptr),y
 asl
 ldy #49
 ora (ptr),y
 asl
 ldy #50
 ora (ptr),y
 asl
 ldy #51
 ora (ptr),y
 tax
 lda double,x
s1246 sta $fc05
 ldy #52
 lda (ptr),y
 asl
 ldy #53
 ora (ptr),y
 asl
 ldy #54
 ora (ptr),y
 asl
 ldy #55
 ora (ptr),y
 tax
 lda double,x
s1247 sta $fc0d
 ldy #56
 lda (ptr),y
 asl
 ldy #57
 ora (ptr),y
 asl
 ldy #58
 ora (ptr),y
 asl
 ldy #59
 ora (ptr),y
 tax
 lda double,x
s1248 sta $fc15
 ldy #60
 lda (ptr),y
 asl
 ldy #61
 ora (ptr),y
 asl
 ldy #62
 ora (ptr),y
 asl
 ldy #63
 ora (ptr),y
 tax
 lda double,x
s1249 sta $fc1d
 ldy #64
 lda (ptr),y
 asl
 ldy #65
 ora (ptr),y
 asl
 ldy #66
 ora (ptr),y
 asl
 ldy #67
 ora (ptr),y
 tax
 lda double,x
s1250 sta $fc25
 ldy #68
 lda (ptr),y
 asl
 ldy #69
 ora (ptr),y
 asl
 ldy #70
 ora (ptr),y
 asl
 ldy #71
 ora (ptr),y
 tax
 lda double,x
s1251 sta $fc2d
 ldy #72
 lda (ptr),y
 asl
 ldy #73
 ora (ptr),y
 asl
 ldy #74
 ora (ptr),y
 asl
 ldy #75
 ora (ptr),y
 tax
 lda double,x
s1252 sta $fc35
 ldy #76
 lda (ptr),y
 asl
 ldy #77
 ora (ptr),y
 asl
 ldy #78
 ora (ptr),y
 asl
 ldy #79
 ora (ptr),y
 tax
 lda double,x
s1253 sta $fc3d
 ldy #80
 lda (ptr),y
 asl
 ldy #81
 ora (ptr),y
 asl
 ldy #82
 ora (ptr),y
 asl
 ldy #83
 ora (ptr),y
 tax
 lda double,x
s1254 sta $fc45
 ldy #84
 lda (ptr),y
 asl
 ldy #85
 ora (ptr),y
 asl
 ldy #86
 ora (ptr),y
 asl
 ldy #87
 ora (ptr),y
 tax
 lda double,x
s1255 sta $fc4d
 ldy #89
 lda (ptr),y
 asl
 ldy #90
 ora (ptr),y
 asl
 ldy #91
 ora (ptr),y
 asl
 ldy #92
 ora (ptr),y
 tax
 lda double,x
s1256 sta $fc55
 ldy #93
 lda (ptr),y
 asl
 ldy #94
 ora (ptr),y
 asl
 ldy #95
 ora (ptr),y
 asl
 ldy #96
 ora (ptr),y
 tax
 lda double,x
s1257 sta $fc5d
 ldy #97
 lda (ptr),y
 asl
 ldy #98
 ora (ptr),y
 asl
 ldy #99
 ora (ptr),y
 asl
 ldy #100
 ora (ptr),y
 tax
 lda double,x
s1258 sta $fc65
 ldy #101
 lda (ptr),y
 asl
 ldy #102
 ora (ptr),y
 asl
 ldy #103
 ora (ptr),y
 asl
 ldy #104
 ora (ptr),y
 tax
 lda double,x
s1259 sta $fc6d
 ldy #105
 lda (ptr),y
 asl
 ldy #106
 ora (ptr),y
 asl
 ldy #107
 ora (ptr),y
 asl
 ldy #108
 ora (ptr),y
 tax
 lda double,x
s1260 sta $fc75
 ldy #109
 lda (ptr),y
 asl
 ldy #110
 ora (ptr),y
 asl
 ldy #111
 ora (ptr),y
 asl
 ldy #112
 ora (ptr),y
 tax
 lda double,x
s1261 sta $fc7d
 ldy #113
 lda (ptr),y
 asl
 ldy #114
 ora (ptr),y
 asl
 ldy #115
 ora (ptr),y
 asl
 ldy #116
 ora (ptr),y
 tax
 lda double,x
s1262 sta $fc85
 ldy #117
 lda (ptr),y
 asl
 ldy #118
 ora (ptr),y
 asl
 ldy #119
 ora (ptr),y
 asl
 ldy #120
 ora (ptr),y
 tax
 lda double,x
s1263 sta $fc8d
 ldy #121
 lda (ptr),y
 asl
 ldy #122
 ora (ptr),y
 asl
 ldy #123
 ora (ptr),y
 asl
 ldy #124
 ora (ptr),y
 tax
 lda double,x
s1264 sta $fc95
 ldy #125
 lda (ptr),y
 asl
 ldy #126
 ora (ptr),y
 asl
 ldy #127
 ora (ptr),y
 asl
 tax
 lda double,x
s1265 sta $fc9d
 ldy #0
 lda (ptr),y
 asl
 ldy #1
 ora (ptr),y
 asl
 ldy #2
 ora (ptr),y
 tax
 lda double,x
s1266 sta $fba6
 ldy #3
 lda (ptr),y
 asl
 ldy #4
 ora (ptr),y
 asl
 ldy #5
 ora (ptr),y
 asl
 ldy #6
 ora (ptr),y
 tax
 lda double,x
s1267 sta $fbae
 ldy #7
 lda (ptr),y
 asl
 ldy #8
 ora (ptr),y
 asl
 ldy #9
 ora (ptr),y
 asl
 ldy #10
 ora (ptr),y
 tax
 lda double,x
s1268 sta $fbb6
 ldy #11
 lda (ptr),y
 asl
 ldy #12
 ora (ptr),y
 asl
 ldy #13
 ora (ptr),y
 asl
 ldy #14
 ora (ptr),y
 tax
 lda double,x
s1269 sta $fbbe
 ldy #16
 lda (ptr),y
 asl
 ldy #17
 ora (ptr),y
 asl
 ldy #18
 ora (ptr),y
 asl
 ldy #19
 ora (ptr),y
 tax
 lda double,x
s1270 sta $fbc6
 ldy #20
 lda (ptr),y
 asl
 ldy #21
 ora (ptr),y
 asl
 ldy #22
 ora (ptr),y
 asl
 ldy #23
 ora (ptr),y
 tax
 lda double,x
s1271 sta $fbce
 ldy #24
 lda (ptr),y
 asl
 ldy #25
 ora (ptr),y
 asl
 ldy #26
 ora (ptr),y
 asl
 ldy #27
 ora (ptr),y
 tax
 lda double,x
s1272 sta $fbd6
 ldy #28
 lda (ptr),y
 asl
 ldy #29
 ora (ptr),y
 asl
 ldy #30
 ora (ptr),y
 asl
 ldy #31
 ora (ptr),y
 tax
 lda double,x
s1273 sta $fbde
 ldy #32
 lda (ptr),y
 asl
 ldy #33
 ora (ptr),y
 asl
 ldy #34
 ora (ptr),y
 asl
 ldy #35
 ora (ptr),y
 tax
 lda double,x
s1274 sta $fbe6
 ldy #36
 lda (ptr),y
 asl
 ldy #37
 ora (ptr),y
 asl
 ldy #38
 ora (ptr),y
 asl
 ldy #39
 ora (ptr),y
 tax
 lda double,x
s1275 sta $fbee
 ldy #40
 lda (ptr),y
 asl
 ldy #41
 ora (ptr),y
 asl
 ldy #42
 ora (ptr),y
 asl
 ldy #43
 ora (ptr),y
 tax
 lda double,x
s1276 sta $fbf6
 ldy #44
 lda (ptr),y
 asl
 ldy #45
 ora (ptr),y
 asl
 ldy #46
 ora (ptr),y
 asl
 ldy #47
 ora (ptr),y
 tax
 lda double,x
s1277 sta $fbfe
 ldy #48
 lda (ptr),y
 asl
 ldy #49
 ora (ptr),y
 asl
 ldy #50
 ora (ptr),y
 asl
 ldy #51
 ora (ptr),y
 tax
 lda double,x
s1278 sta $fc06
 ldy #52
 lda (ptr),y
 asl
 ldy #53
 ora (ptr),y
 asl
 ldy #54
 ora (ptr),y
 asl
 ldy #55
 ora (ptr),y
 tax
 lda double,x
s1279 sta $fc0e
 ldy #56
 lda (ptr),y
 asl
 ldy #57
 ora (ptr),y
 asl
 ldy #58
 ora (ptr),y
 asl
 ldy #59
 ora (ptr),y
 tax
 lda double,x
s1280 sta $fc16
 ldy #60
 lda (ptr),y
 asl
 ldy #61
 ora (ptr),y
 asl
 ldy #62
 ora (ptr),y
 asl
 ldy #63
 ora (ptr),y
 tax
 lda double,x
s1281 sta $fc1e
 ldy #64
 lda (ptr),y
 asl
 ldy #65
 ora (ptr),y
 asl
 ldy #66
 ora (ptr),y
 asl
 ldy #67
 ora (ptr),y
 tax
 lda double,x
s1282 sta $fc26
 ldy #68
 lda (ptr),y
 asl
 ldy #69
 ora (ptr),y
 asl
 ldy #70
 ora (ptr),y
 asl
 ldy #71
 ora (ptr),y
 tax
 lda double,x
s1283 sta $fc2e
 ldy #72
 lda (ptr),y
 asl
 ldy #73
 ora (ptr),y
 asl
 ldy #74
 ora (ptr),y
 asl
 ldy #75
 ora (ptr),y
 tax
 lda double,x
s1284 sta $fc36
 ldy #76
 lda (ptr),y
 asl
 ldy #77
 ora (ptr),y
 asl
 ldy #78
 ora (ptr),y
 asl
 ldy #79
 ora (ptr),y
 tax
 lda double,x
s1285 sta $fc3e
 ldy #80
 lda (ptr),y
 asl
 ldy #81
 ora (ptr),y
 asl
 ldy #82
 ora (ptr),y
 asl
 ldy #83
 ora (ptr),y
 tax
 lda double,x
s1286 sta $fc46
 ldy #84
 lda (ptr),y
 asl
 ldy #85
 ora (ptr),y
 asl
 ldy #86
 ora (ptr),y
 asl
 ldy #87
 ora (ptr),y
 tax
 lda double,x
s1287 sta $fc4e
 ldy #88
 lda (ptr),y
 asl
 ldy #89
 ora (ptr),y
 asl
 ldy #90
 ora (ptr),y
 asl
 ldy #91
 ora (ptr),y
 tax
 lda double,x
s1288 sta $fc56
 ldy #92
 lda (ptr),y
 asl
 ldy #93
 ora (ptr),y
 asl
 ldy #94
 ora (ptr),y
 asl
 ldy #95
 ora (ptr),y
 tax
 lda double,x
s1289 sta $fc5e
 ldy #96
 lda (ptr),y
 asl
 ldy #97
 ora (ptr),y
 asl
 ldy #98
 ora (ptr),y
 asl
 ldy #99
 ora (ptr),y
 tax
 lda double,x
s1290 sta $fc66
 ldy #100
 lda (ptr),y
 asl
 ldy #101
 ora (ptr),y
 asl
 ldy #102
 ora (ptr),y
 asl
 ldy #103
 ora (ptr),y
 tax
 lda double,x
s1291 sta $fc6e
 ldy #104
 lda (ptr),y
 asl
 ldy #105
 ora (ptr),y
 asl
 ldy #106
 ora (ptr),y
 asl
 ldy #107
 ora (ptr),y
 tax
 lda double,x
s1292 sta $fc76
 ldy #108
 lda (ptr),y
 asl
 ldy #109
 ora (ptr),y
 asl
 ldy #110
 ora (ptr),y
 asl
 ldy #111
 ora (ptr),y
 tax
 lda double,x
s1293 sta $fc7e
 ldy #113
 lda (ptr),y
 asl
 ldy #114
 ora (ptr),y
 asl
 ldy #115
 ora (ptr),y
 asl
 ldy #116
 ora (ptr),y
 tax
 lda double,x
s1294 sta $fc86
 ldy #117
 lda (ptr),y
 asl
 ldy #118
 ora (ptr),y
 asl
 ldy #119
 ora (ptr),y
 asl
 ldy #120
 ora (ptr),y
 tax
 lda double,x
s1295 sta $fc8e
 ldy #121
 lda (ptr),y
 asl
 ldy #122
 ora (ptr),y
 asl
 ldy #123
 ora (ptr),y
 asl
 ldy #124
 ora (ptr),y
 tax
 lda double,x
s1296 sta $fc96
 ldy #125
 lda (ptr),y
 asl
 ldy #126
 ora (ptr),y
 asl
 ldy #127
 ora (ptr),y
 asl
 tax
 lda double,x
s1297 sta $fc9e
 lda head
 sec
 sbc #0
 and #63
 tax
 lda rlo,x
 sta ptr
 lda rhi,x
 sta ptr+1
 ldy #0
 lda (ptr),y
 asl
 ldy #1
 ora (ptr),y
 asl
 ldy #2
 ora (ptr),y
 asl
 ldy #3
 ora (ptr),y
 tax
 lda double,x
s1298 sta $fba7
 ldy #4
 lda (ptr),y
 asl
 ldy #5
 ora (ptr),y
 asl
 ldy #6
 ora (ptr),y
 asl
 ldy #7
 ora (ptr),y
 tax
 lda double,x
s1299 sta $fbaf
 ldy #8
 lda (ptr),y
 asl
 ldy #9
 ora (ptr),y
 asl
 ldy #10
 ora (ptr),y
 asl
 ldy #11
 ora (ptr),y
 tax
 lda double,x
s1300 sta $fbb7
 ldy #12
 lda (ptr),y
 asl
 ldy #13
 ora (ptr),y
 asl
 ldy #14
 ora (ptr),y
 asl
 ldy #15
 ora (ptr),y
 tax
 lda double,x
s1301 sta $fbbf
 ldy #16
 lda (ptr),y
 asl
 ldy #17
 ora (ptr),y
 asl
 ldy #18
 ora (ptr),y
 asl
 ldy #19
 ora (ptr),y
 tax
 lda double,x
s1302 sta $fbc7
 ldy #20
 lda (ptr),y
 asl
 ldy #21
 ora (ptr),y
 asl
 ldy #22
 ora (ptr),y
 asl
 ldy #23
 ora (ptr),y
 tax
 lda double,x
s1303 sta $fbcf
 ldy #24
 lda (ptr),y
 asl
 ldy #25
 ora (ptr),y
 asl
 ldy #26
 ora (ptr),y
 asl
 ldy #27
 ora (ptr),y
 tax
 lda double,x
s1304 sta $fbd7
 ldy #28
 lda (ptr),y
 asl
 ldy #29
 ora (ptr),y
 asl
 ldy #30
 ora (ptr),y
 asl
 ldy #31
 ora (ptr),y
 tax
 lda double,x
s1305 sta $fbdf
 ldy #32
 lda (ptr),y
 asl
 ldy #33
 ora (ptr),y
 asl
 ldy #34
 ora (ptr),y
 asl
 ldy #35
 ora (ptr),y
 tax
 lda double,x
s1306 sta $fbe7
 ldy #36
 lda (ptr),y
 asl
 ldy #37
 ora (ptr),y
 asl
 ldy #38
 ora (ptr),y
 asl
 ldy #39
 ora (ptr),y
 tax
 lda double,x
s1307 sta $fbef
 ldy #40
 lda (ptr),y
 asl
 ldy #41
 ora (ptr),y
 asl
 ldy #42
 ora (ptr),y
 asl
 ldy #43
 ora (ptr),y
 tax
 lda double,x
s1308 sta $fbf7
 ldy #44
 lda (ptr),y
 asl
 ldy #45
 ora (ptr),y
 asl
 ldy #46
 ora (ptr),y
 asl
 ldy #47
 ora (ptr),y
 tax
 lda double,x
s1309 sta $fbff
 ldy #48
 lda (ptr),y
 asl
 ldy #49
 ora (ptr),y
 asl
 ldy #50
 ora (ptr),y
 asl
 ldy #51
 ora (ptr),y
 tax
 lda double,x
s1310 sta $fc07
 ldy #52
 lda (ptr),y
 asl
 ldy #53
 ora (ptr),y
 asl
 ldy #54
 ora (ptr),y
 asl
 ldy #55
 ora (ptr),y
 tax
 lda double,x
s1311 sta $fc0f
 ldy #56
 lda (ptr),y
 asl
 ldy #57
 ora (ptr),y
 asl
 ldy #58
 ora (ptr),y
 asl
 ldy #59
 ora (ptr),y
 tax
 lda double,x
s1312 sta $fc17
 ldy #60
 lda (ptr),y
 asl
 ldy #61
 ora (ptr),y
 asl
 ldy #62
 ora (ptr),y
 asl
 ldy #63
 ora (ptr),y
 tax
 lda double,x
s1313 sta $fc1f
 ldy #64
 lda (ptr),y
 asl
 ldy #65
 ora (ptr),y
 asl
 ldy #66
 ora (ptr),y
 asl
 ldy #67
 ora (ptr),y
 tax
 lda double,x
s1314 sta $fc27
 ldy #68
 lda (ptr),y
 asl
 ldy #69
 ora (ptr),y
 asl
 ldy #70
 ora (ptr),y
 asl
 ldy #71
 ora (ptr),y
 tax
 lda double,x
s1315 sta $fc2f
 ldy #72
 lda (ptr),y
 asl
 ldy #73
 ora (ptr),y
 asl
 ldy #74
 ora (ptr),y
 asl
 ldy #75
 ora (ptr),y
 tax
 lda double,x
s1316 sta $fc37
 ldy #76
 lda (ptr),y
 asl
 ldy #77
 ora (ptr),y
 asl
 ldy #78
 ora (ptr),y
 asl
 ldy #79
 ora (ptr),y
 tax
 lda double,x
s1317 sta $fc3f
 ldy #80
 lda (ptr),y
 asl
 ldy #81
 ora (ptr),y
 asl
 ldy #82
 ora (ptr),y
 asl
 ldy #83
 ora (ptr),y
 tax
 lda double,x
s1318 sta $fc47
 ldy #84
 lda (ptr),y
 asl
 ldy #85
 ora (ptr),y
 asl
 ldy #86
 ora (ptr),y
 asl
 ldy #87
 ora (ptr),y
 tax
 lda double,x
s1319 sta $fc4f
 ldy #88
 lda (ptr),y
 asl
 ldy #89
 ora (ptr),y
 asl
 ldy #90
 ora (ptr),y
 asl
 ldy #91
 ora (ptr),y
 tax
 lda double,x
s1320 sta $fc57
 ldy #92
 lda (ptr),y
 asl
 ldy #93
 ora (ptr),y
 asl
 ldy #94
 ora (ptr),y
 asl
 ldy #95
 ora (ptr),y
 tax
 lda double,x
s1321 sta $fc5f
 ldy #96
 lda (ptr),y
 asl
 ldy #97
 ora (ptr),y
 asl
 ldy #98
 ora (ptr),y
 asl
 ldy #99
 ora (ptr),y
 tax
 lda double,x
s1322 sta $fc67
 ldy #100
 lda (ptr),y
 asl
 ldy #101
 ora (ptr),y
 asl
 ldy #102
 ora (ptr),y
 asl
 ldy #103
 ora (ptr),y
 tax
 lda double,x
s1323 sta $fc6f
 ldy #104
 lda (ptr),y
 asl
 ldy #105
 ora (ptr),y
 asl
 ldy #106
 ora (ptr),y
 asl
 ldy #107
 ora (ptr),y
 tax
 lda double,x
s1324 sta $fc77
 ldy #108
 lda (ptr),y
 asl
 ldy #109
 ora (ptr),y
 asl
 ldy #110
 ora (ptr),y
 asl
 ldy #111
 ora (ptr),y
 tax
 lda double,x
s1325 sta $fc7f
 ldy #112
 lda (ptr),y
 asl
 ldy #113
 ora (ptr),y
 asl
 ldy #114
 ora (ptr),y
 asl
 ldy #115
 ora (ptr),y
 tax
 lda double,x
s1326 sta $fc87
 ldy #116
 lda (ptr),y
 asl
 ldy #117
 ora (ptr),y
 asl
 ldy #118
 ora (ptr),y
 asl
 ldy #119
 ora (ptr),y
 tax
 lda double,x
s1327 sta $fc8f
 ldy #120
 lda (ptr),y
 asl
 ldy #121
 ora (ptr),y
 asl
 ldy #122
 ora (ptr),y
 asl
 ldy #123
 ora (ptr),y
 tax
 lda double,x
s1328 sta $fc97
 ldy #124
 lda (ptr),y
 asl
 ldy #125
 ora (ptr),y
 asl
 ldy #126
 ora (ptr),y
 asl
 ldy #127
 ora (ptr),y
 tax
 lda double,x
s1329 sta $fc9f
 rts
patch2
 lda back
 eor #$fa
 sta s1053+2
 sta s1054+2
 sta s1055+2
 sta s1056+2
 sta s1057+2
 sta s1058+2
 sta s1059+2
 sta s1060+2
 sta s1061+2
 sta s1062+2
 sta s1063+2
 sta s1064+2
 sta s1065+2
 sta s1066+2
 lda back
 eor #$fb
 sta s864+2
 sta s865+2
 sta s866+2
 sta s867+2
 sta s868+2
 sta s869+2
 sta s870+2
 sta s871+2
 sta s872+2
 sta s873+2
 sta s892+2
 sta s893+2
 sta s894+2
 sta s895+2
 sta s896+2
 sta s897+2
 sta s898+2
 sta s899+2
 sta s900+2
 sta s901+2
 sta s920+2
 sta s921+2
 sta s922+2
 sta s923+2
 sta s924+2
 sta s925+2
 sta s926+2
 sta s927+2
 sta s928+2
 sta s929+2
 sta s948+2
 sta s949+2
 sta s950+2
 sta s951+2
 sta s952+2
 sta s953+2
 sta s954+2
 sta s955+2
 sta s956+2
 sta s957+2
 sta s977+2
 sta s978+2
 sta s979+2
 sta s980+2
 sta s981+2
 sta s982+2
 sta s983+2
 sta s984+2
 sta s985+2
 sta s986+2
 sta s987+2
 sta s1007+2
 sta s1008+2
 sta s1009+2
 sta s1010+2
 sta s1011+2
 sta s1012+2
 sta s1013+2
 sta s1014+2
 sta s1015+2
 sta s1016+2
 sta s1017+2
 sta s1037+2
 sta s1038+2
 sta s1039+2
 sta s1040+2
 sta s1041+2
 sta s1042+2
 sta s1043+2
 sta s1044+2
 sta s1045+2
 sta s1046+2
 sta s1047+2
 sta s1067+2
 sta s1068+2
 sta s1069+2
 sta s1070+2
 sta s1071+2
 sta s1072+2
 sta s1073+2
 sta s1074+2
 sta s1075+2
 sta s1076+2
 sta s1077+2
 sta s1078+2
 sta s1079+2
 sta s1080+2
 sta s1081+2
 sta s1082+2
 sta s1083+2
 sta s1084+2
 sta s1085+2
 sta s1086+2
 sta s1087+2
 sta s1088+2
 sta s1108+2
 sta s1109+2
 sta s1110+2
 sta s1111+2
 sta s1112+2
 sta s1113+2
 sta s1114+2
 sta s1115+2
 sta s1116+2
 sta s1117+2
 sta s1118+2
 sta s1138+2
 sta s1139+2
 sta s1140+2
 sta s1141+2
 sta s1142+2
 sta s1143+2
 sta s1144+2
 sta s1145+2
 sta s1146+2
 sta s1147+2
 sta s1148+2
 sta s1149+2
 sta s1170+2
 sta s1171+2
 sta s1172+2
 sta s1173+2
 sta s1174+2
 sta s1175+2
 sta s1176+2
 sta s1177+2
 sta s1178+2
 sta s1179+2
 sta s1180+2
 sta s1181+2
 sta s1202+2
 sta s1203+2
 sta s1204+2
 sta s1205+2
 sta s1206+2
 sta s1207+2
 sta s1208+2
 sta s1209+2
 sta s1210+2
 sta s1211+2
 sta s1212+2
 sta s1213+2
 sta s1234+2
 sta s1235+2
 sta s1236+2
 sta s1237+2
 sta s1238+2
 sta s1239+2
 sta s1240+2
 sta s1241+2
 sta s1242+2
 sta s1243+2
 sta s1244+2
 sta s1245+2
 sta s1266+2
 sta s1267+2
 sta s1268+2
 sta s1269+2
 sta s1270+2
 sta s1271+2
 sta s1272+2
 sta s1273+2
 sta s1274+2
 sta s1275+2
 sta s1276+2
 sta s1277+2
 sta s1298+2
 sta s1299+2
 sta s1300+2
 sta s1301+2
 sta s1302+2
 sta s1303+2
 sta s1304+2
 sta s1305+2
 sta s1306+2
 sta s1307+2
 sta s1308+2
 sta s1309+2
 lda back
 eor #$fc
 sta s1089+2
 sta s1090+2
 sta s1091+2
 sta s1092+2
 sta s1093+2
 sta s1094+2
 sta s1095+2
 sta s1096+2
 sta s1097+2
 sta s1098+2
 sta s1099+2
 sta s1100+2
 sta s1101+2
 sta s1102+2
 sta s1103+2
 sta s1104+2
 sta s1105+2
 sta s1106+2
 sta s1107+2
 sta s1119+2
 sta s1120+2
 sta s1121+2
 sta s1122+2
 sta s1123+2
 sta s1124+2
 sta s1125+2
 sta s1126+2
 sta s1127+2
 sta s1128+2
 sta s1129+2
 sta s1130+2
 sta s1131+2
 sta s1132+2
 sta s1133+2
 sta s1134+2
 sta s1135+2
 sta s1136+2
 sta s1137+2
 sta s1150+2
 sta s1151+2
 sta s1152+2
 sta s1153+2
 sta s1154+2
 sta s1155+2
 sta s1156+2
 sta s1157+2
 sta s1158+2
 sta s1159+2
 sta s1160+2
 sta s1161+2
 sta s1162+2
 sta s1163+2
 sta s1164+2
 sta s1165+2
 sta s1166+2
 sta s1167+2
 sta s1168+2
 sta s1169+2
 sta s1182+2
 sta s1183+2
 sta s1184+2
 sta s1185+2
 sta s1186+2
 sta s1187+2
 sta s1188+2
 sta s1189+2
 sta s1190+2
 sta s1191+2
 sta s1192+2
 sta s1193+2
 sta s1194+2
 sta s1195+2
 sta s1196+2
 sta s1197+2
 sta s1198+2
 sta s1199+2
 sta s1200+2
 sta s1201+2
 sta s1214+2
 sta s1215+2
 sta s1216+2
 sta s1217+2
 sta s1218+2
 sta s1219+2
 sta s1220+2
 sta s1221+2
 sta s1222+2
 sta s1223+2
 sta s1224+2
 sta s1225+2
 sta s1226+2
 sta s1227+2
 sta s1228+2
 sta s1229+2
 sta s1230+2
 sta s1231+2
 sta s1232+2
 sta s1233+2
 sta s1246+2
 sta s1247+2
 sta s1248+2
 sta s1249+2
 sta s1250+2
 sta s1251+2
 sta s1252+2
 sta s1253+2
 sta s1254+2
 sta s1255+2
 sta s1256+2
 sta s1257+2
 sta s1258+2
 sta s1259+2
 sta s1260+2
 sta s1261+2
 sta s1262+2
 sta s1263+2
 sta s1264+2
 sta s1265+2
 sta s1278+2
 sta s1279+2
 sta s1280+2
 sta s1281+2
 sta s1282+2
 sta s1283+2
 sta s1284+2
 sta s1285+2
 sta s1286+2
 sta s1287+2
 sta s1288+2
 sta s1289+2
 sta s1290+2
 sta s1291+2
 sta s1292+2
 sta s1293+2
 sta s1294+2
 sta s1295+2
 sta s1296+2
 sta s1297+2
 sta s1310+2
 sta s1311+2
 sta s1312+2
 sta s1313+2
 sta s1314+2
 sta s1315+2
 sta s1316+2
 sta s1317+2
 sta s1318+2
 sta s1319+2
 sta s1320+2
 sta s1321+2
 sta s1322+2
 sta s1323+2
 sta s1324+2
 sta s1325+2
 sta s1326+2
 sta s1327+2
 sta s1328+2
 sta s1329+2
 rts
rlo .byte <(buf+0),<(buf+128),<(buf+256),<(buf+384),<(buf+512),<(buf+640),<(buf+768),<(buf+896),<(buf+1024),<(buf+1152),<(buf+1280),<(buf+1408),<(buf+1536),<(buf+1664),<(buf+1792),<(buf+1920),<(buf+2048),<(buf+2176),<(buf+2304),<(buf+2432),<(buf+2560),<(buf+2688),<(buf+2816),<(buf+2944),<(buf+3072),<(buf+3200),<(buf+3328),<(buf+3456),<(buf+3584),<(buf+3712),<(buf+3840),<(buf+3968),<(buf+4096),<(buf+4224),<(buf+4352),<(buf+4480),<(buf+4608),<(buf+4736),<(buf+4864),<(buf+4992),<(buf+5120),<(buf+5248),<(buf+5376),<(buf+5504),<(buf+5632),<(buf+5760),<(buf+5888),<(buf+6016),<(buf+6144),<(buf+6272),<(buf+6400),<(buf+6528),<(buf+6656),<(buf+6784),<(buf+6912),<(buf+7040),<(buf+7168),<(buf+7296),<(buf+7424),<(buf+7552),<(buf+7680),<(buf+7808),<(buf+7936),<(buf+8064)
rhi .byte >(buf+0),>(buf+128),>(buf+256),>(buf+384),>(buf+512),>(buf+640),>(buf+768),>(buf+896),>(buf+1024),>(buf+1152),>(buf+1280),>(buf+1408),>(buf+1536),>(buf+1664),>(buf+1792),>(buf+1920),>(buf+2048),>(buf+2176),>(buf+2304),>(buf+2432),>(buf+2560),>(buf+2688),>(buf+2816),>(buf+2944),>(buf+3072),>(buf+3200),>(buf+3328),>(buf+3456),>(buf+3584),>(buf+3712),>(buf+3840),>(buf+3968),>(buf+4096),>(buf+4224),>(buf+4352),>(buf+4480),>(buf+4608),>(buf+4736),>(buf+4864),>(buf+4992),>(buf+5120),>(buf+5248),>(buf+5376),>(buf+5504),>(buf+5632),>(buf+5760),>(buf+5888),>(buf+6016),>(buf+6144),>(buf+6272),>(buf+6400),>(buf+6528),>(buf+6656),>(buf+6784),>(buf+6912),>(buf+7040),>(buf+7168),>(buf+7296),>(buf+7424),>(buf+7552),>(buf+7680),>(buf+7808),>(buf+7936),>(buf+8064)
double .byte 0,3,12,15,48,51,60,63,192,195,204,207,240,243,252,255
NSTAR = 80
stlo .byte 35,75,89,84,250,156,195,83,93,230,46,223,103,240,47,98,206,117,93,69,82,87,39,88,157,105,167,54,96,95,47,150,99,174,46,95,25,186,38,207,109,228,113,57,85,43,125,149,33,89,227,244,58,40,42,177,39,26,167,228,65,178,45,150,255,219,16,250,77,58,17,206,9,128,30,27,21,133,138,219
sthi .byte 227,237,225,226,235,241,228,225,232,227,234,224,226,236,225,236,224,224,241,229,227,226,230,241,225,236,230,234,235,235,233,232,233,242,231,228,238,225,230,233,238,229,226,234,227,227,232,236,239,236,230,235,236,226,229,238,224,237,237,229,242,224,231,235,232,227,227,231,242,226,233,234,242,240,241,230,231,228,225,226
stbit .byte 4,32,128,32,16,4,16,16,2,16,2,64,64,32,32,1,16,64,4,8,2,8,8,2,8,64,128,64,128,2,64,128,128,16,128,64,8,8,2,8,1,4,1,8,2,1,32,8,1,4,128,16,2,64,1,32,64,2,1,8,4,64,8,2,16,2,16,2,128,2,4,4,2,2,8,64,8,32,4,32
text
 .byte 32,32,32,5,16,9,19,15,4,5,32,9,22,32,32,32
 .byte 32,1,32,14,5,23,32,5,14,19,5,13,2,12,5,32
 .byte 32,32,32,32,32,32,32,32,32,32,32,32,32,32,32,32
 .byte 32,9,14,32,1,32,16,5,18,9,15,4,32,15,6,32
 .byte 32,19,12,15,23,32,19,1,13,16,12,9,14,7,46,32
 .byte 18,5,2,5,12,32,18,5,16,12,9,3,1,19,44,32
 .byte 19,20,18,9,11,9,14,7,32,6,18,15,13,32,1,32
 .byte 32,8,9,4,4,5,14,32,2,1,19,9,14,44,32,32
 .byte 32,32,8,1,22,5,32,3,18,15,19,19,5,4,32,32
 .byte 20,8,5,9,18,32,6,9,18,19,20,32,6,18,5,5
 .byte 5,14,5,18,7,25,32,2,1,18,18,9,5,18,46,32
 .byte 32,32,32,32,32,32,32,32,32,32,32,32,32,32,32,32
 .byte 4,21,18,9,14,7,32,20,8,5,32,18,21,14,44,32
 .byte 18,5,2,5,12,32,19,16,9,5,19,32,20,15,15,11
 .byte 20,8,5,32,16,12,1,14,19,32,20,15,32,20,8,5
 .byte 32,21,12,20,9,13,1,20,5,32,6,15,18,3,5,32
 .byte 32,32,32,6,9,5,12,4,46,46,46,46,32,32,32,32
 .byte 32,32,32,32,32,32,32,32,32,32,32,32,32,32,32,32
 .byte 32,32,32,32,32,32,32,32,32,32,32,32,32,32,32,32
 .byte 32,32,32,32,32,32,32,32,32,32,32,32,32,32,32,32
 .byte 32,32,32,32,32,32,32,32,32,32,32,32,32,32,32,32
 .byte 32,32,32,32,32,32,32,32,32,32,32,32,32,32,32,32
 .byte 32,32,32,32,32,32,32,32,32,32,32,32,32,32,32,32
textend
 .cerror * > $a000, "code too big"
* = $c400
patch1
 lda back
 eor #$f4
 sta s0+2
 sta s1+2
 sta s2+2
 sta s3+2
 sta s4+2
 sta s5+2
 sta s6+2
 sta s7+2
 sta s8+2
 sta s9+2
 sta s10+2
 sta s11+2
 sta s12+2
 sta s13+2
 sta s14+2
 sta s15+2
 sta s16+2
 sta s17+2
 sta s18+2
 sta s19+2
 sta s20+2
 sta s21+2
 sta s22+2
 sta s23+2
 sta s24+2
 sta s25+2
 sta s26+2
 sta s27+2
 sta s28+2
 sta s29+2
 sta s30+2
 sta s31+2
 sta s32+2
 sta s33+2
 sta s34+2
 sta s35+2
 sta s36+2
 sta s37+2
 sta s38+2
 sta s39+2
 sta s40+2
 sta s41+2
 sta s42+2
 sta s43+2
 sta s44+2
 sta s45+2
 sta s46+2
 sta s47+2
 sta s48+2
 sta s49+2
 sta s50+2
 sta s51+2
 sta s52+2
 sta s53+2
 sta s54+2
 sta s55+2
 sta s56+2
 sta s57+2
 sta s58+2
 sta s59+2
 sta s60+2
 sta s61+2
 sta s62+2
 sta s63+2
 sta s64+2
 sta s65+2
 sta s66+2
 sta s67+2
 sta s68+2
 sta s69+2
 sta s70+2
 sta s71+2
 sta s72+2
 sta s73+2
 sta s74+2
 sta s75+2
 sta s76+2
 sta s77+2
 sta s78+2
 sta s79+2
 sta s80+2
 sta s81+2
 sta s82+2
 sta s83+2
 sta s84+2
 sta s85+2
 sta s86+2
 sta s87+2
 sta s88+2
 sta s89+2
 sta s90+2
 sta s91+2
 sta s92+2
 sta s93+2
 sta s94+2
 sta s95+2
 sta s96+2
 sta s97+2
 sta s98+2
 sta s99+2
 sta s100+2
 sta s101+2
 sta s102+2
 sta s103+2
 sta s104+2
 sta s105+2
 sta s106+2
 sta s107+2
 sta s108+2
 sta s109+2
 sta s110+2
 sta s111+2
 sta s112+2
 sta s113+2
 sta s114+2
 sta s115+2
 sta s116+2
 sta s117+2
 sta s118+2
 sta s119+2
 sta s120+2
 sta s121+2
 sta s122+2
 sta s123+2
 sta s124+2
 sta s125+2
 sta s126+2
 sta s127+2
 lda back
 eor #$f5
 sta s128+2
 sta s129+2
 sta s130+2
 sta s131+2
 sta s132+2
 sta s133+2
 sta s134+2
 sta s135+2
 sta s136+2
 sta s137+2
 sta s138+2
 sta s139+2
 sta s140+2
 sta s146+2
 sta s147+2
 sta s148+2
 sta s149+2
 sta s150+2
 sta s151+2
 sta s152+2
 sta s153+2
 sta s154+2
 sta s155+2
 sta s156+2
 sta s157+2
 sta s158+2
 sta s164+2
 sta s165+2
 sta s166+2
 sta s167+2
 sta s168+2
 sta s169+2
 sta s170+2
 sta s171+2
 sta s172+2
 sta s173+2
 sta s174+2
 sta s175+2
 sta s176+2
 sta s182+2
 sta s183+2
 sta s184+2
 sta s185+2
 sta s186+2
 sta s187+2
 sta s188+2
 sta s189+2
 sta s190+2
 sta s191+2
 sta s192+2
 sta s193+2
 sta s194+2
 sta s200+2
 sta s201+2
 sta s202+2
 sta s203+2
 sta s204+2
 sta s205+2
 sta s206+2
 sta s207+2
 sta s208+2
 sta s209+2
 sta s210+2
 sta s211+2
 sta s212+2
 sta s218+2
 sta s219+2
 sta s220+2
 sta s221+2
 sta s222+2
 sta s223+2
 sta s224+2
 sta s225+2
 sta s226+2
 sta s227+2
 sta s228+2
 sta s229+2
 sta s230+2
 sta s231+2
 sta s238+2
 sta s239+2
 sta s240+2
 sta s241+2
 sta s242+2
 sta s243+2
 sta s244+2
 sta s245+2
 sta s246+2
 sta s247+2
 sta s248+2
 sta s249+2
 sta s250+2
 sta s251+2
 sta s258+2
 sta s259+2
 sta s260+2
 sta s261+2
 sta s262+2
 sta s263+2
 sta s264+2
 sta s265+2
 sta s266+2
 sta s267+2
 sta s268+2
 sta s269+2
 sta s270+2
 sta s271+2
 lda back
 eor #$f6
 sta s141+2
 sta s142+2
 sta s143+2
 sta s144+2
 sta s145+2
 sta s159+2
 sta s160+2
 sta s161+2
 sta s162+2
 sta s163+2
 sta s177+2
 sta s178+2
 sta s179+2
 sta s180+2
 sta s181+2
 sta s195+2
 sta s196+2
 sta s197+2
 sta s198+2
 sta s199+2
 sta s213+2
 sta s214+2
 sta s215+2
 sta s216+2
 sta s217+2
 sta s232+2
 sta s233+2
 sta s234+2
 sta s235+2
 sta s236+2
 sta s237+2
 sta s252+2
 sta s253+2
 sta s254+2
 sta s255+2
 sta s256+2
 sta s257+2
 sta s272+2
 sta s273+2
 sta s274+2
 sta s275+2
 sta s276+2
 sta s277+2
 sta s278+2
 sta s279+2
 sta s280+2
 sta s281+2
 sta s282+2
 sta s283+2
 sta s298+2
 sta s299+2
 sta s300+2
 sta s301+2
 sta s302+2
 sta s303+2
 sta s318+2
 sta s319+2
 sta s320+2
 sta s321+2
 sta s322+2
 sta s323+2
 sta s338+2
 sta s339+2
 sta s340+2
 sta s341+2
 sta s342+2
 sta s343+2
 sta s358+2
 sta s359+2
 sta s360+2
 sta s361+2
 sta s362+2
 sta s363+2
 sta s364+2
 sta s380+2
 sta s381+2
 sta s382+2
 sta s383+2
 sta s384+2
 sta s385+2
 sta s386+2
 sta s402+2
 sta s403+2
 sta s404+2
 sta s405+2
 sta s406+2
 sta s407+2
 sta s408+2
 sta s424+2
 sta s425+2
 sta s426+2
 sta s427+2
 sta s428+2
 sta s429+2
 sta s430+2
 lda back
 eor #$f7
 sta s284+2
 sta s285+2
 sta s286+2
 sta s287+2
 sta s288+2
 sta s289+2
 sta s290+2
 sta s291+2
 sta s292+2
 sta s293+2
 sta s294+2
 sta s295+2
 sta s296+2
 sta s297+2
 sta s304+2
 sta s305+2
 sta s306+2
 sta s307+2
 sta s308+2
 sta s309+2
 sta s310+2
 sta s311+2
 sta s312+2
 sta s313+2
 sta s314+2
 sta s315+2
 sta s316+2
 sta s317+2
 sta s324+2
 sta s325+2
 sta s326+2
 sta s327+2
 sta s328+2
 sta s329+2
 sta s330+2
 sta s331+2
 sta s332+2
 sta s333+2
 sta s334+2
 sta s335+2
 sta s336+2
 sta s337+2
 sta s344+2
 sta s345+2
 sta s346+2
 sta s347+2
 sta s348+2
 sta s349+2
 sta s350+2
 sta s351+2
 sta s352+2
 sta s353+2
 sta s354+2
 sta s355+2
 sta s356+2
 sta s357+2
 sta s365+2
 sta s366+2
 sta s367+2
 sta s368+2
 sta s369+2
 sta s370+2
 sta s371+2
 sta s372+2
 sta s373+2
 sta s374+2
 sta s375+2
 sta s376+2
 sta s377+2
 sta s378+2
 sta s379+2
 sta s387+2
 sta s388+2
 sta s389+2
 sta s390+2
 sta s391+2
 sta s392+2
 sta s393+2
 sta s394+2
 sta s395+2
 sta s396+2
 sta s397+2
 sta s398+2
 sta s399+2
 sta s400+2
 sta s401+2
 sta s409+2
 sta s410+2
 sta s411+2
 sta s412+2
 sta s413+2
 sta s414+2
 sta s415+2
 sta s416+2
 sta s417+2
 sta s418+2
 sta s419+2
 sta s420+2
 sta s421+2
 sta s422+2
 sta s423+2
 sta s431+2
 sta s432+2
 sta s433+2
 sta s434+2
 sta s435+2
 sta s436+2
 sta s437+2
 sta s438+2
 sta s439+2
 sta s440+2
 sta s441+2
 sta s442+2
 sta s443+2
 sta s444+2
 sta s445+2
 lda back
 eor #$f8
 sta s446+2
 sta s447+2
 sta s448+2
 sta s449+2
 sta s450+2
 sta s451+2
 sta s452+2
 sta s453+2
 sta s454+2
 sta s455+2
 sta s456+2
 sta s457+2
 sta s458+2
 sta s459+2
 sta s460+2
 sta s461+2
 sta s462+2
 sta s463+2
 sta s464+2
 sta s465+2
 sta s466+2
 sta s467+2
 sta s468+2
 sta s469+2
 sta s470+2
 sta s471+2
 sta s472+2
 sta s473+2
 sta s474+2
 sta s475+2
 sta s476+2
 sta s477+2
 sta s478+2
 sta s479+2
 sta s480+2
 sta s481+2
 sta s482+2
 sta s483+2
 sta s484+2
 sta s485+2
 sta s486+2
 sta s487+2
 sta s488+2
 sta s489+2
 sta s490+2
 sta s491+2
 sta s492+2
 sta s493+2
 sta s494+2
 sta s495+2
 sta s496+2
 sta s497+2
 sta s498+2
 sta s499+2
 sta s500+2
 sta s501+2
 sta s502+2
 sta s503+2
 sta s504+2
 sta s505+2
 sta s506+2
 sta s507+2
 sta s508+2
 sta s509+2
 sta s510+2
 sta s511+2
 sta s512+2
 sta s513+2
 sta s514+2
 sta s515+2
 sta s516+2
 sta s517+2
 sta s518+2
 sta s519+2
 sta s520+2
 sta s521+2
 sta s522+2
 sta s523+2
 sta s524+2
 sta s525+2
 sta s526+2
 sta s527+2
 sta s528+2
 sta s529+2
 sta s530+2
 sta s531+2
 sta s532+2
 sta s533+2
 sta s534+2
 sta s535+2
 sta s536+2
 sta s537+2
 sta s538+2
 sta s539+2
 sta s540+2
 sta s541+2
 sta s542+2
 sta s543+2
 sta s544+2
 sta s545+2
 sta s546+2
 sta s547+2
 sta s548+2
 sta s549+2
 sta s550+2
 sta s551+2
 sta s552+2
 sta s553+2
 sta s554+2
 sta s555+2
 sta s556+2
 sta s557+2
 sta s558+2
 sta s559+2
 sta s560+2
 sta s561+2
 sta s562+2
 sta s563+2
 sta s564+2
 sta s565+2
 sta s566+2
 sta s567+2
 sta s568+2
 sta s569+2
 sta s570+2
 sta s571+2
 sta s572+2
 sta s573+2
 sta s574+2
 sta s575+2
 sta s576+2
 sta s577+2
 sta s578+2
 sta s579+2
 sta s580+2
 sta s581+2
 sta s582+2
 sta s583+2
 sta s584+2
 sta s585+2
 sta s586+2
 sta s587+2
 sta s588+2
 sta s589+2
 sta s590+2
 sta s591+2
 sta s592+2
 sta s593+2
 sta s594+2
 sta s595+2
 sta s596+2
 sta s597+2
 sta s598+2
 sta s599+2
 sta s600+2
 sta s601+2
 sta s602+2
 sta s603+2
 sta s604+2
 sta s605+2
 sta s606+2
 sta s607+2
 sta s608+2
 sta s609+2
 sta s610+2
 sta s611+2
 sta s612+2
 sta s613+2
 sta s614+2
 sta s615+2
 sta s616+2
 sta s617+2
 sta s618+2
 sta s619+2
 sta s620+2
 sta s621+2
 sta s622+2
 sta s623+2
 sta s624+2
 sta s625+2
 sta s626+2
 sta s627+2
 sta s628+2
 sta s629+2
 sta s630+2
 sta s631+2
 sta s632+2
 sta s633+2
 lda back
 eor #$f9
 sta s634+2
 sta s635+2
 sta s636+2
 sta s637+2
 sta s638+2
 sta s639+2
 sta s640+2
 sta s641+2
 sta s642+2
 sta s643+2
 sta s644+2
 sta s645+2
 sta s646+2
 sta s647+2
 sta s648+2
 sta s649+2
 sta s650+2
 sta s651+2
 sta s652+2
 sta s653+2
 sta s654+2
 sta s655+2
 sta s656+2
 sta s657+2
 sta s658+2
 sta s660+2
 sta s661+2
 sta s662+2
 sta s663+2
 sta s664+2
 sta s665+2
 sta s666+2
 sta s667+2
 sta s668+2
 sta s669+2
 sta s670+2
 sta s671+2
 sta s672+2
 sta s673+2
 sta s674+2
 sta s675+2
 sta s676+2
 sta s677+2
 sta s678+2
 sta s679+2
 sta s680+2
 sta s681+2
 sta s682+2
 sta s683+2
 sta s684+2
 sta s686+2
 sta s687+2
 sta s688+2
 sta s689+2
 sta s690+2
 sta s691+2
 sta s692+2
 sta s693+2
 sta s694+2
 sta s695+2
 sta s696+2
 sta s697+2
 sta s698+2
 sta s699+2
 sta s700+2
 sta s701+2
 sta s702+2
 sta s703+2
 sta s704+2
 sta s705+2
 sta s706+2
 sta s707+2
 sta s708+2
 sta s709+2
 sta s710+2
 sta s712+2
 sta s713+2
 sta s714+2
 sta s715+2
 sta s716+2
 sta s717+2
 sta s718+2
 sta s719+2
 sta s720+2
 sta s721+2
 sta s722+2
 sta s723+2
 sta s724+2
 sta s725+2
 sta s726+2
 sta s727+2
 sta s728+2
 sta s729+2
 sta s730+2
 sta s731+2
 sta s732+2
 sta s733+2
 sta s734+2
 sta s735+2
 sta s736+2
 sta s738+2
 sta s739+2
 sta s740+2
 sta s741+2
 sta s742+2
 sta s743+2
 sta s744+2
 sta s745+2
 sta s746+2
 sta s747+2
 sta s748+2
 sta s749+2
 sta s750+2
 sta s751+2
 sta s752+2
 sta s753+2
 sta s754+2
 sta s755+2
 sta s756+2
 sta s757+2
 sta s758+2
 sta s759+2
 sta s760+2
 sta s761+2
 sta s762+2
 sta s764+2
 sta s765+2
 sta s766+2
 sta s767+2
 sta s768+2
 sta s769+2
 sta s770+2
 sta s771+2
 sta s772+2
 sta s773+2
 sta s774+2
 sta s775+2
 sta s776+2
 sta s777+2
 sta s778+2
 sta s779+2
 sta s780+2
 sta s781+2
 sta s782+2
 sta s783+2
 sta s784+2
 sta s785+2
 sta s786+2
 sta s787+2
 sta s788+2
 sta s790+2
 sta s791+2
 sta s792+2
 sta s793+2
 sta s794+2
 sta s795+2
 sta s796+2
 sta s797+2
 sta s798+2
 sta s799+2
 sta s800+2
 sta s801+2
 sta s802+2
 sta s803+2
 sta s804+2
 sta s805+2
 sta s806+2
 sta s807+2
 sta s808+2
 sta s809+2
 sta s810+2
 sta s811+2
 sta s812+2
 sta s813+2
 sta s814+2
 sta s815+2
 sta s818+2
 sta s819+2
 sta s820+2
 sta s821+2
 sta s822+2
 sta s823+2
 sta s824+2
 sta s825+2
 sta s826+2
 sta s827+2
 sta s828+2
 sta s829+2
 sta s830+2
 sta s831+2
 sta s832+2
 sta s833+2
 sta s834+2
 sta s835+2
 sta s836+2
 sta s837+2
 sta s838+2
 sta s839+2
 sta s840+2
 sta s841+2
 sta s842+2
 sta s843+2
 lda back
 eor #$fa
 sta s659+2
 sta s685+2
 sta s711+2
 sta s737+2
 sta s763+2
 sta s789+2
 sta s816+2
 sta s817+2
 sta s844+2
 sta s845+2
 sta s846+2
 sta s847+2
 sta s848+2
 sta s849+2
 sta s850+2
 sta s851+2
 sta s852+2
 sta s853+2
 sta s854+2
 sta s855+2
 sta s856+2
 sta s857+2
 sta s858+2
 sta s859+2
 sta s860+2
 sta s861+2
 sta s862+2
 sta s863+2
 sta s874+2
 sta s875+2
 sta s876+2
 sta s877+2
 sta s878+2
 sta s879+2
 sta s880+2
 sta s881+2
 sta s882+2
 sta s883+2
 sta s884+2
 sta s885+2
 sta s886+2
 sta s887+2
 sta s888+2
 sta s889+2
 sta s890+2
 sta s891+2
 sta s902+2
 sta s903+2
 sta s904+2
 sta s905+2
 sta s906+2
 sta s907+2
 sta s908+2
 sta s909+2
 sta s910+2
 sta s911+2
 sta s912+2
 sta s913+2
 sta s914+2
 sta s915+2
 sta s916+2
 sta s917+2
 sta s918+2
 sta s919+2
 sta s930+2
 sta s931+2
 sta s932+2
 sta s933+2
 sta s934+2
 sta s935+2
 sta s936+2
 sta s937+2
 sta s938+2
 sta s939+2
 sta s940+2
 sta s941+2
 sta s942+2
 sta s943+2
 sta s944+2
 sta s945+2
 sta s946+2
 sta s947+2
 sta s958+2
 sta s959+2
 sta s960+2
 sta s961+2
 sta s962+2
 sta s963+2
 sta s964+2
 sta s965+2
 sta s966+2
 sta s967+2
 sta s968+2
 sta s969+2
 sta s970+2
 sta s971+2
 sta s972+2
 sta s973+2
 sta s974+2
 sta s975+2
 sta s976+2
 sta s988+2
 sta s989+2
 sta s990+2
 sta s991+2
 sta s992+2
 sta s993+2
 sta s994+2
 sta s995+2
 sta s996+2
 sta s997+2
 sta s998+2
 sta s999+2
 sta s1000+2
 sta s1001+2
 sta s1002+2
 sta s1003+2
 sta s1004+2
 sta s1005+2
 sta s1006+2
 sta s1018+2
 sta s1019+2
 sta s1020+2
 sta s1021+2
 sta s1022+2
 sta s1023+2
 sta s1024+2
 sta s1025+2
 sta s1026+2
 sta s1027+2
 sta s1028+2
 sta s1029+2
 sta s1030+2
 sta s1031+2
 sta s1032+2
 sta s1033+2
 sta s1034+2
 sta s1035+2
 sta s1036+2
 sta s1048+2
 sta s1049+2
 sta s1050+2
 sta s1051+2
 sta s1052+2
 rts
 .cerror * > $d000, "patch1 too big"
