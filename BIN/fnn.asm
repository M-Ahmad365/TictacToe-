; ============================================================
; FILE    : tictactoe.asm
; PROJECT : CS-234 End-of-Semester Project
; DESC    : Tic-Tac-Toe with AI, ANSI colors, PC speaker sound
;
; ANSI COLOR CODES (work in DOSBox with ANSI.SYS):
;   ESC[0m   = reset
;   ESC[1;31m = bright red   (player X)
;   ESC[1;34m = bright blue  (CPU O)
;   ESC[1;33m = yellow       (title/draw)
;   ESC[1;36m = cyan         (borders)
;   ESC[1;32m = bright green (you win)
;   ESC[1;37m = white        (numbers/prompt)
;   ESC[31m  = red           (invalid)
;   ESC[2J   = clear screen
;   ESC[H    = cursor home
;
; SOUND: PC Speaker via 8253 timer + port 61h
;
; Compiles: masm tictactoe.asm;
;           link tictactoe.obj;
; ============================================================

.MODEL SMALL
.STACK 100h

.DATA

; ----------------------------------------------------------
; Board
; ----------------------------------------------------------
board       DB  9 DUP(0)

win_lines   DB  0,1,2,  3,4,5,  6,7,8
            DB  0,3,6,  1,4,7,  2,5,8
            DB  0,4,8,  2,4,6
WIN_COUNT   EQU 8

cell_a      DB  0
cell_b      DB  0
cell_c      DB  0
idx_a       DB  0
idx_b       DB  0
idx_c       DB  0

score_p     DB  0
score_c     DB  0

; Result codes
RES_PLAYER  EQU 1
RES_CPU     EQU 2
RES_DRAW    EQU 3

; ----------------------------------------------------------
; ANSI sequences — $ terminated for INT 21h AH=09h
; 1Bh = ESC character (written literally, MASM EQU in DB fails)
; ----------------------------------------------------------
ansi_reset  DB  1Bh,"[0m$"
ansi_cls    DB  1Bh,"[2J",1Bh,"[H$"
ansi_red    DB  1Bh,"[1;31m$"    ; bright red   = player X
ansi_blue   DB  1Bh,"[1;34m$"    ; bright blue  = CPU O
ansi_yellow DB  1Bh,"[1;33m$"    ; yellow       = title/draw
ansi_cyan   DB  1Bh,"[1;36m$"    ; cyan         = borders
ansi_green  DB  1Bh,"[1;32m$"    ; bright green = win
ansi_white  DB  1Bh,"[1;37m$"    ; white        = prompt/nums
ansi_dred   DB  1Bh,"[31m$"      ; dark red     = invalid/lose

; ----------------------------------------------------------
; Strings ($ terminated)
; ----------------------------------------------------------
msg_line    DB  "  +=================+",13,10,"$"
msg_title   DB  "  | TIC  TAC  TOE  |",13,10,"$"
msg_sub     DB  "  |   You  vs  CPU  |",13,10,"$"
msg_blank   DB  "  |                 |",13,10,"$"

msg_rowsep  DB  "  +-----+-----+-----+",13,10,"$"
msg_rowtop  DB  "  +=====+=====+=====+",13,10,"$"

msg_prompt  DB  13,10,"  Your move (1-9): $"
msg_invalid DB  13,10,"  Bad move! Try again (1-9): $"
msg_cpu     DB  13,10,"  CPU thinking...",13,10,"$"
msg_win_p   DB  13,10,"  *** YOU WIN! Amazing! ***",13,10,"$"
msg_win_c   DB  13,10,"  *** CPU WINS! Try again! ***",13,10,"$"
msg_draw    DB  13,10,"  *** DRAW! Good game! ***",13,10,"$"
msg_again   DB  13,10,"  Play again? (Y/N): $"
msg_bye     DB  13,10,"  GG! Thanks for playing!",13,10,13,10,"$"
msg_score   DB  13,10,"  Score  -->  X: $"
msg_score2  DB  "   O: $"
msg_newline DB  13,10,"$"

; Cell display: " X " / " O " / " N " per cell
; Built dynamically in DRAW_BOARD

.CODE

; ============================================================
; PRINT_STRING
; Purpose : Print $-terminated string via DOS
; Inputs  : DX = string offset
; Modified: AH
; ============================================================
PRINT_STRING PROC
    MOV  AH, 09h
    INT  21h
    RET
PRINT_STRING ENDP

; ============================================================
; PRINT_CHAR
; Purpose : Print single char via DOS
; Inputs  : DL = char
; Modified: AH
; ============================================================
PRINT_CHAR PROC
    MOV  AH, 02h
    INT  21h
    RET
PRINT_CHAR ENDP

; ============================================================
; PRINT_DIGIT
; Purpose : Print score digit 0-9
; Inputs  : AL = digit value
; Modified: AH, DL
; ============================================================
PRINT_DIGIT PROC
    MOV  DL, AL
    ADD  DL, '0'
    CALL PRINT_CHAR
    RET
PRINT_DIGIT ENDP

; ============================================================
; BEEP_TONE
; Purpose : Sound PC speaker at frequency for duration
; Inputs  : BX = 8253 frequency divisor
;           CX = outer duration count
; Modified: AX, BX, CX
; ============================================================
BEEP_TONE PROC
    PUSH AX
    PUSH BX
    PUSH CX

    ; Set timer channel 2, square wave
    MOV  AL, 0B6h
    OUT  43h, AL
    MOV  AL, BL
    OUT  42h, AL
    MOV  AL, BH
    OUT  42h, AL

    ; Speaker on
    IN   AL, 61h
    OR   AL, 03h
    OUT  61h, AL

bt_wait:
    PUSH CX
    MOV  CX, 0FFFFh
bt_inner:
    LOOP bt_inner
    POP  CX
    LOOP bt_wait

    ; Speaker off
    IN   AL, 61h
    AND  AL, 0FCh
    OUT  61h, AL

    POP  CX
    POP  BX
    POP  AX
    RET
BEEP_TONE ENDP

; ============================================================
; SND_MOVE  — short mid beep (player places)
; ============================================================
SND_MOVE PROC
    MOV  BX, 0A28h      ; ~500 Hz
    MOV  CX, 1
    CALL BEEP_TONE
    RET
SND_MOVE ENDP

; ============================================================
; SND_CPU   — lower beep (CPU places)
; ============================================================
SND_CPU PROC
    MOV  BX, 1450h      ; ~300 Hz
    MOV  CX, 1
    CALL BEEP_TONE
    RET
SND_CPU ENDP

; ============================================================
; SND_WIN   — 3 ascending victory tones
; ============================================================
SND_WIN PROC
    MOV  BX, 0A28h
    MOV  CX, 2
    CALL BEEP_TONE
    MOV  BX, 0714h
    MOV  CX, 2
    CALL BEEP_TONE
    MOV  BX, 050Ah
    MOV  CX, 3
    CALL BEEP_TONE
    RET
SND_WIN ENDP

; ============================================================
; SND_LOSE  — 3 descending sad tones
; ============================================================
SND_LOSE PROC
    MOV  BX, 050Ah
    MOV  CX, 2
    CALL BEEP_TONE
    MOV  BX, 0A28h
    MOV  CX, 2
    CALL BEEP_TONE
    MOV  BX, 1C20h
    MOV  CX, 3
    CALL BEEP_TONE
    RET
SND_LOSE ENDP

; ============================================================
; SND_DRAW  — two flat tones
; ============================================================
SND_DRAW PROC
    MOV  BX, 0E10h
    MOV  CX, 2
    CALL BEEP_TONE
    MOV  BX, 0E10h
    MOV  CX, 2
    CALL BEEP_TONE
    RET
SND_DRAW ENDP

; ============================================================
; SND_INVALID — low buzz
; ============================================================
SND_INVALID PROC
    MOV  BX, 2800h
    MOV  CX, 1
    CALL BEEP_TONE
    RET
SND_INVALID ENDP

; ============================================================
; DRAW_TITLE
; Purpose : Print colored title banner
; ============================================================
DRAW_TITLE PROC
    PUSH DX

    LEA  DX, ansi_cyan
    CALL PRINT_STRING
    LEA  DX, msg_line
    CALL PRINT_STRING

    LEA  DX, ansi_yellow
    CALL PRINT_STRING
    LEA  DX, msg_title
    CALL PRINT_STRING

    LEA  DX, ansi_white
    CALL PRINT_STRING
    LEA  DX, msg_sub
    CALL PRINT_STRING

    LEA  DX, ansi_cyan
    CALL PRINT_STRING
    LEA  DX, msg_line
    CALL PRINT_STRING

    POP  DX
    RET
DRAW_TITLE ENDP

; ============================================================
; DRAW_SCORE
; Purpose : Print "Score  -->  X: N   O: N"
; ============================================================
DRAW_SCORE PROC
    PUSH AX
    PUSH DX

    LEA  DX, ansi_white
    CALL PRINT_STRING
    LEA  DX, msg_score
    CALL PRINT_STRING

    LEA  DX, ansi_red
    CALL PRINT_STRING
    MOV  AL, score_p
    CALL PRINT_DIGIT

    LEA  DX, ansi_white
    CALL PRINT_STRING
    LEA  DX, msg_score2
    CALL PRINT_STRING

    LEA  DX, ansi_blue
    CALL PRINT_STRING
    MOV  AL, score_c
    CALL PRINT_DIGIT

    LEA  DX, ansi_reset
    CALL PRINT_STRING
    LEA  DX, msg_newline
    CALL PRINT_STRING

    POP  DX
    POP  AX
    RET
DRAW_SCORE ENDP

; ============================================================
; DRAW_BOARD
; Purpose : Print the 3x3 board with colors
;
;   Top:    "  +=====+=====+=====+"
;   Row:    "  |  X  |  3  |  O  |"
;   Sep:    "  +-----+-----+-----+"
;   Bot:    "  +=====+=====+=====+"
; ============================================================
DRAW_BOARD PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI

    LEA  DX, msg_newline
    CALL PRINT_STRING

    ; Top border
    LEA  DX, ansi_cyan
    CALL PRINT_STRING
    LEA  DX, msg_rowtop
    CALL PRINT_STRING

    MOV  SI, 0
    MOV  CX, 3          ; 3 rows

db_row:
    ; Left margin + pipe
    LEA  DX, ansi_cyan
    CALL PRINT_STRING
    MOV  DL, ' '
    CALL PRINT_CHAR
    CALL PRINT_CHAR
    MOV  DL, '|'
    CALL PRINT_CHAR

    ; 3 cells
    MOV  BX, 3

db_cell:
    ; space before char
    LEA  DX, ansi_cyan
    CALL PRINT_STRING
    MOV  DL, ' '
    CALL PRINT_CHAR
    CALL PRINT_CHAR

    MOV  AL, board[SI]
    CMP  AL, 0
    JE   db_empty
    CMP  AL, 1
    JE   db_player

    ; CPU — blue O
    LEA  DX, ansi_blue
    CALL PRINT_STRING
    MOV  DL, 'O'
    CALL PRINT_CHAR
    JMP  db_after

db_player:
    ; Player — red X
    LEA  DX, ansi_red
    CALL PRINT_STRING
    MOV  DL, 'X'
    CALL PRINT_CHAR
    JMP  db_after

db_empty:
    ; Number — white
    LEA  DX, ansi_white
    CALL PRINT_STRING
    MOV  AX, SI
    MOV  DL, AL
    ADD  DL, '1'
    CALL PRINT_CHAR

db_after:
    ; space after char + pipe
    LEA  DX, ansi_cyan
    CALL PRINT_STRING
    MOV  DL, ' '
    CALL PRINT_CHAR
    CALL PRINT_CHAR
    MOV  DL, '|'
    CALL PRINT_CHAR

    INC  SI
    DEC  BX
    JNZ  db_cell

    ; Newline
    LEA  DX, msg_newline
    CALL PRINT_STRING

    ; Row separator (not after last row)
    CMP  CX, 1
    JE   db_no_sep

    LEA  DX, ansi_cyan
    CALL PRINT_STRING
    LEA  DX, msg_rowsep
    CALL PRINT_STRING

db_no_sep:
    DEC  CX
    JNZ  db_row

    ; Bottom border
    LEA  DX, ansi_cyan
    CALL PRINT_STRING
    LEA  DX, msg_rowtop
    CALL PRINT_STRING

    LEA  DX, ansi_reset
    CALL PRINT_STRING

    POP  SI
    POP  DX
    POP  CX
    POP  BX
    POP  AX
    RET
DRAW_BOARD ENDP

; ============================================================
; INIT_BOARD
; ============================================================
INIT_BOARD PROC
    PUSH AX
    PUSH CX
    PUSH SI
    MOV  SI, 0
    MOV  CX, 9
    MOV  AL, 0
ib_loop:
    MOV  board[SI], AL
    INC  SI
    LOOP ib_loop
    POP  SI
    POP  CX
    POP  AX
    RET
INIT_BOARD ENDP

; ============================================================
; MAKE_MOVE
; ============================================================
MAKE_MOVE PROC
    MOV  board[SI], BL
    RET
MAKE_MOVE ENDP

; ============================================================
; GET_INPUT
; ============================================================
GET_INPUT PROC
    MOV  AH, 01h
    INT  21h
    RET
GET_INPUT ENDP

; ============================================================
; VALIDATE_MOVE
; ============================================================
VALIDATE_MOVE PROC
    CMP  AL, '1'
    JB   vm_fail
    CMP  AL, '9'
    JA   vm_fail
    SUB  AL, '1'
    XOR  AH, AH
    MOV  SI, AX
    CMP  board[SI], 0
    JNE  vm_fail
    RET
vm_fail:
    MOV  AL, 0FFh
    RET
VALIDATE_MOVE ENDP

; ============================================================
; PLAYER_MOVE
; ============================================================
PLAYER_MOVE PROC
    PUSH AX
    PUSH BX
    PUSH DX
    PUSH SI

pm_loop:
    LEA  DX, ansi_white
    CALL PRINT_STRING
    LEA  DX, msg_prompt
    CALL PRINT_STRING

    CALL GET_INPUT
    CALL VALIDATE_MOVE
    CMP  AL, 0FFh
    JE   pm_invalid

    CALL SND_MOVE
    XOR  AH, AH
    MOV  SI, AX
    MOV  BL, 1
    CALL MAKE_MOVE
    JMP  pm_done

pm_invalid:
    CALL SND_INVALID
    LEA  DX, ansi_dred
    CALL PRINT_STRING
    LEA  DX, msg_invalid
    CALL PRINT_STRING
    JMP  pm_loop

pm_done:
    POP  SI
    POP  DX
    POP  BX
    POP  AX
    RET
PLAYER_MOVE ENDP

; ============================================================
; CPU_MOVE
; ============================================================
CPU_MOVE PROC
    PUSH AX
    PUSH BX
    PUSH DX
    PUSH SI

    MOV  BL, 2
    CALL FIND_WIN_MOVE
    CMP  AL, 0FFh
    JNE  cm_place

    MOV  BL, 1
    CALL FIND_WIN_MOVE
    CMP  AL, 0FFh
    JNE  cm_place

    CALL FIND_CENTER
    CMP  AL, 0FFh
    JNE  cm_place

    CALL FIND_CORNER
    CMP  AL, 0FFh
    JNE  cm_place

    CALL FIND_ANY

cm_place:
    CALL SND_CPU
    XOR  AH, AH
    MOV  SI, AX
    MOV  BL, 2
    CALL MAKE_MOVE

    POP  SI
    POP  DX
    POP  BX
    POP  AX
    RET
CPU_MOVE ENDP

; ============================================================
; FIND_BLOCK_MOVE
; ============================================================
FIND_BLOCK_MOVE PROC
    CALL FIND_WIN_MOVE
    RET
FIND_BLOCK_MOVE ENDP

; ============================================================
; FIND_WIN_MOVE
; ============================================================
FIND_WIN_MOVE PROC
    PUSH CX
    PUSH DI
    PUSH SI

    LEA  DI, win_lines
    MOV  CX, WIN_COUNT

fw_next:
    MOV  AL, [DI]
    MOV  idx_a, AL
    MOV  AL, [DI+1]
    MOV  idx_b, AL
    MOV  AL, [DI+2]
    MOV  idx_c, AL

    MOV  AL, idx_a
    XOR  AH, AH
    MOV  SI, AX
    MOV  AL, board[SI]
    MOV  cell_a, AL

    MOV  AL, idx_b
    XOR  AH, AH
    MOV  SI, AX
    MOV  AL, board[SI]
    MOV  cell_b, AL

    MOV  AL, idx_c
    XOR  AH, AH
    MOV  SI, AX
    MOV  AL, board[SI]
    MOV  cell_c, AL

    ; Case 1: A==BL, B==BL, C==0
    MOV  AL, cell_a
    CMP  AL, BL
    JNE  fw_t2
    MOV  AL, cell_b
    CMP  AL, BL
    JNE  fw_t2
    MOV  AL, cell_c
    CMP  AL, 0
    JNE  fw_t2
    MOV  AL, idx_c
    JMP  fw_hit
fw_t2:
    ; Case 2: A==BL, C==BL, B==0
    MOV  AL, cell_a
    CMP  AL, BL
    JNE  fw_t3
    MOV  AL, cell_c
    CMP  AL, BL
    JNE  fw_t3
    MOV  AL, cell_b
    CMP  AL, 0
    JNE  fw_t3
    MOV  AL, idx_b
    JMP  fw_hit
fw_t3:
    ; Case 3: B==BL, C==BL, A==0
    MOV  AL, cell_b
    CMP  AL, BL
    JNE  fw_adv
    MOV  AL, cell_c
    CMP  AL, BL
    JNE  fw_adv
    MOV  AL, cell_a
    CMP  AL, 0
    JNE  fw_adv
    MOV  AL, idx_a
    JMP  fw_hit

fw_adv:
    ADD  DI, 3
    DEC  CX
    JNZ  fw_next

    MOV  AL, 0FFh
    JMP  fw_exit

fw_hit:
fw_exit:
    POP  SI
    POP  DI
    POP  CX
    RET
FIND_WIN_MOVE ENDP

; ============================================================
; FIND_CENTER
; ============================================================
FIND_CENTER PROC
    CMP  board[4], 0
    JNE  fce_no
    MOV  AL, 4
    RET
fce_no:
    MOV  AL, 0FFh
    RET
FIND_CENTER ENDP

; ============================================================
; FIND_CORNER
; ============================================================
FIND_CORNER PROC
    CMP  board[0], 0
    JNE  fco_2
    MOV  AL, 0
    RET
fco_2:
    CMP  board[2], 0
    JNE  fco_6
    MOV  AL, 2
    RET
fco_6:
    CMP  board[6], 0
    JNE  fco_8
    MOV  AL, 6
    RET
fco_8:
    CMP  board[8], 0
    JNE  fco_no
    MOV  AL, 8
    RET
fco_no:
    MOV  AL, 0FFh
    RET
FIND_CORNER ENDP

; ============================================================
; FIND_ANY
; ============================================================
FIND_ANY PROC
    PUSH SI
    MOV  SI, 0
fa_loop:
    CMP  board[SI], 0
    JE   fa_hit
    INC  SI
    CMP  SI, 9
    JL   fa_loop
    MOV  AL, 0FFh
    JMP  fa_exit
fa_hit:
    MOV  AX, SI
fa_exit:
    POP  SI
    RET
FIND_ANY ENDP

; ============================================================
; CHECK_WIN
; ============================================================
CHECK_WIN PROC
    PUSH CX
    PUSH DI
    PUSH SI

    LEA  DI, win_lines
    MOV  CX, WIN_COUNT

cw_next:
    MOV  AL, [DI]
    MOV  idx_a, AL
    MOV  AL, [DI+1]
    MOV  idx_b, AL
    MOV  AL, [DI+2]
    MOV  idx_c, AL

    MOV  AL, idx_a
    XOR  AH, AH
    MOV  SI, AX
    MOV  AL, board[SI]
    CMP  AL, BL
    JNE  cw_no

    MOV  AL, idx_b
    XOR  AH, AH
    MOV  SI, AX
    MOV  AL, board[SI]
    CMP  AL, BL
    JNE  cw_no

    MOV  AL, idx_c
    XOR  AH, AH
    MOV  SI, AX
    MOV  AL, board[SI]
    CMP  AL, BL
    JNE  cw_no

    MOV  AL, 1
    JMP  cw_done

cw_no:
    ADD  DI, 3
    DEC  CX
    JNZ  cw_next

    MOV  AL, 0

cw_done:
    POP  SI
    POP  DI
    POP  CX
    RET
CHECK_WIN ENDP

; ============================================================
; CHECK_DRAW
; ============================================================
CHECK_DRAW PROC
    PUSH CX
    PUSH SI
    MOV  SI, 0
    MOV  CX, 9
cd_loop:
    CMP  board[SI], 0
    JE   cd_no
    INC  SI
    LOOP cd_loop
    MOV  AL, 1
    JMP  cd_done
cd_no:
    MOV  AL, 0
cd_done:
    POP  SI
    POP  CX
    RET
CHECK_DRAW ENDP

; ============================================================
; GAME_LOOP
; ============================================================
GAME_LOOP PROC
    PUSH BX
    PUSH DX

gl_turn:
    CALL DRAW_BOARD

    CALL PLAYER_MOVE

    MOV  BL, 1
    CALL CHECK_WIN
    CMP  AL, 1
    JE   gl_pwin

    CALL CHECK_DRAW
    CMP  AL, 1
    JE   gl_draw

    LEA  DX, ansi_cyan
    CALL PRINT_STRING
    LEA  DX, msg_cpu
    CALL PRINT_STRING

    CALL CPU_MOVE

    MOV  BL, 2
    CALL CHECK_WIN
    CMP  AL, 1
    JE   gl_cwin

    CALL CHECK_DRAW
    CMP  AL, 1
    JE   gl_draw

    JMP  gl_turn

gl_pwin:
    CALL DRAW_BOARD
    MOV  AL, RES_PLAYER
    JMP  gl_done

gl_cwin:
    CALL DRAW_BOARD
    MOV  AL, RES_CPU
    JMP  gl_done

gl_draw:
    CALL DRAW_BOARD
    MOV  AL, RES_DRAW

gl_done:
    POP  DX
    POP  BX
    RET
GAME_LOOP ENDP

; ============================================================
; MAIN
; ============================================================
MAIN PROC
    MOV  AX, @DATA
    MOV  DS, AX
    MOV  ES, AX

game_restart:
    ; Clear screen
    LEA  DX, ansi_cls
    CALL PRINT_STRING

    CALL DRAW_TITLE
    CALL DRAW_SCORE
    CALL INIT_BOARD
    CALL GAME_LOOP          ; returns AL = result

    CMP  AL, RES_PLAYER
    JE   main_pwin
    CMP  AL, RES_CPU
    JE   main_cwin

    ; Draw
    CALL SND_DRAW
    LEA  DX, ansi_yellow
    CALL PRINT_STRING
    LEA  DX, msg_draw
    CALL PRINT_STRING
    JMP  main_ask

main_pwin:
    INC  score_p
    CALL SND_WIN
    LEA  DX, ansi_green
    CALL PRINT_STRING
    LEA  DX, msg_win_p
    CALL PRINT_STRING
    JMP  main_ask

main_cwin:
    INC  score_c
    CALL SND_LOSE
    LEA  DX, ansi_dred
    CALL PRINT_STRING
    LEA  DX, msg_win_c
    CALL PRINT_STRING

main_ask:
    LEA  DX, ansi_white
    CALL PRINT_STRING
    LEA  DX, msg_again
    CALL PRINT_STRING

    MOV  AH, 01h
    INT  21h
    AND  AL, 0DFh           ; uppercase
    CMP  AL, 'Y'
    JE   game_restart

    LEA  DX, ansi_yellow
    CALL PRINT_STRING
    LEA  DX, msg_bye
    CALL PRINT_STRING
    LEA  DX, ansi_reset
    CALL PRINT_STRING

    MOV  AH, 4Ch
    MOV  AL, 0
    INT  21h
MAIN ENDP

; ============================================================
; PRINT_NEWLINE (kept for compat)
; ============================================================
PRINT_NEWLINE PROC
    MOV  DL, 13
    CALL PRINT_CHAR
    MOV  DL, 10
    CALL PRINT_CHAR
    RET
PRINT_NEWLINE ENDP

END MAIN