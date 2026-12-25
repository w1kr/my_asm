;----------------------------------------
; rules.asm
; Проверка правил русских шашек
;----------------------------------------

.686
.model flat, stdcall
option casemap:none

include c:\masm32\include\windows.inc
include checkers.inc

; Внутренняя проверка возможности взятия
; в одном диагональном направлении.

RulesCheckCaptureDirection proto pGame:ptr GameState, \
    row:DWORD, col:DWORD, \
    deltaRow:DWORD, deltaCol:DWORD, \
    opponentMan:DWORD, opponentKing:DWORD

RulesCheckKingCaptureDirection proto pGame:ptr GameState, \
    row:DWORD, col:DWORD, \
    deltaRow:DWORD, deltaCol:DWORD, \
    opponentMan:DWORD, opponentKing:DWORD

.code

;----------------------------------------
; RulesCheckCaptureDirection
;
; Проверяет возможность взятия в одном
; из четырёх диагональных направлений.
;
; deltaRow: -1 или 1
; deltaCol: -1 или 1
;
; EAX = 1 - взятие возможно
; EAX = 0 - взятие невозможно
;----------------------------------------

RulesCheckCaptureDirection proc uses ebx esi edi \
    pGame:ptr GameState, \
    row:DWORD, col:DWORD, \
    deltaRow:DWORD, deltaCol:DWORD, \
    opponentMan:DWORD, opponentKing:DWORD

    LOCAL middleRow:DWORD
    LOCAL middleCol:DWORD
    LOCAL targetRow:DWORD
    LOCAL targetCol:DWORD

    ; Проверка вертикальных границ.

    .if deltaRow == -1

        .if row < 2
            jmp CaptureDirectionFailed
        .endif

        mov eax, row
        dec eax
        mov middleRow, eax
        dec eax
        mov targetRow, eax

    .else

        .if row >= (BOARD_SIZE - 2)
            jmp CaptureDirectionFailed
        .endif

        mov eax, row
        inc eax
        mov middleRow, eax
        inc eax
        mov targetRow, eax

    .endif

    ; Проверка горизонтальных границ.

    .if deltaCol == -1

        .if col < 2
            jmp CaptureDirectionFailed
        .endif

        mov eax, col
        dec eax
        mov middleCol, eax
        dec eax
        mov targetCol, eax

    .else

        .if col >= (BOARD_SIZE - 2)
            jmp CaptureDirectionFailed
        .endif

        mov eax, col
        inc eax
        mov middleCol, eax
        inc eax
        mov targetCol, eax

    .endif

    ; Проверяем шашку между клетками.

    invoke BoardGetCell, pGame, middleRow, middleCol

    .if eax != opponentMan && eax != opponentKing
        jmp CaptureDirectionFailed
    .endif

    ; Проверяем клетку приземления.

    invoke BoardGetCell, pGame, targetRow, targetCol

    .if eax != CELL_EMPTY
        jmp CaptureDirectionFailed
    .endif

    mov eax, 1
    ret

CaptureDirectionFailed:

    xor eax, eax
    ret

RulesCheckCaptureDirection endp


;----------------------------------------
; RulesCheckKingCaptureDirection
;
; Проверяет взятие дамкой в одном
; диагональном направлении.
;
; EAX = 1 - взятие возможно
; EAX = 0 - взятие невозможно
;----------------------------------------

RulesCheckKingCaptureDirection proc uses ebx esi edi \
    pGame:ptr GameState, \
    row:DWORD, col:DWORD, \
    deltaRow:DWORD, deltaCol:DWORD, \
    opponentMan:DWORD, opponentKing:DWORD

    LOCAL currentRow:DWORD
    LOCAL currentCol:DWORD
    LOCAL foundOpponent:DWORD

    ; Начинаем со следующей клетки диагонали.

    mov eax, row
    add eax, deltaRow
    mov currentRow, eax

    mov eax, col
    add eax, deltaCol
    mov currentCol, eax

    mov foundOpponent, 0

