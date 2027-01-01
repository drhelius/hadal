.segment "CODE"

.macro mulwait
:   bit SPRSYS
    bmi :-
.endmacro

; ray table row k holds round(4*k*cos(a)) for 128 angles, map lookups use 2 px units
cast_ray:
    sta raya
    clc
    adc #96
    and #127
    sta rayb
    ldx rayk0
@step:
    lda rowlo,x
    sta rptr2
    lda rowhi,x
    sta rptr2+1
    ldy rayb
    lda (rptr2),y
    clc
    adc roy
    sta rtmp3
    ldy raya
    lda (rptr2),y
    clc
    adc rox
    tay
    stx rtmp
    ldx rtmp3
    lda yhi,x
    sta rptr+1
    txa
    asl
    asl
    and #$E0
    ora xcol,y
    sta rptr
    lda (rptr)
    cmp #9
    bcc @one
    cmp #$10
    bcs @cell
    tax
    lda skiptab-9,x
    adc rtmp
    tax
    cpx raykm
    bcc @step
    ldx raykm
    bra ray_pos
@one:
    ldx rtmp
@adv:
    inx
    cpx raykm
    bcc @step
    ldx raykm
    bra ray_pos
@cell:
    sta rcnt
    txa
    and #4
    lsr
    sta rtmp2
    tya
    and #4
    lsr
    lsr
    ora rtmp2
    tay
    ldx rtmp
    lda bitmask+4,y
    and rcnt
    beq @adv
    inx
    cpx #13
    bcs ray_pos
    inx

; X = step count
ray_pos:
    lda rowlo,x
    sta rptr2
    lda rowhi,x
    sta rptr2+1
    ldy raya
    lda (rptr2),y
    asl
    sta rayx
    ldy rayb
    lda (rptr2),y
    asl
    sta rayy
    rts

light_origin:
    lda lwx+1
    lsr
    lda lwx
    ror
    sta rox
    lda lwy+1
    lsr
    lda lwy
    ror
    sta roy
    sec
    lda lwx
    sbc camx
    sta losx
    lda lwx+1
    sbc camx+1
    sta losx+1
    sec
    lda lwy
    sbc camy
    sta losy
    lda lwy+1
    sbc camy+1
    sta losy+1
    rts

; edge rays are cast every frame, interior rays are reused from the direction cache
cone_cast:
    ldx roy
    lda yhi,x
    sta rptr+1
    ldy rox
    txa
    asl
    asl
    and #$E0
    ora xcol,y
    sta rptr
    lda (rptr)
    cmp #9
    bcc @near
    cmp #$10
    bcs @near
    tax
    lda skiptab-9,x
    bra @k0
@near:
    lda #1
@k0:
    sta rayk0
    lda #MAXSTEP
    sta raykm
    lda conehalf
    ldy #0
    bra cone_walk
cone_inner:
    lda #INNERK
    sta raykm
    lda #INNERHALF
    ldy #1
cone_walk:
    sty cinner
    sta rtmp
    lda tang
    sec
    sbc rtmp
    and #127
    sta rang
    lda tang
    clc
    adc rtmp
    and #127
    sta rend
    stz vx
    stz vy
    ldx #1
@ray:
    stx rayi
    lda rang
    sta ra,x
    lsr
    ora rcbase
    tay
    lda cinner
    beq @outer
    lda rang
    sta raya
    clc
    adc #96
    and #127
    sta rayb
    lda rcache,y
    and #15
    cmp raykm
    bcc @k
    lda raykm
@k:
    tax
    jsr ray_pos
    bra @vertex
@outer:
    lda rcbase
    bne @cached
    lda rcload
    lsr
    bne @cached
    cpx #1
    beq @exact
    lda rang
    cmp rend
    beq @exact
@cached:
    lda rcache,y
    and #15
    beq @cast
    tya
    eor framecnt
    and rcmask
    beq @cast
    lda rcache,y
    lsr
    lsr
    lsr
    lsr
    eor #15
    sec
    adc framecnt
    and #15
    cmp rcmask
    beq @reuse
    bcs @cast
@reuse:
    lda rang
    sta raya
    clc
    adc #96
    and #127
    sta rayb
    lda rcache,y
    and #15
    tax
    jsr ray_pos
    bra @vertex
@exact:
    lda rang
    jsr cast_ray
    bra @vertex
@cast:
    phy
    lda rang
    jsr cast_ray
    ply
    stx rtmp
    lda framecnt
    asl
    asl
    asl
    asl
    ora rtmp
    sta rcache,y
