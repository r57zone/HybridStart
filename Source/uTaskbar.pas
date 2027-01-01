unit uTaskbar;

// Determines the rectangle of the Start button.
// Windows 10: child window of class "Start" inside Shell_TrayWnd.
// Windows 11: the button is a XAML element without its own window and moves when
// the taskbar is centered -> queried via UI Automation (AutomationId "StartButton").
// UIA can block while Explorer is busy, so RequestStartButton runs the lookup in
// a worker thread; the UI only receives the rectangles.
// Определяет прямоугольник кнопки «Пуск».
// Windows 10: дочернее окно класса "Start" в Shell_TrayWnd.
// Windows 11: кнопка — элемент XAML без собственного окна и смещается при
// центрированной панели задач -> запрос через UI Automation (AutomationId "StartButton").
// UIA может блокироваться, пока Explorer занят, поэтому RequestStartButton
// выполняет поиск в фоновом потоке; интерфейс получает только прямоугольники.

interface

uses
  Winapi.Windows, Winapi.Messages, Winapi.ActiveX, System.SysUtils, System.Classes,
  System.Variants, System.SyncObjs, System.Win.ComObj;

const
  // The background lookup has fresh rectangles (posted to the window passed
  // to RequestStartButton).
  // Фоновый поиск получил новые прямоугольники (отправляется окну из
  // RequestStartButton).
  WM_START_RECTS = WM_APP + 61;

// True if the taskbar is visible and usable (no fullscreen/presentation).
// A click-through overlay that only reports QUNS_BUSY is not treated as
// blocking (see StartButtonExposed).
// True, если панель задач видима и доступна (не полный экран/презентация).
// Сквозной оверлей, вызывающий только QUNS_BUSY, не считается блокировкой
// (см. StartButtonExposed).
function TaskbarUsable: Boolean;

// Returns the taskbar and Start button rectangles in screen coordinates.
// Возвращает прямоугольники панели задач и кнопки «Пуск» в экранных координатах.
function LocateStartButton(out ATray, AButton: TRect): Boolean;

// Starts a background lookup. UI Automation can block for seconds while Explorer
// is busy; the UI thread must never wait for it, otherwise the menu does not open.
// Repeated requests are coalesced into one pending lookup.
// Запускает фоновый поиск. UI Automation может блокироваться на секунды, пока
// Explorer занят; поток интерфейса не должен этого ждать, иначе меню не
// открывается. Повторные запросы объединяются в один ожидающий поиск.
procedure RequestStartButton(AOwner: HWND);

// Takes the result of the last lookup (False if nothing new arrived).
// Забирает результат последнего поиска (False, если нового результата нет).
function TakeStartButtonRects(out ATray, AButton: TRect;
  out AUsable: Boolean): Boolean;

