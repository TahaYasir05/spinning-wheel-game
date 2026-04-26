org 100h

jmp start

; -----------------------------
; Data
; -----------------------------
titleStr        db '=== DONEN CARK OYUNU ===',0
rule1Str        db 'Kural: Her tur cark hizini oyuncu belirler (1-4).',0
rule2Str        db 'Kural: Carkta puan dilimleri + en az 1 IFLAS vardir.',0
rule3Str        db 'Kural: SPACE ile carki durdur.',0
rule4Str        db 'Cikis: ESC',0
pressStr        db 'Baslamak icin bir tusa basin...',0
roundStr        db 'Tur: ',0
scoreStr        db 'Skor: ',0
speedStr        db 'Hiz: ',0
msgSpinStr      db 'SPACE ile durdur!',0
msgBankruptStr  db 'IFLAS! Skor sifirlandi.',0
msgWinStr       db 'Kazanilan puan: +',0
msgEndStr       db 'Oyun bitti. Cikmak icin bir tusa bas.',0
speedAskStr     db 'Hiz sec (1-4): ',0

; 8 dilimlik cark (en az bir IFLAS var)
; index: 0..7
; 0->100, 1->200, 2->IFLAS, 3->300, 4->500, 5->150, 6->250, 7->400
segType         db 0,0,1,0,0,0,0,0     ; 0=puan, 1=iflas
segPoints       dw 100,200,0,300,500,150,250,400

; Daire etrafindaki 8 nokta (row,col)
; sira: N, NE, E, SE, S, SW, W, NW
posRow          db  6,  8, 12, 16, 18, 16, 12,  8
posCol          db 40, 52, 58, 52, 40, 28, 22, 28

; carkin yuvarlak gorunmesi icin halka noktalar
ringRow         db  5,  6,  7,  8, 10, 12, 14, 16, 17, 18, 19, 18, 17, 16, 14, 12, 10,  8,  7,  6
ringCol         db 40, 46, 51, 55, 57, 59, 57, 55, 51, 46, 40, 34, 29, 25, 23, 21, 23, 25, 29, 34
innerRow        db  7,  8, 10, 12, 14, 16, 17, 16, 14, 12, 10,  8
innerCol        db 40, 47, 52, 54, 52, 47, 40, 33, 28, 26, 28, 33

bufNum          db '00000',0

currentRound    db 0
maxRounds       db 5
scoreTotal      dw 0
rotationOffset  db 0
speedTicks      db 1
spinStep        db 1
speedScale      db 1

; -----------------------------
; Renkli Karakter Basma Motoru
; AL = Karakter, BL = Renk Kodu
; -----------------------------
print_char_col:
    push ax
    push bx
    push cx
    push dx

    mov ah, 03h
    mov bh, 0
    int 10h         

    mov ah, 09h
    mov bh, 0
    mov cx, 1       
    int 10h

    inc dl
    mov ah, 02h
    mov bh, 0
    int 10h

    pop dx
    pop cx
    pop bx
    pop ax
    ret

; -----------------------------
; DS:SI konumunda sifirla sonlandirilmis dizeyi BL'de renkli olarak yazdirma
; -----------------------------
print_z:
    push ax
    push si
print_z_next:
    lodsb
    cmp al,0
    je print_z_done
    call print_char_col
    jmp print_z_next
print_z_done:
    pop si
    pop ax
    ret

; -----------------------------
; imleci satir=DH sutun=DL olarak ayarlama
; -----------------------------
set_cursor:
    push ax
    push bx
    mov ah,02h
    mov bh,0
    int 10h
    pop bx
    pop ax
    ret

; -----------------------------
; Utility: clear text mode screen
; -----------------------------
cls:
    push ax
    push bx
    push cx
    push dx
    mov ax,0600h
    mov bh,07h
    mov cx,0000h
    mov dx,184Fh
    int 10h
    mov dh,0
    mov dl,0
    call set_cursor
    pop dx
    pop cx
    pop bx
    pop ax
    ret

