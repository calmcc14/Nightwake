#ifndef NIGHTWAKE_ADVANCE_H
#define NIGHTWAKE_ADVANCE_H
#include <stdint.h>
#include <stddef.h>
#define HW16(a) (*(volatile uint16_t*)(a))
#define HW8(a) (*(volatile uint8_t*)(a))
#define DISPCNT HW16(0x04000000)
#define VCOUNT HW16(0x04000006)
#define J_RIGHT 0x01
#define J_LEFT 0x02
#define J_UP 0x04
#define J_DOWN 0x08
#define J_A 0x10
#define J_B 0x20
#define J_SELECT 0x40
#define J_START 0x80
#define S_FLIPX 0x20
#define S_PALETTE 0x10
#define DISPLAY_OFF (DISPCNT=0x0080)
#define DISPLAY_ON (DISPCNT=0x1140)
#define SHOW_BKG ((void)0)
#define SHOW_SPRITES ((void)0)
#define SAVE_BASE 0x0e000000u
#define ENABLE_RAM ((void)0)
#define DISABLE_RAM ((void)0)
#define NR10_REG HW8(0x04000060)
#define NR11_REG HW8(0x04000062)
#define NR12_REG HW8(0x04000063)
#define NR13_REG HW8(0x04000064)
#define NR14_REG HW8(0x04000065)
#define NR21_REG HW8(0x04000068)
#define NR22_REG HW8(0x04000069)
#define NR23_REG HW8(0x0400006c)
#define NR24_REG HW8(0x0400006d)
#define NR50_REG HW8(0x04000080)
#define NR51_REG HW8(0x04000081)
#define NR52_REG HW8(0x04000084)
void wait_vbl_done(void);
uint8_t joypad(void);
void set_bkg_tiles(uint8_t x,uint8_t y,uint8_t w,uint8_t h,const uint8_t* src);
void set_bkg_data(uint8_t first,uint8_t count,const uint8_t* src);
void set_sprite_data(uint8_t first,uint8_t count,const uint8_t* src);
void set_sprite_tile(uint8_t i,uint8_t tile);
void set_sprite_prop(uint8_t i,uint8_t prop);
void move_sprite(uint8_t i,uint8_t x,uint8_t y);
void gba_palette(const uint16_t* bg,const uint16_t* obj0,const uint16_t* obj1);
extern uint16_t gba_frame;
#endif
