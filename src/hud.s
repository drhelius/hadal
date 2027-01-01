.segment "CODE"

hud_place:
    lda placeid
    jsr text_load
    lda #SND_PLACE
    jmp snd_play

; shows the name of the closest place of this zone once the diver has been there for a while
area_update:
    lda framecnt
    and #15
    ora pstate
    ora texttmr
    bne @ret
    lda px+1
    sta ctmp
    lda px
    ldx #5
@sx:
    lsr ctmp
    ror
    dex
    bne @sx
    sta ctmp
    lda py+1
    sta ctmp2
    lda py
    ldx #5
@sy:
    lsr ctmp2
    ror
    dex
    bne @sy
    sta ctmp2
    lda #255
    sta ctmp3
    sta fbest
    ldx #NPLACES-1
@near:
    lda placez,x
    cmp zone
    bne @next
    sec
    lda placey,x
    sbc ctmp2
    bcs @py
    eor #$FF
    inc
@py:
    sta adist
    sec
    lda placex,x
    sbc ctmp
    bcs @px
    eor #$FF
    inc
@px:
    clc
    adc adist
    bcs @next
    cmp ctmp3
    bcs @next
    sta ctmp3
    stx fbest
@next:
    dex
    bpl @near
    lda fbest
    bmi @ret
    cmp placeid
    beq @home
    cmp arean
    bne @new
    dec areac
    bne @ret
    sta placeid
    jmp hud_place
@new:
    sta arean
    lda #3
    sta areac
@ret:
    rts
@home:
    sta arean
    rts

hud_relic:
    lda relicn
    clc
    adc #MSG_RELIC-1

; prerendered 128-byte messages: x position, then 1bpp sprite data
text_load:
    pha
    and #15
    lsr
    sta cskip+1
    lda #0
    ror
    sta cskip
    pla
    .repeat 4
    lsr
    .endrepeat
    clc
    adc #PAGE_TEXT
    jsr cart_seek
    lda RCART0
    sta textx
    ldw cdst, textpix
    lda #127
    jsr cart_read
    lda #110
    sta texttmr
    rts

hud_update:
    lda texttmr
    beq @notext
    dec texttmr
    lda #LITERAL|REHV
    sta scb_text+1
    sta scb_shade+1
    lda scb_clear+7
    clc
    adc textx
    sta scb_text+7
    inc
    sta scb_shade+7
    lda scb_clear+9
    clc
    adc #20
    sta scb_text+9
    inc
    sta scb_shade+9
    lda #$07
    ldx texttmr
    cpx #16
    bcs @pen
    lda #$03
@pen:
    sta scb_text+15
    bra @hp
@notext:
    lda #SKIP
    sta scb_text+1
    sta scb_shade+1
@hp:
    lda #$DD
    ldx phealth
    cpx #5
    bcs @p5
    lda #$D1
@p5:
    cpx #4
    bcs @p4
    lda #$11
@p4:
    sta scb_pips+17
    lda #$DD
    cpx #3
    bcs @p3
    lda #$D1
@p3:
    cpx #2
    bcs @p2
    lda #$11
@p2:
    sta scb_pips+16
    lda #$0D
    cpx #1
    bcs @p1
    lda #$01
@p1:
    sta scb_pips+15
    lda scb_clear+7
    clc
    adc #4
    sta scb_pips+7
    lda scb_clear+9
    clc
    adc #4
    sta scb_pips+9
    lda scb_clear+7
    clc
    adc #133
    sta scb_depth+7
    inc
    sta scb_under+7
    lda scb_clear+9
    clc
    adc #5
    sta scb_depth+9
    inc
    sta scb_under+9
    lda framecnt
    and #7
    bne @done
    jsr depth_digits
@done:
    rts

; depth in meters = y * 15 / 8, the hadal zone starts at 6000
depth_digits:
    lda py+1
    sta ctmp2
    lda py
    lsr ctmp2
    ror
    lsr ctmp2
    ror
    lsr ctmp2
    ror
    sta ctmp
    lda py+1
    sta ctmp3
    lda py
    asl
    rol ctmp3
    sec
    sbc ctmp
    sta ctmp
    lda ctmp3
    sbc ctmp2
    sta ctmp2
    ldx #0
@dig:
    ldy #0
@sub:
    sec
    lda ctmp
    sbc pow10l,x
    sta ctmp3
    lda ctmp2
    sbc pow10h,x
    bcc @set
    sta ctmp2
    lda ctmp3
    sta ctmp
    iny
    bra @sub
@set:
    tya
    sta digits,x
    inx
    cpx #3
    bne @dig
    lda ctmp
    sta digits+3
    ldx #0
    ldy #0
@row:
    stx trow
    lda #5
    sta depthpix,y
    iny
    ldx #0
@pair:
    phx
    lda digits,x
    jsr @glyph
    asl
    asl
    asl
    asl
    sta ctmp
    plx
    inx
    phx
    lda digits,x
    jsr @glyph
    ora ctmp
    sta depthpix,y
    iny
    plx
    inx
    cpx #4
    bne @pair
    lda #10
    jsr @glyph
    asl
    asl
    asl
    asl
    sta depthpix,y
    iny
    lda #0
    sta depthpix,y
    iny
    ldx trow
    inx
    cpx #5
    bne @row
    lda #0
    sta depthpix,y
    rts
@glyph:
    sta ctmp2
    asl
    asl
    clc
    adc ctmp2
    adc trow
    tax
    lda digfont,x
    rts

.segment "RODATA"
pow10l: .byte <1000, <100, <10
pow10h: .byte >1000, >100, >10
digfont:
    .byte %1110,%1010,%1010,%1010,%1110
    .byte %0100,%1100,%0100,%0100,%1110
    .byte %1110,%0010,%1110,%1000,%1110
    .byte %1110,%0010,%0110,%0010,%1110
    .byte %1010,%1010,%1110,%0010,%0010
    .byte %1110,%1000,%1110,%0010,%1110
    .byte %1110,%1000,%1110,%1010,%1110
    .byte %1110,%0010,%0010,%0100,%0100
    .byte %1110,%1010,%1110,%1010,%1110
    .byte %1110,%1010,%1110,%0010,%1110
    .byte %1010,%1110,%1110,%1010,%1010
