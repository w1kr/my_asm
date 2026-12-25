
;----------------------------------------
; menu.asm
; Модуль главного меню игры
;----------------------------------------

.686
.model flat, stdcall
option casemap:none

include c:\masm32\include\windows.inc
include c:\masm32\include\user32.inc
include c:\masm32\include\kernel32.inc
include c:\masm32\include\comctl32.inc

includelib c:\masm32\lib\comctl32.lib

include checkers.inc

;----------------------------------------

.const

MenuWindowClassName db "CheckersMenuWindow", 0
MenuTrackbarClass 	db "msctls_trackbar32", 0

MenuTitleText  		db "Ruski Checkers", 0
MenuPlayText   		db "PLAY", 0
MenuQuitText   		db "QUIT", 0

MenuStaticClass  	db "STATIC", 0
MenuButtonClass  	db "BUTTON", 0

MenuTimeLabelText 	db "Game time: 10 min", 0

MenuTimeLabelClass 	db "STATIC", 0

MenuTimeFormat 		db "Game time: %u min", 0

ID_MENU_TIME_LABEL 	equ 1004
ID_MENU_TITLE 		equ 1005

.code

;----------------------------------------
; Регистрация класса меню
;----------------------------------------

RegisterMenuClass proc hIns:HINSTANCE

    local WndClass:WNDCLASSEX
	local InitControls:INITCOMMONCONTROLSEX

    mov WndClass.cbSize, sizeof(WNDCLASSEX)
    mov WndClass.style, CS_HREDRAW or CS_VREDRAW
    mov WndClass.lpfnWndProc, offset WndProcMenu

    mov WndClass.cbClsExtra, 0
    mov WndClass.cbWndExtra, 0

    mov eax, [hIns]
    mov WndClass.hInstance, eax

    mov WndClass.hIcon, NULL
    mov WndClass.hIconSm, NULL

    invoke LoadCursor, NULL, IDC_ARROW
    mov WndClass.hCursor, eax

    mov WndClass.hbrBackground, COLOR_WINDOW + 1

    mov WndClass.lpszMenuName, NULL
    mov WndClass.lpszClassName, offset MenuWindowClassName

    mov InitControls.dwSize, sizeof(INITCOMMONCONTROLSEX)
    mov InitControls.dwICC, ICC_BAR_CLASSES

    invoke InitCommonControlsEx, addr InitControls

    invoke RegisterClassEx, addr WndClass

    ret

RegisterMenuClass endp


;----------------------------------------
; Создание дочернего окна меню
;----------------------------------------

MenuCreate proc hwnd:HWND, hIns:HINSTANCE

    local hMenu:HWND
	local hTrackbar:HWND
    local clientRect:RECT

    ; Получаем размеры клиентской области
    invoke GetClientRect, [hwnd], addr clientRect

    ; Создаём дочернее окно меню
    invoke CreateWindowEx, \
        0, \
        offset MenuWindowClassName, \
        NULL, \
        WS_CHILD or WS_VISIBLE or WS_CLIPCHILDREN, \
        0, \
        0, \
        clientRect.right, \
        clientRect.bottom, \
        [hwnd], \
        NULL, \
        [hIns], \
        NULL

    mov [hMenu], eax

    .if eax == NULL
        xor eax, eax
        ret
    .endif

    ;------------------------------------
    ; Заголовок меню
    ;------------------------------------

    invoke CreateWindowEx, \
        0, \
        offset MenuStaticClass, \
        offset MenuTitleText, \
        WS_CHILD or WS_VISIBLE or SS_CENTER, \
        200, \
        150, \
        400, \
        60, \
        [hMenu], \
        ID_MENU_TITLE, \
        [hIns], \
        NULL

    ;------------------------------------
    ; Кнопка PLAY
    ;------------------------------------

    invoke CreateWindowEx, \
        0, \
        offset MenuButtonClass, \
        offset MenuPlayText, \
        WS_CHILD or WS_VISIBLE or WS_TABSTOP or BS_PUSHBUTTON, \
        300, \
        350, \
        200, \
        50, \
        [hMenu], \
        ID_MENU_PLAY, \
        [hIns], \
        NULL

    ;------------------------------------
    ; Кнопка QUIT
    ;------------------------------------

    invoke CreateWindowEx, \
        0, \
        offset MenuButtonClass, \
        offset MenuQuitText, \
        WS_CHILD or WS_VISIBLE or WS_TABSTOP or BS_PUSHBUTTON, \
        300, \
        430, \
        200, \
        50, \
        [hMenu], \
        ID_MENU_QUIT, \
        [hIns], \
        NULL
	
	;------------------------------------
    ; Надпись с выбранным временем
    ;------------------------------------

    invoke CreateWindowEx, \
        0, \
        offset MenuStaticClass, \
        offset MenuTimeLabelText, \
        WS_CHILD or WS_VISIBLE or SS_CENTER, \
        250, \
        260, \
        300, \
        30, \
        [hMenu], \
        ID_MENU_TIME_LABEL, \
        [hIns], \
        NULL

    ;------------------------------------
    ; Trackbar выбора времени
    ;------------------------------------

    invoke CreateWindowEx, \
        0, \
        offset MenuTrackbarClass, \
        NULL, \
        WS_CHILD or WS_VISIBLE or TBS_AUTOTICKS or TBS_HORZ, \
        250, \
        300, \
        300, \
        45, \
        [hMenu], \
        ID_MENU_TIME, \
        [hIns], \
        NULL
		
	mov [hTrackbar], eax

    ; Диапазон от 1 до 30 минут
    invoke SendMessage, [hTrackbar], TBM_SETRANGE, TRUE, 001E0001h

    ; Начальное значение — 10 минут
    invoke SendMessage, [hTrackbar], TBM_SETPOS, TRUE, 10

    ; Располагаем все элементы после их создания
    invoke MenuLayout, [hMenu]

    mov eax, [hMenu]

    ret

