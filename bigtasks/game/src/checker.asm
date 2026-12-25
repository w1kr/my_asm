;----------------------------------------
; checker.asm
;----------------------------------------

.686
.model flat, stdcall
option casemap:none

include c:\masm32\include\windows.inc
include c:\masm32\include\user32.inc
include c:\masm32\include\gdi32.inc
include c:\masm32\include\kernel32.inc
include checkers.inc

.const
CheckerClassName db "CheckersCheckerWindow", 0
CheckerBlackBitmap db "black_checker.bmp", 0
CheckerWhiteBitmap db "white_checker.bmp", 0

CHECKER_BITMAP_SIZE equ 96
CHECKER_TRANSPARENT_COLOR equ 00FF00FFh


CheckerRegionErrorText db "Не удалось создать регион шашки", 0
CheckerRegionErrorTitle db "Ошибка BMP", 0

.code

; --------------------------------------------
; Регистрация класса дочернего окна шашки
; --------------------------------------------

RegisterCheckerClass proc hIns:HINSTANCE
    local wc:WNDCLASSEX

    mov wc.cbSize, sizeof(WNDCLASSEX)
    mov wc.style, CS_HREDRAW or CS_VREDRAW
    mov wc.lpfnWndProc, offset WndProcChecker
    mov wc.cbClsExtra, 0
    mov wc.cbWndExtra, sizeof(dword)

    mov eax, [hIns]
    mov wc.hInstance, eax

    mov wc.hIcon, NULL
    mov wc.hIconSm, NULL

    invoke LoadCursor, NULL, IDC_ARROW
    mov wc.hCursor, eax

    mov wc.hbrBackground, NULL
    mov wc.lpszMenuName, NULL
    mov wc.lpszClassName, offset CheckerClassName

    invoke RegisterClassEx, addr wc
    ret
RegisterCheckerClass endp



; -------------------------------------------------
; CreateCheckerRgn
;
; Создаёт регион шашки по прозрачности BMP.
;
; pFile      - имя BMP-файла
; targetSize - размер региона в пикселях
;
; Результат:
; EAX = HRGN или NULL при ошибке.
;
; Прозрачный цвет: RGB(255, 0, 255)
; -------------------------------------------------

