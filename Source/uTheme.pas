unit uTheme;

// Colors, DPI scaling and a slim, owner-drawn button.
// Цвета, масштабирование DPI и компактная кнопка собственной отрисовки.

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Classes, System.Types,
  Vcl.Graphics, Vcl.Controls, Vcl.Imaging.pngimage, System.IniFiles,
  uShellUtils, uProgramCache, uPaths, uIconOverride;

var
  UIScale: Double = 1.0;

  // left side / левая часть
  ColLeftBg, ColLeftText, ColLeftHover, ColLeftHoverBorder, ColLeftMuted,
  ColLeftPanel, ColStrip, ColSeparator, ColBorder, ColSearchArea, ColSearchBorder,
  ColSearchField, ColScrollTrack, ColScrollThumb: TColor;
  // right side (tile area) / правая часть (область плиток)
  ColRightBg, ColRightText, ColTile, ColTileHot, ColTileHotBorder, ColBtnBorder: TColor;
  // Main font (tiles, lists, buttons ...), text in the search edit and its placeholder
  // Основной шрифт (плитки, списки, кнопки ...), текст в поле поиска и его подсказка
  ColText, ColSearchText, ColSearchPlaceholder: TColor;
  // the active theme is dark (for system scrollbars etc.)
  // активная тема тёмная (для системных полос прокрутки и т. п.)
  ThemeIsDark: Boolean;

type
  // Corners that should be rounded by FillRoundedRect / Углы, скругляемые FillRoundedRect
  TRoundCorner = (rcTopLeft, rcTopRight, rcBottomRight, rcBottomLeft);
  TRoundCorners = set of TRoundCorner;

  TThemeInfo = record
    // Folder name under Themes (stored in settings.ini)
    // Имя папки в Themes (хранится в settings.ini)
    Folder: string;
    // Display name from [Info] Name=
    // Отображаемое имя из [Info] Name=
    Name: string;
  end;

var
  // Images of the active theme (nil = missing -> drawn substitute)
  // Изображения активной темы (nil = отсутствует -> нарисованная замена)
  ThemePower, ThemeMore, ThemeArrowRight, ThemeArrowLeft: TPngImage;

function S(AValue: Integer): Integer;
// Fills a rectangle with anti-aliased rounded corners; corners not in ACorners
// stay square. Pixel edges align with the GDI grid (straight sides stay crisp).
// Заливает прямоугольник со сглаженными скруглёнными углами; углы, не входящие
// в ACorners, остаются прямыми. Края выровнены по сетке GDI (стороны чёткие).
procedure FillRoundedRect(ADC: HDC; const R: TRect; ARadius: Integer; AColor: TColor;
  ACorners: TRoundCorners = [rcTopLeft, rcTopRight, rcBottomRight, rcBottomLeft]);
// 1 px outline: crisp straight sides, anti-aliased rounded corners.
// Рамка 1 px: чёткие прямые стороны, сглаженные скруглённые углы.
procedure DrawRoundedBorder(ADC: HDC; const R: TRect; ARadius: Integer; AColor: TColor);
// Paints the area outside the rounded rectangle (the corner cutouts in ACorners)
// with AColor, anti-aliased. Used to round a control that already painted its
// client. Corners not in ACorners stay square.
// Закрашивает область снаружи скруглённого прямоугольника (угловые вырезы в
// ACorners) цветом AColor со сглаживанием. Для скругления уже нарисованного
// контрола. Углы, не входящие в ACorners, остаются прямыми.
procedure MaskOutsideRoundedRect(ADC: HDC; const R: TRect; ARadius: Integer; AColor: TColor;
  ACorners: TRoundCorners = [rcTopLeft, rcTopRight, rcBottomRight, rcBottomLeft]);
// Loads the built-in default colors, then Themes\<AName>\theme.ini and its images
// Загружает встроенные цвета по умолчанию, затем Themes\<AName>\theme.ini и его изображения
procedure InitTheme(const AName: string = 'Default');
function AvailableThemes: TArray<TThemeInfo>;
function Blend(A, B: TColor; APercentB: Integer): TColor;
procedure DrawLabel(ACanvas: TCanvas; const AText: string; const R: TRect; AFlags: Cardinal);

