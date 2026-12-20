A lightweight x86 real-mode bootloader and interactive CLI (0xB8000 VGA text buffer), with a light-green boot banner (0x0A) and black-and-white CLI (0x07).
nasm -f bin boot_mbr.asm -o boot_mbr.bin
nasm -f bin cli_stage2.asm -o cli_stage2.bin
cat boot_mbr.bin cli_stage2.bin > behalaos.img
qemu-system-x86_64 -drive file=behalaos.img,format=raw,if=ide -no-reboot
- help — list commands
- clear — clear VGA screen and reset cursor
- about — show OS info

- cd — placeholder message
- echo <txt> — print text
