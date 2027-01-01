LEVSEG = 8
LEVSIN = raytab+12*128

.segment "LEV"

; a serpent on a ring around the diver, projected in perspective and drawn far half first
lev_update:
    lda levw
    ora levw+1
    bne @noroar
    lda gridn
    cmp #44
    jcs @full
    lda rcload
    ora snd_danger
    lsr
    jne @full
    lda #SND_LEVIATHAN
    jsr snd_play
    lda #6
    sta shockc
    lda #1
    sta shake
@noroar:
    inc levw
    bne @nh
    lda levw+1
    inc
    and #7
    sta levw+1
    jeq @full
@nh:
    lda #0
    jsr @half
    lda #1
@half:
    sta levs
    lda #LEVSEG-1
    sta levi
@seg:
    lda levi
    asl
    asl
    asl
    sta ctmp
    sec
    lda levw
    sbc ctmp
    sta levth
    lda levw+1
    sbc #0
    and #7
    cmp #2
    bcs @next
    lsr
    lda levth
    ror
    and #127
    pha
    cmp #64
    lda #0
    rol
    cmp levs
    beq @mine
    pla
@next:
    dec levi
    bpl @seg
    rts
@mine:
    lda #255
    sta dangert
    pla
    pha
    jsr @wave
    cmp #$80
    ror
    clc
    adc #110
    lsr
    tay
    lda #48
    sta MATHD
    lda reciplo,y
    sta MATHB
    lda reciphi,y
    sta MATHA
    mulwait
    lda MATHG
    sta levz
    lda MATHF
    sta levz+1
    pla
    clc
    adc #32
    and #127
    jsr @wave
    jsr @scale
    sta levx
    lda levth
    and #127
    tay
    lda LEVSIN,y
    cmp #$80
    ror
    jsr @scale
    clc
    adc #46
    sta levy
    ldx levi
    lda @size,x
    jsr @scale2
    sta levp
    jsr @place
    bcs @next
    ldx #1
    lda levs
    inc
    jsr @disc
    ldx #0
    lda levs
    inc
    inc
    jsr @disc
    lda levi
    beq @eye
    lda splast
    cmp #<(sprscb+35*SSTRIDE)
    lda splast+1
    sbc #>(sprscb+35*SSTRIDE)
    jcs @next
    lda levw
    lsr
    lsr
    and #15
    sec
    sbc levi
    cmp #3
    jcs @next
    tax
    lda @gpen,x
    pha
    lda @gsize,x
    jsr @scale2
    sta levp
    jsr @place
    pla
    pha
    ldx #1
    jsr @disc
    pla
    ldx #0
    jsr @disc
    jmp @next
@eye:
    lda #26
    jsr @scale2
    sta levp
    sec
    lda levy
    sbc #4
    sta levy
    jsr @place
    ldx #0
    lda #$07
    jsr @disc
    jmp @next

; A = angle, returns 96 * sin, levth bit 0 is a half step
@wave:
    sec
    sbc #32
    and #127
    tay
    lda levth
    lsr
    lda LEVSIN,y
    bcs @odd
    asl
    rts
@odd:
    iny
    bpl @in
    ldy #0
@in:
    clc
    adc LEVSIN,y
    rts

; signed A * perspective
@scale:
    cmp #0
    bpl @scale2
    eor #$FF
    inc
    jsr @scale2
    eor #$FF
    inc
    rts
@scale2:
    sta MATHD
    lda levz
    sta MATHB
    lda levz+1
    sta MATHA
    mulwait
    lda MATHG
@full:
    rts

; carry set when the disc is off screen
@place:
    lda levp
    .repeat 5
    lsr
    .endrepeat
    sta ctmp
    asl
    adc ctmp
    sta ctmp
    lda camx
    and #15
    clc
    adc #80
    sec
    sbc ctmp
    sta hs
    stz hs+1
    addsx hs, hs, levx
    clc
    lda hs
    adc #48
    tax
    lda hs+1
    adc #0
    bne @off
    cpx #224
    bcs @off
    clc
    lda levy
    adc #40
    cmp #180
    rts
@off:
    sec
    rts

; half disc, X = 0 upper / 1 lower, A = pen
@disc:
    ldy scount
    cpy #34
    bcs @full
    ldy #15
    sta (sptr),y
    lda #BPP_1|TYPE_NONCOLL
    sta (sptr)
    ldy #1
    lda @ctl,x
    sta (sptr),y
    ldy #9
    lda camy
    and #15
    clc
    adc levy
    clc
    adc @dy,x
    sta (sptr),y
    iny
    lda #0
    sta (sptr),y
    ldy #5
    lda #<pix_disc
    sta (sptr),y
    iny
    lda #>pix_disc
    sta (sptr),y
    ldy #7
    lda hs
    sta (sptr),y
    iny
    lda hs+1
    sta (sptr),y
    ldy #11
    jsr @size1
    jsr @size1
    jmp spr_step
@size1:
    lda levp
    lsr
    clc
    adc levp
    sta (sptr),y
    iny
    lda #0
    rol
    sta (sptr),y
    iny
    rts
@ctl:  .byte LITERAL|REHV|DRAWUP, LITERAL|REHV
@dy:   .byte 256-1, 0
@gpen: .byte $0C,$06,$04
@gsize:.byte 34,26,18
@size: .byte 146,158,148,150,158,156,144,122,94,60
