.include "hadal.inc"
.include "pages.inc"
.include "intro.inc"

GREEN0   = $FDA0
BLUERED0 = $FDB0
MUSIC    = $E018
ISTRIDE  = 27
MAXISPR  = 60
NBUB     = 8
NSNOW    = 14
BASE     = 16

.segment "ZEROPAGE"
cpg:     .res 1
cdst:    .res 2
vbls:    .res 1
vtot:    .res 2
flipreq: .res 1
flipadr: .res 2
backbuf: .res 2
sptr:    .res 2
tptr:    .res 2
tick:    .res 2
sdata:   .res 2
sx:      .res 2
sy:      .res 2
shs:     .res 2
svs:     .res 2
sstr:    .res 2
stlt:    .res 2
sbpp:    .res 1
spen:    .res 1
cam:     .res 1
cnt:     .res 1
tmp:     .res 2
wave:    .res 1
level:   .res 1
flash:   .res 1
glow:    .res 1
shake:   .res 1
dvx:     .res 1
dvy:     .res 1
eyei:    .res 1
eyet:    .res 1
eyef:    .res 1
leave:   .res 1
bnext:   .res 1
seed:    .res 1
shinephase: .res 1
shineprev:  .res 1
shinemap:   .res 1

.segment "BSS"
scbs:    .res ISTRIDE*MAXISPR
bubx:    .res NBUB
buby:    .res NBUB
buba:    .res NBUB
snowy:   .res NSNOW
pals:    .res 32

.segment "CODE"

start:
    sei
    cld
    ldx #$FF
    txs
    lda #$08
    sta MAPCTL
    lda #$FF
    sta INTRST
    lda #$1A
    sta IODIR
    lda #IODAT_BASE
    sta IODAT
    lda #$02
    sta SYSCTL1
    ldx #$DD
@zp:
    stz $02,x
    dex
    bne @zp
    stz $02
    ldw sptr, FB0
    ldx #>(MUSIC-FB0)+1
    jsr clear
    ldw sptr, scbs
    ldx #7
    jsr clear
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
    lda #BASE
    sta HOFFL
    stz HOFFH
    stz VOFFH
    lda #158
    sta HTIMBKUP
    lda #$18
    sta HTIMCTLA
    lda #104
    sta VTIMBKUP
    lda #$9F
    sta VTIMCTLA
    stz TIM1CTLA
    lda #41
    sta PBKUP
    lda #$0D
    sta DISPCTL
    ldx #15
@pal:
    stz GREEN0,x
    stz BLUERED0,x
    dex
    bpl @pal
    ldw backbuf, FB1
    lda #<FB0
    sta DISPADRL
    lda #>FB0
    sta DISPADRH
    lda #<irq
    sta $FFFE
    lda #>irq
    sta $FFFF

    ldx #0
@stub:
    lda __LOADER_LOAD__,x
    sta __LOADER_RUN__,x
    inx
    bne @stub
    ldw sdata, music
    ldw cdst, MUSIC
    ldx #>MUSICSIZE+1
    ldy #0
@mus:
    lda (sdata),y
    sta (cdst),y
    iny
    bne @mus
    inc sdata+1
    inc cdst+1
    dex
    bne @mus
    jsr MUSIC

    ldx #NSNOW-1
@snow:
    lda snowy0,x
    sta snowy,x
    dex
    bpl @snow
    lda #$5A
    sta seed
    cli

loop:
    lda flipreq
    bne loop
@two:
    lda vbls
    cmp #2
    bcc @two
    stz vbls
    jsr step
    ldw sptr, scbs
    jsr draw_bg
    jsr draw_snow
    jsr draw_beam
    jsr draw_beast
    jsr draw_logo
    jsr draw_diver
    jsr draw_bubbles
    jsr draw_text
    ldy #4
    lda #0
    sec
    lda sptr
    sbc #ISTRIDE
    sta sptr
    bcs @nb
    dec sptr+1
@nb:
    lda #0
    sta (sptr),y
    lda shake
    beq @still
    dec shake
    and #3
    tax
    lda shakes,x
@still:
    clc
    adc #BASE
    sta VOFFL
    lda backbuf
    sta VIDBASL
    lda backbuf+1
    sta VIDBASH
    lda #<scbs
    sta SCBNEXTL
    lda #>scbs
    sta SCBNEXTH
    lda #1
    sta SDONEACK
    sta SPRGO
