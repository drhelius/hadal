T_FRY      = 1
T_JELLY    = 2
T_URCHIN   = 3
T_MINE     = 4
T_CRAB     = 5
T_FANG     = 6
T_SHARK    = 7
T_ANGLER   = 8
T_MORAY    = 9
T_SQUID    = 10
T_BARRA    = 11
T_MANTA    = 12
T_PUFFER   = 14
T_BOOM     = 15
T_LAMP     = 16
T_SHAFT    = 17
T_KELP     = 18
T_PLUME    = 19
T_BUBBLES  = 20
T_RELIC    = 21
T_HEART    = 22
T_SEARCH   = 23
T_PLACE    = 24

.segment "RODATA"

.macro species pool, base, pens, hw, hh, hp, dmg
    .byte pool, base, >(pens), <(pens), hw, hh, hp, dmg
.endmacro

spectab:
    species 0, 0, 0, 0, 0, 0, 0
    species 0, F_FRY, (P_FRY0<<8|P_FRY1), 0, 0, 0, 0
    species 0, F_JELLY, (P_JELLY0<<8|P_JELLY1), 7, 9, 1, 1
    species 0, F_URCHIN, (P_URCHIN0<<8|P_URCHIN1), 6, 4, 1, 1
    species 0, F_MINE, (P_MINE0<<8|P_MINE1), 7, 8, 1, 0
    species 0, F_CRAB, (P_CRAB0<<8|P_CRAB1), 9, 5, 1, 1
    species 0, F_FANG, (P_FANG0<<8|P_FANG1), 10, 7, 1, 1
    species 1, F_SHARK_SWIM, (P_SHARK_SWIM0<<8|P_SHARK_SWIM1), 24, 8, 2, 1
    species 1, F_ANGLER_SWIM, (P_ANGLER_SWIM0<<8|P_ANGLER_SWIM1), 16, 12, 2, 1
    species 1, F_MORAY, (P_MORAY0<<8|P_MORAY1), 9, 6, 1, 1
    species 1, F_SQUID, (P_SQUID0<<8|P_SQUID1), 12, 12, 1, 1
    species 1, F_BARRACUDA, (P_BARRACUDA0<<8|P_BARRACUDA1), 18, 5, 1, 1
    species 1, F_MANTA, (P_MANTA0<<8|P_MANTA1), 0, 0, 0, 0
    species 1, F_TURTLE, (P_TURTLE0<<8|P_TURTLE1), 0, 0, 0, 0
    species 0, F_PUFFER, (P_PUFFER0<<8|P_PUFFER1), 8, 8, 1, 1
    species 1, F_BOOM, (P_BOOM0<<8|P_BOOM1), 0, 0, 0, 0
lamprad:  .byte 24, 21, 20, 25, 20
fryox:    .byte 0, 9, 256-8, 5, 256-12, 14
fryoy:    .byte 0, 256-6, 5, 8, 256-9, 3
sine16:   .byte 0,3,6,7,8,7,6,3,0,256-3,256-6,256-7,256-8,256-7,256-6,256-3
snd_sides:.byte $F7,$FB,$FF,$BF,$7F,0,0
    species 0, F_RELIC, (P_RELIC0<<8|P_RELIC1), 0, 0, 0, 0
    species 0, F_HEART, (P_HEART0<<8|P_HEART1), 0, 0, 0, 0

handlers:
    .word act_none, act_fry, act_jelly, act_urchin, act_mine, act_crab, act_fang, act_shark
    .word act_angler, act_moray, act_squid, act_barra, act_manta, act_manta, act_puffer, act_boom
    .word act_lamp, act_shaft, act_kelp, act_plume, act_bubbles, act_relic, act_heart, act_search, act_place

; trigger distance, windup, lunge speed row, lunge frames, retreat frames, danger, warning, roaming push
hunts:
    .byte 84, 16, 8, 28, 45, 90, 0, 0
    .byte 112, 22, 10, 36, 60, 220, SND_SHARK_NEAR, 6
    .byte 90, 26, 9, 28, 50, 255, SND_ANGLER_ROAR, 0
snd_sine:
    .byte 0, 1, 2, 1, 0, <-1, <-2, <-1
    .byte 0, 3, 4, 3, 0, <-3, <-4, <-3
    .byte 104, 18, 11, 26, 45, 130, 0, 6

.segment "CODE"

rnd:
    lda seed
    asl
    rol seed+1
    bcc @n
    eor #$2D
@n:
    sta seed
    eor seed+1
    rts

actors_reset:
    ldx #MAXACT-1
@c:
    stz a_type,x
    dex
    bpl @c
    ldx #15
@d:
    stz chspawn,x
    dex
    bpl @d
    ldx #MAXFX-1
@e:
    stz x_type,x
    dex
    bpl @e
    stz hstate
rc_clear:
    ldx #127
@r:
    stz rcache,x
    dex
    bpl @r
    rts

chunk_loaded:
    ldx lchk
    stz chspawn,x
    ldy #MAXACT-1
@a:
    lda a_src,y
    lsr
    lsr
    lsr
    cmp lchk
    bne @n
    lda #0
    sta a_type,y
    lda #$FF
    sta a_src,y
@n:
    dey
    bpl @a
    rts

bitmask: .byte 1,2,4,8,16,32,64,128

; checks one chunk per call for entities entering the live area
spawn_chunk:
    lda spchunk
    inc
    and #15
    sta spchunk
    sta lchk
    tax
    lda chtagx,x
    cmp #64
    bcs @ret
    jsr chunk_rec_ptr
    mov16 rptr2, cdst
    ldy #4
    ldx #0
