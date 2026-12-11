
; ============================================================================

ifdef _WIN64
    .x64
    option casemap:none
    option frame:auto
    option win64:1

    include windows.inc
    include stdio.inc
    include string.inc
    include stdlib.inc
else
    .686
    .model flat, stdcall
    option casemap:none

    include windows.inc
    include winbase.inc
    include winuser.inc
    include wingdi.inc

    include stdio.inc
    include stdlib.inc
    include string.inc
endif

include Strings.mac

; ---------------------------------------------------------------------------

ifdef _WIN64
    cword typedef qword
    cax equ <rax>
    cdx equ <rdx>
    frame_macro equ <frame>
else
    cword typedef dword
    cax equ <eax>
    cdx equ <edx>
    frame_macro equ <>
endif

; ---------------------------------------------------------------------------

SCALE_VALUE          equ 1000
MAX_FIXED_VALUE      equ 500000
MIN_INTERVAL         equ -100
MAX_INTERVAL         equ 100

IDC_XMIN             equ 101
IDC_XMAX             equ 102
IDC_EXPONENT         equ 103
IDC_UPDATE           equ 104

ID_GRAPH_POWER       equ 301
ID_GRAPH_SIN         equ 302
ID_GRAPH_COS         equ 303

GRAPH_CAPTION_H      equ 26
GRAPH_CURVE_WIDTH    equ 2

GRAPH_SCALE_MIN      equ 100
GRAPH_SCALE_MAX      equ 5000
GRAPH_SCALE_SENS     equ 10

; ---------------------------------------------------------------------------

GRAPHINFO STRUCT
    giFunction          cword ?
    giXMin              SDWORD ?
    giXMax              SDWORD ?
    giExponent          SDWORD ?
    giTitle              LPCTSTR ?
    giTitleLen           DWORD ?

    giCurveRegion        HRGN ?
    giScaleX             SDWORD ?
    giScaleY             SDWORD ?

    giGraphHwnd          HWND ?
    giCaptionHwnd        HWND ?

    giIsScaling          DWORD ?
    giScaleStartMouseX   SDWORD ?
    giScaleStartMouseY   SDWORD ?
    giScaleStartX        SDWORD ?
    giScaleStartY        SDWORD ?

    giCaptionDragging    DWORD ?
    giCaptionMouseX      SDWORD ?
    giCaptionMouseY      SDWORD ?
    giCaptionStartX      SDWORD ?
    giCaptionStartY      SDWORD ?
GRAPHINFO ENDS

; ---------------------------------------------------------------------------

RegisterWindowClasses PROTO
CreateMainWindow      PROTO

CreateGraphWindow PROTO hParent:HWND, pFunction:cword, xMin:SDWORD, xMax:SDWORD, exponent:SDWORD, pTitle:LPCTSTR, titleLen:DWORD, x:SDWORD, y:SDWORD, controlId:HMENU
UpdateGraphWindow PROTO hParent:HWND, controlId:DWORD, xMin:SDWORD, xMax:SDWORD, exponent:SDWORD

CallGraphFunction PROTO pFunction:cword, xFixed:SDWORD, exponent:SDWORD
MulFixed PROTO a:SDWORD, b:SDWORD
PowerFunction PROTO xFixed:SDWORD, exponent:SDWORD
SinFunction   PROTO xFixed:SDWORD, exponent:SDWORD
CosFunction   PROTO xFixed:SDWORD, exponent:SDWORD

WndProcMain    PROTO hwnd:HWND, iMsg:UINT, wParam:WPARAM, lParam:LPARAM
WndProcGraph   PROTO hwnd:HWND, iMsg:UINT, wParam:WPARAM, lParam:LPARAM
WndProcCaption PROTO hwnd:HWND, iMsg:UINT, wParam:WPARAM, lParam:LPARAM

; ---------------------------------------------------------------------------

.data
hIns            HINSTANCE ?
HwndMainWindow  HWND ?
gScaleForFpu    SDWORD SCALE_VALUE


.code

; ===========================================================================

WinMain proc frame_macro hInstance:HINSTANCE, hPrevInstance:HINSTANCE, szCmdLine:PSTR, iCmdShow:DWORD
    local msg:MSG

    mov cax, [hInstance]
    mov [hIns], cax

    invoke RegisterWindowClasses
    .if cax == 0
        xor cax, cax
        ret
    .endif

    invoke CreateMainWindow
    mov [HwndMainWindow], cax
    .if [HwndMainWindow] == 0
        xor cax, cax
        ret
    .endif

    invoke ShowWindow, [HwndMainWindow], SW_SHOWNORMAL
    invoke UpdateWindow, [HwndMainWindow]

message_loop:
    invoke GetMessage, addr msg, NULL, 0, 0
    cmp eax, -1
    je message_error
    .if eax == 0
        jmp message_done
    .endif
    invoke TranslateMessage, addr msg
    invoke DispatchMessage, addr msg
    jmp message_loop

message_done:
    mov eax, dword ptr [msg].wParam
    ret

message_error:
    xor eax, eax
    ret
WinMain endp

; ===========================================================================

