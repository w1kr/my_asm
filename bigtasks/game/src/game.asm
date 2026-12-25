;----------------------------------------
; game.asm
; Модуль управления игровым состоянием
;----------------------------------------

.686
.model flat, stdcall
option casemap:none

include c:\masm32\include\windows.inc
include c:\masm32\include\kernel32.inc

include checkers.inc

.code

;----------------------------------------
; Создание игрового состояния
;
; Возвращает:
; EAX - указатель на GameState
;      NULL при ошибке
;----------------------------------------

GameCreate proc
    local hHeap:HANDLE
    local pGame:ptr GameState

    invoke GetProcessHeap
    mov [hHeap], eax
    .if eax == NULL
        xor eax, eax
        ret
    .endif

    invoke HeapAlloc, [hHeap], HEAP_ZERO_MEMORY, sizeof(GameState)
    mov [pGame], eax
    .if eax == NULL
        xor eax, eax
        ret
    .endif

    mov eax, [pGame]
    mov [eax].GameState.currentPlayer, PLAYER_WHITE
    mov [eax].GameState.gameStatus, GAME_STATUS_RUNNING
    mov [eax].GameState.captureInProgress, 0
    mov [eax].GameState.captureRow, 0
    mov [eax].GameState.captureCol, 0

	mov [eax].GameState.gameDuration, 	DEFAULT_GAME_DURATION
    mov [eax].GameState.whiteTime, 		DEFAULT_GAME_DURATION
    mov [eax].GameState.blackTime, 		DEFAULT_GAME_DURATION

    invoke BoardInitialize, [pGame]

    mov eax, [pGame]
    ret
GameCreate endp


;----------------------------------------
; Уничтожение игрового состояния
;
; Аргументы:
; pGame - указатель на GameState
;----------------------------------------

GameDestroy proc pGame:ptr GameState

    local hHeap:HANDLE

    .if [pGame] == NULL
        ret
    .endif

    invoke GetProcessHeap
    mov [hHeap], eax

    .if eax != NULL
        invoke HeapFree, [hHeap], 0, [pGame]
    .endif

    ret

GameDestroy endp


;----------------------------------------
; Сброс игрового состояния
;
; Возвращает игру в начальное состояние,
; не создавая новый объект GameState.
;
; Аргументы:
; pGame - указатель на GameState
;----------------------------------------

GameReset proc pGame:ptr GameState

    .if [pGame] == NULL
        ret
    .endif

    ; Получаем указатель на GameState.
    mov eax, [pGame]

    ; Возвращаем первый ход белым.
    mov [eax].GameState.currentPlayer, PLAYER_WHITE

    ; Возобновляем состояние новой партии.
    mov [eax].GameState.gameStatus, GAME_STATUS_RUNNING

    ; Сбрасываем состояние серии взятий.
    mov [eax].GameState.captureInProgress, 0
    mov [eax].GameState.captureRow, 0
    mov [eax].GameState.captureCol, 0

    ; Восстанавливаем исходное время игроков.
    mov ecx, [eax].GameState.gameDuration
    mov [eax].GameState.whiteTime, ecx
    mov [eax].GameState.blackTime, ecx

    ; Расставляем шашки на начальные позиции.
    invoke BoardInitialize, pGame

    ret

GameReset endp


;----------------------------------------
; Обработка одного тика игрового таймера
;
; Аргументы:
; pGame - указатель на GameState
;
; Возвращает:
; EAX = PLAYER_NONE  - игра продолжается
; EAX = PLAYER_WHITE - победили белые
; EAX = PLAYER_BLACK - победили чёрные
;----------------------------------------

