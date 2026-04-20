; ============================================================
; FILE    : tictactoe.asm
; PROJECT : CS-234 End-of-Semester Project
; DESC    : Tic-Tac-Toe with rule-based AI opponent
;           Compiles with: masm tictactoe.asm;
;                          link tictactoe.obj;
;
; DESIGN PRINCIPLE:
;   Use memory variables for intermediate cell values rather
;   than fighting for registers. This eliminates the class of
;   bugs where CX/AX get corrupted mid-comparison.
; ============================================================

.MODEL SMALL
.STACK 100h

.DATA

; ----------------------------------------------------------
; Board: 9 bytes, indices 0-8 (row-major)
;   0 = empty  |  1 = player  |  2 = CPU
;
;   Index map shown to player as 1-9:
;     1 | 2 | 3        0 | 1 | 2
;     ---------   =>   ---------
;     4 | 5 | 6        3 | 4 | 5
;     ---------        ---------
;     7 | 8 | 9        6 | 7 | 8
; ----------------------------------------------------------
board       DB  9 DUP(0)

; Win-combination table: 8 lines x 3 indices each
win_lines   DB  0,1,2,  3,4,5,  6,7,8    ; rows
            DB  0,3,6,  1,4,7,  2,5,8    ; cols
            DB  0,4,8,  2,4,6             ; diagonals
WIN_COUNT   EQU 8

; Temporary cell storage (memory vars = no register conflicts)
cell_a      DB  0
cell_b      DB  0
cell_c      DB  0
idx_a       DB  0
idx_b       DB  0
idx_c       DB  0

; Messages ($ terminated for INT 21h AH=09h)
msg_title   DB  13,10
            DB  "  ================================",13,10
            DB  "     TIC-TAC-TOE  (You vs CPU)   ",13,10
            DB  "  ================================",13,10,"$"

msg_prompt  DB  13,10,"  Your move (1-9): $"
msg_invalid DB  13,10,"  Invalid move. Try again.$"
msg_cpu     DB  13,10,"  CPU is thinking...",13,10,"$"
msg_win_p   DB  13,10,"  *** You Win! Congratulations! ***",13,10,"$"
msg_win_c   DB  13,10,"  *** CPU Wins! Better luck next time. ***",13,10,"$"
msg_draw    DB  13,10,"  *** It's a Draw! Well played. ***",13,10,"$"
msg_again   DB  13,10,"  Play again? (Y/N): $"
msg_bye     DB  13,10,"  Thanks for playing!",13,10,"$"
msg_border  DB  "  ---+---+---",13,10,"$"
msg_space2  DB  "  $"

; Result codes
RES_NONE    EQU 0
RES_PLAYER  EQU 1
RES_CPU     EQU 2
RES_DRAW    EQU 3

.CODE

; ============================================================
; MAIN
; Purpose : Program entry.
; Inputs  : None
; Outputs : None
; Modified: AX, DS, ES
; ============================================================
MAIN PROC
    MOV  AX, @DATA
    MOV  DS, AX
    MOV  ES, AX

    LEA  DX, msg_title
    CALL PRINT_STRING

game_restart:
    CALL INIT_BOARD
    CALL GAME_LOOP              ; AL = result

    CMP  AL, RES_PLAYER
    JE   show_player_win
    CMP  AL, RES_CPU
    JE   show_cpu_win
    LEA  DX, msg_draw
    CALL PRINT_STRING
    JMP  ask_again

show_player_win:
    LEA  DX, msg_win_p
    CALL PRINT_STRING
    JMP  ask_again

show_cpu_win:
    LEA  DX, msg_win_c
    CALL PRINT_STRING

ask_again:
    LEA  DX, msg_again
    CALL PRINT_STRING
    CALL GET_INPUT
    AND  AL, 0DFh
    CMP  AL, 'Y'
    JE   game_restart

    LEA  DX, msg_bye
    CALL PRINT_STRING

    MOV  AH, 4Ch
    MOV  AL, 0
    INT  21h
MAIN ENDP

; ============================================================
; GAME_LOOP
; Purpose : Alternates player/CPU turns until win or draw.
; Inputs  : board
; Outputs : AL = result code
; Modified: AX, BX, DX
; ============================================================
GAME_LOOP PROC
    PUSH BX

turn_start:
    CALL DRAW_BOARD

    ; ---- Player turn ----
    CALL PLAYER_MOVE

    MOV  BL, 1
    CALL CHECK_WIN
    CMP  AL, 1
    JE   game_player_wins

    CALL CHECK_DRAW
    CMP  AL, 1
    JE   game_draw

    ; ---- CPU turn ----
    LEA  DX, msg_cpu
    CALL PRINT_STRING
    CALL CPU_MOVE

    MOV  BL, 2
    CALL CHECK_WIN
    CMP  AL, 1
    JE   game_cpu_wins

    CALL CHECK_DRAW
    CMP  AL, 1
    JE   game_draw

    JMP  turn_start