RegisterWindowClasses proc frame_macro
    local wc:WNDCLASSEX

    mov wc.cbSize, sizeof WNDCLASSEX
    mov wc.style, CS_HREDRAW or CS_VREDRAW
    mov cax, offset WndProcMain
    mov wc.lpfnWndProc, cax
    mov wc.cbClsExtra, 0
    mov wc.cbWndExtra, 0
    mov cax, [hIns]
    mov wc.hInstance, cax
    invoke LoadCursor, NULL, IDC_ARROW
    mov wc.hCursor, cax
    invoke GetStockObject, WHITE_BRUSH
    mov wc.hbrBackground, cax
    mov wc.lpszMenuName, NULL
    mov cax, $CTA0("FunctionGraphMainClass")
    mov wc.lpszClassName, cax
    mov wc.hIcon, NULL
    mov wc.hIconSm, NULL
    invoke RegisterClassEx, addr wc
    .if cax == 0
        xor eax, eax
        ret
    .endif

    mov wc.cbSize, sizeof WNDCLASSEX
    mov wc.style, CS_HREDRAW or CS_VREDRAW
    mov cax, offset WndProcGraph
    mov wc.lpfnWndProc, cax
    mov wc.cbClsExtra, 0
    mov wc.cbWndExtra, 0
    mov cax, [hIns]
    mov wc.hInstance, cax
    invoke LoadCursor, NULL, IDC_CROSS
    mov wc.hCursor, cax
    invoke GetStockObject, WHITE_BRUSH
    mov wc.hbrBackground, cax
    mov wc.lpszMenuName, NULL
    mov cax, $CTA0("FunctionGraphChildClass")
    mov wc.lpszClassName, cax
    mov wc.hIcon, NULL
    mov wc.hIconSm, NULL
    invoke RegisterClassEx, addr wc
    .if cax == 0
        xor eax, eax
        ret
    .endif

    mov wc.cbSize, sizeof WNDCLASSEX
    mov wc.style, CS_HREDRAW or CS_VREDRAW
    mov cax, offset WndProcCaption
    mov wc.lpfnWndProc, cax
    mov wc.cbClsExtra, 0
    mov wc.cbWndExtra, 0
    mov cax, [hIns]
    mov wc.hInstance, cax
    invoke LoadCursor, NULL, IDC_SIZEALL
    mov wc.hCursor, cax
    invoke GetStockObject, LTGRAY_BRUSH
    mov wc.hbrBackground, cax
    mov wc.lpszMenuName, NULL
    mov cax, $CTA0("FunctionGraphCaptionClass")
    mov wc.lpszClassName, cax
    mov wc.hIcon, NULL
    mov wc.hIconSm, NULL
    invoke RegisterClassEx, addr wc
    ret
RegisterWindowClasses endp

; ===========================================================================

CreateMainWindow proc frame_macro
    local hwnd:HWND

    invoke CreateWindowEx, 0, $CTA0("FunctionGraphMainClass"), $CTA0("Function graphs"), WS_OVERLAPPEDWINDOW or WS_CLIPCHILDREN, 40, 40, 980, 760, NULL, NULL, [hIns], NULL
    mov [hwnd], cax
    mov cax, [hwnd]
    ret
CreateMainWindow endp

; ===========================================================================

CreateGraphWindow proc frame_macro hParent:HWND, pFunction:cword, xMin:SDWORD, xMax:SDWORD, exponent:SDWORD, pTitle:LPCTSTR, titleLen:DWORD, x:SDWORD, y:SDWORD, controlId:HMENU
    local pInfo:cword
    local hwndGraph:HWND
    local hwndCaption:HWND
    local graphY:SDWORD
    local graphHeight:SDWORD

    invoke GlobalAlloc, GPTR, sizeof GRAPHINFO
    mov [pInfo], cax
    .if [pInfo] == 0
        xor cax, cax
        ret
    .endif

    mov cax, [pInfo]
    mov cdx, [pFunction]
    mov [cax].GRAPHINFO.giFunction, cdx
    mov edx, [xMin]
    mov [cax].GRAPHINFO.giXMin, edx
    mov edx, [xMax]
    mov [cax].GRAPHINFO.giXMax, edx
    mov edx, [exponent]
    mov [cax].GRAPHINFO.giExponent, edx
    mov cdx, [pTitle]
    mov [cax].GRAPHINFO.giTitle, cdx
    mov edx, [titleLen]
    mov [cax].GRAPHINFO.giTitleLen, edx
    mov dword ptr [cax].GRAPHINFO.giScaleX, SCALE_VALUE
    mov dword ptr [cax].GRAPHINFO.giScaleY, SCALE_VALUE
    xor edx, edx
    mov [cax].GRAPHINFO.giCurveRegion, cdx
    mov dword ptr [cax].GRAPHINFO.giIsScaling, 0
    mov dword ptr [cax].GRAPHINFO.giCaptionDragging, 0

    mov eax, [y]
    add eax, GRAPH_CAPTION_H
    mov [graphY], eax
    mov [graphHeight], 274

    invoke CreateWindowEx, 0, $CTA0("FunctionGraphChildClass"), NULL, WS_CHILD or WS_VISIBLE or WS_BORDER or WS_CLIPSIBLINGS, [x], [graphY], 440, [graphHeight], [hParent], [controlId], [hIns], NULL
    mov [hwndGraph], cax
    .if [hwndGraph] == 0
        mov cax, [pInfo]
        invoke GlobalFree, cax
        xor cax, cax
        ret
    .endif

    invoke CreateWindowEx, 0, $CTA0("FunctionGraphCaptionClass"), NULL, WS_CHILD or WS_VISIBLE or WS_BORDER or WS_CLIPSIBLINGS, [x], [y], 440, GRAPH_CAPTION_H, [hParent], NULL, [hIns], NULL
    mov [hwndCaption], cax
    .if [hwndCaption] == 0
        invoke DestroyWindow, [hwndGraph]
        mov cax, [pInfo]
        invoke GlobalFree, cax
        xor cax, cax
        ret
    .endif

    mov cax, [pInfo]
    mov cdx, [hwndGraph]
    mov [cax].GRAPHINFO.giGraphHwnd, cdx
    mov cdx, [hwndCaption]
    mov [cax].GRAPHINFO.giCaptionHwnd, cdx

ifdef _WIN64
    mov cax, [pInfo]
    invoke SetWindowLongPtr, [hwndGraph], GWL_USERDATA, cax
    mov cax, [pInfo]
    invoke SetWindowLongPtr, [hwndCaption], GWL_USERDATA, cax
else
    mov cax, [pInfo]
    invoke SetWindowLong, [hwndGraph], GWL_USERDATA, cax
    mov cax, [pInfo]
    invoke SetWindowLong, [hwndCaption], GWL_USERDATA, cax
