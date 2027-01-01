.segment "CODE"

zone_update:
    lda pstate
    beq @live
    rts
@live:
    lda px
    asl
    lda px+1
    rol
    and #3
    sta ctmp
    lda py
    asl
    lda py+1
    rol
    and #3
    asl
    asl
    ora ctmp
    sta lchk
    jsr chunk_rec_ptr
    ldy #2
    lda (cdst),y
    tax
    and #$80
    sta sky
    txa
    lsr
    lsr
    lsr
    lsr
    and #7
    beq @noridge
    cmp #5
    bcs @noridge
    sta ridgew
    iny
    lda (cdst),y
    sta ridgey
@noridge:
    txa
    and #15
    cmp zone
    beq @same
    sta zone
    cmp #8
    bcs @lit
    ldx torchset
    bne @lit
    inx
    stx torchon
    stx torchset
@lit:
    and #7
    sta snd_zone
    lda #1
    sta palreq
@same:
    rts

pal_load_one:
    lda palreq
    beq @ridge
    stz palreq
    stz cskip
    lda zone
    and #7
    sta cskip+1
    lda zone
    lsr
    lsr
    lsr
    clc
    adc #PAGE_PALS
    jsr cart_seek
    ldw cdst, ptarget
    lda #PALSIZE+1
    jsr cart_read
    lda ptarget+PALSIZE
    beq @flat
    sta band_on
@flat:
    lda #1
    sta palfade
    sec
    rts
@ridge:
    lda zone
    cmp #7
    beq @abyss
    lda levon
    beq @land
    stz levon
    stz ridgec
@land:
    lda ridgew
    cmp ridgec
    beq @none
    ldx ridgec
    beq @swap
    lda scb_ridge+1
    and #SKIP
    beq @none
    lda ridgew
@swap:
    sta ridgec
    dec
    lsr
    tay
    lda #0
    rol
    asl
    asl
    sta cskip+1
    stz cskip
    tya
    clc
    adc #PAGE_RIDGE
    jsr cart_seek
    lda #255
    sta ridgeb
    ldw cdst, ridgesrc
    lda #0
    jsr cart_read
    inc cdst+1
    lda #<RIDGEBYTES
    jsr cart_read
    sec
    rts
@none:
    clc
    rts
@abyss:
    lda levon
    bne @none
    lda scb_ridge+1
    and #SKIP
    beq @none
    stz ridgec
    lda #PAGE_LEV
    jsr cart_page
    ldw cdst, ridgesrc
    lda #0
    jsr cart_read
    inc cdst+1
    lda #0
    jsr cart_read
    inc cdst+1
    lda #<673
    jsr cart_read
    ldw levw, 2048-120
    inc levon
    sec
    rts

pal_black:
    stz palreq
    ldx #PALSIZE-1
@l:
    stz ptarget,x
    dex
    cpx #255
    bne @l
    lda #1
    sta palfade
    lda #68
    sta palspeed
    rts

pal_fade:
    lda palfade
    bne @go
    rts
@go:
    ldy palspeed
    ldx palidx
@byte:
    lda palette,x
    cmp ptarget,x
    beq @next
    inc palchg
    eor ptarget,x
    and #$0F
    beq @hi
    lda ptarget,x
    and #$0F
    sta ctmp
    lda palette,x
    and #$0F
    cmp ctmp
    bcc @up
    dec palette,x
    bra @hi
@up:
    inc palette,x
@hi:
    lda palette,x
    eor ptarget,x
    and #$F0
    beq @next
    lda palette,x
    and #$F0
    sta ctmp
    lda ptarget,x
    and #$F0
    cmp ctmp
    lda palette,x
    bcs @hup
    sbc #$0F
    bra @set
@hup:
    adc #$0F
@set:
    sta palette,x
@next:
    inx
    cpx #PALSIZE
    bcc @nw
    ldx #0
    lda palchg
    bne @more
    stz palfade
    lda ptarget+PALSIZE
    sta band_on
    lda #17
    sta palspeed
    bra @out
@more:
    stz palchg
@nw:
    dey
    bne @byte
@out:
    stx palidx
    lda #1
    sta paldirty
    rts

ridge_update:
    lda scb_ridge+1
    sta ridgeh
    lda #SKIP
    sta scb_ridge+1
    sta scb_clear2+1
    lda #102
    sta scb_clear+14
    ldx ridgem
    lda zone
    cmp #7
    beq @sink
    cmp #4
    beq @sink
    cpx #84
    beq @keep
    bcc @up
    dex
    bra @keep
