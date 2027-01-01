.segment "INIT"
.import __INIT_RUN__, __INIT_SIZE__, __GAP_SIZE__
.assert __GAP_SIZE__ >= __INIT_SIZE__, lderror, "init overlaps live data"

init:
    sei
    cld
    ldx #$FF
    txs
    lda #$08
    sta MAPCTL
    stz INTRST
    lda #$FF
    sta INTRST
    lda #$1A
    sta IODIR
    lda #IODAT_BASE
    sta IODAT
    lda #$02
    sta SYSCTL1
    ldx #0
@zp:
    stz $02,x
    inx
    cpx #$FE
    bne @zp
    ldx #$BF
@low:
    stz $0100,x
    dex
    cpx #$FF
    bne @low
    ldw gptr, __INIT_RUN__+__INIT_SIZE__
    ldx #>(FB0-__INIT_RUN__-__INIT_SIZE__)+1
    ldy #0
    tya
@bss:
    sta (gptr),y
    iny
    bne @bss
    inc gptr+1
    dex
    bne @bss
    lda #$F3
    sta SPRINIT
    lda #$7F
    sta HSIZOFFL
    inc
    sta VSIZOFFL
    lda #$20
    sta SPRSYS
    lda #1
    sta SUZYBUSEN
    stz HOFFL
    stz VOFFL
    lda #158
    sta HTIMBKUP
    lda #$18
    sta HTIMCTLA
    lda #104
    sta VTIMBKUP
    lda #$9F
    sta VTIMCTLA
    lda #158
    sta TIM1BKUP
    stz TIM1CTLA
    lda #41
    sta PBKUP
    lda #$0D
    sta DISPCTL
    lda #0
    sta LIGHTEND
    lda #<irq
    sta $FFFE
    lda #>irq
    sta $FFFF
    ldw backbuf, FB1
    lda #<FB0
    sta DISPADRL
    lda #>FB0
    sta DISPADRH

    ldx #0
@tab:
    txa
    lsr
    lsr
    lsr
    sta xcol,x
    txa
    rol
    rol
    rol
    and #3
    clc
    adc #>mhi
    sta yhi,x
    inx
    bne @tab

    ldw gptr, gridscb
    lda #GROWS
    sta trow
    stz ctmp
@gr:
    lda #GCOLS
    sta tcol
    stz ctmp2
@gc:
    ldy #0
    lda #BPP_2|TYPE_NONCOLL
    sta (gptr),y
    iny
    lda #SKIP
    sta (gptr),y
    iny
    lda #$20
    sta (gptr),y
    iny
    clc
    lda gptr
    adc #GSTRIDE
    sta (gptr),y
    iny
    lda gptr+1
    adc #0
    sta (gptr),y
    ldy #7
    lda ctmp2
    sta (gptr),y
    iny
    lda #0
    sta (gptr),y
    iny
    lda ctmp
    sta (gptr),y
    iny
    lda #0
    sta (gptr),y
    iny
    ldx #1
@sz:
    lda #0
    sta (gptr),y
    iny
    lda #1
    sta (gptr),y
    iny
    dex
    bpl @sz
    ldx #3
    lda #0
@st:
    sta (gptr),y
    iny
    dex
    bpl @st
    lda ctmp2
    clc
    adc #16
    sta ctmp2
    add16i gptr, GSTRIDE
    dec tcol
    bne @gc
    lda ctmp
    clc
    adc #16
    sta ctmp
    dec trow
    bne @gr
    lda #<scb_mask
    sta gridscb+(GROWS*GCOLS-1)*GSTRIDE+3
    lda #>scb_mask
    sta gridscb+(GROWS*GCOLS-1)*GSTRIDE+4

    ldw gptr, tiles-TILESIZE
    ldx #0
@ts:
    lda gptr
    sta tsllo,x
    lda gptr+1
    sta tslhi,x
    ldy #0
    lda #16
    sta ctmp
@tr:
    lda #5
    sta (gptr),y
    tya
    clc
    adc #5
    tay
    dec ctmp
    bne @tr
    lda #0
    sta (gptr),y
    add16i gptr, TILESIZE
    inx
    cpx #NTILES
    bne @ts

    ldw gptr, polyscb
    ldx #MAXPOLY
@ps:
    ldy #PSTRIDE-1
@pc:
    lda polyproto,y
    sta (gptr),y
    dey
    bpl @pc
    ldy #3
    clc
    lda gptr
    adc #PSTRIDE
    sta (gptr),y
    iny
    lda gptr+1
    adc #0
    sta (gptr),y
    add16i gptr, PSTRIDE
    dex
    bne @ps

    ldx #29
    stz ctmp
    stz ctmp2
    ldy #0
@to:
    lda ctmp
    sta tofflo,y
    lda ctmp2
    sta toffhi,y
    lda ctmp
    clc
    adc #67
    sta ctmp
    bcc @tn
    inc ctmp2
@tn:
    iny
    dex
    bpl @to

    ldw gptr, raytab
    ldx #0
@rt:
    lda gptr
    sta rowlo,x
    lda gptr+1
    sta rowhi,x
    add16i gptr, 128
    inx
    cpx #14
    bne @rt
    ldw gptr, sprscb
    lda #SSTRIDE
    ldx #MAXSPR
    stx ctmp2
    jsr prelink
    ldw gptr, l2scb
    lda #LSTRIDE
    ldx #MAXL2
    stx ctmp2
    jsr prelink

    ldw gptr, frames
    ldx #0
@fr:
    lda gptr
    sta fadlo,x
    lda gptr+1
    sta fadhi,x
    cpx #NSMALL
    bcs @fl
    add16i gptr, SLOT_S
    bra @fn
@fl:
    cpx #NSMALL+NLARGE
    bcs @fd
    add16i gptr, SLOT_L
    bra @fn
@fd:
    add16i gptr, SLOT_D
@fn:
    inx
    cpx #NFRAMES
    bne @fr
    ldx #NFRAMES-1
@fz:
    stz fstate,x
    dex
    bpl @fz
    lda #160
    sta prv_r
    lda #102
    sta prv_b
    inc paldirty
    cli
    jsr snd_init
    ldw px, START_X
    ldw py, START_Y
    copy4 ckx, px
    lda #MAXHP
    sta phealth
    lda #255
    sta zone
    sta placeid
    sta arean
    sta fadedir
    sta wtmr
    lda #256-14
    sta sunlev
    lda #17
    sta palspeed
    ldw seed, $4A7D
    lda #1
    sta rcmask
    lda #CONEHALF
    sta conehalf
    stz texttmr
    lda JOYSTICK
    sta joyold
    jsr cam_snap
    jmp main

prelink:
    sta ctmp
@ss:
    ldy #19
@sc:
    lda sprproto,y
    sta (gptr),y
    dey
    bpl @sc
    ldy #3
    clc
    lda gptr
    adc ctmp
    sta (gptr),y
    iny
    tax
    lda gptr+1
    adc #0
    sta (gptr),y
    sta gptr+1
    stx gptr
    dec ctmp2
    bne @ss
    rts

polyproto:
    .byte BPP_4|TYPE_XOR, LITERAL|REHVST|REUSEPAL, $20
    .word 0, pix_code2, 0, 0, 0, 0, 0, 0
sprproto:
    .byte 0, SKIP, $20
    .word 0, 0, 0, 0, $0100, $0100, 0, 0
    .byte $08