endif

    invoke InvalidateRect, [hwndGraph], NULL, TRUE
    invoke InvalidateRect, [hwndCaption], NULL, TRUE
    mov cax, [hwndGraph]
    ret
CreateGraphWindow endp

; ===========================================================================

UpdateGraphWindow proc frame_macro hParent:HWND, controlId:DWORD, xMin:SDWORD, xMax:SDWORD, exponent:SDWORD
    local hwndChild:HWND
    local pInfo:cword

    invoke GetDlgItem, [hParent], [controlId]
    mov [hwndChild], cax
    .if [hwndChild] == 0
        xor eax, eax
        ret
    .endif

ifdef _WIN64
    invoke GetWindowLongPtr, [hwndChild], GWL_USERDATA
else
    invoke GetWindowLong, [hwndChild], GWL_USERDATA
endif

    mov [pInfo], cax
    .if [pInfo] != 0
        mov cax, [pInfo]
        mov edx, [xMin]
        mov [cax].GRAPHINFO.giXMin, edx
        mov edx, [xMax]
        mov [cax].GRAPHINFO.giXMax, edx
        mov edx, [exponent]
        mov [cax].GRAPHINFO.giExponent, edx
        mov dword ptr [cax].GRAPHINFO.giScaleX, SCALE_VALUE
        mov dword ptr [cax].GRAPHINFO.giScaleY, SCALE_VALUE
        invoke InvalidateRect, [hwndChild], NULL, TRUE
    .endif
    xor eax, eax
    ret
UpdateGraphWindow endp

; ===========================================================================

MulFixed proc frame_macro a:SDWORD, b:SDWORD
ifdef _WIN64
    movsxd rax, dword ptr [a]
    movsxd rcx, dword ptr [b]
    imul rax, rcx
    cqo							; rdx:rax
    mov ecx, SCALE_VALUE
    idiv rcx
    cmp eax, MAX_FIXED_VALUE
    jle mul_fixed_upper_ok64
    mov eax, MAX_FIXED_VALUE
mul_fixed_upper_ok64:
    cmp eax, -MAX_FIXED_VALUE
    jge mul_fixed_lower_ok64
    mov eax, -MAX_FIXED_VALUE
mul_fixed_lower_ok64:
else
    mov eax, [a]
    imul dword ptr [b]
    mov ecx, SCALE_VALUE
    idiv ecx
    cmp eax, MAX_FIXED_VALUE
    jle mul_fixed_upper_ok32
    mov eax, MAX_FIXED_VALUE
mul_fixed_upper_ok32:
    cmp eax, -MAX_FIXED_VALUE
    jge mul_fixed_lower_ok32
    mov eax, -MAX_FIXED_VALUE
mul_fixed_lower_ok32:
endif
    ret
MulFixed endp

; ===========================================================================

CallGraphFunction proc frame_macro pFunction:cword, xFixed:SDWORD, exponent:SDWORD
ifdef _WIN64
    mov ecx, [xFixed]
    mov edx, [exponent]
    sub rsp, 20h
    call qword ptr [pFunction]
    add rsp, 20h
else
    push dword ptr [exponent]
    push dword ptr [xFixed]
    call dword ptr [pFunction]
endif
    ret
CallGraphFunction endp

; ===========================================================================

PowerFunction proc frame_macro xFixed:SDWORD, exponent:SDWORD
    local baseValue:SDWORD
    local resultValue:SDWORD
    local unsignedExponent:DWORD
    local negativeExponent:DWORD

    mov eax, [xFixed]
    mov [baseValue], eax
    mov eax, [exponent]
    mov [negativeExponent], 0
    test eax, eax
    jge power_abs_ready
    mov [negativeExponent], 1
    neg eax
power_abs_ready:
    mov [unsignedExponent], eax
    mov [resultValue], SCALE_VALUE

power_loop:
    cmp dword ptr [unsignedExponent], 0
    je power_done
    test dword ptr [unsignedExponent], 1
    jz power_skip_multiply
    invoke MulFixed, [resultValue], [baseValue]
    mov [resultValue], eax
power_skip_multiply:
    invoke MulFixed, [baseValue], [baseValue]
    mov [baseValue], eax
    shr dword ptr [unsignedExponent], 1
    jmp power_loop

power_done:
    cmp dword ptr [negativeExponent], 0
    je power_return
    cmp dword ptr [resultValue], 0
    jne power_reciprocal
    mov eax, MAX_FIXED_VALUE
    mov [resultValue], eax
    jmp power_return

power_reciprocal:
    mov eax, SCALE_VALUE * SCALE_VALUE
    cdq
    idiv dword ptr [resultValue]
    cmp eax, MAX_FIXED_VALUE
    jle power_reciprocal_upper_ok
    mov eax, MAX_FIXED_VALUE
power_reciprocal_upper_ok:
    cmp eax, -MAX_FIXED_VALUE
    jge power_reciprocal_lower_ok
    mov eax, -MAX_FIXED_VALUE
power_reciprocal_lower_ok:
    mov [resultValue], eax

power_return:
    mov eax, [resultValue]
    ret
PowerFunction endp

; ===========================================================================

SinFunction proc frame_macro xFixed:SDWORD, exponent:SDWORD
    local yValue:SDWORD
    fild dword ptr [xFixed]
    fidiv dword ptr [gScaleForFpu]
    fsin
    fimul dword ptr [gScaleForFpu]
    fistp dword ptr [yValue]
    mov eax, [yValue]
    ret
SinFunction endp

CosFunction proc frame_macro xFixed:SDWORD, exponent:SDWORD
    local yValue:SDWORD
    fild dword ptr [xFixed]
    fidiv dword ptr [gScaleForFpu]
    fcos
    fimul dword ptr [gScaleForFpu]
    fistp dword ptr [yValue]
    mov eax, [yValue]
    ret
CosFunction endp

; ===========================================================================

