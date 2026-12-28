unit uProgramList;

// Left list of the Start menu. Three modes:
// plmFrequent  frequently used programs (large rows, 32 px icons)
// plmAll       "All Programs": tree with inline expand/collapse (16 px icons)
// plmSearch    search results
// Only visible rows are drawn; icons are resolved while painting
// (CachedIconIndex, usually already warmed by the background thread).
// Левая список меню «Пуск». Три режима:
// plmFrequent  часто используемые программы (крупные строки, значки 32 px)
// plmAll       «Все программы»: дерево с раскрытием/сворачиванием (значки 16 px)
// plmSearch    результаты поиска
// Рисуется только видимое; значки разрешаются во время отрисовки
// (CachedIconIndex, обычно уже прогрет фоновым потоком).

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Classes, System.Types,
  System.Generics.Collections, Vcl.Graphics, Vcl.Controls, Vcl.Imaging.pngimage,
  uSettings, uProgramCache, uShellUtils, uTheme, uWeather, uIconOverride;

type
  TListMode = (plmFrequent, plmAll, plmSearch);

  TListRow = record
    Node: TAppNode;
    Depth: Integer;
  end;

  TNodeEvent = procedure(Sender: TObject; ANode: TAppNode) of object;
  TNodeMenuEvent = procedure(Sender: TObject; ANode: TAppNode; const AScreenPt: TPoint) of object;

  TProgramList = class(TCustomControl)
  private
    FMode: TListMode;
    FRows: TList<TListRow>;
    FExpanded: TDictionary<string, Boolean>;
    FSel: Integer;
    // Selection comes from the mouse (hover), not from the keyboard
    // Выбор сделан мышью (наведение), а не клавиатурой
    FSelByMouse: Boolean;
    FScroll: Integer;
    // Drawn scrollbar thumb / Нарисованный бегунок полосы прокрутки
    FThumbRect: TRect;
    // Thumb is being dragged / Бегунок сейчас перетаскивается
    FDragThumb: Boolean;
    // Mouse offset inside the thumb while dragging
    // Смещение мыши внутри бегунка при перетаскивании
    FDragGrab: Integer;
    FTree: TAppNode;
    FPinnedCount: Integer;
    FOnActivate: TNodeEvent;
    FOnMenu: TNodeMenuEvent;
    function RowHeight: Integer;
    function IconKind: Integer;
    function ContentHeight: Integer;
    function BarNeeded: Boolean;
    function BarWidth: Integer;
    function HitTest(Y: Integer): Integer;
    procedure SetScroll(AValue: Integer);
    procedure UpdateScrollBar;
    procedure UpdateThumbRect;
    function ScrollFromThumbY(AY: Integer): Integer;
    procedure PaintScrollBar;
    procedure SetSel(AValue: Integer);
    procedure AddTree(ANode: TAppNode; ADepth: Integer);
    procedure Activate(AIndex: Integer);
    procedure CMMouseLeave(var Msg: TMessage); message CM_MOUSELEAVE;
    procedure WMEraseBkgnd(var Msg: TMessage); message WM_ERASEBKGND;
  protected
    procedure CreateWnd; override;
    procedure Paint; override;
    procedure Resize; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    function DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    class function FrequentRowHeight: Integer;
    // APinnedCount: the first n entries are pinned (separator line after them)
    // APinnedCount: первые n записей закреплены (после них разделительная линия)
    procedure ShowFlat(AMode: TListMode; AItems: TList<TAppNode>; APinnedCount: Integer = 0);
    // All Programs / Все программы
    procedure ShowTree(ARoot: TAppNode);
    procedure ResetView;
    // Expand/collapse folder (All Programs)
    // Раскрыть/свернуть папку (Все программы)
    procedure ToggleFolder(ANode: TAppNode);
    // Scroll the contents of an opened folder into view
    // Прокрутить содержимое открытой папки в видимую область
    procedure RevealFolder(ANode: TAppNode);
    procedure MoveSel(ADelta: Integer);
    procedure ActivateSelected;
    // Keep the selection when a context menu opens (right click)
    // Оставить выбор при открытии контекстного меню (правый клик)
    procedure KeepSelection;
    // Clear the selection after closing the menu or clicking elsewhere
    // Сбросить выбор после закрытия меню или клика в другом месте
    procedure ClearSelection;
    function SelectedNode: TAppNode;
    property Mode: TListMode read FMode;
    property OnActivate: TNodeEvent read FOnActivate write FOnActivate;
    property OnItemMenu: TNodeMenuEvent read FOnMenu write FOnMenu;
  end;

