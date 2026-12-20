org 0x7C00
bits 16

start:
    cli
    xor ax, ax
    mov ds, ax
    mov es, ax
    mov ss, ax
    mov sp, 0x7C00
    mov [boot_drive], dl
    sti

    ; Set 80x25 text mode (clears screen and resets cursor)
    mov ax, 0x0003
    int 0x10

    ; Reset disk controller before reading
    xor ah, ah
    mov dl, [boot_drive]
    int 0x13

    ; Load 2 sectors (sectors 2..3) -> 0000:7E00, with 1 retry
    mov si, 1
.read_try:
    mov ah, 0x02            ; BIOS read sectors
    mov al, 2               ; 2 sectors (1024 bytes)
    mov ch, 0               ; cylinder 0
    mov cl, 2               ; start at sector 2 (1-based)
    mov dh, 0               ; head 0
    mov dl, [boot_drive]
    mov bx, 0x7E00          ; ES:BX = 0000:7E00
    int 0x13
    jnc .jump_stage2

    dec si
    js disk_err
    xor ah, ah
    mov dl, [boot_drive]
    int 0x13
    jmp .read_try

.jump_stage2:
    jmp 0x0000:0x7E00

disk_err:
    mov ax, 0xB800
    mov es, ax
    mov word [es:0], 0x0C45 ; red 'E' at top-left
    cli
    hlt
    jmp $

boot_drive db 0
times 510 - ($ - $$) db 0
dw 0xAA55