type
  TBtnKind = (bkText, bkPower, bkIcon, bkImage);

  TFlatButton = class(TGraphicControl)
  private
    FHover, FDown: Boolean;
    FDark: Boolean;
    FBorder: Boolean;
    FCentered: Boolean;
    FRoundable: Boolean;
    FKind: TBtnKind;
    FIconTarget: string;
    FImage, FGlyph: TPngImage;
    procedure SetGlyph(AValue: TPngImage);
    procedure SetHover(AValue: Boolean);
  protected
    procedure Paint; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure CMMouseEnter(var Msg: TMessage); message CM_MOUSEENTER;
    procedure CMMouseLeave(var Msg: TMessage); message CM_MOUSELEAVE;
  public
    constructor Create(AOwner: TComponent); override;
    property Dark: Boolean read FDark write FDark;
    property Bordered: Boolean read FBorder write FBorder;
    property Centered: Boolean read FCentered write FCentered;
    // False: stays square even when "Round buttons" is enabled
    // False: остаётся прямым, даже если включено «Скруглить кнопки»
    property Roundable: Boolean read FRoundable write FRoundable;
    property Kind: TBtnKind read FKind write FKind;
    // Icon target for Kind = bkIcon ("shell:Personal", path ...)
    // Цель значка при Kind = bkIcon ("shell:Personal", путь ...)
    property IconTarget: string read FIconTarget write FIconTarget;
    // Image for bkPower/bkImage (centered, size = image size x DPI factor);
    // nil = nothing is drawn (no built-in substitute)
    // Изображение для bkPower/bkImage (по центру, размер = размер изображения x DPI);
    // nil = ничего не рисуется (встроенной замены нет)
    property Image: TPngImage read FImage write FImage;
    // Icon to the left of the text (bkText)
    // Значок слева от текста (bkText)
    property Glyph: TPngImage read FGlyph write SetGlyph;
    property Caption;
    property Font;
    property Hint;
    property ShowHint;
    property OnClick;
    property OnMouseUp;
  end;

implementation

uses
  Winapi.GDIPAPI, Winapi.GDIPOBJ, uSettings;

function S(AValue: Integer): Integer;
begin
  Result := Round(AValue * UIScale);
end;

function ThemeColorToArgb(AColor: TColor): ARGB;
var
  Rgb: LongInt;
begin
  Rgb := ColorToRGB(AColor);
  Result := MakeColor(255, GetRValue(Rgb), GetGValue(Rgb), GetBValue(Rgb));
end;

function CreateRoundedPath(X, Y, W, H, Rad: Single;
  ACorners: TRoundCorners = [rcTopLeft, rcTopRight, rcBottomRight, rcBottomLeft]): TGPGraphicsPath;
var
  D: Single;
  I: Integer;
  Corner: TRoundCorner;
  HasPoint: Boolean;
  CurX, CurY: Single;
  RectX, RectY, StartAngle, Sx, Sy, Ex, Ey, Px, Py: Single;