implementation

constructor TProgramList.Create(AOwner: TComponent);
begin
  inherited;
  ControlStyle := ControlStyle + [csOpaque];
  DoubleBuffered := True;
  FRows := TList<TListRow>.Create;
  FExpanded := TDictionary<string, Boolean>.Create;
  FSel := -1;
end;

destructor TProgramList.Destroy;
begin
  FRows.Free;
  FExpanded.Free;
  inherited;
end;

procedure TProgramList.CreateWnd;
begin
  inherited;
  UpdateScrollBar;
end;

procedure TProgramList.WMEraseBkgnd(var Msg: TMessage);
begin
  Msg.Result := 1;
end;

procedure TProgramList.CMMouseLeave(var Msg: TMessage);
begin
  // Remove the hover highlight when the mouse leaves the list (keyboard selection stays)
  // Убрать подсветку наведения, когда мышь покидает список (выбор с клавиатуры сохраняется)
  if FSelByMouse and (FSel <> -1) then
  begin
    FSel := -1;
    Invalidate;
  end;
  FSelByMouse := False;
end;

function TProgramList.RowHeight: Integer;
begin
  if FMode = plmFrequent then Result := FrequentRowHeight else Result := S(26);
end;

class function TProgramList.FrequentRowHeight: Integer;
begin
  Result := S(42);
end;

function TProgramList.IconKind: Integer;
begin
  if FMode = plmFrequent then Result := SHIL_LARGE else Result := SHIL_SMALL;
end;

function TProgramList.ContentHeight: Integer;
begin
  Result := FRows.Count * RowHeight;
end;

procedure TProgramList.SetScroll(AValue: Integer);
var
  MaxS: Integer;
begin
  MaxS := ContentHeight - ClientHeight;
  if MaxS < 0 then MaxS := 0;
  if AValue > MaxS then AValue := MaxS;
  if AValue < 0 then AValue := 0;
  if AValue <> FScroll then
  begin
    FScroll := AValue;
    Invalidate;
  end;
  UpdateScrollBar;
end;

// The scrollbar is owner-drawn. There is no native WS_VSCROLL bar;
// UpdateScrollBar only recalculates the thumb and triggers a repaint.
// Полоса прокрутки рисуется самостоятельно. Нативной WS_VSCROLL нет;
// UpdateScrollBar лишь пересчитывает бегунок и вызывает перерисовку.
procedure TProgramList.UpdateScrollBar;
begin
  UpdateThumbRect;
  Invalidate;
end;

function TProgramList.BarNeeded: Boolean;
begin
  Result := ContentHeight > ClientHeight;
end;

// Width of the reserved strip on the right (DPI-scaled).
// Ширина зарезервированной полосы справа (масштабируется по DPI).
function TProgramList.BarWidth: Integer;
begin
  Result := S(12);
end;

// Calculate the thumb position and height from content and viewport.
// Вычислить положение и высоту бегунка по содержимому и видимой области.
procedure TProgramList.UpdateThumbRect;
var
  TrackTop, TrackH, ThumbH, MaxScroll: Integer;
begin
  FThumbRect := Rect(0, 0, 0, 0);
  if not BarNeeded then Exit;
  TrackTop := S(2);
  TrackH := ClientHeight - S(4);
  if TrackH <= 0 then Exit;
  MaxScroll := ContentHeight - ClientHeight;
  ThumbH := MulDiv(TrackH, ClientHeight, ContentHeight);
  if ThumbH < S(24) then ThumbH := S(24);
  if ThumbH > TrackH then ThumbH := TrackH;
  if MaxScroll > 0 then
    Inc(TrackTop, MulDiv(TrackH - ThumbH, FScroll, MaxScroll));
  FThumbRect := Rect(ClientWidth - BarWidth + S(2), TrackTop,
    ClientWidth - S(2), TrackTop + ThumbH);
end;

// Mouse position (Y) -> scroll position while the thumb is dragged.
// Позиция мыши (Y) -> позиция прокрутки при перетаскивании бегунка.
function TProgramList.ScrollFromThumbY(AY: Integer): Integer;
var
  TrackTop, TrackH, ThumbH, MaxScroll, T: Integer;
