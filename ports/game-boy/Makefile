GBDK_HOME ?= $(CURDIR)/toolchain/gbdk
LCC = $(GBDK_HOME)/bin/lcc
all: Nightwake-GameBoy.gb
src/art.h: make_art.py
	python3 make_art.py
Nightwake-GameBoy.gb: src/game.c src/cart_art.c src/collect_bank.c src/art.h src/color.h src/link.h src/versus.h src/wingmates.h src/wing_link.h src/pilot_cards.h src/collect_cards.h src/collect_link.h items.h armory.h
	"$(LCC)" -I. -Wm-yo4 -Wm-yt0x1b -Wm-ya1 -Wm-yn"NIGHTWAKE" -Wl-m -Wl-j -Wl-b_HOME=0x0200 -Wl-b_CODE=0x0500 -o $@ src/game.c src/cart_art.c src/collect_bank.c
test: all
	python3 test_gb.py

# The monochrome ROM remains separate for authentic Pocket/Light palettes.
Nightwake-GameBoyColor.gbc: src/game.c src/cart_art.c src/collect_bank.c src/art.h src/color.h src/link.h src/versus.h src/wingmates.h src/wing_link.h src/pilot_cards.h src/collect_cards.h src/collect_link.h items.h armory.h
	"$(LCC)" -I. -Wm-yc -Wm-yo4 -Wm-yt0x1b -Wm-ya1 -Wm-yn"NIGHTWAKE" -Wl-m -Wl-j -Wl-b_HOME=0x0200 -Wl-b_CODE=0x0500 -o $@ src/game.c src/cart_art.c src/collect_bank.c

ARM_PREFIX ?= arm-none-eabi-
ARM_CC = $(ARM_PREFIX)gcc
ARM_FLAGS = -mcpu=arm7tdmi -mthumb -mthumb-interwork -O2 -ffreestanding -fno-builtin -fno-strict-aliasing -I. -Iadvance -D__GBA__
Nightwake-Advance.elf: src/game.c src/collect_bank.c src/art.h src/color.h src/versus.h src/wingmates.h src/wing_link.h src/pilot_cards.h src/collect_cards.h src/collect_link.h items.h armory.h advance/platform.c advance/platform.h advance/link.h advance/string.h advance/start.S advance/cart.ld
	"$(ARM_CC)" $(ARM_FLAGS) -nostdlib -T advance/cart.ld -Wl,-Map,Nightwake-Advance.map -o $@ advance/start.S advance/platform.c src/game.c src/collect_bank.c -lgcc
Nightwake-Advance.gba: Nightwake-Advance.elf advance/fix_header.py
	"$(ARM_PREFIX)objcopy" -O binary $< $@
	python3 advance/fix_header.py $@

family: Nightwake-GameBoy.gb Nightwake-GameBoyColor.gbc Nightwake-Advance.gba