@sleep:
    stz CPUSLEEP
    lda SPRSYS
    lsr
    bcs @sleep
    stz SDONEACK
    jsr palettes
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
    jmp loop
@b1:
    ldw backbuf, FB1
    jmp loop

clear:
    ldy #0
    tya
@l:
    sta (sptr),y
    iny
    bne @l
    inc sptr+1
    dex
    bne @l
    rts

irq:
    pha
    lda INTSET
    and #$08
    beq @vbl
    pla
    jmp MUSIC+3
@vbl:
    lda #$04
    sta INTRST
    inc vbls
    inc vtot
    bne *+4
    inc vtot+1
    lda flipreq
    beq @no
    lda flipadr
    sta DISPADRL
    lda flipadr+1
    sta DISPADRH
    phx
    ldx #31
@pal:
    lda pals,x
    sta GREEN0,x
    dex
    bpl @pal
    plx
    stz flipreq
@no:
    cli
    phx
    phy
    jsr MUSIC+6
    ply
    plx
    pla
    rti

; advances the clock, the fades and the eye
step:
    inc tick
    bne @nh
    inc tick+1
    bne @nh
    dec tick+1
@nh:
    inc wave
    lda leave
    bne @leaving
    lda level
    cmp #FULL
    bcs @lit
    lda tick
    and #3
    bne @lit
    inc level
@lit:
    lda JOYSTICK
    and #KEY_A|KEY_B
    beq @eye
    inc leave
    lda #30
    sta shake
    lda #4
    sta eyef
    bra @eye
@leaving:
    inc leave
    lda leave
    cmp #20
    bcc @eye
    lda leave
    and #1
    bne @hold
    lda level
    beq @hold
    dec level
@hold:
    lda level
    bne @eye
    jsr MUSIC+9
    bcc @eye
    jmp go_game
@eye:
    lda flash
    beq @nf
    dec flash
@nf:
    lda leave
    bne @ret
    lda #(T_EYE/2)
    jsr since
    bcc @ret
    lda eyet
    beq @next
    dec eyet
    rts
@next:
    ldx eyei
    lda eyeseq,x
    bpl @set
    ldx #EYELOOP
    lda eyeseq,x
@set:
    sta eyef
    lda eyeseq+1,x
    sta eyet
    lda eyeseq+2,x
    beq @ns
    sta shake
@ns:
    inx
    inx
    inx
    stx eyei
@ret:
    rts

; pens 0-11 follow the fade and the flash, the iris pens also pulse
palettes:
    lda level
    clc
    adc flash
    asl
    asl
    asl
    asl
    sta tmp
    lda wave
    asl
    asl
    tax
    lda sine,x
    cmp #$80
    ror
    cmp #$80
    ror
    cmp #$80
    ror
    cmp #$80
    ror
    cmp #$80
    ror
    clc
    adc level
    bpl @g
    lda #0
@g:
    ldy level
    bne @gl
    lda #0
@gl:
    asl
    asl
    asl
    asl
    sta glow
    ldx #15
@l:
    cpx #12
    bcc @n
    lda glow
    sta tmp+1
    bra @go
@n:
    lda tmp
    sta tmp+1
@go:
    lda colg,x
    ora tmp+1
    tay
    lda fadetab,y
    sta pals,x
    lda colr,x
    ora tmp+1
    tay
    lda fadetab,y
    sta pals+16,x
    lda colb,x
    ora tmp+1
    tay
    lda fadetab,y
    asl
    asl
    asl
    asl
    ora pals+16,x
    sta pals+16,x
    dex
    bpl @l
    rts

; one sprite from the s* variables
put:
    ldy #0
    lda sbpp
    sta (sptr),y
    iny
    lda #REHVST
    bit sbpp
    bvs @pk
    ora #LITERAL
@pk:
    sta (sptr),y
    iny
    lda #$20
    sta (sptr),y
    iny
    clc
    lda sptr
    adc #ISTRIDE
    sta tmp
    sta (sptr),y
    iny
    lda sptr+1
    adc #0
    sta tmp+1
    sta (sptr),y
    iny
    ldx #0
@v:
    lda sdata,x
    sta (sptr),y
    iny
    inx
    cpx #14
    bne @v
    lda sbpp
    and #$C0
    cmp #BPP_4
    beq @four
    lda spen
    sta (sptr),y
    bra @end