game_player_wins:
    CALL DRAW_BOARD
    MOV  AL, RES_PLAYER
    JMP  game_loop_done

game_cpu_wins:
    CALL DRAW_BOARD
    MOV  AL, RES_CPU
    JMP  game_loop_done

game_draw:
    CALL DRAW_BOARD
    MOV  AL, RES_DRAW

game_loop_done:
    POP  BX
    RET
GAME_LOOP ENDP

; ============================================================
; INIT_BOARD
; Purpose : Zero all 9 cells.
; Inputs  : None
; Outputs : board zeroed
; Modified: AX, CX, SI
; ============================================================
INIT_BOARD PROC
    PUSH AX
    PUSH CX
    PUSH SI

    MOV  SI, 0
    MOV  CX, 9
    MOV  AL, 0
init_loop:
    MOV  board[SI], AL
    INC  SI
    LOOP init_loop

    POP  SI
    POP  CX
    POP  AX
    RET
INIT_BOARD ENDP

; ============================================================
; MAKE_MOVE
; Purpose : Place a token on the board.
; Inputs  : SI = board index, BL = owner (1 or 2)
; Outputs : board[SI] = BL
; Modified: None
; ============================================================
MAKE_MOVE PROC
    MOV  board[SI], BL
    RET
MAKE_MOVE ENDP

; ============================================================
; DRAW_BOARD
; Purpose : Render the 3x3 board.
; Inputs  : board
; Outputs : Console output
; Modified: AX, BX, CX, DX, SI
; ============================================================
DRAW_BOARD PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI

    CALL PRINT_NEWLINE

    MOV  SI, 0
    MOV  CX, 3
draw_row:
    LEA  DX, msg_space2
    CALL PRINT_STRING

    MOV  BX, 3
draw_col:
    MOV  DL, ' '
    CALL PRINT_CHAR

    MOV  AL, board[SI]
    CMP  AL, 0
    JE   draw_empty
    CMP  AL, 1
    JE   draw_player
    MOV  DL, 'O'
    JMP  draw_cell_char

draw_player:
    MOV  DL, 'X'
    JMP  draw_cell_char

draw_empty:
    MOV  AX, SI
    MOV  DL, AL
    ADD  DL, '1'

draw_cell_char:
    CALL PRINT_CHAR

    MOV  DL, ' '
    CALL PRINT_CHAR

    INC  SI
    DEC  BX
    JZ   draw_col_done
    MOV  DL, '|'
    CALL PRINT_CHAR
    JMP  draw_col

draw_col_done:
    CALL PRINT_NEWLINE

    CMP  CX, 1
    JE   draw_no_sep
    LEA  DX, msg_border
    CALL PRINT_STRING

draw_no_sep:
    LOOP draw_row

    CALL PRINT_NEWLINE

    POP  SI
    POP  DX
    POP  CX
    POP  BX
    POP  AX
    RET
DRAW_BOARD ENDP

; ============================================================
; PRINT_CHAR
; Purpose : Output a single character.
; Inputs  : DL = character
; Outputs : Character on console
; Modified: AH
; ============================================================
PRINT_CHAR PROC
    MOV  AH, 02h
    INT  21h
    RET
PRINT_CHAR ENDP

; ============================================================
; PRINT_STRING
; Purpose : Output a $-terminated string.
; Inputs  : DX = offset of string
; Outputs : String on console
; Modified: AH
; ============================================================
PRINT_STRING PROC
    MOV  AH, 09h
    INT  21h
    RET
PRINT_STRING ENDP

; ============================================================
; PRINT_NEWLINE
; Purpose : Output CR+LF.
; Inputs  : None
; Outputs : Newline
; Modified: AH, DL
; ============================================================
PRINT_NEWLINE PROC
    MOV  DL, 13
    CALL PRINT_CHAR
    MOV  DL, 10
    CALL PRINT_CHAR
    RET
PRINT_NEWLINE ENDP

; ============================================================
; GET_INPUT
; Purpose : Read single keypress with echo.
; Inputs  : None
; Outputs : AL = ASCII character
; Modified: AH, AL
; ============================================================
GET_INPUT PROC
    MOV  AH, 01h
    INT  21h
    RET
GET_INPUT ENDP

; ============================================================
; VALIDATE_MOVE
; Purpose : Check digit maps to empty cell.
; Inputs  : AL = ASCII digit
; Outputs : AL = index (0-8) if valid, 0FFh if invalid
; Modified: AX, SI
; ============================================================
VALIDATE_MOVE PROC
    CMP  AL, '1'
    JB   validate_fail
    CMP  AL, '9'
    JA   validate_fail

    SUB  AL, '1'
    XOR  AH, AH                 ; clear high byte FIRST
    MOV  SI, AX                 ; SI = clean index

    CMP  board[SI], 0
    JNE  validate_fail

    RET                          ; AL holds valid index