KingCaptureLoop:

    ; Проверяем границы доски.

    .if currentRow < 0
        jmp KingCaptureFailed
    .endif

    .if currentRow >= BOARD_SIZE
        jmp KingCaptureFailed
    .endif

    .if currentCol < 0
        jmp KingCaptureFailed
    .endif

    .if currentCol >= BOARD_SIZE
        jmp KingCaptureFailed
    .endif

    ; Получаем содержимое клетки.

    invoke BoardGetCell, pGame, currentRow, currentCol

    ; Свободная клетка.

    .if eax == CELL_EMPTY

        ; Если противник уже найден,
        ; значит есть место для приземления.

        .if foundOpponent == 1
            mov eax, 1
            ret
        .endif

        jmp KingCaptureNextCell

    .endif

    ; Если встретили шашку противника.

    .if eax == opponentMan || eax == opponentKing

        ; Вторая шашка на этой диагонали
        ; не может быть перепрыгнута.

        .if foundOpponent == 1
            jmp KingCaptureFailed
        .endif

        mov foundOpponent, 1
        jmp KingCaptureNextCell

    .endif

    ; Своя шашка блокирует диагональ.

    jmp KingCaptureFailed

KingCaptureNextCell:

    mov eax, currentRow
    add eax, deltaRow
    mov currentRow, eax

    mov eax, currentCol
    add eax, deltaCol
    mov currentCol, eax

    jmp KingCaptureLoop

KingCaptureFailed:

    xor eax, eax
    ret

RulesCheckKingCaptureDirection endp


;----------------------------------------
; RulesHasCapture
;
; Проверяет возможность взятия шашкой
; текущего игрока.
;
; Поддерживаются:
; - простые шашки;
; - дамки.
;
; EAX = 1 - взятие возможно
; EAX = 0 - взятие невозможно
;----------------------------------------

RulesHasCapture proc uses ebx esi edi \
    pGame:ptr GameState, \
    row:DWORD, col:DWORD

    LOCAL sourceCell:DWORD
    LOCAL opponentMan:DWORD
    LOCAL opponentKing:DWORD
    LOCAL ownMan:DWORD
    LOCAL ownKing:DWORD

    ; Проверка указателя.

    .if pGame == 0
        xor eax, eax
        ret
    .endif

    ; Проверка координат.

    .if row >= BOARD_SIZE
        xor eax, eax
        ret
    .endif

    .if col >= BOARD_SIZE
        xor eax, eax
        ret
    .endif

    ; Получаем содержимое исходной клетки.

    invoke BoardGetCell, pGame, row, col
    mov sourceCell, eax

    ; Определяем типы шашек игроков.

    mov ebx, pGame
    mov esi, [ebx].GameState.currentPlayer

    .if esi == PLAYER_WHITE

        mov ownMan, CELL_WHITE_MAN
        mov ownKing, CELL_WHITE_KING

        mov opponentMan, CELL_BLACK_MAN
        mov opponentKing, CELL_BLACK_KING

    .elseif esi == PLAYER_BLACK

        mov ownMan, CELL_BLACK_MAN
        mov ownKing, CELL_BLACK_KING

        mov opponentMan, CELL_WHITE_MAN
        mov opponentKing, CELL_WHITE_KING

    .else

        xor eax, eax
        ret

    .endif

    ; Проверяем принадлежность шашки игроку.
	
	mov eax, sourceCell

    .if eax != ownMan && eax != ownKing
        xor eax, eax
        ret
    .endif

    ;------------------------------------
    ; Проверка простой шашки
    ;------------------------------------
	
	mov eax, sourceCell

    .if eax == ownMan

        ; Вверх-влево.

        invoke RulesCheckCaptureDirection, \
            pGame, row, col, -1, -1, \
            opponentMan, opponentKing

        .if eax == 1
            ret
        .endif

        ; Вверх-вправо.

        invoke RulesCheckCaptureDirection, \
            pGame, row, col, -1, 1, \
            opponentMan, opponentKing

        .if eax == 1
            ret
        .endif

        ; Вниз-влево.

        invoke RulesCheckCaptureDirection, \
            pGame, row, col, 1, -1, \
            opponentMan, opponentKing

        .if eax == 1
            ret
        .endif

        ; Вниз-вправо.

        invoke RulesCheckCaptureDirection, \
            pGame, row, col, 1, 1, \
            opponentMan, opponentKing

        ret

    .endif

    ;------------------------------------
    ; Проверка дамки
    ;------------------------------------

    ; Вверх-влево.

    invoke RulesCheckKingCaptureDirection, \
        pGame, row, col, -1, -1, \
        opponentMan, opponentKing

    .if eax == 1
        ret
    .endif

    ; Вверх-вправо.

    invoke RulesCheckKingCaptureDirection, \
        pGame, row, col, -1, 1, \
        opponentMan, opponentKing

    .if eax == 1
        ret
    .endif

    ; Вниз-влево.

    invoke RulesCheckKingCaptureDirection, \
        pGame, row, col, 1, -1, \
        opponentMan, opponentKing

    .if eax == 1
        ret
    .endif

    ; Вниз-вправо.

    invoke RulesCheckKingCaptureDirection, \
        pGame, row, col, 1, 1, \
        opponentMan, opponentKing

    ret

