



         include 'emu8086.inc'
ORG 100h
JMP start

; ---------------- Macro ----------------
NL MACRO
    PUTC 13
    PUTC 10
ENDM

; ---------------- Data ----------------
; 5 default questions: har ek mein question + 4 options (0-terminated strings)
defData DB 'Which register is the loop counter in 8086?',0,'AX',0,'BX',0,'CX',0,'DX',0
        DB 'Which interrupt prints a string (AH=09h)?',0,'INT 10h',0,'INT 21h',0,'INT 16h',0,'INT 13h',0
        DB 'Which flag becomes 1 when result is zero?',0,'CF',0,'SF',0,'ZF',0,'OF',0
        DB 'Which instruction clears AX efficiently?',0,'XOR AX, AX',0,'CMP AX, AX',0,'OR AX, 0FFh',0,'TEST AX, AX',0
        DB 'Which register holds the stack segment?',0,'CS',0,'DS',0,'ES',0,'SS',0
defAns  DB 'C','B','C','A','D'

qCount  DB 5            ; abhi quiz mein kitne questions hain
custom  DB 0            ; 0 = default questions, 1 = teacher ke questions
toAdd   DB 0
remain  DB 0
score   DB 0
idx     DB 0
optCh   DB 0
poolPtr DW 0
ptrs    DW 45 DUP(0)    ; har question ke 5 pointers (Q, A, B, C, D)
ans     DB 9 DUP(0)
pool    DB 2300 DUP(0)  ; teacher ki strings yahan store hoti hain

; ---------------- Main ----------------
start:
    CALL CLEAR_SCREEN
    CLD

    ; default strings ke pointers ptrs table mein bharo
    MOV SI, OFFSET defData
    MOV DI, OFFSET ptrs
    MOV CX, 25
initLoop:
    MOV [DI], SI
    ADD DI, 2
skipStr:
    LODSB
    CMP AL, 0
    JNE skipStr
    LOOP initLoop

    ; default answers copy karo
    MOV SI, OFFSET defAns
    MOV DI, OFFSET ans
    MOV CX, 5
    REP MOVSB

    MOV poolPtr, OFFSET pool

menu:
    NL
    PRINTN '=================================================='
    PRINTN '    8086 QUIZ SYSTEM (TEACHER & STUDENT MODE)'
    PRINTN '=================================================='
    PRINTN '1. Teacher Mode (Add Questions)'
    PRINTN '2. Student Mode (Start Quiz)'
    PRINTN '3. Exit'
    PRINT  'Choose option (1-3): '
key:
    MOV AH, 0
    INT 16h
    CMP AL, '1'
    JE doT
    CMP AL, '2'
    JE doS
    CMP AL, '3'
    JE quit
    JMP key
doT:
    PUTC AL
    NL
    CALL Teacher
    JMP menu
doS:
    PUTC AL
    NL
    CALL RunQuiz
    JMP menu
quit:
    NL
    PRINTN 'Goodbye!'
    RET

; ---------------- Teacher Mode ----------------
Teacher PROC
    CMP custom, 0
    JNE tKeep
    MOV custom, 1           ; pehli baar: default questions hata do
    MOV qCount, 0
    MOV poolPtr, OFFSET pool
tKeep:
    MOV AL, 9
    SUB AL, qCount
    MOV remain, AL
    CMP AL, 0
    JNE askN
    PRINTN '[!] Question bank is full (max 9)!'
    RET

askN:
    PRINT 'How many questions do you want to add (1-'
    MOV AL, remain
    CALL PrintAL
    PRINT ')? '
    CALL SCAN_NUM           ; number CX mein aata hai
    NL
    CMP CX, 1
    JB badN
    MOV AL, remain
    XOR AH, AH
    CMP CX, AX
    JA badN
    MOV toAdd, CL
    JMP addLoop
badN:
    PRINTN '[!] Invalid number! Try again.'
    JMP askN

addLoop:
    NL
    PRINT '--- Question number '
    MOV AL, qCount
    INC AL
    CALL PrintAL
    PRINTN ' ---'

    ; BX = ptrs + qCount*10
    MOV AL, qCount
    MOV BL, 10
    MUL BL
    ADD AX, OFFSET ptrs
    MOV BX, AX

    PRINT 'Enter question: '
    CALL ReadToPool

    MOV optCh, 'A'
