/* Five-bit RGB theme for the color handhelds, ignored by grayscale models. */
#define RGB5(r,g,b) ((r)|((g)<<5)|((b)<<10))
static const uint16_t sky_color[4][4]={
 {RGB5(1,3,7),RGB5(7,13,20),RGB5(14,23,30),RGB5(29,31,31)},
 {RGB5(3,2,8),RGB5(12,7,18),RGB5(22,15,26),RGB5(31,29,31)},
 {RGB5(5,2,3),RGB5(16,8,7),RGB5(27,17,9),RGB5(31,30,22)},
 {RGB5(1,5,5),RGB5(5,13,12),RGB5(12,24,20),RGB5(29,31,27)}
};
static const uint16_t object_color[2][4]={
 {0,RGB5(9,4,11),RGB5(28,11,9),RGB5(31,25,14)},
 {0,RGB5(5,12,18),RGB5(8,26,28),RGB5(26,31,31)}
};
static void tint(u8 theme){
#ifdef __GBA__
 gba_palette(sky_color[theme],object_color[0],object_color[1]);
#else
 if(_cpu==CGB_TYPE){
  set_bkg_palette(0,1,sky_color[theme]);
  set_sprite_palette(0,2,object_color[0]);
 }
#endif
}
