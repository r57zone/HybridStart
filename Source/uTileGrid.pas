unit uTileGrid;

// Tile area: small (1x1) and large (2x2) tiles in a grid.
// Each tile has a fixed grid position (column/row), stored in tiles.json.
// When dropped on occupied cells, the affected tiles move to the right
// (otherwise to the next free row). New tiles without a position are placed
// automatically in the first free cell.
// Mouse-wheel scrolling (fast, with a short coast), icons from the system image list.
// Область плиток: маленькие (1x1) и большие (2x2) плитки в сетке.
// У каждой плитки фиксированная позиция в сетке (столбец/строка), которая
// хранится в tiles.json. При сбросе на занятые ячейки затронутые плитки
// сдвигаются вправо (иначе в следующую свободную строку). Новые плитки без
// позиции автоматически ставятся в первую свободную ячейку.
// Прокрутка колесом мыши (быстрая, с коротким докручиванием), значки из системного
// списка изображений.

interface

uses
  Winapi.Windows, Winapi.Messages, Winapi.Mmsystem,
  Winapi.GDIPAPI, Winapi.GDIPOBJ,
  System.SysUtils, System.Classes, System.Types, System.Math,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.ExtCtrls,
  Vcl.Imaging.pngimage, uSettings, uShellUtils, uProgramCache,
  uTheme, uWeather, uPaths, uIconOverride;

type
  TTileEvent = procedure(Sender: TObject; ATile: TTileData) of object;
  TTileMenuEvent = procedure(Sender: TObject; ATile: TTileData; const AScreenPt: TPoint) of object;
  TGridMenuEvent = procedure(Sender: TObject; const AScreenPt: TPoint) of object;

  // Occupancy map: rows x columns; rows grow as needed.
  // Карта занятости: строки x столбцы; строки добавляются по необходимости.
  TOccupancy = array of array of Boolean;

  TTileGrid = class(TCustomControl)
  private
    FStore: TTileStore;
    FCols: Integer;
    FRects: TArray<TRect>;
    FContentHeight: Integer;
    FScroll: Integer;
    // Fast wheel scrolling with a short inertial coast / Быстрая прокрутка с коротким докручиванием
    FScrollF: Double;
    FScrollVel: Double;
    FScrollTick: Cardinal;
    FScrollTimer: TTimer;
    // High-resolution system timer is active while scrolling / Системный таймер повышенной точности
    FAnimating: Boolean;
    FHot: Integer;
    FDown: Integer;
    FDragging: Boolean;
    // Target cell while dragging / Целевая ячейка при перетаскивании
    FDropCol, FDropRow: Integer;
    FDownPt: TPoint;
    FOnLaunch: TTileEvent;
    FOnMenu: TTileMenuEvent;
    FOnGridMenu: TGridMenuEvent;
    function Cell: Integer;
    function Gap: Integer;
    function Pitch: Integer;
    function TileExtent(ATile: TTileData): Integer;
    function CellRect(ACol, ARow, AW: Integer): TRect;
    function IsFree(const AOcc: TOccupancy; ACol, ARow, AW: Integer): Boolean;
    procedure EnsureRows(var AOcc: TOccupancy; ARow: Integer);
    procedure Take(var AOcc: TOccupancy; ACol, ARow, AW: Integer);
    function FindSpot(const AOcc: TOccupancy; AW, AStartRow, AStartCol: Integer): TPoint;
    function DropTarget(X, Y: Integer): TPoint;
    procedure LayoutTiles(AMoved: Integer; AMovedCol, AMovedRow: Integer);
    procedure SetColumns(AValue: Integer);
    function HitTest(X, Y: Integer): Integer;
    procedure SetScroll(AValue: Integer);
    function MaxScroll: Integer;
    procedure StartAnimating;
    procedure StopAnimating;
    procedure ScrollTimerTimer(Sender: TObject);
    procedure CMMouseLeave(var Msg: TMessage); message CM_MOUSELEAVE;
    procedure WMEraseBkgnd(var Msg: TMessage); message WM_ERASEBKGND;
  protected
    procedure Paint; override;
    procedure Resize; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    function DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    class function CellSize: Integer;
    class function GapSize: Integer;
    class function WidthForColumns(ACols: Integer): Integer;
    class function PreferredWidth: Integer;
    procedure Relayout;
    procedure ScrollToTop;
    // Place a tile at a fixed grid position (avoids occupied tiles)
    // Поставить плитку в фиксированную позицию сетки (обходит занятые плитки)
    procedure MoveTileTo(AIndex, ACol, ARow: Integer);
    procedure PlaceTile(ATile: TTileData; ACol, ARow: Integer);
    // Columns occupied by the current tile positions (for the minimum width)
    // Столбцы, занятые текущими позициями плиток (для минимальной ширины)
    function RequiredColumns: Integer;
    property Store: TTileStore read FStore write FStore;
    property Columns: Integer read FCols write SetColumns;
    property OnLaunch: TTileEvent read FOnLaunch write FOnLaunch;
    property OnTileMenu: TTileMenuEvent read FOnMenu write FOnMenu;
    // Right click on the free area between tiles
    // Правый клик по свободной области между плитками
    property OnGridMenu: TGridMenuEvent read FOnGridMenu write FOnGridMenu;
  end;

