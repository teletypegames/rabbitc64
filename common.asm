; -----------------------------------------------------------
; common.asm - routines shared by the states: screen drawing,
; text printing, input, RNG and the rabbit sprite positioning
; -----------------------------------------------------------

!source "lib/acmelib/core/common/cls.asm"

!source "lib/acmelib/core/common/print.asm"

!source "lib/acmelib/core/common/row_ptr.asm"

; ---- charset_init: copy the ROM charset into RAM and patch
; in the custom road / tree glyphs (multicolor bit pairs, see
; defs.asm); runs once at boot ----
charset_init:
    lda #$33             ; char ROM in at $d000 (IO banked out)
    sta $01
    lda #0
    sta scrlo
    sta collo
    lda #$d0
    sta scrhi
    lda #>CHSET
    sta colhi
    ldx #8               ; the full 2K uppercase/graphics set
    ldy #0
chs_copy:
    lda (scrlo),y
    sta (collo),y
    iny
    bne chs_copy
    inc scrhi
    inc colhi
    dex
    bne chs_copy
    lda #$37             ; IO back in
    sta $01
    ldx #7               ; overlay the five custom glyphs
chs_patch:
    lda gl_edgel,x
    sta CHSET+CH_EDGEL*8,x
    lda gl_edger,x
    sta CHSET+CH_EDGER*8,x
    lda gl_road,x
    sta CHSET+CH_ROADF*8,x
    lda gl_leaf,x
    sta CHSET+CH_LEAF*8,x
    lda gl_trunk,x
    sta CHSET+CH_TRUNK*8,x
    dex
    bpl chs_patch
    lda #$1e             ; VIC: screen at $0400, charset at CHSET
    sta VMEM
    lda #COL_LEAF
    sta CHAR_MC1
    lda #COL_ROAD
    sta CHAR_MC2
    rts

