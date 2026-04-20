# Tic-Tac-Toe — x86 MASM with AI & Sound

A fully-functional, colored terminal Tic-Tac-Toe game written in **x86 16-bit MASM assembly** with a rule-based AI opponent, ANSI color output, and PC speaker sound effects.

## Features

✅ **Interactive Gameplay**
- Play against a smart CPU opponent
- Real-time input validation (1-9 position entry)
- Score tracking across multiple games

✅ **AI Strategy**
- Priority-based decision engine (Win → Block → Center → Corner → Any)
- Evaluates all 8 winning combinations (rows, columns, diagonals)
- Unbeatable when played perfectly

✅ **Visual & Audio**
- ANSI escape code colors:
  - **Red** for your moves (X)
  - **Blue** for CPU moves (O)
  - **Cyan** for board borders
  - **Yellow** for titles & draws
  - **Green** for victories
- PC speaker sound effects:
  - Short beep on player move
  - Lower beep on CPU move
  - 3-tone victory fanfare when you win
  - Descending sad tones when CPU wins
  - Two flat tones on draw

✅ **Robust Assembly Implementation**
- 29 procedures with balanced register preservation
- Memory-variable discipline (no register clobbering mid-comparison)
- Clean separation of concerns (UI, logic, AI, sound)

## Building & Running

### Prerequisites
- **MASM 6.11** (Microsoft Macro Assembler 6.11)
- **LINK** (Microsoft Linker)
- **DOSBox** (for running the executable)

### Compile

```bash
masm tictactoe.asm;
link tictactoe.obj;
```

MASM will produce `tictactoe.exe`.

### Run

**Option 1: DOSBox (Recommended)**
```bash
dosbox
mount c /path/to/project
c:
tictactoe.exe
```

**Option 2: Actual DOS Machine / Windows 95 VM**
Simply run `tictactoe.exe` directly.

## How to Play

1. **Game starts** — Empty 3×3 board appears with numbered positions (1–9)
2. **Your turn** — Enter a number 1–9 where you want to place your **X**
3. **CPU responds** — Automatically places **O** using its strategy
4. **Win conditions:**
   - Get 3 in a row (horizontally, vertically, or diagonally) → **You Win!**
   - CPU gets 3 in a row → **CPU Wins!**
   - All 9 squares filled with no winner → **Draw**
5. **Replay** — After each game, choose to play again or exit

## Board Layout

Positions are numbered 1–9:
```
  +=====+=====+=====+
  |  1  |  2  |  3  |
  +-----+-----+-----+
  |  4  |  5  |  6  |
  +-----+-----+-----+
  |  7  |  8  |  9  |
  +=====+=====+=====+
```

**Example game session:**
```
Your move (1-9): 5          (player takes center)
CPU is thinking...          (CPU responds)

  +=====+=====+=====+
  |  1  |  2  |  3  |
  +-----+-----+-----+
  |  4  |  X  |  6  |
  +-----+-----+-----+
  |  7  |  O  |  9  |
  +=====+=====+=====+

Your move (1-9): 1          (continue playing...)
```

## Technical Details

### Architecture
- **Model:** Small (64KB code + data)
- **Stack:** 256 bytes
- **Registers:** 16-bit x86 (8086+)
- **Entry Point:** `MAIN PROC`

### Key Procedures

| Procedure | Purpose |
|-----------|---------|
| `DRAW_BOARD` | Render the 3×3 grid with colors |
| `PLAYER_MOVE` | Get & validate player input |
| `CPU_MOVE` | Execute CPU decision algorithm |
| `CHECK_WIN` | Scan all 8 winning combinations |
| `FIND_WIN_MOVE` | CPU finds move that completes a line |
| `FIND_CENTER` / `FIND_CORNER` / `FIND_ANY` | Fallback strategies |
| `BEEP_TONE` | PC speaker sound via 8253 timer |

### Register Discipline
Every procedure documents modified registers and balances PUSH/POP. Temp cell values are stored in **data-segment memory variables** (`cell_a`, `cell_b`, `cell_c`) rather than registers to eliminate corruption risk during multi-value comparisons.

### ANSI Color Support
ANSI escape sequences (`1Bh[1;31m` for bright red, etc.) are sent via standard `INT 21h AH=09h` DOS string output. DOSBox and most DOS environments with ANSI.SYS support these natively.

### Sound Implementation
PC speaker frequency control via 8253 programmable timer:
```asm
MOV  AL, 0B6h      ; set timer mode
OUT  43h, AL
MOV  AX, divisor   ; 1193180 / desired_Hz
OUT  42h, AL       ; low byte
MOV  AL, AH
OUT  42h, AL       ; high byte
IN   AL, 61h
OR   AL, 03h       ; enable speaker
OUT  61h, AL
```

## Compilation Errors & Fixes

**A2149: byte register cannot be first operand**
- MASM 6.11 doesn't allow `PUSH DH` / `PUSH DL`
- Solution: Use 16-bit registers only — `PUSH DX`, `POP DX`

**A2006: undefined symbol**
- Don't use `EQU` constants inside `DB` string literals
- Solution: Write literal hex values directly — `DB 1Bh,"text$"`

## Design Principles

1. **Memory Over Registers**
   - Temporary cell values stored in memory to avoid register clobbering during loop comparisons

2. **No Recursion**
   - All logic expressed iteratively with explicit CX loop counters and JNZ branches

3. **Single-Pass AI**
   - CPU decision is O(1) per strategy level (no backtracking, no game tree)

4. **BIOS/DOS Only**
   - No external libraries, no LIBC, no 32-bit mode
   - Runs on authentic 8086/286 hardware

## Project Context

This is the **CS-234 End-of-Semester Project** from **NUST Islamabad** (Computer Organization & Assembly Language course). The goal was to:
- Implement a real interactive application in assembly
- Demonstrate mastery of procedures, I/O, branching, and state management
- Apply algorithmic thinking at the register level

## Authors

Built by a 3-member team:
- **Project Lead & AI Logic** — Rule-based move selection, win detection
- **Game Engine & Board Logic** — Board state, game loop, turn alternation
- **I/O Interface & Report** — Terminal display, user input, documentation

## License

Educational project. Free to use, modify, and distribute for learning purposes.

## References

- Intel 80x86 Assembly Language Reference Manual
- Microsoft MASM 6.11 User's Guide
- BIOS/DOS Interrupt Reference (INT 10h, INT 21h)
- PC Speaker Programming (8253 Timer Control)

## Notes for Running on DOSBox

1. Install DOSBox from [dosbox.com](https://www.dosbox.com)
2. Copy the `.exe` and `.com` files to a folder
3. Create a DOSBox configuration or manually mount:
   ```
   mount c /your/path
   c:
   cd \bin
   tictactoe.exe
   ```
4. If colors don't appear, load ANSI.SYS inside DOSBox (usually auto-detected)
5. To enable sound in DOSBox, ensure `mixer=true` and `rate=44100` in dosbox.conf

## Future Enhancements

- [ ] Difficulty levels (random moves vs. perfect play)
- [ ] Multi-player mode (Player vs Player)
- [ ] Replay viewing (game history)
- [ ] Configurable color scheme via command-line args
- [ ] Network play over serial (ambitious!)

---

**Status:** Complete & Tested ✅

**Last Updated:** April 2026

**Compiler:** MASM 6.11 | **Runtime:** DOS / DOSBox | **Language:** x86 Assembly