WndProcMain proc frame_macro hwnd:HWND, iMsg:UINT, wParam:WPARAM, lParam:LPARAM
    local translated:BOOL
    local xMinValue:SDWORD
    local xMaxValue:SDWORD
    local exponentValue:SDWORD

    .if [iMsg] == WM_CREATE
        invoke CreateWindowEx, 0, $CTA0("STATIC"), $CTA0("X min:"), WS_CHILD or WS_VISIBLE, 10, 10, 45, 22, [hwnd], NULL, [hIns], NULL
        invoke CreateWindowEx, WS_EX_CLIENTEDGE, $CTA0("EDIT"), $CTA0("-5"), WS_CHILD or WS_VISIBLE or WS_BORDER or ES_AUTOHSCROLL, 55, 8, 55, 24, [hwnd], IDC_XMIN, [hIns], NULL

        invoke CreateWindowEx, 0, $CTA0("STATIC"), $CTA0("X max:"), WS_CHILD or WS_VISIBLE, 120, 10, 50, 22, [hwnd], NULL, [hIns], NULL
        invoke CreateWindowEx, WS_EX_CLIENTEDGE, $CTA0("EDIT"), $CTA0("5"), WS_CHILD or WS_VISIBLE or WS_BORDER or ES_AUTOHSCROLL, 170, 8, 55, 24, [hwnd], IDC_XMAX, [hIns], NULL

        invoke CreateWindowEx, 0, $CTA0("STATIC"), $CTA0("Power n:"), WS_CHILD or WS_VISIBLE, 235, 10, 58, 22, [hwnd], NULL, [hIns], NULL
        invoke CreateWindowEx, WS_EX_CLIENTEDGE, $CTA0("EDIT"), $CTA0("2"), WS_CHILD or WS_VISIBLE or WS_BORDER or ES_AUTOHSCROLL, 293, 8, 50, 24, [hwnd], IDC_EXPONENT, [hIns], NULL

        invoke CreateWindowEx, 0, $CTA0("BUTTON"), $CTA0("Rebuild graphs"), WS_CHILD or WS_VISIBLE or WS_TABSTOP or BS_PUSHBUTTON, 355, 7, 130, 26, [hwnd], IDC_UPDATE, [hIns], NULL

        invoke CreateGraphWindow, [hwnd], offset PowerFunction, -5, 5, 2, $CTA0("y = x^n"), 7, 10, 50, ID_GRAPH_POWER
        invoke CreateGraphWindow, [hwnd], offset SinFunction, -5, 5, 0, $CTA0("y = sin(x)"), 10, 465, 50, ID_GRAPH_SIN
        invoke CreateGraphWindow, [hwnd], offset CosFunction, -5, 5, 0, $CTA0("y = cos(x)"), 10, 10, 365, ID_GRAPH_COS

        xor eax, eax
        ret

    .elseif [iMsg] == WM_COMMAND
        mov eax, dword ptr [wParam]
        and eax, 0FFFFh
        .if eax == IDC_UPDATE
            invoke GetDlgItemInt, [hwnd], IDC_XMIN, addr translated, TRUE
            mov [xMinValue], eax
            .if translated == FALSE
                jmp invalid_interval
            .endif

            invoke GetDlgItemInt, [hwnd], IDC_XMAX, addr translated, TRUE
            mov [xMaxValue], eax
            .if translated == FALSE
                jmp invalid_interval
            .endif

            invoke GetDlgItemInt, [hwnd], IDC_EXPONENT, addr translated, TRUE
            mov [exponentValue], eax
            .if translated == FALSE
                jmp invalid_interval
            .endif
			
            .if [xMinValue] < MIN_INTERVAL
                jmp invalid_interval
            .endif
            .if [xMinValue] > MAX_INTERVAL
                jmp invalid_interval
            .endif
            .if [xMaxValue] < MIN_INTERVAL
                jmp invalid_interval
            .endif
            .if [xMaxValue] > MAX_INTERVAL
                jmp invalid_interval
            .endif
			
            mov eax, [xMinValue]
            cmp eax, [xMaxValue]
            jge invalid_interval

            invoke UpdateGraphWindow, [hwnd], ID_GRAPH_POWER, [xMinValue], [xMaxValue], [exponentValue]
            invoke UpdateGraphWindow, [hwnd], ID_GRAPH_SIN, [xMinValue], [xMaxValue], 0
            invoke UpdateGraphWindow, [hwnd], ID_GRAPH_COS, [xMinValue], [xMaxValue], 0
            xor eax, eax
            ret

invalid_interval:
            invoke MessageBox, [hwnd], $CTA0("Enter an interval from -100 to 100 (X min must be less than X max) and an integer exponent."), $CTA0("Invalid input"), MB_OK or MB_ICONWARNING
            xor eax, eax
            ret
        .endif

    .elseif [iMsg] == WM_DESTROY
        invoke PostQuitMessage, 0
        xor eax, eax
        ret
    .endif

    invoke DefWindowProc, [hwnd], [iMsg], [wParam], [lParam]
    ret
WndProcMain endp

; ===========================================================================