@ent:
    lda (rptr2),y
    beq @ret
    ldx spchunk
    lda chspawn,x
    sta ctmp
    tya
    lsr
    lsr
    dec
    tax
    lda bitmask,x
    and ctmp
    bne @next
    jsr spawn_try
@next:
    iny
    iny
    iny
    iny
    cpy #32
    bcc @ent
@ret:
    rts

spawn_try:
    phy
    ldx spchunk
    iny
    lda chtagx,x
    lsr
    sta spx+1
    lda #0
    ror
    ora (rptr2),y
    sta spx
    iny
    lda chtagy,x
    lsr
    sta spy+1
    lda #0
    ror
    ora (rptr2),y
    sta spy
    sec
    lda spx
    sbc camx
    tax
    lda spx+1
    sbc camx+1
    tay
    txa
    clc
    adc #100
    tax
    tya
    adc #0
    beq @xok
    cmp #1
    bne @no
    cpx #104
    bcs @no
@xok:
    sec
    lda spy
    sbc camy
    sta ctmp
    lda spy+1
    sbc camy+1
    sta ctmp2
    clc
    lda ctmp
    adc #80
    tax
    lda ctmp2
    adc #0
    beq @yok
    cmp #1
    bne @no
    cpx #30
    bcs @no
@yok:
    ldx #MAXACT-1
@find:
    lda a_type,x
    beq @free
    dex
    bpl @find
@no:
    ply
    rts
@free:
    ply
    phy
    lda (rptr2),y
    cmp #32
    bcc @t
    sbc #32-T_LAMP
@t:
    sta a_type,x
    iny
    iny
    iny
    lda (rptr2),y
    sta a_par,x
    lda #0
    ldy spy+1
    cpy #8
    bcc @half
    lda #32
@half:
    sta a_half,x
    jsr unique
    bcc @fresh
    jsr gone_bit
    and gone,y
    beq @fresh
    stz a_type,x
    bra @mark
@fresh:
    jsr act_init
    ply
    phy
    tya
    lsr
    lsr
    dec
    sta ctmp
    lda spchunk
    asl
    asl
    asl
    ora ctmp
    sta a_src,x
@mark:
    ply
    phy
    tya
    lsr
    lsr
    dec
    tax
    lda bitmask,x
    ldx spchunk
    ora chspawn,x
    sta chspawn,x
    ply
    rts

act_init:
    lda spx
    sta a_xl,x
    lda spx+1
    sta a_xh,x
    lda spy
    sta a_yl,x
    lda spy+1
    sta a_yh,x
    stz a_xf,x
    stz a_yf,x
    stz a_vxl,x
    stz a_vxh,x
    stz a_vyl,x
    stz a_vyh,x
    stz a_state,x
    stz a_tmr,x
    stz a_flash,x
    lda #$FF
    sta a_show,x
    jsr rnd
    sta a_anim,x
    and #1
    sta a_face,x
    lda a_type,x
    cmp #T_LAMP
    bcs @r
    asl
    asl
    asl
    tay
    lda spectab+6,y
    sta a_hp,x
@r:
    rts

; C = 1 for things with an identity that never come back: hostile creatures and pickups
unique:
    lda a_type,x
    cmp #T_JELLY
    bcc @no
    cmp #T_MANTA
    bcc @yes
    cmp #T_PUFFER
    beq @yes
    cmp #T_RELIC
    beq @yes
    cmp #T_HEART
    beq @yes
    clc
@no:
    rts
@yes:
    sec
    rts

; relics and hearts share one list, creatures have one per half of the world
gone_bit:
    lda a_par,x
    pha
    lsr
    lsr
    lsr
    cmp #10
    bcc @shared
    clc
    adc a_half,x
@shared:
    tay
    pla
    phx
    and #7
    tax
    lda bitmask,x
    plx
    rts

gone_set:
    jsr gone_bit
    ora gone,y
    sta gone,y
    rts

act_release:
    ldx acur
    stz a_type,x
    lda a_src,x
    bmi @done
    lsr
    lsr
    lsr
    tay
    lda a_src,x
    and #7
    tax
    lda bitmask,x
    eor #$FF
    and chspawn,y
    sta chspawn,y
@done:
    rts

actors_update:
    inc acting
    ldx #MAXACT-1
@loop:
    lda a_type,x
    beq @next
    stx acur
    jsr actor_one
    ldx acur
@next:
    dex
    bpl @loop
    stz acting
    rts

actor_one:
    lda a_xl,x
    sta spx
    sec
    sbc camx
    sta arx
    lda a_xh,x
    sta spx+1
    sbc camx+1
    sta arx+1
    lda a_yl,x
    sta spy
    sec
    sbc camy
    sta ary
    lda a_yh,x
    sta spy+1
    sbc camy+1
    sta ary+1
    clc
    lda arx
    adc #150
    tay
    lda arx+1
    adc #0
    beq @xok
    cmp #1
    jne act_release
    cpy #206
    jcs act_release
@xok:
    clc
    lda ary
    adc #130
    tay
    lda ary+1
    adc #0
    beq @yok
    cmp #1
    jne act_release
    cpy #110
    jcs act_release
@yok:
    jsr act_delta
    lda aabsx
    sta adist
    lda aabsy
    cmp adist
    bcs @ybig
    lsr
    bra @sum
@ybig:
    lsr adist