; the custom glyphs (assets_src/gl_glyphs.aseprite, exported by
; WarpEngine Paint): 4 double-wide pixels per row as 2-bit
; pairs (%00 background, %01 CHAR_MC1, %10 CHAR_MC2, %11 the
; cell's color RAM bits 0-2), five chars side by side
!source "gfx/gl_glyphs.asm"
gl_edgel = gl_glyphs        ; grass | white line \ road grey
gl_edger = gl_glyphs + 8    ; road grey / white line | grass
gl_road  = gl_glyphs + 16   ; solid road surface: all %10 pairs
gl_leaf  = gl_glyphs + 24   ; foliage ball: %01 pairs
gl_trunk = gl_glyphs + 32   ; trunk: %11 pairs, red via color RAM

; ---- the road: grey surface between two painted edge lines,
; from the horizon apex down to the screen corners, then the
; trees along both shoulders ----
draw_road:
    ldx #0
dr_loop:
    stx drtmp
    jsr road_row
    ldx drtmp
    inx
    cpx #19
    bne dr_loop
    jmp draw_trees

; ---- redraw road row drtmp (0-18, char row 6+drtmp):
; edge chars + grey fill; also erases text printed over it ----
road_row:
    lda drtmp
    clc
    adc #6               ; road runs from char row 6 to row 24
    tax
    jsr row_ptr
    ldx drtmp            ; use perspective curve for the edge offset
    lda #19
    sec
    sbc road_off,x
    tay
    sty drleft
    lda #CH_EDGEL        ; grass, white line and road in one cell
    sta (scrlo),y
    lda #MCOL_EDGE
    sta (collo),y
    lda #20
    clc
    adc road_off,x
    tay
    lda #CH_EDGER
    sta (scrlo),y
    lda #MCOL_EDGE
    sta (collo),y
    dey                  ; fill the surface between the edges
rr_fill:
    cpy drleft
    beq rr_done
    lda #CH_ROADF        ; solid road surface
    sta (scrlo),y
    lda #MCOL_ROAD
    sta (collo),y
    dey
    jmp rr_fill
rr_done:
    rts

; ---- the roadside trees ----
draw_trees:
    lda #0
    sta ttidx
dt_loop:
    ldx ttidx
    lda tree_tbl,x
    sta trow
    lda tree_tbl+1,x
    sta tcol
    jsr draw_tree
    inc ttidx
    inc ttidx
    lda ttidx
    cmp #NTREES*2
    bne dt_loop
    rts

; ---- one tree: crown of balls on trow, top ball above,
; trunk below (trow/tcol = middle row, left column) ----
draw_tree:
    ldx trow
    dex
    jsr row_ptr
    ldy tcol
    iny
    jsr tree_ball
    ldx trow
    jsr row_ptr
    ldy tcol
    jsr tree_ball
    iny
    jsr tree_ball
    iny
    jsr tree_ball
    ldx trow
    inx
    jsr row_ptr
    ldy tcol
    iny
    lda #CH_TRUNK
    sta (scrlo),y
    lda #MCOL_TRUNK
    sta (collo),y
    rts

; ---- erase one tree (write spaces at trow/tcol positions) ----
erase_tree:
    ldx trow
    dex
    jsr row_ptr
    ldy tcol
    iny
    lda #$20
    sta (scrlo),y
    ldx trow
    jsr row_ptr
    ldy tcol
    lda #$20
    sta (scrlo),y
    iny
    sta (scrlo),y
    iny
    sta (scrlo),y
    ldx trow
    inx
    jsr row_ptr
    ldy tcol
    iny
    lda #$20
    sta (scrlo),y
    rts

tree_ball:
    lda #CH_LEAF
    sta (scrlo),y
    lda #MCOL_LEAF
    sta (collo),y
    rts

tree_tbl:                ; middle row, left column - far trees sit
    !byte  9,  4         ;   higher and closer to the road
    !byte 14,  6
    !byte 18,  2
    !byte  8, 31
    !byte 12, 34
    !byte 17, 36

; ---- input ----

; read joystick port 2 merged with the a/d keys,
; return active-high bits in A and joyb
read_joy:
    lda #$ff             ; deselect every keyboard column first
    sta CIA1_PA
    lda CIA1_PA
    eor #$ff
    and #$1f
    sta joyb
    lda #$fd             ; 'a' = left: keyboard column 1, row bit 2
    sta CIA1_PA
    lda CIA1_PB
    and #$04
    bne rj_noleft
    lda joyb
    ora #JOY_LEFT
    sta joyb
rj_noleft:
    lda #$fb             ; 'd' = right: keyboard column 2, row bit 2
    sta CIA1_PA
    lda CIA1_PB
    and #$04
    bne rj_noright
    lda joyb
    ora #JOY_RIGHT
    sta joyb
rj_noright:
    lda joyb
    rts

; read joystick port 1 merged with the j/l keys (player 2),
; return active-high bits in A and joyb2
read_joy2:
    lda #$ff             ; no column selected: port B = joystick 1
    sta CIA1_PA
    lda CIA1_PB
    eor #$ff
    and #$1f
    sta joyb2
    and #$0f             ; a held direction grounds the same port B
    bne rj2_done         ;   lines the key rows use: skip the scan
    lda #$ef             ; 'j' = left: keyboard column 4, row bit 2
    sta CIA1_PA
    lda CIA1_PB
    and #$04
    bne rj2_noleft
    lda joyb2
    ora #JOY_LEFT
    sta joyb2
rj2_noleft:
    lda #$df             ; 'l' = right: keyboard column 5, row bit 2
    sta CIA1_PA
    lda CIA1_PB
    and #$04
    bne rj2_done
    lda joyb2
    ora #JOY_RIGHT
    sta joyb2
rj2_done:
    lda joyb2
    rts

; fire on either stick or space held? returns A != 0 when pressed
start_pressed:
    jsr read_joy
    and #JOY_FIRE
    bne sp_done
    lda #$ff             ; deselect the columns: port B = joystick 1
    sta CIA1_PA
    lda CIA1_PB
    eor #$ff
    and #JOY_FIRE
    bne sp_done
    lda #$7f             ; space: keyboard column 7, row bit 4
    sta CIA1_PA
    lda CIA1_PB
    and #$10
    eor #$10
sp_done:
    rts

!source "lib/acmelib/core/common/start_edge.asm"

!source "lib/acmelib/core/common/rand8.asm"

; random lane 0-4
rand5:
    jsr rand8
    and #7
    cmp #LANES
    bcs rand5            ; every retry steps the LFSR, so it terminates
    rts

; ---- write the per-frame sprite register shadows ----
write_shadows:
    lda en_sh
    sta SPR_EN
    lda msb_sh
    sta SPR_MSBX
    lda xex_sh
    sta SPR_XEX
    lda yex_sh
    sta SPR_YEX
    rts

; ============================================================
; rab_pos - place rabbit slot X on hardware sprite X+1
;   reads r_thi/r_lane, picks size stage + hop frame, writes
;   the position registers and ORs the shadow bits; keeps X
; ============================================================
rab_pos:
    stx rslot
    lda r_thi,x
    sta rt
    lda r_lane,x
    sta rlane

    ; hop offset: 8-entry wave, one hop per 64 t units
    lda rt
    lsr
    lsr
    lsr
    and #7
    tay
    lda hoptab,y
    sta rhop

    ; animation frame 0-3
    lda rt
    lsr
    lsr
    lsr
    lsr
    and #3
    sta rfrm

    lda #0
    sta rexp
    lda rt
    cmp #T_BIG
    bcs rp_big
    ; -- far: small frames --
    lda #SPRP_SMALL
    clc
    adc rfrm
    sta rptr
    lda #12
    sta ranchor
    jmp rp_y
rp_big:
    ; -- near: big frames, stronger hop --
    lda #SPRP_BIG
    clc
    adc rfrm
    sta rptr
    asl rhop
    lda #12
    sta ranchor
    lda rt
    cmp #T_EXP
    bcc rp_y
    ; -- closest: the same frames double-sized --
    lda #1
    sta rexp
    lda #24
    sta ranchor
rp_y:
    ; sprite y: feet ride the perspective line (art bottom row)
    ldy rt
    lda ytab,y
    sec
    sbc rhop
    sec
    sbc #21
    ldx rexp
    beq rp_ydone
    sec
    sbc #21              ; expanded sprite is 42 tall
rp_ydone:
    sta ry

    ; x center = ROAD_CX +/- lane offset on the t^2 curve
    ldy rt
    lda offtab,y
    sta roff
    lda #ROAD_CX
    sta rxlo
    lda #0
    sta rxhi
    ldy rlane
    cpy #2
    beq rp_xdone         ; middle lane: stay on the center line
    bcs rp_right
    lda roff             ; lanes 0-1: left of center
    cpy #1
    bne rp_lfull
    lsr                  ; lane 1 fans out half as far
rp_lfull:
    sta rtmp
    lda rxlo
    sec
    sbc rtmp             ; max offset is 107, never underflows
    sta rxlo
    jmp rp_xdone
rp_right:
    lda roff             ; lanes 3-4: right of center
    cpy #3
    bne rp_rfull
    lsr
rp_rfull:
    sta rtmp
    lda rxlo
    clc
    adc rtmp
    sta rxlo
    lda rxhi
    adc #0
    sta rxhi
rp_xdone:
    ; sprite left edge = center - anchor (16 bit)
    lda rxlo
    sec
    sbc ranchor
    sta rxlo
    lda rxhi
    sbc #0
    sta rxhi

    ; ---- write the hardware registers + shadow bits ----
    ldx rslot
    ldy sprxreg,x
    lda rxlo
    sta SPRPOS,y
    lda ry
    sta SPRPOS+1,y
    lda rptr
    sta SPRPTR+1,x
    lda sprbit,x
    ora en_sh
    sta en_sh
    lda rxhi
    beq rp_nomsb
    lda sprbit,x
    ora msb_sh
    sta msb_sh
rp_nomsb:
    lda rexp
    beq rp_done
    lda sprbit,x
    ora xex_sh
    sta xex_sh
    lda sprbit,x
    ora yex_sh
    sta yex_sh
rp_done:
    rts

!source "lib/acmelib/core/common/big.asm"

!source "lib/acmelib/core/common/mul40.asm"

; 3x5 block font for the big title (5 bytes per glyph,
; low 3 bits used, MSB side = left)
bigglyphs:
    !byte 0, 0, 0, 0, 0          ;  0 space
    !byte 2, 5, 7, 5, 5          ;  1 A
    !byte 3, 4, 4, 4, 3          ;  2 C
    !byte 6, 5, 5, 5, 6          ;  3 D
    !byte 7, 4, 6, 4, 7          ;  4 E
    !byte 7, 4, 6, 4, 4          ;  5 F
    !byte 7, 2, 2, 2, 7          ;  6 I
    !byte 4, 4, 4, 4, 7          ;  7 L
    !byte 5, 7, 7, 5, 5          ;  8 M
    !byte 6, 5, 5, 5, 5          ;  9 N
    !byte 7, 5, 5, 5, 7          ; 10 O
    !byte 6, 5, 6, 4, 4          ; 11 P
    !byte 6, 5, 6, 5, 5          ; 12 R
    !byte 3, 4, 2, 1, 6          ; 13 S
    !byte 7, 2, 2, 2, 2          ; 14 T
    !byte 5, 5, 2, 2, 2          ; 15 Y
    !byte 3, 4, 5, 5, 7          ; 16 G
    !byte 6, 5, 6, 5, 6          ; 17 B
    !byte 5, 5, 5, 5, 2          ; 18 V

bigmap:                  ; screen code (a=1..z=26) -> glyph index
    !byte  0             ; (unused)
    !byte  1, 17,  2,  3,  4,  5, 16,  0,  6,  0   ; a-j
    !byte  0,  7,  8,  9, 10, 11,  0, 12, 13, 14   ; k-t
    !byte  0, 18,  0,  0, 15,  0                   ; u-z

; ---- texts (screen codes) ----
txt_score:   !scr "score"
txt_miss:    !scr "miss"
txt_rabbit:  !scr "rabbit"
txt_scooter: !scr "scooter"
txt_1p:      !scr "single player"
txt_2p:      !scr "multiplayer"
txt_credits: !scr "credits"
txt_crew0:   !scr "mr.zero - tasnadi zsolt"
txt_crew1:   !scr "mr.one - tari balazs"
txt_crew2:   !scr "mr.two - timar zoltan"
txt_crew3:   !scr "mr.three - mezo bela"
txt_ai1:     !scr "warning: this game was"
txt_ai2:     !scr "written by an ai"
txt_info:    !scr "p1: joystick 2 or a/d"
txt_info2:   !scr "p2: joystick 1 or j/l"
txt_ttgname: !scr "teletype games"
txt_presents:!scr "presents"
txt_vs:      !scr "vs"
txt_story:   !scr "story"
txt_st0:     !scr "based on a true story"
txt_st1:     !scr "a wild rabbit attacked a"
txt_st2:     !scr "scooter rider near budapest."
txt_st3:     !scr "the rabbit jumped straight"
txt_st4:     !scr "into the rider's face."
txt_st5:     !scr "rabbits can jump 5 meters"
txt_st6:     !scr "high and run at 75 km/h."
txt_st7:     !scr "the rabbit ran away unhurt."
txt_st8:     !scr "the rider crashed hard."
txt_st9:     !scr "this game tells their story."
txt_over:    !scr "game over"
txt_return:  !scr "fire = return"
txt_blank:   !fill 19, $20

washtbl:                 ; gold glow ramp (16 entries, cyclic)
    !byte $09, $02, $08, $0a, $07, $07, $01, $01
    !byte $01, $01, $07, $07, $0a, $08, $02, $09

; ---- shared variables ----
framectr:  !byte 0       ; frame counter, incremented by the main loop
washphase: !byte 0       ; gold wash offset on the intro letters
bg_top:    !byte COL_SKY ; background color above / below the
bg_bot:    !byte COL_GRASS   ; horizon raster split
seed:      !byte $a7     ; rand8 LFSR state
fheld:     !byte 0       ; fire/space edge detection state
joyb:      !byte 0       ; player 1 input bits from read_joy
joyb2:     !byte 0       ; player 2 input bits from read_joy2
mp_mode:   !byte 0       ; 0 = single player, 1 = multiplayer
k12held:   !byte 0       ; menu '1'/'2' key edge detection state
en_sh:     !byte 0       ; per-frame sprite register shadows
msb_sh:    !byte 0
xex_sh:    !byte 0
yex_sh:    !byte 0
prow:      !byte 0       ; print_text: row, column, color, length
pcol:      !byte 0
pcolor:    !byte 0
plen:      !byte 0
bigrow:    !byte 0       ; draw_big: row, column, color, length
bigcol:    !byte 0
bigcolor:  !byte 0
biglen:    !byte 0
bigi:      !byte 0       ; draw_big internals
glyphbase: !byte 0
charx:     !byte 0
rowidx:    !byte 0
bitcnt:    !byte 0
curbits:   !byte 0
drtmp:     !byte 0       ; draw_road internals
drleft:    !byte 0
ttidx:     !byte 0       ; draw_trees internals
trow:      !byte 0
tcol:      !byte 0
rslot:     !byte 0       ; rab_pos internals
rt:        !byte 0
rlane:     !byte 0
rhop:      !byte 0
rfrm:      !byte 0
rexp:      !byte 0
rptr:      !byte 0
ranchor:   !byte 0
roff:      !byte 0
rxlo:      !byte 0
rxhi:      !byte 0
ry:        !byte 0
rtmp:      !byte 0
rtmp2:     !byte 0