begin
  if Rad * 2 > W then Rad := W / 2;
  if Rad * 2 > H then Rad := H / 2;
  if Rad < 0 then Rad := 0;
  Result := TGPGraphicsPath.Create;
  if (Rad <= 0) or (ACorners = []) then
  begin
    Result.AddRectangle(MakeRect(X, Y, W, H));
    Exit;
  end;
  D := Rad * 2;
  HasPoint := False;
  CurX := 0;
  CurY := 0;
  // Corners in clockwise order; square corners are just line vertices.
  // Углы по часовой стрелке; нескруглённые углы — обычные вершины ломаной.
  for I := 0 to 3 do
  begin
    Corner := TRoundCorner(I);
    Sx := 0; Sy := 0; Ex := 0; Ey := 0; Px := 0; Py := 0;
    RectX := 0; RectY := 0; StartAngle := 0;
    case Corner of
      rcTopLeft:
        if Corner in ACorners then
        begin
          RectX := X; RectY := Y; StartAngle := 180;
          Sx := X; Sy := Y + Rad; Ex := X + Rad; Ey := Y;
        end
        else begin Px := X; Py := Y; end;
      rcTopRight:
        if Corner in ACorners then
        begin
          RectX := X + W - D; RectY := Y; StartAngle := 270;
          Sx := X + W - Rad; Sy := Y; Ex := X + W; Ey := Y + Rad;
        end
        else begin Px := X + W; Py := Y; end;
      rcBottomRight:
        if Corner in ACorners then
        begin
          RectX := X + W - D; RectY := Y + H - D; StartAngle := 0;
          Sx := X + W; Sy := Y + H - Rad; Ex := X + W - Rad; Ey := Y + H;
        end
        else begin Px := X + W; Py := Y + H; end;
      rcBottomLeft:
        if Corner in ACorners then
        begin
          RectX := X; RectY := Y + H - D; StartAngle := 90;
          Sx := X + Rad; Sy := Y + H; Ex := X; Ey := Y + H - Rad;
        end
        else begin Px := X; Py := Y + H; end;
    end;
    if Corner in ACorners then
    begin
      if HasPoint and ((Abs(CurX - Sx) > 0.001) or (Abs(CurY - Sy) > 0.001)) then
        Result.AddLine(CurX, CurY, Sx, Sy);
      Result.AddArc(RectX, RectY, D, D, StartAngle, 90);
      CurX := Ex; CurY := Ey; HasPoint := True;
    end
    else
    begin
      if HasPoint and ((Abs(Px - CurX) > 0.001) or (Abs(Py - CurY) > 0.001)) then
        Result.AddLine(CurX, CurY, Px, Py);
      CurX := Px; CurY := Py; HasPoint := True;
    end;
  end;
  Result.CloseFigure;
end;

procedure FillRoundedRect(ADC: HDC; const R: TRect; ARadius: Integer; AColor: TColor;
  ACorners: TRoundCorners);
var
  G: TGPGraphics;
  Path: TGPGraphicsPath;
  Brush: TGPSolidBrush;
  W, H: Single;
  Rad, I: Integer;
  Corner: TRoundCorner;
  P: TRect;
  HBr: HBRUSH;
begin
  W := R.Right - R.Left;
  H := R.Bottom - R.Top;
  if (W <= 0) or (H <= 0) then Exit;
  Rad := ARadius;
  if Rad < 0 then Rad := 0;
  if Rad * 2 > Round(W) then Rad := Round(W) div 2;
  if Rad * 2 > Round(H) then Rad := Round(H) div 2;
  G := TGPGraphics.Create(ADC);
  try
    G.SetSmoothingMode(SmoothingModeAntiAlias);
    // GDI+ pixel centers are shifted by +0.5: keep the fill on the pixel grid.
    // Центры пикселей GDI+ смещены на +0.5: выравниваем заливку по сетке пикселей.
    Path := CreateRoundedPath(R.Left - 0.5, R.Top - 0.5, W, H, Rad);
    try
      Brush := TGPSolidBrush.Create(ThemeColorToArgb(AColor));
      try
        G.FillPath(Brush, Path);
      finally
        Brush.Free;
      end;
    finally
      Path.Free;
    end;
    G.Flush;
  finally
    G.Free;
  end;
  if Rad <= 0 then Exit;
  // Square patches for corners that stay straight / Прямые заплатки для нескруглённых углов
  HBr := CreateSolidBrush(ColorToRGB(AColor));
  try
    for I := 0 to 3 do
    begin
      Corner := TRoundCorner(I);
      if Corner in ACorners then Continue;
      case Corner of
        rcTopLeft:     P := Rect(R.Left, R.Top, R.Left + Rad, R.Top + Rad);
        rcTopRight:    P := Rect(R.Right - Rad, R.Top, R.Right, R.Top + Rad);
        rcBottomRight: P := Rect(R.Right - Rad, R.Bottom - Rad, R.Right, R.Bottom);
        rcBottomLeft:  P := Rect(R.Left, R.Bottom - Rad, R.Left + Rad, R.Bottom);
      end;
      FillRect(ADC, P, HBr);
    end;
  finally
    DeleteObject(HBr);
  end;
end;

procedure DrawRoundedBorder(ADC: HDC; const R: TRect; ARadius: Integer; AColor: TColor);
var
  G: TGPGraphics;
  Path: TGPGraphicsPath;
  Pen: TGPPen;
  W, H, Rad: Single;
