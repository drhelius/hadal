.segment "RODATA"
fpstart:  .byte 0, NSMALL, NSMALL+NLARGE
fpend:    .byte NSMALL, NSMALL+NLARGE, NFRAMES
fpage:    .byte PAGE_SPRS, PAGE_SPRL, PAGE_SPRD
fmask:    .byte 15, 3, 15

.segment "CODE"

; X = pool, A = frame id. Returns C = 1 and fptr when the frame is in RAM
fr_get:
    sta fid
    ldy fpstart,x
@find:
    lda ftag,y
    cmp fid
    bne @next
    lda fstate,y
    beq @next
    lsr
    bcc @pending
    lda framecnt
    sta flru,y
    lda fadlo,y
    sta fptr
    lda fadhi,y
    sta fptr+1
    rts
@pending:
    clc
    rts
@next:
    iny
    tya
    cmp fpend,x
    bne @find
    ldy fpstart,x
    lda #1
    sta fbest
    lda #$FF
    sta fvict
@victim:
    lda fstate,y
    cmp #2
    beq @skip
    cmp #0
    bne @age
    sty fvict
    bra @take
@age:
    sec
    lda framecnt
    sbc flru,y
    cmp fbest
    bcc @skip
    beq @skip
    sta fbest
    sty fvict
@skip:
    iny
    tya
    cmp fpend,x
    bne @victim
    ldy fvict
    bmi @pending
@take:
    lda fid
    sta ftag,y
    lda #2
    sta fstate,y
    sta fpending
    clc
    rts

fr_load_one:
    lda fpending
    bne @go
    clc
    rts
@go:
    ldy #NFRAMES-1
@find:
    lda fstate,y
    cmp #2
    beq @load
    dey
    bpl @find
    stz fpending
    clc
    rts
@load:
    sty lslot
    ldx #0
    cpy #NSMALL
    bcc @pool
    inx
    cpy #NSMALL+NLARGE
    bcc @pool
    inx
@pool:
    lda ftag,y
    and fmask,x
    sta cskip+1
    stz cskip
    cpx #1
    beq @offl
    lsr cskip+1
    ror cskip
    bra @offd
@offl:
    asl cskip+1
@offd:
    lda ftag,y
    lsr
    lsr
    cpx #1
    beq @page
    lsr
    lsr
@page:
    clc
    adc fpage,x
    jsr cart_seek
    ldy lslot
    lda fadlo,y
    sta cdst
    lda fadhi,y
    sta cdst+1
    ldx RCART0
    dex
    lda RCART0
    sta (cdst)
    inc cdst
    bne @np
    inc cdst+1
@np:
    ldy #0
@copy:
    lda RCART0
    sta (cdst),y
    iny
    lda RCART0
    sta (cdst),y
    iny
    bne @nc
    inc cdst+1
@nc:
    dex
    bne @copy
    ldy lslot
    lda #1
    sta fstate,y
    lda framecnt
    sta flru,y
    sec
    rts
