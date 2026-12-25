.686
.model flat, stdcall
option casemap:none

include C:\masm32\include\windows.inc
include C:\masm32\include\kernel32.inc

includelib kernel32.lib

P           EQU 142268437
MAX_DEG     EQU 1024
POLY_SIZE   EQU (MAX_DEG + 1)
INPUT_SIZE  EQU 65536

.data

; Консоль
hIn             DWORD ?
hOut            DWORD ?
charsRead       DWORD ?
charsWritten    DWORD ?

; Буфер пользовательского ввода
inputBuffer     BYTE INPUT_SIZE DUP(0)

; Служебные переменные
parseStatus     DWORD ?
numberStatus    DWORD ?

; Сообщения
msgHeader       BYTE 13,10,"Arithmetic of polynomials over GF(P)",13,10,0
msgP            BYTE "P = 142268437",13,10,13,10,0

msgInputA       BYTE "Enter A(x): ",0
msgInputB       BYTE "Enter B(x): ",0
msgInputCoeff   BYTE "Enter monomial coefficient (0..P-1): ",0
msgInputDegree  BYTE "Enter monomial degree (0..1024): ",0

msgErrorPoly    BYTE "Error: invalid polynomial. Try again.",13,10,0
msgErrorNumber  BYTE "Error: invalid number. Try again.",13,10,0
msgErrorRead    BYTE "Error: input buffer overflow or read failure.",13,10,0

msgA            BYTE "A(x) = ",0
msgB            BYTE "B(x) = ",0
msgAdd          BYTE "A(x) + B(x) = ",0
msgSub          BYTE "A(x) - B(x) = ",0
msgMul          BYTE "A(x) * monomial = ",0
msgNL           BYTE 13,10,0

plusSign        BYTE "+",0
xPower          BYTE "*x^",0

polyA           DWORD POLY_SIZE DUP(0)
polyB           DWORD POLY_SIZE DUP(0)
result          DWORD POLY_SIZE DUP(0)

monomCoeff      DWORD ?
monomDegree     DWORD ?


.code

; =========================================================
; PrintString
; =========================================================

PrintString PROC USES esi eax, pText:DWORD

    mov esi, pText

    .while BYTE PTR [esi] != 0
        inc esi
    .endw

    mov eax, pText
    sub esi, eax

    invoke WriteConsoleA, hOut, pText, esi, ADDR charsWritten, 0
    ret

PrintString ENDP


; =========================================================
; PrintNumber
; =========================================================

PrintNumber PROC USES eax ebx ecx edx edi esi, number:DWORD

    LOCAL buffer[16]:BYTE
    LOCAL count:DWORD

    mov eax, number
    lea edi, buffer
    xor ecx, ecx

    .if eax == 0
        mov BYTE PTR [edi], '0'
        inc edi
        mov ecx, 1

    .else
        mov ebx, 10

        .while eax != 0
            xor edx, edx
            div ebx

            add dl, '0'
            mov BYTE PTR [edi], dl

            inc edi
            inc ecx
        .endw

        mov count, ecx
        lea esi, buffer
        mov ecx, count
        dec edi

        .while esi < edi
            mov al, BYTE PTR [esi]
            mov dl, BYTE PTR [edi]

            mov BYTE PTR [esi], dl
            mov BYTE PTR [edi], al

            inc esi
            dec edi
        .endw

        mov ecx, count
    .endif

    invoke WriteConsoleA, hOut, ADDR buffer, ecx, ADDR charsWritten, 0
    ret
	
PrintNumber ENDP


; =========================================================
; ClearPoly
; =========================================================

ClearPoly PROC USES edi, pPoly:DWORD

    mov edi, pPoly
    xor eax, eax
    mov ecx, POLY_SIZE

    rep stosd
    ret
	
ClearPoly ENDP


; =========================================================
; ParsePoly
; =========================================================

