.segment "RODATA"
headang:  .byte 80,96,112,64,0,0,48,32,16
turnstep: .byte 11,256-11

probex:   .byte 256-7, 7, 256-7, 7
probey:   .byte 256-4, 256-4, 4, 4

.segment "CODE"

cp4:
    lda 2,x
    sta a:2,y
    lda 3,x
    sta a:3,y
cp2:
    lda 0,x
    sta a:0,y
    lda 1,x
    sta a:1,y
    rts

; word at Y = word at X + signed A
adds:
    cmp #0
    clc
    bmi @n
    adc 0,x
    sta a:0,y
    lda #0
    bra @h
@n:
    adc 0,x
    sta a:0,y
    lda #$FF
@h:
    adc 1,x
    sta a:1,y
    rts

accel:
    pha
    phx
    ply
    pla
    bra adds

; v -= v/16
drag:
    lda 1,x
    sta ctmp2
    lda 0,x
    ldy #4
@s:
    pha
    lda ctmp2
    cmp #$80
    ror ctmp2
    pla
    ror
    dey
    bne @s
    sta ctmp
    sec
    lda 0,x
    sbc ctmp
    sta 0,x
    lda 1,x
    sbc ctmp2
    sta 1,x
    rts

player_input:
    lda JOYSTICK
    tax
    eor joyold
    and #$0F
    stx joyold
    stx joy
    and joy
    sta joypress
    rts

player_update:
    lda pstate
    cmp #ST_DEAD
    bne @alive
    jmp player_dead
@alive:
    ldx #pvx
    jsr drag
    ldx #pvy
    jsr drag
    stz wantx
    stz wanty
    lda pstun
    beq @ctl
    dec pstun
    jmp @move
@ctl:
    lda joy
    and #$10
    beq @nr
    ldx #pvx
    lda #<28
    jsr accel
    inc wantx
@nr:
    lda joy
    and #$20
    beq @nl
    ldx #pvx
    lda #256-28
    jsr accel
    dec wantx
@nl:
    lda joy
    and #$40
    beq @nd
    ldx #pvy
    lda #<26
    jsr accel
    inc wanty
@nd:
    lda joy
    and #$80
    beq @nu
    ldx #pvy
    lda #256-26
    jsr accel
    dec wanty
@nu:
@move:
    jsr player_move
    jsr player_pose
    lda pinv
    beq @noinv
    dec pinv
@noinv:
    lda preload
    beq @fire
    dec preload
@fire:
    lda joypress
    and #KEY_A
    beq @nofire
    jsr harpoon_fire
@nofire:
    lda joypress
    and #KEY_B
    beq @notorch
    lda torchon
    eor #1
    sta torchon
    lda #1
    sta torchset
    jsr rc_clear
    lda #SND_TORCH_OFF
    sec
    sbc torchon
    jsr snd_play
@notorch:
    lda phealth
    cmp #MAXHP
    bcs @full
    inc pregen
    bne @full
    inc pregen2
    lda pregen2
    and #3
    bne @full
    inc phealth
@full:
    rts

player_move:
    lda pvx+1
    asl
    lda #0
    bcc @xp
    dec
@xp:
    sta ctmp
    clc
    lda pxf
    adc pvx
    sta pxf
    lda px
    adc pvx+1
    sta qx
    lda px+1
    adc ctmp
    sta qx+1
    mov16 qy, py
    jsr body_free
    bcc @xblock
    mov16 px, qx
    bra @y
@xblock:
    jsr bounce_x
@y:
    lda pvy+1
    asl
    lda #0
    bcc @yp
    dec
@yp:
    sta ctmp
    clc
    lda pyf
    adc pvy
    sta pyf
    lda py
    adc pvy+1
    sta qy
    lda py+1
    adc ctmp
    sta qy+1
    mov16 qx, px
    jsr body_free
    bcc @yblock
    lda qy+1
    bmi @yblock
    bne @yok
    lda qy
    cmp #12
    bcc @yblock
@yok:
    mov16 py, qy
    rts
@yblock:
    jmp bounce_y

bounce_x:
    lda #0
    sec
    sbc pvx
    tax
    lda #0
    sbc pvx+1
    cmp #$80
    ror
    sta pvx+1
    txa
    ror
    sta pvx
    rts