begin
  Result := 0;
  if not BarNeeded then Exit;
  TrackTop := S(2);
  TrackH := ClientHeight - S(4);
  MaxScroll := ContentHeight - ClientHeight;
  ThumbH := MulDiv(TrackH, ClientHeight, ContentHeight);
  if ThumbH < S(24) then ThumbH := S(24);
  if ThumbH > TrackH then ThumbH := TrackH;
  if TrackH - ThumbH <= 0 then Exit;
  T := AY - FDragGrab - TrackTop;
  if T < 0 then T := 0;
  if T > TrackH - ThumbH then T := TrackH - ThumbH;
  Result := MulDiv(T, MaxScroll, TrackH - ThumbH);
end;

// Draw the strip in the background color, then the thumb as a rectangle.
// Нарисовать полосу цветом фона, затем бегунок в виде прямоугольника.
procedure TProgramList.PaintScrollBar;
var
  Strip: TRect;
begin
  UpdateThumbRect;
  if not BarNeeded then Exit;
  Strip := Rect(ClientWidth - BarWidth, 0, ClientWidth, ClientHeight);
  Canvas.Brush.Color := ColScrollTrack;
  Canvas.Pen.Color := ColScrollTrack;
  Canvas.FillRect(Strip);
  if FThumbRect.Bottom > FThumbRect.Top then
  begin
    Canvas.Brush.Color := ColScrollThumb;
    Canvas.Pen.Color := ColScrollThumb;
    Canvas.Rectangle(FThumbRect);
  end;
end;

procedure TProgramList.SetSel(AValue: Integer);
begin
  if AValue >= FRows.Count then AValue := FRows.Count - 1;
  if AValue < -1 then AValue := -1;
  FSel := AValue;
  FSelByMouse := False;
  if FSel >= 0 then
  begin
    if FSel * RowHeight < FScroll then SetScroll(FSel * RowHeight)
    else if (FSel + 1) * RowHeight > FScroll + ClientHeight then
      SetScroll((FSel + 1) * RowHeight - ClientHeight);
  end;
  Invalidate;
end;

procedure TProgramList.Resize;
begin
  inherited;
  SetScroll(FScroll);
end;

procedure TProgramList.ShowFlat(AMode: TListMode; AItems: TList<TAppNode>; APinnedCount: Integer);
var
  Row: TListRow;
  N: TAppNode;
begin
  FMode := AMode;
  FPinnedCount := APinnedCount;
  FRows.Clear;
  for N in AItems do
  begin
    Row.Node := N;
    Row.Depth := 0;
    FRows.Add(Row);
  end;
  FScroll := 0;
  if (AMode = plmSearch) and (FRows.Count > 0) then FSel := 0 else FSel := -1;
  Invalidate;
  UpdateScrollBar;
end;

procedure TProgramList.AddTree(ANode: TAppNode; ADepth: Integer);
var
  N: TAppNode;
  Row: TListRow;
  Open: Boolean;
begin
  if ANode.Children = nil then Exit;
  for N in ANode.Children do
  begin
    Row.Node := N;
    Row.Depth := ADepth;
    FRows.Add(Row);
    if N.IsFolder and FExpanded.TryGetValue(LowerCase(N.Path), Open) and Open then
      AddTree(N, ADepth + 1);
  end;
end;

procedure TProgramList.ShowTree(ARoot: TAppNode);
begin
  FMode := plmAll;
  FPinnedCount := 0;
  FTree := ARoot;
  FRows.Clear;
  if ARoot <> nil then AddTree(ARoot, 0);
  SetScroll(FScroll);
  if FSel >= FRows.Count then FSel := -1;
  Invalidate;
end;

procedure TProgramList.ResetView;
begin
  FExpanded.Clear;
  FScroll := 0;
  FSel := -1;
  FSelByMouse := False;
end;

function TProgramList.HitTest(Y: Integer): Integer;
begin
  Result := (Y + FScroll) div RowHeight;
  if (Result < 0) or (Result >= FRows.Count) then Result := -1;
end;

procedure TProgramList.Paint;
var
  I, First, Last, Sz, IconIdx: Integer;
  R, TR: TRect;
  Row: TListRow;
  Txt: string;
  Png: TPngImage;
