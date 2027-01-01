.segment "CODE"

cart_page:
    sec
    rol
    sta cpg
    ldx #$03
    ldy #$02
@bit:
    lda #IODAT_BASE
    bcc @out
    ora #$02
@out:
    sta IODAT
    stx SYSCTL1
    sty SYSCTL1
    asl cpg
    bne @bit
    lda #IODAT_BASE
    sta IODAT
    rts

cart_skip:
    lda cskip
    and #$0F
    beq @blocks
    tax
@one:
    bit RCART0
    dex
    bne @one
@blocks:
    lda cskip+1
    sta ctmp
    lda cskip
    lsr ctmp
    ror
    lsr ctmp
    ror
    lsr ctmp
    ror
    lsr ctmp
    ror
    tax
    beq @done
@loop:
    .repeat 16
    bit RCART0
    .endrepeat
    dex
    bne @loop
@done:
    rts

cart_seek:
    jsr cart_page
    bra cart_skip

cart_read:
    sta ctmp
    ldy #0
@loop:
    lda RCART0
    sta (cdst),y
    iny
    cpy ctmp
    bne @loop
    rts