implementation

const
  DEFAULT_COLS = 4;

// Rounded tile background (GDI+ for smooth corners); ABorder = AFill -> no outline.
// Скруглённый фон плитки (GDI+ для гладких углов); ABorder = AFill -> без рамки.
function VclColorToArgb(AColor: TColor): ARGB;
var
  Rgb: LongInt;
begin
  Rgb := ColorToRGB(AColor);
  Result := MakeColor(255, GetRValue(Rgb), GetGValue(Rgb), GetBValue(Rgb));
end;

function RoundRectPath(X, Y, W, H, Rad: Single): TGPGraphicsPath;
var
  D: Single;
begin
  if Rad * 2 > W then Rad := W / 2;
  if Rad * 2 > H then Rad := H / 2;
  if Rad < 0 then Rad := 0;
  D := Rad * 2;
  Result := TGPGraphicsPath.Create;
  Result.AddArc(X, Y, D, D, 180, 90);
  Result.AddArc(X + W - D, Y, D, D, 270, 90);
  Result.AddArc(X + W - D, Y + H - D, D, D, 0, 90);
  Result.AddArc(X, Y + H - D, D, D, 90, 90);
  Result.CloseFigure;
end;

procedure FillRoundedTile(DC: HDC; const R: TRect; ARadius: Integer;
  AFill, ABorder: TColor);
var
  G: TGPGraphics;
  Path: TGPGraphicsPath;
  Brush: TGPSolidBrush;
  Pen: TGPPen;
  W, H: Single;
begin
  W := R.Right - R.Left;
  H := R.Bottom - R.Top;
  if (W <= 0) or (H <= 0) then Exit;
  G := TGPGraphics.Create(DC);
  try
    G.SetSmoothingMode(SmoothingModeAntiAlias);
    // GDI+ pixel centers are at +0.5 from the GDI pixel grid: shift the fill
    // outline by -0.5 so straight edges cover whole pixels, and center the 1 px
    // outline on the outer pixel row/column so it stays crisp (corners stay AA).
    // Центры пикселей GDI+ смещены на +0.5 от сетки GDI: сдвигаем контур
    // заливки на -0.5, чтобы прямые края покрывали целые пиксели, а рамку 1 px
    // центрируем по крайним пикселям — она чёткая, углы сглажены антиалиасом.
    Path := RoundRectPath(R.Left - 0.5, R.Top - 0.5, W, H, ARadius);
    try
      Brush := TGPSolidBrush.Create(VclColorToArgb(AFill));
      try
        G.FillPath(Brush, Path);
      finally
        Brush.Free;
      end;
      if ABorder <> AFill then
      begin
        Path.Free;
        Path := RoundRectPath(R.Left, R.Top, W - 1, H - 1, ARadius - 0.5);
        Pen := TGPPen.Create(VclColorToArgb(ABorder), 1);
        try
          G.DrawPath(Pen, Path);
        finally
          Pen.Free;
        end;
      end;
    finally
      Path.Free;
    end;
    G.Flush;
  finally
    G.Free;
  end;
end;

// Draw the external PNG (already scaled) in the same box as the system icon.
// Рисует внешний PNG (уже уменьшенный) в той же области, что и системный.
procedure DrawTilePng(ACanvas: TCanvas; APng: TPngImage; const ARect: TRect);
var
  Sz, X, Y: Integer;
begin
  Sz := APng.Width;
  X := ARect.Left + (ARect.Right - ARect.Left - Sz) div 2;
  Y := ARect.Top + (ARect.Bottom - ARect.Top - Sz) div 2;
  APng.Draw(ACanvas, Rect(X, Y, X + Sz, Y + Sz));