begin
  Canvas.Brush.Color := ColLeftBg;
  Canvas.FillRect(ClientRect);
  if FRows.Count > 0 then
  begin
    First := FScroll div RowHeight;
    Last := (FScroll + ClientHeight) div RowHeight;
    if Last >= FRows.Count then Last := FRows.Count - 1;
    Canvas.Font.Name := 'Segoe UI';
    if FMode = plmFrequent then Canvas.Font.Size := 10 else Canvas.Font.Size := 9;
    for I := First to Last do
    begin
      Row := FRows[I];
      R := Rect(0, I * RowHeight - FScroll, ClientWidth, (I + 1) * RowHeight - FScroll);
      if (FMode = plmFrequent) and (FPinnedCount > 0) and (I = FPinnedCount) then
      begin
        // Separator line below the pinned entries / Разделительная линия под закреплёнными
        Canvas.Pen.Color := ColSeparator;
        Canvas.MoveTo(R.Left + S(6), R.Top);
        Canvas.LineTo(R.Right - S(6), R.Top);
      end;
      if I = FSel then
      begin
        // Full-width selection: fill the whole row and draw only the top and
        // bottom border lines (no left/right borders).
        // Выделение на всю ширину: заливка всей строки и только верхняя и
        // нижняя линии рамки (без левой и правой).
        Canvas.Brush.Color := ColLeftHover;
        Canvas.FillRect(Rect(R.Left, R.Top, R.Right, R.Bottom));
        Canvas.Pen.Color := ColLeftHoverBorder;
        Canvas.MoveTo(R.Left, R.Top);
        Canvas.LineTo(R.Right, R.Top);
        Canvas.MoveTo(R.Left, R.Bottom - 1);
        Canvas.LineTo(R.Right, R.Bottom - 1);
      end;
      Sz := SysIconSize(IconKind);
      // Folders: icon of the directory / Папки: значок каталога
      // Weather: drawn icon instead of a shell icon
      // Погода: нарисованный значок вместо системного
      if SameText(Row.Node.Path, WEATHER_TARGET) then
        DrawWeatherIcon(Canvas,
          Rect(R.Left + S(6) + Row.Depth * S(14), R.Top + (RowHeight - Sz) div 2,
            R.Left + S(6) + Row.Depth * S(14) + Sz, R.Top + (RowHeight - Sz) div 2 + Sz),
          CurrentWeatherKind)
      else
      begin
        // External PNG from "Icons" if present / внешний PNG из "Icons", если есть
        Png := IconOverrideScaledFor(Row.Node.Path, Row.Node.Name, '', Sz);
        if Png <> nil then
          Png.Draw(Canvas,
            Rect(R.Left + S(6) + Row.Depth * S(14), R.Top + (RowHeight - Sz) div 2,
              R.Left + S(6) + Row.Depth * S(14) + Sz,
              R.Top + (RowHeight - Sz) div 2 + Sz))
        else
        begin
          if Row.Node.IconTarget <> '' then
            IconIdx := CachedIconIndex(Row.Node.IconTarget)
          else
            IconIdx := CachedIconIndex(Row.Node.Path);
          DrawSysIcon(Canvas.Handle, IconKind, IconIdx,
            R.Left + S(6) + Row.Depth * S(14), R.Top + (RowHeight - Sz) div 2);
        end;
      end;
      Canvas.Font.Color := ColLeftText;
      Txt := Row.Node.Name;      // folders without a triangle / папки без треугольника
      TR := Rect(R.Left + S(12) + Row.Depth * S(14) + Sz, R.Top, R.Right - S(4), R.Bottom);
      DrawLabel(Canvas, Txt, TR, DT_LEFT or DT_VCENTER or DT_SINGLELINE or DT_END_ELLIPSIS);
    end;
    PaintScrollBar;
  end;
  if AppSettings.RoundList then
    // Only the top corners of the left block are rounded: the list flows into
    // "All Programs" and the search area below without inner cutouts.
    // Скругляются только верхние углы левого блока: список без внутренних
    // вырезов переходит в «Все программы» и область поиска ниже.
    MaskOutsideRoundedRect(Canvas.Handle, ClientRect, S(8), ColRightBg,
      [rcTopLeft, rcTopRight]);
end;

procedure TProgramList.Activate(AIndex: Integer);
var
  Node: TAppNode;
  Key: string;
  Open: Boolean;
begin
  if (AIndex < 0) or (AIndex >= FRows.Count) then Exit;
  Node := FRows[AIndex].Node;
  if Node.IsFolder then
  begin
    Key := LowerCase(Node.Path);
    if not FExpanded.TryGetValue(Key, Open) then Open := False;
    FExpanded.AddOrSetValue(Key, not Open);
    ShowTree(FTree);
    if not Open then RevealFolder(Node);
  end
  else if Assigned(FOnActivate) then
    FOnActivate(Self, Node);
end;

procedure TProgramList.ToggleFolder(ANode: TAppNode);
var
  Key: string;
  Open: Boolean;