WndProcGraph proc frame_macro hwnd:HWND, iMsg:UINT, wParam:WPARAM, lParam:LPARAM
    local ps:PAINTSTRUCT
    local rc:RECT
    local pInfo:cword
    local pFunction:cword
    local hdc:HDC
    local hBrush:HBRUSH
    local hPen:HPEN
    local oldPen:HGDIOBJ
    local savedDC:DWORD

    local xMinValue:SDWORD
    local xMaxValue:SDWORD
    local exponentValue:SDWORD
    local xBase:SDWORD
    local xSpan:SDWORD				; длина интервала X в fixed-point
	
    local plotLeft:SDWORD			; область построения
    local plotTop:SDWORD
    local plotRight:SDWORD
    local plotBottom:SDWORD
    local plotWidth:SDWORD
    local plotHeight:SDWORD
	
    local yMin:SDWORD
    local yMax:SDWORD
    local yRange:SDWORD
    local xFixed:SDWORD				; координаты в fixed-point
    local yFixed:SDWORD
    local index:SDWORD				; текущий номер пикселя по X
    local yPixel:SDWORD
    local xZero:SDWORD				; экранные координаты осей
    local yZero:SDWORD
    local firstPoint:DWORD			; флаг первой точки
	
    local scaleXValue:SDWORD		; текущий масштаб
    local scaleYValue:SDWORD
    local graphCenterX:SDWORD
    local graphCenterY:SDWORD
    local graphPixelX:SDWORD
    local pt:POINT
    local deltaX:SDWORD
    local deltaY:SDWORD
    local hCurveRegion:HRGN			; регион, повторяющий форму кривой
    local hClipRegion:HRGN
    local hCurveBrush:HBRUSH
    local hCaption:HWND
    local clipRight:SDWORD
    local clipBottom:SDWORD

    .if [iMsg] == WM_ERASEBKGND
        mov eax, 1
        ret

    .elseif [iMsg] == WM_PAINT
        invoke BeginPaint, [hwnd], addr ps
        mov [hdc], cax
        invoke GetClientRect, [hwnd], addr rc
        invoke GetStockObject, WHITE_BRUSH
        mov [hBrush], cax
        invoke FillRect, [hdc], addr rc, [hBrush]

ifdef _WIN64
        invoke GetWindowLongPtr, [hwnd], GWL_USERDATA
else
        invoke GetWindowLong, [hwnd], GWL_USERDATA
endif
        mov [pInfo], cax
        .if [pInfo] == 0
            invoke EndPaint, [hwnd], addr ps
            xor eax, eax
            ret
        .endif

        mov cax, [pInfo]
        mov cdx, [cax].GRAPHINFO.giCurveRegion
        mov [hCurveRegion], cdx
        .if [hCurveRegion] != 0
            invoke DeleteObject, [hCurveRegion]
            mov cax, [pInfo]
            xor edx, edx
            mov [cax].GRAPHINFO.giCurveRegion, cdx
        .endif

        mov cax, [pInfo]
        mov cdx, [cax].GRAPHINFO.giFunction
        mov [pFunction], cdx
        mov edx, [cax].GRAPHINFO.giXMin
        mov [xMinValue], edx
        mov edx, [cax].GRAPHINFO.giXMax
        mov [xMaxValue], edx
        mov edx, [cax].GRAPHINFO.giExponent
        mov [exponentValue], edx
        mov edx, [cax].GRAPHINFO.giScaleX
        mov [scaleXValue], edx
        mov edx, [cax].GRAPHINFO.giScaleY
        mov [scaleYValue], edx

        mov [plotLeft], 36
        mov [plotTop], 12
        mov eax, [rc].right
        sub eax, 12
        mov [plotRight], eax
        mov eax, [rc].bottom
        sub eax, 18
        mov [plotBottom], eax

        mov eax, [plotRight]
        sub eax, [plotLeft]
        mov [plotWidth], eax
        mov eax, [plotBottom]
        sub eax, [plotTop]
        mov [plotHeight], eax

        .if [plotWidth] <= 2
            invoke EndPaint, [hwnd], addr ps
            xor eax, eax
            ret
        .endif
        .if [plotHeight] <= 2
            invoke EndPaint, [hwnd], addr ps
            xor eax, eax
            ret
        .endif

        mov eax, [plotLeft]
        add eax, [plotRight]
        sar eax, 1
        mov [graphCenterX], eax
        mov eax, [plotTop]
        add eax, [plotBottom]
        sar eax, 1
        mov [graphCenterY], eax

        ; xBase = xmin * 1000 ; xSpan = (xmax - xmin) * 1000
        mov eax, [xMinValue]
        imul eax, SCALE_VALUE
        mov [xBase], eax
        mov eax, [xMaxValue]
        sub eax, [xMinValue]
        imul eax, SCALE_VALUE
        mov [xSpan], eax

        mov [yMin], 7FFFFFFFh
        mov [yMax], 80000000h
        mov [index], 0

scan_graph:
        mov eax, [xSpan]			; переводим номер пикселя в координату X
        imul dword ptr [index]
        cdq
        idiv dword ptr [plotWidth]
        add eax, [xBase]
        mov [xFixed], eax
		
        invoke CallGraphFunction, [pFunction], [xFixed], [exponentValue]
        mov [yFixed], eax
        mov eax, [yFixed]
		
        .if eax < [yMin]
            mov [yMin], eax
        .endif
        .if eax > [yMax]
            mov [yMax], eax
        .endif
		
        inc dword ptr [index]
        mov eax, [index]
        cmp eax, [plotWidth]
        jle scan_graph

        mov eax, [yMax]					; добавление вертикального отступа
        sub eax, [yMin]
        .if eax == 0
            mov eax, SCALE_VALUE
        .endif
        cdq
        mov ecx, 10
        idiv ecx
        .if eax == 0
            mov eax, 1
        .endif
        add [yMax], eax
        sub [yMin], eax
        mov eax, [yMax]
        sub eax, [yMin]
        mov [yRange], eax
        .if [yRange] <= 0
            mov [yRange], 1
        .endif

        invoke CreatePen, PS_SOLID, 1, 00A0A0A0h
        mov [hPen], cax
        .if [hPen] != 0
            mov cax, [hPen]
            invoke SelectObject, [hdc], cax
            mov [oldPen], cax

            mov eax, [plotBottom]		; вычисление положения горизонтальной оси
            mov [yZero], eax
            .if [yMin] <= 0 && [yMax] >= 0
                mov eax, 0
                sub eax, [yMin]
                imul dword ptr [plotHeight]
                cdq
                idiv dword ptr [yRange]
                mov edx, [plotBottom]
                sub edx, eax
                mov [yZero], edx
            .endif
			
            invoke MoveToEx, [hdc], [plotLeft], [yZero], NULL
            invoke LineTo, [hdc], [plotRight], [yZero]

            mov eax, [plotLeft]			; вычисление положения вертикальной оси
            mov [xZero], eax
            .if [xMinValue] <= 0 && [xMaxValue] >= 0
                mov eax, 0
                sub eax, [xMinValue]
                imul dword ptr [plotWidth]
                cdq
                mov ecx, [xMaxValue]
                sub ecx, [xMinValue]
                idiv ecx
                add eax, [plotLeft]
                mov [xZero], eax
            .endif
			
            invoke MoveToEx, [hdc], [xZero], [plotTop], NULL
            invoke LineTo, [hdc], [xZero], [plotBottom]

            mov cax, [oldPen]
            invoke SelectObject, [hdc], cax
            mov cax, [hPen]
            invoke DeleteObject, cax
        .endif


        invoke SaveDC, [hdc]
        mov [savedDC], eax
        invoke IntersectClipRect, [hdc], [plotLeft], [plotTop], [plotRight], [plotBottom]

        invoke CreatePen, PS_SOLID, GRAPH_CURVE_WIDTH, 00D07020h
        mov [hPen], cax
        .if [hPen] != 0
            mov cax, [hPen]
            invoke SelectObject, [hdc], cax
            mov [oldPen], cax

            invoke BeginPath, [hdc]
            .if eax != 0
                mov [firstPoint], 1
                mov [index], 0

