; -----------------------------------------------------------
; intro.asm - boot screen in the spirit of the c64-demo:
; giant TTG letters built from 8x8 bitmaps with a gold color
; wash running down them, TELETYPE GAMES / PRESENTS below;
; advances to the menu after a few seconds or on fire
; -----------------------------------------------------------

INTRO_LROW = 3           ; top cell row of the giant letters
INTRO_TIME = 250         ; frames before it advances on its own

TTG_INTRO_INK      = YELLOW
TTG_INTRO_PRESENTS = LGREY
TTG_INTRO_WASH     = washtbl
TTG_INTRO_PRE      = 1
!macro ttg_intro_pre {
    lda #BLACK           ; the intro plays on a black screen
    sta bg_top
    sta bg_bot
    lda #0
    sta SPR_EN
}
!macro ttg_intro_next {
    jmp menu_init
}

!source "lib/acmelib/ttg/screens/intro.asm"

; ---- 8x8 letter bitmaps (assets_src/*.aseprite, exported by WarpEngine Paint) ----
!source "gfx/glyph_t.asm"
!source "gfx/glyph_g.asm"

; ---- intro variables ----
introt:    !byte 0       ; frames left before auto-advancing
g8row:     !byte 0       ; glyph renderer / wash internals
g8col:     !byte 0