type
  // Minimal UI Automation interfaces (Delphi 12 ships no import unit).
  // The method order matches the vtable from UIAutomationClient.h;
  // methods that are not needed are placeholders.
  // Минимальные интерфейсы UI Automation (Delphi 12 не поставляет unit импорта).
  // Порядок методов соответствует vtable из UIAutomationClient.h;
  // ненужные методы — заглушки.
  IUIAutomationCondition = interface(IUnknown)
    ['{352FFBA8-0973-437C-A61F-F64CAFD81DF9}']
  end;

  IUIAutomationElement = interface(IUnknown)
    ['{D22108AA-8AC5-49A5-837B-37BBB3D7591E}']
    function SetFocus: HRESULT; stdcall;                       // 0
    function GetRuntimeId_: HRESULT; stdcall;                  // 1
    function FindFirst(Scope: Integer; const Condition: IUIAutomationCondition;
      out Found: IUIAutomationElement): HRESULT; stdcall;      // 2
    function M3: HRESULT; stdcall;
    function M4: HRESULT; stdcall;
    function M5: HRESULT; stdcall;
    function M6: HRESULT; stdcall;
    function M7: HRESULT; stdcall;
    function M8: HRESULT; stdcall;
    function M9: HRESULT; stdcall;
    function M10: HRESULT; stdcall;
    function M11: HRESULT; stdcall;
    function M12: HRESULT; stdcall;
    function M13: HRESULT; stdcall;
    function M14: HRESULT; stdcall;
    function M15: HRESULT; stdcall;
    function M16: HRESULT; stdcall;
    function M17: HRESULT; stdcall;
    function M18: HRESULT; stdcall;
    function M19: HRESULT; stdcall;
    function M20: HRESULT; stdcall;
    function M21: HRESULT; stdcall;
    function M22: HRESULT; stdcall;
    function M23: HRESULT; stdcall;
    function M24: HRESULT; stdcall;
    function M25: HRESULT; stdcall;
    function M26: HRESULT; stdcall;
    function M27: HRESULT; stdcall;
    function M28: HRESULT; stdcall;
    function M29: HRESULT; stdcall;
    function M30: HRESULT; stdcall;
    function M31: HRESULT; stdcall;
    function M32: HRESULT; stdcall;
    function M33: HRESULT; stdcall;
    function M34: HRESULT; stdcall;
    function M35: HRESULT; stdcall;
    function M36: HRESULT; stdcall;
    function M37: HRESULT; stdcall;
    function M38: HRESULT; stdcall;
    function M39: HRESULT; stdcall;
    function Get_CurrentBoundingRectangle(out RetVal: TRect): HRESULT; stdcall; // 40
  end;

  IUIAutomation = interface(IUnknown)
    ['{30CBE57D-D9D0-452A-AB13-7AC5AC4825EE}']
    function CompareElements: HRESULT; stdcall;                // 0
    function CompareRuntimeIds: HRESULT; stdcall;              // 1
    function GetRootElement: HRESULT; stdcall;                 // 2
    function ElementFromHandle(Wnd: HWND;
      out Element: IUIAutomationElement): HRESULT; stdcall;    // 3
    function M4: HRESULT; stdcall;
    function M5: HRESULT; stdcall;
    function M6: HRESULT; stdcall;
    function M7: HRESULT; stdcall;
    function M8: HRESULT; stdcall;
    function M9: HRESULT; stdcall;
    function M10: HRESULT; stdcall;
    function M11: HRESULT; stdcall;
    function M12: HRESULT; stdcall;
    function M13: HRESULT; stdcall;
    function M14: HRESULT; stdcall;
    function M15: HRESULT; stdcall;
    function M16: HRESULT; stdcall;
    function M17: HRESULT; stdcall;
    function M18: HRESULT; stdcall;
    function M19: HRESULT; stdcall;
    function CreatePropertyCondition(PropertyId: Integer; Value: OleVariant;
      out Condition: IUIAutomationCondition): HRESULT; stdcall; // 20
  end;

const
  CLASS_CUIAutomation: TGUID = '{FF48DBA4-60EF-4201-AA87-54103EEF594E}';

implementation

uses
  uShellUtils;

type
  TSHQueryUserNotificationState = function(out State: Integer): HRESULT; stdcall;

  // Persistent worker: only one lookup at a time; extra requests are coalesced.
  // Постоянный рабочий поток: одновременно только один поиск; лишние запросы объединяются.
  TStartButtonLookup = class(TThread)
  private
    FWake: TEvent;
  protected
    procedure Execute; override;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Wake;
  end;

var
  GUIA: IUIAutomation;
  GUIAFailed: Boolean;
  // Retry UIA after a transient failure (Explorer restart, locked desktop)
  // Повторить UIA после временной ошибки (перезапуск Explorer, заблокирован рабочий стол)
  GUIAFailedTick: Cardinal;
  GLookup: TStartButtonLookup;
  GLookupLock: TCriticalSection;
  GRectsLock: TCriticalSection;
  GTargetWnd: HWND;
  GTrayResult, GButtonResult: TRect;
  GResultUsable: Boolean;
  GResultReady: Boolean;
  // The worker did not finish while exiting: do not free what it still uses
  // Рабочий поток не завершился при выходе: не освобождать используемое им
  GKeepLocks: Boolean;