end;

// Large "Weather" tile: icon and temperature centered, city at the bottom.
// Большая плитка «Погода»: значок и температура по центру, город внизу.
procedure DrawWeatherTile(ACanvas: TCanvas; const R: TRect; ATile: TTileData);
var
  Info: TWeatherInfo;
  IconRect: TRect;
  IW, CW, CH, TempTop, TempH: Integer;
  City, Tmp: string;
begin
  Info := GetCachedWeather;
  CW := R.Right - R.Left;
  CH := R.Bottom - R.Top;
  IW := (CH * 46) div 100;
  if IW < 24 then IW := 24;
  IconRect := Rect(R.Left + (CW - IW) div 2, R.Top + S(4),
    R.Left + (CW - IW) div 2 + IW, R.Top + S(4) + IW);
  DrawWeatherIcon(ACanvas, IconRect, CurrentWeatherKind);

  ACanvas.Brush.Style := bsClear;
  ACanvas.Font.Name := 'Segoe UI';
  ACanvas.Font.Style := [fsBold];
  ACanvas.Font.Size := 16;
  ACanvas.Font.Color := ColRightText;
  if Info.Valid then
    Tmp := WeatherTempText(Info.Temperature)
  else
    Tmp := '--';
  TempTop := IconRect.Bottom + S(2);
  TempH := S(24);
  DrawLabel(ACanvas, Tmp,
    Rect(R.Left + S(2), TempTop, R.Right - S(2), TempTop + TempH),
    DT_CENTER or DT_VCENTER or DT_SINGLELINE or DT_END_ELLIPSIS);

  if Info.Valid and (Info.City <> '') then City := Info.City
  else City := ATile.DisplayCaption;
  ACanvas.Font.Style := [];
  ACanvas.Font.Size := 8;
  DrawLabel(ACanvas, City,
    Rect(R.Left + S(4), R.Bottom - S(20), R.Right - S(4), R.Bottom - S(3)),
    DT_CENTER or DT_VCENTER or DT_SINGLELINE or DT_END_ELLIPSIS);
  ACanvas.Brush.Style := bsSolid;
end;

// Small "Weather" tile: only the temperature is shown, the icon is not drawn.
// The font is reduced until the value fits the tile ("73°F" in Fahrenheit).
// Маленькая плитка «Погода»: показывается только температура, значок не рисуется.
// Шрифт уменьшается, пока значение не поместится в плитку («73°F» для Фаренгейта).
procedure DrawWeatherSmall(ACanvas: TCanvas; const R: TRect);
var
  Info: TWeatherInfo;
  Txt: string;
  W, H, Fs: Integer;
begin
  Info := GetCachedWeather;
  if Info.Valid then Txt := WeatherTempText(Info.Temperature, True) else Txt := '--';
  W := R.Right - R.Left;
  H := R.Bottom - R.Top;
  ACanvas.Brush.Style := bsClear;
  ACanvas.Font.Name := 'Segoe UI';
  ACanvas.Font.Style := [fsBold];
  ACanvas.Font.Color := ColRightText;
  Fs := (H * 36) div 100;
  if Fs < 8 then Fs := 8;
  ACanvas.Font.Size := Fs;
  while (Fs > 8) and (ACanvas.TextWidth(Txt) > W - S(6)) do
  begin
    Dec(Fs);
    ACanvas.Font.Size := Fs;
  end;
  DrawLabel(ACanvas, Txt, R, DT_CENTER or DT_VCENTER or DT_SINGLELINE);
  ACanvas.Brush.Style := bsSolid;
end;

constructor TTileGrid.Create(AOwner: TComponent);
begin
  inherited;
  ControlStyle := ControlStyle + [csOpaque];
  DoubleBuffered := True;
  FCols := DEFAULT_COLS;
  FHot := -1;
  FDown := -1;
  FScrollTimer := TTimer.Create(Self);
  FScrollTimer.Interval := 15;
  FScrollTimer.Enabled := False;
  FScrollTimer.OnTimer := ScrollTimerTimer;
end;

destructor TTileGrid.Destroy;
begin
  StopAnimating;
  inherited;
end;

class function TTileGrid.CellSize: Integer;
begin
  Result := S(46);   // 2 cells + gap (8) = 100 px = large tile / 2 ячейки + зазор (8) = 100 px = большая плитка
end;

class function TTileGrid.GapSize: Integer;
begin
  Result := S(8);