GameTick proc uses ebx, pGame:ptr GameState

    ;------------------------------------
    ; Проверяем указатель
    ;------------------------------------

    mov ebx, pGame

    .if ebx == NULL
        mov eax, PLAYER_NONE
        ret
    .endif

    ;------------------------------------
    ; Проверяем состояние игры
    ;------------------------------------

    .if [ebx].GameState.gameStatus != GAME_STATUS_RUNNING
        mov eax, PLAYER_NONE
        ret
    .endif

    ;------------------------------------
    ; Обрабатываем время текущего игрока
    ;------------------------------------

    mov eax, [ebx].GameState.currentPlayer

    .if eax == PLAYER_WHITE

        ; Проверяем, не закончилось ли время.

        .if [ebx].GameState.whiteTime == 0

            mov [ebx].GameState.gameStatus, GAME_STATUS_FINISHED

            mov eax, PLAYER_BLACK
            ret

        .endif

        ; Уменьшаем время белых.

        dec [ebx].GameState.whiteTime

        ; Проверяем окончание времени.

        .if [ebx].GameState.whiteTime == 0

            mov [ebx].GameState.gameStatus, GAME_STATUS_FINISHED

            mov eax, PLAYER_BLACK
            ret

        .endif

    .elseif eax == PLAYER_BLACK

        ; Проверяем, не закончилось ли время.

        .if [ebx].GameState.blackTime == 0

            mov [ebx].GameState.gameStatus, GAME_STATUS_FINISHED

            mov eax, PLAYER_WHITE
            ret

        .endif

        ; Уменьшаем время чёрных.

        dec [ebx].GameState.blackTime

        ; Проверяем окончание времени.

        .if [ebx].GameState.blackTime == 0

            mov [ebx].GameState.gameStatus, GAME_STATUS_FINISHED

            mov eax, PLAYER_WHITE
            ret

        .endif

    .endif

    ;------------------------------------
    ; Игра продолжается
    ;------------------------------------

    mov eax, PLAYER_NONE
    ret

GameTick endp


;----------------------------------------
; Выполнение игрового хода
;
; Возвращает:
; EAX = 1 - ход выполнен
; EAX = 0 - ход недопустим
;----------------------------------------

GameMakeMove proc uses ebx esi edi, \
    pGame:ptr GameState, \
    sourceRow:DWORD, sourceCol:DWORD, \
    targetRow:DWORD, targetCol:DWORD

    LOCAL sourceCell:DWORD
    LOCAL newCell:DWORD

    LOCAL player:DWORD
    LOCAL opponentMan:DWORD
    LOCAL opponentKing:DWORD

    LOCAL isCapture:DWORD

    LOCAL capturedRow:DWORD
    LOCAL capturedCol:DWORD

    LOCAL stepRow:DWORD
    LOCAL stepCol:DWORD

    LOCAL currentRow:DWORD
    LOCAL currentCol:DWORD

    ;------------------------------------
    ; Проверка состояния игры
    ;------------------------------------

    .if pGame == NULL
        xor eax, eax
        ret
    .endif

    mov ebx, pGame

    .if [ebx].GameState.gameStatus != GAME_STATUS_RUNNING
        xor eax, eax
        ret
    .endif

    ;------------------------------------
    ; Проверка допустимости хода
    ;------------------------------------

    invoke RulesIsValidMove, pGame, \
        sourceRow, sourceCol, targetRow, targetCol

    .if eax == 0
        xor eax, eax
        ret
    .endif

    ;------------------------------------
    ; Получаем текущего игрока
    ;------------------------------------

    mov ebx, pGame
    mov eax, [ebx].GameState.currentPlayer
    mov player, eax

    .if eax == PLAYER_WHITE

        mov opponentMan, CELL_BLACK_MAN
        mov opponentKing, CELL_BLACK_KING

    .elseif eax == PLAYER_BLACK

        mov opponentMan, CELL_WHITE_MAN
        mov opponentKing, CELL_WHITE_KING

    .else

        xor eax, eax
        ret

    .endif

    ;------------------------------------
    ; Получаем исходную шашку
    ;------------------------------------

    invoke BoardGetCell, pGame, sourceRow, sourceCol

    mov sourceCell, eax
    mov newCell, eax

    mov isCapture, 0

    ;------------------------------------
    ; Определяем направление движения
    ;------------------------------------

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

    ;------------------------------------
    ; Определяем наличие взятия
    ;------------------------------------

    mov eax, sourceCell

    .if eax == CELL_WHITE_MAN || eax == CELL_BLACK_MAN

        ; Простая шашка берет через одну клетку.

        mov eax, sourceRow
        add eax, targetRow
        shr eax, 1
        mov capturedRow, eax

        mov eax, sourceCol
        add eax, targetCol
        shr eax, 1
        mov capturedCol, eax

        mov eax, sourceRow

        .if eax > targetRow
            sub eax, targetRow
        .else
            mov eax, targetRow
            sub eax, sourceRow
        .endif

        .if eax == 2
            mov isCapture, 1
        .endif

    .else

        ; Дамка может взять шашку на любом
        ; расстоянии по диагонали.

        mov eax, sourceRow
        add eax, stepRow
        mov currentRow, eax

        mov eax, sourceCol
        add eax, stepCol
        mov currentCol, eax