@vertex:
    txa
    ldx rayi
    sta rk,x
    cpx #3
    bcc @keep
    cmp rk-1,x
    bne @keep
    cmp rk-2,x
    bne @keep
    lda ra,x
    sec
    sbc ra-2,x
    and #127
    cmp #7
    bcs @keep
    lda ra,x
    dex
    sta ra,x
@keep:
    lda rayx
    sta vx,x
    lda rayy
    sta vy,x
    inx
    lda rang
    cmp rend
    beq @done
    inc
    inc
    ldy rcbase
    beq @fine
    inc
    inc
@fine:
    and #126
    sta rang
    sec
    lda rend
    sbc rang
    and #127
    beq @last
    cmp #64
    jcc @ray
@last:
    lda rend
    sta rang
    jmp @ray
@done:
    stx vcnt
    rts

poly_bounds:
    ldx vcnt
    dex
    stz pxmin
    stz pxmax
    stz pymin
    stz pymax
@next:
    lda vx,x
    bmi @xneg
    cmp pxmax
    bcc @y
    sta pxmax
    bra @y
@xneg:
    ldy pxmin
    beq @xset
    cmp pxmin
    bcs @y
@xset:
    sta pxmin
@y:
    lda vy,x
    bmi @yneg
    cmp pymax
    bcc @done
    sta pymax
    bra @done
@yneg:
    ldy pymin
    beq @yset
    cmp pymin
    bcs @done
@yset:
    sta pymin
@done:
    dex
    bpl @next
    rts

.macro addsx dst, base, off
    clc
    lda off
    bmi :+
    adc base
    sta dst
    lda #0
    bra :++
:   adc base
    sta dst
    lda #$FF
:   adc base+1
    sta dst+1
.endmacro

poly_box:
    addsx bxl, losx, pxmin
    addsx bxr, losx, pxmax
    addsx byt, losy, pymin
    addsx byb, losy, pymax

box_add:
    lda bxl+1
    bmi @l0
    bne @out
    lda bxl
    cmp #4
    bcs @l1
@l0:
    lda #4
@l1:
    cmp #156
    bcs @out
    and #$FE
    sta btmp
    lda bxr+1
    bmi @out
    bne @r0
    lda bxr
    cmp #155
    bcc @r1
@r0:
    lda #155
@r1:
    cmp btmp
    bcc @out
    inc
    inc
    inc
    and #$FE
    sta btmp+1
    lda byt+1
    bmi @t0
    bne @out
    lda byt
    cmp #102
    bcc @t1
@out:
    rts
@t0:
    lda #0
@t1:
    sta btmp+2
    lda byb+1
    bmi @out
    bne @b0
    lda byb
    cmp #101
    bcc @b1
@b0:
    lda #101
@b1:
    inc
    cmp btmp+2
    bcc @out
    beq @out
    cmp box_b
    bcc @m1
    sta box_b
@m1:
    lda btmp+2
    cmp box_t
    bcs @m2
    sta box_t
@m2:
    lda btmp
    cmp box_l
    bcs @m3
    sta box_l
@m3:
    lda btmp+1
    cmp box_r
    bcc @m4
    sta box_r
@m4:
    rts

; exact slabs for polygons that are monotone in y, the general edge fill otherwise
poly_fill:
    lda pcnt
    clc
    adc vcnt
    cmp #MAXPOLY
    bcc @room
    rts
@room:
    ldx vcnt
    dex
    stx rtmp3
    ldy #0
    ldx #0
@top:
    inx
    cpx vcnt
    bcs @found
    lda vy,x
    sec
    sbc vy,y
    bpl @top
    txa
    tay
    bra @top
@found:
    sty pi
    sty pj
@checkr:
    tya
    tax
    iny
    cpy vcnt
    bcc @nw
    ldy #0
@nw:
    cpy pi
    jeq @xor
    sec
    lda vy,y
    sbc vy,x
    bpl @checkr
    stx rcnt
@checkl:
    tya
    tax
    iny
    cpy vcnt
    bcc @nw2
    ldy #0
@nw2:
    sec
    lda vy,x
    sbc vy,y
    jmi @xor
    cpy pi
    bne @checkl
    lda vy,y
    sta sly
    sta slyr
    sta slyl
@slab:
    lda slyr
    cmp sly
    bne @haver
@nextr:
    ldy pi
    cpy rcnt
    jeq @done
    tya
    tax
    inx
    cpx vcnt
    bcc @nw3
    ldx #0
@nw3:
    stx pi
    lda vy,x
    sta slyr
    sec
    sbc vy,y
    beq @nextr
    sta sdy
    lda vx,y
    sta slxr+1
    stz slxr
    sec
    lda vx,x
    sbc vx,y
    jsr slope8
    sta slsr+1
    lda sres
    sta slsr
