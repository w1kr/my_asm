;----------------------------------------
; board.asm
;----------------------------------------

.686
.model flat, stdcall
option casemap:none

include c:\masm32\include\windows.inc
include checkers.inc

.code

; -------------------------------------------------
; BoardInitialize
; Заполняет игровое поле начальными шашками.
; -------------------------------------------------

BoardInitialize proc pGame:ptr GameState
    local row:DWORD
    local col:DWORD
    local cellIndex:DWORD
    local cellValue:DWORD
    local pCells:DWORD

    .if [pGame] == NULL
        ret
    .endif

    ; Получаем адрес массива клеток
    mov eax, [pGame]
    lea edx, [eax].GameState.boardCells
    mov [pCells], edx

    mov [row], 0

    .while [row] < BOARD_SIZE
        mov [col], 0

        .while [col] < BOARD_SIZE
            ; Индекс клетки = row * 8 + col
            mov eax, [row]
            imul eax, BOARD_SIZE
            add eax, [col]
            mov [cellIndex], eax

            ; По умолчанию клетка пустая
            mov [cellValue], CELL_EMPTY

            ; Шашки располагаются только
            ; на тёмных клетках
            mov eax, [row]
            add eax, [col]
            and eax, 1

            .if eax == 1

                ; Верхние три ряда - чёрные
                .if [row] < 3
                    mov [cellValue], CELL_BLACK_MAN

                ; Нижние три ряда - белые
                .elseif [row] >= 5
                    mov [cellValue], CELL_WHITE_MAN
                .endif

            .endif

            ; Записываем значение в массив
            mov eax, [cellIndex]
            mov edx, [pCells]
            mov ecx, [cellValue]
            mov [edx+eax*4], ecx

            inc [col]
        .endw

        inc [row]
    .endw

    ret
BoardInitialize endp


; -------------------------------------------------
; BoardGetCell
; Возвращает содержимое клетки.
;
; Аргументы:
; pGame - указатель на состояние игры
; row   - строка от 0 до 7
; col   - столбец от 0 до 7
;
; Результат:
; EAX = тип шашки или CELL_EMPTY.
; При неправильных координатах возвращает 0.
; -------------------------------------------------

BoardGetCell proc pGame:ptr GameState, row:DWORD, col:DWORD

    local cellIndex:DWORD

    .if [pGame] == NULL
        xor eax, eax
        ret
    .endif

    .if [row] >= BOARD_SIZE
        xor eax, eax
        ret
    .endif

    .if [col] >= BOARD_SIZE
        xor eax, eax
        ret
    .endif

    ; Вычисляем индекс
    mov eax, [row]
    imul eax, BOARD_SIZE
    add eax, [col]
    mov [cellIndex], eax

    ; Получаем значение клетки
    mov ecx, [cellIndex]
    mov eax, [pGame]
    mov eax, [eax].GameState.boardCells[ecx*4]

    ret
BoardGetCell endp


; -------------------------------------------------
; BoardSetCell
; Записывает значение в указанную клетку.
;
; Аргументы:
; pGame     - указатель на состояние игры
; row       - строка от 0 до 7
; col       - столбец от 0 до 7
; cellValue - значение CELL_*
;
; Результат:
; EAX = 1 - успешно
; EAX = 0 - ошибка
; -------------------------------------------------

BoardSetCell proc pGame:ptr GameState, \
    row:DWORD, col:DWORD, cellValue:DWORD

    local cellIndex:DWORD

    ; Проверяем указатель
    .if [pGame] == NULL
        xor eax, eax
        ret
    .endif

    ; Проверяем координаты
    .if [row] >= BOARD_SIZE
        xor eax, eax
        ret
    .endif

    .if [col] >= BOARD_SIZE
        xor eax, eax
        ret
    .endif

    ; Проверяем допустимое значение клетки
    .if [cellValue] > CELL_BLACK_KING
        xor eax, eax
        ret
    .endif

    ; Вычисляем индекс клетки
    mov eax, [row]
    imul eax, BOARD_SIZE
    add eax, [col]
    mov [cellIndex], eax

    ; Записываем значение
    mov ecx, [cellIndex]
    mov eax, [pGame]
    mov edx, [cellValue]

    mov [eax].GameState.boardCells[ecx*4], edx

    ; Успешное выполнение
    mov eax, 1

    ret
BoardSetCell endp


; -------------------------------------------------
; BoardClearCell
; Очищает указанную клетку.
;
; Аргументы:
; pGame - указатель на состояние игры
; row   - строка от 0 до 7
; col   - столбец от 0 до 7
;
; Результат:
; EAX = 1 - успешно
; EAX = 0 - ошибка
; -------------------------------------------------

BoardClearCell proc pGame:ptr GameState, \
    row:DWORD, col:DWORD

    invoke BoardSetCell, pGame, row, col, CELL_EMPTY

    ret
BoardClearCell endp

end
