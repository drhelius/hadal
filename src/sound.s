SND_NONE         = 0
SND_HARPOON      = 1
SND_HARPOON_HIT  = 2
SND_HARPOON_WALL = 3
SND_TORCH_ON     = 4
SND_TORCH_OFF    = 5
SND_HURT         = 6
SND_DEATH        = 7
SND_BITE         = 8
SND_JELLY_STING  = 9
SND_EXPLOSION    = 10
SND_SHARK_NEAR   = 11
SND_ANGLER_ROAR  = 12
SND_RELIC        = 13
SND_PLACE        = 14
SND_SQUID        = 15
SND_MINE_BEEP    = 16
SND_LEVIATHAN    = 17
SND_HEART        = 20
SND_PUFF         = 21
SND_COUNT        = 22

SND_TITLE        = 255

.segment "ZEROPAGE"
snd_ptr:    .res 2
snd_rnd:    .res 2
snd_tmp:    .res 2
snd_clk:    .res 1
snd_busy:   .res 1

.segment "BSS"
snd_zone:   .res 1
snd_danger: .res 1
snd_breath: .res 1
snd_exhale: .res 1
snd_req:    .res 2
snd_reqp:   .res 2
snd_cnt:    .res 3
snd_idx:    .res 3
snd_base:   .res 3
snd_ech:    .res 3
snd_pri:    .res 3
snd_wav:    .res 3
snd_tgt:    .res 3
snd_rate:   .res 3
snd_vl:     .res 3
snd_vh:     .res 3
snd_pl:     .res 3
snd_ph:     .res 3
snd_dpl:    .res 3
snd_dph:    .res 3
snd_ofs:    .res 3
snd_evt:    .res 1
snd_bt:     .res 1
snd_bf:     .res 1
snd_bn:     .res 1
snd_ht:     .res 1
snd_bs:     .res 1
snd_sea:    .res 1
snd_seat:   .res 1
snd_bssend:

.segment "INIT"

snd_init:
    php
    sei
    ldx #<(snd_bssend-snd_zone-1)
@z:
    stz snd_zone,x
    dex
    bpl @z
    ldx #$1F
@r:
    stz AUDIO0,x
    dex
    bpl @r
    stz MSTEREO
    lda #$AA
    sta MPAN
    lda #$A9
    sta AUD0FEED
    lda #1
    sta AUD0SHIFT
    dec
    dec
    sta snd_sea
    sta snd_seat
    sta snd_rnd
    sta snd_rnd+1
    sta AUD0BKUP
    sta ATTENREG0
    sta ATTENREG1
    sta ATTENREG2
    sta ATTENREG3
    lda #$39
    sta AUD0CTLA
    lda #40
    sta snd_evt
    plp
    rts

.segment "CODE"

snd_play:
    phx
    phy
    pha
    tax
    ldy #0
    lda snd_prio,x
    bpl @c
    iny
@c:
    ldx snd_req,y
    cmp snd_prio,x
    bcc @d
    lda acting
    beq @mid
    lda arx+1
    beq @on
    asl
    lda #0
    bcs @side
@right:
    lda #4
    bra @side
@on:
    lda arx
    cmp #160
    bcs @right
    .repeat 5
    lsr
    .endrepeat
    bra @side
@mid:
    lda #2
@side:
    tax
    pla
    pha
    sei
    sta snd_req,y
    lda snd_sides,x
    sta snd_reqp,y
    cli
@d:
    pla
    ply
    plx
    rts

snd_tick:
    lsr snd_rnd+1
    ror snd_rnd
    bcc @r
    lda snd_rnd+1
    eor #$B4
    sta snd_rnd+1
@r:
    stz snd_busy
    ldx #2
    lda snd_reqp
    ldy snd_req
    beq @q1
    stz snd_req
    bra @q
@q1:
    ldx #0
    lda snd_reqp+1
    ldy snd_req+1
    beq @q2
    stz snd_req+1