@haver:
    lda slyl
    cmp sly
    bne @havel
@nextl:
    ldy pj
    cpy rcnt
    beq @done
    tya
    tax
    dex
    bpl @nw4
    ldx rtmp3
@nw4:
    stx pj
    lda vy,x
    sta slyl
    sec
    sbc vy,y
    beq @nextl
    sta sdy
    lda vx,y
    sta slxl+1
    stz slxl
    sec
    lda vx,x
    sbc vx,y
    jsr slope8
    sta slsl+1
    lda sres
    sta slsl
@havel:
    sec
    lda slyl
    sbc slyr
    bmi @lfirst
    lda slyr
    bra @dy
@lfirst:
    lda slyl
@dy:
    sec
    sbc sly
    sta sdy
    jsr @emit
    clc
    lda sly
    adc sdy
    sta sly
    cmp slyr
    beq @ar
    ldx #0
    jsr @advance
    lda sly
@ar:
    cmp slyl
    jeq @slab
    ldx #slxl-slxr
    jsr @advance
    jmp @slab
@xor:
    jmp poly_edges
@done:
    rts
@advance:
    lda slsr,x
    sta MATHD
    lda slsr+1,x
    sta MATHC
    lda sdy
    sta MATHB
    stz MATHA
    mulwait
    clc
    lda MATHH
    adc slxr,x
    sta slxr,x
    lda MATHG
    adc slxr+1,x
    sta slxr+1,x
    rts
@emit:
    addsx hs, losx, slxl+1
    ldy #5
    lda pcode
    sta (pptr),y
    iny
    iny
    lda hs
    sta (pptr),y
    iny
    lda hs+1
    sta (pptr),y
    iny
    addsx hs, losy, sly
    lda hs
    sta (pptr),y
    iny
    lda hs+1
    sta (pptr),y
    iny
    sec
    lda slxr
    sbc slxl
    tax
    lda slxr+1
    sbc slxl+1
    pha
    txa
    clc
    adc #$80
    sta (pptr),y
    iny
    pla
    adc #0
    sta (pptr),y
    iny
    iny
    lda sdy
    sta (pptr),y
    iny
    sec
    lda slsr
    sbc slsl
    sta (pptr),y
    iny
    lda slsr+1
    sbc slsl+1
    sta (pptr),y
    iny
    lda slsl
    sta (pptr),y
    iny
    lda slsl+1
    sta (pptr),y
    clc
    lda pptr
    adc #PSTRIDE
    sta pptr
    inc pcnt
    bcc @ret
    inc pptr+1
@ret:
    rts

poly_edges:
    clc
    lda pxmin
    dec
    sta pxref
    addsx phx0, losx, pxref
    ldx vcnt
    dex
    stx pj
    ldx #0
@edge:
    stx pi
    ldy pj
    lda vy,x
    sec
    sbc vy,y
    jeq @skip
    bpl @down
    eor #$FF
    inc
    stx pj
    phy
    plx
    ldy pj
@down:
    sta sdy
    lda vy,y
    sta tty
    sec
    lda vx,y
    sbc pxref
    sta tth
    sec
    lda vx,x
    sbc vx,y
    jsr slope8
    cmp #$80
    ror
    sta hs+1
    lda sres
    ror
    clc
    ldy #11
    sta (pptr),y
    iny
    lda hs+1
    adc tth
    sta (pptr),y
    iny
    iny
    lda sdy
    sta (pptr),y
    iny
    lda sres
    sta (pptr),y
    iny
    lda sres+1
    sta (pptr),y
    iny
    lda #0
    sta (pptr),y
    iny
    sta (pptr),y
    ldy #5
    lda pcode
    sta (pptr),y
    iny
    iny
    lda phx0
    sta (pptr),y
    iny
    lda phx0+1
    sta (pptr),y
    iny
    addsx hs, losy, tty
    sta ttmp
    lda hs
    sta (pptr),y
    iny
    lda ttmp
    sta (pptr),y
    clc
    lda pptr
    adc #PSTRIDE
    sta pptr
    inc pcnt
    bcc @skip
    inc pptr+1
@skip:
    ldx pi
    stx pj
    inx
    cpx vcnt
    jne @edge
    rts

slope8:
    sta ssgn
    tax
    bpl @u
    eor #$FF
    inc
@u:
    sta MATHD
    ldx sdy
    lda reciplo,x
    sta MATHB
    lda reciphi,x
    sta MATHA
    mulwait
    lda MATHG
    sta sres
    lda MATHF
    bpl @ok
    lda #$7F
