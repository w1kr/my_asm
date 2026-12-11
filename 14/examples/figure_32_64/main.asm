;
; Модуль main.asm.
;
; Пример рисования пустого графика под Win64.
;
; Маткин Илья Александрович     04.12.2013
;

ifdef _WIN64
.x64
option casemap:none
option frame:auto
option win64:1
;OPTION FIELDALIGN:16

include windows.inc
include stdio.inc
include string.inc
include stdlib.inc

else	;_WIN64

.686
.model flat, stdcall
option casemap:none

include kernel32.inc
include user32.inc
include gdi32.inc
include windows.inc
include user32.inc
include msvcrt.inc

endif	;_WIN64

include Strings.mac

;----------------------------------------


ifdef _WIN64
; машинное слово текущей архитектуры
cword typedef qword
cax equ <rax>
cbx equ <rbx>
ccx equ <rcx>
cdx equ <rdx>
csi equ <rsi>
cdi equ <rdi>
csp equ <rsp>
cbp equ <rbp>
frame_macro equ <frame>
else
; машинное слово текущей архитектуры
cword typedef dword
cax equ <eax>
cbx equ <ebx>
ccx equ <ecx>
cdx equ <edx>
csi equ <esi>
cdi equ <edi>
csp equ <esp>
cbp equ <ebp>
frame_macro equ <>
endif 


CStr macro y:req
local sym
	.const
sym db y,0
	.code
	exitm <offset sym>
endm

CStrn macro y:req
local sym
	.const
sym db y, 13, 10, 0
	.code
	exitm <offset sym>
endm

;----------------------------------------

; строковая константа с именем окна
AppWindowName equ <"Application">

ED_1 equ 201     ; идентификатор верхнего текстового поля
ED_2 equ 202     ; идентификатор нижнего текстового поля
ST_1 equ 203     ; идентификатор статического окна
BT_1 equ 204     ; идентификатор кнопки

;----------------------------------------
; объявление функций

RegisterClassMainWindow proto

CreateMainWindow proto

DrawLine proto hdc:HDC, startX:dword, startY:dword, endX:dword, endY:dword

DrawAbscissa proto hdc:HDC, startX:dword, startY:dword, endX:dword

DrawOrdinate proto hdc:HDC, startX:dword, startY:dword, endY:dword

WndProcMain proto hwnd:HWND, iMsg:UINT, wParam:WPARAM, lParam:LPARAM

;----------------------------------------
; описание данных

.data


.data?

glChar dq ?

hIns HINSTANCE ?

HwndMainWindow HWND ?

.const
text db "Hello, World!",0
caption db "Info",0


;----------------------------------------
; описание функций

.code

;
; Основная функция оконных приложений
;
WinMain proc frame_macro hInstance:HINSTANCE, hPrevInstance:HINSTANCE, szCmdLine:PSTR, iCmdShow:DWORD

    local msg: MSG

    mov cax, [hInstance]
    mov [hIns], cax

    invoke CreateMainWindow
    mov [HwndMainWindow], cax
    .if [HwndMainWindow] == 0
        xor cax, cax
        ret
    .endif
	
	; Основной цикл обработки сообщений
    .while TRUE
        invoke GetMessage, addr msg, NULL, 0, 0
            .break .if cax == 0

        invoke TranslateMessage, addr msg
        invoke DispatchMessage, addr msg

    .endw

    mov cax, [msg].wParam
    ret

WinMain endp

;--------------------