RulesHasCapture endp


;----------------------------------------
; RulesHasAnyCapture
;
; Проверяет, может ли хотя бы одна шашка
; текущего игрока выполнить взятие.
;
; EAX = 1 - взятие существует
; EAX = 0 - взятия отсутствуют
;----------------------------------------

RulesHasAnyCapture proc uses ebx esi edi, \
    pGame:ptr GameState

    LOCAL row:DWORD
    LOCAL col:DWORD

    ; Проверяем указатель.

    .if pGame == 0
        xor eax, eax
        ret
    .endif

    ; Начинаем перебор строк.

    mov row, 0

CaptureRowLoop:

    .if row >= BOARD_SIZE
        xor eax, eax
        ret
    .endif

    mov col, 0

CaptureColLoop:

    .if col >= BOARD_SIZE
        jmp NextCaptureRow
    .endif

    ; Проверяем возможность взятия
    ; шашкой на текущей клетке.

    invoke RulesHasCapture, pGame, row, col

    .if eax == 1
        mov eax, 1
        ret
    .endif

    ; Следующая колонка.

    inc col
    jmp CaptureColLoop

NextCaptureRow:

    inc row
    jmp CaptureRowLoop

RulesHasAnyCapture endp


RulesIsValidMove proc uses ebx esi edi, \
    pGame:ptr GameState, \
    sourceRow:DWORD, sourceCol:DWORD, \
    targetRow:DWORD, targetCol:DWORD

    LOCAL sourceCell:DWORD
    LOCAL targetCell:DWORD

    LOCAL ownMan:DWORD
    LOCAL ownKing:DWORD
    LOCAL opponentMan:DWORD
    LOCAL opponentKing:DWORD

    LOCAL player:DWORD

    LOCAL rowDiff:DWORD
    LOCAL colDiff:DWORD

    LOCAL middleRow:DWORD
    LOCAL middleCol:DWORD

    LOCAL stepRow:DWORD
    LOCAL stepCol:DWORD

    LOCAL currentRow:DWORD
    LOCAL currentCol:DWORD

    LOCAL foundOpponent:DWORD
    LOCAL isCapture:DWORD

    ;------------------------------------
    ; Проверка указателя и координат
    ;------------------------------------

    .if pGame == 0
        xor eax, eax
        ret
    .endif

    .if sourceRow >= BOARD_SIZE
        xor eax, eax
        ret
    .endif

    .if sourceCol >= BOARD_SIZE
        xor eax, eax
        ret
    .endif

    .if targetRow >= BOARD_SIZE
        xor eax, eax
        ret
    .endif

    .if targetCol >= BOARD_SIZE
        xor eax, eax
        ret
    .endif

    ;------------------------------------
    ; Проверка продолжения серии
    ;------------------------------------

    mov ebx, pGame
    mov eax, [ebx].GameState.captureInProgress

    .if eax == 1

        mov eax, sourceRow

        .if eax != [ebx].GameState.captureRow
            xor eax, eax
            ret
        .endif

        mov eax, sourceCol

        .if eax != [ebx].GameState.captureCol
            xor eax, eax
            ret
        .endif

    .endif

    ;------------------------------------
    ; Нельзя ходить в ту же клетку
    ;------------------------------------

    mov eax, sourceRow
    mov ebx, sourceCol

    .if eax == targetRow && ebx == targetCol
        xor eax, eax
        ret
    .endif

    ;------------------------------------
    ; Определяем текущего игрока
    ;------------------------------------

    mov ebx, pGame
    mov eax, [ebx].GameState.currentPlayer
    mov player, eax

    .if eax == PLAYER_WHITE

        mov ownMan, CELL_WHITE_MAN
        mov ownKing, CELL_WHITE_KING

        mov opponentMan, CELL_BLACK_MAN
        mov opponentKing, CELL_BLACK_KING

    .elseif eax == PLAYER_BLACK

        mov ownMan, CELL_BLACK_MAN
        mov ownKing, CELL_BLACK_KING

        mov opponentMan, CELL_WHITE_MAN
        mov opponentKing, CELL_WHITE_KING

    .else

        xor eax, eax
        ret

    .endif

    ;------------------------------------
    ; Проверяем исходную клетку
    ;------------------------------------

    invoke BoardGetCell, pGame, sourceRow, sourceCol

    mov sourceCell, eax

    .if eax != ownMan && eax != ownKing
        xor eax, eax
        ret
    .endif

    ;------------------------------------
    ; Проверяем целевую клетку
    ;------------------------------------

    invoke BoardGetCell, pGame, targetRow, targetCol

    mov targetCell, eax

    .if eax != CELL_EMPTY
        xor eax, eax
        ret
    .endif

    ;------------------------------------
    ; Вычисляем разницу координат
    ;------------------------------------

    mov eax, sourceRow

    .if eax > targetRow
        sub eax, targetRow
    .else
        mov eax, targetRow
        sub eax, sourceRow
    .endif

    mov rowDiff, eax

    mov eax, sourceCol

    .if eax > targetCol
        sub eax, targetCol
    .else
        mov eax, targetCol
        sub eax, sourceCol
    .endif

    mov colDiff, eax

    ; Любой ход должен быть диагональным.

    mov eax, rowDiff

    .if eax != colDiff
        xor eax, eax
        ret
    .endif

    ;------------------------------------
    ; Проверка простой шашки
    ;------------------------------------

    mov eax, sourceCell

    .if eax == ownMan

        ; Обычный ход на одну клетку.

        .if rowDiff == 1

            ; Белые движутся вверх.

            .if player == PLAYER_WHITE

                mov eax, targetRow

                .if eax >= sourceRow
                    xor eax, eax
                    ret
                .endif

            ; Чёрные движутся вниз.

            .else

                mov eax, targetRow

                .if eax <= sourceRow
                    xor eax, eax
                    ret
                .endif

            .endif

            mov isCapture, 0

        ; Взятие на две клетки.

        .elseif rowDiff == 2

            mov eax, sourceRow
            add eax, targetRow
            shr eax, 1
            mov middleRow, eax

            mov eax, sourceCol
            add eax, targetCol
            shr eax, 1
            mov middleCol, eax

            invoke BoardGetCell, pGame, middleRow, middleCol

            .if eax != opponentMan && eax != opponentKing
                xor eax, eax
                ret
            .endif

            mov isCapture, 1

        .else

            xor eax, eax
            ret

        .endif

    ;------------------------------------
    ; Проверка дамки
    ;------------------------------------

    .else

        ; Определяем направление движения.

        mov eax, targetRow

        .if eax > sourceRow
            mov stepRow, 1
        .else
            mov stepRow, -1
        .endif

        mov eax, targetCol

        .if eax > sourceCol
            mov stepCol, 1
        .else
            mov stepCol, -1
        .endif

        ; Начинаем со следующей клетки.

        mov eax, sourceRow
        add eax, stepRow
        mov currentRow, eax

        mov eax, sourceCol
        add eax, stepCol
        mov currentCol, eax

        mov foundOpponent, 0