CreateCheckerRgn proc uses esi edi pFile:ptr BYTE, targetSize:DWORD

    local hBitmap:HBITMAP
    local hdcMem:HDC
    local hOldBitmap:HBITMAP

    local bm:BITMAP

    local hRegion:HRGN
    local hPart:HRGN

    local x:DWORD
    local y:DWORD

    local srcX:DWORD
    local srcY:DWORD

    local runStart:DWORD
    local inRun:DWORD

    local pixelColor:DWORD

    ; Инициализация локальных переменных

    mov [hBitmap], NULL
    mov [hdcMem], NULL
    mov [hOldBitmap], NULL
    mov [hRegion], NULL
    mov [hPart], NULL

    ; Проверяем размер

    .if [targetSize] == 0
        xor eax, eax
        ret
    .endif

    ; --------------------------------------------
    ; 1. Загружаем BMP
    ; --------------------------------------------

    invoke LoadImage, NULL, [pFile], IMAGE_BITMAP, \
        0, 0, LR_LOADFROMFILE or LR_CREATEDIBSECTION

    mov [hBitmap], eax

    .if eax == NULL
        jmp CreateRegionError
    .endif

    ; --------------------------------------------
    ; 2. Получаем реальные размеры BMP
    ; --------------------------------------------

    invoke GetObject, [hBitmap], sizeof(BITMAP), addr bm

    .if eax == 0
        jmp CreateRegionError
    .endif

    .if bm.bmWidth <= 0 || bm.bmHeight <= 0
        jmp CreateRegionError
    .endif

    ; --------------------------------------------
    ; 3. Создаём совместимый контекст устройства
    ; --------------------------------------------

    invoke CreateCompatibleDC, NULL

    mov [hdcMem], eax

    .if eax == NULL
        jmp CreateRegionError
    .endif

    ; Выбираем BMP в контекст устройства

    invoke SelectObject, [hdcMem], [hBitmap]

    mov [hOldBitmap], eax

    .if eax == NULL || eax == -1
        jmp CreateRegionError
    .endif

    ; --------------------------------------------
    ; 4. Создаём пустой регион
    ; --------------------------------------------

    invoke CreateRectRgn, 0, 0, 0, 0

    mov [hRegion], eax

    .if eax == NULL
        jmp CreateRegionError
    .endif

    ; --------------------------------------------
    ; 5. Обрабатываем строки изображения
    ; --------------------------------------------

    mov [y], 0

    .while TRUE
		mov eax, [y]
		cmp eax, [targetSize]
		jae EndRegionRows

        ; Переводим координату Y
        ; из целевого изображения в исходное

        mov eax, [y]
        imul eax, bm.bmHeight

        xor edx, edx
        div [targetSize]

        mov [srcY], eax

        mov [x], 0
        mov [inRun], 0

        ; ----------------------------------------
        ; Обрабатываем пиксели строки
        ; ----------------------------------------

        .while TRUE
			mov eax, [x]
			cmp eax, [targetSize]
			ja EndRegionPixels

            ; Последняя итерация используется
            ; для завершения последнего участка

			mov eax, [x]
			
            .if eax < [targetSize]

                ; Переводим координату X
                ; в координаты исходного BMP

                mov eax, [x]
                imul eax, bm.bmWidth

                xor edx, edx
                div [targetSize]

                mov [srcX], eax

                ; Получаем цвет пикселя

                invoke GetPixel, [hdcMem], \
                    [srcX], [srcY]

                mov [pixelColor], eax

                ; Проверяем ошибку GetPixel

                .if eax == 0FFFFFFFFh
                    jmp CreateRegionError
                .endif

                ; Проверяем прозрачность

                mov eax, [pixelColor]

                .if eax != CHECKER_TRANSPARENT_COLOR

                    ; Начало непрозрачного участка

                    .if [inRun] == 0

                        mov eax, [x]
                        mov [runStart], eax

                        mov [inRun], 1

                    .endif

                .else

                    ; Обнаружен прозрачный пиксель.
                    ; Завершаем предыдущий участок.

                    .if [inRun] == 1
					
						mov eax, [y]
						inc eax

                        invoke CreateRectRgn, \
                            [runStart], [y], \
                            [x], eax

                        mov [hPart], eax

                        .if eax == NULL
                            jmp CreateRegionError
                        .endif

                        invoke CombineRgn, \
                            [hRegion], \
                            [hRegion], \
                            [hPart], \
                            RGN_OR

                        .if eax == ERROR
                            jmp CreateRegionError
                        .endif

                        invoke DeleteObject, [hPart]

                        mov [hPart], NULL

                        mov [inRun], 0

                    .endif

                .endif

            .else

                ; Последняя итерация:
                ; принудительно закрываем участок.

                .if [inRun] == 1

                    invoke CreateRectRgn, \
                        [runStart], [y], \
                        [x], [y] + 1

                    mov [hPart], eax

                    .if eax == NULL
                        jmp CreateRegionError
                    .endif

                    invoke CombineRgn, \
                        [hRegion], \
                        [hRegion], \
                        [hPart], \
                        RGN_OR

                    .if eax == ERROR
                        jmp CreateRegionError
                    .endif

                    invoke DeleteObject, [hPart]

                    mov [hPart], NULL

                    mov [inRun], 0

                .endif
            .endif

            inc [x]
        .endw
		
EndRegionPixels:
        inc [y]
    .endw
	
EndRegionRows:
    ; --------------------------------------------
    ; 6. Освобождаем временные ресурсы
    ; --------------------------------------------

    invoke SelectObject, [hdcMem], [hOldBitmap]

    invoke DeleteDC, [hdcMem]

    invoke DeleteObject, [hBitmap]

    ; Возвращаем созданный регион

    mov eax, [hRegion]

    ret

; --------------------------------------------
; Обработка ошибок
; --------------------------------------------