begin
  W := R.Right - R.Left;
  H := R.Bottom - R.Top;
  if (W <= 1) or (H <= 1) then Exit;
  Rad := ARadius - 0.5;
  if Rad < 0 then Rad := 0;
  G := TGPGraphics.Create(ADC);
  try
    G.SetSmoothingMode(SmoothingModeAntiAlias);
    // Center the 1 px line on the outer pixel row/column / Центр линии 1 px — по крайним пикселям
    Path := CreateRoundedPath(R.Left, R.Top, W - 1, H - 1, Rad);
    try
      Pen := TGPPen.Create(ThemeColorToArgb(AColor), 1);
      try
        G.DrawPath(Pen, Path);
      finally
        Pen.Free;
      end;
    finally
      Path.Free;
    end;
    G.Flush;
  finally
    G.Free;
  end;
end;

procedure MaskOutsideRoundedRect(ADC: HDC; const R: TRect; ARadius: Integer; AColor: TColor;
  ACorners: TRoundCorners);
var
  G: TGPGraphics;
  Path, Inner: TGPGraphicsPath;
  Brush: TGPSolidBrush;
  W, H, Rad: Single;
begin
  W := R.Right - R.Left;
  H := R.Bottom - R.Top;
  if (W <= 0) or (H <= 0) then Exit;
  Rad := ARadius;
  if Rad < 0 then Rad := 0;
  G := TGPGraphics.Create(ADC);
  try
    G.SetSmoothingMode(SmoothingModeAntiAlias);
    Path := TGPGraphicsPath.Create(FillModeAlternate);
    try
      // Outer rectangle plus the rounded rectangle: with the alternate fill rule
      // their overlap cancels out, leaving only the corner cutouts.
      // Внешний прямоугольник плюс скруглённый: при попеременном правиле заливки
      // их пересечение вычитается, остаются только угловые вырезы.
      Path.AddRectangle(MakeRect(R.Left - 0.5, R.Top - 0.5, W, H));
      Inner := CreateRoundedPath(R.Left - 0.5, R.Top - 0.5, W, H, Rad, ACorners);
      try
        Path.AddPath(Inner, False);
      finally
        Inner.Free;
      end;
      Brush := TGPSolidBrush.Create(ThemeColorToArgb(AColor));
      try
        G.FillPath(Brush, Path);
      finally
        Brush.Free;
      end;
    finally
      Path.Free;
    end;
    G.Flush;
  finally
    G.Free;
  end;
end;

function Blend(A, B: TColor; APercentB: Integer): TColor;
var
  CA, CB: Integer;
  function Mix(X, Y: Integer): Integer;
  begin
    Result := (X * (100 - APercentB) + Y * APercentB) div 100;
  end;
begin
  CA := ColorToRGB(A);
  CB := ColorToRGB(B);
  Result := TColor(RGB(Mix(GetRValue(CA), GetRValue(CB)),
                       Mix(GetGValue(CA), GetGValue(CB)),
                       Mix(GetBValue(CA), GetBValue(CB))));
end;

procedure DefaultColors;
begin
  ColLeftBg := TColor(RGB(255, 255, 255));
  ColLeftText := TColor(RGB(30, 30, 30));
  ColLeftMuted := TColor(RGB(110, 110, 110));
  ColLeftHover := TColor(RGB(224, 237, 252));
  ColLeftHoverBorder := TColor(RGB(170, 200, 238));
  ColLeftPanel := TColor(RGB(228, 233, 241));
  ColStrip := TColor(RGB(206, 211, 219));
  ColSeparator := TColor(RGB(222, 226, 232));
  ColBorder := TColor(RGB(89, 89, 89));
  ColSearchArea := TColor(RGB($F4, $F6, $F9));
  ColSearchBorder := TColor(RGB(180, 188, 200));
  ColSearchField := TColor(RGB(255, 255, 255));
  ColScrollTrack := TColor(RGB($E4, $E9, $F1));
  ColScrollThumb := TColor(RGB($B4, $BC, $C8));
  // Default main font = the left/list text; the right side stays white on dark tiles
  // Основной шрифт по умолчанию = левый/списочный текст; правая сторона остаётся белой на тёмных плитках
  ColText := ColLeftText;
  ColSearchText := ColLeftText;
  ColSearchPlaceholder := ColLeftMuted;
  ThemeIsDark := False;
  ColRightBg := TColor(RGB($38, $38, $38));
  ColRightText := TColor(RGB(255, 255, 255));
  ColTile := TColor(RGB($4C, $4D, $4E));
  ColTileHot := TColor(RGB($5F, $5F, $5F));
  ColTileHotBorder := TColor(RGB($AC, $AC, $AC));
  ColBtnBorder := TColor(RGB($5A, $5A, $5A));
