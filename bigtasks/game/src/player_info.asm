
;----------------------------------------
; player_info.asm
; Дочерние окна информации об игроках
;----------------------------------------

.686
.model flat, stdcall
option casemap:none

include c:\masm32\include\windows.inc
include c:\masm32\include\user32.inc
include c:\masm32\include\kernel32.inc
include c:\masm32\include\gdi32.inc

include checkers.inc

PlayerInfoLayoutAll proto hwnd:HWND

.const

PlayerInfoTopClassName    db "PlayerInfoTopClass", 0
PlayerInfoBottomClassName db "PlayerInfoBottomClass", 0

PlayerInfoBlackText db "Black", 0
PlayerInfoWhiteText db "White", 0

.code

;----------------------------------------
; Регистрация двух классов окон
;----------------------------------------

RegisterPlayerInfoClasses proc hIns:HINSTANCE

    local WndClass:WNDCLASSEX

    mov WndClass.cbSize, sizeof(WNDCLASSEX)
    mov WndClass.style, CS_HREDRAW or CS_VREDRAW
    mov WndClass.cbClsExtra, 0
    mov WndClass.cbWndExtra, 0

    mov eax, hIns
    mov WndClass.hInstance, eax

    mov WndClass.hIcon, NULL
    mov WndClass.hIconSm, NULL
    mov WndClass.hbrBackground, COLOR_WINDOW + 1
    mov WndClass.lpszMenuName, NULL

    invoke LoadCursor, NULL, IDC_ARROW
    mov WndClass.hCursor, eax

    ; Верхнее окно
    mov WndClass.lpfnWndProc, offset PlayerInfoTopWndProc
    mov WndClass.lpszClassName, offset PlayerInfoTopClassName

    invoke RegisterClassEx, addr WndClass

    .if eax == 0
        xor eax, eax
        ret
    .endif

    ; Нижнее окно
    mov WndClass.lpfnWndProc, offset PlayerInfoBottomWndProc
    mov WndClass.lpszClassName, offset PlayerInfoBottomClassName

    invoke RegisterClassEx, addr WndClass

    ret

RegisterPlayerInfoClasses endp


;----------------------------------------
; Создание двух дочерних окон
;----------------------------------------

PlayerInfoCreateAll proc hwnd:HWND, hIns:HINSTANCE

    local hTop:HWND
    local hBottom:HWND

    ; Верхнее окно - чёрные
    invoke CreateWindowEx, 0, \
        offset PlayerInfoTopClassName, \
        NULL, \
        WS_CHILD or WS_VISIBLE, \
        10, 10, 300, 50, \
        hwnd, NULL, hIns, NULL

    mov hTop, eax

    .if eax == NULL
        xor eax, eax
        ret
    .endif

    ; Нижнее окно - белые
    invoke CreateWindowEx, 0, \
        offset PlayerInfoBottomClassName, \
        NULL, \
        WS_CHILD or WS_VISIBLE, \
        10, 600, 300, 50, \
        hwnd, NULL, hIns, NULL

    mov hBottom, eax

    .if eax == NULL
        invoke DestroyWindow, hTop
        xor eax, eax
        ret
    .endif

    ; Располагаем панели по общей геометрии.
    invoke PlayerInfoLayoutAll, hwnd

    mov eax, 1
    ret

PlayerInfoCreateAll endp


;----------------------------------------
; Расположение панелей игроков
;----------------------------------------

PlayerInfoLayoutAll proc hwnd:HWND

    local layout:BoardLayout
    local hTop:HWND
    local hBottom:HWND

    ; Получаем общую геометрию доски и панелей.
    invoke BoardCalculateLayout, hwnd, addr layout

    .if eax == 0
        xor eax, eax
        ret
    .endif

    ; Ищем верхнюю панель по имени класса.
    invoke FindWindowEx, hwnd, NULL, \
        offset PlayerInfoTopClassName, NULL

    mov hTop, eax

    ; Ищем нижнюю панель по имени класса.
    invoke FindWindowEx, hwnd, NULL, \
        offset PlayerInfoBottomClassName, NULL

    mov hBottom, eax

    ; Перемещаем верхнюю панель.
    .if hTop != NULL

        invoke MoveWindow, hTop, \
            layout.panelTopX, \
            layout.panelTopY, \
            layout.panelWidth, \
            layout.panelHeight, \
            TRUE

    .endif

    ; Перемещаем нижнюю панель.
    .if hBottom != NULL

        invoke MoveWindow, hBottom, \
            layout.panelBottomX, \
            layout.panelBottomY, \
            layout.panelWidth, \
            layout.panelHeight, \
            TRUE

    .endif

    mov eax, 1
    ret

PlayerInfoLayoutAll endp


;----------------------------------------
; Отрисовка имени игрока и его времени
;----------------------------------------