CreateRegionError:

    ; Удаляем временный прямоугольник

    .if [hPart] != NULL
        invoke DeleteObject, [hPart]
    .endif

    ; Удаляем результирующий регион

    .if [hRegion] != NULL
        invoke DeleteObject, [hRegion]
    .endif

    ; Восстанавливаем исходный объект DC

    .if [hdcMem] != NULL

        .if [hOldBitmap] != NULL && [hOldBitmap] != -1
            invoke SelectObject, [hdcMem], [hOldBitmap]
        .endif

        invoke DeleteDC, [hdcMem]

    .endif

    ; Освобождаем BMP

    .if [hBitmap] != NULL
        invoke DeleteObject, [hBitmap]
    .endif

    xor eax, eax
    ret

CreateCheckerRgn endp


; --------------------------------------------
; Создание дочерних окон для всех шашек
;
; При ошибке удаляет все уже созданные окна.
;
; Возвращает:
; EAX = 1 - успешно
; EAX = 0 - ошибка
; --------------------------------------------

CheckerCreateAll proc hwnd:HWND, pGame:ptr GameState

    local row:DWORD
    local col:DWORD
    local cellIndex:DWORD
    local cellType:DWORD
    local pData:DWORD
    local hIns:HINSTANCE
    local hHeap:DWORD
    local childHwnd:HWND
    local className[64]:BYTE

    mov [pData], NULL

    ; Получаем экземпляр приложения

    invoke GetWindowLong, [hwnd], GWL_HINSTANCE
    mov [hIns], eax

    ; Получаем кучу процесса

    invoke GetProcessHeap
    mov [hHeap], eax

    .if eax == NULL
        jmp CheckerCreateError
    .endif

    mov [row], 0

    ; Перебираем строки доски

    .while [row] < BOARD_SIZE

        mov [col], 0

        ; Перебираем столбцы доски

        .while [col] < BOARD_SIZE

            invoke BoardGetCell, [pGame], [row], [col]
            mov [cellType], eax

            .if eax != CELL_EMPTY

                ; Вычисляем ID окна:
                ; ID = row * BOARD_SIZE + col + 1

                mov eax, [row]
                imul eax, BOARD_SIZE
                add eax, [col]
                mov [cellIndex], eax

                ; Выделяем память для данных шашки

                invoke HeapAlloc, [hHeap], \
                    HEAP_ZERO_MEMORY, sizeof(CheckerWindowData)

                mov [pData], eax

                .if eax == NULL
                    jmp CheckerCreateError
                .endif

                ; Заполняем структуру

                mov eax, [pData]

                mov ecx, [row]
                mov [eax].CheckerWindowData.row, ecx

                mov ecx, [col]
                mov [eax].CheckerWindowData.col, ecx

                mov ecx, [cellType]
                mov [eax].CheckerWindowData.cellType, ecx

                ; Создаём дочернее окно шашки

                invoke CreateWindowEx, \
                    0, \
                    offset CheckerClassName, \
                    NULL, \
                    WS_CHILD or WS_VISIBLE or WS_CLIPSIBLINGS, \
                    0, 0, 10, 10, \
                    [hwnd], \
                    [cellIndex], \
                    [hIns], \
                    [pData]

                .if eax == NULL

                    ; Окно не создано.
                    ; Освобождаем данные вручную.

                    invoke HeapFree, [hHeap], 0, [pData]

                    mov [pData], NULL

                    jmp CheckerCreateError

                .endif

                ; Память теперь принадлежит созданному окну.
                ; Её освободит WM_NCDESTROY.

                mov [pData], NULL

            .endif

            inc [col]

        .endw

        inc [row]

    .endw

    ; Позиционируем созданные шашки

    invoke CheckerLayoutAll, [hwnd]

    mov eax, 1
    ret


; --------------------------------------------
; Обработка ошибки создания шашек
; --------------------------------------------

CheckerCreateError:

    ; Если осталась выделенная память,
    ; освобождаем её.

    .if [pData] != NULL

        .if [hHeap] != NULL
            invoke HeapFree, [hHeap], 0, [pData]
        .endif

        mov [pData], NULL

    .endif

    ; Начинаем поиск дочерних окон

    invoke GetWindow, [hwnd], GW_CHILD
    mov [childHwnd], eax


; --------------------------------------------
; Поиск и уничтожение окон шашек
; --------------------------------------------

