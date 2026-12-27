; Stars behind the crawl: sprites while it runs, pixels before and after.
; Hidden under the I/O area, so nothing here may switch that on.
under   ldx #7
        lda #(shapes-screen)/64+7
-       sta screen+$3f8,x
        sec
        sbc #1
        dex
        bpl -
        ldx #0              ; both bitmaps get the stars beside the text
-       .for p = $d3, p < $e0, p += 1
        lda p*$100+$2000,x
        sta p*$100,x
        .next
        inx
        bne -
        ldx #BEHIND-1       ; those behind it are sprites from here on
-       jsr behind
        lda #$70            ; the text's colour again
        sta (finale.q),y
        tya
        sta (finale.p),y
        lda finale.p+1
        eor #$20
        sta finale.p+1
        tya
        sta (finale.p),y
        dex
        bpl -
        rts

surface ldx #BEHIND-1
-       jsr behind
        lda (finale.p),y
        ora inbit,x
        sta (finale.p),y
        lda inhue,x
        sta (finale.q),y
        dex
        bpl -
        rts

; p = pixel, q = colour cell of star x, y = 0
behind  lda inlo,x
        sta finale.p
        sta finale.q
        lda inhi,x
        sta finale.p+1
        and #$1f
        lsr
        ror finale.q
        lsr
        ror finale.q
        lsr
        ror finale.q
        ora #>screen
        sta finale.q+1
        ldy #0
        rts