@four:
    ldx shinemap
@p:
    lda ident,x
    sta (sptr),y
    iny
    inx
    cpy #ISTRIDE
    bne @p
@end:
    lda tmp
    sta sptr
    lda tmp+1
    sta sptr+1
    rts

plain:
    stz shs
    stz svs
    lda #1
    sta shs+1
    sta svs+1
    stz sstr
    stz sstr+1
    stz stlt
    stz stlt+1
    lda #BPP_4|TYPE_NONCOLL
    sta sbpp
    rts

; strips of eight rows swaying along a sine
draw_bg:
    jsr plain
    lda #BPP_4|TYPE_BACKNONCOLL
    sta sbpp
    ldx #CAMSTEPS-1
    lda tick+1
    bne @cam
    lda tick
    cmp #CAMSTEPS
    bcs @cam
    tax
@cam:
    lda camtab,x
    sta cam
    stz cnt
@strip:
    lda cnt
    asl
    asl
    asl
    sec
    sbc cam
    sta sy
    lda #0
    sbc #0
    sta sy+1
    clc
    lda sy
    adc #BASE-8
    sta sy
    bcc @nc
    inc sy+1
@nc:
    lda sy+1
    bne @in
    lda sy
    cmp #BASE+104
    bcs @skip
@in:
    lda cnt
    asl
    asl
    asl
    asl
    sta tmp
    asl
    clc
    adc tmp
    clc
    adc wave
    clc
    adc wave
    tax
    lda swayx,x
    sta sx
    stz sx+1
    stz stlt+1
    lda swayt,x
    sta stlt
    bpl @t
    dec stlt+1
@t:
    ldx cnt
    lda bglo,x
    sta sdata
    lda bghi,x
    sta sdata+1
    jsr put
@skip:
    inc cnt
    lda cnt
    cmp #NSTRIPS
    bne @strip
    jmp plain

draw_snow:
    lda #BPP_1|TYPE_NONCOLL
    sta sbpp
    ldw sdata, pix_dot
    ldx #NSNOW-1
@l:
    stx cnt
    txa
    and #1
    clc
    adc #5
    sta spen
    txa
    and #3
    inc
    and wave
    bne @still
    inc snowy,x
    lda snowy,x
    cmp #112
    bcc @still
    stz snowy,x
@still:
    lda snowy,x
    clc
    adc #BASE-4
    sta sy
    stz sy+1
    lda wave
    clc
    adc snowx,x
    asl
    tay
    lda swayx,y
    clc
    adc snowx,x
    sta sx
    stz sx+1
    jsr put
    ldx cnt
    dex
    bpl @l
    jmp plain

; copies a table record: x, y and scale
record:
    ldy #0
    lda (tptr),y
    sta sx
    iny
    lda (tptr),y
    sta sx+1
    iny
    lda (tptr),y
    sta sy
    iny
    lda (tptr),y
    sta sy+1
    iny
    lda (tptr),y
    sta shs
    sta svs
    iny
    lda (tptr),y
    sta shs+1
    sta svs+1
    rts

; tptr = table + index * 6
index6:
    stz tmp+1
    asl
    rol tmp+1
    sta tmp
    ldy tmp+1
    asl
    rol tmp+1
    clc
    adc tmp
    pha
    tya
    adc tmp+1
    tay
    pla
    clc
    adc tptr
    sta tptr
    tya
    adc tptr+1
    sta tptr+1
    rts

; tick - A * 2 in A, clamped to 0..255, C = 1 when it has begun
since:
    sta tmp
    stz tmp+1
    asl tmp
    rol tmp+1
    sec
    lda tick
    sbc tmp
    tax
    lda tick+1
    sbc tmp+1
    bcc @no
    beq @ok
    ldx #255
@ok:
    txa
    sec
    rts
@no:
    lda #0
    rts

draw_beam:
    lda #(T_BEAM/2)
    jsr since
    bcs @on
    rts