KingMovePathLoop:

        ; Достигли целевой клетки.

        mov eax, currentRow
        mov ebx, currentCol

        .if eax == targetRow && ebx == targetCol
            jmp KingMovePathDone
        .endif

        ; Проверяем границы.

        mov eax, currentRow

        .if eax >= BOARD_SIZE
            xor eax, eax
            ret
        .endif

        mov eax, currentCol

        .if eax >= BOARD_SIZE
            xor eax, eax
            ret
        .endif

        ; Получаем содержимое клетки.

        invoke BoardGetCell, pGame, currentRow, currentCol

        ; Пустая клетка не препятствует движению.

        .if eax == CELL_EMPTY

            jmp KingMoveNextCell

        ; Обнаружена шашка противника.

        .elseif eax == opponentMan || eax == opponentKing

            ; За один ход дамка может взять
            ; только одну шашку.

            .if foundOpponent == 1
                xor eax, eax
                ret
            .endif

            mov foundOpponent, 1

            jmp KingMoveNextCell

        ; Своя шашка блокирует диагональ.

        .else

            xor eax, eax
            ret

        .endif

KingMoveNextCell:

        ; Переходим к следующей клетке.

        mov eax, currentRow
        add eax, stepRow
        mov currentRow, eax

        mov eax, currentCol
        add eax, stepCol
        mov currentCol, eax

        jmp KingMovePathLoop

