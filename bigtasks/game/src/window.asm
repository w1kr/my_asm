;----------------------------------------
; window.asm
; Модуль главного окна приложения
;----------------------------------------

.686
.model flat, stdcall
option casemap:none

include c:\masm32\include\windows.inc
include c:\masm32\include\user32.inc
include c:\masm32\include\kernel32.inc
include c:\masm32\include\gdi32.inc

include checkers.inc

;----------------------------------------

.const

MainWindowClassName 	db "CheckersMainWindow", 0
MainWindowTitle     	db "Checkers", 0
MainMenuWindowClassName db "CheckersMenuWindow", 0

MainTimerId equ 1

TimerBlackWins 	db "Time is up! Black wins!", 0
TimerWhiteWins 	db "Time is up! White wins!", 0
GameBlackWins 	db "Black wins!", 0
GameWhiteWins 	db "White wins!", 0

MenuTrackbarGetPos equ WM_USER
MainEscapeHotkeyId equ 2

EscapeCheckerClassName 		db "CheckersCheckerWindow", 0
EscapePlayerTopClassName 	db "PlayerInfoTopClass", 0
EscapePlayerBottomClassName db "PlayerInfoBottomClass", 0

.code

;----------------------------------------
; Регистрация класса главного окна
;----------------------------------------

RegisterMainWindow proc hIns:HINSTANCE

    local WndClass:WNDCLASSEX

    ; Заполняем структуру класса
    mov WndClass.cbSize, sizeof(WNDCLASSEX)
    mov WndClass.style, CS_HREDRAW or CS_VREDRAW
    mov WndClass.lpfnWndProc, offset WndProcMain

    mov WndClass.cbClsExtra, 0

    ; 4 байта дополнительной памяти для указателя на GameState
    mov WndClass.cbWndExtra, sizeof(dword)

    mov eax, [hIns]
    mov WndClass.hInstance, eax

    mov WndClass.hIcon, NULL
    mov WndClass.hIconSm, NULL

    invoke LoadCursor, NULL, IDC_ARROW
    mov WndClass.hCursor, eax

    mov WndClass.hbrBackground, COLOR_WINDOW + 1

    mov WndClass.lpszMenuName, NULL
    mov WndClass.lpszClassName, offset MainWindowClassName

    invoke RegisterClassEx, addr WndClass

    ret

RegisterMainWindow endp


;----------------------------------------
; Создание главного окна
;----------------------------------------

CreateMainWindow proc hIns:HINSTANCE

    local hwnd:HWND

    invoke RegisterCheckerClass, [hIns]

    .if eax == 0
        xor eax, eax
        ret
    .endif

    invoke RegisterPlayerInfoClasses, [hIns]

    .if eax == 0
        xor eax, eax
        ret
    .endif

    ; Регистрируем класс меню
    invoke RegisterMenuClass, [hIns]

    .if eax == 0
        xor eax, eax
        ret
    .endif

    ; Регистрируем класс главного окна
    invoke RegisterMainWindow, [hIns]

    .if eax == 0
        xor eax, eax
        ret
    .endif

    ; Создаём главное окно
    invoke CreateWindowEx, \
        WS_EX_APPWINDOW or WS_EX_CONTROLPARENT, \
        offset MainWindowClassName, \
        offset MainWindowTitle, \
        WS_OVERLAPPEDWINDOW, \
        CW_USEDEFAULT, \
        CW_USEDEFAULT, \
        800, \
        800, \
        NULL, \
        NULL, \
        [hIns], \
        NULL

    mov [hwnd], eax

    .if eax == NULL
        xor eax, eax
        ret
    .endif

    invoke ShowWindow, [hwnd], SW_SHOWNORMAL
    invoke UpdateWindow, [hwnd]

    mov eax, [hwnd]

    ret

CreateMainWindow endp


;----------------------------------------
; Расчёт маски подсказок
;
; showAll = 1:
;   вычислить все доступные шашки для подсказки.
;
; showAll = 0:
;   при серии отметить только шашку серии;
;   иначе очистить маску.
;----------------------------------------

