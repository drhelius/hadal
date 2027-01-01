.segment "RODATA"
SHAFTANG  = 35
SHAFTTILT = 38
NSUN      = 5

sunx:     .byte 0,55,100,158,205
sunp:     .byte 0,50,95,20,72

.segment "CODE"

light2_begin:
    lda l2last+1
    beq @first
    sta gptr+1
    lda l2last
    sta gptr
    ldy #3
    clc
    adc #LSTRIDE
    sta (gptr),y
    iny
    lda l2last+1
    adc #0
    sta (gptr),y
@first:
    ldw lptr, l2scb
    stz lcount
    lda lson
    asl
    sta halon
    rts

light2_end:
    lda lcount
    bne @some
    stz l2last+1
    ldw link1, scb_strl
    rts
@some:
    ldw link1, l2scb
    sec
    lda lptr
    sbc #LSTRIDE
    sta l2last
    sta gptr
    lda lptr+1
    sbc #0
    sta l2last+1
    sta gptr+1
    ldy #3
    lda #<scb_strl
    sta (gptr),y
    iny
    lda #>scb_strl
    sta (gptr),y
    rts

halo_near:
    bpl @p
    eor #$FF
    inc
@p:
    lsr
    cmp ctmp
    rts

; a soft pool of light at spx/spy: a dithered halo unless it meets another one, then the bright core
glow_add:
    sta grad
    lsr
    clc
    adc grad
    sta drad
    lsr
    sta grad
    ldx halon
    cpx #MAXHALO
    bcs @core
    lda spx
    sta hlx,x
    lda spy
    sta hly,x
    lda drad
    sta hlr,x
    dex
    bmi @halo
@test:
    lda drad
    clc
    adc hlr,x
    lsr
    sta ctmp
    sec
    lda spx
    sbc hlx,x
    jsr halo_near
    bcs @next
    sec
    lda spy
    sbc hly,x
    jsr halo_near
    bcc @core
@next:
    dex
    bpl @test
@halo:
    inc halon
    lda #$08
    ldy #BPP_1|TYPE_XOR
    jsr disc_put
@core:
    lda grad
; spx/spy = world center, A = radius
    sta drad
    lda #$02
    ldy #BPP_1|TYPE_NONCOLL
disc_put:
    sta dpen
    sty dtype
    lda lcount
    cmp #MAXL2-1
    bcc @room
@no:
    rts
@room:
    sec
    lda spx
    sbc camx
    sta shp
    lda spx+1
    sbc camx+1
    sta shp+1
    sec
    lda spy
    sbc camy
    sta svp
    lda spy+1
    sbc camy+1
    sta svp+1
    sec
    lda shp
    sbc drad
    sta bxl
    lda shp+1
    sbc #0
    sta bxl+1
    clc
    lda shp
    adc drad
    sta bxr
    lda shp+1
    adc #0
    sta bxr+1
    sec
    lda svp
    sbc drad
    sta byt
    lda svp+1
    sbc #0
    sta byt+1
    clc
    lda svp
    adc drad
    sta byb
    lda svp+1
    adc #0
    sta byb+1
    jsr box_test
    bcc @no
    jsr box_add
    lda drad
    stz dsize+1
    .repeat 4
    asl
    rol dsize+1
    .endrepeat
    sta dsize
    lda #LITERAL|REHV
    jsr @half
    lda svp
    bne @d
    dec svp+1
@d:
    dec svp
    lda #LITERAL|REHV|DRAWUP
@half:
    ldy #1
    sta (lptr),y
    lda dtype
    sta (lptr)
    ldy #5
    lda #<pix_disc
    sta (lptr),y
    iny
    lda #>pix_disc
    sta (lptr),y
    iny
    lda bxl
    sta (lptr),y
    iny
    lda bxl+1
    sta (lptr),y
    iny
    lda svp
    sta (lptr),y
    iny
    lda svp+1
    sta (lptr),y
    iny
    ldx #1
@size:
    lda dsize
    sta (lptr),y
    iny
    lda dsize+1
    sta (lptr),y
    iny
    dex
    bpl @size
    lda dpen
    sta (lptr),y
light2_next:
    inc lcount
    clc
    lda lptr
    adc #LSTRIDE
    sta lptr
    bcc @nc
    inc lptr+1
@nc:
    rts

; C = 1 when bxl..byb touches the screen
box_test:
    lda bxr+1
    bmi @out
    lda byb+1
    bmi @out
    lda bxl+1
    bmi @y
    bne @out
    lda bxl
    cmp #156
    bcs @out
@y:
    lda byt+1
    bmi @in
    bne @out
    lda byt
    cmp #102
    bcs @out