end;

class function TTileGrid.WidthForColumns(ACols: Integer): Integer;
begin
  Result := ACols * CellSize + (ACols - 1) * GapSize;
end;

function TTileGrid.Cell: Integer;
begin
  Result := CellSize;
end;

function TTileGrid.Gap: Integer;
begin
  Result := GapSize;
end;

function TTileGrid.Pitch: Integer;
begin
  Result := Cell + Gap;
end;

class function TTileGrid.PreferredWidth: Integer;
begin
  Result := WidthForColumns(DEFAULT_COLS);   // = 2 large tiles + gap / 2 большие плитки + зазор
end;

function TTileGrid.TileExtent(ATile: TTileData): Integer;
begin
  if (ATile <> nil) and (ATile.Size = tsLarge) then Result := 2 else Result := 1;
end;

function TTileGrid.CellRect(ACol, ARow, AW: Integer): TRect;
var
  P: Integer;
begin
  P := Pitch;
  Result := Rect(ACol * P, ARow * P,
    ACol * P + AW * Cell + (AW - 1) * Gap,
    ARow * P + AW * Cell + (AW - 1) * Gap);
end;

procedure TTileGrid.SetColumns(AValue: Integer);
begin
  if AValue < 2 then AValue := 2;
  if AValue = FCols then Exit;
  FCols := AValue;
  Relayout;
end;

procedure TTileGrid.CMMouseLeave(var Msg: TMessage);
begin
  if (FHot <> -1) and not FDragging then
  begin
    FHot := -1;
    Invalidate;
  end;
end;

procedure TTileGrid.WMEraseBkgnd(var Msg: TMessage);
begin
  Msg.Result := 1;
end;

function TTileGrid.IsFree(const AOcc: TOccupancy; ACol, ARow, AW: Integer): Boolean;
var
  DR, DC, R: Integer;
begin
  Result := False;
  if (ACol < 0) or (ARow < 0) or (ACol + AW > FCols) then Exit;
  for DR := 0 to AW - 1 do
  begin
    R := ARow + DR;
    // Missing rows are free / Отсутствующие строки свободны
    if R >= Length(AOcc) then Continue;
    for DC := 0 to AW - 1 do
      if (ACol + DC < Length(AOcc[R])) and AOcc[R][ACol + DC] then Exit;
  end;
  Result := True;
end;

procedure TTileGrid.EnsureRows(var AOcc: TOccupancy; ARow: Integer);
var
  I: Integer;
begin
  if ARow < Length(AOcc) then Exit;
  I := Length(AOcc);
  SetLength(AOcc, ARow + 1);
  while I <= ARow do
  begin
    SetLength(AOcc[I], FCols);
    Inc(I);
  end;
end;

procedure TTileGrid.Take(var AOcc: TOccupancy; ACol, ARow, AW: Integer);
var
  R, C: Integer;
begin
  EnsureRows(AOcc, ARow + AW - 1);
  for R := ARow to ARow + AW - 1 do
    for C := ACol to ACol + AW - 1 do
      AOcc[R][C] := True;
end;

// First to the right in the row from AStartCol, then in the rows below
// (each from the left). Always returns a free position.
// Сначала вправо в строке от AStartCol, затем в строках ниже
// (каждый раз слева). Всегда возвращает свободную позицию.
function TTileGrid.FindSpot(const AOcc: TOccupancy; AW, AStartRow, AStartCol: Integer): TPoint;
var
  R, C: Integer;
begin
  if AW < 1 then AW := 1;
  if AW > FCols then AW := FCols;
  if AStartRow < 0 then AStartRow := 0;
  if AStartCol < 0 then AStartCol := 0;
  C := AStartCol;
  if C > FCols - AW then C := FCols - AW;
  R := AStartRow;
  while True do
  begin
    while C <= FCols - AW do
    begin
      if IsFree(AOcc, C, R, AW) then Exit(Point(C, R));
      Inc(C);
    end;
    Inc(R);
    C := 0;
  end;
end;

function TTileGrid.DropTarget(X, Y: Integer): TPoint;
var
  W, C, R: Integer;
begin
  C := X div Pitch;
  R := (Y + FScroll) div Pitch;
  W := 1;
  if (FDown >= 0) and (FDown < FStore.Items.Count) then
    W := TileExtent(FStore.Items[FDown]);
  if W > FCols then W := FCols;
  if C > FCols - W then C := FCols - W;
  if C < 0 then C := 0;
  if R < 0 then R := 0;
  Result := Point(C, R);