end;

// "#RRGGBB" (or "RRGGBB") -> TColor; on error the default value
// "#RRGGBB" (или "RRGGBB") -> TColor; при ошибке — значение по умолчанию
function ParseColor(const AText: string; ADefault: TColor): TColor;
var
  T: string;
  V: Integer;
begin
  T := Trim(AText);
  if (T <> '') and (T[1] = '#') then Delete(T, 1, 1);
  if (Length(T) = 6) and TryStrToInt('$' + T, V) then
    Result := TColor(RGB((V shr 16) and $FF, (V shr 8) and $FF, V and $FF))
  else
    Result := ADefault;
end;

function LoadPng(const AThemeDir, AFileName: string): TPngImage;
var
  Candidates: array[0..1] of string;
  Path: string;
begin
  Result := nil;
  if AFileName = '' then Exit;
  // First in the theme, otherwise in the Default theme (partial themes may omit images)
  // Сначала в теме, иначе в теме Default (частичные темы могут опускать изображения)
  Candidates[0] := AThemeDir + AFileName;
  Candidates[1] := ThemesDir + 'Default\' + AFileName;
  for Path in Candidates do
    if FileExists(Path) then
    try
      Result := TPngImage.Create;
      Result.LoadFromFile(Path);
      Exit;
    except
      FreeAndNil(Result);
    end;
end;

procedure InitTheme(const AName: string);
var
  Dir, RawText: string;
  Ini: TMemIniFile;

  function C(const AKey: string; ADefault: TColor): TColor;
  begin
    Result := ParseColor(Ini.ReadString('Colors', AKey, ''), ADefault);
  end;

begin
  DefaultColors;
  FreeAndNil(ThemePower);
  FreeAndNil(ThemeMore);
  FreeAndNil(ThemeArrowRight);
  FreeAndNil(ThemeArrowLeft);
  // The power and "more" images come only from the theme (Themes\<theme>\ or
  // Themes\Default\), not from the global "Icons" folder.
  // Значки питания и «дополнительно» берутся только из темы (Themes\<тема>\ или
  // Themes\Default\), а не из общей папки "Icons".
  Dir := ThemesDir + AName + '\';
  if not FileExists(Dir + 'theme.ini') then
  begin
    Dir := ThemesDir + 'Default\';
    if not FileExists(Dir + 'theme.ini') then Exit;
  end;
  Ini := TMemIniFile.Create(Dir + 'theme.ini', TEncoding.UTF8);
  try
    ThemeIsDark := Ini.ReadBool('Info', 'Dark', False);
    ColLeftBg := C('LeftBg', ColLeftBg);
    ColLeftMuted := C('LeftMuted', ColLeftMuted);
    ColLeftHover := C('LeftHover', ColLeftHover);
    ColLeftHoverBorder := C('LeftHoverBorder', ColLeftHoverBorder);
    ColLeftPanel := C('LeftPanel', ColLeftPanel);
    ColSeparator := C('Separator', ColSeparator);
    ColBorder := C('Border', ColBorder);
    ColSearchArea := C('SearchArea', ColSearchArea);
    ColSearchBorder := C('SearchBorder', ColSearchBorder);
    ColSearchField := C('SearchField', ColSearchField);
    ColScrollTrack := C('ScrollTrack', ColScrollTrack);
    ColScrollThumb := C('ScrollThumb', ColScrollThumb);
    ColRightBg := C('RightBg', ColRightBg);
    ColTile := C('Tile', ColTile);
    ColTileHot := C('TileHot', ColTileHot);
    ColTileHotBorder := C('TileHotBorder', ColTileHotBorder);
    ColBtnBorder := C('ButtonBorder', ColBtnBorder);
    // Main font: "Text" sets tiles, lists, buttons and weather text at once;
    // "LeftText" / "RightText" are optional per-side overrides (older themes
    // without Text keep their previous side-specific values). "SearchText" is the
    // text color inside the search edit; by default it follows the left text.
    // "SearchPlaceholder" is the hint "Search programs and files" shown while the
    // edit is empty; by default it follows LeftMuted.
    // Основной шрифт: «Text» задаёт плитки, списки, кнопки и текст погоды сразу;
    // «LeftText» / «RightText» — необязательные переопределения по сторонам
    // (старые темы без Text сохраняют прежние цвета сторон). «SearchText» — цвет
    // текста в поле поиска; по умолчанию совпадает с левым текстом.
    // «SearchPlaceholder» — подсказка «Поиск программ и файлов», пока поле пустое;
    // по умолчанию совпадает с LeftMuted.
    RawText := Ini.ReadString('Colors', 'Text', '');
    if Trim(RawText) <> '' then
    begin
      ColText := ParseColor(RawText, ColText);
      ColLeftText := ColText;
      ColRightText := ColText;
    end;
    ColLeftText := C('LeftText', ColLeftText);
    ColRightText := C('RightText', ColRightText);
    ColSearchText := C('SearchText', ColLeftText);
    ColSearchPlaceholder := C('SearchPlaceholder', ColLeftMuted);
    // No built-in substitutes: a missing image stays empty.
    // Встроенных замен нет: отсутствующий значок остаётся пустым.
    ThemePower := LoadPng(Dir, Ini.ReadString('Images', 'Power', 'power.png'));
    ThemeMore := LoadPng(Dir, Ini.ReadString('Images', 'More', 'more.png'));
    ThemeArrowRight := LoadPng(Dir, Ini.ReadString('Images', 'ArrowRight', 'arrow_right.png'));
    ThemeArrowLeft := LoadPng(Dir, Ini.ReadString('Images', 'ArrowLeft', 'arrow_left.png'));
  finally
    Ini.Free;
  end;
