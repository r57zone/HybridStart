unit uInputHooks;

// Global input detection in a separate thread with its own message loop.
// Глобальное определение ввода в отдельном потоке с собственным циклом сообщений.
//
// Why a separate thread? Low-level hooks must respond within ~300 ms,
// otherwise Windows silently removes them. The UI thread can block briefly
// (drawing the menu, shell calls) - the hook thread never does more than a few
// comparisons and one PostMessage.
// Зачем отдельный поток? Низкоуровневые хуки должны отвечать примерно за 300 мс,
// иначе Windows молча удаляет их. Поток интерфейса может кратко блокироваться
// (отрисовка меню, вызовы оболочки) — поток хука делает не больше нескольких
// сравнений и одного PostMessage.
//
// Win key (same principle as Open-Shell)
// Клавиша Win (принцип как в Open-Shell)
// --------------------------------------
// * Win KeyDown is ALWAYS passed through -> Win+R, Win+E, Win+D, Win+L,
// Win+arrows etc. keep working; Windows knows the modifier state.
// * If no other key/mouse button arrives between Win-Down and Win-Up, it was a
// "solo press". Then, before Win-Up, a dummy key (VK_E8, unassigned) is
// injected; Windows treats it as a key combination and does not open ITS Start
// menu. Our menu is then requested via PostMessage.
// * Our own injected events carry a tag in dwExtraInfo and are ignored.
// * Ctrl+Esc also opens the menu.
// * KeyDown клавиши Win ВСЕГДА пропускается -> Win+R, Win+E, Win+D, Win+L,
// Win+стрелки и т. д. работают как обычно, Windows знает состояние модификаторов.
// * Если между Win-Down и Win-Up не пришла другая клавиша или кнопка мыши, это было
// "одиночное нажатие". Тогда перед Win-Up внедряется фиктивная клавиша (VK_E8,
// не назначена); Windows считает это сочетанием и НЕ открывает СВОЁ меню «Пуск».
// После этого наше меню запрашивается через PostMessage.
// * Наши собственные внедрённые события несут метку в dwExtraInfo и игнорируются.
// * Ctrl+Esc также открывает меню.
//
// Start button
// Кнопка «Пуск»
// ------------
// The hook only knows a cached rectangle (maintained by the UI thread, see
// uTaskbar). A click on it is swallowed (down and up) and reported as a toggle.
// No window queries inside the hook (they could block on a hung app).
// Хук знает только кэшированный прямоугольник (обновляется потоком интерфейса,
// см. uTaskbar). Нажатие на него поглощается (down и up) и передаётся как
// переключение. Никаких запросов к окнам в хуке (они могут зависнуть на
// зависшем приложении).

interface

uses
  Winapi.Windows, Winapi.Messages, System.Classes;

const
  // Open/close the menu / Открыть/закрыть меню
  WM_START_TOGGLE  = WM_APP + 50;
  // Re-determine the Start button position / Заново определить позицию кнопки «Пуск»
  WM_START_REFRESH = WM_APP + 51;

type
  TInputHookThread = class(TThread)
  private
    FTarget: HWND;
  protected
    procedure Execute; override;
  public
    constructor Create(ATarget: HWND);
    procedure Shutdown;
  end;

// The hooks are always active: the menu replaces the system one for the Win
// key and the Start button, so there is no switch for them.
// Хуки активны всегда: меню заменяет системное по клавише Win и кнопке «Пуск»,
// поэтому переключателей для них нет.

// Called by the UI thread after LocateStartButton has run.
// Вызывается потоком интерфейса после выполнения LocateStartButton.
procedure SetStartButtonRects(const ATray, AButton: TRect; AUsable: Boolean);

implementation

type
  PKbdLL = ^TKbdLL;
  TKbdLL = record
    vkCode: DWORD;
    scanCode: DWORD;
    flags: DWORD;
    time: DWORD;
    dwExtraInfo: ULONG_PTR;
  end;
  PMouseLL = ^TMouseLL;
  TMouseLL = record
    pt: TPoint;
    mouseData: DWORD;
    flags: DWORD;
    time: DWORD;
    dwExtraInfo: ULONG_PTR;
  end;

const
  OUR_TAG = $53544D58;        // 'STMX'
  VK_DUMMY = $E8;             // unassigned

var
  GTarget: HWND;
  GWinDown: Boolean;
  GWinCombo: Boolean;
  // Last Win KeyDown (autorepeat detection) / Последний Win-KeyDown (распознавание автоповтора)
  GWinLastTick: DWORD;
  GSwallowMouseUp: Boolean;
  GInTray: Boolean;
  GLastRefresh: DWORD;
  // Access: UI writes, hook reads (tearing is not critical)
  // Доступ: интерфейс пишет, хук читает (гонка не критична)
  GTray, GButton: TRect;
  GUsable: Boolean;

procedure SetStartButtonRects(const ATray, AButton: TRect; AUsable: Boolean);
begin
  GTray := ATray;
  GButton := AButton;
  GUsable := AUsable;
end;

procedure InjectDummyKey;
var
  Inp: array[0..1] of TInput;
begin
  FillChar(Inp, SizeOf(Inp), 0);
  Inp[0].Itype := INPUT_KEYBOARD;
  Inp[0].ki.wVk := VK_DUMMY;
  Inp[0].ki.dwExtraInfo := OUR_TAG;
  Inp[1] := Inp[0];
  Inp[1].ki.dwFlags := KEYEVENTF_KEYUP;
  SendInput(2, Inp[0], SizeOf(TInput));
