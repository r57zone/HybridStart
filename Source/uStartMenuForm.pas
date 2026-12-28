unit uStartMenuForm;

// Main window = Start menu. The window is built once at program start and
// afterwards only shown/hidden. Popup menus and timers live in the form
// (uStartMenuForm.dfm); only the owner-drawn controls are created in code.
//   left  : pinned/frequent programs | All Programs | search field
//   right : tiles (small/large), bottom Power and quick launch
// Главное окно = меню «Пуск». Окно создаётся один раз при запуске программы,
// далее только показывается/скрывается. Всплывающие меню и таймеры находятся в
// форме (uStartMenuForm.dfm); в коде создаются только элементы собственной отрисовки.
//   слева : закреплённые/частые программы | Все программы | поле поиска
//   справа: плитки (маленькие/большие), внизу питание и быстрый доступ

interface

uses
  Winapi.Windows, Winapi.Messages, Winapi.UxTheme, Winapi.ActiveX,
  System.SysUtils, System.Classes, System.Types,
  System.Generics.Collections, Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls,
  Vcl.ExtCtrls, Vcl.Menus, Vcl.Dialogs, Vcl.Imaging.pngimage,
  uSettings, uLang, uPinned, uShellUtils, uProgramCache, uInputHooks, uTaskbar,
  uTheme, uTileGrid, uProgramList, uIconOverride;

const
  // Delayed check after deactivation / Отложенная проверка после деактивации
  WM_CHECK_ACTIVE = WM_APP + 60;