@on:
    jsr diver_pos
    lda #BPP_1|TYPE_NONCOLL
    sta sbpp
    ldw sdata, pix_dot
    ldx dvframe
    clc
    lda dvx
    adc torchx,x
    sta sx
    stz sx+1
    clc
    lda dvy
    adc torchy,x
    sta sy
    stz sy+1
    sec
    lda #BASE+110
    sbc sy
    stz svs
    sta svs+1
    stz shs
    lda #1
    sta shs+1
    lda wave
    and #127
    tax
    lda beamtlo,x
    sta stlt
    lda beamthi,x
    sta stlt+1
    lda #<OUTER
    sta sstr
    lda #>OUTER
    sta sstr+1
    lda #6
    sta spen
    jsr put
    clc
    lda stlt
    adc #<INSET
    sta stlt
    lda stlt+1
    adc #>INSET
    sta stlt+1
    lda #<INNER
    sta sstr
    lda #>INNER
    sta sstr+1
    lda #8
    sta spen
    jsr put
    jmp plain

dvframe: .byte 0

; diver position and swimming frame
diver_pos:
    lda #(T_DIVER/2)
    jsr since
    cmp #DIVESTEPS
    bcc @d
    lda #DIVESTEPS-1
@d:
    ldx #<divetab
    stx tptr
    ldx #>divetab
    stx tptr+1
    jsr index6
    jsr record
    lda wave
    asl
    tax
    lda sine,x
    cmp #$80
    ror
    cmp #$80
    ror
    cmp #$80
    ror
    cmp #$80
    ror
    cmp #$80
    ror
    clc
    adc sy
    sta sy
    sta dvy
    lda sx
    sta dvx
    lda wave
    lsr
    lsr
    lsr
    and #3
    tax
    stx dvframe
    lda divelo,x
    sta sdata
    lda divehi,x
    sta sdata+1
    rts

draw_diver:
    lda #(T_DIVER/2)
    jsr since
    bcc @no
    jsr diver_pos
    jsr put
    jsr plain
@no:
    rts

logo_clock:
    lda vtot
    and #$FE
    tax
    sec
    sbc shineprev
    stx shineprev
    lsr
    clc
    adc shinephase
    cmp #180
    bcc @save
    sbc #180
@save:
    sta shinephase
    lda leave
    bne @off
    lda lettert+4
    jsr since
    cmp #SLAMSTEPS
    bcs @done
@off:
    stz shinephase
@done:
    rts

draw_logo:
    jsr logo_clock
    lda #4
    sta cnt
@l:
    ldx cnt
    lda lettert,x
    jsr since
    jcc @next
    cmp #SLAMSTEPS
    bcs @idle
    pha
    cmp #SLAMSTEPS-3
    bne @nf
    lda #4
    sta flash
    lda #4
    sta shake
@nf:
    ldx cnt
    lda slamlo,x
    sta tptr
    lda slamhi,x
    sta tptr+1
    pla
    jsr index6
    jsr record
    bra @put
@idle:
    ldx cnt
    sec
    lda shinephase
    sbc shineat,x
    cmp #11
    bcs @base
    tay
    lda shineenv,y
    sta shinemap
@base:
    lda letterx,x
    sta sx
    stz sx+1
    lda wave
    asl
    clc
    adc letterp,x
    tay
    lda sine,y
    .repeat 6
    cmp #$80
    ror
    .endrepeat
    clc
    adc lettery,x
    sta sy
    stz sy+1
    tya
    clc
    adc #40
    tay
    lda sine,y
    cmp #$80
    ror
    cmp #$80
    ror
    sta stlt
    ora #$7F
    bmi @m
    lda #0
@m:
    sta stlt+1
@put:
    ldx cnt
    lda letlo,x
    sta sdata
    lda lethi,x
    sta sdata+1
    jsr put
    stz shinemap
    jsr plain
@next:
    dec cnt
    jpl @l
    rts

; the head rises, then breathes by vertical scaling
draw_beast:
    lda #(T_BEAST/2)
    jsr since
    bcs @on
    rts
@on:
    cmp #RISESTEPS
    bcc @r
    lda #RISESTEPS-1
@r:
    tax
    lda risetab,x
    sta sy
    stz sy+1
    lda wave
    and #127
    tax
    lda breathv,x
    sta svs
    lda breathy,x
    clc
    adc sy
    sta sy
    lda breathx,x
    clc
    adc #BEASTX+BASE
    sta sx
    lda #0
    sbc #0
    sta sx+1
    lda sx
    bmi @neg
    stz sx+1
    bra @xok
@neg:
    lda #$FF
    sta sx+1