@in:
    sec
    rts
@out:
    clc
    rts

; daylight from the surface: slow drift, quick shimmer, spreading from a point above the screen
sun_rays:
    lda framecnt
    and #3
    bne @lev
    lda #256-14
    ldy sky
    beq @want
    lda py+1
    lsr
    eor #$FF
    clc
    adc #6
@want:
    cmp sunlev
    beq @lev
    sec
    sbc sunlev
    bmi @dn
    inc sunlev
    bra @lev
@dn:
    dec sunlev
@lev:
    lda sunlev
    cmp #256-13
    bcs @go
    cmp #128
    jcs @ret
@go:
    lda camx+1
    lsr
    lda camx
    ror
    sta sunc
    ldx #NSUN-1
@ray:
    stx acur
    lda framecnt
    lsr
    adc sunp,x
    and #127
    tay
    lda raytab+2*128,y
    clc
    adc sunx,x
    sec
    sbc sunc
    cmp #216
    jcs @next
    sta sunsx
    eor #$80
    cmp #$80
    ror
    sta btilt
    cmp #$80
    ror
    clc
    adc btilt
    sec
    sbc #8
    sta btilt
    lda sunsx
    lsr
    lsr
    lsr
    lsr
    eor #$FF
    clc
    adc #42
    sta bang
    lda framecnt
    asl
    adc sunx,x
    and #127
    tay
    lda framecnt
    asl
    adc framecnt
    adc sunp,x
    and #127
    tax
    lda raytab+2*128,y
    clc
    adc raytab+128,x
    clc
    adc sunlev
    clc
    adc #7
    cmp #4
    bmi @next
    pha
    clc
    lda camx
    adc sunsx
    sta lwx
    lda camx+1
    adc #0
    sta lwx+1
    sec
    lda lwx
    sbc #48
    sta lwx
    bcs @nb
    dec lwx+1
@nb:
    mov16 lwy, camy
    ldy acur
    lda framecnt
    eor acur
    lsr
    bcc @old
    lda #0
    bra @len
@old:
    lda sunk,y
@len:
    tax
    pla
    jsr beam
    ldy acur
    txa
    sta sunk,y
@next:
    ldx acur
    dex
    jpl @ray
@ret:
    rts

; a ray of light from world lwx/lwy to the terrain, A = width, bang = direction, btilt = slope,
; X = known length in steps or 0. Returns the length in X
beam:
    sta drad
    phx
    jsr light_origin
    plx
    bne @known
    lda #1
    sta rayk0
    lda #13
    sta raykm
    lda bang
    jsr cast_ray
    bra @cast
@known:
    lda bang
    sta raya
    clc
    adc #96
    and #127
    sta rayb
    jsr ray_pos
@cast:
    lda lcount
    cmp #MAXL2-1
    bcs @no
    phx
    jsr @draw
    plx
@no:
    rts
@draw:
    lda rayy
    cmp #12
    bcc @no
    mov16 byt, losy
    addsx byb, losy, rayy
    addsx bxl, losx, rayx
    clc
    lda losx
    adc drad
    sta hs
    lda losx+1
    adc #0
    sta hs+1
    addsx bxr, hs, rayx
    lda rayx
    bmi @left
    mov16 bxl, losx
    bra @box
@left:
    mov16 bxr, hs
@box:
    add16i bxr, 6
    jsr box_test
    jcc @no
    jsr box_add
    lda drad
    sta MATHD
    lda #85
    sta MATHB
    stz MATHA
    lda #TYPE_XOR|BPP_2
    sta (lptr)
    ldy #1
    lda #LITERAL|REHVST
    sta (lptr),y
    ldy #5
    lda #<pix_beam
    sta (lptr),y
    iny
    lda #>pix_beam
    sta (lptr),y
    iny
    lda losx
    sta (lptr),y
    iny
    lda losx+1
    sta (lptr),y
    iny
    lda losy
    sta (lptr),y
    iny
    lda losy+1
    sta (lptr),y
    iny
    lda MATHH
    sta (lptr),y
    iny
    lda MATHG
    sta (lptr),y
    iny
    lda #0
    sta (lptr),y
    iny
    lda rayy
    sta (lptr),y
    iny
    lda #4
    sta (lptr),y
    iny
    lda #0
    sta (lptr),y
    iny
    lda btilt
    sta (lptr),y
    iny
    asl
    lda #0
    bcc @tp
    dec
@tp:
    sta (lptr),y
    iny
    lda #$08
    sta (lptr),y
    iny
    lda #$A0
    sta (lptr),y
    jmp light2_next