end;

function KeyboardProc(nCode: Integer; wParam: WPARAM; lParam: LPARAM): LRESULT; stdcall;
var
  K: PKbdLL;
  IsDown, IsUp, IsWin: Boolean;
begin
  if nCode = HC_ACTION then
  begin
    K := PKbdLL(lParam);
    if K^.dwExtraInfo <> OUR_TAG then
    begin
      IsDown := (wParam = WM_KEYDOWN) or (wParam = WM_SYSKEYDOWN);
      IsUp := (wParam = WM_KEYUP) or (wParam = WM_SYSKEYUP);
      IsWin := (K^.vkCode = VK_LWIN) or (K^.vkCode = VK_RWIN);
      if IsWin then
      begin
        if IsDown then
        begin
          // If a Win KeyUp was lost (e.g. focus change), GWinDown is stale:
          // autorepeat sends KeyDowns less than 0.7 s apart; a larger gap = new press.
          // Если Win-KeyUp потерялся (например, при смене фокуса), GWinDown устарел:
          // автоповтор даёт KeyDown с интервалом < 0,7 с, больший интервал = новое нажатие.
          if GWinDown and (GetTickCount - GWinLastTick > 700) then GWinDown := False;
          GWinLastTick := GetTickCount;
          if not GWinDown then
          begin
            GWinDown := True;
            GWinCombo := False;
          end;
        end
        else if IsUp then
        begin
          if GWinDown and not GWinCombo then
          begin
            // Suppress the Windows Start menu / Подавить меню «Пуск» Windows
            InjectDummyKey;
            PostMessage(GTarget, WM_START_TOGGLE, 0, 0);
          end;
          GWinDown := False;
        end;
      end
      else if IsDown then
      begin
        if GWinDown then
          GWinCombo := True
        else if (K^.vkCode = VK_ESCAPE) and (GetAsyncKeyState(VK_CONTROL) < 0) and
                (GetAsyncKeyState(VK_SHIFT) >= 0) and (GetAsyncKeyState(VK_MENU) >= 0) then
        begin
          PostMessage(GTarget, WM_START_TOGGLE, 0, 0);
          Exit(1);                                  // swallowed Ctrl+Esc / поглощённый Ctrl+Esc
        end;
      end;
    end;
  end;
  Result := CallNextHookEx(0, nCode, wParam, lParam);
end;

function MouseProc(nCode: Integer; wParam: WPARAM; lParam: LPARAM): LRESULT; stdcall;
var
  M: PMouseLL;
  InTray: Boolean;
  Tick: DWORD;
begin
  if nCode = HC_ACTION then
  begin
    M := PMouseLL(lParam);
    case wParam of
      WM_LBUTTONDOWN, WM_RBUTTONDOWN, WM_MBUTTONDOWN:
        begin
          if GWinDown then GWinCombo := True;       // Win + click = combination / Win + клик = сочетание
          if (wParam = WM_LBUTTONDOWN) and GUsable and PtInRect(GButton, M^.pt) and
             (not GWinDown) then
          begin
            GSwallowMouseUp := True;
            PostMessage(GTarget, WM_START_TOGGLE, 0, 0);
            Exit(1);
          end;
        end;
      WM_LBUTTONUP:
        if GSwallowMouseUp then
        begin
          GSwallowMouseUp := False;
          Exit(1);
        end;
      WM_MOUSEMOVE:
        begin
          InTray := PtInRect(GTray, M^.pt);
          if InTray then
          begin
            Tick := GetTickCount;
            if (not GInTray) or (Tick - GLastRefresh > 400) then
            begin
              GLastRefresh := Tick;
              PostMessage(GTarget, WM_START_REFRESH, 0, 0);
            end;
          end;
          GInTray := InTray;
        end;
    end;
  end;
  Result := CallNextHookEx(0, nCode, wParam, lParam);
end;

// TInputHookThread

constructor TInputHookThread.Create(ATarget: HWND);
begin
  inherited Create(True);
  FTarget := ATarget;
  GTarget := ATarget;
  Priority := tpHigher;       // hook response time has priority / время ответа хука в приоритете
end;

procedure TInputHookThread.Shutdown;
begin
  // The queue is created only inside the thread: retry until it succeeds
  // Очередь создаётся только внутри потока: повторять до успеха
  while not Finished do
  begin
    if PostThreadMessage(ThreadID, WM_QUIT, 0, 0) then Break;
    Sleep(10);
  end;
  WaitFor;
end;

procedure TInputHookThread.Execute;
var
  KbHook, MsHook: HHOOK;
  Msg: TMsg;
begin
  // Create the message queue / Создать очередь сообщений
  PeekMessage(Msg, 0, WM_USER, WM_USER, PM_NOREMOVE);
  KbHook := SetWindowsHookEx(WH_KEYBOARD_LL, @KeyboardProc, HInstance, 0);
  MsHook := SetWindowsHookEx(WH_MOUSE_LL, @MouseProc, HInstance, 0);
  try
    while GetMessage(Msg, 0, 0, 0) do
    begin
      TranslateMessage(Msg);
      DispatchMessage(Msg);
    end;
  finally
    if KbHook <> 0 then UnhookWindowsHookEx(KbHook);
    if MsHook <> 0 then UnhookWindowsHookEx(MsHook);
  end;
end;

end.
