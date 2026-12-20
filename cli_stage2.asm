org 0x7E00
bits 16

BOOT_ATTR   equ 0x0A            ; light green on black (boot banner only)
CLI_ATTR    equ 0x07            ; light grey / black-and-white CLI text
BUF_MAX     equ 63
VGA_CELLS   equ 80 * 25
VGA_BYTES   equ VGA_CELLS * 2

cli_entry:
    xor ax, ax
    mov ds, ax
    mov es, ax

    ; Set 80x25 text mode and ensure hardware cursor is enabled
    mov ax, 0x0003
    int 0x10

    mov ax, 0xB800
    mov es, ax

    call clear_vga
    mov word [cursor], 0
    call sync_cursor

    ; Boot phase banner stays light green
    mov si, banner
    mov ah, BOOT_ATTR
    call print_str_attr
    call newline

main_loop:
    mov si, prompt
    call print_str
    call sync_cursor
    mov byte [cmd_len], 0

read_key:
    mov ah, 0x00                ; blocking BIOS keyboard read
    int 0x16

    cmp al, 0x0D                ; Enter
    je handle_enter

    cmp al, 0x08                ; Backspace
    je handle_backspace

    cmp al, 0x20                ; ignore non-printable
    jb read_key

    mov bl, [cmd_len]
    cmp bl, BUF_MAX
    jae read_key

    xor bh, bh
    mov [cmd_buf + bx], al
    inc byte [cmd_len]

    mov ah, CLI_ATTR
    call put_char
    call sync_cursor
    jmp read_key

handle_backspace:
    mov bl, [cmd_len]
    test bl, bl
    jz read_key
    dec byte [cmd_len]
    cmp word [cursor], 2
    jb read_key
    sub word [cursor], 2
    mov ax, (CLI_ATTR << 8) | ' '
    call put_raw
    call sync_cursor
    jmp read_key

handle_enter:
    mov bl, [cmd_len]
    xor bh, bh
    mov [cmd_buf + bx], 0
    call newline

    cmp byte [cmd_len], 0
    je main_loop

    ; Compare "help"
    mov si, cmd_buf
    mov di, cmd_help
    call streq
    je do_help

    ; Compare "clear"
    mov si, cmd_buf
    mov di, cmd_clear
    call streq
    je do_clear

    ; Compare "about"
    mov si, cmd_buf
    mov di, cmd_about
    call streq
    je do_about

    ; Compare "cd"
    mov si, cmd_buf
    mov di, cmd_cd
    call streq
    je do_cd

    ; Compare "echo " prefix
    mov si, cmd_buf
    mov di, cmd_echo_pfx
    mov cx, 5
    call strneq
    je do_echo

    mov si, msg_unknown
    call print_str
    call newline
    jmp main_loop

do_help:
    mov si, msg_help
    call print_str
    call newline
    jmp main_loop

do_clear:
    call clear_vga
    mov word [cursor], 0
    call sync_cursor
    jmp main_loop

do_about:
    mov si, msg_about
    call print_str
    call newline
    jmp main_loop

do_cd:
    mov si, msg_cd
    call print_str
    call newline
    jmp main_loop

do_echo:
    mov si, cmd_buf + 5
    call print_str
    call newline
    jmp main_loop

; --- VGA & Cursor Helpers ---
clear_vga:
    push ax
    push cx
    push di
    xor di, di
    mov cx, VGA_CELLS
    mov ax, (CLI_ATTR << 8) | ' '
.clr:
    mov [es:di], ax
    add di, 2
    loop .clr
    pop di
    pop cx
    pop ax
    ret

sync_cursor:
    push ax
    push bx
    push dx
    mov ax, [cursor]
    shr ax, 1                   ; byte offset -> character index (0..1999)
    mov bx, ax

    mov dx, 0x3D4
    mov al, 0x0F                ; cursor low byte
    out dx, al
    inc dx
    mov al, bl
    out dx, al

    dec dx
    mov al, 0x0E                ; cursor high byte
    out dx, al
    inc dx
    mov al, bh
    out dx, al

    pop dx
    pop bx
    pop ax
    ret

newline:
    push ax
    push bx
    push dx
    mov ax, [cursor]
    xor dx, dx
    mov bx, 160                 ; 80 cols * 2 bytes
    div bx
    inc ax
    mul bx
    cmp ax, VGA_BYTES
    jb .ok
    call clear_vga
    xor ax, ax
.ok:
    mov [cursor], ax
    call sync_cursor
    pop dx
    pop bx
    pop ax
    ret

print_str:
    mov ah, CLI_ATTR
print_str_attr:
    push ax
    push si
    push bx
    mov bh, ah                  ; preserve requested attribute
.loop:
    lodsb
    test al, al
    jz .done
    mov ah, bh
    call put_char
    jmp .loop
.done:
    call sync_cursor
    pop bx
    pop si
    pop ax
    ret

put_char:
    call put_raw
    add word [cursor], 2
    cmp word [cursor], VGA_BYTES
    jb .ok
    call clear_vga
    mov word [cursor], 0
.ok:
    ret

put_raw:
    push di
    mov di, [cursor]
    mov [es:di], ax
    pop di
    ret

streq:
    push si
    push di
    push ax
.cmp:
    mov al, [si]
    mov ah, [di]
    cmp al, ah
    jne .ne
    test al, al
    jz .eq
    inc si
    inc di
    jmp .cmp
.eq:
    pop ax
    pop di
    pop si
    cmp ax, ax                  ; ZF = 1
    ret
.ne:
    pop ax
    pop di
    pop si
    or al, 1                    ; ZF = 0
    ret

strneq:
    push si
    push di
    push cx
    push ax
.cmp:
    test cx, cx
    jz .eq
    mov al, [si]
    mov ah, [di]
    cmp al, ah
    jne .ne
    inc si
    inc di
    dec cx
    jmp .cmp
.eq:
    pop ax
    pop cx
    pop di
    pop si
    cmp ax, ax                  ; ZF = 1
    ret
.ne:
    pop ax
    pop cx
    pop di
    pop si
    or al, 1                    ; ZF = 0
    ret

cursor      dw 0
cmd_len     db 0
cmd_buf     times 64 db 0

banner      db "BehalaOS CLI v0.2", 0
prompt      db "behala> ", 0
cmd_help    db "help", 0
cmd_clear   db "clear", 0
cmd_about   db "about", 0
cmd_cd      db "cd", 0
cmd_echo_pfx db "echo ", 0

msg_help    db "Commands: help, clear, about, cd, echo <txt>", 0
msg_about   db "BehalaOS real-mode 0xB8000 CLI", 0
msg_cd      db "No filesystem yet (RAM/ROM stage2)", 0
msg_unknown db "Unknown command. Type 'help'.", 0

; Pad to a multiple of 512 bytes (matches boot_mbr.asm loading 2 sectors)
times ((($ - $$ + 511) / 512) * 512) - ($ - $$) db 0