KingMovePathDone:

        mov eax, foundOpponent
        mov isCapture, eax

    .endif

    ;------------------------------------
    ; Во время серии разрешено только взятие
    ;------------------------------------

    mov ebx, pGame
    mov eax, [ebx].GameState.captureInProgress

    .if eax == 1

        mov eax, isCapture

        .if eax == 0
            xor eax, eax
            ret
        .endif

    .endif

    ;------------------------------------
    ; Проверка обязательного взятия
    ;------------------------------------

    invoke RulesHasAnyCapture, pGame

    ; Если взятие где-либо доступно,
    ; тихий ход запрещён.

    .if eax == 1

        .if isCapture == 0
            xor eax, eax
            ret
        .endif

    .endif

    ;------------------------------------
    ; Все проверки пройдены
    ;------------------------------------

    mov eax, 1
    ret

RulesIsValidMove endp


;----------------------------------------
; Проверка наличия хотя бы одного
; допустимого хода у текущего игрока
;
; Аргументы:
; pGame - игровое состояние
;
; Возвращает:
; EAX = 1 - ход существует
; EAX = 0 - ходов нет
;----------------------------------------

RulesHasAnyMove proc uses ebx esi edi, \
    pGame:ptr GameState

    LOCAL row:DWORD
    LOCAL col:DWORD
    LOCAL targetRow:DWORD
    LOCAL targetCol:DWORD

    ; Проверка указателя.

    .if pGame == 0
        xor eax, eax
        ret
    .endif

    mov row, 0

AnyMoveSourceRowLoop:

    mov eax, row

    .if eax >= BOARD_SIZE
        jmp AnyMoveNotFound
    .endif

    mov col, 0

AnyMoveSourceColLoop:

    mov eax, col

    .if eax >= BOARD_SIZE
        jmp AnyMoveNextSourceRow
    .endif

    ; Перебираем все целевые строки.

    mov targetRow, 0

AnyMoveTargetRowLoop:

    mov eax, targetRow

    .if eax >= BOARD_SIZE
        jmp AnyMoveNextSourceCol
    .endif

    ; Перебираем все целевые столбцы.

    mov targetCol, 0

AnyMoveTargetColLoop:

    mov eax, targetCol

    .if eax >= BOARD_SIZE
        jmp AnyMoveNextTargetRow
    .endif

    ; Проверяем возможный ход.

    invoke RulesIsValidMove, pGame, \
        row, col, targetRow, targetCol

    .if eax == 1
        mov eax, 1
        ret
    .endif

    inc targetCol

    jmp AnyMoveTargetColLoop

AnyMoveNextTargetRow:

    inc targetRow

    jmp AnyMoveTargetRowLoop

AnyMoveNextSourceCol:

    inc col

    jmp AnyMoveSourceColLoop

AnyMoveNextSourceRow:

    inc row

    jmp AnyMoveSourceRowLoop

AnyMoveNotFound:

    xor eax, eax
    ret

RulesHasAnyMove endp


;----------------------------------------
; RulesHasMoveFrom
;
; Проверяет, существует ли хотя бы один
; допустимый ход из указанной клетки.
;
; Использует RulesIsValidMove, поэтому
; учитывает обязательное взятие и серию.
;
; EAX = 1 - допустимый ход существует
; EAX = 0 - допустимых ходов нет
;----------------------------------------

RulesHasMoveFrom proc uses ebx esi edi, \
    pGame:ptr GameState, \
    sourceRow:DWORD, sourceCol:DWORD

    LOCAL targetRow:DWORD
    LOCAL targetCol:DWORD

    ; Проверяем указатель.

    .if pGame == 0
        xor eax, eax
        ret
    .endif

    ; Перебираем все целевые строки.

    mov targetRow, 0

MoveFromTargetRowLoop:

    mov eax, targetRow

    .if eax >= BOARD_SIZE
        jmp MoveFromNotFound
    .endif

    ; Перебираем все целевые столбцы.

    mov targetCol, 0

MoveFromTargetColLoop:

    mov eax, targetCol

    .if eax >= BOARD_SIZE
        jmp MoveFromNextTargetRow
    .endif

    ; Проверяем ход из заданной клетки
    ; в текущую целевую клетку.

    invoke RulesIsValidMove, pGame, \
        sourceRow, sourceCol, \
        targetRow, targetCol

    .if eax == 1
        mov eax, 1
        ret
    .endif

    inc targetCol

    jmp MoveFromTargetColLoop

MoveFromNextTargetRow:

    inc targetRow

    jmp MoveFromTargetRowLoop

MoveFromNotFound:

    xor eax, eax
    ret

RulesHasMoveFrom endp


end