ParsePoly PROC USES eax ebx ecx edx esi edi, pText:DWORD, pPoly:DWORD

    LOCAL coefficient:DWORD
    LOCAL degree:DWORD

    mov parseStatus, 0

    invoke ClearPoly, pPoly

    mov esi, pText
    mov edi, pPoly

    .while BYTE PTR [esi] == ' '
        inc esi
    .endw

    .if BYTE PTR [esi] == 0 || BYTE PTR [esi] == 13
        jmp ParseError
    .endif

    .while 1		
        .if BYTE PTR [esi] < '0' || BYTE PTR [esi] > '9'
            jmp ParseError
        .endif

        xor eax, eax

        .while BYTE PTR [esi] >= '0' && BYTE PTR [esi] <= '9'

            imul eax, eax, 10

            movzx ebx, BYTE PTR [esi]
            sub ebx, '0'

            add eax, ebx

            .if eax >= P
                jmp ParseError
            .endif

            inc esi
        .endw

        mov coefficient, eax
		
        mov degree, 0

        .if BYTE PTR [esi] == '*'
            inc esi

            .if BYTE PTR [esi] != 'x'
                jmp ParseError
            .endif

            inc esi

            ; x without degree = x^1
            mov degree, 1

            .if BYTE PTR [esi] == '^'
                inc esi

                .if BYTE PTR [esi] < '0' || BYTE PTR [esi] > '9'
                    jmp ParseError
                .endif

                xor eax, eax

                .while BYTE PTR [esi] >= '0' && BYTE PTR [esi] <= '9'

                    imul eax, eax, 10

                    movzx ebx, BYTE PTR [esi]
                    sub ebx, '0'

                    add eax, ebx

                    .if eax > MAX_DEG
                        jmp ParseError
                    .endif

                    inc esi
                .endw

                mov degree, eax
				
            .endif
        .endif

        mov eax, degree
        mov ebx, coefficient

        mov ecx, [edi + eax*4]
        add ecx, ebx

        .if ecx >= P
            sub ecx, P
        .endif

        mov [edi + eax*4], ecx

        .while BYTE PTR [esi] == ' '
            inc esi
        .endw

        .if BYTE PTR [esi] == 0 || BYTE PTR [esi] == 13 || BYTE PTR [esi] == 10
            mov parseStatus, 1
            ret
        .endif

        .if BYTE PTR [esi] != '+'
            jmp ParseError
        .endif

        inc esi

        .while BYTE PTR [esi] == ' '
            inc esi
        .endw

        .if BYTE PTR [esi] < '0' || BYTE PTR [esi] > '9'
            jmp ParseError
        .endif
    .endw

ParseError:
    invoke ClearPoly, pPoly
    mov parseStatus, 0
    ret

ParsePoly ENDP


; =========================================================
; ReadPoly
; =========================================================

ReadPoly PROC USES eax ebx ecx edx esi edi, pPrompt:DWORD, pPoly:DWORD

ReadAgain:
    invoke PrintString, pPrompt

    lea edi, inputBuffer
    mov ecx, INPUT_SIZE

    xor eax, eax
    rep stosb

    invoke ReadConsoleA, hIn, ADDR inputBuffer, INPUT_SIZE-1, ADDR charsRead, 0

    .if eax == 0
        invoke PrintString, ADDR msgErrorRead
        jmp ReadAgain
    .endif

    mov eax, charsRead

    .if eax >= INPUT_SIZE-1
        invoke PrintString, ADDR msgErrorRead
        jmp ReadAgain
    .endif

    mov BYTE PTR inputBuffer[eax], 0

    invoke ParsePoly, ADDR inputBuffer, pPoly

    .if parseStatus == 0
        invoke PrintString, ADDR msgErrorPoly
        jmp ReadAgain
    .endif

    ret
	
ReadPoly ENDP


; =========================================================
; ReadBoundedNumber
; =========================================================

ReadBoundedNumber PROC USES ebx ecx edx esi edi, pPrompt:DWORD, pMax:DWORD

    LOCAL value:DWORD

NumberAgain:
	invoke PrintString, pPrompt
	
    mov numberStatus, 0

    lea edi, inputBuffer
    mov ecx, INPUT_SIZE

    xor eax, eax
    rep stosb

    invoke ReadConsoleA, hIn, ADDR inputBuffer, INPUT_SIZE-1, ADDR charsRead, 0

    .if eax == 0
        jmp NumberError
    .endif

    mov eax, charsRead

    .if eax >= INPUT_SIZE-1
        jmp NumberError
    .endif

    mov BYTE PTR inputBuffer[eax], 0

    mov esi, OFFSET inputBuffer

    .while BYTE PTR [esi] == ' '
        inc esi
    .endw

    .if BYTE PTR [esi] < '0' || BYTE PTR [esi] > '9'
        jmp NumberError
    .endif

    xor eax, eax

    .while BYTE PTR [esi] >= '0' && BYTE PTR [esi] <= '9'
        imul eax, eax, 10

        movzx ebx, BYTE PTR [esi]
        sub ebx, '0'

        add eax, ebx
        mov edx, pMax

        .if eax > edx
            jmp NumberError
        .endif

        inc esi
    .endw

    mov value, eax

    .while BYTE PTR [esi] == ' '
        inc esi
    .endw

    .if BYTE PTR [esi] != 0 && BYTE PTR [esi] != 13 && BYTE PTR [esi] != 10
        jmp NumberError
    .endif

    mov eax, value
    mov numberStatus, 1
    ret

NumberError:
    invoke PrintString, ADDR msgErrorNumber
    jmp NumberAgain

ReadBoundedNumber ENDP


; =========================================================
; PrintPoly
; =========================================================