@q:
    sta snd_tmp
    lda snd_prio,y
    cmp snd_pri,x
    bcc @v
    beq @v
    sta snd_pri,x
    lda snd_tmp
    sta ATTENREG1,x
    lda snd_fx,y
    jsr snd_go
    bra @v
@q2:
    inc snd_clk
    lda snd_clk
    lsr
    bcc @sea
    jsr snd_life
    bra @v
@sea:
    jsr snd_swell
@v:
    ldx #2
    jsr snd_voice
    lda snd_busy
    bne @nb
    ldx #1
    jsr snd_voice
@nb:
    ldx #0

snd_voice:
    ldy snd_hw,x
    lda snd_cnt,x
    bne @run
    jmp @leak
@run:
    dec snd_cnt,x
    bne @env
    jmp @next
@env:
    lda snd_rate,x
    and #7
    cmp #3
    bcc @fast
    dec
    sta snd_tmp
    lda snd_clk
    lsr
    bcs @vdone
    lda snd_tmp
@fast:
    tay
    sec
    lda snd_tgt,x
    sbc snd_vh,x
    beq @vdone
    stz snd_tmp
@s:
    cmp #$80
    ror
    ror snd_tmp
    dey
    bne @s
    tay
    clc
    lda snd_tmp
    adc snd_vl,x
    sta snd_vl,x
    tya
    adc snd_vh,x
    sta snd_vh,x
    ldy snd_hw,x
    sta AUDIO0,y
@vdone:
    ldy snd_hw,x
    clc
    lda snd_pl,x
    adc snd_dpl,x
    sta snd_pl,x
    lda snd_ph,x
    adc snd_dph,x
    sta snd_ph,x
    lda snd_rate,x
    and #$F8
    beq @per
    bpl @vib
    lda snd_rnd
    and #7
    bra @add
@vib:
    pha
    lda snd_clk
    lsr
    and #7
    tay
    pla
    and #$20
    beq @v1
    lda snd_sine+8,y
    bra @v2
@v1:
    lda snd_sine,y
@v2:
    ldy snd_hw,x
@add:
    clc
    adc snd_ph,x
    bra @put
@per:
    lda snd_ph,x
@put:
    sta AUDIO0+4,y
@leak:
    lda AUDIO0+2,y
    beq @z
    pha
    lda snd_wav,x
    and #15
    cmp #SND_NLOW
    beq @noise
    pla
    bra @tone
@noise:
    pla
    cmp #$80
    ror
    bra @w
@tone:
    bmi @n
    dec
    bra @w
@n:
    inc
@w:
    sta AUDIO0+2,y
@z:
    rts
@next:
    lda snd_busy
    bne @wait
    lda snd_wav,x
    bmi @end
    lda snd_idx,x
    inc
    jmp snd_start
@wait:
    inc snd_cnt,x
    bra @leak
@end:
    lda #0
    sta AUDIO0,y
    sta snd_pri,x
    sta snd_vh,x
    sta snd_tgt,x
    lda snd_base,x
    bpl @leak
    lda snd_ech,x
    inc snd_ech,x
    cmp #2
    bcs @leak
    lsr
    bcs @again
    lda #SND_GAP
    sta snd_cnt,x
    bra @leak
@again:
    lda snd_base,x
    and #$7F
    bra snd_start

snd_go:
    sta snd_base,x
    stz snd_ech,x
    pha
    lda snd_rnd
    and #15
    sta snd_ofs,x
    pla
    and #$7F

snd_start:
    inc snd_busy
    sta snd_idx,x
    stz snd_ptr+1
    asl
    sta snd_ptr
    asl
    rol snd_ptr+1
    adc snd_ptr
    bcc @c
    inc snd_ptr+1
    clc
@c:
    adc #<snd_pats
    sta snd_ptr
    lda snd_ptr+1
    adc #>snd_pats
    sta snd_ptr+1
    ldy #5
    lda (snd_ptr),y
    pha
    asl
    asl
    asl
    asl
    sta snd_dpl,x
    pla
    lsr
    lsr
    lsr
    lsr
    eor #8
    sec
    sbc #8
    sta snd_dph,x
    ldy #3
    lda (snd_ptr),y
    sta snd_rate,x
    dey
    lda (snd_ptr),y
    ldy snd_ech,x
    beq @loud
    lsr
    pha
    lsr
    lsr
    sta snd_tmp
    pla
    sec
    sbc snd_tmp
