.segment "CODE"

torus_ptr:
    lda tcol
    and #31
    sta mptr
    lda trow
    and #7
    lsr
    ror
    ror
    ror
    ora mptr
    sta mptr
    sta mptr2
    lda trow
    lsr
    lsr
    lsr
    and #3
    tax
    clc
    adc #>mlo
    sta mptr+1
    txa
    adc #>mhi
    sta mptr2+1
    lda tcol
    and #15
    sta tidx
    lda trow
    asl
    asl
    asl
    asl
    ora tidx
    sta tidx
    rts

cell_release:
    jsr torus_ptr
    ldx tidx
    ldy slotmap,x
    beq @done
    lda tref,y
    dec
    sta tref,y
    stz slotmap,x
@done:
    rts

cell_acquire:
    jsr torus_ptr
    lda (mptr2)
    and #$0F
    cmp #9
    bcs @water
    sta tidh
    lda (mptr)
    sta tidl
    ora tidh
    beq @empty
    lda tidh
    asl
    asl
    asl
    eor tidl
    and #63
    sta thash
    tax
    lda hhead,x
    beq @miss
@search:
    tay
    lda tagl,y
    cmp tidl
    bne @next
    lda tagh,y
    cmp tidh
    beq @found
@next:
    lda hnext,y
    bne @search
@miss:
    jsr slot_alloc
    beq @empty
    tay
@found:
    lda tref,y
    inc
    sta tref,y
    tya
    bra @empty
@water:
    lda #0
@empty:
    ldx tidx
    sta slotmap,x
    rts

slot_alloc:
    ldy clockh
    ldx #NTILES-1
@scan:
    iny
    cpy #NTILES
    bcc @ok
    ldy #1
@ok:
    lda tref,y
    beq @got
    dex
    bne @scan
    inc err_slots
    lda #0
    rts
@got:
    sty clockh
    lda tagl,y
    ora tagh,y
    beq @fresh
    lda tagh,y
    asl
    asl
    asl
    eor tagl,y
    and #63
    tax
    tya
    cmp hhead,x
    bne @chain
    lda hnext,y
    sta hhead,x
    bra @fresh
@chain:
    sta ttmp
    lda hhead,x
@walk:
    tax
    lda hnext,x
    cmp ttmp
    bne @walk
    lda hnext,y
    sta hnext,x
@fresh:
    lda tidl
    sta tagl,y
    lda tidh
    sta tagh,y
    ldx thash
    lda hhead,x
    sta hnext,y
    tya
    sta hhead,x
    lda trdy,y
    cmp #2
    bcs @queued
    ldx tqhead
    tya
    sta tqueue,x
    inx
    txa
    and #127
    sta tqhead
@queued:
    lda #$80
    sta trdy,y
    tya
    rts

tile_load_one:
    ldy need
    beq @next
    stz need
    lda trdy,y
    bpl @next
    lda #$81
    sta trdy,y
    bra @load
@next:
    ldx tqtail
    cpx tqhead
    bne @go
    clc
    rts
@go:
    ldy tqueue,x
    inx
    txa
    and #127
    sta tqtail
    lda trdy,y
    bmi @load
    lda #1
    sta trdy,y
    bra @next
@load:
    sty lslot
    lda tsllo,y
    sta cdst
    lda tslhi,y
    sta cdst+1
    lda tagl,y
    and #31
    tax
    lda tofflo,x
    sta cskip
    lda toffhi,x
    sta cskip+1
    lda tagh,y
    sta ctmp
    lda tagl,y
    lsr ctmp
    ror
    lsr
    lsr
    lsr
    lsr
    sta ctmp2
    lda tagh,y
    lsr
    asl
    asl
    asl
    asl
    ora ctmp2
    clc
    adc #PAGE_TILES
    jsr cart_seek
    ldx lslot
    lda RCART0
    sta tsize,x
    lda RCART0
    sta tpen0,x
    lda RCART0
    sta tpen1,x
    ldy #1
    ldx #16
@row:
    .repeat 4
    lda RCART0
    sta (cdst),y
    iny
    .endrepeat
    iny
    dex
    bne @row
    ldx lslot
    lda trdy,x
    and #1
    inc
    sta trdy,x
    sta griddirty
    sec
    rts

chunk_want:
    clc
    lda camx
    adc #<(80-192)
    tax
    lda camx+1
    adc #>(80-192)
    sta ctmp
    txa
    asl
    rol ctmp
    lda ctmp
    sta wchx
    clc
    lda camy
    adc #<(51-192)
    tax
    lda camy+1
    adc #>(51-192)
    sta ctmp
    txa
    asl
    rol ctmp
    lda ctmp
    sta wchy
    rts

chunk_load_one:
    lda wchx
    sta ctmp3
    lda wchy
    sta ctmp3+1
    jsr chunk_want
    lda chdirty
    bne @scan
    lda wchx
    cmp ctmp3
    bne @scan
    lda wchy
    cmp ctmp3+1
    bne @scan
    clc
    rts
@scan:
    lda #1
    sta chdirty
    ldy #3
@rows:
    tya
    clc
    adc wchy
    sta lchy
    ldx #3
