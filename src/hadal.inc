.setcpu "65SC02"
.macpack longbranch
.include "lynx.inc"

FB0       = $A058
FB1       = $C038
LIGHT     = $E018
LIGHTEND  = $FFF8

IODAT_BASE = $08

NTILES    = 83
TILESIZE  = 81
GCOLS     = 11
GROWS     = 8
GSTRIDE   = 21
RECT_W    = 13
RECT_H    = 10

VIEW_W    = 160
VIEW_H    = 102

CONEHALF  = 9
MAXSTEP   = 11
INNERK    = 7
INNERHALF = 5
NBANDS    = 13
PALSIZE   = 32+4*NBANDS
MAXPOLY   = 28
PSTRIDE   = 19

CH_FREE   = $FF

SSTRIDE   = 21
MAXSPR    = 40
LSTRIDE   = 21
MAXL2     = 18
MAXACT    = 20
MAXFX     = 10
MAXOCC    = 2
MAXHALO   = 2
NSMALL    = 11
NLARGE    = 5
NDIVER    = 4
NFRAMES   = NSMALL+NLARGE+NDIVER
MAXHP     = 5
ST_DEAD   = 1
LUREX     = 19
LUREY     = 12
RIDGEBYTES = 384
KEY_A     = $01
KEY_B     = $02

.macro add16 dst, src
    clc
    lda dst
    adc src
    sta dst
    lda dst+1
    adc src+1
    sta dst+1
.endmacro

.macro sub16 dst, src
    sec
    lda dst
    sbc src
    sta dst
    lda dst+1
    sbc src+1
    sta dst+1
.endmacro

.macro mov16 dst, src
    lda src
    sta dst
    lda src+1
    sta dst+1
.endmacro

.macro ldw dst, val
    lda #<(val)
    sta dst
    lda #>(val)
    sta dst+1
.endmacro

.macro asr16 v
    lda v+1
    cmp #$80
    ror v+1
    ror v
.endmacro

.macro add16i dst, val
    clc
    lda dst
    adc #<(val)
    sta dst
    lda dst+1
    adc #>(val)
    sta dst+1
.endmacro

.macro sub16i dst, val
    sec
    lda dst
    sbc #<(val)
    sta dst
    lda dst+1
    sbc #>(val)
    sta dst+1
.endmacro

.macro copy4 dst, src
    ldx #src
    ldy #dst
    jsr cp4
.endmacro

.macro addsj dst, base, off
    ldx #base
    ldy #dst
    lda off
    jsr adds
.endmacro
