.segment "CODE"

; big animals pass by from time to time, far behind the terrain
wild_far:
    lda wkind
    bne @run
    lda framecnt
    and #7
    bne @ret
    dec wtmr
    bne @ret
    jsr rnd
    and #1
    sta wface
    lda seed+1
    and #15
    adc #26
    sta wzoom
    and #15
    asl
    adc #16
    sta wy
    lda camx+1
    lsr
    sta ctmp
    lda camx
    ror
    ldy wface
    beq @l
    clc
    adc #230
    bcc @s
    inc ctmp
    bra @s
@l:
    sec
    sbc #70
    bcs @s
    dec ctmp
@s:
    sta wx
    lda ctmp
    sta wx+1
    inc wkind
@ret:
    rts
@run:
    lda framecnt
    and #7
    bne @nz
    inc wzoom
@nz:
    lda framecnt
    lsr
    bcs @still
    lda wface
    bne @left
    inc wx
    bne @still
    inc wx+1
    bra @still
@left:
    lda wx
    bne @d
    dec wx+1
@d:
    dec wx
@still:
    jsr wild_pos
    tay
    lda spx
    clc
    adc #110
    tax
    tya
    adc #0
    beq @on
    cmp #1
    jne wild_end
    cpx #120
    jcs wild_end
@on:
    lda wy
    sta spy
    stz spy+1
    lda #F_WHALE
    ldy zone
    cpy #4
    bcs @w
    lda #F_SHARK_SWIM
@w:
    sta afrm
    lda framecnt
    lsr
    lsr
    lsr
    lsr
    and #3
    clc
    adc afrm
    pha
    ldx #1
    jsr fr_get
    pla
    bcs @new
    lda wshow
    beq @ret
    dec
    ldx #1
    jsr fr_get
    bcc @ret
    bra @pen
@new:
    inc
    sta wshow
@pen:
    lda #$01
    sta spen
    ldx #$12
    lda zone
    cmp #8
    bcs @pens
    ldx #$23
@pens:
    stx spen+1
    lda wzoom
    sta zx
    sta zy
    clc
    lda spx
    adc camx
    sta spx
    lda spx+1
    adc camx+1
    sta spx+1
    clc
    lda spy
    adc camy
    sta spy
    lda camy+1
    adc #0
    sta spy+1
    lda #BPP_2|TYPE_NONCOLL
    sta sbpp
    stz sflip
    lda wface
    beq @r
    lda #HFLIP
    sta sflip
@r:
    jmp spr_zoom

wild_pos:
    lda camx+1
    lsr
    sta ctmp
    lda camx
    ror
    sta ctmp2
    sec
    lda wx
    sbc ctmp2
    sta spx
    lda wx+1
    sbc ctmp
    sta spx+1
    rts

wild_end:
    stz wkind
    stz wshow
    lda #120
    sta wtmr
    rts