CheckerCreateCleanupLoop:

    .if [childHwnd] == NULL
        jmp CheckerCreateCleanupDone
    .endif

    ; Получаем имя класса окна
    ; Используем отдельный выходной буфер

    invoke GetClassName, [childHwnd], \
        addr className, sizeof className

    .if eax != 0

        ; Проверяем класс окна

        invoke lstrcmp, addr className, \
            offset CheckerClassName

        .if eax == 0

            ; Уничтожаем окно шашки.
            ; WM_NCDESTROY освободит CheckerWindowData.

            invoke DestroyWindow, [childHwnd]

            .if eax != 0

                ; После успешного уничтожения
                ; начинаем поиск заново.

                invoke GetWindow, [hwnd], GW_CHILD
                mov [childHwnd], eax

                jmp CheckerCreateCleanupLoop

            .endif

        .endif

    .endif

    ; Переходим к следующему дочернему окну

    invoke GetWindow, [childHwnd], GW_HWNDNEXT
    mov [childHwnd], eax

    jmp CheckerCreateCleanupLoop


CheckerCreateCleanupDone:

    xor eax, eax
    ret

CheckerCreateAll endp



; --------------------------------------------
; Позиционирование всех шашек
; --------------------------------------------


; --------------------------------------------
; Позиционирование всех шашек
; Использует единую геометрию BoardCalculateLayout
; --------------------------------------------

CheckerLayoutAll proc hwnd:HWND
    local layout:BoardLayout
    local cellSize:DWORD
    local pieceSize:DWORD
    local startX:DWORD
    local startY:DWORD
    local childHwnd:HWND
    local pData:DWORD
    local x:DWORD
    local y:DWORD
    local hRegion:HRGN
    local regionResult:DWORD
    local className[BOARD_SIZE * BOARD_SIZE]:BYTE

    ; Получаем единую геометрию интерфейса
    invoke BoardCalculateLayout, [hwnd], addr layout

    ; Если размеры окна недостаточны, выходим
    .if eax == 0
        ret
    .endif

    ; Получаем параметры доски
    mov eax,layout.cellSize
    mov cellSize,eax

    mov eax,layout.pieceSize
    mov pieceSize,eax

    mov eax,layout.boardX
    mov startX,eax

    mov eax,layout.boardY
    mov startY,eax

    .if cellSize == 0 || pieceSize == 0
        ret
    .endif

    ; Перебираем дочерние окна
    invoke GetWindow, [hwnd], GW_CHILD
    mov childHwnd,eax

    .while childHwnd != NULL

        ; Получаем имя класса дочернего окна
        invoke GetClassName, childHwnd, \
            addr className, sizeof className

        .if eax != 0

            ; Проверяем, что это именно окно шашки
            invoke lstrcmp, addr className, \
                offset CheckerClassName

            .if eax == 0

                ; Получаем данные шашки
                invoke GetWindowLong, childHwnd, 0
                mov pData,eax

                .if eax != NULL

                    ; --------------------------------
                    ; Вычисляем координату X
                    ; --------------------------------

                    mov eax,pData
                    mov eax,[eax].CheckerWindowData.col

                    imul eax,cellSize
                    add eax,startX

                    ; Центрируем шашку в клетке
                    mov ecx,cellSize
                    sub ecx,pieceSize
                    shr ecx,1

                    add eax,ecx
                    mov x,eax

                    ; --------------------------------
                    ; Вычисляем координату Y
                    ; --------------------------------

                    mov eax,pData
                    mov eax,[eax].CheckerWindowData.row

                    imul eax,cellSize
                    add eax,startY
                    add eax,ecx

                    mov y,eax

                    ; --------------------------------
                    ; Перемещаем окно шашки
                    ; --------------------------------

                    invoke MoveWindow, childHwnd, \
                        x, y, pieceSize, pieceSize, TRUE

                    ; --------------------------------
                    ; Применяем регион шашки
                    ; --------------------------------

                    mov eax,pData
                    mov ecx,[eax].CheckerWindowData.regionSize

                    .if ecx != pieceSize

                        ; Выбираем изображение по типу шашки
                        mov eax,pData

                        .if [eax].CheckerWindowData.cellType == CELL_WHITE_MAN || \
                            [eax].CheckerWindowData.cellType == CELL_WHITE_KING

                            invoke CreateCheckerRgn, \
                                offset CheckerWhiteBitmap, pieceSize

                        .else

                            invoke CreateCheckerRgn, \
                                offset CheckerBlackBitmap, pieceSize

                        .endif

                        mov hRegion,eax

                        .if eax != NULL

                            invoke SetWindowRgn, \
                                childHwnd, hRegion, TRUE

                            mov regionResult,eax

                            .if eax != 0

                                ; Windows теперь владеет регионом
                                mov eax,pData
                                mov ecx,pieceSize

                                mov [eax].CheckerWindowData.regionSize,ecx

                            .else

                                ; Освобождаем регион самостоятельно
                                invoke DeleteObject,hRegion

                            .endif

                        .else

                            ; Ошибка создания региона
                            mov eax,pData
                            mov [eax].CheckerWindowData.regionSize,0

                        .endif
                    .endif
                .endif
            .endif
        .endif

        ; Переходим к следующему дочернему окну
        invoke GetWindow, childHwnd, GW_HWNDNEXT
        mov childHwnd,eax
    .endw

    ret
