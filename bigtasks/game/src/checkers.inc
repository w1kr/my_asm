;----------------------------------------
; checkers.inc
;----------------------------------------

; Состояния игры

GAME_STATUS_NOT_STARTED equ 0
GAME_STATUS_RUNNING     equ 1
GAME_STATUS_FINISHED    equ 2

; Игроки

PLAYER_NONE  equ 0
PLAYER_WHITE equ 1
PLAYER_BLACK equ 2

; Содержимое клетки
CELL_EMPTY      equ 0
CELL_WHITE_MAN  equ 1
CELL_BLACK_MAN  equ 2
CELL_WHITE_KING equ 3
CELL_BLACK_KING equ 4

BOARD_SIZE equ 8

DEFAULT_GAME_DURATION equ 600

;----------------------------------------
; Состояния интерфейса
;----------------------------------------

UI_STATE_MENU equ 0
UI_STATE_GAME equ 1

;----------------------------------------
; Идентификаторы элементов меню
;----------------------------------------

ID_MENU_PLAY equ 1001
ID_MENU_QUIT equ 1002
ID_MENU_TIME equ 1003

;----------------------------------------
; Сообщения главному окну
;----------------------------------------

WM_MENU_PLAY equ WM_USER + 20

;----------------------------------------
; Структура игрового состояния
;----------------------------------------

GameState struct
    currentPlayer       dword ?
    gameStatus          dword ?
    boardCells          dword (BOARD_SIZE * BOARD_SIZE) dup(?)

    ; Состояние серии взятий
    captureInProgress   dword ?
    captureRow          dword ?
    captureCol          dword ?
	
	; Время игроков в секундах
    whiteTime           dword ?
    blackTime           dword ?
	
	; Продолжительность партии в секундах
    gameDuration        dword ?
GameState ends

WM_CHECKER_DROP equ WM_USER + 10

CheckerWindowData struct
    row         dword ?
    col         dword ?
    cellType    dword ?
    dragging    dword ?
    startX      dword ?
    startY      dword ?
    dragOffsetX dword ?
    dragOffsetY dword ?
	regionSize  dword ?
	hinted      dword ?
CheckerWindowData ends

BoardLayout STRUCT
    boardX          DWORD ?
    boardY          DWORD ?
    boardSize       DWORD ?
    cellSize        DWORD ?
    pieceSize       DWORD ?

    panelTopX       DWORD ?
    panelTopY       DWORD ?
    panelBottomX    DWORD ?
    panelBottomY    DWORD ?
    panelWidth      DWORD ?
    panelHeight     DWORD ?
BoardLayout ENDS

;----------------------------------------
; Интерфейс игрового модуля
;----------------------------------------

GameCreate proto
GameDestroy proto pGame:ptr GameState
GameReset proto pGame:ptr GameState
GameTick proto pGame:ptr GameState

GameMakeMove proto pGame:ptr GameState, \
    sourceRow:DWORD, sourceCol:DWORD, \
    targetRow:DWORD, targetCol:DWORD

;----------------------------------------
; Интерфейс главного окна
;----------------------------------------

RegisterMainWindow proto hIns:HINSTANCE

CreateMainWindow proto hIns:HINSTANCE

WndProcMain proto stdcall hwnd:HWND, \
    iMsg:UINT, wParam:WPARAM, lParam:LPARAM


DrawBoard proto hwnd:HWND, hdc:HDC

BoardInitialize proto pGame:ptr GameState

BoardGetCell proto pGame:ptr GameState, \
    row:DWORD, col:DWORD

BoardSetCell proto pGame:ptr GameState, \
    row:DWORD, col:DWORD, cellValue:DWORD

BoardClearCell proto pGame:ptr GameState, \
    row:DWORD, col:DWORD

BoardCalculateLayout proto hwnd:HWND, pLayout:ptr BoardLayout

;----------------------------------------
; Интерфейс модуля проверки правил
;----------------------------------------

RulesIsValidMove proto pGame:ptr GameState, \
    sourceRow:DWORD, sourceCol:DWORD, \
    targetRow:DWORD, targetCol:DWORD

RulesHasCapture proto pGame:ptr GameState, \
    row:DWORD, col:DWORD

RulesHasAnyCapture proto pGame:ptr GameState

RulesHasAnyMove proto pGame:ptr GameState

RulesHasMoveFrom proto pGame:ptr GameState, \
    sourceRow:DWORD, sourceCol:DWORD

RegisterCheckerClass proto hIns:HINSTANCE
CheckerCreateAll proto hwnd:HWND, pGame:ptr GameState
CheckerLayoutAll proto hwnd:HWND
CheckerRebuildAll proto hwnd:HWND, pGame:ptr GameState
CheckerApplyHints proto hwnd:HWND, \
    hintMaskLow:DWORD, hintMaskHigh:DWORD

CreateCheckerRgn proto pFile:ptr BYTE, targetSize:DWORD
WndProcChecker proto stdcall hwnd:HWND, iMsg:UINT, wParam:WPARAM, lParam:LPARAM

;----------------------------------------
; Интерфейс окон информации об игроках
;----------------------------------------

RegisterPlayerInfoClasses proto hIns:HINSTANCE

PlayerInfoTopWndProc proto stdcall hwnd:HWND, \
    iMsg:UINT, wParam:WPARAM, lParam:LPARAM

PlayerInfoBottomWndProc proto stdcall hwnd:HWND, \
    iMsg:UINT, wParam:WPARAM, lParam:LPARAM

PlayerInfoCreateAll proto hwnd:HWND, hIns:HINSTANCE
PlayerInfoUpdate proto hwnd:HWND, pGame:ptr GameState
PlayerInfoLayoutAll proto hwnd:HWND

;----------------------------------------
; Интерфейс модуля меню
;----------------------------------------

RegisterMenuClass proto hIns:HINSTANCE

MenuCreate proto hwnd:HWND, hIns:HINSTANCE

MenuLayout proto hwnd:HWND

WndProcMenu proto stdcall hwnd:HWND, \
    iMsg:UINT, wParam:WPARAM, lParam:LPARAM
