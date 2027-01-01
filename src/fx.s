FX_BUBBLE = 1
FX_BLOOD  = 2
FX_SMOKE  = 3
FX_SPARK  = 4
FX_INK    = 5

.segment "CODE"

fx_add:
    sta ctmp
    ldx #MAXFX-1
@find:
    lda x_type,x
    beq @free
    dex
    bpl @find
    rts
@free:
    lda ctmp
    sta x_type,x
    jsr rnd
    and #7
    sec
    sbc #4
    sta ctmp
    addsx ctmp3, spx, ctmp
    lda ctmp3
    sta x_xl,x
    lda ctmp3+1
    sta x_xh,x
    lda spy
    sta x_yl,x
    lda spy+1
    sta x_yh,x
    lda seed
    and #7
    sta x_t,x
    rts

fx_update:
    ldx #MAXFX-1
@loop:
    lda x_type,x
    beq @next
    stx acur
    jsr @one
    ldx acur
@next:
    dex
    bpl @loop
    rts
@one:
    inc x_t,x
    ldy x_type,x
    lda x_t,x
    cpy #FX_BLOOD
    beq @blood
    cmp #48
    bcc @rise
@kill:
    stz x_type,x
    rts
@blood:
    cmp #24
    bcs @kill
    lsr
    lsr
    lsr
    clc
    adc #F_BLOOD
    sta afrm
    lda #P_BLOOD0
    sta spen
    lda #P_BLOOD1
    sta spen+1
    bra @draw
@rise:
    cpy #FX_SPARK
    beq @still
    lda x_yl,x
    bne @d
    dec x_yh,x
@d:
    dec x_yl,x
    lda x_t,x
    and #3
    bne @still
    lda x_t,x
    and #8
    beq @r
    lda x_xl,x
    bne @d2
    dec x_xh,x
@d2:
    dec x_xl,x
    bra @still
@r:
    inc x_xl,x
    bne @still
    inc x_xh,x
@still:
    lda x_t,x
    lsr
    lsr
    lsr
    lsr
    cpy #FX_SPARK
    bne @f
    lda x_t,x
    cmp #10
    bcs @kill
    lda #3
@f:
    clc
    adc #F_BUBBLE
    sta afrm
    cpy #FX_INK
    beq @cold
    cpy #FX_SMOKE
    bne @bp
    lda x_t,x
    cmp #13
    bcs @cold
    lda #$71
    bra @smoke
@cold:
    lda #$21
@smoke:
    sta spen+1
    lda #$01
    sta spen
    bra @draw
@bp:
    lda #P_BUBBLE0
    sta spen
    lda #P_BUBBLE1
    sta spen+1
@draw:
    lda x_t,x
    cpy #FX_BLOOD
    bne @zb
    asl
    asl
@zb:
    clc
    adc #48
    sta zx
    sta zy
    lda x_xl,x
    sta spx
    lda x_xh,x
    sta spx+1
    lda x_yl,x
    sta spy
    lda x_yh,x
    sta spy+1
    sec
    lda spx
    sbc camx
    tay
    lda spx+1
    sbc camx+1
    jne @kill
    cpy #160
    jcs @kill
    sec
    lda spy
    sbc camy
    tay
    lda spy+1
    sbc camy+1
    jne @kill
    cpy #106
    jcs @kill
    lda afrm
    ldx #0
    jsr fr_get
    bcc @no
    lda #BPP_2|TYPE_NONCOLL
    sta sbpp
    stz sflip
    ldx acur
    lda x_type,x
    cmp #FX_BLOOD
    beq @zoom
    cmp #FX_SPARK
    beq @flat
    ldy zx
    lda #1
    cpy #64
    bcc @move
    lda #$FF
    cpy #86
    bcc @grow
@move:
    pha
    ldx #spx
    ldy #spx
    jsr adds
    pla
    ldx #spy
    ldy #spy
    jsr adds
@grow:
    jmp spr_grow
@flat:
    jmp spr_emit
@zoom:
    jmp spr_zoom
@no:
    rts

; shoots where the diver points, with a little help toward a close target
harpoon_fire:
    lda hstate
    ora preload
    beq @go
    rts
@go:
    inc hstate
    lda #16
    sta preload
    lda #SND_HARPOON
    jsr snd_play
    lda wantx
    ora wanty
    beq @keep
    lda ptang
    sta tang
    stz pturn
    lda pkick
    pha
    jsr player_pose
    pla
    sta pkick
@keep:
    copy4 hx, lwx
    stz hxf
    stz hyf
    lda tang
    sta hang
    lda #11
    sta fbest
    ldx #MAXACT-1
@aim:
    lda a_hp,x
    beq @next
    lda a_type,x
    beq @next
    cmp #T_BOOM
    bcs @next
    sec
    lda a_xl,x
    sbc lwx
    sta hs
    lda a_xh,x
    sbc lwx+1
    jsr fits8
    bcs @next
    lda hs
    sta ocd
    sec
    lda a_yl,x
    sbc lwy
    sta hs
    lda a_yh,x
    sbc lwy+1
    jsr fits8
    bcs @next
    lda hs
    sta hs+1
    lda ocd
    sta hs
    phx
    jsr atan2
    plx
    tay
    sec
    sbc tang
    and #127
    cmp #64
    bcc @abs
    eor #127
    inc
