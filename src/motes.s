MOTES = 24
MDIM  = $04
MLIT  = $0E

.segment "RODATA"
motex: .byte 184,221,126,5,83,201,20,35,38,141,8,186,68,249,234,129,159,216,23,189,171,65,95,101
motey: .byte 152,131,119,238,133,96,14,85,45,241,55,249,201,164,18,43,18,109,218,23,104,175,57,181

.segment "CODE"

; single pixels drifting in two layers, plotted only over open water and hills
motes:
    sec
    lda px
    sbc camx
    sta afx+1
    sec
    lda py
    sbc camy
    sta afy+1
    ldx #pvx
    jsr @speed
    sta spy
    ldx #pvy
    jsr @speed
    clc
    adc spy
    sta spy
    lda frames16+1
    sta ctmp
    lda frames16
    lsr ctmp
    ror
    lsr ctmp
    ror
    sta ctmp2
    sec
    sbc camx
    sta afx
    sec
    lda ctmp2
    sbc camy
    sta afy
    jsr @layer
    lsr spy
    lda camx+1
    lsr
    lda camx
    ror
    clc
    adc ctmp2
    eor #$FF
    sta afx
    lda camy+1
    lsr
    lda camy
    ror
    eor #$FF
    clc
    adc ctmp2
    sta afy
@layer:
    ldx #MOTES
@loop:
    clc
    lda motey-1,x
    adc afy
    cmp #102
    bcs @next
    sta spy+1
    clc
    lda motex-1,x
    adc afx
    cmp #160
    bcs @next
    sta spx+1
    ldy spy
    beq @flat
    sec
    sbc afx+1
    bcs @side
    eor #$FF
    inc
@side:
    lsr
    cmp spy
    bcs @flat
    sta spx
    sec
    lda spy+1
    sbc afy+1
    bcs @below
    eor #$FF
    adc #1
    adc spx
    cmp spy
    bcs @flat
    sbc spy
    sec
    ror
    inc
    bra @push
@next:
    dex
    bne @loop
    rts
@below:
    clc
    adc spx
    cmp spy
    bcs @flat
    eor #$FF
    sec
    adc spy
    lsr
@push:
    clc
    adc spy+1
    cmp #102
    bcs @next
    sta spy+1
@flat:
    lda spy+1
    sta MATHD
    lda #80
    sta MATHB
    stz MATHA
    lda spx+1
    lsr
    tay
    lda #0
    ror
    sta spx+1
    clc
    lda MATHH
    adc backbuf
    sta gptr
    lda MATHG
    adc backbuf+1
    sta gptr+1
    lda (gptr),y
    bit spx+1
    bmi @right
    bit #$50
    bne @next
    cmp #$80
    and #$0F
    ora #MDIM<<4
    bcc @put
    ora #MLIT<<4
    bra @put
@right:
    bit #$05
    bne @next
    bit #$08
    beq @dim
    and #$F0
    ora #MLIT
    bra @put
@dim:
    and #$F0
    ora #MDIM
@put:
    sta (gptr),y
    bra @next
; pixels per frame of the word at X in eighths
@speed:
    lda 0,x
    sta ctmp
    lda 1,x
    ldy #3
@bits:
    asl ctmp
    rol
    dey
    bne @bits
    tay
    bpl @pos
    eor #$FF
@pos:
    rts