; -----------------------------
; AX isaretsiz sayiyi 5 basamakli olarak yazdir
; bufNum adresindeki arabellekten çcikti al    
; -----------------------------
u16_to_5digits:
    push ax
    push bx
    push cx
    push dx
    push di

    lea di, bufNum
    mov cx,5
    mov bx,10
    add di,4
u16_to_5digits_conv:
    xor dx,dx
    div bx
    add dl,'0'
    mov [di],dl
    dec di
    loop u16_to_5digits_conv

    pop di
    pop dx
    pop cx
    pop bx
    pop ax
    ret

; -----------------------------
; BL'de renkli 5 karakterlik sayiyi arabellege yazdirma
; -----------------------------
print_num_buf:
    push ax
    push cx
    push dx
    push si
    lea si, bufNum
    mov cx,5
print_num_buf_skip0:
    mov al,[si]
    cmp al,'0'
    jne print_num_buf_print_rest
    inc si
    loop print_num_buf_skip0
    mov al,'0'
    call print_char_col
    jmp print_num_buf_done
print_num_buf_print_rest:
print_num_buf_loop_print:
    lodsb
    call print_char_col
    loop print_num_buf_loop_print
print_num_buf_done:
    pop si
    pop dx
    pop cx
    pop ax
    ret

; -----------------------------
; zamanlayicidan rastgele 0-255 arasi degerler
; -----------------------------
rand8:
    push dx
    mov ah,00h
    int 1Ah         
    mov al,dl
    xor al,dh
    pop dx
    ret

; -----------------------------
; Engellemeyen tus okuma
; -----------------------------
read_key_nonblock:
    push dx
    mov ah,06h
    mov dl,0FFh
    int 21h
    pop dx
    ret

; -----------------------------
; Gecikme: Donanimsal BIOS Zamanlayicisi
; -----------------------------
spin_delay:
    push ax
    push bx
    push cx
    push dx
    push di         

    mov al, [speedTicks]
    cmp al, 1
    je speed_1
    cmp al, 2
    je speed_2
    cmp al, 3
    je speed_3
    
    mov bx, 2       
    jmp delay_start

speed_1:
    mov bx, 18       
    jmp delay_start
    
speed_2:
    mov bx, 12       
    jmp delay_start
    
speed_3:
    mov bx, 6       

delay_start:
    mov ah, 00h
    int 1Ah         
    mov di, dx      

delay_wait:
    mov ah, 00h
    int 1Ah         
    mov ax, dx      
    sub ax, di      
    cmp ax, bx      
    jb delay_wait   

    pop di
    pop dx
    pop cx
    pop bx
    pop ax
    ret

; -----------------------------
;cark çcizimi
; -----------------------------
draw_ring:
    push ax
    push bx
    push cx
    push dx
    push si

    mov cx,20
    xor si,si
draw_ring_loop:
    mov dh,[ringRow+si]
    mov dl,[ringCol+si]
    call set_cursor
    mov al,'*'
    mov bl,0Eh      ; Altin Sarisi Yildizlar
    call print_char_col
    inc si
    loop draw_ring_loop

    mov cx,12
    xor si,si
draw_inner_ring_loop:
    mov dh,[innerRow+si]
    mov dl,[innerCol+si]
    call set_cursor
    mov al,'+'
    mov bl,07h      ; Acik Gri Ic Halka
    call print_char_col
    inc si
    loop draw_inner_ring_loop

    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret

; -----------------------------
; caek cizimi devam
; -----------------------------
draw_spokes:
    push ax
    push bx
    push dx

    mov bl,08h      ; Koyu Gri Demirler

    mov dh,10
    mov dl,40
    call set_cursor
    mov al,'|'
    call print_char_col
    mov dh,11
    mov dl,40
    call set_cursor
    call print_char_col
    mov dh,13
    mov dl,40
    call set_cursor
    call print_char_col
    mov dh,14
    mov dl,40
    call set_cursor
    call print_char_col

    mov dh,12
    mov dl,34
    call set_cursor
    mov al,'-'
    call print_char_col
    mov dh,12
    mov dl,35
    call set_cursor
    call print_char_col
    mov dh,12
    mov dl,44
    call set_cursor
    call print_char_col
    mov dh,12
    mov dl,45
    call set_cursor
    call print_char_col

    mov dh,10
    mov dl,36
    call set_cursor
    mov al,'\'
    call print_char_col
    mov dh,11
    mov dl,37
    call set_cursor
    call print_char_col
    mov dh,13
    mov dl,43
    call set_cursor
    call print_char_col
    mov dh,14
    mov dl,44
    call set_cursor
    call print_char_col

    mov dh,10
    mov dl,44
    call set_cursor
    mov al,'/'
    call print_char_col
    mov dh,11
    mov dl,43
    call set_cursor
    call print_char_col
    mov dh,13
    mov dl,37
    call set_cursor
    call print_char_col
    mov dh,14
    mov dl,36
    call set_cursor
    call print_char_col

    pop dx
    pop bx
    pop ax
    ret