@loud:
    sta snd_tgt,x
    lda (snd_ptr)
    sta snd_cnt,x
    ldy #1
    lda (snd_ptr),y
    sta snd_wav,x
    and #$20
    beq @fresh
    rts
@fresh:
    lda snd_wav,x
    and #$40
    beq @o
    lda snd_ofs,x
@o:
    ldy #4
    clc
    adc (snd_ptr),y
    sta snd_ph,x
    stz snd_pl,x
    stz snd_vl,x
    stz snd_vh,x
    lda snd_wav,x
    and #15
    asl
    sta snd_tmp
    ldy snd_hw,x
    lda #0
    sta AUDIO0,y
    sta AUDIO0+5,y
    sta AUDIO0+7,y
    inc
    sta AUDIO0+3,y
    lda snd_ph,x
    sta AUDIO0+4,y
    lda #0
    sta AUDIO0+6,y
    phx
    ldx snd_tmp
    lda snd_waves+1,x
    sta AUDIO0+1,y
    lda snd_waves,x
    sta AUDIO0+5,y
    plx
    rts

snd_swell:
    ldx #0
    ldy snd_zone
    cpy #8
    bcs @v
    lda snd_rnd+1
    and #$FE
    sta AUD0SHIFT
    ldx snd_seav,y
@v:
    stx AUD0VOL
    lda AUD0OUT
    cmp #$80
    ror
    sta AUD0OUT
    lda snd_clk
    and #2
    bne @x
    lda snd_sea
    cmp snd_seat
    beq @new
    bcc @up
    dec
    dec
@up:
    inc
    sta snd_sea
    sta AUD0BKUP
@x:
    rts
@new:
    lda snd_rnd
    ora #$39
    sta snd_seat
    rts

snd_life:
    lda snd_breath
    beq @idle
    lda snd_danger
    lsr
    clc
    adc snd_bf
    sta snd_bf
    lda snd_bt
    adc #0
    inc
    sta snd_bt
    cmp snd_bn
    bcc @run
    lda snd_rnd
    and #31
    clc
    adc #SND_CYCLE
    sta snd_bn
    stz snd_bt
    stz snd_bs
    lda #SND_G_INHALE
    bra @bgo
@run:
    cmp #64
    bcc @heart
    ldy snd_bs
    bne @tail
    iny
    sty snd_bs
    sty snd_exhale
    lda #SND_G_EXHALE
@bgo:
    ldx #1
    jsr snd_go
    bra @heart
@idle:
    lda #255
    sta snd_bt
    stz snd_bn
    bra @heart
@tail:
    cmp #120
    bcs @heart
    ldy snd_cnt+1
    bne @heart
    lda snd_rnd
    and #14
    bne @heart
    lda #SND_G_BUBBLE
    ldx #1
    jsr snd_go
    sec
    lda #140
    sbc snd_bt
    lsr
    lsr
    lsr
    lsr
    inc
    sta snd_tgt+1
@heart:
    lda snd_busy
    bne @x
    lda snd_danger
    cmp #160
    bcc @quiet
    dec snd_ht
    beq @beat
    bpl @x
@beat:
    lda #26
    sta snd_ht
    lda snd_cnt
    bne @x
    lda #$FF
    sta ATTENREG1
    lda #SND_G_HEART
    bra @ev
@quiet:
    lda snd_clk
    and #6
    bne @x
    dec snd_evt
    bne @x
    lda snd_rnd
    and #63
    adc #32
    sta snd_evt
    lda snd_zone
    cmp #8
    bcs @x
    ldy snd_cnt
    bne @x
    asl
    asl
    sta snd_tmp
    lda snd_rnd+1
    and #3
    ora snd_tmp
    tay
    lda snd_zev,y
    beq @x
    pha
    lda snd_rnd
    and #3
    cmp #2
    adc #0
    tay
    lda snd_sides,y
    sta ATTENREG1
    pla