type
  // Search field with a gray placeholder: disappears when clicked into or typed in and
  // reappears once the field has been cleared after input.
  // Поле поиска с серым заполнителем: исчезает при клике или вводе и появляется
  // снова, когда поле после ввода очищено.
  TSearchEdit = class(TEdit)
  private
    FPlaceholder: string;
    FHintHidden: Boolean;
    FHadText: Boolean;
    procedure WMPaint(var Msg: TWMPaint); message WM_PAINT;
    procedure WMLButtonDown(var Msg: TWMLButtonDown); message WM_LBUTTONDOWN;
  protected
    procedure Change; override;
  public
    procedure ResetHint;
    property Placeholder: string read FPlaceholder write FPlaceholder;
  end;

  TResizeZone = (rzNone, rzTop, rzRight, rzTopRight, rzLeft, rzTopLeft);

  TStartMenuForm = class(TForm)
    PopupTile: TPopupMenu;
    miTileOpen: TMenuItem;
    miTileRefreshSep: TMenuItem;
    miTileRefresh: TMenuItem;
    miTileDocSep: TMenuItem;
    miTilePictures: TMenuItem;
    miTileVideos: TMenuItem;
    miTileMusic: TMenuItem;
    miTileRunAs: TMenuItem;
    miTileSep1: TMenuItem;
    miTileUnpin: TMenuItem;
    miTileResize: TMenuItem;
    miTileSmall: TMenuItem;
    miTileLarge: TMenuItem;
    miTileRename: TMenuItem;
    miTileSep2: TMenuItem;
    miTileLocation: TMenuItem;
    PopupComputer: TPopupMenu;
    miPcOpen: TMenuItem;
    miPcManage: TMenuItem;
    miComputerSep1: TMenuItem;
    miPcUnpin: TMenuItem;
    miPcResize: TMenuItem;
    miPcSmall: TMenuItem;
    miPcLarge: TMenuItem;
    miPcRename: TMenuItem;
    miComputerSep2: TMenuItem;
    miPcNetwork: TMenuItem;
    miPcMapDrive: TMenuItem;
    miPcDisconnect: TMenuItem;
    miComputerSep3: TMenuItem;
    miPcShowDesktop: TMenuItem;
    miPcSysParams: TMenuItem;
    miPcSettings: TMenuItem;
    miComputerSep4: TMenuItem;
    miPcProperties: TMenuItem;
    PopupControl: TPopupMenu;
    miCpOpen: TMenuItem;
    miControlSep1: TMenuItem;
    miCpUnpin: TMenuItem;
    miCpResize: TMenuItem;
    miCpSmall: TMenuItem;
    miCpLarge: TMenuItem;
    miCpRename: TMenuItem;
    miControlSep2: TMenuItem;
    miCpDevMgr: TMenuItem;
    miCpPrograms: TMenuItem;
    miCpApps: TMenuItem;
    miCpNetwork: TMenuItem;
    miCpDisks: TMenuItem;
    miCpServices: TMenuItem;
    miCpDisplay: TMenuItem;
    miCpPower: TMenuItem;
    miCpStartup: TMenuItem;
    PopupQuickLeft: TPopupMenu;
    miQlSettings: TMenuItem;
    miQlControl: TMenuItem;
    PopupQuickCtl: TPopupMenu;
    miQcSettings: TMenuItem;
    miQcControl: TMenuItem;
    miQuickCtlSep1: TMenuItem;
    miQcDevMgr: TMenuItem;
    miQcPrograms: TMenuItem;
    miQcApps: TMenuItem;
    miQcNetwork: TMenuItem;
    miQcDisks: TMenuItem;
    miQcServices: TMenuItem;
    miQcDisplay: TMenuItem;
    miQcPower: TMenuItem;
    miQcStartup: TMenuItem;
    miQuickCtlSep2: TMenuItem;
    miQcChange: TMenuItem;
    PopupQuick: TPopupMenu;
    miQkControl: TMenuItem;
    miQkComputer: TMenuItem;
    miQkDocuments: TMenuItem;
    miQkPictures: TMenuItem;
    miQkVideos: TMenuItem;
    miQkMusic: TMenuItem;
    miQkRun: TMenuItem;
    miQkNetwork: TMenuItem;
    miQkDownloads: TMenuItem;
    miQkPowerShell: TMenuItem;
    miQkCmd: TMenuItem;
    miQuickSep1: TMenuItem;
    miQkCustom: TMenuItem;
    miQuickSep2: TMenuItem;
    miQkRemove: TMenuItem;
    PopupGrid: TPopupMenu;
    miGridAddSmall: TMenuItem;
    miGridSmallFile: TMenuItem;
    miGridSmallFolder: TMenuItem;
    miGridAddLarge: TMenuItem;
    miGridLargeFile: TMenuItem;
    miGridLargeFolder: TMenuItem;
    PopupProgram: TPopupMenu;
    miProgOpen: TMenuItem;
    miProgRunAs: TMenuItem;
    miProgLocation: TMenuItem;
    miProgramSep1: TMenuItem;
    miProgPin: TMenuItem;
    miProgUnpin: TMenuItem;
    miProgPinSmall: TMenuItem;
    miProgPinLarge: TMenuItem;
    miProgramSep2: TMenuItem;
    miProgDelete: TMenuItem;
    PopupFolder: TPopupMenu;
    miFolderOpen: TMenuItem;
    miFolderLocation: TMenuItem;
    miFolderSep1: TMenuItem;
    miFolderDelete: TMenuItem;
    PopupPower: TPopupMenu;
    miPowSwitch: TMenuItem;
    miPowSignOut: TMenuItem;
    miPowLock: TMenuItem;
    miPowerSep1: TMenuItem;
    miPowMore: TMenuItem;
    PopupPowerMenu: TPopupMenu;
    miPwrSleep: TMenuItem;
    miPwrHibernate: TMenuItem;
    miPwrShutdown: TMenuItem;
    miPwrRestart: TMenuItem;
    miPwrSep1: TMenuItem;
    miPwrSep2: TMenuItem;
    miPwrUpdRestart: TMenuItem;
    miPwrUpdShutdown: TMenuItem;
    miMoreSettings: TMenuItem;
    miMoreAbout: TMenuItem;
    miMoreExit: TMenuItem;
    Timer: TTimer;
    // Tiles / Плитки
    procedure TileMenuPopup(Sender: TObject);
    procedure TileOpenClick(Sender: TObject);
    procedure TileRefreshClick(Sender: TObject);
    procedure TileDocumentsClick(Sender: TObject);
    procedure TileRunAsClick(Sender: TObject);
    procedure TileUnpinClick(Sender: TObject);
    procedure TileRenameClick(Sender: TObject);
    procedure GridMenu(Sender: TObject; const APt: TPoint);
    procedure GridAddClick(Sender: TObject);
    procedure TileSizeClick(Sender: TObject);
    procedure TileLocationClick(Sender: TObject);
    procedure CmdClick(Sender: TObject);
    // Program list / Список программ
    procedure ProgMenuPopup(Sender: TObject);
    procedure ProgOpenClick(Sender: TObject);
    procedure ProgRunAsClick(Sender: TObject);
    procedure ProgLocationClick(Sender: TObject);
    procedure ProgPinListClick(Sender: TObject);
    procedure ProgUnpinListClick(Sender: TObject);
    procedure ProgPinSmallClick(Sender: TObject);
    procedure ProgPinLargeClick(Sender: TObject);
    procedure ProgDeleteClick(Sender: TObject);
    // Folders in "All Programs" / Папки в «Все программы»
    procedure FolderMenuPopup(Sender: TObject);
    procedure FolderOpenClick(Sender: TObject);
    procedure FolderLocationClick(Sender: TObject);
    procedure FolderDeleteClick(Sender: TObject);
    // Quick launch (menus) / Быстрый доступ (меню)
    procedure QuickMenuPopup(Sender: TObject);
    procedure QuickPickClick(Sender: TObject);
    procedure QuickChangeClick(Sender: TObject);
    procedure QuickRemoveClick(Sender: TObject);
    // Power / More / Timer / Питание / Ещё / Таймер
    procedure PowerItemClick(Sender: TObject);
    procedure MoreSettingsClick(Sender: TObject);
    procedure MoreAboutClick(Sender: TObject);
    procedure MoreExitClick(Sender: TObject);
    procedure TimerTimer(Sender: TObject);
  private
    FCache: TProgramCache;
    FTiles: TTileStore;
    FUsage: TUsageStore;
    FPinned: TPinnedStore;
    FHook: TInputHookThread;
    FMsgWnd: HWND;
    FTaskbarCreatedMsg: UINT;
    FList: TProgramList;
    FGrid: TTileGrid;
    FSearch: TSearchEdit;
    FBtnAll, FBtnPower, FBtnMore: TFlatButton;
    FBtnQuick: array[0..QUICK_SLOTS - 1] of TFlatButton;
    // Slot an open popup refers to / Место, к которому относится открытое меню
    FQuickSlot: Integer;
    FShowAll: Boolean;
    FIgnoreDeactivate: Integer;
    // True while ShowMenu is opening the window (activation messages during
    // opening must not close it)
    // Истина, пока ShowMenu открывает окно (сообщения активации при открытии
    // не должны его закрывать)
    FSuppressFocusCheck: Boolean;
    // Last seen weather cache version (repaints the tiles)
    // Последняя версия кэша погоды (перерисовывает плитки)
    FWeatherVer: Integer;
    FTimerTick: Integer;
    FResults: TList<TAppNode>;
    FDefaults: TObjectList<TAppNode>;
    FMenuNode: TAppNode;
    FMenuTile: TTileData;
    FLeftW, FRightW, FStripTop, FListLeft, FSearchTop, FSearchH: Integer;
    // Base size; grid step for resizing / Исходный размер; шаг сетки при изменении размера
    FBaseW, FBaseH: Integer;
    FDragZone: TResizeZone;
    // Mouse position (screen) while dragging / Позиция мыши (экран) при перетаскивании
    FDragStart: TPoint;
    // Window rectangle when dragging starts / Прямоугольник окна в начале перетаскивания
    FDragRect: TRect;
    // Window region (rounded corners) was applied by the fallback path
    // Регион окна (скруглённые углы) применён запасным способом
    FRegionApplied: Boolean;
    procedure ApplyWindowShape;
    procedure ApplyWindowOpacity;
    procedure BuildUI;
    procedure LayoutUI;
    function MinClientWidth: Integer;
    function HitZone(X, Y: Integer): TResizeZone;
    function ZoneCursor(AZone: TResizeZone): TCursor;
    procedure UpdateResize(const APt: TPoint);
    procedure SetAllCaption(ABack: Boolean);
    procedure CheckFocusLost;
    procedure BuildDefaults;
    function QuickDef(const AId: string; out ATarget, ACaption: string): Boolean;
    procedure UpdateQuickButtons;
    function IsSystemFolder(ANode: TAppNode): Boolean;
    procedure MsgWndProc(var Msg: TMessage);
    procedure RefreshStartButton;
    procedure WarmTileAssets;
    procedure ShowFrequent;
    procedure UpdateSearch;
    procedure PositionMenu(out ALeft, ATop: Integer);
    procedure ShowPopup(APopup: TPopupMenu; const APt: TPoint);
    procedure CacheChanged(Sender: TObject);
    procedure LaunchNode(ANode: TAppNode; AElevated: Boolean = False);
    procedure ListActivate(Sender: TObject; ANode: TAppNode);
    procedure ListMenu(Sender: TObject; ANode: TAppNode; const APt: TPoint);
    procedure TileLaunch(Sender: TObject; ATile: TTileData);
    procedure TileMenu(Sender: TObject; ATile: TTileData; const APt: TPoint);
    procedure SearchChange(Sender: TObject);
    procedure SearchKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure AllClick(Sender: TObject);
    procedure PowerButtonClick(Sender: TObject);
    procedure PowerButtonMouseUp(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure PowerMenuPopup(Sender: TObject);
    procedure PowerMoreClick(Sender: TObject);
    procedure ShowPopupUp(APopup: TPopupMenu; AControl: TControl; AGap: Integer);
    procedure QuickClick(Sender: TObject);
    procedure QuickMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    function NextFreeQuickSlot: Integer;
    procedure WMActivate(var Msg: TWMActivate); message WM_ACTIVATE;
    procedure WMActivateApp(var Msg: TMessage); message WM_ACTIVATEAPP;
    procedure WMCheckActive(var Msg: TMessage); message WM_CHECK_ACTIVE;
    procedure WMEraseBkgnd(var Msg: TMessage); message WM_ERASEBKGND;
    procedure WMCursorSet(var Msg: TWMSetCursor); message WM_SETCURSOR;
  protected
    procedure CreateParams(var Params: TCreateParams); override;
    procedure Paint; override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
    procedure Resize; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure ToggleMenu;
    procedure ShowMenu;
    procedure HideMenu;
    procedure RescanPrograms;
    procedure ResetTiles;
  end;

var
  StartMenuForm: TStartMenuForm;
  // Application version set from Project1.dpr (APP_VERSION) / Версия из Project1.dpr (APP_VERSION)
  AppVersion: string = '';

implementation

{$R *.dfm}

uses
  System.StrUtils, Winapi.DwmApi, uSettingsForm, uWeather, uWeatherForm;

procedure ForceForeground(H: HWND);
var
  Fg: HWND;
  T1, T2: DWORD;
  Attached: Boolean;
begin
  Fg := GetForegroundWindow;
  if Fg = H then Exit;
  T1 := GetWindowThreadProcessId(Fg, nil);
  T2 := GetCurrentThreadId;
  Attached := (T1 <> 0) and (T1 <> T2) and AttachThreadInput(T2, T1, True);
  SetForegroundWindow(H);
  BringWindowToTop(H);
  if Attached then AttachThreadInput(T2, T1, False);
end;

// TSearchEdit

procedure TSearchEdit.ResetHint;
begin
  FHintHidden := False;
  FHadText := False;
  Invalidate;
end;

procedure TSearchEdit.Change;
begin
  if Text <> '' then
    FHadText := True
  else if FHadText then
  begin
    FHadText := False;
    // After clearing, the placeholder reappears / После очистки заполнитель появляется снова
    FHintHidden := False;
  end;
  Invalidate;
  inherited;
end;

procedure TSearchEdit.WMLButtonDown(var Msg: TWMLButtonDown);
begin
  // Clicking in hides the placeholder / Клик внутрь скрывает заполнитель
  FHintHidden := True;
  Invalidate;
  inherited;
end;

procedure TSearchEdit.WMPaint(var Msg: TWMPaint);
var
  DC: HDC;
  R: TRect;
  OldFont: HGDIOBJ;
begin
  inherited;
  if (Text = '') and (not FHintHidden) and (FPlaceholder <> '') then
  begin
    DC := GetDC(Handle);
    try
      R := ClientRect;
      Inc(R.Left);
      OldFont := SelectObject(DC, Font.Handle);
      SetBkMode(DC, TRANSPARENT);
      SetTextColor(DC, ColorToRGB(ColSearchPlaceholder));
      DrawText(DC, PChar(FPlaceholder), -1, R, DT_LEFT or DT_TOP or DT_SINGLELINE or DT_NOPREFIX);
      SelectObject(DC, OldFont);
    finally
      ReleaseDC(Handle, DC);
    end;
  end;
end;

// TStartMenuForm

constructor TStartMenuForm.Create(AOwner: TComponent);
begin
  // Loads the DFM: popup menus, timer / Загружает DFM: всплывающие меню, таймер
  inherited Create(AOwner);
  InitTheme(AppSettings.Theme);
  UIScale := Screen.PixelsPerInch / 96;
  Color := ColLeftBg;
  DoubleBuffered := True;
  FResults := TList<TAppNode>.Create;
  FDefaults := TObjectList<TAppNode>.Create(True);
  FTiles := TTileStore.Create;
  FTiles.Load;
  FUsage := TUsageStore.Create;
  FUsage.Load;
  FPinned := TPinnedStore.Create;
  BuildDefaults;
  BuildUI;
  // Menu texts from the language file / Тексты меню из языкового файла
  TranslateComponent(Self);

  FCache := TProgramCache.Create;
  FCache.OnChanged := CacheChanged;
  // Disk cache immediately, scan in the background / Дисковый кэш сразу, сканирование в фоне
  FCache.Start;
  UpdateSearch;
  // Warm tile icons/icons overrides off the UI thread / прогреть значки плиток вне потока интерфейса
  WarmTileAssets;

  FTaskbarCreatedMsg := RegisterWindowMessage('TaskbarCreated');
  // Stable target for the hook messages / Стабильная цель для сообщений хука
  FMsgWnd := AllocateHWnd(MsgWndProc);
  FHook := TInputHookThread.Create(FMsgWnd);
  FHook.Start;
  RefreshStartButton;
end;

destructor TStartMenuForm.Destroy;
begin
  if FHook <> nil then
  begin
    FHook.Shutdown;
    FHook.Free;
  end;
  if FMsgWnd <> 0 then DeallocateHWnd(FMsgWnd);
  FCache.Free;
  FUsage.Free;
  FTiles.Free;
  FPinned.Free;
  FResults.Free;
  FDefaults.Free;
  inherited;
end;

procedure TStartMenuForm.CreateParams(var Params: TCreateParams);
begin
  inherited;
  Params.Style := WS_POPUP or WS_CLIPCHILDREN;
  // WS_EX_LAYERED is required for window opacity (SetLayeredWindowAttributes).
  // WS_EX_LAYERED нужен для непрозрачности окна (SetLayeredWindowAttributes).
  Params.ExStyle := Params.ExStyle or WS_EX_TOOLWINDOW or WS_EX_TOPMOST or
    WS_EX_LAYERED;
  Params.WindowClass.Style := Params.WindowClass.Style or CS_DROPSHADOW;
end;

procedure TStartMenuForm.WMEraseBkgnd(var Msg: TMessage);
begin
  Msg.Result := 1;
end;

procedure TStartMenuForm.BuildDefaults;
  procedure Add(const AName, APath: string);
  begin
    if FileExistsNative(ExpandEnv(APath)) then
      FDefaults.Add(TAppNode.Create(AName, APath, False));
  end;
begin
  Add(Tr('ProgNotepad'), '%SystemRoot%\System32\notepad.exe');
  Add(Tr('ProgCalc'), '%SystemRoot%\System32\calc.exe');
  Add(Tr('ProgPaint'), '%SystemRoot%\System32\mspaint.exe');
  Add(Tr('ProgSnip'), '%SystemRoot%\System32\SnippingTool.exe');
  Add(Tr('ProgPowerShell'), '%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe');
  Add(Tr('ProgExplorer'), '%SystemRoot%\explorer.exe');
end;

// "All Programs" / "Back" with the theme icon (fallback: text "> " / "< ")
// «Все программы» / «Назад» со значком из темы (иначе текст "> " / "< ")
procedure TStartMenuForm.SetAllCaption(ABack: Boolean);
var
  Img: TPngImage;
begin
  if ABack then Img := ThemeArrowLeft else Img := ThemeArrowRight;
  if Img <> nil then
  begin
    FBtnAll.Glyph := Img;
    if ABack then FBtnAll.Caption := Tr('Back') else FBtnAll.Caption := Tr('AllPrograms');
  end
  else
  begin
    FBtnAll.Glyph := nil;
    if ABack then FBtnAll.Caption := '< ' + Tr('Back')
    else FBtnAll.Caption := '> ' + Tr('AllPrograms');
  end;
end;

procedure TStartMenuForm.BuildUI;
var
  I, Cols, W, H, MaxW, MaxH, NeedCols, GridW, RowH: Integer;
  Work: TRect;
begin
  FLeftW := S(268);                      // left area / левая область
  FListLeft := S(8);
  FBaseW := FLeftW + 2 * S(8) + TTileGrid.WidthForColumns(4);
  FBaseH := S(472);
  Work := Screen.WorkAreaRect;
  RowH := TProgramList.FrequentRowHeight;
  if RowH < 1 then RowH := 1;

  // Restore the window size. The width is snapped to whole columns and must have
  // at least as many columns as the stored tile positions occupy (otherwise tiles
  // would be pushed together at the right edge).
  // Восстановить размер окна. Ширина выравнивается по целым столбцам и должна
  // вмещать столько столбцов, сколько занимают сохранённые позиции плиток (иначе
  // плитки сдвинулись бы к правому краю).
  NeedCols := FTiles.RequiredColumns;
  if NeedCols < 4 then NeedCols := 4;
  if Odd(NeedCols) then Inc(NeedCols);

  Cols := 4;
  if AppSettings.WindowWidth > 0 then
  begin
    GridW := S(AppSettings.WindowWidth) - FLeftW - 2 * S(8);
    if GridW > 0 then
      Cols := (GridW + TTileGrid.GapSize) div (TTileGrid.CellSize + TTileGrid.GapSize);
  end;
  if Cols < NeedCols then Cols := NeedCols;
  if Odd(Cols) then Inc(Cols);
  if Cols < 4 then Cols := 4;
  MaxW := Work.Right - Work.Left;
  while (Cols > 4) and (FLeftW + 2 * S(8) + TTileGrid.WidthForColumns(Cols) > MaxW) do
    Dec(Cols, 2);
  W := FLeftW + 2 * S(8) + TTileGrid.WidthForColumns(Cols);

  H := S(AppSettings.WindowHeight);
  if H < FBaseH then H := FBaseH;
  H := FBaseH + ((H - FBaseH) div RowH) * RowH;
  MaxH := Work.Bottom - Work.Top;
  if (MaxH > 0) and (H > MaxH) then H := MaxH;
  if H < FBaseH then H := FBaseH;

  ClientWidth := W;
  ClientHeight := H;

  FList := TProgramList.Create(Self);
  FList.Parent := Self;
  FList.OnActivate := ListActivate;
  FList.OnItemMenu := ListMenu;
  // In the dark theme, draw the system scrollbar dark as well
  // В тёмной теме системная полоса прокрутки тоже рисуется тёмной
  if ThemeIsDark then SetWindowTheme(FList.Handle, 'DarkMode_Explorer', nil);

  // "All Programs": same left position and width as the list
  // «Все программы»: та же позиция слева и ширина, что у списка
  FBtnAll := TFlatButton.Create(Self);
  FBtnAll.Parent := Self;
  // "All Programs" belongs to the single left panel block and is never rounded
  // by the "Round buttons" option.
  // «Все программы» — часть единого левого блока и не скругляется опцией
  // «Скруглить кнопки».
  FBtnAll.Roundable := False;
  FBtnAll.Font.Assign(Font);
  FBtnAll.OnClick := AllClick;
  SetAllCaption(False);

  // Search field: white box with 8 px padding all around inside the #f4f6f9 area
  // Поле поиска: белое поле с отступом 8 px со всех сторон в области #f4f6f9
  FSearch := TSearchEdit.Create(Self);
  FSearch.Parent := Self;
  FSearch.BorderStyle := bsNone;
  FSearch.Color := ColSearchField;
  FSearch.Font.Assign(Font);
  FSearch.Font.Size := 10;
  FSearch.Font.Color := ColSearchText;
  FSearch.Placeholder := Tr('Search');
  FSearch.OnChange := SearchChange;
  FSearch.OnKeyDown := SearchKeyDown;

  FGrid := TTileGrid.Create(Self);
  FGrid.Parent := Self;
  FGrid.Store := FTiles;
  FGrid.OnLaunch := TileLaunch;
  FGrid.OnTileMenu := TileMenu;
  FGrid.OnGridMenu := GridMenu;

  // Bottom bar on the right: [Power][>]  [quick launch 1..3]
  // Нижняя панель справа: [Питание][>]  [быстрый доступ 1..3]
  FBtnPower := TFlatButton.Create(Self);
  FBtnPower.Parent := Self;
  FBtnPower.Dark := True;
  FBtnPower.Bordered := True;
  FBtnPower.Kind := bkPower;
  FBtnPower.Image := ThemePower;
  FBtnPower.Hint := Tr('Power');
  FBtnPower.ShowHint := True;
  FBtnPower.OnClick := PowerButtonClick;
  FBtnPower.OnMouseUp := PowerButtonMouseUp;

  FBtnMore := TFlatButton.Create(Self);
  FBtnMore.Parent := Self;
  FBtnMore.Dark := True;
  FBtnMore.Bordered := True;
  FBtnMore.Kind := bkImage;
  // No text fallback: without more.png the button stays empty
  // Без текстовой замены: если more.png нет, кнопка остаётся пустой
  FBtnMore.Image := ThemeMore;
  FBtnMore.Hint := Tr('More');
  FBtnMore.ShowHint := True;
  FBtnMore.OnClick := PowerMoreClick;

  PopupPowerMenu.OnPopup := PowerMenuPopup;

  // Quick launch: content comes from settings.ini (right click = change)
  // Быстрый доступ: содержимое из settings.ini (правый клик = изменить)
  for I := 0 to QUICK_SLOTS - 1 do
  begin
    FBtnQuick[I] := TFlatButton.Create(Self);
    FBtnQuick[I].Parent := Self;
    FBtnQuick[I].Dark := True;
    // Same frame as the power and "more" buttons / та же рамка, что у «Питание» и «>»
    FBtnQuick[I].Bordered := True;
    FBtnQuick[I].Kind := bkIcon;
    FBtnQuick[I].Tag := I;
    FBtnQuick[I].ShowHint := True;
    FBtnQuick[I].OnClick := QuickClick;
    FBtnQuick[I].OnMouseUp := QuickMouseUp;
  end;
  // Wire "Remove" in the quick launch menu in code: this way loading the DFM does
  // not depend on whether the method is visible to the streamer.
  // Подключить «Удалить» в меню быстрого доступа в коде: так загрузка DFM не
  // зависит от того, виден ли метод потоковому загрузчику.
  miQkRemove.OnClick := QuickRemoveClick;
  UpdateQuickButtons;

  LayoutUI;
end;

// Positions all controls based on the current window size. Called on build and on
// every resize (the controls themselves are created only once).
// Размещает все элементы по текущему размеру окна. Вызывается при сборке и при
// каждом изменении размера (сами элементы создаются только один раз).
procedure TStartMenuForm.LayoutUI;
var
  H, BottomH, Pad, GridPad, GridW, GridLeft, BtnY, BtnSize, X, I, BtnH, Cols: Integer;
  TmpTarget, TmpCaption: string;
  Box: TRect;
begin
  if (FList = nil) or (FSearch = nil) or (FGrid = nil) or (FBtnPower = nil) then Exit;
  Pad := S(8);                           // margin top/left/bottom in the left area / отступ сверху/слева/снизу
  BottomH := S(52);                      // bottom bar (buttons on the right) / нижняя панель (кнопки справа)
  BtnH := S(30);
  GridPad := S(8);                       // left/right gap = gap between the tiles / отступ слева/справа = зазор между плитками
  FLeftW := S(268);                      // left area stays unchanged / левая область без изменений
  FListLeft := Pad;
  H := ClientHeight;
  FSearchH := S(44);                     // search area: 8 px + field (28 px) + 8 px / область поиска: 8 px + поле (28 px) + 8 px
  FSearchTop := H - Pad - FSearchH;
  FStripTop := FSearchTop - BtnH - 1;    // 1 px line above "All Programs" / линия 1 px над «Все программы»
  FRightW := ClientWidth - FLeftW;
  if FRightW < 0 then FRightW := 0;
  GridLeft := FLeftW + GridPad;
  GridW := ClientWidth - GridLeft - GridPad;
  if GridW < 0 then GridW := 0;

  // Column count from the width: each extra large tile = 2 columns
  // Число столбцов по ширине: каждая дополнительная большая плитка = 2 столбца
  Cols := (GridW + TTileGrid.GapSize) div (TTileGrid.CellSize + TTileGrid.GapSize);
  if Cols < 4 then Cols := 4;
  if Odd(Cols) then Dec(Cols);
  if Cols < 4 then Cols := 4;

  FList.SetBounds(FListLeft, Pad, FLeftW - FListLeft, FStripTop - Pad);

  // "All Programs": same left position and width as the list
  // «Все программы»: та же позиция слева и ширина, что у списка
  FBtnAll.SetBounds(FList.Left, FStripTop + 1, FList.Width, BtnH);

  // Search field: white box with 8 px padding all around inside the #f4f6f9 area
  // Поле поиска: белое поле с отступом 8 px со всех сторон в области #f4f6f9
  Box := Rect(FListLeft + Pad, FSearchTop + Pad, FLeftW - Pad, FSearchTop + FSearchH - Pad);
  FSearch.SetBounds(Box.Left + S(6), Box.Top + (Box.Bottom - Box.Top - S(20)) div 2,
    Box.Right - Box.Left - S(12), S(20));

  FGrid.SetBounds(GridLeft, Pad, GridW, H - Pad - BottomH - Pad);
  FGrid.Columns := Cols;
  FGrid.Relayout;

  // Bottom: [Power][>] at the left of the tile area, then the quick launch items
  // from left to right. What no longer fits is only hidden (it stays saved in
  // the settings).
  // Внизу: [Питание][>] слева в области плиток, затем элементы быстрого доступа
  // слева направо. Что не помещается по ширине, лишь скрывается (остаётся
  // сохранённым в настройках).
  BtnSize := S(36);
  BtnY := H - BottomH + (BottomH - BtnSize) div 2;
  FBtnPower.SetBounds(GridLeft, BtnY, BtnSize, BtnSize);
  FBtnMore.SetBounds(FBtnPower.Left + BtnSize + S(4), BtnY, BtnSize, BtnSize);

  // The gap before the quick launch buttons is the same as between the power
  // and "more" buttons.
  // Отступ до кнопок быстрого доступа такой же, как между «Питание» и «>».
  X := FBtnMore.Left + BtnSize + S(4);
  for I := 0 to QUICK_SLOTS - 1 do
  begin
    if QuickDef(AppSettings.Quick[I], TmpTarget, TmpCaption) and
       (X + BtnSize <= ClientWidth - Pad) then
    begin
      FBtnQuick[I].SetBounds(X, BtnY, BtnSize, BtnSize);
      FBtnQuick[I].Visible := True;
      Inc(X, BtnSize + S(4));
    end
    else
      FBtnQuick[I].Visible := False;
  end;

  Invalidate;                            // repaint separators/search area / перерисовать линии и область поиска
end;

// Smallest allowed window width: wide enough that the rightmost tile stays fully
// visible. This way tiles cannot be pushed left by shrinking the window.
// Минимально допустимая ширина окна: достаточно широкая, чтобы самая правая плитка
// оставалась полностью видимой. Так плитки не сдвинутся влево при уменьшении окна.
function TStartMenuForm.MinClientWidth: Integer;
var
  Cols: Integer;
begin
  Cols := 4;
  if FGrid <> nil then
  begin
    Cols := FGrid.RequiredColumns;
    if Cols < 4 then Cols := 4;
    if Odd(Cols) then Inc(Cols);
  end;
  Result := FLeftW + 2 * S(8) + TTileGrid.WidthForColumns(Cols);
end;

// Resize: top (height), right (width), top right/left (both) and left.
// Snapped: one height step = one list row, one width step = one large tile.
// Изменение размера: сверху (высота), справа (ширина), сверху справа/слева (оба) и слева.
// С привязкой: шаг высоты = строка списка, шаг ширины = большая плитка.
function TStartMenuForm.HitZone(X, Y: Integer): TResizeZone;
var
  M: Integer;
  Lft, Rgt, Tp: Boolean;
begin
  M := S(6);
  Lft := X < M;
  Rgt := X >= ClientWidth - M;
  Tp := Y < M;
  if Tp and Lft then Result := rzTopLeft
  else if Tp and Rgt then Result := rzTopRight
  else if Tp then Result := rzTop
  else if Lft then Result := rzLeft
  else if Rgt then Result := rzRight
  else Result := rzNone;
end;

function TStartMenuForm.ZoneCursor(AZone: TResizeZone): TCursor;
begin
  case AZone of
    rzTop: Result := crSizeNS;
    rzLeft, rzRight: Result := crSizeWE;
    rzTopLeft: Result := crSizeNWSE;
    rzTopRight: Result := crSizeNESW;
  else
    Result := crDefault;
  end;
end;

// Snaps a delta to whole steps (also for negative values).
// Привязывает смещение к целым шагам (в том числе для отрицательных значений).
function SnapStep(AValue, AStep: Integer): Integer;
begin
  if AStep < 1 then AStep := 1;
  if AValue >= 0 then
    Result := ((AValue + AStep div 2) div AStep) * AStep
  else
    Result := -(((-AValue + AStep div 2) div AStep) * AStep);
end;

procedure TStartMenuForm.UpdateResize(const APt: TPoint);
var
  Dx, Dy, W, H, L, T, StepW, StepH, MinW: Integer;
  Mon: TMonitor;
  Work: TRect;
begin
  Dx := APt.X - FDragStart.X;
  Dy := APt.Y - FDragStart.Y;
  StepW := 2 * (TTileGrid.CellSize + TTileGrid.GapSize);   // one large tile / одна большая плитка
  StepH := TProgramList.FrequentRowHeight;                 // one list row / одна строка списка
  W := FDragRect.Right - FDragRect.Left;
  H := FDragRect.Bottom - FDragRect.Top;
  L := FDragRect.Left;
  T := FDragRect.Top;

  Mon := Screen.MonitorFromWindow(Handle);
  if Mon <> nil then Work := Mon.WorkareaRect else Work := Screen.WorkAreaRect;

  if FDragZone in [rzRight, rzTopRight] then
    W := FBaseW + SnapStep(W - FBaseW + Dx, StepW)
  else if FDragZone in [rzLeft, rzTopLeft] then
  begin
    if L > Work.Left then
      // Space on the left: drag like a normal left window border
      // Слева есть место: тянуть как обычную левую границу окна
      W := FBaseW + SnapStep(W - FBaseW - Dx, StepW)
    else
      // Window is at the screen edge: grow to the right
      // Окно у края экрана: увеличивать вправо
      W := FBaseW + SnapStep(W - FBaseW + Dx, StepW);
  end;

  if FDragZone in [rzTop, rzTopLeft, rzTopRight] then
    H := FBaseH + SnapStep(H - FBaseH - Dy, StepH);

  // Limits: never narrower than the rightmost tile (otherwise tiles would be
  // pushed together), never beyond the work area.
  // Границы: не уже самой правой плитки (иначе плитки сдвинулись бы вместе),
  // не дальше рабочей области.
  MinW := MinClientWidth;
  if MinW < FBaseW then MinW := FBaseW;
  if MinW > Work.Right - L then MinW := Work.Right - L;
  if W < MinW then W := MinW;
  if H < FBaseH then H := FBaseH;
  if W > Work.Right - L then W := Work.Right - L;
  if H > FDragRect.Bottom - Work.Top then H := FDragRect.Bottom - Work.Top;
  if W < MinW then W := MinW;
  if H < FBaseH then H := FBaseH;

  // The window sits at the bottom left: the bottom edge stays, the top is dragged.
  // Окно расположено внизу слева: нижний край стоит, верхний тянется.
  if FDragZone in [rzTop, rzTopLeft, rzTopRight] then
    T := FDragRect.Bottom - H;

  SetWindowPos(Handle, 0, L, T, W, H, SWP_NOZORDER or SWP_NOACTIVATE);
end;

procedure TStartMenuForm.Resize;
begin
  inherited;
  LayoutUI;
  if HandleAllocated then ApplyWindowShape;
end;

// First pixel column inside the corner circle for a row near a corner.
// Использует целочисленную арифметику (пиксельные центры в удвоенных
// координатах), чтобы маска была точной и симметричной по обеим осям.
// Первый столбец пикселей внутри угловой окружности для ряда у угла.
function RoundedCornerInset(ARow, Rad: Integer): Integer;
var
  Dx, Dy, R2: Integer;
begin
  Result := 0;
  R2 := 4 * Rad * Rad;
  while Result < Rad do
  begin
    Dx := 2 * Result + 1 - 2 * Rad;
    Dy := 2 * ARow + 1 - 2 * Rad;
    if Dx * Dx + Dy * Dy <= R2 then Break;
    Inc(Result);
  end;
end;

// Symmetric rounded window region: the same pixel radius horizontally and
// vertically. CreateRoundRectRgn rasterizes its ellipse one pixel tighter
// along the vertical sides, so the vertical rounding looked thicker; this
// builds the corner mask row by row from the circle used by the painted border.
// Симметричный скруглённый регион окна: одинаковый радиус в пикселях по
// горизонтали и вертикали. CreateRoundRectRgn растрирует эллипс на 1 px туже
// по вертикальным сторонам, из-за чего вертикальное скругление выглядело
// толще; здесь маска углов строится построчно по окружности нарисованной рамки.
function CreateRoundedWindowRgn(W, H, Rad: Integer): HRGN;
var
  Y, Inset: Integer;
  Band: HRGN;

  procedure AddBand(ALeft, ATop, ARight, ABottom: Integer);
  begin
    if (ARight <= ALeft) or (ABottom <= ATop) then Exit;
    Band := CreateRectRgn(ALeft, ATop, ARight, ABottom);
    if Band = 0 then Exit;
    CombineRgn(Result, Result, Band, RGN_OR);
    DeleteObject(Band);
  end;

begin
  if (W <= 0) or (H <= 0) then
  begin
    Result := CreateRectRgn(0, 0, 0, 0);
    Exit;
  end;
  if Rad < 0 then Rad := 0;
  if Rad * 2 > W then Rad := W div 2;
  if Rad * 2 > H then Rad := H div 2;
  if Rad <= 0 then
  begin
    Result := CreateRectRgn(0, 0, W, H);
    Exit;
  end;
  Result := CreateRectRgn(0, Rad, W, H - Rad);
  if Result = 0 then Exit;
  for Y := 0 to Rad - 1 do
  begin
    Inset := RoundedCornerInset(Y, Rad);
    // Top and bottom rows share the same inset by symmetry
    // Верхний и нижний ряд имеют одинаковый отступ по симметрии
    AddBand(Inset, Y, W - Inset, Y + 1);
    AddBand(Inset, H - 1 - Y, W - Inset, H - Y);
  end;
end;

// Rounded outer corners: DWM on Windows 11, window region fallback on Windows 10.
// Скруглённые внешние углы: DWM в Windows 11, регион окна как запасной вариант в Windows 10.
procedure TStartMenuForm.ApplyWindowShape;
var
  Pref: DWORD;
  Rad, W, H: Integer;
  Rgn: HRGN;
  IsWin11: Boolean;
begin
  if not HandleAllocated then Exit;
  W := Width;
  H := Height;
  // Window corner rounding with DWM is available since Windows 11 (build 22000);
  // earlier systems use a window region.
  // Скругление углов окна через DWM доступно с Windows 11 (сборка 22000);
  // в более ранних системах используется регион окна.
  IsWin11 := (TOSVersion.Major > 10) or
    ((TOSVersion.Major = 10) and (TOSVersion.Build >= 22000));
  if not AppSettings.RoundWindow then
  begin
    if FRegionApplied then
    begin
      SetWindowRgn(Handle, 0, True);
      FRegionApplied := False;
    end;
    // Do not let Windows 11 round the window when the option is off.
    // Не давать Windows 11 скруглять окно, когда опция выключена.
    if IsWin11 then
    begin
      Pref := DWMWCP_DONOTROUND;
      DwmSetWindowAttribute(Handle, DWMWA_WINDOW_CORNER_PREFERENCE, @Pref, SizeOf(Pref));
    end;
    Exit;
  end;
  // Windows 11: DWM draws anti-aliased rounded corners itself.
  // Windows 11: DWM сам рисует сглаженные скруглённые углы.
  if IsWin11 then
  begin
    Pref := DWMWCP_ROUND;
    if DwmSetWindowAttribute(Handle, DWMWA_WINDOW_CORNER_PREFERENCE, @Pref, SizeOf(Pref)) = 0 then
    begin
      if FRegionApplied then
      begin
        SetWindowRgn(Handle, 0, True);
        FRegionApplied := False;
      end;
      Exit;
    end;
  end;
  // Windows 10 and older: clip the window with a symmetric rounded region
  // matching the GDI+ curve of the painted border.
  // Windows 10 и старше: обрезать окно симметричным скруглённым регионом,
  // совпадающим с кривой GDI+ нарисованной рамки.
  Rad := S(8);
  Rgn := CreateRoundedWindowRgn(W, H, Rad);
  if Rgn <> 0 then
  begin
    if SetWindowRgn(Handle, Rgn, True) = 0 then
      DeleteObject(Rgn)
    else
      FRegionApplied := True;
  end;
end;

// Applies the configured opacity (10..100%) to the whole layered window.
// Применяет заданную непрозрачность (10..100%) ко всему слоистому окну.
procedure TStartMenuForm.ApplyWindowOpacity;
var
  Pct, Eff, Style: Integer;
  Alpha: Byte;
begin
  if not HandleAllocated then Exit;
  Pct := AppSettings.Opacity;
  if Pct < OPACITY_MIN then Pct := OPACITY_MIN;
  if Pct > OPACITY_MAX then Pct := OPACITY_MAX;
  // The settings slider shows 10..100%, but real opacity only changes slightly:
  // 80..100% opaque (alpha 204..255), i.e. at most 20% transparency. Slider 10%
  // -> 80% real opacity, 100% -> 100%.
  // Ползунок в настройках показывает 10..100%, но реальная непрозрачность
  // меняется лишь немного: 80..100% (alpha 204..255), то есть прозрачность не
  // более 20%. 10% на ползунке -> 80% реальной непрозрачности, 100% -> 100%.
  Eff := 80 + ((Pct - OPACITY_MIN) * 20 + 45) div 90;
  if Eff < 80 then Eff := 80;
  if Eff > OPACITY_MAX then Eff := OPACITY_MAX;
  // 100% -> 255 (fully opaque); rounding to the nearest alpha value.
  // 100% -> 255 (полностью непрозрачно); округление до ближайшего значения alpha.
  Alpha := Byte((Eff * 255 + 50) div 100);
  // Ensure WS_EX_LAYERED is present on the real window handle; VCL may reset
  // the extended style after CreateParams.
  // Убедиться, что у реального дескриптора окна есть WS_EX_LAYERED: VCL может
  // сбросить расширенный стиль после CreateParams.
  Style := GetWindowLong(Handle, GWL_EXSTYLE);
  if (Style and WS_EX_LAYERED) = 0 then
    SetWindowLong(Handle, GWL_EXSTYLE, Style or WS_EX_LAYERED);
  SetLayeredWindowAttributes(Handle, 0, Alpha, LWA_ALPHA);
end;

procedure TStartMenuForm.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  Z: TResizeZone;
  I, LastRight, Slot: Integer;
begin
  inherited;
  if Button = mbLeft then
  begin
    Z := HitZone(X, Y);
    if Z <> rzNone then
    begin
      FDragZone := Z;
      FDragStart := ClientToScreen(Point(X, Y));
      GetWindowRect(Handle, FDragRect);
      MouseCapture := True;
      Screen.Cursor := ZoneCursor(Z);
    end;
    // Left click on empty space does nothing; the quick launch icons keep their
    // own left/right click behavior.
    // Левый клик по пустому месту ничего не делает; у значков быстрого доступа
    // остаётся своё поведение левой/правой кнопки.
    Exit;
  end;
  if Button <> mbRight then Exit;
  // Empty area to the right of the quick launch items: add a new icon.
  // Пустая область справа от быстрого доступа: добавить новый значок.
  if Y >= ClientHeight - S(52) then
  begin
    LastRight := FBtnMore.Left + FBtnMore.Width;
    for I := 0 to QUICK_SLOTS - 1 do
      if FBtnQuick[I].Visible and (FBtnQuick[I].Left + FBtnQuick[I].Width > LastRight) then
        LastRight := FBtnQuick[I].Left + FBtnQuick[I].Width;
    if X > LastRight + S(4) then
    begin
      Slot := NextFreeQuickSlot;
      if Slot >= 0 then
      begin
        FQuickSlot := Slot;
        ShowPopup(PopupQuick, ClientToScreen(Point(X, Y)));
      end;
    end;
  end;
end;

procedure TStartMenuForm.MouseMove(Shift: TShiftState; X, Y: Integer);
begin
  inherited;
  if FDragZone = rzNone then Exit;
  UpdateResize(ClientToScreen(Point(X, Y)));
end;

procedure TStartMenuForm.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited;
  if (Button <> mbLeft) or (FDragZone = rzNone) then Exit;
  FDragZone := rzNone;
  MouseCapture := False;
  Screen.Cursor := crDefault;
  // Remember the window size for the next start (logical, DPI-independent)
  // Запомнить размер окна для следующего запуска (логический, независимый от DPI)
  if UIScale > 0 then
  begin
    AppSettings.WindowWidth := Round(ClientWidth / UIScale);
    AppSettings.WindowHeight := Round(ClientHeight / UIScale);
    AppSettings.Save;
  end;
  // After resizing, fill the frequent list with additional rows
  // После изменения размера дополнить список частых программ новыми строками
  if (FList <> nil) and (FList.Mode = plmFrequent) and (Trim(FSearch.Text) = '') then
    ShowFrequent;
end;

// Shows the matching resize cursor over the border.
// Показывает подходящий курсор изменения размера над границей.
procedure TStartMenuForm.WMCursorSet(var Msg: TWMSetCursor);
var
  P: TPoint;
  Z: TResizeZone;
begin
  if FDragZone <> rzNone then
  begin
    SetCursor(Screen.Cursors[ZoneCursor(FDragZone)]);
    Msg.Result := 1;
    Exit;
  end;
  GetCursorPos(P);
  P := ScreenToClient(P);
  Z := HitZone(P.X, P.Y);
  if Z = rzNone then
    Msg.Result := DefWindowProc(Handle, WM_SETCURSOR, Handle, HTCLIENT)
  else
  begin
    SetCursor(Screen.Cursors[ZoneCursor(Z)]);
    Msg.Result := 1;
  end;
end;

procedure TStartMenuForm.Paint;
var
  H, Rad: Integer;
  R, Area: TRect;
  RoundWin: Boolean;
begin
  H := ClientHeight;
  Rad := S(8);
  RoundWin := AppSettings.RoundWindow;
  // Base area #383838: in the left area a border of this color stays top/left/bottom
  // Базовая область #383838: слева сверху/слева/снизу остаётся рамка этого цвета
  if RoundWin then
  begin
    // Rounded window: fill the whole client with the border color first, then
    // paint the inner area 1 px inside with a GDI+ anti-aliased rounded corner.
    // The window region (or DWM on Windows 11) clips the outer corners, so the
    // border follows the rounded shape continuously instead of breaking off.
    // Скруглённое окно: сначала весь клиент заливается цветом рамки, затем
    // внутренняя область с отступом 1 px — со сглаженными скруглёнными углами
    // GDI+. Регион окна (или DWM в Windows 11) обрезает внешние углы, поэтому
    // рамка идёт по скруглённой форме непрерывно, а не обрывается.
    Canvas.Brush.Color := ColBorder;
    Canvas.FillRect(Rect(0, 0, ClientWidth, H));
    FillRoundedRect(Canvas.Handle, Rect(1, 1, ClientWidth - 1, H - 1),
      Rad - 1, ColRightBg);
  end
  else
  begin
    Canvas.Brush.Color := ColRightBg;
    Canvas.FillRect(Rect(0, 0, ClientWidth, H));
  end;
  // Thin (1 px) line above "All Programs". The list, this line and "All Programs"
  // are one continuous block, so the line always spans the full block width.
  // Тонкая линия (1 px) над «Все программы». Список, эта линия и «Все программы» —
  // единый блок, поэтому линия всегда идёт на всю его ширину.
  Canvas.Pen.Color := ColSeparator;
  Canvas.MoveTo(FListLeft, FStripTop);
  Canvas.LineTo(FLeftW, FStripTop);
  // Search area with field (8 px padding all around). Its top edge joins "All
  // Programs" seamlessly; only the outer bottom corners are rounded.
  // Область поиска с полем (отступ 8 px со всех сторон). Верхняя граница
  // примыкает к «Все программы» без скругления; скругляются только внешние
  // нижние углы.
  Area := Rect(FListLeft, FSearchTop, FLeftW, FSearchTop + FSearchH);
  R := Rect(FListLeft + S(8), FSearchTop + S(8), FLeftW - S(8), FSearchTop + FSearchH - S(8));
  if AppSettings.RoundSearch then
  begin
    FillRoundedRect(Canvas.Handle, Area, Rad, ColSearchArea, [rcBottomLeft, rcBottomRight]);
    FillRoundedRect(Canvas.Handle, R, Rad, ColSearchField);
    DrawRoundedBorder(Canvas.Handle, R, Rad, ColSearchBorder);
  end
  else
  begin
    Canvas.Brush.Color := ColSearchArea;
    Canvas.FillRect(Area);
    Canvas.Brush.Color := ColSearchField;
    Canvas.Pen.Color := ColSearchBorder;
    Canvas.Rectangle(R);
  end;
  // Outer border for the square window; a rounded window already has its
  // border painted above as the outer fill around the inner rounded area.
  // Внешняя рамка прямого окна; у скруглённого окна рамка уже нарисована выше
  // внешней заливкой вокруг внутренней скруглённой области.
  if not RoundWin then
  begin
    Canvas.Brush.Style := bsClear;
    Canvas.Pen.Color := ColBorder;
    Canvas.Rectangle(0, 0, ClientWidth, H);
    Canvas.Brush.Style := bsSolid;
  end;
end;

// Hook-/Taskleisten-Nachrichten

procedure TStartMenuForm.MsgWndProc(var Msg: TMessage);
var
  Tray, Btn: TRect;
  Usable: Boolean;
begin
  if Msg.Msg = WM_START_TOGGLE then
    ToggleMenu
  else if Msg.Msg = WM_START_RECTS then
  begin
    if TakeStartButtonRects(Tray, Btn, Usable) then
      SetStartButtonRects(Tray, Btn, Usable);
  end
  else if (Msg.Msg = WM_START_REFRESH) or (Msg.Msg = WM_DISPLAYCHANGE) or
          (Msg.Msg = WM_SETTINGCHANGE) or (Msg.Msg = FTaskbarCreatedMsg) then
    RefreshStartButton
  else
    Msg.Result := DefWindowProc(FMsgWnd, Msg.Msg, Msg.WParam, Msg.LParam);
end;

procedure TStartMenuForm.RefreshStartButton;
begin
  // The lookup runs in a worker thread: UIA may block for seconds when Explorer
  // is busy, and waiting here would delay opening the menu.
  // Поиск идёт в фоновом потоке: UIA может блокироваться на секунды, когда
  // Explorer занят, а ожидание здесь задержало бы открытие меню.
  RequestStartButton(FMsgWnd);
end;

// Resolve tile icon paths and image-list indices in the background. The first
// paint must not run shortcut/shell resolution on the UI thread: a slow or
// temporarily unavailable target could freeze the menu for several seconds.
// Разрешить пути значков плиток и индексы системного списка в фоне. Первая
// отрисовка не должна обращаться к ярлыкам/оболочке в потоке интерфейса:
// медленная или временно недоступная цель могла заморозить меню на секунды.
procedure TStartMenuForm.WarmTileAssets;
var
  I: Integer;
  Targets, Captions, Keys: TArray<string>;
  T: TThread;
begin
  if (FTiles = nil) or (FTiles.Items.Count = 0) then Exit;
  SetLength(Targets, FTiles.Items.Count);
  SetLength(Captions, FTiles.Items.Count);
  SetLength(Keys, FTiles.Items.Count);
  for I := 0 to FTiles.Items.Count - 1 do
  begin
    Targets[I] := FTiles.Items[I].Target;
    Captions[I] := FTiles.Items[I].DisplayCaption;
    Keys[I] := FTiles.Items[I].Key;
  end;
  T := TThread.CreateAnonymousThread(
    procedure
    var
      J: Integer;
    begin
      CoInitializeEx(nil, COINIT_APARTMENTTHREADED);
      try
        for J := 0 to High(Targets) do
          if (Targets[J] <> '') and not SameText(Targets[J], WEATHER_TARGET) then
          begin
            CachedIconIndex(Targets[J]);
            PreloadIconPath(Targets[J], Captions[J], Keys[J]);
          end;
      finally
        CoUninitialize;
      end;
    end);
  T.FreeOnTerminate := True;
  T.Start;
end;

procedure TStartMenuForm.TimerTimer(Sender: TObject);
begin
  // 250 ms tick: focus check while the menu is open, otherwise re-find the Start button every 3 s
  // Такт 250 мс: проверка фокуса при открытом меню, иначе поиск кнопки «Пуск» каждые 3 с
  if IsWindowVisible(Handle) then
  begin
    CheckFocusLost;
    // Weather data may have arrived in the background: repaint the tiles
    // Данные о погоде могли прийти в фоне: перерисовать плитки
    if WeatherVersion <> FWeatherVer then
    begin
      FWeatherVer := WeatherVersion;
      FGrid.Invalidate;
    end;
  end
  else
  begin
    Inc(FTimerTick);
    if FTimerTick >= 12 then
    begin
      FTimerTick := 0;
      RefreshStartButton;
    end;
  end;
end;

// Show / hide / Показать / скрыть

procedure TStartMenuForm.PositionMenu(out ALeft, ATop: Integer);
var
  Tray: TRect;
  Mon: TMonitor;
  Work: TRect;
  Gap: Integer;
begin
  if not GetWindowRect(FindWindow('Shell_TrayWnd', nil), Tray) then
    Tray := Rect(0, Screen.Height - 40, Screen.Width, Screen.Height);
  Mon := Screen.MonitorFromRect(Tray);
  Work := Mon.WorkareaRect;
  // Gap between the menu and the taskbar edge (10 px when enabled by the
  // "Gap from taskbar" option, GapFromTaskbar in settings.ini; off by default).
  // The work area already excludes the taskbar.
  // Зазор между меню и краем панели задач (10 px, если включён флажок
  // «Отступ от панели задач», GapFromTaskbar в settings.ini; по умолчанию выключен).
  // Рабочая область уже не включает панель задач.
  if AppSettings.GapFromTaskbar then Gap := S(10) else Gap := 0;
  // Center horizontally only; the top edge stays anchored to the same taskbar
  // edge as the left-aligned layout.
  // Центрируем только по ширине; верхний край остаётся у той же стороны панели
  // задач, что и при обычном выравнивании по левому краю.
  ALeft := Work.Left;
  ATop := Work.Bottom - Height - Gap;                                          // bottom taskbar / нижняя панель
  if (Tray.Right - Tray.Left) > (Tray.Bottom - Tray.Top) then
  begin
    if Tray.Top < Mon.BoundsRect.Top + Mon.Height div 2 then
      ATop := Work.Top + Gap;                                                 // top taskbar / верхняя панель
  end
  else if Tray.Left > Mon.BoundsRect.Left + Mon.Width div 2 then
    ALeft := Work.Right - Width - Gap                                         // right taskbar / правая панель
  else if Tray.Right <= Mon.BoundsRect.Left + Mon.Width div 2 then
    ALeft := Work.Left + Gap;                                                 // left taskbar / левая панель
  if AppSettings.CenterMenu then
    ALeft := Work.Left + ((Work.Right - Work.Left) - Width) div 2;
  if ALeft < Work.Left then ALeft := Work.Left;
  if ATop < Work.Top then ATop := Work.Top;
end;

procedure TStartMenuForm.ShowMenu;
var
  L, T: Integer;
begin
  FSuppressFocusCheck := True;
  try
    FSearch.OnChange := nil;
    FSearch.Clear;
    FSearch.OnChange := SearchChange;
    FSearch.ResetHint;
    FShowAll := False;
    SetAllCaption(False);
    FList.ResetView;
    FGrid.ScrollToTop;                    // tiles at the very top on open / плитки вверху при открытии
    // Refresh weather each time the Start menu opens; the old data stays visible
    // until the request finishes. There is no periodic background refresh.
    // Обновлять погоду при каждом открытии «Пуска»; старые данные видны, пока
    // запрос не завершится. Периодического фонового обновления нет.
    RefreshWeatherAsync(True);
    FWeatherVer := WeatherVersion;
    ShowFrequent;
    PositionMenu(L, T);
    // Place the window before showing it, then paint the whole content (tiles,
    // list, buttons) synchronously in this same message. Otherwise the first
    // opening shows an empty see-through area until the child windows process
    // their WM_PAINT.
    // Ставим окно на место до показа и сразу синхронно прорисовываем всё
    // содержимое (плитки, список, кнопки). Иначе при первом открытии на мгновение
    // видна пустая сквозная область, пока дочерние окна не обработают WM_PAINT.
    SetWindowPos(Handle, HWND_TOPMOST, L, T, Width, Height,
      SWP_NOACTIVATE or SWP_NOREDRAW);
    // The handle may have been created only by SetWindowPos above; make sure the
    // rounded outline is applied before the first paint.
    // Дескриптор мог быть создан только в SetWindowPos выше; убедиться, что
    // скруглённый контур применён до первой отрисовки.
    ApplyWindowShape;
    ApplyWindowOpacity;
    if not Visible then Visible := True;
    RedrawWindow(Handle, nil, 0,
      RDW_INVALIDATE or RDW_UPDATENOW or RDW_ALLCHILDREN);
    // VCL shows the TApplication window here (WS_EX_APPWINDOW) - that would create
    // a taskbar button. So hide it again immediately.
    // VCL при этом показывает окно TApplication (WS_EX_APPWINDOW) — это создало бы
    // кнопку на панели задач. Поэтому сразу скрываем его снова.
    if Application.Handle <> 0 then ShowWindow(Application.Handle, SW_HIDE);
    ForceForeground(Handle);
    FSearch.SetFocus;
  finally
    FSuppressFocusCheck := False;
  end;
end;

procedure TStartMenuForm.HideMenu;
begin
  FGrid.ScrollToTop;                    // and back to the top on close / и вверх при закрытии
  Visible := False;
  if IsWindowVisible(Handle) then ShowWindow(Handle, SW_HIDE);
end;

// The actual window state matters, not the VCL flag
// Решающим является фактическое состояние окна, а не флаг VCL
procedure TStartMenuForm.ToggleMenu;
begin
  if IsWindowVisible(Handle) then HideMenu else ShowMenu;
end;

procedure TStartMenuForm.WMActivate(var Msg: TWMActivate);
begin
  inherited;
  // Check after the activation change has finished; popup menus are guarded by
  // FIgnoreDeactivate, the opening itself by FSuppressFocusCheck.
  // Проверять после завершения смены активации; всплывающие меню защищены
  // FIgnoreDeactivate, само открытие — FSuppressFocusCheck.
  if (Msg.Active = WA_INACTIVE) and not FSuppressFocusCheck then
    PostMessage(Handle, WM_CHECK_ACTIVE, 0, 0);
end;

// Another application became active: hide the menu immediately.
// Другое приложение стало активным: сразу скрыть меню.
procedure TStartMenuForm.WMActivateApp(var Msg: TMessage);
begin
  inherited;
  if (Msg.WParam = 0) and not FSuppressFocusCheck and
     (FIgnoreDeactivate = 0) and IsWindowVisible(Handle) then
    HideMenu;
end;

procedure TStartMenuForm.WMCheckActive(var Msg: TMessage);
begin
  CheckFocusLost;
end;

// Closes the menu as soon as a foreign window (or the desktop) has the focus.
// Own popup menus/dialogs (same process) do not count. While ShowMenu is still
// opening the window the check is suppressed (FSuppressFocusCheck).
// Закрывает меню, как только фокус получает чужое окно (или рабочий стол).
// Собственные всплывающие меню/диалоги (тот же процесс) не считаются. Пока
// ShowMenu ещё открывает окно, проверка подавлена (FSuppressFocusCheck).
procedure TStartMenuForm.CheckFocusLost;
var
  Fg: HWND;
  Pid: DWORD;
begin
  if FSuppressFocusCheck or (FIgnoreDeactivate > 0) or
     not IsWindowVisible(Handle) then Exit;
  Fg := GetForegroundWindow;
  if Fg = Handle then Exit;
  if Fg <> 0 then
  begin
    GetWindowThreadProcessId(Fg, @Pid);
    if Pid = GetCurrentProcessId then Exit;      // own dialogs/popup menus / свои диалоги/меню
  end;
  HideMenu;
end;

procedure TStartMenuForm.KeyDown(var Key: Word; Shift: TShiftState);
begin
  inherited;
  if Key = VK_ESCAPE then
  begin
    if FSearch.Text <> '' then FSearch.Clear else HideMenu;
    Key := 0;
  end;
end;

// List content / Содержимое списка

procedure TStartMenuForm.ShowFrequent;
var
  P: string;
  N: TAppNode;
  PinnedCnt, MaxRows: Integer;

  function Listed(const AName: string): Boolean;
  var
    X: TAppNode;
  begin
    for X in FResults do
      if SameText(X.Name, AName) then Exit(True);
    Result := False;
  end;

begin
  // As many rows as fit into the (possibly enlarged) list
  // Столько строк, сколько помещается в (возможно увеличенный) список
  MaxRows := FList.Height div TProgramList.FrequentRowHeight;
  if MaxRows < 1 then MaxRows := 1;

  FResults.Clear;
  FPinned.Reload;                       // pinned first (like Windows 7) / сначала закреплённые (как в Windows 7)
  for N in FPinned.Items do FResults.Add(N);
  PinnedCnt := FResults.Count;
  for P in FUsage.Top(MaxRows) do
  begin
    N := FCache.FindByPath(P);
    if (N <> nil) and (FResults.Count < MaxRows) and not Listed(N.Name) then FResults.Add(N);
  end;
  for N in FDefaults do
    if (FResults.Count < MaxRows) and not Listed(N.Name) then FResults.Add(N);
  FList.ShowFlat(plmFrequent, FResults, PinnedCnt);
end;

procedure TStartMenuForm.UpdateSearch;
var
  Found: TList<TAppNode>;
begin
  if Trim(FSearch.Text) <> '' then
  begin
    Found := FCache.Search(FSearch.Text, FUsage);
    try
      FResults.Clear;
      FResults.AddRange(Found);
    finally
      Found.Free;
    end;
    FList.ShowFlat(plmSearch, FResults);
  end
  else if FShowAll then
    FList.ShowTree(FCache.Root)
  else
    ShowFrequent;
end;

procedure TStartMenuForm.CacheChanged(Sender: TObject);
begin
  // Old nodes are invalid -> rebuild all references. The list's scroll position is
  // preserved (ShowTree keeps FScroll); without this "All Programs" jumped to the
  // top on every background rescan (e.g. after deleting a file or due to folder
  // monitoring).
  // Старые узлы недействительны -> заново построить все ссылки. Позиция прокрутки
  // списка при этом сохраняется (ShowTree хранит FScroll); без этого «Все программы»
  // прыгали вверх при каждом фоновом сканировании (например, после удаления файла
  // или из-за слежения за папками).
  FMenuNode := nil;
  FResults.Clear;
  FList.ClearSelection;
  UpdateSearch;
end;

procedure TStartMenuForm.SearchChange(Sender: TObject);
begin
  UpdateSearch;
end;

procedure TStartMenuForm.SearchKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  case Key of
    VK_DOWN: begin FList.MoveSel(1); Key := 0; end;
    VK_UP:   begin FList.MoveSel(-1); Key := 0; end;
    VK_RETURN:
      begin
        Key := 0;
        if FList.SelectedNode <> nil then
          FList.ActivateSelected
        else if Trim(FSearch.Text) <> '' then
        begin
          HideMenu;
          ExecuteTarget(Trim(FSearch.Text), '');     // like "Run" / как «Выполнить»
        end;
      end;
  end;
end;

procedure TStartMenuForm.AllClick(Sender: TObject);
begin
  FShowAll := not FShowAll;
  SetAllCaption(FShowAll);
  FSearch.OnChange := nil;
  FSearch.Clear;
  FSearch.OnChange := SearchChange;
  UpdateSearch;
end;

// Launching / Запуск

procedure TStartMenuForm.LaunchNode(ANode: TAppNode; AElevated: Boolean);
begin
  // Pseudo-program: weather / Псевдопрограмма: погода
  if SameText(ANode.Path, WEATHER_TARGET) then
  begin
    HideMenu;
    TWeatherForm.ShowWeather;
    Exit;
  end;
  HideMenu;
  FUsage.Hit(ANode.Path);
  ExecuteTarget(ANode.Path, ANode.Params, AElevated);
end;

procedure TStartMenuForm.ListActivate(Sender: TObject; ANode: TAppNode);
begin
  LaunchNode(ANode);
end;

procedure TStartMenuForm.TileLaunch(Sender: TObject; ATile: TTileData);
begin
  // Pseudo-program: weather / Псевдопрограмма: погода
  if SameText(ATile.Target, WEATHER_TARGET) then
  begin
    HideMenu;
    TWeatherForm.ShowWeather;
    Exit;
  end;
  HideMenu;
  ExecuteTarget(ATile.Target, ATile.Params);
end;

// Popup menus. They live in the form and persist: Windows delivers the menu
// commands (WM_COMMAND) only AFTER the menu has closed, so the menus must not be
// freed right after Popup().
// Всплывающие меню. Они находятся в форме и существуют постоянно: Windows доставляет
// команды меню (WM_COMMAND) только ПОСЛЕ его закрытия, поэтому меню нельзя освобождать
// сразу после Popup().

procedure TStartMenuForm.ShowPopup(APopup: TPopupMenu; const APt: TPoint);
begin
  Inc(FIgnoreDeactivate);
  try
    APopup.Popup(APt.X, APt.Y);
  finally
    Dec(FIgnoreDeactivate);
  end;
end;

type
  // Access to the protected popup methods in order to set TPM_BOTTOMALIGN.
  // Доступ к защищённым методам popup, чтобы задать TPM_BOTTOMALIGN.
  TPopupMenuCrack = class(TPopupMenu);

// Opens the menu above the control: bottom edge 2 px above its top edge, left-
// aligned with the left edge of the control.
// Открывает меню над элементом: нижний край на 2 px выше его верхнего края,
// выровнено по левому краю элемента.
procedure TStartMenuForm.ShowPopupUp(APopup: TPopupMenu; AControl: TControl; AGap: Integer);
var
  P: TPoint;
begin
  P := AControl.ClientToScreen(Point(0, 0));
  Inc(FIgnoreDeactivate);
  try
    TPopupMenuCrack(APopup).SetPopupPoint(Point(P.X, P.Y - AGap));
    TPopupMenuCrack(APopup).DoPopup(APopup);
    TrackPopupMenu(APopup.Handle, TPM_LEFTALIGN or TPM_BOTTOMALIGN or TPM_RIGHTBUTTON,
      P.X, P.Y - AGap, 0, PopupList.Window, nil);
    TPopupMenuCrack(APopup).DoClose;
  finally
    Dec(FIgnoreDeactivate);
  end;
end;

procedure TStartMenuForm.ListMenu(Sender: TObject; ANode: TAppNode; const APt: TPoint);
begin
  FMenuNode := ANode;
  FMenuTile := nil;
  // The selection stays highlighted while the menu is open and is cleared only afterwards.
  // Выбор остаётся подсвеченным, пока меню открыто, и сбрасывается только после.
  FList.KeepSelection;
  try
    if ANode.IsFolder then
      ShowPopup(PopupFolder, APt)
    else
      ShowPopup(PopupProgram, APt);
  finally
    FList.ClearSelection;
  end;
end;

procedure TStartMenuForm.TileMenu(Sender: TObject; ATile: TTileData; const APt: TPoint);
begin
  FMenuTile := ATile;
  FMenuNode := nil;
  // "This PC" and "Control Panel"/"Settings" have their own, larger menus
  // «Этот компьютер» и «Панель управления»/«Параметры» имеют собственные большие меню
  if SameText(ATile.Target, 'shell:MyComputerFolder') then
    ShowPopup(PopupComputer, APt)
  else if SameText(ATile.Target, 'shell:ControlPanelFolder') or
          SameText(ATile.Target, 'ms-settings:') then
    ShowPopup(PopupControl, APt)
  else
    ShowPopup(PopupTile, APt);
end;

// Tile menus: Tag 1/2 = size small/large, Tag 3/4 = visible only for a real file
// (item and its separator line); for system apps they are hidden.
// Меню плиток: Tag 1/2 = размер маленький/большой, Tag 3/4 = видны только для реального
// файла (пункт и соответствующая разделительная линия); для системных приложений скрыты.
procedure TStartMenuForm.TileMenuPopup(Sender: TObject);
var
  FileOk, IsDocuments: Boolean;

  procedure Walk(AItem: TMenuItem);
  var
    I: Integer;
    M: TMenuItem;
  begin
    for I := 0 to AItem.Count - 1 do
    begin
      M := AItem[I];
      case M.Tag of
        1: M.Checked := FMenuTile.Size = tsSmall;
        2: M.Checked := FMenuTile.Size = tsLarge;
        3, 4: M.Visible := FileOk;
      end;
      if M.Count > 0 then Walk(M);
    end;
  end;

begin
  if FMenuTile = nil then Exit;
  FileOk := FileExistsNative(ExpandEnv(FMenuTile.Target));
  // "Run as administrator" only for real files; pseudo-programs have no file
  // «Запуск от имени администратора» только для файлов; у псевдопрограмм файла нет
  miTileRunAs.Visible := FileOk;
  miTileSep1.Visible := FileOk;
  // The Documents tile gets quick links to the user's media folders.
  // У плитки «Документы» появляются быстрые ссылки на папки пользователя.
  IsDocuments := SameText(FMenuTile.Target, 'shell:Personal');
  miTileDocSep.Visible := IsDocuments;
  miTilePictures.Visible := IsDocuments;
  miTileVideos.Visible := IsDocuments;
  miTileMusic.Visible := IsDocuments;
  // "Refresh" only for the weather tile (caption comes from the [UI] section)
  // «Обновить» только у плитки погоды (подпись берётся из секции [UI])
  miTileRefresh.Visible := SameText(FMenuTile.Target, WEATHER_TARGET);
  miTileRefreshSep.Visible := miTileRefresh.Visible;
  Walk((Sender as TPopupMenu).Items);
end;

procedure TStartMenuForm.TileOpenClick(Sender: TObject);
begin
  if FMenuTile = nil then Exit;
  TileLaunch(Self, FMenuTile);
end;

// Forced weather refresh from the weather tile's context menu.
// Принудительное обновление погоды из контекстного меню плитки погоды.
procedure TStartMenuForm.TileRefreshClick(Sender: TObject);
begin
  RefreshWeatherAsync(True);
end;

procedure TStartMenuForm.TileDocumentsClick(Sender: TObject);
begin
  HideMenu;
  ExecuteTarget((Sender as TMenuItem).Hint, '');
end;

procedure TStartMenuForm.TileRunAsClick(Sender: TObject);
begin
  if FMenuTile = nil then Exit;
  HideMenu;
  ExecuteTarget(FMenuTile.Target, FMenuTile.Params, True);
end;

procedure TStartMenuForm.TileUnpinClick(Sender: TObject);
begin
  if FMenuTile = nil then Exit;
  FTiles.Unpin(FMenuTile);
  FMenuTile := nil;
  FGrid.Relayout;
end;

// Rename a tile (InputQuery dialog). Default tiles lose their translated name (key)
// in the process and keep the custom text.
// Переименовать плитку (диалог InputQuery). Стандартные плитки теряют переведённое
// имя (ключ) и сохраняют собственный текст.
procedure TStartMenuForm.TileRenameClick(Sender: TObject);
var
  NewName: string;
  Ok: Boolean;
begin
  if FMenuTile = nil then Exit;
  NewName := FMenuTile.DisplayCaption;
  Inc(FIgnoreDeactivate);
  try
    Ok := InputQuery(Tr('RenameTitle'), Tr('RenamePrompt'), NewName);
  finally
    Dec(FIgnoreDeactivate);
  end;
  NewName := Trim(NewName);
  if not Ok or (NewName = '') then Exit;
  FMenuTile.Caption := NewName;
  FMenuTile.Key := '';
  FTiles.Save;
  FGrid.Relayout;
end;

// Free area in the tile grid: new tile from any file or folder.
// Tag: tens digit 1 = small, 2 = large; units digit 1 = file, 2 = folder
// Свободная область в сетке плиток: новая плитка из любого файла или папки.
// Tag: десятки 1 = маленькая, 2 = большая; единицы 1 = файл, 2 = папка
procedure TStartMenuForm.GridMenu(Sender: TObject; const APt: TPoint);
begin
  FMenuTile := nil;
  FMenuNode := nil;
  ShowPopup(PopupGrid, APt);
end;

procedure TStartMenuForm.GridAddClick(Sender: TObject);
var
  Tg: Integer;
  Sz: TTileSize;
  Path, Cap: string;
  FileDlg: TOpenDialog;
  DirDlg: TFileOpenDialog;
begin
  Tg := (Sender as TMenuItem).Tag;
  if Tg div 10 = 1 then Sz := tsSmall else Sz := tsLarge;
  Path := '';
  Inc(FIgnoreDeactivate);
  try
    if Tg mod 10 = 1 then
    begin
      FileDlg := TOpenDialog.Create(nil);
      try
        FileDlg.Title := Tr('GridTitle');
        FileDlg.Filter := Tr('GridFilter');
        FileDlg.Options := FileDlg.Options + [ofFileMustExist];
        if FileDlg.Execute then Path := FileDlg.FileName;
      finally
        FileDlg.Free;
      end;
    end
    else
    begin
      DirDlg := TFileOpenDialog.Create(nil);
      try
        DirDlg.Title := Tr('GridFolderTitle');
        DirDlg.Options := DirDlg.Options + [fdoPickFolders];
        if DirDlg.Execute then Path := DirDlg.FileName;
      finally
        DirDlg.Free;
      end;
    end;
  finally
    Dec(FIgnoreDeactivate);
  end;
  if Path = '' then Exit;
  if DirectoryExists(Path) then
  begin
    Path := ExcludeTrailingPathDelimiter(Path);
    Cap := ExtractFileName(Path);
    if Cap = '' then Cap := Path;                // e.g. "C:\" / например, "C:\"
  end
  else
    Cap := ChangeFileExt(ExtractFileName(Path), '');
  FTiles.Pin(Cap, Path, Sz);                      // an existing target is not added twice / существующая цель не дублируется
  FGrid.Relayout;
end;

procedure TStartMenuForm.TileSizeClick(Sender: TObject);
begin
  if FMenuTile = nil then Exit;
  if (Sender as TMenuItem).Tag = 1 then FMenuTile.Size := tsSmall else FMenuTile.Size := tsLarge;
  FTiles.Save;
  FGrid.Relayout;
end;

procedure TStartMenuForm.TileLocationClick(Sender: TObject);
begin
  if FMenuTile = nil then Exit;
  HideMenu;
  OpenFileLocation(ExpandEnv(FMenuTile.Target));
end;

// Shared handler of the menu items: Hint = "program|parameters" or "cmd:..."
// Общий обработчик пунктов меню: Hint = "программа|параметры" или "cmd:..."
procedure TStartMenuForm.CmdClick(Sender: TObject);
var
  Spec, Exe, Params: string;
  P: Integer;
begin
  Spec := (Sender as TMenuItem).Hint;
  HideMenu;
  if Spec = 'cmd:mapdrive' then
    WNetConnectionDialog(0, RESOURCETYPE_DISK)
  else if Spec = 'cmd:disconnectdrive' then
    WNetDisconnectDialog(0, RESOURCETYPE_DISK)
  else
  begin
    P := Pos('|', Spec);
    if P > 0 then
    begin
      Exe := Copy(Spec, 1, P - 1);
      Params := Copy(Spec, P + 1, MaxInt);
    end
    else
    begin
      Exe := Spec;
      Params := '';
    end;
    ExecuteTarget(Exe, Params);
  end;
end;

// Program menu / Меню программы

procedure TStartMenuForm.ProgMenuPopup(Sender: TObject);
var
  IsPinned, FileOk: Boolean;
begin
  // Search-only Control Panel applets are virtual entries: only "Open" is valid
  // (no pinning, file location, deletion or elevation of the helper launcher).
  // Апплеты Панели управления только для поиска — виртуальные записи: доступно только
  // «Открыть» (без закрепления, расположения файла, удаления и запуска вспомогателя от админа).
  if (FMenuNode <> nil) and FMenuNode.SearchOnly then
  begin
    miProgPin.Visible := False;
    miProgUnpin.Visible := False;
    miProgPinSmall.Visible := False;
    miProgPinLarge.Visible := False;
    miProgRunAs.Visible := False;
    miProgLocation.Visible := False;
    miProgDelete.Visible := False;
    miProgramSep1.Visible := False;
    miProgramSep2.Visible := False;
    Exit;
  end;
  IsPinned := FPinned.Contains(FMenuNode);
  // Virtual weather entry has no file: pinning it as a Start menu shortcut would break
  // У виртуальной записи погоды нет файла: закрепление ярлыком в меню «Пуск» сломается
  if (FMenuNode <> nil) and SameText(FMenuNode.Path, WEATHER_TARGET) then
    miProgPin.Visible := False
  else
    miProgPin.Visible := not IsPinned;
  miProgUnpin.Visible := IsPinned;
  miProgPinSmall.Visible := True;
  miProgPinLarge.Visible := True;
  miProgramSep1.Visible := True;
  miProgramSep2.Visible := True;
  // Virtual entries (e.g. "Параметры" -> ms-settings:) have no file
  // Виртуальные записи (напр. «Параметры» -> ms-settings:) не имеют файла
  FileOk := (FMenuNode <> nil) and FileExistsNative(ExpandEnv(FMenuNode.Path));
  miProgRunAs.Visible := FileOk;
  miProgLocation.Visible := FileOk;
  miProgDelete.Visible := FileOk;
end;

procedure TStartMenuForm.ProgOpenClick(Sender: TObject);
begin
  if FMenuNode <> nil then LaunchNode(FMenuNode);
end;

procedure TStartMenuForm.ProgRunAsClick(Sender: TObject);
begin
  if FMenuNode <> nil then LaunchNode(FMenuNode, True);
end;

procedure TStartMenuForm.ProgLocationClick(Sender: TObject);
begin
  if FMenuNode = nil then Exit;
  HideMenu;
  OpenFileLocation(FMenuNode.Path);
end;

// Pin variant 1: into the program list (folder "User Pinned\StartMenu")
// Закрепление, вариант 1: в список программ (папка "User Pinned\StartMenu")
procedure TStartMenuForm.ProgPinListClick(Sender: TObject);
begin
  if FMenuNode = nil then Exit;
  FPinned.Pin(FMenuNode);
  UpdateSearch;
end;

procedure TStartMenuForm.ProgUnpinListClick(Sender: TObject);
begin
  if FMenuNode = nil then Exit;
  FPinned.Unpin(FMenuNode);
  FMenuNode := nil;
  UpdateSearch;                         // reloads the list (old nodes expire) / перезагружает список (старые узлы устаревают)
end;

// Pin variant 2: as a tile / Закрепление, вариант 2: как плитка
procedure TStartMenuForm.ProgPinSmallClick(Sender: TObject);
begin
  if FMenuNode = nil then Exit;
  FTiles.Pin(FMenuNode.Name, FMenuNode.Path, tsSmall);
  FGrid.Relayout;
end;

procedure TStartMenuForm.ProgPinLargeClick(Sender: TObject);
begin
  if FMenuNode = nil then Exit;
  FTiles.Pin(FMenuNode.Name, FMenuNode.Path, tsLarge);
  FGrid.Relayout;
end;

procedure TStartMenuForm.ProgDeleteClick(Sender: TObject);
var
  Node: TAppNode;
  WasPinned: Boolean;
begin
  Node := FMenuNode;
  if Node = nil then Exit;
  // Virtual entries (e.g. "Параметры" -> ms-settings:) have no file
  // Виртуальные записи (напр. «Параметры» -> ms-settings:) не имеют файла
  if not FileExistsNative(Node.Path) then Exit;
  WasPinned := FPinned.Contains(Node);
  if not DeleteToRecycleBin(Node.Path, Handle) then Exit;
  FMenuNode := nil;
  if not WasPinned then FCache.RemoveNode(Node);   // remove from the list immediately / сразу убрать из списка
  UpdateSearch;
  FCache.Rescan;
end;

// Power / Питание

procedure TStartMenuForm.PowerButtonClick(Sender: TObject);
begin
  ShowPopupUp(PopupPowerMenu, FBtnPower, 2);
end;

procedure TStartMenuForm.PowerButtonMouseUp(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  if Button = mbRight then ShowPopupUp(PopupPowerMenu, FBtnPower, 2);
end;

procedure TStartMenuForm.PowerMenuPopup(Sender: TObject);
var
  Has: Boolean;
begin
  Has := PendingUpdates;
  // Update actions follow their base action; separators stay visible.
  // Действия с обновлением идут после основного; разделители остаются видимыми.
  miPwrUpdRestart.Visible := Has;
  miPwrUpdShutdown.Visible := Has;
end;

procedure TStartMenuForm.PowerMoreClick(Sender: TObject);
begin
  ShowPopupUp(PopupPower, FBtnMore, 2);
end;

procedure TStartMenuForm.PowerItemClick(Sender: TObject);
begin
  HideMenu;
  DoPowerAction(TPowerAction((Sender as TMenuItem).Tag));
end;

// Quick launch at the bottom right / Быстрый доступ внизу справа

procedure TStartMenuForm.MoreSettingsClick(Sender: TObject);
begin
  HideMenu;
  Inc(FIgnoreDeactivate);
  try
    TSettingsForm.Execute;
  finally
    Dec(FIgnoreDeactivate);
  end;
end;

procedure TStartMenuForm.MoreAboutClick(Sender: TObject);
var
  Params: TMsgBoxParams;
  Text: string;
begin
  HideMenu;
  Inc(FIgnoreDeactivate);
  try
    // Standard MessageBox font; the app icon (MAINICON from Project1.res) is
    // centered vertically next to the three lines.
    // Стандартный шрифт MessageBox; иконка приложения (MAINICON из Project1.res)
    // выравнивается по центру трёх строк.
    Text := Tr('AboutText') + ' ' + AppVersion + sLineBreak +
      'https://r57zone.github.io' + sLineBreak +
      'r57zone@gmail.com';
    FillChar(Params, SizeOf(Params), 0);
    Params.cbSize := SizeOf(Params);
    Params.hInstance := HInstance;
    Params.lpszText := PChar(Text);
    Params.lpszCaption := PChar(Tr('AboutText'));
    Params.dwStyle := MB_USERICON or MB_SETFOREGROUND;
    Params.lpszIcon := PChar('MAINICON');
    MessageBoxIndirect(Params);
  finally
    Dec(FIgnoreDeactivate);
  end;
end;

procedure TStartMenuForm.MoreExitClick(Sender: TObject);
begin
  Application.Terminate;
end;

procedure TStartMenuForm.RescanPrograms;
begin
  FCache.Rescan;
end;

procedure TStartMenuForm.ResetTiles;
begin
  FTiles.LoadDefaults;
  FTiles.Save;
  FGrid.Relayout;
end;

// Folder menu ("All Programs"). "System folders" are the Start menu folders created
// by Windows itself; "Delete" is hidden for them. All other folders (including those
// of installed programs under ProgramData) can be deleted.
// Меню папки («Все программы»). «Системные папки» — папки меню «Пуск», созданные самим
// Windows; для них «Удалить» скрыто. Все остальные папки (в том числе установленных
// программ в ProgramData) можно удалять.
const
  // Directory names of the Windows folders. The display names are localized, the
  // folder names on disk usually stay English (hence the DE/RU variants too).
  // Имена каталогов папок Windows. Отображаемые имена локализованы, имена папок на
  // диске обычно остаются английскими (отсюда варианты DE/RU).
  SystemMenuFolders: array[0..18] of string = (
    'Accessibility', 'Accessories', 'Administrative Tools', 'Maintenance',
    'Startup', 'System Tools', 'Windows PowerShell', 'Windows Administrative Tools',
    'Windows Accessories', 'Windows Ease of Access', 'Windows System', 'Windows Tools',
    'Zubehör', 'Verwaltung', 'Wartung', 'Autostart', 'Systemprogramme',
    'Стандартные', 'Администрирование');

function IsSystemFolderName(const AName: string): Boolean;
var
  I: Integer;
begin
  for I := Low(SystemMenuFolders) to High(SystemMenuFolders) do
    if SameText(AName, SystemMenuFolders[I]) then Exit(True);
  Result := False;
end;

function TStartMenuForm.IsSystemFolder(ANode: TAppNode): Boolean;
var
  Dirs: TArray<string>;
  Rel: string;
  P: Integer;
begin
  Result := False;
  if (ANode = nil) or not ANode.IsFolder then Exit;
  Dirs := ProgramsDirs;
  if StartsText(Dirs[0], ANode.Path + '\') then
    Rel := Copy(ANode.Path, Length(Dirs[0]) + 1, MaxInt)
  else if StartsText(Dirs[1], ANode.Path + '\') then
    Rel := Copy(ANode.Path, Length(Dirs[1]) + 1, MaxInt)
  else
    Exit;
  // Only the top level counts: everything below a Windows folder stays protected.
  // Учитывается только верхний уровень: всё внутри папки Windows остаётся защищённым.
  P := Pos('\', Rel);
  if P > 0 then Rel := Copy(Rel, 1, P - 1);
  Result := (Rel <> '') and IsSystemFolderName(Rel);
end;

procedure TStartMenuForm.FolderMenuPopup(Sender: TObject);
var
  I: Integer;
  SystemFolder: Boolean;
begin
  SystemFolder := IsSystemFolder(FMenuNode);
  for I := 0 to PopupFolder.Items.Count - 1 do
    if PopupFolder.Items[I].Tag = 5 then PopupFolder.Items[I].Visible := not SystemFolder;
end;

procedure TStartMenuForm.FolderOpenClick(Sender: TObject);
begin
  if FMenuNode <> nil then FList.ToggleFolder(FMenuNode);   // expand/collapse / раскрыть/свернуть
end;

procedure TStartMenuForm.FolderLocationClick(Sender: TObject);
begin
  if FMenuNode = nil then Exit;
  HideMenu;
  OpenFileLocation(FMenuNode.Path);
end;

procedure TStartMenuForm.FolderDeleteClick(Sender: TObject);
var
  Node: TAppNode;
  Common: Boolean;
begin
  Node := FMenuNode;
  if (Node = nil) or IsSystemFolder(Node) then Exit;
  Common := StartsText(ProgramsDirs[1], Node.Path + '\');
  // Folders in the shared Start menu (ProgramData) usually belong to an installer:
  // deleting fails without admin rights -> delete via cmd with UAC.
  // Папки в общем меню «Пуск» (ProgramData) обычно принадлежат установщику: без
  // прав администратора удаление не удаётся -> удалять через cmd с UAC.
  if DeleteToRecycleBin(Node.Path, Handle, Common) then
  begin
    FMenuNode := nil;
    FCache.RemoveNode(Node);
    UpdateSearch;
    FCache.Rescan;
  end
  else if Common then
  begin
    FMenuNode := nil;
    HideMenu;
    ExecuteTarget('cmd.exe',
      '/c rd /s /q "' + StringReplace(Node.Path, '%', '%%', [rfReplaceAll]) + '"',
      True, Handle);
    // Folder monitoring takes over the rescan once cmd has finished.
    // Повторное сканирование выполнит слежение за папками, когда cmd завершится.
  end;
end;

// Quick launch: entry = ID ("documents" ...) or "custom|path"
// Быстрый доступ: запись = идентификатор ("documents" ...) или "custom|путь"
function TStartMenuForm.QuickDef(const AId: string; out ATarget, ACaption: string): Boolean;
begin
  Result := True;
  ATarget := '';
  if AId = 'control' then begin ATarget := 'shell:ControlPanelFolder'; ACaption := Tr('QuickControl'); end
  else if AId = 'computer' then begin ATarget := 'shell:MyComputerFolder'; ACaption := Tr('TileComputer'); end
  else if AId = 'documents' then begin ATarget := 'shell:Personal'; ACaption := Tr('TileDocuments'); end
  else if AId = 'pictures' then begin ATarget := 'shell:My Pictures'; ACaption := Tr('TilePictures'); end
  else if AId = 'videos' then begin ATarget := 'shell:My Video'; ACaption := Tr('TileVideos'); end
  else if AId = 'music' then begin ATarget := 'shell:My Music'; ACaption := Tr('TileMusic'); end
  else if AId = 'run' then begin ATarget := 'shell:::{2559a1f3-21d7-11d4-bdaf-00c04f60b9f0}'; ACaption := Tr('TileRun'); end
  else if AId = 'network' then begin ATarget := 'shell:NetworkPlacesFolder'; ACaption := Tr('TileNetwork'); end
  else if AId = 'downloads' then begin ATarget := 'shell:Downloads'; ACaption := Tr('TileDownloads'); end
  else if AId = 'powershell' then
  begin
    ATarget := ExpandEnv('%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe');
    ACaption := Tr('ProgPowerShell');
  end
  else if AId = 'cmd' then
  begin
    ATarget := ExpandEnv('%SystemRoot%\System32\cmd.exe');
    ACaption := Tr('TileCmd');
  end
  else if StartsText('custom|', AId) then
  begin
    ATarget := Copy(AId, 8, MaxInt);
    ACaption := ChangeFileExt(ExtractFileName(ATarget), '');
  end
  else
    Result := False;
end;

procedure TStartMenuForm.UpdateQuickButtons;
var
  I: Integer;
  Target, Cap: string;
begin
  for I := 0 to QUICK_SLOTS - 1 do
    if QuickDef(AppSettings.Quick[I], Target, Cap) then
    begin
      FBtnQuick[I].IconTarget := Target;
      FBtnQuick[I].Hint := Cap;
      FBtnQuick[I].Invalidate;
    end;
end;

// Next free slot for a new quick launch icon (-1 = all occupied).
// Следующее свободное место для нового значка быстрого доступа (-1 = все заняты).
function TStartMenuForm.NextFreeQuickSlot: Integer;
var
  I: Integer;
  Target, Cap: string;
begin
  for I := 0 to QUICK_SLOTS - 1 do
    if not QuickDef(AppSettings.Quick[I], Target, Cap) then Exit(I);
  Result := -1;
end;

procedure TStartMenuForm.QuickClick(Sender: TObject);
var
  B: TFlatButton;
  Target, Cap: string;
begin
  B := Sender as TFlatButton;
  FQuickSlot := B.Tag;
  if AppSettings.Quick[FQuickSlot] = 'control' then
    // Left click: choose "Settings" / "Control Panel"
    // Левый клик: выбор «Параметры» / «Панель управления»
    ShowPopup(PopupQuickLeft, B.ClientToScreen(Point(0, B.Height)))
  else if QuickDef(AppSettings.Quick[FQuickSlot], Target, Cap) then
  begin
    HideMenu;
    ExecuteTarget(Target, '');
  end;
end;

procedure TStartMenuForm.QuickMouseUp(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
var
  B: TFlatButton;
  Pt: TPoint;
begin
  if Button <> mbRight then Exit;
  B := Sender as TFlatButton;
  FQuickSlot := B.Tag;
  Pt := B.ClientToScreen(Point(X, Y));
  // Control Panel/Settings: same menu as the tile, otherwise the selection list
  // Панель управления/Параметры: то же меню, что у плитки, иначе список выбора
  if AppSettings.Quick[FQuickSlot] = 'control' then
    ShowPopup(PopupQuickCtl, Pt)
  else
    ShowPopup(PopupQuick, Pt);
end;

procedure TStartMenuForm.QuickChangeClick(Sender: TObject);
begin
  ShowPopup(PopupQuick, Mouse.CursorPos);
end;

procedure TStartMenuForm.QuickMenuPopup(Sender: TObject);
var
  I: Integer;
  Cur, Id, TmpTarget, TmpCaption: string;
  HasCur: Boolean;
begin
  Cur := AppSettings.Quick[FQuickSlot];
  for I := 0 to PopupQuick.Items.Count - 1 do
  begin
    Id := PopupQuick.Items[I].Hint;
    if Id = '' then Continue;
    if Id = 'custom' then
      PopupQuick.Items[I].Checked := StartsText('custom|', Cur)
    else
      PopupQuick.Items[I].Checked := SameText(Id, Cur);
  end;
  // When creating a new entry there is nothing to remove.
  // При создании новой записи удалять нечего.
  HasCur := QuickDef(Cur, TmpTarget, TmpCaption);
  miQuickSep2.Visible := HasCur;
  miQkRemove.Visible := HasCur;
end;

procedure TStartMenuForm.QuickPickClick(Sender: TObject);
var
  Id: string;
  Dlg: TOpenDialog;
begin
  Id := (Sender as TMenuItem).Hint;
  if Id = 'custom' then
  begin
    Dlg := TOpenDialog.Create(nil);
    Inc(FIgnoreDeactivate);
    try
      Dlg.Title := Tr('QuickTitle');
      Dlg.Filter := Tr('QuickFilter');
      Dlg.Options := Dlg.Options + [ofFileMustExist];
      if not Dlg.Execute then Exit;
      Id := 'custom|' + Dlg.FileName;       // launch path is stored, the icon comes from the target
                                            // сохраняется путь запуска, значок берётся из цели
    finally
      Dec(FIgnoreDeactivate);
      Dlg.Free;
    end;
  end;
  AppSettings.Quick[FQuickSlot] := Id;
  AppSettings.Save;
  UpdateQuickButtons;
  LayoutUI;
end;

// Remove a quick launch item and move the following slots up.
// Удалить элемент быстрого доступа и сдвинуть следующие места.
procedure TStartMenuForm.QuickRemoveClick(Sender: TObject);
var
  I: Integer;
begin
  if (FQuickSlot < 0) or (FQuickSlot >= QUICK_SLOTS) then Exit;
  for I := FQuickSlot to QUICK_SLOTS - 2 do
    AppSettings.Quick[I] := AppSettings.Quick[I + 1];
  AppSettings.Quick[QUICK_SLOTS - 1] := '';
  AppSettings.Save;
  UpdateQuickButtons;
  LayoutUI;
end;

end.