@cols:
    txa
    clc
    adc wchx
    sta lchx
    and #3
    sta ctmp
    lda lchy
    and #3
    asl
    asl
    ora ctmp
    stx ctmp2
    tax
    lda chtagx,x
    cmp lchx
    bne @load
    lda chtagy,x
    cmp lchy
    bne @load
    ldx ctmp2
    dex
    bpl @cols
    dey
    bpl @rows
    stz chdirty
    clc
    rts
@load:
    stx lchk
    lda lchk
    and #$0C
    lsr
    lsr
    sta mptr+1
    lda lchk
    and #3
    asl
    asl
    asl
    sta mptr
    lda lchx
    cmp #64
    jcs @outside
    lda lchy
    cmp #32
    jcs @outside
    lda pendx
    cmp lchx
    bne @dir
    lda pendy
    cmp lchy
    beq @body
@dir:
    lda lchx
    sta pendx
    lda lchy
    sta pendy
    ldx lchk
    lda #$FF
    sta chtagx,x
    jsr chunk_rec_ptr
    lda lchx
    and #7
    asl
    asl
    asl
    asl
    asl
    sta cskip
    lda lchx
    lsr
    lsr
    lsr
    and #7
    sta cskip+1
    lda lchy
    clc
    adc #PAGE_CDIR
    jsr cart_seek
    lda #32
    jsr cart_read
    lda (cdst)
    sta pdir
    ldy #1
    lda (cdst),y
    sta pdir+1
    sec
    rts
@tag:
    lda #$FF
    sta pendx
    ldx lchk
    lda lchx
    sta chtagx,x
    lda lchy
    sta chtagy,x
    jmp chunk_loaded
@body:
    jsr @tag
    lda pdir+1
    sta ctmp
    lda pdir
    sta ctmp2
    and #15
    lsr
    sta cskip+1
    lda #0
    ror
    sta cskip
    lda ctmp2
    lsr ctmp
    ror
    lsr ctmp
    ror
    lsr ctmp
    ror
    lsr ctmp
    ror
    clc
    adc #PAGE_CHUNKS
    jsr cart_seek
    lda mptr
    sta cdst
    lda mptr+1
    adc #>mlo
    sta cdst+1
    jsr @plane
    lda mptr
    sta cdst
    lda mptr+1
    clc
    adc #>mhi
    sta cdst+1
    jsr @plane
    sec
    rts
@plane:
    ldx #8
@prow:
    ldy #0
@pcol:
    lda RCART0
    sta (cdst),y
    iny
    lda RCART0
    sta (cdst),y
    iny
    cpy #8
    bne @pcol
    lda cdst
    clc
    adc #32
    sta cdst
    dex
    bne @prow
    rts
@outside:
    jsr @tag
    jsr chunk_rec_ptr
    lda #0
    ldy #31
@clr:
    sta (cdst),y
    dey
    bpl @clr
    lda mptr
    sta cdst
    lda mptr+1
    clc
    adc #>mhi
    sta cdst+1
    ldx #8
@orow:
    ldy #7
    lda #$F9
@ocol:
    sta (cdst),y
    dey
    bpl @ocol
    lda cdst
    clc
    adc #32
    sta cdst
    dex
    bne @orow
    sec
    rts

chunk_rec_ptr:
    lda lchk
    lsr
    lsr
    lsr
    clc
    adc #>chrecs
    sta cdst+1
    lda lchk
    and #7
    asl
    asl
    asl
    asl
    asl
    sta cdst
    rts

stream_slack:
    lda #3
    sta slack
@backlog:
    sec
    lda tqhead
    sbc tqtail
    and #127
    cmp #3
    bcc @loaded
    jsr tile_load_one
    dec slack
    bne @backlog
@loaded:
    lda pframe
    cmp pshown
    beq @same
    jsr fr_load_one
@same:
    ldx #0
    inc chwait
    lda chwait
    cmp #10
    bcs @go
    inc starve
    lda starve
    cmp #2
    bcs @go
@more:
    lda flipreq
    bne @wait
    lda vbls
    bne @done
    ldx TIM2CNT
    cpx #70
    bcc @done
    bra @go
@wait:
    ldx #105
    lda vbls
    beq @go
    cmp #1
    bne @done
    ldx TIM2CNT
    cpx #30
    bcc @done
@go:
    stx slack
    jsr stream_step
    bcc @done
    stz starve
    bra @more
@done:
    rts

; slack = lines left in the frame, 0 forces waiting terrain, then sprites
stream_step:
    lda need
    beq @slack
    jsr tile_load_one
    bcs @ret
@slack:
    lda slack
    beq @chunk
    cmp #28
    bcc @small
@chunk:
    stz chwait
    jsr chunk_load_one
    bcs @ret
@small:
    lda framecnt
    and #15
    bne @nopal
    jsr pal_load_one
    bcs @ret
@nopal:
    lda framecnt
    and #3
    beq @frame
    jsr tile_load_one
    bcs @ret
    lda slack
    bne @frame
    lda starve
    cmp #8
    bcc @ret
@frame:
    jsr fr_load_one
    bcs @ret
    jsr tile_load_one
    bcs @ret
    jmp pal_load_one
@ret:
    rts