CheckerLayoutAll endp


; --------------------------------------------
; Перестроение всех дочерних окон шашек
;
; Удаляет старые окна шашек и создаёт новые
; на основании текущего GameState.boardCells.
;
; Возвращает:
; EAX = 1 - перестроение успешно
; EAX = 0 - ошибка
; --------------------------------------------

CheckerRebuildAll proc hwnd:HWND, pGame:ptr GameState

    local childHwnd:HWND
    local className[BOARD_SIZE * BOARD_SIZE]:BYTE

    ; Начинаем с первого дочернего окна

    invoke GetWindow, [hwnd], GW_CHILD
    mov [childHwnd], eax

    .while [childHwnd] != NULL

        ; Получаем имя класса дочернего окна

        invoke GetClassName, [childHwnd], \
            addr className, sizeof className

        .if eax != 0

            ; Сравниваем с классом окна шашки

            invoke lstrcmp, addr className, \
                offset CheckerClassName

            .if eax == 0

                ; Уничтожаем окно шашки.
                ; WM_NCDESTROY освободит CheckerWindowData.

                invoke DestroyWindow, [childHwnd]

                ; После уничтожения начинаем поиск заново,
                ; поскольку сохранённый HWND уже недействителен.

                invoke GetWindow, [hwnd], GW_CHILD
                mov [childHwnd], eax

            .else

                ; Это не окно шашки.
                ; Переходим к следующему дочернему окну.

                invoke GetWindow, [childHwnd], GW_HWNDNEXT
                mov [childHwnd], eax

            .endif

        .else

            ; Не удалось получить имя класса.
            ; Переходим к следующему окну.

            invoke GetWindow, [childHwnd], GW_HWNDNEXT
            mov [childHwnd], eax

        .endif

    .endw

    ; Создаём окна заново по актуальному состоянию доски

    invoke CheckerCreateAll, [hwnd], [pGame]

    ret

CheckerRebuildAll endp


; --------------------------------------------
; Применение подсказок к окнам шашек
;
; hwnd  - главное окно
; pGame - состояние игры
;
; Обновляет CheckerWindowData.hinted
; согласно hintMaskLow и hintMaskHigh.
; --------------------------------------------

CheckerApplyHints proc uses ebx esi edi, \
    hwnd:HWND, hintMaskLow:DWORD, hintMaskHigh:DWORD

    local childHwnd:HWND
    local className[BOARD_SIZE * BOARD_SIZE]:BYTE
    local pData:DWORD
    local cellIndex:DWORD
    local isHinted:DWORD

    invoke GetWindow, [hwnd], GW_CHILD
    mov [childHwnd], eax