validate_fail:
    MOV  AL, 0FFh
    RET
VALIDATE_MOVE ENDP

; ============================================================
; PLAYER_MOVE
; Purpose : Prompt, read, validate, place player token.
; Inputs  : board
; Outputs : board updated
; Modified: AX, BX, DX, SI
; ============================================================
PLAYER_MOVE PROC
    PUSH AX
    PUSH BX
    PUSH DX
    PUSH SI

player_input_loop:
    LEA  DX, msg_prompt
    CALL PRINT_STRING
    CALL GET_INPUT
    CALL VALIDATE_MOVE
    CMP  AL, 0FFh
    JE   player_invalid

    XOR  AH, AH
    MOV  SI, AX
    MOV  BL, 1
    CALL MAKE_MOVE
    JMP  player_done

player_invalid:
    LEA  DX, msg_invalid
    CALL PRINT_STRING
    JMP  player_input_loop

player_done:
    POP  SI
    POP  DX
    POP  BX
    POP  AX
    RET
PLAYER_MOVE ENDP

; ============================================================
; CPU_MOVE
; Purpose : Select best move via priority AI and place token.
;           Priority: Win > Block > Center > Corner > Any
; Inputs  : board
; Outputs : board updated with CPU token
; Modified: AX, BX, SI
; ============================================================
CPU_MOVE PROC
    PUSH AX
    PUSH BX
    PUSH SI

    ; Priority 1: CPU win
    MOV  BL, 2
    CALL FIND_WIN_MOVE
    CMP  AL, 0FFh
    JNE  cpu_place

    ; Priority 2: Block player
    MOV  BL, 1
    CALL FIND_WIN_MOVE
    CMP  AL, 0FFh
    JNE  cpu_place

    ; Priority 3: Center
    CALL FIND_CENTER
    CMP  AL, 0FFh
    JNE  cpu_place

    ; Priority 4: Corner
    CALL FIND_CORNER
    CMP  AL, 0FFh
    JNE  cpu_place

    ; Priority 5: Any empty
    CALL FIND_ANY

cpu_place:
    XOR  AH, AH
    MOV  SI, AX
    MOV  BL, 2
    CALL MAKE_MOVE

    POP  SI
    POP  BX
    POP  AX
    RET
CPU_MOVE ENDP

; ============================================================
; FIND_BLOCK_MOVE
; Purpose : Wrapper - find where to block opponent.
; Inputs  : BL = opponent owner code
; Outputs : AL = index or 0FFh
; Modified: Same as FIND_WIN_MOVE
; ============================================================
FIND_BLOCK_MOVE PROC
    CALL FIND_WIN_MOVE
    RET
FIND_BLOCK_MOVE ENDP

; ============================================================
; FIND_WIN_MOVE
; Purpose : Find cell that completes a winning line for BL.
;           Uses memory variables for cell storage so the
;           CX loop counter and other registers cannot be
;           corrupted mid-comparison.
; Inputs  : BL = owner to check
; Outputs : AL = index of winning move, or 0FFh if none
; Modified: AX, CX, SI, DI
; ============================================================
FIND_WIN_MOVE PROC
    PUSH CX
    PUSH DI
    PUSH SI

    LEA  DI, win_lines
    MOV  CX, WIN_COUNT

fw_next_line:
    ; ---- Read 3 indices into memory ----
    MOV  AL, [DI]
    MOV  idx_a, AL
    MOV  AL, [DI+1]
    MOV  idx_b, AL
    MOV  AL, [DI+2]
    MOV  idx_c, AL

    ; ---- Load cell A ----
    MOV  AL, idx_a
    XOR  AH, AH
    MOV  SI, AX
    MOV  AL, board[SI]
    MOV  cell_a, AL

    ; ---- Load cell B ----
    MOV  AL, idx_b
    XOR  AH, AH
    MOV  SI, AX
    MOV  AL, board[SI]
    MOV  cell_b, AL

    ; ---- Load cell C ----
    MOV  AL, idx_c
    XOR  AH, AH
    MOV  SI, AX
    MOV  AL, board[SI]
    MOV  cell_c, AL

    ; ---- Case 1: A==BL, B==BL, C==0 -> return idx_c ----
    MOV  AL, cell_a
    CMP  AL, BL
    JNE  fw_try2
    MOV  AL, cell_b
    CMP  AL, BL
    JNE  fw_try2
    MOV  AL, cell_c
    CMP  AL, 0
    JNE  fw_try2
    MOV  AL, idx_c
    JMP  fw_found
