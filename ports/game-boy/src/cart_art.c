/* GB/GBC MBC5 bank 2: startup-only tile payload and loader. */
#pragma bank 2
#include <gb/gb.h>
#include "art.h"

/* GBDK banked trampoline restores the caller's bank. LCD is off and the
 * serial ISR is not installed during this sole call; no SRAM access here. */
void load_cart_art(void) BANKED {
    set_bkg_data(0, 132, bg_art);
    set_sprite_data(0, 55, sprite_art);
}