WindowBuildHintMask proc uses ebx esi edi, \
    pGame:ptr GameState, showAll:DWORD, \
    pHintMaskLow:ptr DWORD, pHintMaskHigh:ptr DWORD

    local row:DWORD
    local col:DWORD
    local cellType:DWORD
    local cellIndex:DWORD
    local ownMan:DWORD
    local ownKing:DWORD
    local hasCapture:DWORD

    .if pGame == NULL
        ret
    .endif

    .if pHintMaskLow == NULL || pHintMaskHigh == NULL
        ret
    .endif

    mov esi, [pGame]

    ; Очищаем обе маски.
    mov eax, [pHintMaskLow]
    mov dword ptr [eax], 0

    mov eax, [pHintMaskHigh]
    mov dword ptr [eax], 0

    ; Во время серии подсвечиваем только шашку серии.
    .if [esi].GameState.captureInProgress == 1

        mov eax, [esi].GameState.captureRow
        imul eax, BOARD_SIZE
        add eax, [esi].GameState.captureCol
        mov [cellIndex], eax

        .if eax < 32

            mov edx, [pHintMaskLow]
            bts dword ptr [edx], eax

        .else

            sub eax, 32
            mov edx, [pHintMaskHigh]
            bts dword ptr [edx], eax

        .endif

        ret
    .endif

    .if [showAll] == 0
        ret
    .endif

    ; Определяем шашки текущего игрока.
    .if [esi].GameState.currentPlayer == PLAYER_WHITE

        mov [ownMan], CELL_WHITE_MAN
        mov [ownKing], CELL_WHITE_KING

    .elseif [esi].GameState.currentPlayer == PLAYER_BLACK

        mov [ownMan], CELL_BLACK_MAN
        mov [ownKing], CELL_BLACK_KING

    .else
        ret
    .endif

    ; Проверяем наличие обязательного взятия.
    invoke RulesHasAnyCapture, [pGame]
    mov [hasCapture], eax

    mov [row], 0

HintMaskRowLoop:

    mov eax, [row]

    .if eax >= BOARD_SIZE
        jmp HintMaskDone
    .endif

    mov [col], 0

HintMaskColLoop:

    mov eax, [col]

    .if eax >= BOARD_SIZE
        jmp HintMaskNextRow
    .endif

    ; Получаем содержимое клетки.
    invoke BoardGetCell, [pGame], [row], [col]
    mov [cellType], eax

    ; Пропускаем пустые и чужие шашки.
    mov eax, [cellType]

    .if eax != [ownMan] && eax != [ownKing]
        jmp HintMaskNextCol
    .endif

    ; Проверяем доступность взятия или обычного хода.
    .if [hasCapture] == 1

        invoke RulesHasCapture, [pGame], [row], [col]

    .else

        invoke RulesHasMoveFrom, [pGame], [row], [col]

    .endif

    .if eax == 1

        ; Индекс клетки: row * BOARD_SIZE + col.
        mov eax, [row]
        imul eax, BOARD_SIZE
        add eax, [col]
        mov [cellIndex], eax

        ; Устанавливаем бит в нужной маске.
        .if eax < 32

            mov edx, [pHintMaskLow]
            bts dword ptr [edx], eax

        .else

            sub eax, 32
            mov edx, [pHintMaskHigh]
            bts dword ptr [edx], eax

        .endif

    .endif

HintMaskNextCol:

    inc [col]
    jmp HintMaskColLoop

HintMaskNextRow:

    inc [row]
    jmp HintMaskRowLoop

HintMaskDone:

    ret

WindowBuildHintMask endp


;----------------------------------------
; Обработка сообщений главного окна
;----------------------------------------