@sum:
    clc
    adc adist
    bcc @d
    lda #255
@d:
    sta adist
    cmp #180
    bcc @near
    lda a_type,x
    cmp #T_BOOM
    bcs @near
    txa
    eor framecnt
    lsr
    bcc @near
    rts
@near:
    inc a_anim,x
    lda a_type,x
    asl
    tay
    lda handlers,y
    sta ahnd
    lda handlers+1,y
    sta ahnd+1
    jmp (ahnd)

abs8:
    cpy #0
    beq @p
    bpl @big
    cpy #$FF
    bne @big
    eor #$FF
    inc
    beq @big
@p:
    rts
@big:
    lda #255
    rts

act_none:
    rts

; adds the velocity, reverts and bounces when the center lands in rock
act_move:
    ldx acur
    lda a_vxh,x
    asl
    lda #0
    bcc @xp
    dec
@xp:
    sta ctmp
    clc
    lda a_xf,x
    adc a_vxl,x
    sta a_xf,x
    lda a_xl,x
    adc a_vxh,x
    sta qx
    lda a_xh,x
    adc ctmp
    sta qx+1
    lda a_vyh,x
    asl
    lda #0
    bcc @yp
    dec
@yp:
    sta ctmp
    clc
    lda a_yf,x
    adc a_vyl,x
    sta a_yf,x
    lda a_yl,x
    adc a_vyh,x
    sta qy
    lda a_yh,x
    adc ctmp
    sta qy+1
    copy4 wpx, qx
    jsr world_solid
    ldx acur
    bcs @hit
    lda qx
    sta a_xl,x
    sta spx
    lda qx+1
    sta a_xh,x
    sta spx+1
    lda qy
    sta a_yl,x
    sta spy
    lda qy+1
    sta a_yh,x
    sta spy+1
    clc
    rts
@hit:
    sec
    lda #0
    sbc a_vxl,x
    sta a_vxl,x
    lda #0
    sbc a_vxh,x
    sta a_vxh,x
    sec
    lda #0
    sbc a_vyl,x
    sta a_vyl,x
    lda #0
    sbc a_vyh,x
    sta a_vyh,x
    sec
    rts

; the next chase runs from the diver
away:
    lda adx+1
    eor #$80
    sta adx+1
    lda ady+1
    eor #$80
    sta ady+1
    rts

; velocity += toward the player by A on each axis
act_chase:
    sta ctmp
    ldx acur
    lda adx+1
    bmi @l
    jsr vx_add
    bra @y
@l:
    jsr vx_sub
@y:
    lda ady+1
    bmi vy_sub
vy_add:
    clc
    lda a_vyl,x
    adc ctmp
    sta a_vyl,x
    bcc @r
    inc a_vyh,x
@r:
    rts
vy_sub:
    sec
    lda a_vyl,x
    sbc ctmp
    sta a_vyl,x
    bcs @r
    dec a_vyh,x
@r:
    rts
vx_add:
    clc
    lda a_vxl,x
    adc ctmp
    sta a_vxl,x
    bcc @r
    inc a_vxh,x
@r:
    rts
vx_sub:
    sec
    lda a_vxl,x
    sbc ctmp
    sta a_vxl,x
    bcs @r
    dec a_vxh,x
@r:
    rts

drag8:
    ldy #3
@s:
    asl ctmp
    rol
    dey
    bne @s
    sta ctmp
    rts

; v -= v/32
act_drag:
    lda a_vxl,x
    sta ctmp
    lda a_vxh,x
    jsr drag8
    ldy #0
    lda a_vxh,x
    bpl @xp
    dey
@xp:
    sty ctmp2
    sec
    lda a_vxl,x
    sbc ctmp
    sta a_vxl,x
    lda a_vxh,x
    sbc ctmp2
    sta a_vxh,x
    lda a_vyl,x
    sta ctmp
    lda a_vyh,x
    jsr drag8
    ldy #0
    lda a_vyh,x
    bpl @yp
    dey
@yp:
    sty ctmp2
    sec
    lda a_vyl,x
    sbc ctmp
    sta a_vyl,x
    lda a_vyh,x
    sbc ctmp2
    sta a_vyh,x
    rts

; A = frame offset inside the species set
act_draw:
    sta afrm
    lda a_type,x
    asl
    asl
    asl
    tay
    lda spectab+2,y
    sta spen
    lda spectab+3,y
    sta spen+1
    lda spectab+1,y
    clc
    adc afrm
    sta afrm
    lda spectab,y
    sta apool
    lda a_flash,x
    beq @nf
    dec a_flash,x
    lda #$06
    sta spen
    lda #$66
    sta spen+1
@nf:
    lda arx+1
    beq @onx
    inc
    bne @off
    lda arx
    cmp #256-34
    bcc @off
    bra @ony
@onx:
    lda arx
    cmp #160+34
    bcs @off
@ony:
    lda ary+1
    beq @yy
    inc
    bne @off
    lda ary
    cmp #256-22
    bcc @off
    bra @on
@yy:
    lda ary
    cmp #102+22
    bcs @off
@on:
    jsr occ_add
    lda #BPP_2|TYPE_NONCOLL
    sta sbpp
    lda a_face,x
    beq @r
    lda #HFLIP
@r:
    sta sflip
    lda afrm
    ldx apool
    jsr fr_get
    ldx acur
    bcs @got
    lda a_show,x
    cmp #$FF
    beq @off
    ldx apool
    jsr fr_get
    bcc @off
    bra @emit
