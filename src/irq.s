.segment "CODE"

irq:
    pha
    lda INTSET
    and #$02
    beq irq_vbl
    sta INTRST
    phx
    ldx band
    lda band_g0,x
    sta GREEN0
    lda band_b0,x
    sta BLUERED0
    lda band_g8,x
    sta GREEN8
    lda band_b8,x
    sta BLUERED8
    inx
    cpx #NBANDS
    bne @keep
    lda #$18
    sta TIM1CTLA
@keep:
    stx band
    plx
    pla
    rti

irq_vbl:
    lda #$04
    sta INTRST
    inc vbls
    lda flipreq
    beq @noflip
    lda vbls
    cmp #2
    bcc @noflip
    beq @ontime
    inc late
    bne @ontime
    inc late+1
@ontime:
    stz vbls
    lda flipadr
    sta DISPADRL
    lda flipadr+1
    sta DISPADRH
    stz flipreq
@noflip:
    lda band_on
    beq @unarmed
    stz TIM1CTLA
    lda #218
    sta TIM1CNT
    lda #$9B
    sta TIM1CTLA
@unarmed:
    inc ticks
    bne @pal
    inc ticks+1
@pal:
    lda paldirty
    beq @nopal
    phx
    ldx #31
@pl:
    lda palette,x
    sta GREEN0,x
    dex
    bpl @pl
    stz paldirty
    plx
@nopal:
    lda band_on
    beq @nobands
    lda band_g0
    sta GREEN0
    lda band_b0
    sta BLUERED0
    lda band_g8
    sta GREEN8
    lda band_b8
    sta BLUERED8
    lda #1
    sta band
@nobands:
    cli
    phx
    phy
    cld
    jsr snd_tick
    ply
    plx
    pla
    rti
