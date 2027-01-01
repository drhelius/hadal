.include "hadal.inc"
.include "pages.inc"
.segment "RODATA"
.include "places.inc"
.include "frames.inc"

GREEN0   = $FDA0
BLUERED0 = $FDB0
GREEN8   = $FDA8
BLUERED8 = $FDB8

.include "vars.inc"

.segment "STARTUP"
    jmp init
pix_code:
pix_solid0: .byte 2,$00,0
pix_code2:  .byte 2,$20,0
pix_code4:  .byte 2,$40,0
pix_code8:  .byte 2,$80,0
pix_stripl: .byte 3,0,0,0
pix_stripr: .byte 3,0,0,0
pix_beam:   .byte 2,$64,0
pix_pattern:.byte 2
            .res 40,$AA
patend:     .byte 40

.segment "RODATA"
.include "tables.inc"

.include "irq.s"
.include "cart.s"
.include "stream.s"
.include "view.s"
.include "light.s"
.include "lights2.s"
.include "shadow.s"
.include "frames.s"
.include "spr.s"
.include "player.s"
.include "actors.s"
.include "fx.s"
.include "wild.s"
.include "pal.s"
.include "motes.s"
.include "hud.s"
.include "sound.s"
.include "suzy.s"

.segment "CODE"

main:
    jsr actors_reset
    jsr view_reset
loop:
    lda flipreq
    beq @start
    lda vbls
    beq loop
    lda TIM2CNT
    cmp #34
    bcs loop
@start:
    inc framecnt
    jsr player_input
    jsr player_update
    jsr cam_update
    jsr zone_update
    lda camx
    and #15
    sta scb_clear+7
    lda camy
    and #15
    sta scb_clear+9
    jsr view_update
    jsr grid_fill
    jsr grid_wave
    jsr ridge_update
    jsr area_update
    jsr hud_update
    jsr shock_step
    jsr fade_step
    jsr emit_all
    jsr sound_state
    jsr light_run
@flip:
    lda flipreq
    bne @flip
    jsr scene_run
    jsr motes
    lda vbls
    sta perf
    lda TIM2CNT
    sta perf+1
    lda backbuf
    sta flipadr
    lda backbuf+1
    sta flipadr+1
    lda #1
    sta flipreq
    lda backbuf+1
    cmp #>FB0
    beq @b1
    ldw backbuf, FB0
    bra @b2
@b1:
    ldw backbuf, FB1
@b2:
    jsr stream_slack
    inc frames16
    bne @nh
    inc frames16+1
@nh:
    jmp loop

sound_state:
    lda dangert
    sta snd_danger
    lda phealth
    sta snd_breath
    lda snd_exhale
    beq @puff
    stz snd_exhale
    lda #4
    sta puffs
@puff:
    lda puffs
    beq @no
    lda framecnt
    and #3
    bne @no
    dec puffs
    lda pstate
    bne @no
    copy4 spx, px
    sec
    lda spy
    sbc #8
    sta spy
    bcs @nb
    dec spy+1
@nb:
    lda #FX_BUBBLE
    jmp fx_add
@no:
    rts

emit_all:
    ldx #1
    lda perf
    cmp #2
    bcs @busy
    lda perf+1
    cmp #16
    bcs @calm
@busy:
    ldx #7
@calm:
    stx rcload
    jsr light_begin
    jsr light2_begin
    stz lson
    stz occn
    stz dangert
    jsr spr_begin
    jsr spawn_chunk
    jsr actors_update
    jsr harpoon_update
    jsr fx_update
    jsr player_draw
    jsr sun_rays
    jsr search_cone
    jsr torch_origin
    lda rcload
    sta rcmask
    jsr light_torch
    jsr light2_end
    jmp spr_end

search_cone:
    lda lson
    bne @go
    rts
@go:
    lda tang
    pha
    lda lsang
    sta tang
    copy4 lwx, lsx
    lda #64
    sta rcbase
    lda #7
    sta rcmask
    lda #4
    sta conehalf
    jsr light_origin
    jsr cone_cast
    stz rcbase
    lda #CONEHALF
    sta conehalf
    jsr poly_bounds
    jsr poly_box
    lda #<pix_code8
    sta pcode
    jsr poly_fill
    pla
    sta tang
    rts

; rings of brighter water leave the band shockc, the palette fade pulls them back
shock_step:
    lda shake
    beq @ret
    ldx pstate
    bne @end
    inc shake
    lsr
    cmp #20
    bcs @end
    sta ctmp
    clc
    adc shockc
    jsr @band
    sec
    lda shockc
    sbc ctmp
@band:
    cmp #NBANDS
    bcs @ret
    pha
    jsr @pens
    pla
    clc
    adc #NBANDS*2
@pens:
    tax
    clc
    lda ptarget+32,x
    adc #3
    cmp #16
    bcc @g
    lda #15
@g:
    sta palette+32,x
    clc
    lda ptarget+32+NBANDS,x
    adc #$30
    bcc @b
    ora #$F0
@b:
    sta palette+32+NBANDS,x
    lda #1
    sta palfade
    sta palchg
    rts
@end:
    stz shake
@ret:
    rts

fade_step:
    lda fadedir
    beq @ret
    stz fadedir
    bmi @in
    jmp pal_black
@in:
    lda #1
    sta palreq
    lda #68
    sta palspeed
@ret:
    jmp pal_fade

scene_run:
    lda backbuf
    sta VIDBASL
    lda backbuf+1
    sta VIDBASH
    lda camx
    and #15
    sta HOFFL
    clc
    adc box_l
    sta scb_mask+7
    lda camy
    and #15
    sta VOFFL
    clc
    adc box_t
    sta scb_mask+9
    lda #<scb_clear
    ldx #>scb_clear
    jmp suzy_run

.segment "RODATA"
skiptab: .byte 1,2,4,8,11


.segment "DATA"

scb_clear:
    .byte BPP_4|TYPE_BACKNONCOLL, LITERAL|REHV, $20
    .word scb_clear2, pix_solid0, 0, 0, $A000, $6600
    .byte $01,$23,$45,$67,$89,$AB,$CD,$EF
scb_clear2:
    .byte BPP_4|TYPE_BACKNONCOLL, SKIP, $20
    .word scb_ridge, pix_code2, 0, 0, $A000, $6600
scb_reset = gridscb
scb_ridge:
    .byte BPP_1|TYPE_BACKNONCOLL, SKIP, $20
    .word scb_reset, pix_ridge, 0, 0, $0205, $0200, 0, 0
    .byte $02
scb_mask:
    .byte BPP_4|TYPE_XOR, LITERAL|REHV, $20
    .word scb_shade, LIGHT, 0, 0, $0100, $0080
    .byte $00,$88,$08,$88,$08,$88,$08,$88
scb_shade:
    .byte BPP_1|TYPE_NONCOLL, SKIP, $20
    .word scb_text, textpix, 0, 0, $0100, $0100
    .byte $01
scb_text:
    .byte BPP_1|TYPE_NONCOLL, SKIP, $20
    .word scb_pips, textpix, 0, 0, $0100, $0100
    .byte $07
scb_pips:
    .byte BPP_3|TYPE_NONCOLL, LITERAL|REHV, $20
    .word scb_under, pix_pips, 0, 0, $0100, $0100
    .byte $0D,$DD,$DD,$D0
scb_under:
    .byte BPP_1|TYPE_NONCOLL, LITERAL|REHV, $20
    .word scb_depth, depthpix, 0, 0, $0100, $0100
    .byte $01
scb_depth:
    .byte BPP_1|TYPE_NONCOLL, LITERAL|REHV, $20
    .word 0, depthpix, 0, 0, $0100, $0100
    .byte $07
scb_lclear:
    .byte BPP_1|TYPE_BACKNONCOLL, LITERAL|REHVST, $20
    .word polyscb, pix_pattern, 0, 0, $0100, $6600, 0, $0100
    .byte $01,$23,$45,$67,$89,$AB,$CD,$EF
scb_strl:
    .byte BPP_4|TYPE_BACKNONCOLL, PACKED|REHV, $20
    .word scb_strr, pix_stripl, 0, 0, $0100, $6600
    .byte $01,$23,$45,$67,$89,$AB,$CD,$EF
scb_strr:
    .byte BPP_4|TYPE_BACKNONCOLL, PACKED|REHV|REUSEPAL, $20
    .word scb_term, pix_stripr, 0, 0, $0100, $6600
scb_term:
    .byte BPP_4|TYPE_BACKNONCOLL, LITERAL|REHV|REUSEPAL, $20
    .word 0, pix_solid0, 0, 0, $0200, $0100
scb_lnull:
    .byte BPP_4|TYPE_BACKNONCOLL, SKIP, $20
    .word scb_strl

.include "init.s"
.include "lev.s"