bounce_y:
    lda #0
    sec
    sbc pvy
    tax
    lda #0
    sbc pvy+1
    cmp #$80
    ror
    sta pvy+1
    txa
    ror
    sta pvy
    rts

body_free:
    lda #3
    sta ctmp3
@p:
    ldy ctmp3
    lda probex,y
    ldx #qx
    ldy #wpx
    jsr adds
    ldy ctmp3
    lda probey,y
    ldx #qy
    ldy #wpy
    jsr adds
    jsr world_solid
    bcs @blocked
    dec ctmp3
    bpl @p
    sec
    rts
@blocked:
    clc
    rts

; C = 1 when the 8x8 quadrant at wpx,wpy is solid
world_solid:
    lda wpx+1
    lsr
    lda wpx
    ror
    tax
    lda wpy+1
    lsr
    lda wpy
    ror
    tay
solid_units:
    lda yhi,y
    sta rptr+1
    tya
    asl
    asl
    and #$E0
    ora xcol,x
    sta rptr
    lda (rptr)
    cmp #$10
    bcc @no
    sta rtmp3
    txa
    and #4
    lsr
    lsr
    sta rtmp2
    tya
    and #4
    lsr
    ora rtmp2
    tax
    lda bitmask+4,x
    and rtmp3
    beq @clr
    sec
    rts
@clr:
    clc
@no:
    rts

; one heading angle turns the body, the torch and the harpoon together
player_pose:
    lda wanty
    inc
    sta ctmp
    asl
    clc
    adc ctmp
    sec
    adc wantx
    tay
    cpy #4
    beq @idle
    lda headang,y
    sta ptang
    lda #100
    sta pidle
    bra @steer
@idle:
    lda pidle
    beq @level
    dec pidle
    bra @steer
@level:
    lda pface
    lsr
    ror
    lsr
    sta ptang
@steer:
    lda pturn
    jne @turning
    lda pframe
    cmp pshown
    jne @pose
    sec
    lda ptang
    sbc tang
    and #127
    beq @pose
    cmp #52
    bcc @cw
    cmp #77
    bcs @ccw
    lda tang
    cmp #65
    lda #0
    rol
    eor pface
    sta pturnd
    lda #1
    sta pturn
@turning:
    lda pframe
    cmp pshown
    jne torch_origin
    lda pturn
    cmp #6
    bcs @tdone
    inc pturn
    ldy pturnd
    clc
    lda tang
    adc turnstep,y
    and #127
    sta tang
    lda pturn
    lsr
    clc
    adc #F_DIVER_TURN-1
    sta pframe
    jmp torch_origin
@tdone:
    stz pturn
    lda ptang
    sta tang
    bra @pose
@ccw:
    cmp #120
    bcs @step
    lda #120
    bra @step
@cw:
    cmp #8
    bcc @step
    lda #8
@step:
    clc
    adc tang
    and #127
    sta tang
@pose:
    lda pface
    bne @left
    lda tang
    bra @rel
@left:
    sec
    lda #64
    sbc tang
@rel:
    clc
    adc #32
    and #127
    cmp #65
    bcc @side
    lda pface
    eor #1
    sta pface
    bra @pose
@side:
    adc #4
    lsr
    lsr
    lsr
    sta ctmp
    asl
    adc ctmp
    asl
    sta ctmp
    lda wantx
    ora wanty
    beq @slow
    lda #48
@slow:
    clc
    adc #20
    adc pkick
    sta pkick
    bcc @k
    inc pkickf
    lda pkickf
    cmp #3
    bcc @k
    stz pkickf
@k:
    lda pkickf
    clc
    adc ctmp
    adc #F_DIVER_SWIM
    ldy pstun
    beq @f
    tya
    lsr
    lsr
    and #1
    clc
    adc #F_DIVER_HURT
@f:
    sta pframe

; the torch tip, pulled back to the diver when it would be inside rock
torch_origin:
    ldy tang
    lda raytab+13*128,y
    jsr quarter
    ldx #px
    ldy #lwx
    jsr adds
    lda tang
    clc
    adc #96
    and #127
    tay
    lda raytab+13*128,y
    jsr quarter
    ldx #py
    ldy #lwy
    jsr adds
    lda pturn
    bne @near
    copy4 wpx, lwx
    jsr world_solid
    bcc @r