@got:
    lda afrm
    sta a_show,x
@emit:
    lda zoomed
    beq @plain
    jsr spr_zoom
    bra @off
@plain:
    jsr spr_emit
@off:
    stz zoomed
    ldx acur
    rts

; hurts the player when the hit boxes touch
; vector and distances from the sprite position to the diver
act_delta:
    sec
    lda px
    sbc spx
    sta adx
    lda px+1
    sbc spx+1
    sta adx+1
    sec
    lda py
    sbc spy
    sta ady
    lda py+1
    sbc spy+1
    sta ady+1
    lda adx
    ldy adx+1
    jsr abs8
    sta aabsx
    lda ady
    ldy ady+1
    jsr abs8
    sta aabsy
    rts

act_touch:
    jsr act_delta
    lda a_type,x
    asl
    asl
    asl
    tay
    lda spectab+4,y
    clc
    adc #6
    cmp aabsx
    bcc @no
    lda spectab+5,y
    clc
    adc #3
    cmp aabsy
    bcc @no
    lda spectab+7,y
    beq @hit
    jsr player_hurt
@hit:
    ldx acur
    sec
    rts
@no:
    clc
    rts

; tests the harpoon tip, C = 1 on a kill
act_shot:
    lda hstate
    cmp #1
    bne @no
    lda a_type,x
    asl
    asl
    asl
    tay
    sec
    lda hx
    sbc spx
    sta ctmp
    lda hx+1
    sbc spx+1
    phy
    tay
    lda ctmp
    jsr abs8
    ply
    sec
    sbc #6
    bcc @xin
    cmp spectab+4,y
    bcs @no
@xin:
    sec
    lda hy
    sbc spy
    sta ctmp
    lda hy+1
    sbc spy+1
    phy
    tay
    lda ctmp
    jsr abs8
    ply
    sec
    sbc #6
    bcc @yin
    cmp spectab+5,y
    bcs @no
@yin:
    lda #0
    sta hstate
    lda #6
    sta a_flash,x
    lda #SND_HARPOON_HIT
    jsr snd_play
    lda #FX_BLOOD
    jsr fx_add
    ldx acur
    dec a_hp,x
    bne @no
    jsr act_kill
    sec
    rts
@no:
    clc
    rts

act_kill:
    lda #FX_BLOOD
    jsr fx_add
    lda #FX_BUBBLE
    jsr fx_add
    lda #FX_BUBBLE
    jsr fx_add
    ldx acur
    jsr gone_set
    stz a_type,x
    rts

anim4:
    lda a_anim,x
    lsr
    lsr
    and #3
    rts

danger_add:
    cmp dangert
    bcc @r
    sta dangert
@r:
    rts

act_fry:
    lda a_state,x
    bne @flee
    lda adist
    cmp #26
    bcs @calm
    lda #1
    sta a_state,x
    lda #60
    sta a_tmr,x
@flee:
    dec a_tmr,x
    bne @run
    stz a_state,x
@run:
    jsr away
    lda #30
    jsr act_chase
    bra @mv
@calm:
    lda a_anim,x
    and #31
    bne @mv
    jsr rnd
    ldx acur
    and #127
    sta ctmp
    jsr rnd
    lsr
    bcs @l
    jsr vx_add
    bra @v
@l:
    jsr vx_sub
@v:
    lda ctmp
    lsr
    lsr
    sta ctmp
    jsr rnd
    lsr
    bcs @u
    jsr vy_add
    bra @mv
@u:
    jsr vy_sub
@mv:
    jsr act_drag
    jsr act_move
    jsr act_facev
    copy4 afx, spx
    ldx acur
    lda a_par,x
    cmp #2
    bcs @n1
    lda #4
@n1:
    cmp #7
    bcc @n
    lda #6
@n:
    sta acnt
@fish:
    ldy acnt
    lda fryox-1,y
    sta ctmp
    addsj spx, afx, ctmp
    ldx acur
    lda a_anim,x
    lsr
    lsr
    lsr
    clc
    adc acnt
    adc acnt
    and #15
    tay
    lda sine16,y
    cmp #$80
    ror
    ldy acnt
    clc
    adc fryoy-1,y
    sta ctmp
    addsj spy, afy, ctmp
    ldx acur
    lda a_anim,x
    lsr
    lsr
    clc
    adc acnt
    and #3
    cmp #3
    bne @f
    lda #1
@f:
    jsr act_draw
    dec acnt
    bne @fish
    rts

act_jelly:
    lda a_anim,x
    and #63
    cmp #20
    bne @np
    lda #90
    sta ctmp
    jsr vy_sub
@np:
    lda #2
    sta ctmp
    jsr vy_add
    jsr act_drag
    jsr act_move
    stz a_face,x
    jsr act_touch
    bcc @nt
    lda #SND_JELLY_STING
    jsr snd_play
    ldx acur
@nt:
    jsr act_shot
    bcs @dead
    lda a_anim,x
    lsr
    lsr
    lsr
    and #7
    cmp #6
    bcc @f
    lda #0
@f:
    jsr act_draw
    jsr wave32
    clc
    adc #13
    jmp glow_add
@dead:
    rts

act_urchin:
    sec
    lda spy
    sbc #6
    sta spy
    bcs @nc
    dec spy+1
@nc:
    jsr act_touch
    jsr act_shot
    bcs @dead
    lda a_anim,x
    lsr
    lsr
    lsr
    lsr
    lsr
    and #1
    jsr act_draw