@xok:
    ldw sdata, spr_beast
    jsr put
    ldy eyef
    lda eyelo,y
    sta sdata
    lda eyehi,y
    sta sdata+1
    clc
    lda sx
    adc #EYEX
    sta sx
    lda sx+1
    adc #0
    sta sx+1
    lda wave
    and #127
    tax
    clc
    lda sy
    adc eyeoff,x
    sta sy
    jsr put
    jmp plain

draw_bubbles:
    lda #BPP_4|TYPE_NONCOLL
    sta sbpp
    lda #(T_BEAM/2)
    jsr since
    bcc @none
    lda wave
    and #127
    cmp #40
    bcs @none
    and #7
    bne @none
    ldx bnext
    lda dvx
    inc
    sta bubx,x
    lda dvy
    inc
    sta buby,x
    lda #1
    sta buba,x
    inx
    cpx #NBUB
    bcc @w
    ldx #0
@w:
    stx bnext
@none:
    ldx #NBUB-1
@l:
    lda buba,x
    beq @next
    stx cnt
    inc buba,x
    dec buby,x
    lda buby,x
    cmp #8
    bcs @alive
    stz buba,x
    bra @next
@alive:
    sta sy
    stz sy+1
    txa
    asl
    asl
    asl
    asl
    asl
    adc wave
    asl
    asl
    tay
    lda swayx,y
    clc
    adc bubx,x
    sta sx
    stz sx+1
    lda buba,x
    lsr
    lsr
    lsr
    cmp #3
    bcc @f
    lda #2
@f:
    tay
    lda bublo,y
    sta sdata
    lda bubhi,y
    sta sdata+1
    jsr put
    ldx cnt
@next:
    dex
    bpl @l
    jmp plain

draw_text:
    lda #(T_TEXT/2)
    jsr since
    bcc @no
    lda #BPP_1|TYPE_NONCOLL
    sta sbpp
    lda #BASE+3
    sta sx
    stz sx+1
    lda #BASE+73
    sta sy
    stz sy+1
    ldw sdata, spr_sign
    lda #1
    sta spen
    jsr put
    dec sx
    dec sy
    lda #5
    sta spen
    jsr put
    jsr plain
    lda leave
    bne @no
    lda wave
    and #63
    cmp #48
    bcs @no
    lda #BPP_1|TYPE_NONCOLL
    sta sbpp
    lda #<TEXTX+BASE+1
    sta sx
    stz sx+1
    lda #BASE+93
    sta sy
    stz sy+1
    ldw sdata, spr_text
    lda #1
    sta spen
    jsr put
    dec sx
    dec sy
    lda #11
    sta spen
    jsr put
    jmp plain
@no:
    rts

go_game:
    sei
    stz TIM3CTLA
    ldx #15
@b:
    stz GREEN0,x
    stz BLUERED0,x
    dex
    bpl @b
    jmp load_game

.segment "LOADER"
load_game:
    lda #<$0200
    sta cdst
    lda #>$0200
    sta cdst+1
    lda #PAGE_GAME
    sta cnt
@page:
    lda cnt
    jsr lpage
    ldx #8
    ldy #0
@copy:
    lda RCART0
    sta (cdst),y
    iny
    bne @copy
    inc cdst+1
    dex
    bne @copy
    inc cnt
    lda cnt
    cmp #PAGE_GAME+GAME_PAGES
    bne @page
    jmp $0200

lpage:
    sec
    rol
    sta cpg
    ldx #$03
    ldy #$02
@bit:
    lda #IODAT_BASE
    bcc @out
    ora #$02
@out:
    sta IODAT
    stx SYSCTL1
    sty SYSCTL1
    asl cpg
    bne @bit
    lda #IODAT_BASE
    sta IODAT
    rts

.import __LOADER_LOAD__, __LOADER_RUN__

.segment "RODATA"
ident:
    .byte $01,$23,$45,$67,$89,$AB,$CD,$EF
    .byte $01,$23,$45,$67,$89,$BB,$CD,$EF
    .byte $01,$23,$45,$67,$8A,$BB,$CD,$EF
    .byte $01,$23,$45,$67,$9A,$BB,$CD,$EF

shineat:
    .byte 36,41,45,49,53

shineenv:
    .byte 8,8,16,16,24,24,24,16,16,8,8
shakes:  .byte 0,2,256-1,1
pix_dot: .byte 2,$80,0
.include "introart.inc"
music:   .incbin "build/music.bin"
MUSICSIZE = *-music
