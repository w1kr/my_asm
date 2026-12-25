;----------------------------------------
; board_view.asm
;----------------------------------------

.686
.model flat, stdcall
option casemap:none

include c:\masm32\include\windows.inc
include c:\masm32\include\gdi32.inc
include c:\masm32\include\user32.inc
include c:\masm32\include\kernel32.inc
include checkers.inc

.code

BoardCalculateLayout proc uses edi edx, hwnd:HWND, pLayout:ptr BoardLayout
    local rc:RECT
    local clientWidth:DWORD
    local clientHeight:DWORD
    local availableHeight:DWORD
    local boardSize:DWORD
    local cellSize:DWORD
    local panelHeight:DWORD
    local totalHeight:DWORD

    ; Проверяем указатель на структуру
    mov eax,pLayout
    .if eax == 0
        xor eax,eax
        ret
    .endif

    ; Обнуляем результат
    mov edi,pLayout
    assume edi:ptr BoardLayout

    mov [edi].BoardLayout.boardX,0
    mov [edi].BoardLayout.boardY,0
    mov [edi].BoardLayout.boardSize,0
    mov [edi].BoardLayout.cellSize,0
    mov [edi].BoardLayout.pieceSize,0
    mov [edi].BoardLayout.panelTopX,0
    mov [edi].BoardLayout.panelTopY,0
    mov [edi].BoardLayout.panelBottomX,0
    mov [edi].BoardLayout.panelBottomY,0
    mov [edi].BoardLayout.panelWidth,0
    mov [edi].BoardLayout.panelHeight,0

    assume edi:nothing

    ; Получаем клиентскую область
    invoke GetClientRect,hwnd,addr rc

    mov eax,rc.right
    sub eax,rc.left
    mov clientWidth,eax

    mov eax,rc.bottom
    sub eax,rc.top
    mov clientHeight,eax

    ; Проверяем минимальные размеры
    .if clientWidth < 80
        xor eax,eax
        ret
    .endif

    .if clientHeight < 100
        xor eax,eax
        ret
    .endif

    ; Небольшие внешние отступы
    mov eax,clientWidth
    sub eax,20

    mov ecx,clientHeight
    sub ecx,20

    ; По высоте резервируем:
    ; доска + две панели.
    ; panelHeight = boardSize / BOARD_SIZE.
    ; totalHeight = boardSize + 2 * panelHeight.
    ;
    ; Следовательно, boardSize <= availableHeight * 4 / 5.

    mov availableHeight,ecx

    mov eax,availableHeight
    mov ecx,4
    mul ecx
    mov ecx,5
    div ecx

    ; Выбираем меньшую сторону
    mov ecx, clientWidth
    sub ecx, 20

    .if eax < ecx
        mov boardSize, eax
    .else
        mov boardSize, ecx
    .endif

    ; Размер доски должен быть кратен 8
    mov eax,boardSize
    xor edx,edx
    mov ecx, BOARD_SIZE
    div ecx

    mov cellSize,eax

    .if cellSize == 0
        xor eax,eax
        ret
    .endif

    mov eax, cellSize
    imul eax, BOARD_SIZE
    mov boardSize, eax

    ; Высота панели равна размеру клетки
    mov eax,cellSize
    mov panelHeight,eax

    ; Общая высота композиции
    mov eax,boardSize
    mov ecx,panelHeight
    lea eax,[eax+ecx*2]
    mov totalHeight,eax

    ; Центрируем композицию по вертикали
    mov eax,clientHeight
    sub eax,totalHeight
    shr eax,1

    ; Верхняя панель
    mov edx,pLayout
    mov [edx].BoardLayout.panelTopY,eax

    ; Доска располагается после верхней панели
    add eax,panelHeight
    mov [edx].BoardLayout.boardY,eax

    ; Нижняя панель располагается после доски
    add eax,boardSize
    mov [edx].BoardLayout.panelBottomY,eax

    ; Центрирование по горизонтали
    mov eax,clientWidth
    sub eax,boardSize
    shr eax,1

    mov [edx].BoardLayout.boardX,eax
    mov [edx].BoardLayout.panelTopX,eax
    mov [edx].BoardLayout.panelBottomX,eax

    ; Общие размеры
    mov eax,boardSize
    mov [edx].BoardLayout.boardSize,eax

    mov eax,cellSize
    mov [edx].BoardLayout.cellSize,eax

    mov [edx].BoardLayout.pieceSize,0

    mov eax,boardSize
    mov [edx].BoardLayout.panelWidth,eax

    mov eax,panelHeight
    mov [edx].BoardLayout.panelHeight,eax

    ; Размер шашки: 70% клетки
    mov eax,cellSize
    imul eax,7
    xor edx,edx
    mov ecx,10
    div ecx
    mov ecx,pLayout
    mov [ecx].BoardLayout.pieceSize,eax

    mov eax,1
    ret

BoardCalculateLayout endp


DrawBoard proc uses edi hwnd:HWND, hdc:HDC
    local layout:BoardLayout
    local boardSize:DWORD
    local cellSize:DWORD
    local startX:DWORD
    local startY:DWORD
    local row:DWORD
    local col:DWORD
    local cellRect:RECT
    local hLightBrush:HBRUSH
    local hDarkBrush:HBRUSH

    ; Получаем единую геометрию интерфейса
    invoke BoardCalculateLayout, hwnd, addr layout

    ; Если размеры окна недостаточны, выходим
    .if eax == 0
        ret
    .endif

    ; Получаем параметры доски
    lea edi,layout

    mov eax,[edi].BoardLayout.boardSize
    mov boardSize,eax

    mov eax,[edi].BoardLayout.cellSize
    mov cellSize,eax

    mov eax,[edi].BoardLayout.boardX
    mov startX,eax

    mov eax,[edi].BoardLayout.boardY
    mov startY,eax

    ; Проверяем размер клетки
    .if cellSize == 0
        ret
    .endif

    ; Создаём кисти для клеток
    invoke CreateSolidBrush, 00B4D7EBh
    mov hLightBrush,eax

    invoke CreateSolidBrush, 00324B6Eh
    mov hDarkBrush,eax

    ; Перебираем строки доски
    mov row,0

    .while row < BOARD_SIZE

        ; Перебираем столбцы
        mov col,0

        .while col < BOARD_SIZE

            ; Вычисляем левую координату клетки
            mov eax,col
            imul eax,cellSize
            add eax,startX
            mov cellRect.left,eax

            ; Вычисляем верхнюю координату клетки
            mov eax,row
            imul eax,cellSize
            add eax,startY
            mov cellRect.top,eax

            ; Правая координата
            mov eax,cellRect.left
            add eax,cellSize
            mov cellRect.right,eax

            ; Нижняя координата
            mov eax,cellRect.top
            add eax,cellSize
            mov cellRect.bottom,eax

            ; Выбираем цвет клетки
            mov eax,row
            add eax,col
            and eax,1

            .if eax == 0
                invoke FillRect, hdc, addr cellRect, hLightBrush
            .else
                invoke FillRect, hdc, addr cellRect, hDarkBrush
            .endif

            inc col
        .endw

        inc row
    .endw

    ; Освобождаем созданные кисти
    invoke DeleteObject, hLightBrush
    invoke DeleteObject, hDarkBrush

    ret
DrawBoard endp

end