@dead:
    rts

; A = slow wave of this actor, -4..4
wave32:
    lda a_anim,x
    asl
    clc
    adc a_xl,x
    and #127
    tay
    lda raytab+128,y
    rts

act_mine:
    lda a_anim,x
    lsr
    lsr
    lsr
    and #15
    tay
    lda sine16,y
    cmp #$80
    ror
    cmp #$80
    ror
    sta ctmp
    lda spy
    sta afy
    lda spy+1
    sta afy+1
    addsj spy, afy, ctmp
    ldx acur
    lda a_anim,x
    and #31
    bne @nob
    lda adist
    cmp #70
    bcs @nob
    lda #SND_MINE_BEEP
    jsr snd_play
    ldx acur
@nob:
    jsr act_touch
    bcs @bang
    lda hstate
    beq @draw
    jsr act_shot
    bcs @bang
@draw:
    ldx acur
    lda a_anim,x
    lsr
    lsr
    lsr
    lsr
    and #1
    jsr act_draw
    lda spy
    clc
    adc #13
    sta spy
    bcc @c
    inc spy+1
@c:
    lda #3
    sta acnt
@chain:
    lda #F_CHAIN
    ldx #0
    jsr fr_get
    bcc @nochain
    lda #P_CHAIN0
    sta spen
    lda #P_CHAIN1
    sta spen+1
    lda #BPP_2|TYPE_NONCOLL
    sta sbpp
    stz sflip
    jsr spr_emit
    clc
    lda spy
    adc #8
    sta spy
    bcc @c2
    inc spy+1
@c2:
    dec acnt
    bne @chain
@nochain:
    rts
@bang:
    ldx acur
    jsr gone_set
    lda #T_BOOM
    sta a_type,x
    stz a_anim,x
    lda #$FF
    sta a_show,x
    lda ary
    lsr
    lsr
    lsr
    ldy ary+1
    beq @in
    ora #$E0
@in:
    sta shockc
    lda #1
    sta shake
    lda #SND_EXPLOSION
    jmp snd_play

act_boom:
    lda adist
    cmp #34
    bcs @safe
    lda #2
    jsr player_hurt
    ldx acur
@safe:
    lda a_anim,x
    cmp #20
    bcs @end
    pha
    asl
    asl
    asl
    clc
    adc #44
    bcc @z
    lda #255
@z:
    sta zx
    sta zy
    inc zoomed
    pla
    lsr
    lsr
    jsr act_draw
    lda a_anim,x
    asl
    eor #$FF
    clc
    adc #56
    jsr glow_add
    lda #FX_BUBBLE
    jmp fx_add
@end:
    stz a_type,x
    rts

act_crab:
    lda a_tmr,x
    beq @walk
    dec a_tmr,x
    bra @draw
@walk:
    jsr rnd
    ldx acur
    cmp #4
    bcs @go
    lda #30
    sta a_tmr,x
@go:
    lda a_anim,x
    and #1
    bne @draw
    lda a_face,x
    bne @left
    lda #12
    ldy #0
    bra @probe
@left:
    lda #256-12
    ldy #$FF
@probe:
    clc
    adc spx
    sta wpx
    tya
    adc spx+1
    sta wpx+1
    sec
    lda spy
    sbc #6
    sta wpy
    lda spy+1
    sbc #0
    sta wpy+1
    jsr world_solid
    bcs @turn
    clc
    lda spy
    adc #4
    sta wpy
    lda spy+1
    adc #0
    sta wpy+1
    jsr world_solid
    bcc @turn
    ldx acur
    lda a_face,x
    beq @r
    lda a_xl,x
    bne @d
    dec a_xh,x
@d:
    dec a_xl,x
    bra @draw
@r:
    inc a_xl,x
    bne @draw
    inc a_xh,x
    bra @draw
@turn:
    ldx acur
    lda a_face,x
    eor #1
    sta a_face,x
    lda #20
    sta a_tmr,x
@draw:
    sec
    lda spy
    sbc #6
    sta spy
    bcs @nc
    dec spy+1
@nc:
    jsr act_touch
    jsr act_shot
    bcs @dead
    jsr anim4
    jsr act_draw
@dead:
    rts

wander:
    lda a_anim,x
    and #63
    bne @r
    jsr rnd
    ldx acur
    and #127
    sta ctmp
    lda seed+1
    bmi @l
    jsr vx_add
    bra @y
@l:
    jsr vx_sub
@y:
    lsr ctmp
    lda seed
    bmi @u
    jmp vy_add
@u:
    jmp vy_sub
@r:
    rts

; roams until the diver comes close, warns, lunges once in a straight line, then swims away
hunt:
    lda a_type,x
    sec
    sbc #T_FANG
    asl
    asl
    asl
    tay
    sty huntr
    lda a_state,x
    jeq @roam
    cmp #2
    beq @lunge
    bcs @away
    lda hunts+5,y
    jsr danger_add
    jsr act_facep
    dec a_tmr,x
    jne @drag
    lda pstate
    bne @leave
    lda adist
    bmi @leave
    lda #2
    sta a_state,x
    lda hunts+3,y
    sta a_tmr,x
    lda hunts+2,y
    jsr lunge_at
    lda #SND_SQUID
    jsr snd_play
    ldx acur
    bra @go
@lunge:
    lda hunts+5,y
    jsr danger_add
    dec a_tmr,x
    beq @missed
@go:
    jsr act_move
    jcc act_facev
    bra @leave