end;

// Rebuilds the grid positions and rectangles. If AMoved >= 0, this tile is placed
// first at (AMovedCol, AMovedRow); all others keep their positions but move right
// (otherwise down) if they would be covered by it.
// Заново строит позиции в сетке и прямоугольники. Если AMoved >= 0, эта плитка
// ставится первой в (AMovedCol, AMovedRow); остальные сохраняют позиции, но
// сдвигаются вправо (иначе вниз), если оказались бы перекрыты.
procedure TTileGrid.LayoutTiles(AMoved: Integer; AMovedCol, AMovedRow: Integer);
var
  Occ: TOccupancy;
  I, W, C, R, MaxRow: Integer;
  T: TTileData;
  P: TPoint;
  Changed: Boolean;
begin
  SetLength(FRects, 0);
  FContentHeight := 0;
  if (FStore = nil) or (FCols < 1) then Exit;
  SetLength(FRects, FStore.Items.Count);
  SetLength(Occ, 0);
  MaxRow := 0;
  Changed := False;

  if (AMoved >= 0) and (AMoved < FStore.Items.Count) then
  begin
    T := FStore.Items[AMoved];
    W := TileExtent(T);
    if W > FCols then W := FCols;
    C := AMovedCol;
    if C < 0 then C := 0;
    if C > FCols - W then C := FCols - W;
    R := AMovedRow;
    if R < 0 then R := 0;
    if (T.Col <> C) or (T.Row <> R) then Changed := True;
    T.Col := C;
    T.Row := R;
    Take(Occ, C, R, W);
    FRects[AMoved] := CellRect(C, R, W);
    if R + W > MaxRow then MaxRow := R + W;
  end;

  for I := 0 to FStore.Items.Count - 1 do
  begin
    if I = AMoved then Continue;
    T := FStore.Items[I];
    W := TileExtent(T);
    if W > FCols then W := FCols;
    if (T.Col >= 0) and (T.Row >= 0) then
    begin
      C := T.Col;
      R := T.Row;
      if C > FCols - W then C := FCols - W;
      if C < 0 then C := 0;
      if R < 0 then R := 0;
      if not IsFree(Occ, C, R, W) then
      begin
        // Occupied: to the right in the same row, otherwise into the rows below
        // Занято: вправо в той же строке, иначе в строки ниже
        P := FindSpot(Occ, W, R, C);
        C := P.X;
        R := P.Y;
      end;
    end
    else
    begin
      // No position yet (old tiles.json / new tile): first free cell
      // Позиции ещё нет (старый tiles.json / новая плитка): первая свободная ячейка
      P := FindSpot(Occ, W, 0, 0);
      C := P.X;
      R := P.Y;
    end;
    if (T.Col <> C) or (T.Row <> R) then Changed := True;
    T.Col := C;
    T.Row := R;
    Take(Occ, C, R, W);
    FRects[I] := CellRect(C, R, W);
    if R + W > MaxRow then MaxRow := R + W;
  end;

  if MaxRow > 0 then FContentHeight := MaxRow * Pitch - Gap;
  SetScroll(FScroll);
  Invalidate;
  // Persist changed (also newly assigned) positions
  // Сохранить изменённые (в том числе новые) позиции
  if Changed then FStore.Save;
end;

procedure TTileGrid.Relayout;
begin
  LayoutTiles(-1, 0, 0);
end;

procedure TTileGrid.MoveTileTo(AIndex, ACol, ARow: Integer);
var
  T: TTileData;
  W: Integer;
begin
  if (FStore = nil) or (AIndex < 0) or (AIndex >= FStore.Items.Count) then Exit;
  T := FStore.Items[AIndex];
  W := TileExtent(T);
  if W > FCols then W := FCols;
  if ACol < 0 then ACol := 0;
  if ACol > FCols - W then ACol := FCols - W;
  if ARow < 0 then ARow := 0;
  LayoutTiles(AIndex, ACol, ARow);
end;

procedure TTileGrid.PlaceTile(ATile: TTileData; ACol, ARow: Integer);
begin
  if (FStore = nil) or (ATile = nil) then Exit;
  MoveTileTo(FStore.Items.IndexOf(ATile), ACol, ARow);
end;

function TTileGrid.RequiredColumns: Integer;
var
  I, W: Integer;
  T: TTileData;