plot_graph_path:
                ; xFixed = xmin + (xmax - xmin) * index / plotWidth
                mov eax, [xSpan]
                imul dword ptr [index]
                cdq
                idiv dword ptr [plotWidth]
                add eax, [xBase]
                mov [xFixed], eax

                invoke CallGraphFunction, [pFunction], [xFixed], [exponentValue]
                mov [yFixed], eax

                mov eax, [yFixed]				; перевод Y в экранную координату
                sub eax, [yMin]
                imul dword ptr [plotHeight]
                cdq
                idiv dword ptr [yRange]
                mov edx, [plotBottom]
                sub edx, eax
                mov eax, edx					; масштабирование вокруг центра
                sub eax, [graphCenterY]
                imul dword ptr [scaleYValue]
                cdq
                mov ecx, SCALE_VALUE
                idiv ecx
                add eax, [graphCenterY]
                mov [yPixel], eax

                mov eax, [plotLeft]				; вычисление X с учётом масштабирования
                add eax, [index]
                sub eax, [graphCenterX]
                imul dword ptr [scaleXValue]
                cdq
                mov ecx, SCALE_VALUE
                idiv ecx
                add eax, [graphCenterX]
                mov [graphPixelX], eax

                .if [firstPoint] != 0
                    invoke MoveToEx, [hdc], [graphPixelX], [yPixel], NULL
                    mov [firstPoint], 0
                .else
                    invoke LineTo, [hdc], [graphPixelX], [yPixel]
                .endif

                inc dword ptr [index]
                mov eax, [index]
                cmp eax, [plotWidth]
                jle plot_graph_path


                invoke EndPath, [hdc]
				
                .if eax != 0
                    invoke WidenPath, [hdc]		; изменяем текущий путь так, чтобы он описывал площадь, которую заняла бы линия при рисовании выбранным пером
                    .if eax != 0
                        invoke PathToRegion, [hdc]
                        mov [hCurveRegion], cax

                        .if [hCurveRegion] != 0		; создание прямоугольной области ограничения
                            mov eax, [plotRight]
                            inc eax
                            mov [clipRight], eax
                            mov eax, [plotBottom]
                            inc eax
                            mov [clipBottom], eax
                            invoke CreateRectRgn, [plotLeft], [plotTop], [clipRight], [clipBottom]
                            mov [hClipRegion], cax

                            .if [hClipRegion] != 0
								; пересечение двух регионов -> hCurveRegion
                                invoke CombineRgn, [hCurveRegion], [hCurveRegion], [hClipRegion], RGN_AND
                                .if eax == 0
                                    invoke DeleteObject, [hCurveRegion]
                                    mov [hCurveRegion], 0
                                .endif
                                invoke DeleteObject, [hClipRegion]
                            .else
                                invoke DeleteObject, [hCurveRegion]
                                mov [hCurveRegion], 0
                            .endif

                            .if [hCurveRegion] != 0		; сохраняем регион в pInfo
                                mov cax, [pInfo]
                                mov cdx, [hCurveRegion]
                                mov [cax].GRAPHINFO.giCurveRegion, cdx

                                invoke CreateSolidBrush, 00D07020h
                                mov [hCurveBrush], cax
                                .if [hCurveBrush] != 0
                                    invoke FillRgn, [hdc], [hCurveRegion], [hCurveBrush]
                                    invoke DeleteObject, [hCurveBrush]
                                .endif
                            .endif
                        .else
                            invoke AbortPath, [hdc]
                        .endif
                    .else
                        invoke AbortPath, [hdc]
                    .endif
                .else
                    invoke AbortPath, [hdc]
                .endif
            .endif
        .endif

        .if [savedDC] != 0
            invoke RestoreDC, [hdc], [savedDC]
        .elseif [hPen] != 0
            mov cax, [oldPen]
            invoke SelectObject, [hdc], cax
        .endif
        .if [hPen] != 0
            invoke DeleteObject, [hPen]
        .endif

        invoke EndPaint, [hwnd], addr ps
        xor eax, eax
        ret

    .elseif [iMsg] == WM_SETCURSOR
        ; Show the scaling cursor only when the pointer is over the curve HRGN.
ifdef _WIN64
        invoke GetWindowLongPtr, [hwnd], GWL_USERDATA
else
        invoke GetWindowLong, [hwnd], GWL_USERDATA