@missed:
    dec a_try,x
    beq @leave
    lda adist
    cmp #120
    bcs @leave
    ldy huntr
    lda #1
    sta a_state,x
    lda hunts+1,y
    sta a_tmr,x
    jmp @drag
@leave:
    lda #60
    sta a_tmr,x
    lda #3
    sta a_state,x
    jmp act_facev
@away:
    jsr away
    lda #12
    jsr act_chase
    dec a_tmr,x
    bne @drag2
    stz a_state,x
    ldy huntr
    lda hunts+4,y
    sta a_tmr,x
    bra @drag2
@roam:
    lda a_tmr,x
    beq @ready
    dec a_tmr,x
    bra @swim
@ready:
    lda pstate
    bne @swim
    lda adist
    cmp hunts,y
    bcs @swim
    lda #2
    cpy #8
    bne @tries
    inc
@tries:
    sta a_try,x
    lda #1
    sta a_state,x
    lda hunts+1,y
    sta a_tmr,x
    lda hunts+6,y
    beq @drag
    jsr snd_play
    ldx acur
@drag:
    jsr act_drag
    jsr act_drag
    jsr act_drag
    jmp act_move
@swim:
    lda hunts+7,y
    beq @wander
    sta ctmp
    lda a_face,x
    bne @l
    jsr vx_add
    bra @cruise
@l:
    jsr vx_sub
@cruise:
    jsr act_drag
    jsr act_move
    bcc @r
    lda a_face,x
    eor #1
    sta a_face,x
@r:
    rts
@wander:
    jsr wander
@drag2:
    jsr act_drag
    jsr act_move
act_facev:
    lda a_vxh,x
    asl
    lda #0
    rol
    sta a_face,x
    rts

act_facep:
    lda adx+1
    asl
    lda #0
    rol
    sta a_face,x
    rts

; velocity of A quarters of a pixel per frame toward the diver
; A = diver speed high, ctmp = low, Y = distance: where the diver will be 8 frames later
lead_by:
    sty ctmp2
    asl ctmp
    rol
    asl ctmp
    rol
    asl ctmp
    rol
    clc
    adc ctmp2
    bvs @near
    cmp #$80
    bne @fits
@near:
    lda ctmp2
@fits:
    rts

lunge_at:
    pha
    lda pvx
    sta ctmp
    lda pvx+1
    ldy adx
    jsr lead_by
    sta hs
    lda pvy
    sta ctmp
    lda pvy+1
    ldy ady
    jsr lead_by
    sta hs+1
    jsr atan2
    plx
    pha
    jsr @part
    phx
    ldx acur
    sta a_vxl,x
    pla
    sta a_vxh,x
    ldx lunk
    pla
    clc
    adc #96
    and #127
    jsr @part
    phx
    ldx acur
    sta a_vyl,x
    pla
    sta a_vyh,x
    rts
@part:
    stx lunk
    tay
    lda rowlo,x
    sta mptr
    lda rowhi,x
    sta mptr+1
    lda (mptr),y
    ldx #4
    jmp shl16

act_fang:
    jsr hunt
    jsr act_bite
    bcs @dead
    lda a_state,x
    beq @sw
    cmp #3
    beq @sw
    lda #3
    bra @d
@sw:
    jsr anim4
    cmp #3
    bne @d
    lda #1
@d:
    jsr act_draw
@dead:
    rts

; contact and harpoon tests shared by the hunters, C = 1 when it dies
act_bite:
    lda a_state,x
    cmp #3
    bcs @nt
    jsr act_touch
    bcc @nt
    lda #3
    sta a_state,x
    lda #70
    sta a_tmr,x
    lda #SND_BITE
    jsr snd_play
    ldx acur
    jsr act_recoil
@nt:
    jmp act_shot

act_recoil:
    sec
    lda #0
    sbc a_vxl,x
    sta a_vxl,x
    lda #0
    sbc a_vxh,x
    sta a_vxh,x
    sec
    lda #0
    sbc a_vyl,x
    sta a_vyl,x
    lda #0
    sbc a_vyh,x
    sta a_vyh,x
    rts

; states 4 and 5 are the turn, before and after an attack
act_shark:
    lda a_state,x
    cmp #4
    bcs @turn
    lda a_face,x
    pha
    jsr hunt
    pla
    cmp a_face,x
    beq @same
    ldy a_state,x
    cpy #2
    beq @same
    sta a_face,x
    lda #4
    cpy #1
    beq @ts
    inc
@ts:
    sta a_state,x
    stz a_tmr,x
@same:
    jsr act_bite
    bcs @dead
    lda a_state,x
    beq @sw
    cmp #3
    bcs @sw
    lda a_anim,x
    lsr
    lsr
    lsr
    and #1
    clc
    adc #F_SHARK_BITE-F_SHARK_SWIM
    bra @d
@sw:
    lda a_anim,x
    lsr
    lsr
    and #7
@d:
    jmp act_draw
@dead:
    rts
@turn:
    jsr act_drag
    jsr act_move
    jsr act_shot
    bcs @dead
    inc a_tmr,x
    lda a_tmr,x
    lsr
    lsr
    cmp #5
    bcs @tdone
    adc #F_SHARK_TURN-F_SHARK_SWIM
    bra @d
@tdone:
    lda a_face,x
    eor #1
    sta a_face,x
    lda a_state,x
    cmp #4
    beq @again
    stz a_state,x
    lda #150
    bra @t0
@again:
    lda #1
    sta a_state,x
    lda hunts+(T_SHARK-T_FANG)*8+1