PrintPoly PROC USES eax ebx ecx edx esi edi, pPoly:DWORD

    LOCAL currentDegree:DWORD
    LOCAL firstTerm:DWORD
    LOCAL remaining:DWORD
    LOCAL currentCoeff:DWORD

    mov esi, pPoly

    mov currentDegree, MAX_DEG
    mov remaining, POLY_SIZE
    mov firstTerm, 1

    .while remaining > 0
        mov eax, currentDegree
        mov eax, [esi + eax*4]

        .if eax != 0
            .break
        .endif

        dec currentDegree
        dec remaining
    .endw

    .if remaining == 0
        invoke PrintNumber, 0
    .else
        .while remaining > 0
            mov eax, currentDegree
            mov eax, [esi + eax*4]

            mov currentCoeff, eax

            .if currentCoeff != 0
                .if firstTerm == 0
                    invoke PrintString, ADDR plusSign
                .endif

                mov firstTerm, 0

                invoke PrintNumber, currentCoeff

                .if currentDegree > 0
                    invoke PrintString, ADDR xPower
                    invoke PrintNumber, currentDegree
                .endif
            .endif

            dec currentDegree
            dec remaining
        .endw
    .endif

    ret

PrintPoly ENDP


; =========================================================
; AddPoly
; C = (A + B) mod P
; =========================================================

AddPoly PROC USES eax ebx ecx esi edi, pA:DWORD, pB:DWORD, pC:DWORD

    mov esi, pA
    mov ebx, pB
    mov edi, pC

    xor ecx, ecx

    .while ecx < POLY_SIZE
        mov eax, [esi + ecx*4]
        add eax, [ebx + ecx*4]

        .if eax >= P
            sub eax, P
        .endif

        mov [edi + ecx*4], eax
        inc ecx
    .endw

    ret

AddPoly ENDP


; =========================================================
; SubPoly
; C = (A - B) mod P
; =========================================================

SubPoly PROC USES eax ebx ecx edx esi edi, pA:DWORD, pB:DWORD, pC:DWORD

    mov esi, pA
    mov ebx, pB
    mov edi, pC

    xor ecx, ecx

    .while ecx < POLY_SIZE
        mov eax, [esi + ecx*4]
        mov edx, [ebx + ecx*4]

        .if eax < edx
            add eax, P
        .endif

        sub eax, edx
        mov [edi + ecx*4], eax
        inc ecx
    .endw

    ret

SubPoly ENDP


; =========================================================
; MulMonom
; C(x) = A(x) * coefficient * x^degree
; =========================================================

MulMonom PROC USES eax ebx ecx edx esi edi, pA:DWORD, coefficient:DWORD, degree:DWORD, pC:DWORD

    LOCAL i:DWORD
    LOCAL newDegree:DWORD

    invoke ClearPoly, pC

    mov esi, pA
    mov edi, pC

    mov i, 0

    .while i < POLY_SIZE
        mov eax, i
        add eax, degree
        mov newDegree, eax

        .if newDegree <= MAX_DEG
            mov ecx, i
            mov eax, [esi + ecx*4]

            mul coefficient

			; EDX:EAX % EBX = EDX
            mov ebx, P
            div ebx

            mov ecx, newDegree
            mov [edi + ecx*4], edx
        .endif

        inc i
    .endw

    ret

MulMonom ENDP


; =========================================================
; Main
; =========================================================

main PROC

    invoke GetStdHandle, STD_INPUT_HANDLE
    mov hIn, eax

    invoke GetStdHandle, STD_OUTPUT_HANDLE
    mov hOut, eax

    invoke PrintString, ADDR msgHeader
    invoke PrintString, ADDR msgP

    ; -----------------------------------------
    ; Input A(x)
    ; -----------------------------------------

    invoke ReadPoly, ADDR msgInputA, ADDR polyA

    invoke PrintString, ADDR msgA
    invoke PrintPoly, ADDR polyA
    invoke PrintString, ADDR msgNL

    ; -----------------------------------------
    ; Input B(x)
    ; -----------------------------------------

    invoke ReadPoly, ADDR msgInputB, ADDR polyB

    invoke PrintString, ADDR msgB
    invoke PrintPoly, ADDR polyB
    invoke PrintString, ADDR msgNL

    ; -----------------------------------------
    ; Addition
    ; -----------------------------------------

    invoke AddPoly, ADDR polyA, ADDR polyB, ADDR result

    invoke PrintString, ADDR msgAdd
    invoke PrintPoly, ADDR result
    invoke PrintString, ADDR msgNL

    ; -----------------------------------------
    ; Subtraction
    ; -----------------------------------------

    invoke SubPoly, ADDR polyA, ADDR polyB, ADDR result

    invoke PrintString, ADDR msgSub
    invoke PrintPoly, ADDR result
    invoke PrintString, ADDR msgNL

    ; -----------------------------------------
    ; Entering the monom coefficient
    ; -----------------------------------------

    invoke ReadBoundedNumber, ADDR msgInputCoeff, P-1
    mov monomCoeff, eax

    ; -----------------------------------------
    ; Entering the degree of a monom
    ; -----------------------------------------

    invoke ReadBoundedNumber, ADDR msgInputDegree, MAX_DEG
    mov monomDegree, eax

    ; -----------------------------------------
    ; Multiplication
    ; -----------------------------------------

    invoke MulMonom, ADDR polyA, monomCoeff, monomDegree, ADDR result

    invoke PrintString, ADDR msgMul
    invoke PrintPoly, ADDR result
    invoke PrintString, ADDR msgNL

    invoke ExitProcess, 0

main ENDP

END main