begin
  Result := DEFAULT_COLS;
  if FStore = nil then Exit;
  for I := 0 to FStore.Items.Count - 1 do
  begin
    T := FStore.Items[I];
    if (T.Col >= 0) and (T.Row >= 0) then
    begin
      W := TileExtent(T);
      if T.Col + W > Result then Result := T.Col + W;
    end;
  end;
end;

procedure TTileGrid.ScrollToTop;
begin
  SetScroll(0);
  FHot := -1;
  Invalidate;
end;

procedure TTileGrid.Resize;
begin
  inherited;
  SetScroll(FScroll);
end;

function TTileGrid.MaxScroll: Integer;
begin
  Result := FContentHeight - ClientHeight;
  if Result < 0 then Result := 0;
end;

// Immediate scroll (layout, resize, jump to top). Stops the running animation.
// Немедленная прокрутка (компоновка, изменение размера, переход вверх).
// Останавливает текущую анимацию.
procedure TTileGrid.SetScroll(AValue: Integer);
var
  MaxS: Integer;
begin
  MaxS := MaxScroll;
  if AValue > MaxS then AValue := MaxS;
  if AValue < 0 then AValue := 0;
  FScrollTimer.Enabled := False;
  StopAnimating;
  FScrollVel := 0;
  FScrollF := AValue;
  if AValue <> FScroll then
  begin
    FScroll := AValue;
    Invalidate;
  end;
end;

// While scrolling, raise the system timer resolution: otherwise a 15 ms timer
// can be delayed/coalesced and the movement visibly stutters.
// Во время прокрутки повышается точность системного таймера: иначе таймер 15 мс
// может задерживаться/объединяться, и движение заметно дёргается.
procedure TTileGrid.StartAnimating;
begin
  if FAnimating then Exit;
  FAnimating := True;
  timeBeginPeriod(1);
end;

procedure TTileGrid.StopAnimating;
begin
  if not FAnimating then Exit;
  FAnimating := False;
  timeEndPeriod(1);
end;

// Velocity-based scrolling: a wheel notch adds an impulse, then the speed decays
// exponentially (short coast). The total distance of one notch is about two rows.
// Прокрутка по скорости: щелчок колеса добавляет импульс, затем скорость
// экспоненциально затухает (короткое докручивание). Один щелчок — около двух строк.
procedure TTileGrid.ScrollTimerTimer(Sender: TObject);
const
  DECAY_MS = 90;
  EPS = 0.01;
var
  Tick, Dt, MaxS, NewScroll: Integer;
begin
  Tick := Integer(GetTickCount);
  Dt := Tick - Integer(FScrollTick);
  FScrollTick := Cardinal(Tick);
  if Dt <= 0 then Exit;
  if Dt > 40 then Dt := 40;              // after a stall do not jump / после паузы не прыгать
  FScrollF := FScrollF + FScrollVel * Dt;
  FScrollVel := FScrollVel * Exp(-Dt / DECAY_MS);
  MaxS := MaxScroll;
  if FScrollF <= 0 then
  begin
    FScrollF := 0;
    FScrollVel := 0;
  end
  else if FScrollF >= MaxS then
  begin
    FScrollF := MaxS;
    FScrollVel := 0;
  end;
  if Abs(FScrollVel) < EPS then
  begin
    FScrollVel := 0;
    FScrollF := Round(FScrollF);
    FScrollTimer.Enabled := False;
    StopAnimating;
  end;
  NewScroll := Round(FScrollF);
  if NewScroll <> FScroll then
  begin
    FScroll := NewScroll;
    Invalidate;
    Update;                              // paint every frame / рисовать каждый кадр
  end;
end;

function TTileGrid.HitTest(X, Y: Integer): Integer;
var
  I: Integer;
  P: TPoint;
begin
  P := Point(X, Y + FScroll);
  for I := 0 to High(FRects) do
    // The tile hidden at the very top must not react either.
    // Скрытая в самом верху плитка тоже не должна реагировать.
    if (FScroll = 0) and (FRects[I].Bottom > ClientHeight) then Continue
    else if PtInRect(FRects[I], P) then Exit(I);
  Result := -1;
end;

procedure TTileGrid.Paint;
var
  I, KindIcon, Sz, W: Integer;
  R, TR: TRect;
  T: TTileData;
  Png: TPngImage;
  Bg, Bd: TColor;