optLoop:                    ; jab tak A, B, C, D charon na bhar den, aage nahi barhta
    ADD BX, 2
    PRINT 'Enter option '
    PUTC optCh
    PRINT ': '
    CALL ReadToPool
    INC optCh
    CMP optCh, 'E'
    JNE optLoop

    PRINT 'Which option is correct (A-D)? '
    CALL ReadAns
    NL
    MOV BL, qCount
    MOV BH, 0
    MOV ans[BX], AL
    INC qCount
    PRINTN '[+] Question saved.'

    DEC toAdd
    JZ allDone
    JMP addLoop
allDone:
    PRINT '[+] Done! Total questions in quiz: '
    MOV AL, qCount
    CALL PrintAL
    NL
    RET
Teacher ENDP

; ---------------- Student Mode ----------------
RunQuiz PROC
    MOV score, 0
    MOV idx, 0
qLoop:
    NL
    PRINT 'Question '
    MOV AL, idx
    INC AL
    CALL PrintAL
    PRINT ' of '
    MOV AL, qCount
    CALL PrintAL
    PRINTN ':'

    MOV AL, idx
    MOV BL, 10
    MUL BL
    ADD AX, OFFSET ptrs
    MOV BX, AX
    MOV SI, [BX]
    CALL PRINT_STRING
    NL

    MOV optCh, 'A'
showOpt:
    ADD BX, 2
    PUTC optCh
    PRINT ') '
    MOV SI, [BX]
    CALL PRINT_STRING
    NL
    INC optCh
    CMP optCh, 'E'
    JNE showOpt

    PRINT 'Your answer (A-D): '
    CALL ReadAns
    NL

    MOV BL, idx
    MOV BH, 0
    MOV DL, ans[BX]
    CMP AL, DL
    JNE wrongAns
    INC score
    PRINTN '[+] Correct!'
    JMP nextQ
wrongAns:
    PRINT '[-] Wrong! Correct answer: '
    PUTC DL
    NL
nextQ:
    INC idx
    MOV AL, idx
    CMP AL, qCount
    JAE showRes
    JMP qLoop

showRes:
    NL
    PRINTN '================ QUIZ FINISHED ================'
    PRINT 'Score: '
    MOV AL, score
    CALL PrintAL
    PRINT ' out of '
    MOV AL, qCount
    CALL PrintAL
    NL
    RET
RunQuiz ENDP

; ---------------- Helper procedures ----------------
; ReadToPool: BX = pointer slot. Line pool mein padhta hai, khaali ho to dobara poochta hai
ReadToPool PROC
rtpAgain:
    MOV DI, poolPtr
    MOV DX, 50              ; max 49 characters
    CALL GET_STRING
    NL
    CMP BYTE PTR [DI], 0
    JNE rtpOk
    PRINT '[!] Cannot be empty! Try again: '
    JMP rtpAgain
rtpOk:
    MOV [BX], DI            ; pointer save karo
    MOV AL, 0
    MOV CX, 50
    CLD
    REPNE SCASB             ; string ke end tak jao
    MOV poolPtr, DI
    RET
ReadToPool ENDP

; ReadAns: sirf A-D (ya a-d) accept karta hai, AL mein capital letter dega
ReadAns PROC
raAgain:
    MOV AH, 0
    INT 16h
    AND AL, 0DFh            ; lowercase -> uppercase
    CMP AL, 'A'
    JB raAgain
    CMP AL, 'D'
    JA raAgain
    PUTC AL
    RET
ReadAns ENDP

; PrintAL: AL mein jo number (0-255) hai wo print karta hai
PrintAL PROC
    PUSH AX
    XOR AH, AH
    CALL PRINT_NUM
    POP AX
    RET
PrintAL ENDP

; ---------------- emu8086.inc ke procedures ----------------
DEFINE_SCAN_NUM
DEFINE_PRINT_STRING
DEFINE_PRINT_NUM
DEFINE_PRINT_NUM_UNS
DEFINE_GET_STRING
DEFINE_CLEAR_SCREEN

END