KingCaptureSearch:

        mov eax, currentRow
        mov ebx, currentCol

        .if eax == targetRow && ebx == targetCol
            jmp KingCaptureSearchDone
        .endif

        invoke BoardGetCell, pGame, currentRow, currentCol

        .if eax == opponentMan || eax == opponentKing

            mov eax, currentRow
            mov capturedRow, eax

            mov eax, currentCol
            mov capturedCol, eax

            mov isCapture, 1

        .endif

        mov eax, currentRow
        add eax, stepRow
        mov currentRow, eax

        mov eax, currentCol
        add eax, stepCol
        mov currentCol, eax

        jmp KingCaptureSearch

KingCaptureSearchDone:

    .endif

    ;------------------------------------
    ; Проверка превращения в дамку
    ;------------------------------------

    mov eax, sourceCell

    .if eax == CELL_WHITE_MAN

        mov eax, targetRow

        .if eax == 0
            mov newCell, CELL_WHITE_KING
        .endif

    .elseif eax == CELL_BLACK_MAN

        mov eax, targetRow

        .if eax == BOARD_SIZE - 1
            mov newCell, CELL_BLACK_KING
        .endif

    .endif

    ;------------------------------------
    ; Записываем шашку в целевую клетку
    ;------------------------------------

    invoke BoardSetCell, pGame, \
        targetRow, targetCol, newCell

    .if eax == 0
        xor eax, eax
        ret
    .endif

    ;------------------------------------
    ; Очищаем исходную клетку
    ;------------------------------------

    invoke BoardClearCell, pGame, sourceRow, sourceCol

    .if eax == 0
        xor eax, eax
        ret
    .endif

    ;------------------------------------
    ; Удаляем побитую шашку
    ;------------------------------------

    mov eax, isCapture

    .if eax == 1

        invoke BoardClearCell, pGame, \
            capturedRow, capturedCol

        .if eax == 0
            xor eax, eax
            ret
        .endif

    .endif

    ;------------------------------------
    ; Проверяем продолжение серии
    ;------------------------------------

    mov eax, isCapture

    .if eax == 1

        invoke RulesHasCapture, pGame, targetRow, targetCol

        .if eax == 1

            ; Серия продолжается.

            mov ebx, pGame

            mov [ebx].GameState.captureInProgress, 1
            mov eax, targetRow
            mov [ebx].GameState.captureRow, eax

            mov eax, targetCol
            mov [ebx].GameState.captureCol, eax

            mov eax, 1
            ret

        .endif

    .endif

    ;------------------------------------
    ; Серия завершена.
    ; Сбрасываем её состояние.
    ;------------------------------------

    mov ebx, pGame

    mov [ebx].GameState.captureInProgress, 0
    mov [ebx].GameState.captureRow, 0
    mov [ebx].GameState.captureCol, 0

        ;------------------------------------
    ; Передаём ход сопернику
    ;------------------------------------

    mov eax, player

    .if eax == PLAYER_WHITE

        mov [ebx].GameState.currentPlayer, PLAYER_BLACK

    .else

        mov [ebx].GameState.currentPlayer, PLAYER_WHITE

    .endif

    ;------------------------------------
    ; Проверяем наличие ходов у соперника
    ;------------------------------------

    invoke RulesHasAnyMove, pGame

    .if eax == 0

        mov ebx, pGame
        mov [ebx].GameState.gameStatus, GAME_STATUS_FINISHED

    .endif

    mov eax, 1
    ret

GameMakeMove endp

end