@near:
    ldx #2
@half:
    clc
    lda lwx,x
    adc px,x
    sta lwx,x
    lda lwx+1,x
    adc px+1,x
    lsr
    sta lwx+1,x
    ror lwx,x
    dex
    dex
    bpl @half
@r:
    rts

quarter:
    cmp #$80
    ror
    cmp #$80
    ror
    rts

player_draw:
    copy4 spx, px
    lda #$01
    sta spen
    lda #$13
    ldx #$45
    ldy #$67
    pha
    lda zone
    and #8
    beq @deep
    pla
    bra @pens
@deep:
    pla
    lda #$B3
    ldx #$CD
    ldy #$EF
@pens:
    sta spen+1
    stx dpen
    sty dtype
    lda #BPP_3|TYPE_NONCOLL
    sta sbpp
    stz sflip
    lda pface
    beq @r
    lda #HFLIP
    sta sflip
@r:
    lda pframe
    ldx #2
    jsr fr_get
    bcs @got
    lda pshown
    ldx #2
    jsr fr_get
    bcc @skip
    bra @emit
@got:
    lda pframe
    sta pshown
@emit:
    lda pinv
    and #2
    bne @skip
    jmp spr_emit
@skip:
    rts

player_hurt:
    ldx pinv
    bne @safe
    ldx pstate
    bne @safe
    sta ctmp
    stz pregen
    stz pregen2
    sec
    lda phealth
    sbc ctmp
    beq @die
    bcc @die
    sta phealth
    lda #75
    sta pinv
    lda #8
    sta pstun
    lda #SND_HURT
    jmp snd_play
@die:
    stz phealth
    lda #ST_DEAD
    sta pstate
    stz pdeadt
    stz torchon
    stz torchset
    stz snd_breath
    lda #SND_DEATH
    jmp snd_play
@safe:
    rts

player_dead:
    inc pdeadt
    ldx #pvx
    jsr drag
    ldx #pvy
    jsr drag
    ldx #pvy
    lda #<6
    jsr accel
    jsr player_move
    lda pdeadt
    lsr
    lsr
    lsr
    lsr
    cmp #2
    bcc @f
    lda #2
@f:
    clc
    adc #F_DIVER_DEAD
    sta pframe
    stz pinv
    lda pdeadt
    cmp #90
    bne @w
    lda #1
    sta fadedir
@w:
    cmp #140
    bne @ret
    jmp player_respawn
@ret:
    rts

player_respawn:
    stz preload
    stz pstun
    stz texttmr
    copy4 px, ckx
    stz pvx
    stz pvx+1
    stz pvy
    stz pvy+1
    stz pstate
    lda #255
    sta zone
    sta arean
    lda #MAXHP
    sta phealth
    sta snd_breath
    lda #90
    sta pinv
    jsr cam_snap
    jsr actors_reset
    jsr view_reset
    lda #255
    sta fadedir
    stz vbls
    rts

cam_snap:
    lda #80
    sta lead
    jsr cam_target
    copy4 camx, ctx
    rts

cam_target:
    ldy #<(80-16)
    lda pface
    beq @lead
    ldy #<(80+16)
@lead:
    cpy lead
    beq @x
    bcs @up
    dec lead
    bra @x
@up:
    inc lead
@x:
    sec
    lda px
    sbc lead
    sta ctx
    lda px+1
    sbc #0
    sta ctx+1
    sec
    lda py
    sbc #51
    sta cty
    lda py+1
    sbc #0
    sta cty+1
    bpl @y0
    stz cty
    stz cty+1
@y0:
    rts

; word at X moves an eighth of the way to the word at Y
ease:
    sec
    lda a:0,y
    sbc 0,x
    sta ctmp
    lda a:1,y
    sbc 1,x
    bmi @neg
    lda ctmp
    clc
    adc #7
    lsr
    lsr
    lsr
@add:
    phx
    ply
    jmp adds
@neg:
    lda ctmp
    eor #$FF
    clc
    adc #8
    lsr
    lsr
    lsr
    eor #$FF
    inc
    bra @add

cam_update:
    jsr cam_target
    ldx #camx
    ldy #ctx
    jsr ease
    ldx #camy
    ldy #cty
    jmp ease
