.segment "CODE"

view_cell:
    lda camx+1
    sta ctmp
    lda camx
    .repeat 4
    lsr ctmp
    ror
    .endrepeat
    sta ncx
    lda camy+1
    sta ctmp
    lda camy
    .repeat 4
    lsr ctmp
    ror
    .endrepeat
    sta ncy
    rts

view_reset:
    lda #$FF
    sta pendx
    ldx #0
@clr:
    stz slotmap,x
    inx
    bne @clr
    ldx #63
@clrh:
    stz hhead,x
    dex
    bpl @clrh
    ldx #NTILES-1
@clr2:
    stz tref,x
    stz tagl,x
    stz tagh,x
    stz trdy,x
    dex
    bpl @clr2
    stz tqhead
    inc chdirty
    stz tqtail
    stz clockh
    ldx #15
    lda #$80
@clr3:
    sta chtagx,x
    dex
    bpl @clr3
@chunks:
    jsr chunk_load_one
    bcs @chunks
    jsr view_cell
    lda ncx
    sta vcx
    lda ncy
    sta vcy
    ldx #RECT_H
    lda vcy
    dec
    sta trow
@rows:
    phx
    ldx #RECT_W
    lda vcx
    dec
    sta tcol
@cols:
    phx
    jsr cell_acquire
    plx
    inc tcol
    dex
    bne @cols
    inc trow
    plx
    dex
    bne @rows
@tiles:
    jsr tile_load_one
    bcs @tiles
    lda #1
    sta griddirty
    rts

view_update:
    jsr view_cell
    lda ncx
    sec
    sbc vcx
    beq @nox
    sta griddirty
    bmi @left
    lda vcx
    dec
    sta tcol
    jsr col_release
    inc vcx
    lda vcx
    clc
    adc #RECT_W-2
    sta tcol
    jsr col_acquire
    bra @nox
@left:
    lda vcx
    clc
    adc #RECT_W-2
    sta tcol
    jsr col_release
    dec vcx
    lda vcx
    dec
    sta tcol
    jsr col_acquire
@nox:
    lda ncy
    sec
    sbc vcy
    beq @noy
    sta griddirty
    bmi @up
    lda vcy
    dec
    sta trow
    jsr row_release
    inc vcy
    lda vcy
    clc
    adc #RECT_H-2
    sta trow
    bra row_acquire
@up:
    lda vcy
    clc
    adc #RECT_H-2
    sta trow
    jsr row_release
    dec vcy
    lda vcy
    dec
    sta trow
    bra row_acquire
@noy:
    rts

.macro linewalk name, func, fixedinit, var, count
name:
    lda fixedinit
    dec
    sta var
    ldx #count
@l:
    phx
    jsr func
    plx
    inc var
    dex
    bne @l
    rts
.endmacro

    linewalk col_release, cell_release, vcy, trow, RECT_H
    linewalk col_acquire, cell_acquire, vcy, trow, RECT_H
    linewalk row_release, cell_release, vcx, tcol, RECT_W
    linewalk row_acquire, cell_acquire, vcx, tcol, RECT_W

grid_fill:
    lda griddirty
    bne @go
    rts
@go:
    stz griddirty
    lda #REHVST|LITERAL
    ldx gridn
    cpx #58
    bcc @tilt
    lda #REHV|LITERAL
@tilt:
    sta gridctl
    stz gridn
    ldw gptr, gridscb
    ldx #GROWS
    lda vcy
@row:
    sta trow
    phx
    asl
    asl
    asl
    asl
    sta tidx
    lda vcx
    and #15
    sta tcol
    ldy #1
    lda #GCOLS
    sta gcnt
@col:
    lda tcol
    ora tidx
    tax
    lda slotmap,x
    beq @empty
    tax
    lda trdy,x
    bpl @ok
    sec
    lda trow
    sbc vcy
    cmp #7
    bne @vis
    lda camy
    and #15
    cmp #11
    bcc @hid
@vis:
    stx need
@hid:
    jmp @empty
@ok:
    lda gridctl
    sta (gptr),y
    inc gridn
    iny
    iny
    iny
    iny
    lda tsllo,x
    sta (gptr),y
    iny
    lda tslhi,x
    sta (gptr),y
    tya
    clc
    adc #5
    tay
    lda tsize,x
    sta (gptr),y
    tya
    adc #4
    tay
    lda gridctl
    and #$20
    sta ctmp
    beq @pens
    lda #0
    sta (gptr),y
    iny
    sta (gptr),y
    iny
    iny
    iny
@pens:
    lda tpen0,x
    sta (gptr),y
    iny
    lda tpen1,x
    sta (gptr),y
    lda ctmp
    bne @tilted
    iny
    iny
    iny
    iny
@tilted:
    iny
    iny
    bra @next
@empty:
    lda #SKIP
    sta (gptr),y
    tya
    clc
    adc #GSTRIDE
    tay
@next:
    lda tcol
    inc
    and #15
    sta tcol
    dec gcnt
    jne @col
    lda gptr
    clc
    adc #GCOLS*GSTRIDE
    sta gptr
    bcc @nc
    inc gptr+1
@nc:
    lda trow
    inc
    plx
    dex
    jne @row
    rts

; bends the terrain with a slow swell, a quarter of the rows per frame
grid_wave:
    inc wavep
    lda gridctl
    and #$20
    cmp gridflat
    bne @turn
    cmp #0
    bne @live
    rts
@turn:
    sta gridflat
    lda #255
    sta wavey
@live:
    lda vcy
    ldx #0
    cmp wavey
    beq @half
    sta wavey
    dex
@half:
    stx wall
    asl
    asl
    asl
    sta ctmp
    asl
    sec
    sbc vcy
    sbc vcy
    asl
    clc
    adc wavep
    sta wang
    jsr @swell
    sta wnow
    ldw gptr, gridscb
    ldx #GROWS
@row:
    stx trow
    lda wnow
    pha
    and #$E0
    sta ctmp3
    clc
    lda wang
    adc #28
    sta wang
    jsr @swell
    sta wnow
    pla
    tax
    lda wall
    bne @do
    lda trow
    eor framecnt
    and #3
    bne @skip
@do:
    ldy #0
    sec
    lda wnow
    sbc ctmp3
    cmp #$80
    ror
    sta ctmp
    bpl @tp
    dey
@tp:
    sty ctmp2
    txa
    ldy #0
    cmp #0
    bpl @bp
    dey
@bp:
    .repeat 5
    cmp #$80
    ror
    .endrepeat
    pha
    tya
    ldy #8
    sta (gptr),y
    dey
    pla
    ldx #GCOLS
@col:
    sta (gptr),y
    pha
    tya
    clc
    adc #10
    tay
    lda ctmp
    sta (gptr),y
    iny
    lda ctmp2
    sta (gptr),y
    tya
    adc #10
    tay
    pla
    clc
    adc #16
    dex
    bne @col
@skip:
    clc
    lda gptr
    adc #GCOLS*GSTRIDE
    sta gptr
    bcc @nc
    inc gptr+1
@nc:
    ldx trow
    dex
    jne @row
    rts
; A = phase, displacement in 1/32 px, never opens a gap at the screen edges
@swell:
    and #127
    tay
    lda gridctl
    and #$20
    beq @r
    lda raytab+12*128,y
    bmi @neg
    lda camx
    and #15
    beq @r
    lda raytab+12*128,y
@r:
    rts
@neg:
    cmp #256-32
    bcs @r
    lda #256-32
    rts