PlayerInfoDraw proc hwnd:HWND, player:DWORD, \
    bgColor:DWORD, textColor:DWORD, namePtr:DWORD, nameLen:DWORD

    local ps:PAINTSTRUCT
    local hdc:HDC
    local rc:RECT
    local hBrush:HBRUSH
    local hFont:HFONT
    local hOldFont:HFONT
    local pGame:ptr GameState
    local timeValue:DWORD
    local minutes:DWORD
    local seconds:DWORD
    local timeText[6]:BYTE

    ; Получаем состояние игры через главное окно.
    invoke GetParent, hwnd
    invoke GetWindowLong, eax, 0
    mov pGame, eax

    mov timeValue, 0

    .if eax != NULL

        mov eax, player

        .if eax == PLAYER_WHITE
            mov eax, pGame
            mov eax, [eax].GameState.whiteTime
        .else
            mov eax, pGame
            mov eax, [eax].GameState.blackTime
        .endif

        mov timeValue, eax

    .endif

    ; Переводим секунды в минуты и секунды.
    mov eax, timeValue
    xor edx, edx
    mov ecx, 60
    div ecx

    mov minutes, eax
    mov seconds, edx

    ; Формируем строку MM:SS.
    mov eax, minutes
    xor edx, edx
    mov ecx, 10
    div ecx

    add al, '0'
    mov timeText[0], al

    mov eax, edx
    add al, '0'
    mov timeText[1], al

    mov timeText[2], ':'

    mov eax, seconds
    xor edx, edx
    mov ecx, 10
    div ecx

    add al, '0'
    mov timeText[3], al

    mov eax, edx
    add al, '0'
    mov timeText[4], al

    mov timeText[5], 0

    ; Начинаем рисование.
    invoke BeginPaint, hwnd, addr ps
    mov hdc, eax

    invoke GetClientRect, hwnd, addr rc

    invoke CreateSolidBrush, bgColor
    mov hBrush, eax

    invoke FillRect, hdc, addr rc, hBrush
    invoke DeleteObject, hBrush

    ; Создаём увеличенный полужирный шрифт.
    invoke CreateFont, 28, 0, 0, 0, FW_BOLD, \
        FALSE, FALSE, FALSE, DEFAULT_CHARSET, \
        OUT_DEFAULT_PRECIS, CLIP_DEFAULT_PRECIS, \
        CLEARTYPE_QUALITY, DEFAULT_PITCH or FF_DONTCARE, NULL

    mov hFont, eax

    mov hOldFont, NULL

    .if eax != NULL
        invoke SelectObject, hdc, hFont
        mov hOldFont, eax
    .endif

    ; Настраиваем цвет и фон текста.
    invoke SetBkMode, hdc, TRANSPARENT
    invoke SetTextColor, hdc, textColor

    ; Имя игрока.
    invoke TextOut, hdc, 16, 8, namePtr, nameLen

    ; Таймер.
    invoke TextOut, hdc, 140, 8, addr timeText, 5

    ; Восстанавливаем старый шрифт.
    .if hOldFont != NULL
        invoke SelectObject, hdc, hOldFont
    .endif

    .if hFont != NULL
        invoke DeleteObject, hFont
    .endif

    invoke EndPaint, hwnd, addr ps

    xor eax, eax
    ret

PlayerInfoDraw endp


;----------------------------------------
; Обновление панелей игроков
;----------------------------------------

PlayerInfoUpdate proc hwnd:HWND, pGame:ptr GameState

    local hTop:HWND
    local hBottom:HWND

    invoke FindWindowEx, hwnd, NULL, \
        offset PlayerInfoTopClassName, NULL

    mov hTop, eax

    invoke FindWindowEx, hwnd, NULL, \
        offset PlayerInfoBottomClassName, NULL

    mov hBottom, eax

    .if hTop != NULL
        invoke InvalidateRect, hTop, NULL, TRUE
    .endif

    .if hBottom != NULL
        invoke InvalidateRect, hBottom, NULL, TRUE
    .endif

    mov eax, 1
    ret

PlayerInfoUpdate endp


;----------------------------------------
; Оконная процедура верхнего окна
;----------------------------------------

PlayerInfoTopWndProc proc stdcall hwnd:HWND, \
    iMsg:UINT, wParam:WPARAM, lParam:LPARAM

    .if iMsg == WM_PAINT

        invoke PlayerInfoDraw, hwnd, PLAYER_BLACK, \
            00303030h, 00FFFFFFh, \
            offset PlayerInfoBlackText, 5

        ret

    .endif

    invoke DefWindowProc, hwnd, iMsg, wParam, lParam
    ret

PlayerInfoTopWndProc endp


;----------------------------------------
; Оконная процедура нижнего окна
;----------------------------------------

PlayerInfoBottomWndProc proc stdcall hwnd:HWND, \
    iMsg:UINT, wParam:WPARAM, lParam:LPARAM

    .if iMsg == WM_PAINT

        invoke PlayerInfoDraw, hwnd, PLAYER_WHITE, \
            00E6F2FFh, 00000000h, \
            offset PlayerInfoWhiteText, 5

        ret

    .endif

    invoke DefWindowProc, hwnd, iMsg, wParam, lParam
    ret

PlayerInfoBottomWndProc endp

end