begin
  Canvas.Brush.Color := ColRightBg;
  Canvas.FillRect(ClientRect);
  if FStore = nil then Exit;
  for I := 0 to High(FRects) do
  begin
    R := FRects[I];
    OffsetRect(R, 0, -FScroll);
    if (R.Bottom < 0) or (R.Top > ClientHeight) then Continue;
    // At the top do not show a tile cut off at the bottom; it appears as soon
    // as the pane is scrolled.
    // В самом верху не показывать обрезанную снизу плитку; она появляется,
    // как только панель прокручена.
    if (FScroll = 0) and (R.Bottom > ClientHeight) then Continue;
    T := FStore.Items[I];
    // Normal: background #4c4d4e without border; selected: #5f5f5f with border #acacac
    // Обычно: фон #4c4d4e без рамки; выбрано: #5f5f5f с рамкой #acacac
    if (I = FHot) and not FDragging then
    begin
      Bg := ColTileHot;
      Bd := ColTileHotBorder;
    end
    else
    begin
      Bg := ColTile;
      Bd := ColTile;
    end;
    if AppSettings.RoundTiles then
      FillRoundedTile(Canvas.Handle, R, S(8), Bg, Bd)
    else
    begin
      Canvas.Brush.Color := Bg;
      Canvas.Pen.Color := Bd;
      Canvas.Rectangle(R);
    end;

    if SameText(T.Target, WEATHER_TARGET) then
    begin
      if T.Size = tsLarge then
        DrawWeatherTile(Canvas, R, T)
      else
        DrawWeatherSmall(Canvas, R);
    end
    else
    begin
      if T.IconIndex < 0 then T.IconIndex := CachedIconIndex(T.Target);
      if T.Size = tsLarge then KindIcon := SHIL_EXTRALARGE else KindIcon := SHIL_LARGE;
      Png := IconOverrideScaledFor(T.Target, T.DisplayCaption, T.Key,
        SysIconSize(KindIcon));
      if Png <> nil then
        DrawTilePng(Canvas, Png, R)
      else
      begin
        Sz := SysIconSize(KindIcon);
        // Icon centered in the tile (horizontally and vertically)
        // Значок по центру плитки (по горизонтали и вертикали)
        DrawSysIcon(Canvas.Handle, KindIcon, T.IconIndex,
          R.Left + (R.Right - R.Left - Sz) div 2, R.Top + (R.Bottom - R.Top - Sz) div 2);
      end;

      if T.Size = tsLarge then
      begin
        Canvas.Font.Name := 'Segoe UI';
        Canvas.Font.Size := 8;
        Canvas.Font.Color := ColRightText;
        TR := Rect(R.Left + S(4), R.Bottom - S(20), R.Right - S(4), R.Bottom - S(3));
        DrawLabel(Canvas, T.DisplayCaption, TR, DT_CENTER or DT_VCENTER or DT_SINGLELINE or DT_END_ELLIPSIS);
      end;
    end;
  end;

  // While dragging: preview of the target cell (snapping)
  // При перетаскивании: предпросмотр целевой ячейки (с привязкой)
  if FDragging and (FDown >= 0) and (FDown < FStore.Items.Count) then
  begin
    T := FStore.Items[FDown];
    W := TileExtent(T);
    R := CellRect(FDropCol, FDropRow, W);
    OffsetRect(R, 0, -FScroll);
    if AppSettings.RoundTiles then
      FillRoundedTile(Canvas.Handle, R, S(8), ColTileHot, ColTileHotBorder)
    else
    begin
      Canvas.Brush.Color := ColTileHot;
      Canvas.Pen.Color := ColTileHotBorder;
      Canvas.Rectangle(R);
    end;
    if SameText(T.Target, WEATHER_TARGET) then
    begin
      if T.Size = tsLarge then
      begin
        Sz := SysIconSize(SHIL_LARGE);
        DrawWeatherIcon(Canvas,
          Rect(R.Left + (R.Right - R.Left - Sz) div 2,
            R.Top + (R.Bottom - R.Top - Sz) div 2,
            R.Left + (R.Right - R.Left - Sz) div 2 + Sz,
            R.Top + (R.Bottom - R.Top - Sz) div 2 + Sz),
          CurrentWeatherKind);
      end
      else
        DrawWeatherSmall(Canvas, R);
    end
    else
    begin
      if T.IconIndex < 0 then T.IconIndex := CachedIconIndex(T.Target);
      if T.Size = tsLarge then KindIcon := SHIL_EXTRALARGE else KindIcon := SHIL_LARGE;
      Png := IconOverrideScaledFor(T.Target, T.DisplayCaption, T.Key,
        SysIconSize(KindIcon));
      if Png <> nil then
        DrawTilePng(Canvas, Png, R)
      else
      begin
        Sz := SysIconSize(KindIcon);
        DrawSysIcon(Canvas.Handle, KindIcon, T.IconIndex,
          R.Left + (R.Right - R.Left - Sz) div 2, R.Top + (R.Bottom - R.Top - Sz) div 2);
      end;
    end;
  end;
