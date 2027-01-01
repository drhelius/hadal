.segment "CODE"

; remembers a creature that can block the torch
occ_add:
    lda torchon
    beq @no
    lda a_type,x
    cmp #T_JELLY
    bcc @no
    lda occn
    cmp #MAXOCC
    bcs @no
    lda adist
    cmp #110
    bcs @no
    phy
    lda occn
    asl
    tay
    lda spx
    sta ocx,y
    lda spx+1
    sta ocx+1,y
    lda spy
    sta ocy,y
    lda spy+1
    sta ocy+1,y
    lda a_type,x
    asl
    asl
    asl
    tay
    lda spectab+5,y
    bne @r
    lda #7
@r:
    ldy occn
    sta ocr,y
    inc occn
    ply
@no:
    rts

; angle of the vector hs (dx), hs+1 (dy), distance in ocd
atan2:
    lda hs
    bpl @xp
    eor #$FF
    inc
@xp:
    sta ctmp
    lda hs+1
    bpl @yp
    eor #$FF
    inc
@yp:
    sta ctmp2
    cmp ctmp
    bcs @steep
    ldx ctmp
    bra @div
@steep:
    ldx ctmp2
    lda ctmp
@div:
    stx ocd
    sta MATHD
    lda reciplo,x
    sta MATHB
    lda reciphi,x
    sta MATHA
    lda ctmp
    clc
    adc ctmp2
    sec
    sbc ocd
    lsr
    lsr
    sta ctmp3
    lsr
    clc
    adc ctmp3
    adc ocd
    sta ocd
    mulwait
    lda MATHF
    beq @frac
    lda #32
    bra @idx
@frac:
    lda MATHG
    lsr
    lsr
    lsr
@idx:
    tax
    lda atantab,x
    ldy ctmp2
    cpy ctmp
    bcc @flat
    eor #$FF
    clc
    adc #33
@flat:
    ldy hs
    bpl @right
    eor #$FF
    clc
    adc #65
@right:
    ldy hs+1
    bpl @down
    eor #$FF
    inc
@down:
    and #127
    rts

; C = 1 when hs (low) and A (high) do not fit in a signed byte
fits8:
    beq @fp
    cmp #$FF
    bne @fbad
    lda hs
    cmp #$81
    bcs @fok
@fbad:
    sec
    rts
@fp:
    lda hs
    bmi @fbad
@fok:
    clc
    rts

; clips the current ray fan (ra, rk) behind every remembered creature
occlude:
    lda occn
    bne @go
    rts
@go:
    stz occi
    stz ocf
@each:
    lda occi
    asl
    tay
    sec
    lda ocx,y
    sbc lwx
    sta hs
    lda ocx+1,y
    sbc lwx+1
    jsr fits8
    jcs @next
    sec
    lda ocy,y
    sbc lwy
    tax
    lda ocy+1,y
    sbc lwy+1
    pha
    lda hs
    sta ocd
    stx hs
    pla
    jsr fits8
    lda hs
    sta hs+1
    lda ocd
    sta hs
    jcs @next
    jsr atan2
    sta oca0
    ldy occi
    lda ocd
    sec
    sbc ocr,y
    jcc @next
    lda ocd
    lsr
    lsr
    lsr
    bne @k1
    inc
@k1:
    cmp raykm
    jcs @next
    sta ock
    lda ocr,y
    sta MATHD
    ldx ocd
    lda reciplo,x
    sta MATHB
    lda reciphi,x
    sta MATHA
    mulwait
    lda MATHF
    sta ctmp
    lda MATHG
    .repeat 4
    asl
    rol ctmp
    .endrepeat
    lda ctmp
    lsr
    lsr
    adc ctmp
    inc
    sta ctmp
    lda oca0
    sec
    sbc ctmp
    sec
    sbc ra+1
    clc
    adc #64
    and #127
    sta oca0
    lda ctmp
    asl
    adc oca0
    sta oca1
    cmp #65
    bcc @next
    ldx vcnt
    lda ra-1,x
    sec
    sbc ra+1
    and #127
    clc
    adc #64
    cmp oca0
    bcc @next
    jsr @clip
@next:
    inc occi
    lda occi
    cmp occn
    jne @each
    lda ocf
    beq @ret
    ldx #1
@pos:
    stx rayi
    lda ra,x
    sta raya
    clc
    adc #96
    and #127
    sta rayb
    lda rk,x
    tax
    jsr ray_pos
    ldx rayi
    lda rayx
    sta vx,x
    lda rayy
    sta vy,x
    inx
    cpx vcnt
    bne @pos
@ret:
    rts
; angles here are relative to the first ray plus 64
@clip:
    inc ocf
    ldx #1
    ldy #1
    lda oca0
    cmp #65
    bcs @before
    lda ra+1
    sta wa+1
    lda rk+1
    jsr @near
    sta wk+1
    ldy #2
    bra @inside
@before:
    lda ra,x
    sec
    sbc ra+1
    and #127
    clc
    adc #64
    cmp oca0
    bcs @edge
    lda ra,x
    sta wa,y
    lda rk,x
    sta wk,y
    iny
    inx
    bra @before
@edge:
    lda oca0
    clc
    adc ra+1
    clc
    adc #64
    and #127
    sta wa,y
    sta wa+1,y
    lda rk-1,x
    sta wk,y
    jsr @near
    sta wk+1,y
    iny
    iny
@inside:
    cpx vcnt
    bcs @tail
    lda ra,x
    sec
    sbc ra+1
    and #127
    clc
    adc #64
    cmp oca1
    bcs @out
    lda ra,x
    sta wa,y
    lda rk,x
    jsr @near
    sta wk,y
    inx
    bra @inside
@out:
    lda oca1
    clc
    adc ra+1
    clc
    adc #64
    and #127
    sta wa,y
    sta wa+1,y
    lda rk,x
    sta wk+1,y
    jsr @near
    sta wk,y
    iny
    iny
@after:
    lda ra,x
    sta wa,y
    lda rk,x
    sta wk,y
    iny
    inx
    cpx vcnt
    bcc @after
    bra @copy
@tail:
    iny
@copy:
    cpy #21
    bcs @too
    sty vcnt
    dey
@cp:
    lda wa,y
    sta ra,y
    lda wk,y
    sta rk,y
    dey
    bne @cp
@too:
    rts
@near:
    cmp ock
    bcc @nr
    lda ock
@nr:
    rts