; -----------------------------
; Sabit kullanici arayuzu çcercevesi ve bilgi
; -----------------------------
draw_ui:
    call cls

    mov bl,0Fh     

    mov dh,0
    mov dl,22
    call set_cursor
    lea si,titleStr
    call print_z

    mov dh,1
    mov dl,2
    call set_cursor
    lea si,rule1Str
    call print_z

    mov dh,2
    mov dl,2
    call set_cursor
    lea si,rule2Str
    call print_z

    mov dh,3
    mov dl,2
    call set_cursor
    lea si,rule3Str
    call print_z

    mov dh,4
    mov dl,2
    call set_cursor
    lea si,rule4Str
    call print_z

    ; pointer
    mov dh,5
    mov dl,40
    call set_cursor
    mov al,'^'
    mov bl,0Eh      ; Sari isaretci
    call print_char_col

    mov dh,12
    mov dl,38     
    call set_cursor
    mov bl,0Fh
    mov al,'C'
    call print_char_col
    mov al,'A'
    call print_char_col
    mov al,'R'
    call print_char_col
    mov al,'K'
    call print_char_col

   
    call draw_spokes
    call draw_ring

    ;tur/hiz/skor etiketleri
    mov bl,0Fh
    mov dh,21
    mov dl,2
    call set_cursor
    lea si,roundStr
    call print_z

    mov dh,21
    mov dl,20
    call set_cursor
    lea si,speedStr
    call print_z

    mov dh,21
    mov dl,34
    call set_cursor
    lea si,scoreStr
    call print_z

    mov dh,23
    mov dl,2
    call set_cursor
    lea si,msgSpinStr
    call print_z

    ret

; -----------------------------
; AL'de indekse gore tek bir segment etiketi 
; -----------------------------
print_segment_label:
    push ax
    push bx
    push cx
    push dx
    push si

    xor ah,ah
    mov si,ax
    mov bl,[segType+si]
    cmp bl,1
    jne print_segment_label_points

    mov bl,0Ch      ; Kirmizi IFLAS
    mov al,'I'
    call print_char_col
    mov al,'F'
    call print_char_col
    mov al,'L'
    call print_char_col
    jmp print_segment_label_done

print_segment_label_points:
    shl si,1
    mov ax,[segPoints+si]
    call u16_to_5digits
    lea si,bufNum+2
    mov cx,3
print_segment_label_p_loop:
    lodsb
    mov bl,0Ah      ; Yesil Puanlar
    call print_char_col
    loop print_segment_label_p_loop

print_segment_label_done:
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret

; -----------------------------
;Donme Ofsetine gore cark 
; -----------------------------
draw_wheel:
    push ax
    push bx
    push cx
    push dx
    push si

    mov cx,8
    xor si,si
draw_wheel_loop_positions:
    mov dh,[posRow+si]
    mov dl,[posCol+si]
    call set_cursor

    mov ax,si
    add al,[rotationOffset]
    and al,07h
    call print_segment_label

    inc si
    loop draw_wheel_loop_positions

    ; update info values
    mov dh,21
    mov dl,8
    call set_cursor
    xor ah,ah
    mov al,[currentRound]
    mov bl,0Fh      ; Tur Beyaz
    call u16_to_5digits
    call print_num_buf

    mov dh,21
    mov dl,25
    call set_cursor
    xor ah,ah
    mov al,[speedTicks]
    mov bl,0Fh      ; Hiz Beyaz
    call u16_to_5digits
    call print_num_buf

    mov dh,21
    mov dl,40
    call set_cursor
    mov ax,[scoreTotal]
    mov bl,0Eh      ; Sari Toplam Skor
    call u16_to_5digits
    call print_num_buf

    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret

; -----------------------------
; AL'de inis segmenti indeksini dondurme
; -----------------------------
get_landed_index:
    mov al,[rotationOffset]
    and al,07h
    ret

; -----------------------------
; birinci round
; -----------------------------
play_round:
    push ax
    push bx
    push dx
    push si

play_round_get_speed:
    mov dh,22
    mov dl,2
    call set_cursor
    lea si,speedAskStr
    mov bl,0Fh
    call print_z

    mov ah,00h
    int 16h
    cmp al,27
    je play_round_exit_now
    cmp al,'1'
    jb play_round_get_speed
    cmp al,'4'
    ja play_round_get_speed
    sub al,'0'
    mov [speedTicks],al
    mov byte ptr [spinStep],1

    call rand8
    and al,07h
    mov [rotationOffset],al

play_round_spin_loop:
    call draw_wheel
    call spin_delay

    call read_key_nonblock
    jz play_round_continue_spin

    cmp al,27         ; ESC
    je play_round_exit_now
    cmp al,' '        ; SPACE
    je play_round_stop_spin
    jmp play_round_continue_spin

play_round_continue_spin:
    mov cl,[speedScale]
play_round_fast_step_loop:
    mov al,[rotationOffset]
    add al,[spinStep]
    and al,07h
    mov [rotationOffset],al
    dec cl
    jnz play_round_fast_step_loop
    jmp play_round_spin_loop

play_round_stop_spin:
    call get_landed_index
    xor ah,ah
    mov si,ax
    mov bl,[segType+si]
    cmp bl,1
    jne play_round_add_points

    mov word ptr [scoreTotal],0
    mov dh,22
    mov dl,2
    call set_cursor
    lea si,msgBankruptStr
    mov bl,0Ch      ; Kirmizi Uyari
    call print_z
    jmp play_round_round_wait

play_round_add_points:
    shl si,1
    mov ax,[segPoints+si]   ; Puani AX'e al
    add [scoreTotal],ax     ; Toplama ekle
    push ax                 ; Puani yedege al (koru)

    mov dh,22
    mov dl,2
    call set_cursor
    lea si,msgWinStr
    mov bl,0Ah              ; Yaziyi yesil yap
    call print_z

    pop ax                  ; Puani (AX) geri cagir
    mov bl,0Ah              ; Puan da yesil olsun
    call u16_to_5digits
    call print_num_buf

play_round_round_wait:
    mov ah,00h
    int 16h
    cmp al,27
    je play_round_exit_now
    mov al,0
    jmp play_round_done

play_round_exit_now:
    mov al,1

play_round_done:
    pop si
    pop dx
    pop bx
    pop ax
    ret

; -----------------------------
; Program baslangici
; -----------------------------
start:
    mov ax,cs
    mov ds,ax
    mov es,ax

    call draw_ui
    mov dh,6
    mov dl,2
    call set_cursor
    lea si,pressStr
    mov bl,0Fh
    call print_z
    mov ah,00h
    int 16h

    mov byte ptr [currentRound],1

game_loop:
    call draw_ui
    call play_round
    cmp al,1
    je game_end

    mov al,[currentRound]
    inc al
    mov [currentRound],al
    cmp al,[maxRounds]
    jbe game_loop

game_end:
    call cls
    mov dh,10
    mov dl,22
    call set_cursor
    lea si,msgEndStr
    mov bl,0Fh
    call print_z

    mov dh,12
    mov dl,22
    call set_cursor
    lea si,scoreStr
    mov bl,0Fh
    call print_z
    mov ax,[scoreTotal]
    mov bl,0Eh
    call u16_to_5digits
    call print_num_buf

    mov ah,00h
    int 16h

    mov ax,4C00h
    int 21h