WndProcMain proc stdcall hwnd:HWND, \
    iMsg:UINT, wParam:WPARAM, lParam:LPARAM

	local hIns:HINSTANCE
    local pGame:ptr GameState
    local ps:PAINTSTRUCT
    local hdc:HDC
    local sourceIndex:DWORD
    local targetIndex:DWORD
    local sourceRow:DWORD
    local sourceCol:DWORD
    local targetRow:DWORD
    local targetCol:DWORD
    local timeValue:DWORD

    ; Переменные для минимального размера окна
    local minRect:RECT
    local windowStyle:DWORD
    local windowExStyle:DWORD
	
	local clientRect:RECT
    local hMenu:HWND
	local hTrackbar:HWND
	local gameMinutes:DWORD
	
	local hChild:HWND
	
	local hintMaskLow:DWORD
    local hintMaskHigh:DWORD

    ;----------------------------------------
    ; Минимальный размер главного окна
    ;----------------------------------------

    .if [iMsg] == WM_GETMINMAXINFO

        ; Получаем указатель на MINMAXINFO
        mov eax, [lParam]

        .if eax == NULL
            jmp WndProcDefault
        .endif

        ; Получаем стиль главного окна
        invoke GetWindowLong, [hwnd], GWL_STYLE
        mov windowStyle, eax

        ; Получаем расширенный стиль
        invoke GetWindowLong, [hwnd], GWL_EXSTYLE
        mov windowExStyle, eax

        ; Задаём минимальный размер клиентской области
        mov minRect.left, 0
        mov minRect.top, 0
        mov minRect.right, 500
        mov minRect.bottom, 620

        ; Пересчитываем клиентские размеры
        ; во внешние размеры окна
        invoke AdjustWindowRectEx, \
            addr minRect, \
            windowStyle, \
            FALSE, \
            windowExStyle

        ; Записываем минимальную ширину и высоту
        ; в структуру MINMAXINFO
        mov eax, [lParam]

        mov ecx, minRect.right
        sub ecx, minRect.left
        mov [eax].MINMAXINFO.ptMinTrackSize.x, ecx

        mov ecx, minRect.bottom
        sub ecx, minRect.top
        mov [eax].MINMAXINFO.ptMinTrackSize.y, ecx

        xor eax, eax
        ret

        ;----------------------------------------
    ; Создание игрового состояния и меню
    ;----------------------------------------

    .elseif [iMsg] == WM_CREATE

        ; Создаём игровое состояние
        invoke GameCreate

        .if eax == NULL
            mov eax, -1
            ret
        .endif

        mov [pGame], eax

        ; Сохраняем указатель GameState
        invoke SetWindowLong, [hwnd], 0, [pGame]

        ; Получаем экземпляр приложения
        invoke GetWindowLong, [hwnd], GWL_HINSTANCE
        mov [hIns], eax

        ; Создаём дочернее окно меню
        invoke MenuCreate, [hwnd], [hIns]

        .if eax == NULL

            ; Освобождаем игровое состояние
            invoke GameDestroy, [pGame]

            ; Очищаем дополнительную память окна
            invoke SetWindowLong, [hwnd], 0, 0

            mov eax, -1
            ret

        .endif
		
		invoke RegisterHotKey, [hwnd], \
			MainEscapeHotkeyId, 0, VK_ESCAPE

        xor eax, eax
        ret
		
	;----------------------------------------
    ; Запуск игры из главного меню
    ;----------------------------------------

    .elseif [iMsg] == WM_MENU_PLAY

        ; Получаем игровое состояние.
        invoke GetWindowLong, [hwnd], 0
        mov [pGame], eax

        .if eax == NULL
            xor eax, eax
            ret
        .endif

        ; Находим окно меню.
        invoke FindWindowEx, [hwnd], NULL, \
            offset MainMenuWindowClassName, NULL

        mov [hMenu], eax

        .if eax == NULL
            xor eax, eax
            ret
        .endif

        ; Получаем Trackbar.
        invoke GetDlgItem, [hMenu], ID_MENU_TIME
        mov [hTrackbar], eax

        .if eax == NULL
            xor eax, eax
            ret
        .endif

        ; Считываем выбранное время в минутах.
        invoke SendMessage, [hTrackbar], \
            MenuTrackbarGetPos, 0, 0

        mov [gameMinutes], eax

        ; Сбрасываем игровое состояние.
        invoke GameReset, [pGame]

        ; Переводим минуты в секунды.
        mov eax, [gameMinutes]
        imul eax, 60

        ; Сохраняем длительность партии.
        mov ecx, [pGame]
        mov [ecx].GameState.gameDuration, eax

        ; Устанавливаем время обоим игрокам.
        mov [ecx].GameState.whiteTime, eax
        mov [ecx].GameState.blackTime, eax

        ; Скрываем меню.
        invoke ShowWindow, [hMenu], SW_HIDE

        invoke GetWindowLong, [hwnd], GWL_HINSTANCE
		mov [hIns], eax
		invoke PlayerInfoCreateAll, [hwnd], [hIns]

        .if eax == 0

            invoke MessageBox, [hwnd], \
                offset MainWindowTitle, \
                offset MainWindowTitle, \
                MB_OK or MB_ICONERROR

            xor eax, eax
            ret

        .endif

        ; Создаём шашки.
        invoke CheckerCreateAll, [hwnd], [pGame]

        .if eax == 0

            invoke MessageBox, [hwnd], \
                offset MainWindowTitle, \
                offset MainWindowTitle, \
                MB_OK or MB_ICONERROR

            xor eax, eax
            ret

        .endif

        ; Обновляем панели и доску.
        invoke PlayerInfoUpdate, [hwnd], [pGame]
        invoke InvalidateRect, [hwnd], NULL, TRUE

        xor eax, eax
        ret
		
	;----------------------------------------
    ; Выход из игры по Escape
    ;----------------------------------------

    .elseif [iMsg] == WM_HOTKEY

        mov eax, [wParam]

        .if eax != MainEscapeHotkeyId
            jmp WndProcDefault
        .endif

        ; Находим меню.
        invoke FindWindowEx, [hwnd], NULL, \
            offset MainMenuWindowClassName, NULL

        mov [hMenu], eax

        .if eax == NULL
            xor eax, eax
            ret
        .endif

        ; Если меню уже открыто — ничего не делаем.
        invoke IsWindowVisible, [hMenu]

        .if eax != 0
            xor eax, eax
            ret
        .endif

        ; Останавливаем игровой таймер.
        invoke KillTimer, [hwnd], MainTimerId

        ; Удаляем все окна шашек.