MenuCreate endp


;----------------------------------------
; Расположение элементов меню
;----------------------------------------

MenuLayout proc hwnd:HWND

    local clientRect:RECT
    local wndWidth:DWORD
    local wndHeight:DWORD
    local centerX:DWORD
    local elementX:DWORD

    invoke GetClientRect, [hwnd], addr clientRect

    mov eax, clientRect.right
    mov [wndWidth], eax

    mov eax, clientRect.bottom
    mov [wndHeight], eax

    ; Центр по горизонтали
    mov eax, [wndWidth]
    shr eax, 1
    mov [centerX], eax

    ;------------------------------------
    ; Заголовок
    ;------------------------------------

    mov eax, [centerX]
    sub eax, 200
    mov [elementX], eax

    invoke GetDlgItem, [hwnd], ID_MENU_TITLE

    .if eax != NULL
        invoke MoveWindow, eax, [elementX], \
            100, 400, 60, TRUE
    .endif

    ;------------------------------------
    ; Надпись времени
    ;------------------------------------

    mov eax, [centerX]
    sub eax, 150
    mov [elementX], eax

    invoke GetDlgItem, [hwnd], ID_MENU_TIME_LABEL

    .if eax != NULL
        invoke MoveWindow, eax, [elementX],  \
            260, 300, 30, TRUE
    .endif

    ;------------------------------------
    ; Trackbar
    ;------------------------------------

    invoke GetDlgItem, [hwnd], ID_MENU_TIME

    .if eax != NULL
        invoke MoveWindow, eax, [elementX], \
            300, 300, 45, TRUE
    .endif

    ;------------------------------------
    ; Кнопка PLAY
    ;------------------------------------

    mov eax, [centerX]
    sub eax, 100
    mov [elementX], eax

    invoke GetDlgItem, [hwnd], ID_MENU_PLAY

    .if eax != NULL
        invoke MoveWindow, eax, [elementX], \
            370, 200, 50, TRUE
    .endif

    ;------------------------------------
    ; Кнопка QUIT
    ;------------------------------------

    invoke GetDlgItem, [hwnd], ID_MENU_QUIT

    .if eax != NULL
        invoke MoveWindow, eax, [elementX], \
            440, 200, 50, TRUE
    .endif

    ret

MenuLayout endp


;----------------------------------------
; обработка сообщений меню
;----------------------------------------


WndProcMenu proc stdcall hwnd:HWND, \
    iMsg:UINT, wParam:WPARAM, lParam:LPARAM

    local timeValue:DWORD
    local timeText[64]:BYTE
    local hLabel:HWND
    local hParent:HWND

    .if [iMsg] == WM_SIZE

        invoke MenuLayout, [hwnd]

        xor eax, eax
        ret

    .elseif [iMsg] == WM_HSCROLL

        invoke GetDlgCtrlID, [lParam]

        .if eax == ID_MENU_TIME

            invoke SendMessage, [lParam], TBM_GETPOS, 0, 0
            mov [timeValue], eax

            invoke wsprintf, addr timeText, \
                offset MenuTimeFormat, [timeValue]

            invoke GetDlgItem, [hwnd], ID_MENU_TIME_LABEL
            mov [hLabel], eax

            .if [hLabel] != NULL
                invoke SetWindowText, [hLabel], addr timeText
            .endif

            xor eax, eax
            ret

        .endif

    .elseif [iMsg] == WM_COMMAND

        ; Определяем идентификатор кнопки
        mov eax, [wParam]
        and eax, 0FFFFh

        .if eax == ID_MENU_PLAY

            invoke GetParent, [hwnd]
            mov [hParent], eax

            invoke SendMessage, [hParent], \
                WM_MENU_PLAY, 0, 0

            xor eax, eax
            ret

        .elseif eax == ID_MENU_QUIT

            invoke GetParent, [hwnd]
            mov [hParent], eax

            invoke SendMessage, [hParent], \
                WM_CLOSE, 0, 0

            xor eax, eax
            ret

        .endif

    .endif

    invoke DefWindowProc, [hwnd], [iMsg], [wParam], [lParam]
    ret

WndProcMenu endp



end
