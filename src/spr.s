.segment "CODE"

spr_begin:
    lda bgcount
    beq @nob
    mov16 gptr, bglast
    ldy #3
    lda bghead
    sta (gptr),y
    iny
    lda bghead+1
    sta (gptr),y
@nob:
    lda camx
    and #$F0
    sta orgx
    lda camx+1
    sta orgx+1
    lda camy
    and #$F0
    sta orgy
    lda camy+1
    sta orgy+1
    lda splast+1
    beq @first
    sta gptr+1
    lda splast
    sta gptr
    ldy #3
    clc
    adc #SSTRIDE
    sta (gptr),y
    iny
    lda splast+1
    adc #0
    sta (gptr),y
@first:
    ldw sptr, sprscb
    stz scount
    ldw scb_ridge+3, scb_reset
    lda levon
    beq @nolev
    jsr ridgesrc
    bra @bg
@nolev:
    jsr wild_far
@bg:
    lda scount
    beq @nobg
    ldw scb_ridge+3, sprscb
    sec
    lda sptr
    sbc #SSTRIDE
    sta bglast
    lda sptr+1
    sbc #0
    sta bglast+1
@nobg:
    lda scount
    sta bgcount
    mov16 bghead, sptr
    rts

spr_end:
    lda bgcount
    beq @nobg
    mov16 gptr, bglast
    ldy #3
    lda #<scb_reset
    sta (gptr),y
    iny
    lda #>scb_reset
    sta (gptr),y
@nobg:
    lda scount
    cmp bgcount
    bne @some
    lda #<scb_mask
    sta gridscb+(GROWS*GCOLS-1)*GSTRIDE+3
    lda #>scb_mask
    sta gridscb+(GROWS*GCOLS-1)*GSTRIDE+4
    stz splast+1
    rts
@some:
    lda bghead
    sta gridscb+(GROWS*GCOLS-1)*GSTRIDE+3
    lda bghead+1
    sta gridscb+(GROWS*GCOLS-1)*GSTRIDE+4
    sec
    lda sptr
    sbc #SSTRIDE
    sta splast
    sta gptr
    lda sptr+1
    sbc #0
    sta splast+1
    sta gptr+1
    ldy #3
    lda #<scb_mask
    sta (gptr),y
    iny
    lda #>scb_mask
    sta (gptr),y
    rts

; spr_emit scaled around the center, zx and zy in 1/64 units
spr_try:
    mov16 gptr, sptr
    jsr spr_emit
    lda gptr
    cmp sptr
    rts

spr_grow:
    jsr spr_try
    bne spr_sizes
    rts

spr_zoom:
    jsr spr_try
    beq spr_none
    lda (fptr)
    ldy sflip
    beq @h
    eor #$FF
@h:
    ldx zx
    ldy #7
    jsr zoom_axis
    ldy #1
    lda (fptr),y
    ldx zy
    ldy #9
    jsr zoom_axis
spr_sizes:
    ldy #11
    lda zx
    jsr @size
    lda zy
@size:
    stz ctmp
    asl
    rol ctmp
    asl
    rol ctmp
    sta (gptr),y
    iny
    lda ctmp
    sta (gptr),y
    iny
spr_none:
    rts
zoom_axis:
    sta ctmp2
    cmp #0
    bpl @p
    eor #$FF
    inc
@p:
    sta ctmp3
    sta MATHD
    stx MATHB
    stz MATHA
    stz ctmp3+1
    mulwait
    lda MATHH
    sta ctmp
    lda MATHG
    asl ctmp
    rol
    rol ctmp3+1
    asl ctmp
    rol
    rol ctmp3+1
    sec
    sbc ctmp3
    sta ctmp
    lda ctmp3+1
    sbc #0
    sta ctmp3+1
    lda ctmp2
    bmi @neg
    clc
    lda (gptr),y
    adc ctmp
    sta (gptr),y
    iny
    lda (gptr),y
    adc ctmp3+1
    sta (gptr),y
    rts
@neg:
    sec
    lda (gptr),y
    sbc ctmp
    sta (gptr),y
    iny
    lda (gptr),y
    sbc ctmp3+1
    sta (gptr),y
    rts

; fptr = frame, spx/spy = world center, sflip = HFLIP|VFLIP, spen = pen map bytes, sbpp
spr_emit:
    lda scount
    cmp #MAXSPR
    bcc @room
    rts
@room:
    lda sflip
    and #HFLIP
    bne @hflip
    lda (fptr)
    clc
    bmi @hn
    adc spx
    sta shp
    lda spx+1
    adc #0
    bra @h
@hn:
    adc spx
    sta shp
    lda spx+1
    adc #$FF
    bra @h
@hflip:
    lda (fptr)
    eor #$FF
    clc
    bmi @hfn
    adc spx
    sta shp
    lda spx+1
    adc #0
    bra @h
@hfn:
    adc spx
    sta shp
    lda spx+1
    adc #$FF
@h:
    sta shp+1
    ldy #1
    lda sflip
    and #VFLIP
    bne @vflip
    lda (fptr),y
    bra @v
@vflip:
    lda (fptr),y
    eor #$FF
@v:
    clc
    bmi @vn
    adc spy
    sta svp
    lda spy+1
    adc #0
    bra @vv
@vn:
    adc spy
    sta svp
    lda spy+1
    adc #$FF
@vv:
    sta svp+1
    lda sbpp
    ora sflip
    sta (sptr)
    ldy #1
    lda #PACKED|REHV
    sta (sptr),y
    ldy #5
    clc
    lda fptr
    adc #2
    sta (sptr),y
    iny
    lda fptr+1
    adc #0
    sta (sptr),y
    iny
    sec
    lda shp
    sbc orgx
    sta (sptr),y
    iny
    lda shp+1
    sbc orgx+1
    sta (sptr),y
    iny
    sec
    lda svp
    sbc orgy
    sta (sptr),y
    iny
    lda svp+1
    sbc orgy+1
    sta (sptr),y
    ldy #15
    lda spen
    sta (sptr),y
    iny
    lda spen+1
    sta (sptr),y
    iny
    lda dpen
    sta (sptr),y
    iny
    lda dtype
    sta (sptr),y
spr_next:
    ldy #11
@size:
    lda #0
    sta (sptr),y
    iny
    lda #1
    sta (sptr),y
    iny
    cpy #15
    bne @size
spr_step:
    inc scount
    clc
    lda sptr
    adc #SSTRIDE
    sta sptr
    bcc @nc
    inc sptr+1
@nc:
    rts