end;

function AvailableThemes: TArray<TThemeInfo>;
var
  SR: TSearchRec;
  Ini: TMemIniFile;
  Info: TThemeInfo;
begin
  SetLength(Result, 0);
  if FindFirst(ThemesDir + '*', faDirectory, SR) = 0 then
  try
    repeat
      if ((SR.Attr and faDirectory) <> 0) and (SR.Name <> '.') and (SR.Name <> '..') and
         FileExists(ThemesDir + SR.Name + '\theme.ini') then
      begin
        Info.Folder := SR.Name;
        Info.Name := SR.Name;
        Ini := TMemIniFile.Create(ThemesDir + SR.Name + '\theme.ini', TEncoding.UTF8);
        try
          Info.Name := Ini.ReadString('Info', 'Name', SR.Name);
        finally
          Ini.Free;
        end;
        Result := Result + [Info];
      end;
    until FindNext(SR) <> 0;
  finally
    System.SysUtils.FindClose(SR);
  end;
end;

procedure DrawLabel(ACanvas: TCanvas; const AText: string; const R: TRect; AFlags: Cardinal);
var
  RR: TRect;
begin
  RR := R;
  SetBkMode(ACanvas.Handle, TRANSPARENT);
  DrawText(ACanvas.Handle, PChar(AText), Length(AText), RR, AFlags or DT_NOPREFIX);
end;

// TFlatButton

constructor TFlatButton.Create(AOwner: TComponent);
begin
  inherited;
  // Rounded buttons are not opaque: the parent paints its background under the
  // rounded-off corners (otherwise the double-buffer color shows through as
  // white corner triangles).
  // Скруглённые кнопки не непрозрачны: родитель рисует фон под срезанными
  // углами (иначе цвет двойного буфера проступает белыми треугольниками).
  ControlStyle := ControlStyle - [csDoubleClicks];
  if not AppSettings.RoundButtons then
    ControlStyle := ControlStyle + [csOpaque];
  FRoundable := True;
  Cursor := crDefault;
end;

procedure TFlatButton.SetGlyph(AValue: TPngImage);
begin
  FGlyph := AValue;
  Invalidate;
end;

procedure TFlatButton.SetHover(AValue: Boolean);
begin
  if FHover <> AValue then
  begin
    FHover := AValue;
    Invalidate;
  end;
end;