@ev:
    ldx #0
    jmp snd_go
@x:
    rts

.segment "RODATA"

SND_GAP   = 7
SND_CYCLE = 184

SND_TRI16 = 0
SND_TRI8  = 1
SND_TRI4  = 2
SND_NLOW  = 3
SND_HISS  = 4
SND_VOWEL = 5
SND_METAL = 6
SND_WOOD  = 7
SND_GLASS = 8
SND_GROWL = 9

snd_waves:
    .byte $3C,$04, $3B,$04, $3A,$04, $3C,$A9, $19,$A9, $B9,$1D, $38,$B3, $38,$86, $B8,$33, $B8,$7E

SND_END  = $80
SND_OFS  = $40
SND_HOLD = $20
SND_JIT  = $80
SND_VIB1 = $10
SND_VIB2 = $20

.macro snd_pat dur, wave, vol, rate, p0, p1
    .assert (p1-p0)*16/(dur) >= -128 && (p1-p0)*16/(dur) < 128, error, "glide"
    .byte dur, wave, vol, rate, p0, <((p1-p0)*16/(dur))
.endmacro

.macro snd_def name
    name = (* - snd_pats) / 6
.endmacro

snd_hw:     .byte 8,16,24

;           shelf kelp wreck caves works glow vents hadal
snd_seav:   .byte 1,1,1,1,1,1,2,1
snd_zev:
    .byte SND_G_WHALE, SND_G_FIZZ, SND_G_DROP, SND_G_LOWCALL
    .byte SND_G_CREAK, SND_G_FIZZ, SND_G_CREAK, SND_G_LOWCALL
    .byte SND_G_CREAK, SND_G_MGROAN, SND_G_KNOCK, SND_G_KNOCK|$80
    .byte SND_G_DROP|$80, SND_G_KNOCK|$80, SND_G_LOWCALL, SND_NONE
    .byte SND_G_MGROAN, SND_G_KNOCK|$80, SND_G_MGROAN, SND_G_FIZZ
    .byte SND_G_GLASS|$80, SND_G_DROP, SND_G_GLASS, SND_G_WHALE
    .byte SND_G_RUMBLE, SND_G_FIZZ, SND_G_RUMBLE, SND_G_MGROAN
    .byte SND_G_LOWCALL, SND_G_WHALE, SND_NONE, SND_G_RUMBLE

snd_fx:
    .byte 0, SND_G_HARP, SND_G_HIT, SND_G_WALL|$80, SND_G_TON, SND_G_TOFF, SND_G_HURT, SND_G_DEATH
    .byte SND_G_BITE, SND_G_STING, SND_G_BOOM, SND_G_SHARK, SND_G_ROAR, SND_G_RELIC, SND_G_BELL|$80, SND_G_SQUID
    .byte SND_G_PING, SND_G_LEVI, SND_NONE, SND_NONE, SND_G_HEARTUP, SND_G_PUFFER
snd_prio:
    .byte 0,50,55,52,12,12,80,127,82,81,90,$90
    .byte 45,65,$A0,30,10,$B0,66,14,67,35