@t0:
    sta a_tmr,x
    bra @sw

act_angler:
    jsr hunt
    jsr act_bite
    bcs @dead
    lda a_state,x
    beq @calm
    cmp #3
    beq @calm
    lda a_anim,x
    lsr
    lsr
    and #3
    cmp #3
    bne @b
    lda #1
@b:
    clc
    adc #F_ANGLER_BITE-F_ANGLER_SWIM
    bra @d
@calm:
    jsr anim4
@d:
    jsr act_draw
    lda a_face,x
    bne @left
    lda #LUREX
    bra @lure
@left:
    lda #256-LUREX
@lure:
    sta ctmp
    copy4 afx, spx
    ldx acur
    addsj spx, afx, ctmp
    lda #256-LUREY
    sta ctmp
    addsj spy, afy, ctmp
    ldx acur
    jsr wave32
    clc
    adc #11
    jmp glow_add
@dead:
    rts

act_moray:
    lda a_par,x
    and #1
    sta a_face,x
    lda a_state,x
    bne @out
    lda a_tmr,x
    beq @ready
    dec a_tmr,x
    bra @draw
@ready:
    lda aabsx
    cmp #48
    bcs @draw
    lda aabsy
    cmp #18
    bcs @draw
    lda adx+1
    asl
    lda #0
    rol
    cmp a_face,x
    bne @draw
    lda #1
    sta a_state,x
    lda #SND_SQUID
    jsr snd_play
    ldx acur
    bra @draw
@out:
    inc a_state,x
    lda #160
    jsr danger_add
    lda a_state,x
    cmp #70
    bcc @draw
    stz a_state,x
    lda #120
    sta a_tmr,x
@draw:
    lda a_state,x
    cmp #40
    bcc @ext
    eor #$FF
    clc
    adc #70
    lsr
    lsr
@ext:
    lsr
    cmp #5
    bcc @f
    lda #4
@f:
    pha
    asl
    asl
    asl
    clc
    adc #6
    ldy a_face,x
    beq @r
    eor #$FF
    inc
@r:
    sta ctmp
    lda spx
    sta afx
    lda spx+1
    sta afx+1
    addsj spx, afx, ctmp
    sec
    lda px
    sbc spx
    tax
    lda px+1
    sbc spx+1
    tay
    txa
    jsr abs8
    sta aabsx
    ldx acur
    lda a_state,x
    beq @safe
    jsr act_touch
    jsr act_shot
    bcc @safe
    pla
    rts
@safe:
    lda #30
    ldy a_face,x
    beq @r2
    lda #256-30
@r2:
    sta ctmp
    addsj spx, afx, ctmp
    ldx acur
    pla
    jmp act_draw

; shy: jets away behind a cloud of ink
act_squid:
    lda a_anim,x
    cmp #48
    bcc @phase
    lda #0
    sta a_anim,x
@phase:
    tay
    bne @glide
    lda adist
    cmp #72
    bcs @far
    jsr away
    lda #170
    jsr act_chase
    lda #SND_SQUID
    jsr snd_play
    lda #5
    sta acnt
@ink:
    lda #FX_INK
    jsr fx_add
    dec acnt
    bne @ink
    ldx acur
    bra @glide
@far:
    jsr wander
@glide:
    jsr act_drag
    jsr act_move
    jsr act_facev
    jsr act_touch
    bcc @nt
    jsr act_recoil
@nt:
    jsr act_shot
    bcs @dead
    lda a_anim,x
    lsr
    lsr
    lsr
    jmp act_draw
@dead:
    rts

act_barra:
    jsr hunt
    jsr act_bite
    bcs @dead
    lda a_state,x
    cmp #2
    bne @d
    lda #80
    sta zx
    lda #56
    sta zy
    inc zoomed
@d:
    jsr anim4
    jmp act_draw
@dead:
    rts

; blows up when the diver comes too close
act_puffer:
    lda adist
    cmp #44
    bcs @calm
    lda a_tmr,x
    cmp #16
    bcs @size
    inc a_tmr,x
    cmp #2
    bne @size
    lda #SND_PUFF
    jsr snd_play
    ldx acur
    bra @size
@calm:
    lda a_tmr,x
    beq @size
    dec a_tmr,x
@size:
    jsr wander
    jsr act_drag
    jsr act_drag
    jsr act_move
    jsr act_facev
    lda a_tmr,x
    cmp #9
    bcc @soft
    jsr act_touch
    bcc @soft
    jsr act_recoil
@soft:
    jsr act_shot
    bcs @dead
    jsr wave32
    sta ctmp
    lda a_tmr,x
    asl
    asl
    clc
    adc #48
    sec
    sbc ctmp
    sta zy
    clc
    adc ctmp
    adc ctmp
    sta zx
    inc zoomed
    lda a_tmr,x
    cmp #9
    lda #0
    rol
    jmp act_draw
@dead:
    rts

act_manta:
    lda #5
    sta ctmp
    lda a_face,x
    bne @l
    jsr vx_add
    bra @mv
@l:
    jsr vx_sub
@mv:
    lda a_anim,x
    lsr
    lsr
    lsr
    lsr
    and #15
    tay
    lda sine16,y
    sta a_vyl,x
    asl
    lda #0
    bcc @p
    dec
@p:
    sta a_vyh,x
    jsr act_drag
    jsr act_move
    jsr act_facev
    lda a_anim,x
    lsr
    lsr
    lsr
    and #7
    cmp #6
    bcc @d
    eor #$0F
    sbc #4