@ok:
    sta sres+1
    bit ssgn
    bpl @done
    sec
    lda #0
    sbc sres
    sta sres
    lda #0
    sbc sres+1
    sta sres+1
@done:
    lda sres+1
    rts

light_begin:
    stz pcnt
    stz box_r
    stz box_b
    lda #255
    sta box_l
    sta box_t
    lda plast+1
    beq @first
    sta gptr+1
    lda plast
    sta gptr
    ldy #3
    clc
    adc #PSTRIDE
    sta (gptr),y
    iny
    lda plast+1
    adc #0
    sta (gptr),y
@first:
    ldw pptr, polyscb
    rts

light_torch:
    lda torchon
    beq @off
    jsr light_origin
    jsr cone_cast
    jsr poly_bounds
    jsr poly_box
    jsr occlude
    lda #<pix_code4
    sta pcode
    jsr poly_fill
    jsr cone_inner
    jsr occlude
    jsr poly_bounds
    lda #<pix_code2
    sta pcode
    jsr poly_fill
@off:
    rts

light_run:
    lda prv_b
    ora box_b
    bne @go
    rts
@go:
    lda #<scb_lnull
    sta link0
    lda #>scb_lnull
    sta link0+1
    sec
    lda pptr
    sbc #<polyscb
    beq @nopoly
    ldw link0, polyscb
    sec
    lda pptr
    sbc #PSTRIDE
    sta plast
    sta gptr
    lda pptr+1
    sbc #0
    sta plast+1
    sta gptr+1
    ldy #3
    lda #<scb_lnull
    sta (gptr),y
    iny
    lda #>scb_lnull
    sta (gptr),y
    bra @clear
@nopoly:
    stz plast+1
@clear:
    lda prv_b
    bne @doclear
    inc prv_b
    stz prv_t
    stz prv_l
    lda #8
    sta prv_r
@doclear:
    lda prv_t
    sta scb_lclear+9
    lda prv_b
    sec
    sbc prv_t
    sta scb_lclear+14
    sta ctmp
    clc
    adc prv_l
    clc
    adc prv_t
    and #1
    clc
    adc ctmp
    sta ctmp2
    sec
    lda prv_l
    sbc ctmp2
    sta scb_lclear+7
    lda #0
    sbc #0
    sta scb_lclear+8
    sec
    lda prv_r
    sbc prv_l
    clc
    adc ctmp2
    ror
    lsr
    lsr
    clc
    adc #3
    tay
    ldx patend
    lda #$AA
    sta pix_pattern,x
    tya
    tax
    sta pix_pattern
    stz pix_pattern,x
    stx patend
@strips:
    lda link0
    sta scb_lclear+3
    lda link0+1
    sta scb_lclear+4
    lda box_b
    bne @lit
    stz prv_b
    stz scb_lnull+4
    lda #SKIP
    sta scb_mask+1
    jmp @launch
@lit:
    lda link1
    sta scb_lnull+3
    lda link1+1
    sta scb_lnull+4
    lda #LITERAL|REHV
    sta scb_mask+1
    lda box_t
    sta scb_strl+9
    sta scb_strr+9
    sta prv_t
    lda box_b
    sta prv_b
    dec
    sta scb_term+9
    sec
    lda box_b
    sbc box_t
    sta scb_strl+14
    dec
    sta scb_strr+14
    lda box_r
    sta scb_strr+7
    sta scb_term+7
    inc
    inc
    sta prv_r
    lda box_l
    dec
    dec
    sta prv_l
    sta scb_strl+7
    sec
    lda box_r
    sbc prv_l
    lsr
    sta ctmp
    ldx #<(pix_stripl-pix_solid0)
    jsr strip_bits
    lda #80
    sec
    sbc ctmp
    ldx #<(pix_stripr-pix_solid0)
    jsr strip_bits
    lda box_t
    sta MATHD
    lda #80
    sta MATHB
    stz MATHA
    lda prv_l
    lsr
    sta ctmp
    mulwait
    clc
    lda MATHH
    adc ctmp
    tax
    lda MATHG
    adc #0
    tay
    txa
    clc
    adc #<LIGHT
    sta scb_mask+5
    tya
    adc #>LIGHT
    sta scb_mask+6
@launch:
    lda #<LIGHT
    sta VIDBASL
    lda #>LIGHT
    sta VIDBASH
    stz HOFFL
    stz VOFFL
    lda #<scb_lclear
    ldx #>scb_lclear
    jmp suzy_run

strip_bits:
    pha
    lsr
    lsr
    lsr
    lsr
    lsr
    ora #$88
    sta pix_solid0+1,x
    pla
    asl
    asl
    asl
    sta pix_solid0+2,x
    rts
