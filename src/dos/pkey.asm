; PKEY.COM - tiny DOS TSR: the P key pauses and resumes Aldo's Adventure.
; Press P to freeze the game; press P (or any key) again to carry on.
;
; The game installs its own keyboard handler (INT 9) through DOS and never
; passes keys on, so this TSR watches DOS "set vector" calls: when the game
; installs its handler, PKEY stays in front of it and hands it every key
; except P.
;
; While paused, interrupts stay off (so the game and its clock are frozen)
; and PKEY reads the keyboard controller directly until a key is pressed and
; released again. That doesn't depend on how an emulator delivers nested
; keyboard interrupts, which differs between DOSBox versions.
;
; Build: nasm -f bin -o PKEY.COM pkey.asm

        org 100h
start:  jmp install

old9    dd 0                    ; INT 9 before we loaded (BIOS)
next9   dd 0                    ; handler we pass keys to (the game's)
old21   dd 0

int9:   push ax
        in al, 60h
        cmp al, 19h             ; P pressed?
        je .pause
        pop ax
        jmp far [cs:next9]

.pause: push cx
        mov al, 20h             ; acknowledge this interrupt
        out 20h, al
        xor cx, cx              ; cl: a key release seen; ch: resume key down
.poll:  in al, 64h              ; keyboard controller status
        test al, 1              ; byte waiting?
        jz .poll
        test al, 20h            ; from the mouse port? read it and ignore it
        in al, 60h
        jnz .poll
        cmp al, 0E0h            ; prefixes and controller replies: ignore
        jae .poll
        test al, 80h
        jnz .release
        cmp cl, 0               ; a key press counts only after P was let go
        je .poll
        mov ch, 1
        jmp .poll
.release:
        mov cl, 1
        cmp ch, 0
        je .poll                ; P's own release: keep waiting
        pop cx                  ; resume key pressed and released: carry on
        pop ax
        iret

int21:  cmp ax, 2509h           ; set INT 9 vector
        je .set9
        cmp ax, 3509h           ; get INT 9 vector
        je .get9
        jmp far [cs:old21]
.set9:  push ax                 ; DS:DX = new handler
        push bx
        mov ax, ds
        mov bx, cs
        cmp ax, bx              ; is it us being put back (game exiting)?
        jne .store
        cmp dx, int9
        jne .store
        mov ax, [cs:old9]       ; then pass keys to the BIOS again
        mov [cs:next9], ax
        mov ax, [cs:old9+2]
        mov [cs:next9+2], ax
        jmp .done
.store: mov [cs:next9], dx
        mov [cs:next9+2], ds
.done:  pop bx
        pop ax
        iret
.get9:  les bx, [cs:old9]       ; callers that chain go straight to the BIOS
        iret

install:
        mov ax, 3509h           ; save the current INT 9 vector
        int 21h
        mov [old9], bx
        mov [old9+2], es
        mov [next9], bx
        mov [next9+2], es
        mov ax, 3521h           ; and INT 21h
        int 21h
        mov [old21], bx
        mov [old21+2], es
        mov dx, int9            ; install ours
        mov ax, 2509h
        int 21h
        mov dx, int21
        mov ax, 2521h
        int 21h
        mov es, [2Ch]           ; release our copy of the environment
        mov ah, 49h
        int 21h
        mov dx, install + 15    ; stay resident up to 'install'
        mov cl, 4
        shr dx, cl
        mov ax, 3100h
        int 21h
