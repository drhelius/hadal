.segment "CODE"

suzy_run:
    sta SCBNEXTL
    stx SCBNEXTH
    lda #1
    sta SUZYBUSEN
    sta SDONEACK
    sta SPRGO
@sleep:
    stz CPUSLEEP
    lda SPRSYS
    lsr
    bcs @sleep
    stz SDONEACK
    rts