EscapeRemoveCheckers:

        invoke FindWindowEx, [hwnd], NULL, \
            offset EscapeCheckerClassName, NULL

        mov [hChild], eax

        .if eax != NULL
            invoke DestroyWindow, [hChild]
            jmp EscapeRemoveCheckers
        .endif

        ; Удаляем верхнюю панель игрока.
EscapeRemoveTopPanel:

        invoke FindWindowEx, [hwnd], NULL, \
            offset EscapePlayerTopClassName, NULL

        mov [hChild], eax

        .if eax != NULL
            invoke DestroyWindow, [hChild]
            jmp EscapeRemoveTopPanel
        .endif

        ; Удаляем нижнюю панель игрока.
EscapeRemoveBottomPanel:

        invoke FindWindowEx, [hwnd], NULL, \
            offset EscapePlayerBottomClassName, NULL

        mov [hChild], eax

        .if eax != NULL
            invoke DestroyWindow, [hChild]
            jmp EscapeRemoveBottomPanel
        .endif

        ; Сбрасываем игровое состояние.
        invoke GetWindowLong, [hwnd], 0
        mov [pGame], eax

        .if eax != NULL
            invoke GameReset, [pGame]
        .endif

        ; Показываем меню.
        invoke ShowWindow, [hMenu], SW_SHOW
        invoke SetWindowPos, [hMenu], HWND_TOP, \
            0, 0, 0, 0, \
            SWP_NOSIZE or SWP_NOMOVE

        ; Перестраиваем меню.
        invoke MenuLayout, [hMenu]

        ; Перерисовываем главное окно.
        invoke InvalidateRect, [hwnd], NULL, TRUE

        xor eax, eax
        ret

    ;----------------------------------------
    ; Таймер игры
    ;----------------------------------------

    .elseif [iMsg] == WM_TIMER

        ; Проверяем идентификатор таймера.
        mov eax, [wParam]

        .if eax != MainTimerId
            jmp WndProcDefault
        .endif

        ; Получаем GameState.
        invoke GetWindowLong, [hwnd], 0
        mov [pGame], eax

        .if eax == NULL
            xor eax, eax
            ret
        .endif

        ; Выполняем один тик игрового таймера.
        invoke GameTick, [pGame]

        ; Сохраняем результат.
        mov [timeValue], eax

        ;------------------------------------
        ; Игра продолжается.
        ;------------------------------------

        .if eax == PLAYER_NONE

            invoke PlayerInfoUpdate, [hwnd], [pGame]

        ;------------------------------------
        ; Победили чёрные.
        ;------------------------------------

        .elseif eax == PLAYER_BLACK

            invoke KillTimer, [hwnd], MainTimerId

            invoke MessageBox, [hwnd], \
                offset TimerBlackWins, \
                offset MainWindowTitle, \
                MB_OK or MB_ICONINFORMATION

            ; Сбрасываем игровое состояние.
            invoke GameReset, [pGame]

            ; Пересоздаём шашки.
            invoke CheckerRebuildAll, [hwnd], [pGame]

            ; Обновляем интерфейс.
            invoke PlayerInfoUpdate, [hwnd], [pGame]
            invoke InvalidateRect, [hwnd], NULL, TRUE

        ;------------------------------------
        ; Победили белые.
        ;------------------------------------

        .elseif eax == PLAYER_WHITE

            invoke KillTimer, [hwnd], MainTimerId

            invoke MessageBox, [hwnd], \
                offset TimerWhiteWins, \
                offset MainWindowTitle, \
                MB_OK or MB_ICONINFORMATION

            ; Сбрасываем игровое состояние.
            invoke GameReset, [pGame]

            ; Пересоздаём шашки.
            invoke CheckerRebuildAll, [hwnd], [pGame]

            ; Обновляем интерфейс.
            invoke PlayerInfoUpdate, [hwnd], [pGame]
            invoke InvalidateRect, [hwnd], NULL, TRUE

        .endif

        xor eax, eax
        ret

    ;----------------------------------------
    ; Отрисовка доски
    ;----------------------------------------

    .elseif [iMsg] == WM_PAINT

        invoke BeginPaint, [hwnd], addr ps
        mov [hdc], eax

        invoke DrawBoard, [hwnd], [hdc]

        invoke EndPaint, [hwnd], addr ps

        xor eax, eax
        ret

    ;----------------------------------------
    ; Обработка перемещения шашки
    ;----------------------------------------

    .elseif [iMsg] == WM_CHECKER_DROP

        invoke GetWindowLong, [hwnd], 0
        mov [pGame], eax

        .if [pGame] == NULL
            invoke CheckerLayoutAll, [hwnd]
            xor eax, eax
            ret
        .endif
		
		; Запрещаем перемещение шашек после окончания партии.
        mov eax, [pGame]

        .if [eax].GameState.gameStatus != GAME_STATUS_RUNNING
            invoke CheckerLayoutAll, [hwnd]
            xor eax, eax
            ret
        .endif

        mov eax, [wParam]

        .if eax > 63
            invoke CheckerLayoutAll, [hwnd]
            xor eax, eax
            ret
        .endif

        mov [sourceIndex], eax

        mov eax, [lParam]

        .if eax > 63
            invoke CheckerLayoutAll, [hwnd]
            xor eax, eax
            ret
        .endif

        mov [targetIndex], eax

        ; Исходная клетка
        mov eax, [sourceIndex]
        shr eax, 3
        mov [sourceRow], eax

        mov eax, [sourceIndex]
        and eax, 7
        mov [sourceCol], eax

        ; Целевая клетка
        mov eax, [targetIndex]
        shr eax, 3
        mov [targetRow], eax

        mov eax, [targetIndex]
        and eax, 7
        mov [targetCol], eax

        ; Выполняем ход
        invoke GameMakeMove, [pGame], \
            [sourceRow], [sourceCol], \
            [targetRow], [targetCol]

        .if eax == 1

            invoke CheckerRebuildAll, [hwnd], [pGame]

            ; Проверяем завершение первого хода белых
            mov eax, [pGame]

            .if [eax].GameState.gameStatus == GAME_STATUS_RUNNING

                .if [eax].GameState.currentPlayer == PLAYER_BLACK

                    invoke SetTimer, [hwnd], MainTimerId, 1000, NULL

                .endif

            .endif

        .else
            invoke WindowBuildHintMask, [pGame], 1, \
                addr hintMaskLow, addr hintMaskHigh

            invoke CheckerApplyHints, [hwnd], \
                [hintMaskLow], [hintMaskHigh]

            invoke CheckerLayoutAll, [hwnd]
        .endif

                ; Проверяем завершение партии
        mov eax, [pGame]

        .if [eax].GameState.gameStatus == GAME_STATUS_FINISHED

            ; Останавливаем таймер.
            invoke KillTimer, [hwnd], MainTimerId

            ; currentPlayer — игрок, который не смог продолжить.
            mov eax, [pGame]

            .if [eax].GameState.currentPlayer == PLAYER_BLACK

                ; Победили белые.
                invoke MessageBox, [hwnd], \
                    offset GameWhiteWins, \
                    offset MainWindowTitle, \
                    MB_OK or MB_ICONINFORMATION

            .else

                ; Победили чёрные.
                invoke MessageBox, [hwnd], \
                    offset GameBlackWins, \
                    offset MainWindowTitle, \
                    MB_OK or MB_ICONINFORMATION

            .endif

            ; Возвращаем игру в начальное состояние.
            invoke GameReset, [pGame]

            invoke CheckerRebuildAll, [hwnd], [pGame]

        .endif

        invoke PlayerInfoUpdate, [hwnd], [pGame]

        xor eax, eax
        ret

    ;----------------------------------------
    ; Изменение размера окна
    ;----------------------------------------

    .elseif [iMsg] == WM_SIZE

        invoke GetClientRect, [hwnd], addr clientRect

        ; Находим дочернее окно меню.
        invoke FindWindowEx, [hwnd], NULL, \
            offset MainMenuWindowClassName, NULL

        mov [hMenu], eax

        .if [hMenu] != NULL

            ; Если меню отображается — масштабируем меню.
            invoke IsWindowVisible, [hMenu]

            .if eax != 0

                invoke MoveWindow, [hMenu], \
                    0, 0, \
                    clientRect.right, \
                    clientRect.bottom, \
                    TRUE

                invoke MenuLayout, [hMenu]

            .else

                ; Иначе масштабируем игровое поле.
                invoke CheckerLayoutAll, [hwnd]
                invoke PlayerInfoLayoutAll, [hwnd]

            .endif

        .endif

        invoke InvalidateRect, [hwnd], NULL, TRUE

        xor eax, eax
        ret

    ;----------------------------------------
    ; Закрытие главного окна
    ;----------------------------------------

    .elseif [iMsg] == WM_DESTROY
	
		invoke UnregisterHotKey, [hwnd], MainEscapeHotkeyId
		
        invoke KillTimer, [hwnd], MainTimerId

        ; Получаем GameState
        invoke GetWindowLong, [hwnd], 0
        mov [pGame], eax

        ; Освобождаем игровое состояние
        invoke GameDestroy, [pGame]

        ; Очищаем дополнительную память окна
        invoke SetWindowLong, [hwnd], 0, 0

        invoke PostQuitMessage, 0

        xor eax, eax
        ret

    .endif

WndProcDefault:

    invoke DefWindowProc, [hwnd], [iMsg], [wParam], [lParam]
    ret

WndProcMain endp


end