endif
        mov [pInfo], cax
        .if [pInfo] != 0
            invoke GetCursorPos, addr pt
            invoke ScreenToClient, [hwnd], addr pt
            mov cax, [pInfo]
            mov cdx, [cax].GRAPHINFO.giCurveRegion
            .if cdx != 0
                invoke PtInRegion, cdx, [pt].x, [pt].y
                .if eax != 0
                    invoke LoadCursor, NULL, IDC_SIZEALL
                    invoke SetCursor, cax
                    mov eax, TRUE
                    ret
                .endif
            .endif
        .endif
        invoke DefWindowProc, [hwnd], [iMsg], [wParam], [lParam]
        ret

    .elseif [iMsg] == WM_LBUTTONDOWN
ifdef _WIN64
        invoke GetWindowLongPtr, [hwnd], GWL_USERDATA
else
        invoke GetWindowLong, [hwnd], GWL_USERDATA
endif
        mov [pInfo], cax
        .if [pInfo] != 0
            mov eax, dword ptr [lParam]
            movsx eax, ax
            mov [deltaX], eax
            mov eax, dword ptr [lParam]
            shr eax, 16
            movsx eax, ax
            mov [deltaY], eax

            mov cax, [pInfo]
            mov cdx, [cax].GRAPHINFO.giCurveRegion
            .if cdx != 0
                invoke PtInRegion, cdx, [deltaX], [deltaY]
                .if eax != 0
                    mov cax, [pInfo]
                    mov edx, [deltaX]
                    mov [cax].GRAPHINFO.giScaleStartMouseX, edx
                    mov edx, [deltaY]
                    mov [cax].GRAPHINFO.giScaleStartMouseY, edx
                    mov edx, [cax].GRAPHINFO.giScaleX
                    mov [cax].GRAPHINFO.giScaleStartX, edx
                    mov edx, [cax].GRAPHINFO.giScaleY
                    mov [cax].GRAPHINFO.giScaleStartY, edx
                    mov dword ptr [cax].GRAPHINFO.giIsScaling, 1
                    invoke SetCapture, [hwnd]
                .endif
            .endif
        .endif
        xor eax, eax
        ret

    .elseif [iMsg] == WM_MOUSEMOVE
ifdef _WIN64
        invoke GetWindowLongPtr, [hwnd], GWL_USERDATA
else
        invoke GetWindowLong, [hwnd], GWL_USERDATA
endif
        mov [pInfo], cax
        .if [pInfo] != 0
            mov cax, [pInfo]
            .if [cax].GRAPHINFO.giIsScaling != 0
                invoke GetCursorPos, addr pt
                invoke ScreenToClient, [hwnd], addr pt

                mov cax, [pInfo]
                mov edx, [pt].x
                sub edx, [cax].GRAPHINFO.giScaleStartMouseX
                imul edx, GRAPH_SCALE_SENS
                add edx, [cax].GRAPHINFO.giScaleStartX
                .if edx < GRAPH_SCALE_MIN
                    mov edx, GRAPH_SCALE_MIN
                .elseif edx > GRAPH_SCALE_MAX
                    mov edx, GRAPH_SCALE_MAX
                .endif
                mov [cax].GRAPHINFO.giScaleX, edx

                mov edx, [pt].y
                sub edx, [cax].GRAPHINFO.giScaleStartMouseY
                imul edx, GRAPH_SCALE_SENS
                neg edx
                add edx, [cax].GRAPHINFO.giScaleStartY
                .if edx < GRAPH_SCALE_MIN
                    mov edx, GRAPH_SCALE_MIN
                .elseif edx > GRAPH_SCALE_MAX
                    mov edx, GRAPH_SCALE_MAX
                .endif
                mov [cax].GRAPHINFO.giScaleY, edx

                invoke InvalidateRect, [hwnd], NULL, TRUE
            .endif
        .endif
        xor eax, eax
        ret

    .elseif [iMsg] == WM_LBUTTONUP
ifdef _WIN64
        invoke GetWindowLongPtr, [hwnd], GWL_USERDATA
else
        invoke GetWindowLong, [hwnd], GWL_USERDATA
endif
        mov [pInfo], cax
        .if [pInfo] != 0
            mov cax, [pInfo]
            mov dword ptr [cax].GRAPHINFO.giIsScaling, 0
        .endif
        invoke ReleaseCapture
        xor eax, eax
        ret

    .elseif [iMsg] == WM_CAPTURECHANGED
ifdef _WIN64
        invoke GetWindowLongPtr, [hwnd], GWL_USERDATA
else
        invoke GetWindowLong, [hwnd], GWL_USERDATA
endif
        mov [pInfo], cax
        .if [pInfo] != 0
            mov cax, [pInfo]
            mov dword ptr [cax].GRAPHINFO.giIsScaling, 0
        .endif
        xor eax, eax
        ret

    .elseif [iMsg] == WM_NCDESTROY
ifdef _WIN64
        invoke GetWindowLongPtr, [hwnd], GWL_USERDATA
        mov [pInfo], cax
        invoke SetWindowLongPtr, [hwnd], GWL_USERDATA, 0
else
        invoke GetWindowLong, [hwnd], GWL_USERDATA
        mov [pInfo], cax
        invoke SetWindowLong, [hwnd], GWL_USERDATA, 0
endif
        .if [pInfo] != 0
            ; Remove the caption's reference before freeing the shared record.
            mov cax, [pInfo]
            mov cdx, [cax].GRAPHINFO.giCaptionHwnd
            mov [hCaption], cdx
            .if [hCaption] != 0
ifdef _WIN64
                invoke SetWindowLongPtr, [hCaption], GWL_USERDATA, 0
else
                invoke SetWindowLong, [hCaption], GWL_USERDATA, 0
endif
                invoke DestroyWindow, [hCaption]
            .endif

            mov cax, [pInfo]
            mov cdx, [cax].GRAPHINFO.giCurveRegion
            .if cdx != 0
                invoke DeleteObject, cdx
            .endif

            mov cax, [pInfo]
            invoke GlobalFree, cax
        .endif
        invoke DefWindowProc, [hwnd], [iMsg], [wParam], [lParam]
        ret
    .endif

    invoke DefWindowProc, [hwnd], [iMsg], [wParam], [lParam]
    ret