@sink:
    cpx #150
    bcs @keep
@up:
    inx
@keep:
    stx ridgem
    lda ridgec
    bne @go
    rts
@go:
    lda ridgey
    sta ctmp
    stz ctmp2
    .repeat 4
    asl ctmp
    rol ctmp2
    .endrepeat
    sec
    lda ctmp
    sbc ridgep
    tax
    lda ctmp2
    sbc ridgep+1
    beq @near
    cmp #$FF
    beq @neg
@snap:
    mov16 ridgep, ctmp
    bra @ok
@near:
    cpx #0
    beq @ok
@neg:
    tay
    lda ridgeh
    and #SKIP
    bne @snap
    lda framecnt
    lsr
    bcs @ok
    tya
    bne @down
    inc ridgep
    bne @ok
    inc ridgep+1
    bra @ok
@down:
    lda ridgep
    bne @d
    dec ridgep+1
@d:
    dec ridgep
@ok:
    sec
    lda ridgep
    sbc camy
    tax
    lda ridgep+1
    sbc camy+1
    cmp #$80
    ror
    sta ctmp2
    txa
    ror
    clc
    adc #26
    tax
    lda ctmp2
    adc #0
    bmi @above
    bne @below
    cpx ridgem
    bcs @free
@above:
    ldx ridgem
@free:
    cpx #102
    bcc @split
    cpx #150
    bcs @below
    txa
    sec
    sbc #48
    sta scb_clear+14
    clc
    adc scb_clear+9
    sta ctmp3
    stz ctmp3+1
    bra @segs
@below:
    rts
@split:
    stx scb_clear+14
    txa
    clc
    adc scb_clear+9
    sta scb_clear2+9
    sec
    sbc #48
    sta ctmp3
    lda #0
    sbc #0
    sta ctmp3+1
    lda scb_clear+7
    sta scb_clear2+7
    stx ctmp
    lda #102
    sec
    sbc ctmp
    sta scb_clear2+14
    lda #LITERAL|REHV|REUSEPAL
    sta scb_clear2+1
    txa
    sec
    sbc #48
    beq @notop
    bcs @top
@notop:
    lda #1
@top:
    sta scb_clear+14
@segs:
    lda ctmp3
    sta scb_ridge+9
    lda ctmp3+1
    sta scb_ridge+10
    lda #LITERAL|REHVST
    sta scb_ridge+1
    lda wavep
    and #127
    tay
    ldx #0
    lda raytab+4*128,y
    bpl @sway
    dex
@sway:
    sta scb_ridge+17
    stx scb_ridge+18
    lda camx+1
    lsr
    sta ctmp
    lda camx
    ror
    lsr ctmp
    ror
    sta ctmp2
    and #15
    eor #$FF
    sec
    adc scb_clear+7
    sta scb_ridge+7
    lda #0
    bcs @hpos
    dec
@hpos:
    sta scb_ridge+8
    lda ctmp2
    lsr
    lsr
    lsr
    lsr
    cmp ridgeb
    bne ridge_build
    rts

; copies the 11 visible bytes of each row into the sprite
ridge_build:
    sta ridgeb
    ldw rptr, ridgesrc
    ldw gptr, pix_ridge
    lda ridgeb
    clc
    adc #11
    sta ctmp
    sbc #15
    bcs @w
    lda #0
@w:
    sta ctmp2
    lda ctmp
    cmp #17
    bcc @e
    lda #16
@e:
    sta ctmp
    ldx #24
@row:
    lda #12
    sta (gptr)
    sec
    lda gptr
    sbc ridgeb
    sta mptr
    lda gptr+1
    sbc #0
    sta mptr+1
    inc mptr
    bne @ni
    inc mptr+1
@ni:
    ldy ridgeb
@c1:
    lda (rptr),y
    sta (mptr),y
    iny
    cpy ctmp
    bne @c1
    ldy ctmp2
    beq @nowrap
    clc
    lda mptr
    adc #16
    sta mptr
    bcc @nh
    inc mptr+1
@nh:
    dey
@c2:
    lda (rptr),y
    sta (mptr),y
    dey
    bpl @c2
@nowrap:
    clc
    lda gptr
    adc #12
    sta gptr
    bcc @n1
    inc gptr+1
@n1:
    clc
    lda rptr
    adc #16
    sta rptr
    bcc @n2
    inc rptr+1
@n2:
    dex
    bne @row
    lda #0
    sta (gptr)
    rts