;
; Регистрация класса основного окна приложения
;
RegisterClassMainWindow proc frame_macro

    local WndClass:WNDCLASSEX	; структура класса

    ; заполняем поля структуры
    mov WndClass.cbSize, sizeof (WNDCLASSEX)    ; размер структуры класса
    mov WndClass.style, 0
    mov cax, offset WndProcMain
    mov WndClass.lpfnWndProc,  cax              ; адрес оконной процедуры класса
    mov WndClass.cbClsExtra, 0
    mov WndClass.cbWndExtra, 0                  ; размер дополнительной памяти окна
    mov cax, [hIns]
    mov WndClass.hInstance, cax	                ; описатель приложения
    invoke LoadIcon, hIns, $CTA0("MainIcon")    ; иконка приложения
    mov WndClass.hIcon, cax
    invoke LoadCursor, NULL, IDC_ARROW
    mov WndClass.hCursor, cax
    invoke GetStockObject, BLACK_BRUSH          ; кисть для фона
    mov WndClass.hbrBackground, cax
    mov WndClass.lpszMenuName, NULL
    mov cax, $CTA0(AppWindowName)
    mov WndClass.lpszClassName, cax             ; имя класса
    invoke LoadIcon, hIns, $CTA0("MainIcon")
    mov WndClass.hIconSm, cax

    invoke RegisterClassEx, addr WndClass
    ret

RegisterClassMainWindow endp

;--------------------

;
; Создание основного окна приложения
;
CreateMainWindow proc frame_macro

    local hwnd:HWND

    ; регистрация класса основного окна
    invoke RegisterClassMainWindow

    ; создание окна зарегистрированного класса
    invoke CreateWindowEx, 
        WS_EX_CONTROLPARENT or WS_EX_APPWINDOW, ; расширенный стиль окна
        $CTA0(AppWindowName),	; имя зарегистрированного класса окна
        $CTA0("Application"),	; заголовок окна
        WS_OVERLAPPEDWINDOW,	; стиль окна
        10,	    ; X-координата левого верхнего угла
        10,	    ; Y-координата левого верхнего угла
        650,    ; ширина окна
        650,    ; высота окна
        NULL,   ; описатель родительского окна
        NULL,   ; описатель главного меню (для главного окна)
        [hIns], ; идентификатор приложения
        NULL
    mov [hwnd], cax
    
    .if [hwnd] == 0
        invoke MessageBox, NULL, $CTA0("Ошибка создания основного окна приложения"), NULL, MB_OK
        xor cax, cax
        ret
    .endif
        
    invoke ShowWindow, [hwnd], SW_SHOWNORMAL
    invoke UpdateWindow, [hwnd]
    
    mov cax, [hwnd]
    ret

CreateMainWindow endp

;--------------------

;
; Рисует отрезок на контексте устройства с указанными координатами.
;
DrawLine proc frame_macro hdc:HDC, startX:dword, startY:dword, endX:dword, endY:dword

    local pen:HPEN
    
    ; создаём объект "перо" для рисования линий
    invoke CreatePen, 
        PS_SOLID,       ; задаём тип линии (сплошная)
        2,              ; толщина линии
        (30 shl 16) + (150 shl 8) + 255 ; цвет линии
    mov [pen], cax
    
    ; ассоциируем созданную кисть с контекстом устройства
    invoke SelectObject, [hdc], [pen]
    
    ; перемещаем текущую позицию, с которой начинается рисование
    invoke MoveToEx,
        [hdc],          ; описатель контекста устройства
        startX,         ; X-координата
        startY,         ; Y-координата
        NULL
        
    ; рисуем линию выбранной кистью от текущей позиции до указанной точки
    invoke LineTo,
        [hdc],          ; описатель контекста устройства
        endX,           ; X-координата конечной точки
        endY            ; Y-координата конечной точки

    ; удаляем созданное "перо"
    invoke DeleteObject, pen

    ret

DrawLine endp


;--------------------

;
; Рисует ось абсцисс.
;
DrawAbscissa proc frame_macro hdc:HDC, startX:dword, startY:dword, endX:dword

    invoke DrawLine, [hdc], [startX], [startY], [endX], [startY]
    
    push cdi
    push csi
    mov edi, [endX]
    sub edi, 10
    mov esi, [startY]
    sub esi, 5
    invoke DrawLine, [hdc], edi, esi, [endX], [startY]
    
    mov edi, [endX]
    sub edi, 10
    mov esi, [startY]
    add esi, 5
    invoke DrawLine, [hdc], edi, esi, [endX], [startY]
    
    pop csi
    pop cdi
    
    ret