@abs:
    cmp fbest
    bcs @next
    sta fbest
    sty hang
@next:
    dex
    bpl @aim
    ldy hang
    lda raytab+13*128,y
    ldx #5
    jsr shl16
    sta hvx
    stx hvx+1
    lda hang
    clc
    adc #96
    and #127
    tay
    lda raytab+13*128,y
    ldx #5
    jsr shl16
    sta hvy
    stx hvy+1
    lda #22
    sta hlife
    rts

; signed A << X, result in A (low) and X (high)
shl16:
    stz ctmp
    cmp #0
    bpl @s
    dec ctmp
@s:
    asl
    rol ctmp
    dex
    bne @s
    ldx ctmp
    rts

harpoon_update:
    lda hstate
    bne @fly
    rts
@fly:
    dec hlife
    jeq @gone
    ldx #0
    lda hvx+1
    bpl @xp
    dex
@xp:
    stx ctmp
    clc
    lda hxf
    adc hvx
    sta hxf
    lda hx
    adc hvx+1
    sta hx
    lda hx+1
    adc ctmp
    sta hx+1
    ldx #0
    lda hvy+1
    bpl @yp
    dex
@yp:
    stx ctmp
    clc
    lda hyf
    adc hvy
    sta hyf
    lda hy
    adc hvy+1
    sta hy
    lda hy+1
    adc ctmp
    sta hy+1
    copy4 wpx, hx
    copy4 spx, hx
    jsr world_solid
    bcc @draw
    lda #SND_HARPOON_WALL
    jsr snd_play
    lda #FX_SPARK
    jsr fx_add
@gone:
    stz hstate
    rts
@draw:
    stz sflip
    lda hang
    cmp #64
    bcc @down
    eor #$FF
    clc
    adc #129
    pha
    lda #VFLIP
    sta sflip
    pla
@down:
    cmp #33
    bcc @right
    eor #$FF
    clc
    adc #65
    pha
    lda sflip
    ora #HFLIP
    sta sflip
    pla
@right:
    clc
    adc #4
    lsr
    lsr
    lsr
    clc
    adc #F_HARPOON
    ldx #0
    jsr fr_get
    bcc @no
    lda #P_HARPOON0
    sta spen
    lda #P_HARPOON1
    sta spen+1
    lda #BPP_2|TYPE_NONCOLL
    sta sbpp
    jmp spr_emit
@no:
    rts

; A = height in segments, spx/spy = base
kelp_draw:
    sta acnt
    lda a_anim,x
    lsr
    lsr
    lsr
    sec
    sbc spx
    sta kphase
    stz kidx
    stz kxf
@seg:
    lda scount
    cmp #MAXSPR
    jcs @done
    lda kphase
    sec
    sbc kidx
    and #15
    tay
    lda sine16,y
    sta ctmp
    lda #0
    ldy kidx
    beq @t
@mul:
    clc
    adc ctmp
    dey
    bne @mul
@t:
    sta ktilt
    lda #BPP_2|TYPE_NONCOLL
    sta (sptr)
    ldy #1
    lda #PACKED|REHVST|DRAWUP
    sta (sptr),y
    ldy #5
    lda #16
    sta kstep
    lda acnt
    cmp #2
    bcc @tip
    beq @half
    asl kstep
    dec acnt
    lda #<pix_kelp
    ldx #>pix_kelp
    bra @d
@half:
    lda #<pix_kelp16
    ldx #>pix_kelp16
    bra @d
@tip:
    lda #<pix_kelptip
    ldx #>pix_kelptip
@d:
    sta (sptr),y
    iny
    txa
    sta (sptr),y
    iny
    sec
    lda spx
    sbc orgx
    sta (sptr),y
    iny
    lda spx+1
    sbc orgx+1
    sta (sptr),y
    iny
    sec
    lda spy
    sbc orgy
    sta (sptr),y
    iny
    lda spy+1
    sbc orgy+1
    sta (sptr),y
    ldy #15
    lda #0
    sta (sptr),y
    iny
    sta (sptr),y
    iny
    lda ktilt
    sta (sptr),y
    iny
    asl
    lda #0
    bcc @tp
    dec
@tp:
    sta (sptr),y
    iny
    lda #$01
    sta (sptr),y
    iny
    lda #$34
    sta (sptr),y
    jsr spr_next
    stz ctmp2
    lda ktilt
    bpl @kp
    dec ctmp2
@kp:
    ldx kstep
    cpx #16
    beq @k16
    asl
    rol ctmp2
@k16:
    .repeat 4
    asl
    rol ctmp2
    .endrepeat
    clc
    adc kxf
    sta kxf
    lda ctmp2
    bmi @kn
    adc spx
    sta spx
    bcc @kd
    inc spx+1
    bra @kd
@kn:
    adc spx
    sta spx
    bcs @kd
    dec spx+1
@kd:
    sec
    lda spy
    sbc kstep
    sta spy
    bcs @ky
    dec spy+1
@ky:
    inc kidx
    dec acnt
    jne @seg
@done:
    rts
