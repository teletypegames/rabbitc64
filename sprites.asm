; -----------------------------------------------------------
; sprites.asm - the sprite art: indexed .aseprite files in
; assets_src/, exported by WarpEngine Paint into gfx/*.asm;
; the rabbits are hires silhouettes, the scooter is
; multicolor (12 double-wide pixels a row, legend below)
; -----------------------------------------------------------

!align 63, 0

spr_data:
SPRP_SCOOT = spr_data DIV 64     ; sprite pointer of the scooter
SPRP_SMALL = SPRP_SCOOT + 1      ; 4 far rabbit frames
SPRP_BIG   = SPRP_SCOOT + 5      ; 4 near rabbit frames

; ---- rabbit on a scooter, seen from behind; multicolor, so
; each row is 12 double-wide pixels as 2-bit pairs:
;   .. transparent   .# white fur (SPR_MC1)
;   #. red scooter + jersey (sprite color)
;   ## dark grey chrome: bar, fork, wheel (SPR_MC2)
; layout: ears / head / arms to the bar / hands + jersey /
; legs / deck / fork / rear wheel ----
!source "gfx/spr_scooter.asm"

; ---- far rabbit, four hop frames: it faces the player, so
; two upright ears over a round body (art hugs the bottom row):
; standing, crouching flat, airborne, landing ----
!source "gfx/spr_small.asm"

; ---- near rabbit, seen from the front: long ears, eye and
; nose holes punched into the silhouette; hop cycle is
; stand -> crouch -> jump -> land ----
!source "gfx/spr_big.asm"