@d:
    jmp act_draw

; swims a slow ellipse around the diver, the yaw frame follows the heading
act_lamp:
    ldy a_par,x
    cpy #5
    bcc @k
    ldy #0
@k:
    lda lamprad,y
    sta acnt
    cpy #1
    beq @flick
    cpy #2
    beq @blink
    cpy #0
    beq @on
    lda a_anim,x
    lsr
    lsr
    lsr
    and #15
    tay
    lda sine16,y
    cmp #$80
    ror
    clc
    adc acnt
    sta acnt
    bra @on
@blink:
    lda a_anim,x
    and #63
    cmp #10
    bcc @on
    rts
@flick:
    lda a_state,x
    beq @fon
    dec a_state,x
    rts
@fon:
    jsr rnd
    ldx acur
    cmp #14
    bcs @on
    and #7
    sta a_state,x
@on:
    jsr rnd
    and #1
    ldx acur
    adc acnt
    jmp glow_add

; daylight through a hole in the roof, the parameter is the number of rays
act_shaft:
    lda a_par,x
    lsr
    inc
    sta acnt
    copy4 afx, spx
    lda ary+1
    bpl @inside
    sec
    lda #0
    sbc ary
    sta afr
    lda #0
    sbc ary+1
    bne @far
    lda afr
    cmp #180
    bcs @far
    sta MATHD
    lda #SHAFTTILT
    sta MATHB
    stz MATHA
    mulwait
    sec
    lda afx
    sbc MATHG
    sta afx
    bcs @ny
    dec afx+1
@ny:
    mov16 afy, camy
@inside:
    lda #256-SHAFTTILT
    sta btilt
    lda #SHAFTANG
    sta bang
@strip:
    copy4 lwx, afx
    ldx acur
    lda acnt
    lsr
    ror
    lsr
    ror
    adc a_xl,x
    sta ctmp
    lda framecnt
    asl
    adc ctmp
    and #127
    tay
    lda raytab+2*128,y
    clc
    adc #14
    ldx #0
    jsr beam
    clc
    lda afx
    adc #12
    sta afx
    bcc @nc
    inc afx+1
@nc:
    dec acnt
    bne @strip
@far:
    rts

act_kelp:
    lda arx+1
    beq @x
    inc
    bne @no
    lda arx
    cmp #256-24
    bcc @no
    bra @go
@x:
    lda arx
    cmp #184
    bcs @no
@go:
    lda a_par,x
    cmp #3
    bcs @n
    lda #3
@n:
    cmp #8
    bcc @m
    lda #7
@m:
    jmp kelp_draw
@no:
    rts

act_plume:
    lda a_anim,x
    and #3
    bne @h
    lda #FX_SMOKE
    jsr fx_add
    ldx acur
@h:
    lda aabsx
    cmp #12
    bcs @r
    lda ady+1
    bpl @r
    lda aabsy
    cmp #56
    bcs @r
    lda #1
    jmp player_hurt
@r:
    rts

act_bubbles:
    lda a_anim,x
    and #15
    bne @r
    jsr rnd
    and #3
    beq @r
    lda #FX_BUBBLE
    jmp fx_add
@r:
    rts

; C = 1 when the diver takes the thing
taken:
    lda adist
    cmp #15
    bcs @no
    lda pstate
    bne @no
    jsr gone_set
    stz a_type,x
    sec
    rts
@no:
    clc
    rts

; turns a flat pickup around its axis
spin:
    lda a_anim,x
    asl
    and #127
    tay
    lda raytab+13*128,y
    bpl @p
    eor #$FF
    inc
@p:
    clc
    adc #14
    sta zx
    lda #64
    sta zy
    inc zoomed
    rts

act_relic:
    jsr taken
    bcc @draw
    inc relicn
    lda #MAXHP
    sta phealth
    lda #SND_RELIC
    jsr snd_play
    jmp hud_relic
@draw:
    jsr spin
    lda a_par,x
    and #3
    jsr act_draw
    jsr wave32
    clc
    adc #12
    jsr glow_add
    ldx acur
    lda a_anim,x
    and #31
    bne @r
    lda #FX_SPARK
    jmp fx_add
@r:
    rts

act_heart:
    lda phealth
    cmp #MAXHP
    bcs @draw
    jsr taken
    bcc @draw
    inc phealth
    lda #FX_BUBBLE
    jsr fx_add
    lda #SND_HEART
    jmp snd_play
@draw:
    jsr spin
    lda #0
    jsr act_draw
    jsr wave32
    clc
    adc #10
    jmp glow_add

act_search:
    lda a_anim,x
    lsr
    bcs @t
    inc a_par,x
@t:
    lda a_par,x
    and #127
    sta lsang
    ldy aabsx
    cpy #104
    bcc @row
    clc
    adc #26
    asl
    eor adx+1
    bpl @row
    lda lsang
    clc
    adc #38
    asl
    eor adx+1
    bmi @r
@row:
    ldy aabsy
    cpy #64
    bcc @lit
    lda lsang
    clc
    adc #6
    asl
    eor ady+1
    bpl @lit
    lda lsang
    sec
    sbc #6
    asl
    eor ady+1
    bmi @r
@lit:
    copy4 lsx, spx
    inc lson
    lda #12
    jmp glow_add
@r:
    rts

act_place:
    lda adist
    cmp #90
    bcs @r
    lda pstate
    bne @r
    copy4 ckx, px
@r:
    rts