begin
  if (ANode = nil) or not ANode.IsFolder or (FMode <> plmAll) then Exit;
  Key := LowerCase(ANode.Path);
  if not FExpanded.TryGetValue(Key, Open) then Open := False;
  FExpanded.AddOrSetValue(Key, not Open);
  ShowTree(FTree);
  if not Open then RevealFolder(ANode);
end;

// After expanding, scroll down a bit so the folder's entries become visible -
// the folder itself stays visible in the list.
// После раскрытия немного прокрутить вниз, чтобы записи папки стали видны, —
// сама папка при этом остаётся видимой в списке.
procedure TProgramList.RevealFolder(ANode: TAppNode);
var
  Idx, Last, Target: Integer;
begin
  Idx := -1;
  for Last := 0 to FRows.Count - 1 do
    if FRows[Last].Node = ANode then begin Idx := Last; Break; end;
  if Idx < 0 then Exit;
  Last := Idx;
  while (Last + 1 < FRows.Count) and (FRows[Last + 1].Depth > FRows[Idx].Depth) do Inc(Last);
  // Last row visible at the bottom / Последняя строка видна внизу
  Target := (Last + 1) * RowHeight - ClientHeight;
  // Folder row stays visible / Строка папки остаётся видимой
  if Target > Idx * RowHeight then Target := Idx * RowHeight;
  if Target > FScroll then SetScroll(Target);
end;

procedure TProgramList.ActivateSelected;
begin
  Activate(FSel);
end;

procedure TProgramList.KeepSelection;
begin
  // While the context menu is open, hover must not count as "the mouse has left
  // the list" and clear the selection.
  // Пока контекстное меню открыто, наведение не должно считаться «мышь покинула
  // список» и сбрасывать выбор.
  FSelByMouse := False;
end;

procedure TProgramList.ClearSelection;
begin
  FSelByMouse := False;
  if FSel < 0 then Exit;
  FSel := -1;
  Invalidate;
end;

function TProgramList.SelectedNode: TAppNode;
begin
  if (FSel >= 0) and (FSel < FRows.Count) then Result := FRows[FSel].Node else Result := nil;
end;

procedure TProgramList.MoveSel(ADelta: Integer);
begin
  if FRows.Count = 0 then Exit;
  if FSel < 0 then
  begin
    if ADelta > 0 then SetSel(0) else SetSel(FRows.Count - 1);
  end
  else
    SetSel(FSel + ADelta);
end;

procedure TProgramList.MouseMove(Shift: TShiftState; X, Y: Integer);
var
  H: Integer;
begin
  inherited;
  if FDragThumb then
  begin
    SetScroll(ScrollFromThumbY(Y));
    Exit;
  end;
  // Do not highlight a row over the scroll strip.
  // Не подсвечивать строку над полосой прокрутки.
  if BarNeeded and (X >= ClientWidth - BarWidth) then Exit;
  H := HitTest(Y);
  if (H <> FSel) and (H >= 0) then
  begin
    FSel := H;
    FSelByMouse := True;
    Invalidate;
  end;
end;

procedure TProgramList.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  H: Integer;
begin
  inherited;
  // Scrollbar: drag the thumb or jump by a page.
  // Полоса прокрутки: тянуть бегунок или прыгать постранично.
  if (Button = mbLeft) and BarNeeded and (X >= ClientWidth - BarWidth) then
  begin
    UpdateThumbRect;
    if (Y >= FThumbRect.Top) and (Y < FThumbRect.Bottom) then
    begin
      FDragThumb := True;
      FDragGrab := Y - FThumbRect.Top;
      MouseCapture := True;
    end
    else if Y < FThumbRect.Top then
      SetScroll(FScroll - ClientHeight)
    else
      SetScroll(FScroll + ClientHeight);
    Exit;
  end;
  H := HitTest(Y);
  if H < 0 then Exit;
  FSel := H;
  if Button = mbLeft then
    Activate(H)
  else if (Button = mbRight) and Assigned(FOnMenu) then
    FOnMenu(Self, FRows[H].Node, ClientToScreen(Point(X, Y)));
end;

procedure TProgramList.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited;
  if (Button = mbLeft) and FDragThumb then
  begin
    FDragThumb := False;
    MouseCapture := False;
  end;
end;

function TProgramList.DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean;
begin
  SetScroll(FScroll - (WheelDelta div 120) * RowHeight * 3);
  Result := True;
end;

end.