DrawAbscissa endp

;--------------------

;
; Рисует ось ординат.
;
DrawOrdinate proc frame_macro hdc:HDC, startX:dword, startY:dword, endY:dword

    invoke DrawLine, [hdc], [startX], [startY], [startX], [endY]
    
    mov eax, [endY]
    add eax, 10
    mov edx, [startX]
    sub edx, 5
    invoke DrawLine, [hdc], edx, eax, [startX], [endY]
    
    mov eax, [endY]
    add eax, 10
    mov edx, [startX]
    add edx, 5
    invoke DrawLine, [hdc], edx, eax, [startX], [endY]
    
    ret

DrawOrdinate endp

;--------------------

;
; Функция обработки сообщений главного окна приложения.
; Вызывается системой при поступлении сообщения для главного окна
; с соответствующими параметрами.
;
; Агрументы:
;
; hwnd      описатель окна, получившего сообщение
; iMsg      идентификатор (номер) сообщения
; wParam    параметр сообщения
; lParam    параметр сообщения
;
WndProcMain proc frame_macro hwnd:HWND, iMsg:UINT, wParam:WPARAM, lParam:LPARAM

    local hdc:HDC
    local ps:PAINTSTRUCT
    local a:qword

    ;and rsp, 0FFFFFFFFFFFFFFF0h
    ;sub rsp, 8

    .if [iMsg] == WM_CREATE
        ; создание окна
        ;add rsp, 8
        xor cax, cax
        ret
        
    .elseif [iMsg] == WM_DESTROY
        ; уничтожение окна
        
        invoke PostQuitMessage, 0
        xor cax, cax
        ret
        
    .elseif [iMsg] == WM_SIZE
        ; изменение размера
        
    .elseif [iMsg] == WM_SETFOCUS
        ; получение фокуса
        
    .elseif [iMsg] == WM_CLOSE
        ; закрытие окна
        
    .elseif [iMsg] == WM_QUIT
        ; завершение приложения
        
    .elseif [iMsg] == WM_KEYDOWN
        ;нажание клавиши
        
        .if wParam == VK_SHIFT
        .endif
        
    .elseif [iMsg] == WM_CHAR
        ; ввод с клавиатуры
        
    .elseif [iMsg] == WM_PAINT
        ; перерисовка окна
        
        ; получаем контекст устройства
        invoke BeginPaint, HwndMainWindow, addr ps
        mov [hdc], cax
        
        ; установить цвет текста
        invoke SetTextColor, [hdc], 255
        
        ; установить цвет фона текста
        invoke SetBkColor, [hdc], 100 + (100 shl 8) + (100 shl 16)
        
        ; вывод текста на контекст устройства
        invoke TextOut, [hdc], 200, 10, $CTA0("Пустой график"), 13
        
        ;invoke DrawLine, [hdc], 0, 75, 1500, 75
        
        invoke DrawAbscissa, [hdc], 10, 500, 600
        invoke DrawOrdinate, [hdc], 10, 500, 100
        
        ; завершение перерисовки
        invoke EndPaint, [hwnd], addr ps
        ;add rsp, 8
        xor cax, cax
        ret
        
    .elseif [iMsg] == WM_COMMAND

        movzx eax, word ptr [wParam]
        .if eax == BT_1
        .endif
        ret
        
    .endif
    
    ; Необработанные сообщения направляются в функцию
    ; обработки по умолчанию.
    invoke DefWindowProc, hwnd, iMsg, wParam, lParam
    
    ;add rsp, 8
    
    ret

WndProcMain endp

;--------------------
;--------------------


end