snd_pats:
    snd_def SND_G_INHALE
    snd_pat 36, SND_HISS, 8, 4, 210, 156
    snd_pat 30, SND_HISS|SND_HOLD|SND_END, 0, 4, 156, 190
    snd_def SND_G_EXHALE
    snd_pat 12, SND_HISS, 7, 3, 180, 200
    snd_pat 26, SND_HISS|SND_HOLD|SND_END, 0, 4, 200, 238
    snd_def SND_G_BUBBLE
    snd_pat 5, SND_TRI4|SND_OFS|SND_END, 6, 1, 95, 60
    snd_def SND_G_HEART
    snd_pat 8, SND_TRI16, 9, 2, 150, 205
    snd_pat 6, SND_TRI16|SND_HOLD, 0, 2, 210, 210
    snd_pat 7, SND_TRI16, 7, 2, 165, 215
    snd_pat 9, SND_TRI16|SND_HOLD|SND_END, 0, 2, 215, 215

    snd_def SND_G_WHALE
    snd_pat 50, SND_TRI8|SND_OFS, 12, 4, 125, 80
    snd_pat 40, SND_TRI8|SND_HOLD, 13, 4|SND_VIB1, 80, 74
    snd_pat 90, SND_TRI8|SND_HOLD|SND_END, 0, 5|SND_VIB1, 74, 130
    snd_def SND_G_LOWCALL
    snd_pat 60, SND_TRI16|SND_OFS, 18, 4, 60, 68
    snd_pat 120, SND_TRI16|SND_HOLD|SND_END, 0, 5|SND_VIB1, 68, 120
    snd_def SND_G_DROP
    snd_pat 6, SND_TRI4|SND_OFS, 11, 2, 100, 74
    snd_pat 12, SND_TRI4|SND_HOLD|SND_END, 0, 2, 74, 82
    snd_def SND_G_FIZZ
    snd_pat 5, SND_TRI8|SND_OFS, 10, 2, 72, 54
    snd_pat 9, SND_TRI8|SND_HOLD, 0, 2, 54, 58
    snd_pat 5, SND_TRI8|SND_OFS, 8, 2, 101, 79
    snd_pat 12, SND_TRI8|SND_HOLD|SND_END, 0, 2, 79, 87
    snd_def SND_G_CREAK
    snd_pat 34, SND_WOOD|SND_OFS, 4, 3|SND_JIT, 95, 75
    snd_pat 50, SND_WOOD|SND_HOLD|SND_END, 0, 4|SND_JIT, 75, 130
    snd_def SND_G_MGROAN
    snd_pat 60, SND_METAL|SND_OFS, 4, 4|SND_VIB1, 130, 105
    snd_pat 90, SND_METAL|SND_HOLD|SND_END, 0, 5|SND_VIB1, 105, 160
    snd_def SND_G_KNOCK
    snd_pat 2, SND_METAL|SND_OFS, 7, 1, 60, 62
    snd_pat 18, SND_METAL|SND_HOLD|SND_END, 0, 3, 62, 70
    snd_def SND_G_GLASS
    snd_pat 3, SND_GLASS|SND_OFS, 5, 1, 40, 40
    snd_pat 60, SND_GLASS|SND_HOLD|SND_END, 0, 4, 40, 40
    snd_def SND_G_RUMBLE
    snd_pat 60, SND_NLOW, 6, 4, 16, 34
    snd_pat 90, SND_NLOW|SND_HOLD|SND_END, 0, 5, 34, 90

    snd_def SND_G_HARP
    snd_pat 3, SND_HISS, 12, 1, 120, 140
    snd_pat 4, SND_TRI8, 22, 1, 62, 88
    snd_pat 13, SND_TRI8|SND_HOLD|SND_END, 0, 2, 88, 185
    snd_def SND_G_HIT
    snd_pat 4, SND_TRI8, 26, 1, 85, 115
    snd_pat 12, SND_TRI8|SND_HOLD|SND_END, 0, 2, 115, 205
    snd_def SND_G_WALL
    snd_pat 2, SND_GLASS, 7, 1, 70, 72
    snd_pat 11, SND_GLASS|SND_HOLD|SND_END, 0, 2, 72, 95
    snd_def SND_G_TON
    snd_pat 2, SND_TRI8, 13, 1, 60, 60
    snd_pat 6, SND_TRI8|SND_HOLD|SND_END, 0, 1, 60, 64
    snd_def SND_G_TOFF
    snd_pat 2, SND_TRI8, 14, 1, 85, 85
    snd_pat 6, SND_TRI8|SND_HOLD|SND_END, 0, 1, 85, 92
    snd_def SND_G_HURT
    snd_pat 5, SND_TRI8, 23, 1, 78, 100
    snd_pat 20, SND_TRI8|SND_HOLD|SND_END, 0, 3|SND_JIT, 100, 235
    snd_def SND_G_DEATH
    snd_pat 18, SND_TRI8, 26, 3, 92, 115
    snd_pat 26, SND_TRI8|SND_HOLD, 14, 4, 115, 165
    snd_pat 76, SND_TRI8|SND_HOLD|SND_END, 0, 4, 165, 235
    snd_def SND_G_BITE
    snd_pat 4, SND_NLOW, 9, 1, 8, 16
    snd_pat 3, SND_NLOW|SND_HOLD, 0, 1, 16, 20
    snd_pat 4, SND_TRI8, 24, 1, 100, 128
    snd_pat 11, SND_TRI8|SND_HOLD|SND_END, 0, 2, 128, 210
    snd_def SND_G_STING
    snd_pat 6, SND_TRI8, 17, 2|SND_VIB2, 70, 78
    snd_pat 24, SND_TRI8|SND_HOLD|SND_END, 0, 3|SND_VIB2, 78, 135
    snd_def SND_G_BOOM
    snd_pat 6, SND_TRI16, 44, 1, 60, 105
    snd_pat 12, SND_NLOW, 13, 2, 9, 18
    snd_pat 130, SND_NLOW|SND_HOLD|SND_END, 0, 5, 18, 140
    snd_def SND_G_SHARK
    snd_pat 45, SND_TRI16, 18, 4, 100, 118
    snd_pat 70, SND_TRI16|SND_HOLD|SND_END, 0, 4, 118, 150
    snd_def SND_G_ROAR
    snd_pat 26, SND_GROWL, 5, 3|SND_JIT, 80, 52
    snd_pat 40, SND_GROWL|SND_HOLD|SND_END, 0, 4|SND_JIT, 52, 110
    snd_def SND_G_RELIC
    snd_pat 16, SND_TRI4, 13, 1, 141, 141
    snd_pat 16, SND_TRI4, 13, 1, 94, 94
    snd_pat 14, SND_TRI4, 13, 1, 88, 88
    snd_pat 6, SND_TRI4, 13, 1, 94, 94
    snd_pat 70, SND_TRI4|SND_HOLD|SND_END, 0, 4, 94, 94
    snd_def SND_G_BELL
    snd_pat 3, SND_TRI8, 26, 1, 141, 141
    snd_pat 120, SND_TRI8|SND_HOLD|SND_END, 0, 5, 141, 141
    snd_def SND_G_SQUID
    snd_pat 10, SND_NLOW, 5, 3, 44, 24
    snd_pat 17, SND_NLOW|SND_HOLD, 0, 3, 24, 61
    snd_pat 5, SND_HISS, 8, 2, 180, 205
    snd_pat 14, SND_HISS|SND_HOLD|SND_END, 0, 3, 205, 240
    snd_def SND_G_PING
    snd_pat 3, SND_TRI8, 11, 1, 62, 62
    snd_pat 20, SND_TRI8|SND_HOLD|SND_END, 0, 3, 62, 64
    snd_def SND_G_LEVI
    snd_pat 70, SND_VOWEL, 11, 5, 200, 120
    snd_pat 50, SND_VOWEL|SND_HOLD, 11, 4|SND_VIB1, 120, 112
    snd_pat 100, SND_VOWEL|SND_HOLD|SND_END, 0, 5|SND_VIB2, 112, 230
    snd_def SND_G_HEARTUP
    snd_pat 9, SND_TRI4, 13, 1, 118, 118
    snd_pat 5, SND_TRI4, 13, 1, 79, 79
    snd_pat 36, SND_TRI4|SND_HOLD|SND_END, 0, 3, 79, 79
    snd_def SND_G_PUFFER
    snd_pat 14, SND_HISS, 10, 2, 230, 130
    snd_pat 5, SND_TRI8, 17, 1, 160, 130
    snd_pat 12, SND_TRI8|SND_HOLD|SND_END, 0, 2, 130, 95
snd_segend:
