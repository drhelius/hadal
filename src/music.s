.setcpu "65SC02"
.include "lynx.inc"
.include "music_data.inc"

VOICES = 4
FADE   = 40
HOLD   = $80
LOOP   = $40
ATTENA = $FD40
MPANR  = $FD44

.segment "ZEROPAGE"
mptr:   .res 2
mt:     .res 2
mk:     .res 1
mclk:   .res 1
mwait:  .res 1

.segment "HEAD"
    jmp mus_init
    jmp mus_irq
    jmp mus_vbl
    jmp mus_stop

.segment "CODE"

mus_irq:
    pha
    lda #$08
    sta INTRST
    pla
    rti

mus_init:
    php
    sei
    jsr quiet
    ldx #varend-vars-1
@c:
    stz vars,x
    dex
    bpl @c
    stz mclk
    lda #<song
    sta mptr
    lda #>song
    sta mptr+1
    lda song
    sta mwait
    lda #$FF
    sta ATTENA
    sta ATTENA+3
    lda #$9F
    sta ATTENA+1
    lda #$F9
    sta ATTENA+2
    lda #$66
    sta MPANR
    inc playing
    plp
    rts

quiet:
    ldx #31
@l:
    stz AUDIO0,x
    dex
    bpl @l
    stz MPANR
    stz MSTEREO
    rts

mus_stop:
    php
    sei
    lda fading
    bne @on
    lda #FADE
    sta fading
    ldx #VOICES-1
@l:
    lda #I_MUTE
    sta ins,x
    lda #255
    sta age,x
    dex
    bpl @l
@on:
    lda playing
    bne @no
    plp
    sec
    rts
@no:
    plp
    clc
    rts

mus_vbl:
    lda playing
    bne @go
    rts
@go:
    inc mclk
    lda fading
    beq @seq
    dec fading
    bne @voices
    stz playing
    inc fading
    jmp quiet
@seq:
    lda mwait
    bne @wait
    jsr event
    bra @seq
@wait:
    dec mwait
@voices:
    ldx #VOICES-1
@l:
    jsr voice
    dex
    bpl @l
    rts

event:
    ldy #1
    lda (mptr),y
    cmp #$FF
    beq @skip
    cmp #LOOP
    bne @note
    lda #<(song+SONGLOOP)
    sta mptr
    lda #>(song+SONGLOOP)
    sta mptr+1
    bra @go
@skip:
    jmp @next
@go:
    jmp @time
@note:
    sta mk
    iny
    lda (mptr),y
    sta mt
    and #3
    tax
    ldy #5
    lda (mptr),y
    sta vol,x
    lsr
    sta half,x
    lda mk
    and #$3F
    sta ins,x
    stz age,x
    cmp #I_REST
    beq @skip
    dey
    lda (mptr),y
    sta perto,x
    lda mk
    bmi @skip
    dey
    lda (mptr),y
    sta perh,x
    lda #$80
    sta perl,x
    stz envl,x
    stz envh,x
    ldy hw,x
    lda #0
    sta AUDIO0,y
    sta AUDIO0+5,y
    inc
    sta AUDIO0+6,y
    lda perh,x
    sta AUDIO0+4,y
    lda ins,x
    phx
    tax
    lda ifeed,x
    sta AUDIO0+1,y
    lda iseedl,x
    sta AUDIO0+3,y
    lda iseedh,x
    sta AUDIO0+7,y
    lda mt
    lsr
    lsr
    lsr
    lsr
    ora ictl,x
    sta AUDIO0+5,y
    plx
@next:
    clc
    lda mptr
    adc #6
    sta mptr
    bcc @time
    inc mptr+1
@time:
    lda (mptr)
    sta mwait
    rts

voice:
    ldy ins,x
    lda age,x
    cmp #255
    beq @old
    inc age,x
@old:
    cmp itime,y
    bcs @decay
    sec
    lda #0
    sbc envl,x
    sta mt
    lda vol,x
    sbc envh,x
    sta mt+1
    lda iatt,y
    jsr shift
    clc
    lda envl,x
    adc mt
    sta envl,x
    lda envh,x
    adc mt+1
    sta envh,x
    bra @out
@decay:
    lda envl,x
    ora envh,x
    bne @some
    jmp @leak
@some:
    lda envl,x
    sta mt
    lda envh,x
    sta mt+1
    cmp half,x
    lda idec1,y
    bcs @first
    lda idec2,y
@first:
    jsr shift
    clc
    lda envl,x
    sbc mt
    sta envl,x
    lda envh,x
    sbc mt+1
    bcs @pos
    lda #0
    sta envl,x
@pos:
    sta envh,x
@out:
    ldy hw,x
    lda envh,x
    sta AUDIO0,y
    lda perto,x
    cmp perh,x
    beq @same
    sec
    lda #$80
    sbc perl,x
    sta mt
    lda perto,x
    sbc perh,x
    ror
    eor #$80
    sta mt+1
    ror mt
    ldy ins,x
    lda iglide,y
    and #$0F
    dec
    beq @g
    jsr shift
@g:
    clc
    lda perl,x
    adc mt
    sta perl,x
    lda perh,x
    adc mt+1
    sta perh,x
@same:
    ldy ins,x
    lda iglide,y
    bpl @flat
    lda age,x
    cmp #32
    bcc @flat
    lda mclk
    lsr
    lsr
    and #7
    tay
    lda sine,y
    bra @add
@flat:
    lda #0
@add:
    ldy hw,x
    clc
    adc perh,x
    sta AUDIO0+4,y
@leak:
    ldy hw,x
    lda AUDIO0+2,y
    beq @z
    sta mt
    ldy ins,x
    lda iglide,y
    ldy hw,x
    and #$40
    bne @noise
    lda mt
    bmi @n
    dec
    bra @w
@noise:
    lda mt
    cmp #$80
    ror
    bra @w
@n:
    inc
@w:
    sta AUDIO0+2,y
@z:
    rts

shift:
    phy
    tay
    beq @x
    lda mt+1
@l:
    cmp #$80
    ror
    ror mt
    dey
    bne @l
    sta mt+1
@x:
    ply
    rts

hw:     .byte 0,8,16,24
sine:   .byte 0,1,1,1,0,<-1,<-1,<-1
    MUSIC_INSTR
song:
    MUSIC_SONG

.segment "BSS"
vars:
ins:    .res VOICES
age:    .res VOICES
vol:    .res VOICES
half:   .res VOICES
envl:   .res VOICES
envh:   .res VOICES
perl:   .res VOICES
perh:   .res VOICES
perto:  .res VOICES
playing: .res 1
fading: .res 1
varend:
