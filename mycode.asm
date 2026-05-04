org 100h
jmp start

; Data 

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

segType         db 0,0,1,0,0,0,0,0
segPoints       dw 100,200,0,300,500,150,250,400

; Koordinatlar: satir (Y), sutun (X) ikilileri
pos_pts         db 6,40, 8,52, 12,58, 16,52, 18,40, 16,28, 12,22, 8,28
ring_pts        db 5,40, 6,46, 7,51, 8,55, 10,57, 12,59, 14,57, 16,55, 17,51, 18,46, 19,40, 18,34, 17,29, 16,25, 14,23, 12,21, 10,23, 8,25, 7,29, 6,34 ;yildizlarin konumu
inner_pts       db 7,40, 8,47, 10,52, 12,54, 14,52, 16,47, 17,40, 16,33, 14,28, 12,26, 10,28, 8,33
spoke_dat       db 10,40,'|', 11,40,'|', 13,40,'|', 14,40,'|';artilarin konumu
                db 12,34,'-', 12,35,'-', 12,44,'-', 12,45,'-'
                db 10,36,'\', 11,37,'\', 13,43,'\', 14,44,'\'
                db 10,44,'/', 11,43,'/', 13,37,'/', 14,36,'/', 0

bufNum          db '00000',0
currentRound    db 0
maxRounds       db 5
scoreTotal      dw 0 ;toplam skor
rotationOffset  db 0 
speedTicks      db 1
spinStep        db 1
speedScale      db 1 ;hiz ve donus adimlarini kontrol eden degiskenler

print_char_col:
    push ax
    push bx
    push cx
    push dx ;registerlarin mevcut degerlerini yigina kaydeder ki fonksiyon bitince eski degerler bozulmasin
    mov ah, 03h
    mov bh, 0
    int 10h ;BIOS kesmesi (int 10h)imlecin su anki konumunu okur ve DX registirina kaydeder
    mov ah, 09h ;ile yesil icin 0Ah kirmizi icin 0Ch
    mov cx, 1
    int 10h
    inc dl
    mov ah, 02h;imlec koordinatlari guncelleme
    int 10h
    pop dx
    pop cx
    pop bx
    pop ax;push ve pop kullanarak registerlari yigina atarak fonklarin birbirinin isleyisini bozmasi engellendi
    ret

print_z:
    push ax
    push si
pz_next:
    lodsb
    cmp al, 0
    je pz_done
    call print_char_col
    jmp pz_next
pz_done:
    pop si
    pop ax
    ret

set_cursor:;imlec konumlandirma
    push ax
    push bx
    mov ah, 02h
    mov bh, 0
    int 10h
    pop bx
    pop ax
    ret;satir sutun degerlerine gore BIOS kesmesi kullanarak o noktaya tasir

cls:
    mov ax, 0600h ;ekrani temizler
    mov bh, 07h
    xor cx, cx
    mov dx, 184Fh
    int 10h
    mov dx, 0;imleci basa konumlandirir ve doner
    call set_cursor
    ret

u16_to_5digits:
    push ax
    push bx
    push cx
    push dx
    push di;registerlari kaydeder
    lea di, bufNum+4
    mov cx, 5
    mov bx, 10;donguyu 5 kez calisacak sekilde ayarlar
u16_loop:
    xor dx, dx
    div bx
    add dl, '0'
    mov [di], dl
    dec di
    loop u16_loop
    pop di
    pop dx
    pop cx
    pop bx
    pop ax
    ret

print_num_buf:
    push ax
    push cx
    push si
    lea si, bufNum
    mov cx, 5
pnb_skip:
    mov al, [si]
    cmp al, '0'
    jne pnb_print; gereksiz 0 lari siler
    inc si
    loop pnb_skip
    mov al, '0'
    call print_char_col
    jmp pnb_done
pnb_print:
    lodsb
    call print_char_col
    loop pnb_print;0 olmayan ilk rakami bulduktan sonra butun sayiyi yazdirir
pnb_done:
    pop si
    pop cx
    pop ax
    ret

rand8:
    push dx
    xor ah, ah
    int 1Ah; sistem saatini okur ve dx e yazar
    mov al, dl
    xor al, dh
    pop dx
    ret

spin_delay:
    push ax
    push bx
    push dx
    push di
    mov al, [speedTicks]
    mov bx, 2
    cmp al, 1
    jne sd_2
    mov bx, 18
    jmp sd_w ;oyuncunun sectigi hizi okur,varsayilan bekleme suresini 2 tick olarak aciklar
sd_2:
    cmp al, 2
    jne sd_3
    mov bx, 12
    jmp sd_w
sd_3:
    cmp al, 3
    jne sd_w
    mov bx, 6
sd_w:
    xor ah, ah
    int 1Ah
    mov di, dx
sd_wait:
    xor ah, ah
    int 1Ah
    sub dx, di
    cmp dx, bx
    jb sd_wait
    pop di
    pop dx
    pop bx
    pop ax
    ret

draw_ring:
    lea si, ring_pts
    mov cx, 20
    mov bl, 0Eh
    mov al, '*'
    call draw_pts
    lea si, inner_pts ;0Eh(sari) renk kullanarak  yildizlari cizer
    mov cx, 12
    mov bl, 07h
    mov al, '+' ;07h(acik gri) renkte artilari cizer
    call draw_pts
    ret

draw_pts:
dp_loop:
    push ax
    lodsb
    mov dh, al
    lodsb
    mov dl, al        ;Verilen listeden iki sayi okur ve DH, DL registerlarina atar
    call set_cursor
    pop ax
    call print_char_col
    loop dp_loop
    ret                ;o konuma gidip belirtilen karakteri çcizer

draw_spokes:
    lea si, spoke_dat
    mov bl, 08h
dsp_loop:
    lodsb
    or al, al
    jz dsp_done
    mov dh, al
    lodsb
    mov dl, al
    call set_cursor
    lodsb
    call print_char_col
    jmp dsp_loop
dsp_done:
    ret

draw_ui:
    call cls
    mov bl, 0Fh ;ekrani temizler ve metin rengini beyaz (0Fh) yapar.
    mov dx, 0016h
    call set_cursor
    lea si, titleStr;İmleci belirtilen konumuna getirir ve basligi yazar diger tum satirlar icin aynisini yapar
    call print_z
    mov dx, 0102h
    call set_cursor
    lea si, rule1Str
    call print_z
    mov dx, 0202h
    call set_cursor
    lea si, rule2Str
    call print_z
    mov dx, 0302h
    call set_cursor
    lea si, rule3Str
    call print_z
    mov dx, 0402h
    call set_cursor
    lea si, rule4Str
    call print_z
    mov dx, 0528h
    call set_cursor
    mov al, '^'
    mov bl, 0Eh
    call print_char_col

    mov dx, 0C26h
    call set_cursor
    mov bl, 0Fh
    mov al, 'C'
    call print_char_col
    mov al, 'A'
    call print_char_col
    mov al, 'R'
    call print_char_col
    mov al, 'K'
    call print_char_col

    call draw_spokes
    call draw_ring

    mov dx, 1502h
    call set_cursor
    lea si, roundStr
    call print_z
    mov dx, 1514h
    call set_cursor
    lea si, speedStr
    call print_z
    mov dx, 1522h
    call set_cursor
    lea si, scoreStr
    call print_z
    mov dx, 1702h
    call set_cursor
    lea si, msgSpinStr
    call print_z
    ret

print_segment_label:
    push ax
    push bx
    push cx
    push si
    xor ah, ah
    mov si, ax
    mov bl, [segType+si];Şu an hangi dilime baktigimiz ogrenir ve o dilimin tipini okur
    cmp bl, 1
    jne psl_pts; iflas degilse puan yazma yerine atlar
    mov bl, 0Ch
    mov al, 'I'
    call print_char_col
    mov al, 'F'
    call print_char_col
    mov al, 'L'
    call print_char_col
    jmp psl_done ;iflassa islemi bitirir
psl_pts:
    shl si, 1
    mov ax, [segPoints+si]  ;puan dizisinden deger okumak icin indexi 2 ile çcarpar
    call u16_to_5digits
    lea si, bufNum+2
    mov cx, 3
    mov bl, 0Ah
psl_loop:
    lodsb
    call print_char_col
    loop psl_loop
psl_done:
    pop si
    pop cx
    pop bx
    pop ax
    ret