WndProcGraph endp

; ===========================================================================

WndProcCaption proc frame_macro hwnd:HWND, iMsg:UINT, wParam:WPARAM, lParam:LPARAM
    local ps:PAINTSTRUCT
    local rc:RECT
    local pt:POINT
    local hdc:HDC
    local hBrush:HBRUSH
    local pInfo:cword
    local hParent:HWND
    local deltaX:SDWORD
    local deltaY:SDWORD
    local newX:SDWORD
    local newY:SDWORD
    local graphNewY:SDWORD
    local pTitle:LPCTSTR
    local titleLen:DWORD

    .if [iMsg] == WM_ERASEBKGND
        mov eax, 1
        ret

    .elseif [iMsg] == WM_PAINT
        invoke BeginPaint, [hwnd], addr ps
        mov [hdc], cax
        invoke GetClientRect, [hwnd], addr rc
        invoke GetStockObject, LTGRAY_BRUSH
        mov [hBrush], cax
        invoke FillRect, [hdc], addr rc, [hBrush]
        invoke SetBkMode, [hdc], TRANSPARENT
        invoke SetTextColor, [hdc], 0

ifdef _WIN64
        invoke GetWindowLongPtr, [hwnd], GWL_USERDATA
else
        invoke GetWindowLong, [hwnd], GWL_USERDATA
endif
        mov [pInfo], cax
        .if [pInfo] != 0
            mov cax, [pInfo]
            mov cdx, [cax].GRAPHINFO.giTitle
            mov [pTitle], cdx
            mov edx, [cax].GRAPHINFO.giTitleLen
            mov [titleLen], edx
            invoke TextOut, [hdc], 8, 5, [pTitle], [titleLen]
        .endif
        invoke EndPaint, [hwnd], addr ps
        xor eax, eax
        ret

    .elseif [iMsg] == WM_SETCURSOR
        invoke LoadCursor, NULL, IDC_SIZEALL
        invoke SetCursor, cax
        mov eax, TRUE
        ret

    .elseif [iMsg] == WM_LBUTTONDOWN
ifdef _WIN64
        invoke GetWindowLongPtr, [hwnd], GWL_USERDATA
else
        invoke GetWindowLong, [hwnd], GWL_USERDATA
endif
        mov [pInfo], cax
        .if [pInfo] != 0
            invoke GetCursorPos, addr pt
            mov cax, [pInfo]
            mov edx, [pt].x
            mov [cax].GRAPHINFO.giCaptionMouseX, edx
            mov edx, [pt].y
            mov [cax].GRAPHINFO.giCaptionMouseY, edx

            invoke GetWindowRect, [hwnd], addr rc
            invoke GetParent, [hwnd]
            mov [hParent], cax
            invoke MapWindowPoints, NULL, [hParent], addr rc, 2

            mov cax, [pInfo]
            mov edx, [rc].left
            mov [cax].GRAPHINFO.giCaptionStartX, edx
            mov edx, [rc].top
            mov [cax].GRAPHINFO.giCaptionStartY, edx
            mov dword ptr [cax].GRAPHINFO.giCaptionDragging, 1

            invoke SetCapture, [hwnd]
        .endif
        xor eax, eax
        ret

    .elseif [iMsg] == WM_MOUSEMOVE
ifdef _WIN64
        invoke GetWindowLongPtr, [hwnd], GWL_USERDATA
else
        invoke GetWindowLong, [hwnd], GWL_USERDATA
endif
        mov [pInfo], cax
        .if [pInfo] != 0
            mov cax, [pInfo]
            .if [cax].GRAPHINFO.giCaptionDragging != 0
                invoke GetCursorPos, addr pt

                mov cax, [pInfo]
                mov edx, [pt].x
                sub edx, [cax].GRAPHINFO.giCaptionMouseX
                mov [deltaX], edx
                mov edx, [pt].y
                sub edx, [cax].GRAPHINFO.giCaptionMouseY
                mov [deltaY], edx

                mov edx, [cax].GRAPHINFO.giCaptionStartX
                add edx, [deltaX]
                mov [newX], edx
                mov edx, [cax].GRAPHINFO.giCaptionStartY
                add edx, [deltaY]
                mov [newY], edx

                invoke SetWindowPos, [hwnd], NULL, [newX], [newY], 0, 0, SWP_NOSIZE or SWP_NOZORDER or SWP_NOACTIVATE

                mov cax, [pInfo]
                mov cdx, [cax].GRAPHINFO.giGraphHwnd
                mov eax, [newY]
                add eax, GRAPH_CAPTION_H
                mov [graphNewY], eax
                invoke SetWindowPos, cdx, NULL, [newX], [graphNewY], 0, 0, SWP_NOSIZE or SWP_NOZORDER or SWP_NOACTIVATE
            .endif
        .endif
        xor eax, eax
        ret

    .elseif [iMsg] == WM_LBUTTONUP
ifdef _WIN64
        invoke GetWindowLongPtr, [hwnd], GWL_USERDATA
else
        invoke GetWindowLong, [hwnd], GWL_USERDATA
endif
        mov [pInfo], cax
        .if [pInfo] != 0
            mov cax, [pInfo]
            mov dword ptr [cax].GRAPHINFO.giCaptionDragging, 0
        .endif
        invoke ReleaseCapture
        xor eax, eax
        ret

    .elseif [iMsg] == WM_CAPTURECHANGED
ifdef _WIN64
        invoke GetWindowLongPtr, [hwnd], GWL_USERDATA
else
        invoke GetWindowLong, [hwnd], GWL_USERDATA
endif
        mov [pInfo], cax
        .if [pInfo] != 0
            mov cax, [pInfo]
            mov dword ptr [cax].GRAPHINFO.giCaptionDragging, 0
        .endif
        xor eax, eax
        ret
    .endif

    invoke DefWindowProc, [hwnd], [iMsg], [wParam], [lParam]
    ret
WndProcCaption endp

end