function TaskbarUsable: Boolean;
var
  Fn: TSHQueryUserNotificationState;
  St: Integer;
begin
  Result := True;
  Fn := GetProcAddress(GetModuleHandle('shell32.dll'), 'SHQueryUserNotificationState');
  if Assigned(Fn) and SUCCEEDED(Fn(St)) then
    // 1=not present, 2=busy (fullscreen/screensaver), 3=D3D fullscreen, 4=presentation,
    // 5=accepts notifications (normal), 6=quiet time, 7=Store app
    // 1=отсутствует, 2=занято (полный экран/заставка), 3=D3D на весь экран, 4=презентация,
    // 5=обычно, 6=тихое время, 7=Store-приложение
    Result := St in [1, 5, 7];
end;

// True when the taskbar window itself is the topmost hit at the Start button
// center. A transparent topmost overlay (e.g. a software screen dimmer with
// WS_EX_TRANSPARENT) is skipped by hit-testing, so the Start button stays
// clickable even though such an overlay makes Windows report QUNS_BUSY.
// A real fullscreen window covering the taskbar is returned instead and the
// button is treated as not usable.
// True, когда в центре кнопки «Пуск» верхним окном является сама панель задач.
// Прозрачный topmost-оверлей (например, затемнение экрана с WS_EX_TRANSPARENT)
// при проверке точки пропускается, поэтому кнопка «Пуск» остаётся кликабельной,
// хотя из-за оверлея Windows сообщает QUNS_BUSY. Настоящее полноэкранное окно
// поверх панели задач возвращается как верхнее, и кнопка считается недоступной.
function StartButtonExposed(const AButton: TRect): Boolean;
var
  Tray: HWND;
  Pt: TPoint;
  Wnd: HWND;
begin
  Result := False;
  if IsRectEmpty(AButton) then Exit;
  Tray := FindWindow('Shell_TrayWnd', nil);
  if (Tray = 0) or not IsWindowVisible(Tray) then Exit;
  Pt.X := (AButton.Left + AButton.Right) div 2;
  Pt.Y := (AButton.Top + AButton.Bottom) div 2;
  Wnd := WindowFromPoint(Pt);
  Result := (Wnd <> 0) and ((Wnd = Tray) or IsChild(Tray, Wnd));
end;

function UIAButtonRect(ATray: HWND; out R: TRect): Boolean;
var
  Root, Found: IUIAutomationElement;
  Cond: IUIAutomationCondition;
begin
  Result := False;
  if GUIAFailed and (GetTickCount - GUIAFailedTick < 30000) then Exit;
  GUIAFailed := False;
  try
    if GUIA = nil then GUIA := CreateComObject(CLASS_CUIAutomation) as IUIAutomation;
    if Failed(GUIA.ElementFromHandle(ATray, Root)) or (Root = nil) then Exit;
    // 30011 = UIA_AutomationIdPropertyId, 4 = TreeScope_Descendants
    // 30011 = UIA_AutomationIdPropertyId, 4 = TreeScope_Descendants (потомки)
    if Failed(GUIA.CreatePropertyCondition(30011, 'StartButton', Cond)) then Exit;
    if Failed(Root.FindFirst(4, Cond, Found)) or (Found = nil) then Exit;
    if Succeeded(Found.Get_CurrentBoundingRectangle(R)) then
      Result := not IsRectEmpty(R);
  except
    // UIA not available -> only the Win key is intercepted
    // UIA недоступен -> перехватывается только клавиша Win
    GUIAFailed := True;
    GUIAFailedTick := GetTickCount;
    GUIA := nil;
  end;
end;