CheckerHintsLoop:

    .if [childHwnd] == NULL
        jmp CheckerHintsDone
    .endif

    invoke GetClassName, [childHwnd], \
        addr className, sizeof className

    .if eax != 0

        invoke lstrcmp, addr className, \
            offset CheckerClassName

        .if eax == 0

            invoke GetWindowLong, [childHwnd], 0
            mov [pData], eax

            .if eax != NULL

                ; Индекс клетки = row * BOARD_SIZE + col.
                mov eax, [pData]
                mov eax, [eax].CheckerWindowData.row
                imul eax, BOARD_SIZE

                mov edx, [pData]
                add eax, [edx].CheckerWindowData.col

                mov [cellIndex], eax

                ; Проверяем соответствующий бит маски.
                .if eax < 32
                    bt dword ptr [hintMaskLow], eax
                .else
                    sub eax, 32
                    bt dword ptr [hintMaskHigh], eax
                .endif

                setc al
                movzx eax, al
                mov [isHinted], eax

                mov eax, [pData]
                mov ecx, [isHinted]
                mov [eax].CheckerWindowData.hinted, ecx

                invoke InvalidateRect, [childHwnd], NULL, TRUE

            .endif
        .endif
    .endif

    invoke GetWindow, [childHwnd], GW_HWNDNEXT
    mov [childHwnd], eax
    jmp CheckerHintsLoop

CheckerHintsDone:
    ret

CheckerApplyHints endp


; --------------------------------------------
; Оконная процедура шашки
; --------------------------------------------