draw_wheel:
    lea si, pos_pts
    mov cx, 8
    xor di, di
dw_loop:
    lodsb
    mov dh, al
    lodsb
    mov dl, al
    call set_cursor
    mov ax, di               ;cizim noktasi sirasi(0,1,2,3..,7)
    add al, [rotationOffset] ;donus offseti asil indexin ustune eklenir
    and al, 07h              ;mod 8 islemi yapilarak hata vermesi engellenir
    call print_segment_label
    inc di
    loop dw_loop

    mov dx, 1508h
    call set_cursor
    mov al, [currentRound]
    xor ah, ah
    mov bl, 0Fh
    call u16_to_5digits
    call print_num_buf

    mov dx, 1519h
    call set_cursor
    mov al, [speedTicks]
    xor ah, ah
    mov bl, 0Fh
    call u16_to_5digits
    call print_num_buf

    mov dx, 1528h
    call set_cursor
    mov ax, [scoreTotal]
    mov bl, 0Eh
    call u16_to_5digits
    call print_num_buf
    ret

play_round:
pr_get_speed:
    mov dx, 1602h
    call set_cursor
    mov bl, 0Fh
    lea si, speedAskStr
    call print_z        ;kullanicidan tusa basmasini bekleyip basilan tuslara gore hiz belirleme,oyunu durdurma
    xor ah, ah
    int 16h             ; ve oyundan cikma eylemlerini yapma
    cmp al, 27
    je pr_exit
    cmp al, '1'
    jb pr_get_speed
    cmp al, '4'
    ja pr_get_speed
    sub al, '0'
    mov [speedTicks], al
    call rand8
    and al, 07h
    mov [rotationOffset], al  

pr_spin:
    call draw_wheel
    call spin_delay
    mov ah, 06h
    mov dl, 0FFh
    int 21h
    jz pr_cont   ;tusa basilma kontrolu yapar
    cmp al, 27
    je pr_exit
    cmp al, ' '
    je pr_stop
pr_cont:
    mov al, [rotationOffset]
    inc al
    and al, 07h                ;cark her dondugunde offset 1 arttirilir ve sayilar kayard
    mov [rotationOffset], al
    jmp pr_spin

pr_stop:
    mov al, [rotationOffset]
    and al, 07h;div yerine bitwise maskeleme (mod 8) islemi
    xor ah, ah
    mov si, ax
    mov bl, [segType+si]
    cmp bl, 1
    jne pr_win

    mov word ptr [scoreTotal], 0
    mov dx, 1602h                 ;cark durdugunda en tepedeki sayiyi okur
    call set_cursor
    lea si, msgBankruptStr
    mov bl, 0Ch
    call print_z
    jmp pr_wait

pr_win:
    shl si, 1
    mov ax, [segPoints+si]
    add [scoreTotal], ax
    push ax
    mov dx, 1602h
    call set_cursor
    lea si, msgWinStr
    mov bl, 0Ah
    call print_z
    pop ax
    mov bl, 0Ah
    call u16_to_5digits
    call print_num_buf

pr_wait:
    xor ah, ah
    int 16h
    cmp al, 27
    je pr_exit
    mov al, 0
    ret
pr_exit:
    mov al, 1
    ret

start:
    mov ax, cs
    mov ds, ax
    mov es, ax
    call draw_ui ;arayuzu cizer baslamak icin komut bekler
    mov dx, 0602h
    call set_cursor
    lea si, pressStr
    mov bl, 0Fh
    call print_z
    xor ah, ah
    int 16h
    mov byte ptr [currentRound], 1

g_loop:
    call draw_ui
    call play_round
    cmp al, 1
    je g_end
    mov al, [currentRound]
    inc al
    mov [currentRound], al
    cmp al, [maxRounds]
    jbe g_loop

g_end:
    call cls
    mov dx, 0A16h
    call set_cursor
    lea si, msgEndStr
    mov bl, 0Fh
    call print_z
    mov dx, 0C16h
    call set_cursor
    lea si, scoreStr
    mov bl, 0Fh
    call print_z
    mov ax, [scoreTotal]
    mov bl, 0Eh
    call u16_to_5digits
    call print_num_buf
    xor ah, ah  ;sonucu yazar 
    int 16h
    mov ax, 4C00h
    int 21h