function LocateStartButton(out ATray, AButton: TRect): Boolean;
var
  Tray, Btn: HWND;
begin
  Result := False;
  SetRectEmpty(ATray);
  SetRectEmpty(AButton);
  Tray := FindWindow('Shell_TrayWnd', nil);
  if (Tray = 0) or not IsWindowVisible(Tray) then Exit;
  GetWindowRect(Tray, ATray);
  Btn := FindWindowEx(Tray, 0, 'Start', nil);
  if Btn <> 0 then
  begin
    Result := GetWindowRect(Btn, AButton) and not IsRectEmpty(AButton);
    Exit;
  end;
  Result := UIAButtonRect(Tray, AButton);
end;

// TStartButtonLookup

constructor TStartButtonLookup.Create;
begin
  inherited Create(True);
  FWake := TEvent.Create(nil, True, False, '');
end;

destructor TStartButtonLookup.Destroy;
begin
  Terminate;
  FWake.SetEvent;
  if WaitForSingleObject(Handle, 3000) = WAIT_TIMEOUT then
  begin
    // Still inside a shell/UIA call. The OS reclaims the thread at process exit;
    // freeing its event or the unit locks here would crash it.
    // Всё ещё внутри вызова оболочки/UIA. ОС очистит поток при выходе;
    // освобождение события или блокировок модуля привело бы к падению.
    GKeepLocks := True;
    Exit;
  end;
  FWake.Free;
  inherited;
end;

procedure TStartButtonLookup.Wake;
begin
  FWake.SetEvent;
end;

procedure TStartButtonLookup.Execute;
var
  Tray, Btn: TRect;
  Found: Boolean;
  Target: HWND;
begin
  CoInitializeEx(nil, COINIT_MULTITHREADED);
  try
    while not Terminated do
    begin
      FWake.WaitFor(INFINITE);
      if Terminated then Break;
      FWake.ResetEvent;                  // any SetEvent during the lookup stays pending / запрос во время поиска сохраняется
      Found := LocateStartButton(Tray, Btn);
      GLookupLock.Enter;
      try
        Target := GTargetWnd;
      finally
        GLookupLock.Leave;
      end;
      GRectsLock.Enter;
      try
        GTrayResult := Tray;
        GButtonResult := Btn;
        GResultUsable := Found and (TaskbarUsable or StartButtonExposed(Btn));
        GResultReady := True;
      finally
        GRectsLock.Leave;
      end;
      if Target <> 0 then PostMessage(Target, WM_START_RECTS, 0, 0);
    end;
  finally
    // Release UIA in the thread that created it
    // Освободить UIA в создавшем его потоке
    GUIA := nil;
    CoUninitialize;
  end;
end;

procedure RequestStartButton(AOwner: HWND);
begin
  if AOwner = 0 then Exit;
  GLookupLock.Enter;
  try
    GTargetWnd := AOwner;
    if GLookup = nil then
    begin
      GLookup := TStartButtonLookup.Create;
      GLookup.Start;
    end;
  finally
    GLookupLock.Leave;
  end;
  GLookup.Wake;
end;

function TakeStartButtonRects(out ATray, AButton: TRect;
  out AUsable: Boolean): Boolean;
begin
  Result := False;
  GRectsLock.Enter;
  try
    if not GResultReady then Exit;
    GResultReady := False;
    ATray := GTrayResult;
    AButton := GButtonResult;
    AUsable := GResultUsable;
    Result := True;
  finally
    GRectsLock.Leave;
  end;
end;

initialization
  GLookupLock := TCriticalSection.Create;
  GRectsLock := TCriticalSection.Create;
  SetRectEmpty(GTrayResult);
  SetRectEmpty(GButtonResult);

finalization
  if GLookup <> nil then FreeAndNil(GLookup);
  if not GKeepLocks then
  begin
    GRectsLock.Free;
    GLookupLock.Free;
  end;

end.