procedure TFlatButton.CMMouseEnter(var Msg: TMessage);
begin
  SetHover(True);
end;

procedure TFlatButton.CMMouseLeave(var Msg: TMessage);
begin
  SetHover(False);
  FDown := False;
end;

procedure TFlatButton.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  if Button = mbLeft then
  begin
    FDown := True;
    Invalidate;
  end;
  inherited;
end;

procedure TFlatButton.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  FDown := False;
  Invalidate;
  inherited;
end;

procedure TFlatButton.Paint;
var
  R: TRect;
  Bg, Fg, Bd: TColor;
  Fl: Cardinal;
  Sz: Integer;
  Png: TPngImage;
begin
  R := ClientRect;
  if FDark then
  begin
    Fg := ColRightText;
    Bg := ColRightBg;
    Bd := ColBtnBorder;
    if FDown then Bg := Blend(ColTileHot, clBlack, 20)
    else if FHover then Bg := ColTileHot;
    if FHover then Bd := ColTileHotBorder;
    if not FBorder and not FHover and not FDown then Bd := Bg;
  end
  else
  begin
    Fg := ColLeftText;
    Bg := ColLeftBg;
    Bd := ColLeftBg;
    if FDown then begin Bg := Blend(ColLeftHover, clBlack, 6); Bd := ColLeftHoverBorder; end
    else if FHover then begin Bg := ColLeftHover; Bd := ColLeftHoverBorder; end;
  end;
  if AppSettings.RoundButtons and FRoundable then
  begin
    FillRoundedRect(Canvas.Handle, R, S(8), Bg);
    if Bd <> Bg then
      DrawRoundedBorder(Canvas.Handle, R, S(8), Bd);
  end
  else
  begin
    Canvas.Brush.Color := Bg;
    Canvas.Pen.Color := Bd;
    Canvas.Rectangle(R);
  end;

  case FKind of
    bkPower:
      if FImage <> nil then
        Canvas.StretchDraw(Rect((Width - S(FImage.Width)) div 2, (Height - S(FImage.Height)) div 2,
          (Width + S(FImage.Width)) div 2, (Height + S(FImage.Height)) div 2), FImage);
    bkImage:
      if FImage <> nil then
        Canvas.StretchDraw(Rect((Width - S(FImage.Width)) div 2, (Height - S(FImage.Height)) div 2,
          (Width + S(FImage.Width)) div 2, (Height + S(FImage.Height)) div 2), FImage);
    bkIcon:
      begin
        Sz := SysIconSize(SHIL_LARGE);
        // External PNG from "Icons" if present, otherwise the system icon
        // Внешний PNG из "Icons", если есть, иначе системный значок
        Png := IconOverrideScaledFor(FIconTarget, '', '', Sz);
        if Png <> nil then
          Png.Draw(Canvas, Rect((Width - Sz) div 2, (Height - Sz) div 2,
            (Width - Sz) div 2 + Sz, (Height - Sz) div 2 + Sz))
        else
          // Source: 48 px list (like the tiles), scaled to the normal icon size
          // Источник: список 48 px (как плитки), масштабируется до обычного размера значка
          DrawSysIconScaled(Canvas.Handle, SHIL_EXTRALARGE, CachedIconIndex(FIconTarget),
            (Width - Sz) div 2, (Height - Sz) div 2, Sz);
      end;
  else
    Canvas.Font.Assign(Font);
    Canvas.Font.Color := Fg;
    InflateRect(R, -S(8), 0);
    if FGlyph <> nil then
    begin
      Canvas.StretchDraw(Rect(R.Left, (Height - S(FGlyph.Height)) div 2,
        R.Left + S(FGlyph.Width), (Height + S(FGlyph.Height)) div 2), FGlyph);
      Inc(R.Left, S(FGlyph.Width) + S(8));
    end;
    if FCentered then Fl := DT_CENTER else Fl := DT_LEFT;
    DrawLabel(Canvas, Caption, R, Fl or DT_VCENTER or DT_SINGLELINE or DT_END_ELLIPSIS);
  end;
end;

initialization

finalization
  FreeAndNil(ThemePower);
  FreeAndNil(ThemeMore);
  FreeAndNil(ThemeArrowRight);
  FreeAndNil(ThemeArrowLeft);

end.