fw_try2:
    ; ---- Case 2: A==BL, C==BL, B==0 -> return idx_b ----
    MOV  AL, cell_a
    CMP  AL, BL
    JNE  fw_try3
    MOV  AL, cell_c
    CMP  AL, BL
    JNE  fw_try3
    MOV  AL, cell_b
    CMP  AL, 0
    JNE  fw_try3
    MOV  AL, idx_b
    JMP  fw_found
fw_try3:
    ; ---- Case 3: B==BL, C==BL, A==0 -> return idx_a ----
    MOV  AL, cell_b
    CMP  AL, BL
    JNE  fw_advance
    MOV  AL, cell_c
    CMP  AL, BL
    JNE  fw_advance
    MOV  AL, cell_a
    CMP  AL, 0
    JNE  fw_advance
    MOV  AL, idx_a
    JMP  fw_found

fw_advance:
    ADD  DI, 3
    DEC  CX
    JNZ  fw_next_line       ; near jump, no range issue

    MOV  AL, 0FFh
    JMP  fw_done

fw_found:
fw_done:
    POP  SI
    POP  DI
    POP  CX
    RET
FIND_WIN_MOVE ENDP

; ============================================================
; FIND_CENTER
; Purpose : Return index 4 if empty.
; Inputs  : board
; Outputs : AL = 4 if empty, else 0FFh
; Modified: AL
; ============================================================
FIND_CENTER PROC
    CMP  board[4], 0
    JNE  fc_fail
    MOV  AL, 4
    RET
fc_fail:
    MOV  AL, 0FFh
    RET
FIND_CENTER ENDP

; ============================================================
; FIND_CORNER
; Purpose : Return first empty corner.
; Inputs  : board
; Outputs : AL = corner index or 0FFh
; Modified: AL
; ============================================================
FIND_CORNER PROC
    CMP  board[0], 0
    JNE  fcor_2
    MOV  AL, 0
    RET
fcor_2:
    CMP  board[2], 0
    JNE  fcor_6
    MOV  AL, 2
    RET
fcor_6:
    CMP  board[6], 0
    JNE  fcor_8
    MOV  AL, 6
    RET
fcor_8:
    CMP  board[8], 0
    JNE  fcor_fail
    MOV  AL, 8
    RET
fcor_fail:
    MOV  AL, 0FFh
    RET
FIND_CORNER ENDP

; ============================================================
; FIND_ANY
; Purpose : First empty cell (fallback).
; Inputs  : board
; Outputs : AL = index of first empty, or 0FFh if full
; Modified: AX, SI
; ============================================================
FIND_ANY PROC
    PUSH SI
    MOV  SI, 0
fa_loop:
    CMP  board[SI], 0
    JE   fa_found
    INC  SI
    CMP  SI, 9
    JL   fa_loop
    MOV  AL, 0FFh
    JMP  fa_done
fa_found:
    MOV  AX, SI
fa_done:
    POP  SI
    RET
FIND_ANY ENDP

; ============================================================
; CHECK_WIN
; Purpose : Determine if player BL has a 3-in-a-row.
;           Uses memory variables so CX loop counter is
;           guaranteed safe across all 8 line checks.
; Inputs  : BL = owner (1 or 2)
; Outputs : AL = 1 if won, else 0
; Modified: AX, CX, SI, DI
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

    ; Cell A == BL ?
    MOV  AL, idx_a
    XOR  AH, AH
    MOV  SI, AX
    MOV  AL, board[SI]
    CMP  AL, BL
    JNE  cw_no

    ; Cell B == BL ?
    MOV  AL, idx_b
    XOR  AH, AH
    MOV  SI, AX
    MOV  AL, board[SI]
    CMP  AL, BL
    JNE  cw_no

    ; Cell C == BL ?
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
    JNZ  cw_next            ; near jump, no range issue

    MOV  AL, 0

cw_done:
    POP  SI
    POP  DI
    POP  CX
    RET
CHECK_WIN ENDP

; ============================================================
; CHECK_DRAW
; Purpose : Return 1 if board is full.
;           (Caller confirms no winner before this.)
; Inputs  : board
; Outputs : AL = 1 if draw, else 0
; Modified: AX, CX, SI
; ============================================================
CHECK_DRAW PROC
    PUSH CX
    PUSH SI

    MOV  SI, 0
    MOV  CX, 9

cd_loop:
    CMP  board[SI], 0
    JE   cd_not_draw
    INC  SI
    LOOP cd_loop

    MOV  AL, 1
    JMP  cd_done

cd_not_draw:
    MOV  AL, 0

cd_done:
    POP  SI
    POP  CX
    RET
CHECK_DRAW ENDP

END MAIN