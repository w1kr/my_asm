;----------------------------------------
; main.asm
; Точка входа приложения Checkers
;----------------------------------------

.686
.model flat, stdcall
option casemap:none

include c:\masm32\include\windows.inc
include c:\masm32\include\kernel32.inc
include c:\masm32\include\user32.inc

include checkers.inc

.code

;----------------------------------------
; Главная функция приложения
;----------------------------------------

WinMain proc stdcall hInstance:HINSTANCE, \
    hPrevInstance:HINSTANCE, \
    lpCmdLine:LPSTR, \
    nCmdShow:DWORD

    local msg:MSG
    local hwnd:HWND

    ; Создаём главное окно
    invoke CreateMainWindow, [hInstance]

    mov [hwnd], eax

    .if eax == NULL
        xor eax, eax
        ret
    .endif

    ; Цикл обработки сообщений Windows
    .while TRUE

        invoke GetMessage, addr msg, NULL, 0, 0

        .if eax == -1 || eax == 0
            .break
        .endif

        invoke TranslateMessage, addr msg
        invoke DispatchMessage, addr msg
    .endw

    ; Возвращаем код завершения
    mov eax, [msg].wParam

    ret

WinMain endp

;----------------------------------------

end