WndProcChecker proc stdcall hwnd:HWND, iMsg:UINT, wParam:WPARAM, lParam:LPARAM
    local ps:PAINTSTRUCT
    local hdc:HDC
    local rc:RECT
    local pData:DWORD
    local hBrush:HBRUSH
    local hPen:HPEN
    local hOldBrush:HBRUSH
    local hOldPen:HPEN
    local parentHwnd:HWND
    local pt:POINT
    local screenRect:RECT
    local clientX:DWORD
    local clientY:DWORD
    local targetRow:DWORD
    local targetCol:DWORD
    local sourceIndex:DWORD
    local targetIndex:DWORD
    local layout:BoardLayout
    local dropX:DWORD
    local dropY:DWORD

    ; Переменные отрисовки короны
    local crownBrush:HBRUSH
    local crownPen:HPEN
    local oldCrownBrush:HBRUSH
    local oldCrownPen:HPEN
    local crownWidth:DWORD
    local crownLeft:DWORD
    local crownTop:DWORD

    .if [iMsg] == WM_CREATE

        mov eax, [lParam]
        mov eax, [eax].CREATESTRUCT.lpCreateParams
        mov [pData], eax

        invoke SetWindowLong, [hwnd], 0, [pData]

        xor eax, eax
        ret

    .elseif [iMsg] == WM_LBUTTONDOWN

        invoke GetWindowLong, [hwnd], 0
        mov [pData], eax

        .if eax != NULL

            mov eax, [pData]

            .if [eax].CheckerWindowData.regionSize != 0

                mov ecx, [lParam]
                and ecx, 0FFFFh
                movsx ecx, cx
                mov [eax].CheckerWindowData.dragOffsetX, ecx

                mov ecx, [lParam]
                shr ecx, 16
                movsx ecx, cx
                mov [eax].CheckerWindowData.dragOffsetY, ecx

                invoke GetWindowRect, [hwnd], addr screenRect

                invoke GetParent, [hwnd]
                mov [parentHwnd], eax

                mov eax, screenRect.left
                mov pt.x, eax
                mov eax, screenRect.top
                mov pt.y, eax

                invoke ScreenToClient, [parentHwnd], addr pt

                mov eax, [pData]
                mov ecx, pt.x
                mov [eax].CheckerWindowData.startX, ecx
                mov ecx, pt.y
                mov [eax].CheckerWindowData.startY, ecx

                mov eax, [pData]
                mov [eax].CheckerWindowData.dragging, 1

                invoke SetCapture, [hwnd]

            .endif
        .endif

        xor eax, eax
        ret

    .elseif [iMsg] == WM_MOUSEMOVE

        invoke GetWindowLong, [hwnd], 0
        mov [pData], eax

        .if eax != NULL

            mov eax, [pData]

            .if [eax].CheckerWindowData.dragging == 1

                invoke GetCursorPos, addr pt

                invoke GetParent, [hwnd]
                mov [parentHwnd], eax

                invoke ScreenToClient, [parentHwnd], addr pt

                mov eax, [pData]
                mov ecx, pt.x
                sub ecx, [eax].CheckerWindowData.dragOffsetX
                mov [clientX], ecx

                mov ecx, pt.y
                sub ecx, [eax].CheckerWindowData.dragOffsetY
                mov [clientY], ecx

                invoke SetWindowPos, [hwnd], HWND_TOP, \
                    [clientX], [clientY], 0, 0, \
                    SWP_NOSIZE or SWP_NOACTIVATE

            .endif
        .endif

        xor eax, eax
        ret

    .elseif [iMsg] == WM_LBUTTONUP

        invoke GetWindowLong, [hwnd], 0
        mov [pData], eax

        .if eax != NULL

            mov eax, [pData]

            .if [eax].CheckerWindowData.dragging == 1

                mov [targetIndex], 0FFFFh

                invoke GetCursorPos, addr pt

                invoke GetParent, [hwnd]
                mov [parentHwnd], eax

                invoke ScreenToClient, [parentHwnd], addr pt

                mov eax, [pData]
                mov [eax].CheckerWindowData.dragging, 0

                invoke ReleaseCapture

                invoke BoardCalculateLayout, [parentHwnd], addr layout

                .if eax != 0

                    mov eax, pt.x
                    mov ecx, [pData]
                    sub eax, [ecx].CheckerWindowData.dragOffsetX

                    mov ecx, layout.pieceSize
                    shr ecx, 1
                    add eax, ecx
                    mov [dropX], eax

                    mov eax, pt.y
                    mov ecx, [pData]
                    sub eax, [ecx].CheckerWindowData.dragOffsetY

                    mov ecx, layout.pieceSize
                    shr ecx, 1
                    add eax, ecx
                    mov [dropY], eax

                    mov eax, [dropX]
                    mov ecx, layout.boardX

                    .if eax >= ecx

                        mov eax, layout.boardX
                        add eax, layout.boardSize
                        mov ecx, [dropX]

                        .if ecx < eax

                            mov eax, [dropY]
                            mov ecx, layout.boardY

                            .if eax >= ecx

                                mov eax, layout.boardY
                                add eax, layout.boardSize
                                mov ecx, [dropY]

                                .if ecx < eax

                                    mov eax, [dropX]
                                    sub eax, layout.boardX
                                    xor edx, edx
                                    div layout.cellSize
                                    mov [targetCol], eax

                                    mov eax, [dropY]
                                    sub eax, layout.boardY
                                    xor edx, edx
                                    div layout.cellSize
                                    mov [targetRow], eax

                                    .if [targetRow] < BOARD_SIZE && [targetCol] < BOARD_SIZE

                                        mov eax, [targetRow]
                                        imul eax, BOARD_SIZE
                                        add eax, [targetCol]
                                        mov [targetIndex], eax

                                    .endif

                                .endif
                            .endif
                        .endif
                    .endif
                .endif

                mov eax, [pData]
                mov ecx, [eax].CheckerWindowData.row
                imul ecx, BOARD_SIZE
                add ecx, [eax].CheckerWindowData.col
                mov [sourceIndex], ecx

                invoke SendMessage, [parentHwnd], \
                    WM_CHECKER_DROP, [sourceIndex], [targetIndex]

                invoke CheckerLayoutAll, [parentHwnd]

            .endif
        .endif

        xor eax, eax
        ret

    .elseif [iMsg] == WM_CAPTURECHANGED

        invoke GetWindowLong, [hwnd], 0
        mov [pData], eax

        .if eax != NULL

            mov eax, [pData]

            .if [eax].CheckerWindowData.dragging == 1

                mov [eax].CheckerWindowData.dragging, 0

                invoke GetParent, [hwnd]
                invoke CheckerLayoutAll, eax

            .endif
        .endif

        xor eax, eax
        ret

    .elseif [iMsg] == WM_PAINT

        invoke BeginPaint, [hwnd], addr ps
        mov [hdc], eax

        invoke GetClientRect, [hwnd], addr rc

        invoke GetWindowLong, [hwnd], 0
        mov [pData], eax

        .if [pData] != NULL

            mov eax, [pData]
            mov ecx, [eax].CheckerWindowData.cellType

            ; Основная кисть шашки
            .if ecx == CELL_WHITE_MAN || ecx == CELL_WHITE_KING

                invoke CreateSolidBrush, 00F5F5F5h
                mov [hBrush], eax

            .else

                invoke CreateSolidBrush, 00242424h
                mov [hBrush], eax

            .endif

            ; Основной контур и подсветка
            mov eax, [pData]

            .if [eax].CheckerWindowData.hinted == 1

                invoke CreatePen, PS_SOLID, 8, 0000FF00h
                mov [hPen], eax

            .else

                mov eax, [pData]
                mov ecx, [eax].CheckerWindowData.cellType

                .if ecx == CELL_WHITE_MAN || ecx == CELL_WHITE_KING

                    invoke CreatePen, PS_SOLID, 2, 00808080h
                    mov [hPen], eax

                .else

                    invoke CreatePen, PS_SOLID, 2, 00000000h
                    mov [hPen], eax

                .endif

            .endif

            invoke SelectObject, [hdc], [hBrush]
            mov [hOldBrush], eax

            invoke SelectObject, [hdc], [hPen]
            mov [hOldPen], eax

            ; Рисуем основную шашку
            invoke Ellipse, [hdc], \
                rc.left, rc.top, rc.right, rc.bottom

            ; Проверяем, является ли шашка дамкой
            mov eax, [pData]
            mov ecx, [eax].CheckerWindowData.cellType

            .if ecx == CELL_WHITE_KING || ecx == CELL_BLACK_KING

                ; Диаметр круга — четверть диаметра шашки
                mov eax, rc.right
                sub eax, rc.left
                shr eax, 2
                mov [crownWidth], eax

                ; Левая координата круга
                mov eax, rc.left
                mov ecx, rc.right
                sub ecx, eax
                sub ecx, [crownWidth]
                shr ecx, 1
                add eax, ecx
                mov [crownLeft], eax

                ; Верхняя координата круга
                mov eax, rc.top
                mov ecx, rc.bottom
                sub ecx, eax
                sub ecx, [crownWidth]
                shr ecx, 1
                add eax, ecx
                mov [crownTop], eax

                ; Создаем золотую кисть
                invoke CreateSolidBrush, 0000D7FFh
                mov [crownBrush], eax

                ; Создаем темный контур
                invoke CreatePen, PS_SOLID, 1, 00005080h
                mov [crownPen], eax

                invoke SelectObject, [hdc], [crownBrush]
                mov [oldCrownBrush], eax

                invoke SelectObject, [hdc], [crownPen]
                mov [oldCrownPen], eax

                ; Рисуем круг в центре шашки
                mov eax, [crownLeft]
                mov ecx, [crownTop]
                mov edx, [crownWidth]
                add edx, eax
                mov ebx, [crownTop]
                add ebx, [crownWidth]

                invoke Ellipse, [hdc], eax, ecx, edx, ebx

                ; Восстанавливаем GDI-объекты
                invoke SelectObject, [hdc], [oldCrownBrush]
                invoke SelectObject, [hdc], [oldCrownPen]

                invoke DeleteObject, [crownBrush]
                invoke DeleteObject, [crownPen]

            .endif

            ; Восстанавливаем основные GDI-объекты
            invoke SelectObject, [hdc], [hOldBrush]
            invoke SelectObject, [hdc], [hOldPen]

            ; Освобождаем ресурсы основной шашки
            invoke DeleteObject, [hBrush]
            invoke DeleteObject, [hPen]

        .endif

        invoke EndPaint, [hwnd], addr ps

        xor eax, eax
        ret

    .elseif [iMsg] == WM_NCDESTROY

        invoke GetWindowLong, [hwnd], 0
        mov [pData], eax

        .if [pData] != NULL

            invoke GetProcessHeap
            invoke HeapFree, eax, 0, [pData]
            invoke SetWindowLong, [hwnd], 0, 0

        .endif

    .endif

    invoke DefWindowProc, [hwnd], [iMsg], [wParam], [lParam]
    ret

WndProcChecker endp

end