end;

procedure TTileGrid.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited;
  FDown := HitTest(X, Y);
  FDownPt := Point(X, Y);
  FDragging := False;
  if FDown >= 0 then
  begin
    FDropCol := FStore.Items[FDown].Col;
    FDropRow := FStore.Items[FDown].Row;
  end;
  if (Button = mbRight) and (FDown >= 0) and Assigned(FOnMenu) then
  begin
    FOnMenu(Self, FStore.Items[FDown], ClientToScreen(Point(X, Y)));
    FDown := -1;
  end
  else if (Button = mbRight) and (FDown < 0) and Assigned(FOnGridMenu) then
    FOnGridMenu(Self, ClientToScreen(Point(X, Y)));
end;

procedure TTileGrid.MouseMove(Shift: TShiftState; X, Y: Integer);
var
  H: Integer;
  P: TPoint;
begin
  inherited;
  H := HitTest(X, Y);
  if (FDown >= 0) and (ssLeft in Shift) then
  begin
    if (not FDragging) and ((Abs(X - FDownPt.X) > 6) or (Abs(Y - FDownPt.Y) > 6)) then
    begin
      FDragging := True;
      MouseCapture := True;
      Cursor := crDrag;
    end;
    if FDragging then
    begin
      P := DropTarget(X, Y);
      if (P.X <> FDropCol) or (P.Y <> FDropRow) then
      begin
        FDropCol := P.X;
        FDropRow := P.Y;
        Invalidate;
      end;
    end;
  end
  else if H <> FHot then
  begin
    FHot := H;
    if H >= 0 then Hint := FStore.Items[H].DisplayCaption else Hint := '';
    ShowHint := True;
    Application.CancelHint;
    Invalidate;
  end;
end;

procedure TTileGrid.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  H: Integer;
begin
  inherited;
  if Button <> mbLeft then Exit;
  H := HitTest(X, Y);
  if FDragging then
  begin
    MouseCapture := False;
    Cursor := crDefault;
    FDragging := False;
    // Drop at the preview cell (also in a free area)
    // Сбросить в ячейку предпросмотра (в том числе на свободном месте)
    if FDown >= 0 then MoveTileTo(FDown, FDropCol, FDropRow);
    FHot := HitTest(X, Y);
  end
  else if (FDown >= 0) and (H = FDown) and Assigned(FOnLaunch) then
    FOnLaunch(Self, FStore.Items[FDown]);
  FDown := -1;
  Invalidate;
end;

function TTileGrid.DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean;
const
  DECAY_MS = 90;
  MAX_VEL = 3.0;                        // px per ms / пикселей за мс
  ROWS_PER_NOTCH = 2;
var
  Notches, Step: Double;
begin
  if FDragging then Exit(False);
  if (WheelDelta = 0) or (MaxScroll <= 0) then Exit(True);
  // Smooth scrolling can be turned off in the settings: then one notch moves
  // exactly one row without any coasting.
  // Плавную прокрутку можно отключить в настройках: тогда один щелчок
  // сдвигает ровно на одну строку без докручивания.
  if not AppSettings.SmoothScroll then
  begin
    SetScroll(FScroll - MulDiv(WheelDelta, Pitch, 120));
    Exit(True);
  end;
  if not FScrollTimer.Enabled then
  begin
    FScrollF := FScroll;
    FScrollTick := GetTickCount;
  end;
  Notches := WheelDelta / 120;
  Step := Pitch * ROWS_PER_NOTCH;
  // Positive WheelDelta = up, FScroll grows downwards
  // Положительный WheelDelta = вверх, FScroll растёт вниз
  FScrollVel := FScrollVel - Notches * (Step / DECAY_MS);
  if FScrollVel > MAX_VEL then FScrollVel := MAX_VEL;
  if FScrollVel < -MAX_VEL then FScrollVel := -MAX_VEL;
  StartAnimating;
  FScrollTimer.Enabled := True;
  Result := True;
end;

end.
