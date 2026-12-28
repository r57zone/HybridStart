unit uWeather;

// Weather data from Open-Meteo: current weather, city search, icons and a cache.
// Данные о погоде из Open-Meteo: текущая погода, поиск города, значки и кэш.
// Network requests run only in a background thread; the UI reads the cache.
// Сетевые запросы выполняются только в фоновом потоке; интерфейс читает кэш.
// Open-Meteo data is free for non-commercial use, attribution is required.
// Данные Open-Meteo бесплатны для некоммерческого использования, требуется указание источника.

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Types, System.Math,
  System.IniFiles, System.JSON, System.Net.HttpClient, System.Net.URLClient,
  System.NetEncoding, System.SyncObjs, System.Generics.Collections,
  Vcl.Graphics, Vcl.Imaging.pngimage, uPaths, uLang, uPngScale;

const
  // Pseudo-program target / Цель псевдопрограммы
  WEATHER_TARGET = 'weather:';
  // Cached data is refreshed after this interval / Кэш обновляется через этот интервал
  WEATHER_REFRESH_MS = 10 * 60 * 1000;

type
  // WMO weather codes grouped into a few display kinds
  // Коды погоды WMO, сгруппированные в несколько видов для отображения
  TWeatherKind = (wkUnknown, wkClear, wkPartlyCloudy, wkCloudy, wkFog,
    wkDrizzle, wkRain, wkSnow, wkThunder, wkShowers, wkSnowShowers);

  TWeatherInfo = record
    Valid: Boolean;
    Kind: TWeatherKind;
    Temperature: Double;
    Lat, Lon: Double;
    City: string;
    Updated: TDateTime;
  end;

  TCityResult = record
    Name, Region, Country: string;
    Lat, Lon: Double;
  end;
  TCityResults = TArray<TCityResult>;

  // Selected location, stored in weather.ini in the data folder
  // Выбранное место, хранится в weather.ini в папке данных
  TWeatherConfig = class
  public
    Lat, Lon: Double;
    City: string;
    // Short city name for the tile (without region/country)
    // Короткое название города для плитки (без региона/страны)
    CityShort: string;
    // Show degrees Fahrenheit instead of Celsius (default: Celsius)
    // Показывать градусы Фаренгейта вместо Цельсия (по умолчанию: Цельсий)
    Fahrenheit: Boolean;
    constructor Create;
    function FileName: string;
    function Configured: Boolean;
    procedure Load;
    procedure Save;
  end;

var
  WeatherConfig: TWeatherConfig;

function WmoToKind(ACode: Integer): TWeatherKind;
function WeatherKindText(AKind: TWeatherKind): string;
// "Moscow, Moscow, Russia" -> "Moscow"; coordinate captions stay unchanged.
// «Москва, Москва, Россия» -> «Москва»; подписи с координатами не меняются.
function ShortCityName(const AFull: string): string;
function GetCachedWeather: TWeatherInfo;
function CurrentWeatherKind: TWeatherKind;
// Temperature in the configured unit: "23 °C" / "73 °F"; ACompact -> "23°C"/"73°F"
// Температура в выбранной единице: «23 °C» / «73 °F»; ACompact -> «23°C»/«73°F»
function WeatherTempText(ACelsius: Double; ACompact: Boolean = False): string;
function WeatherLastError: string;
function WeatherVersion: Integer;
function FetchWeather(const ALat, ALon: Double; out AInfo: TWeatherInfo;
  out AError: string): Boolean;
function SearchCities(const AName: string; out AError: string): TCityResults;
procedure RefreshWeatherAsync(AForce: Boolean = False);
procedure DrawWeatherIcon(ACanvas: TCanvas; const ARect: TRect; AKind: TWeatherKind);

implementation

var
  GWeatherLock: TCriticalSection;
  GCached: TWeatherInfo;
  GVersion: Integer;
  GRefreshing: Boolean;
  GRefreshPending: Boolean;
  GLastError: string;
  // PNG icons from the "Icons\Weather" folder (nil = use the built-in drawing).
  // PNG-значки из папки "Icons\Weather" (nil = использовать встроенную отрисовку).
  GIconCache: array[TWeatherKind] of TPngImage;
  GIconLoaded: array[TWeatherKind] of Boolean;
  // Pre-scaled copies by "kind|WxH" (avoids COLORONCOLOR pixelation)
  // Уменьшенные копии по "вид|ШxВ" (убирает пиксельность COLORONCOLOR)
  GScaledIcons: TObjectDictionary<string, TPngImage>;

// "Moscow, Moscow, Russia" -> "Moscow"; "55.75, 37.61" stays unchanged.
// «Москва, Москва, Россия» -> «Москва»; «55.75, 37.61» остаётся как есть.
function ShortCityName(const AFull: string): string;
var
  P: Integer;
  First, Rest: string;
  Lat, Lon: Double;
begin
  Result := Trim(AFull);
  P := Pos(',', Result);
  if P = 0 then Exit;
  First := Trim(Copy(Result, 1, P - 1));
  Rest := Trim(Copy(Result, P + 1, MaxInt));
  if First = '' then Exit;
  if TryStrToFloat(First, Lat, TFormatSettings.Invariant) and
     TryStrToFloat(Rest, Lon, TFormatSettings.Invariant) then Exit;
  Result := First;
end;

// TWeatherConfig

constructor TWeatherConfig.Create;
begin
  inherited;
  Lat := 0;
  Lon := 0;
  City := '';
  CityShort := '';
  Fahrenheit := False;
end;

function TWeatherConfig.FileName: string;
begin
  Result := DataDir + 'weather.ini';
end;

function TWeatherConfig.Configured: Boolean;
begin
  Result := (City <> '') and ((Abs(Lat) > 0.000001) or (Abs(Lon) > 0.000001));
end;

procedure TWeatherConfig.Load;
var
  Ini: TMemIniFile;
  FS: TFormatSettings;
begin
  Lat := 0;
  Lon := 0;
  City := '';
  CityShort := '';
  Fahrenheit := False;
  if not FileExists(FileName) then Exit;
  FS := TFormatSettings.Invariant;
  Ini := TMemIniFile.Create(FileName, TEncoding.UTF8);
  try
    Lat := StrToFloatDef(Ini.ReadString('Weather', 'Latitude', '0'), 0, FS);
    Lon := StrToFloatDef(Ini.ReadString('Weather', 'Longitude', '0'), 0, FS);
    City := Trim(Ini.ReadString('Weather', 'City', ''));
    CityShort := Trim(Ini.ReadString('Weather', 'CityShort', ''));
    Fahrenheit := Ini.ReadBool('Weather', 'Fahrenheit', False);
    if CityShort = '' then CityShort := ShortCityName(City);
  finally
    Ini.Free;
  end;
end;

procedure TWeatherConfig.Save;
var
  Ini: TMemIniFile;
  FS: TFormatSettings;
begin
  FS := TFormatSettings.Invariant;
  Ini := TMemIniFile.Create(FileName, TEncoding.UTF8);
  try
    Ini.WriteString('Weather', 'Latitude', Format('%.6f', [Lat], FS));
    Ini.WriteString('Weather', 'Longitude', Format('%.6f', [Lon], FS));
    Ini.WriteString('Weather', 'City', City);
    Ini.WriteString('Weather', 'CityShort', CityShort);
    Ini.WriteBool('Weather', 'Fahrenheit', Fahrenheit);
    Ini.UpdateFile;
  finally
    Ini.Free;
  end;
end;

// WMO code -> display kind / Код WMO -> вид для отображения

function WmoToKind(ACode: Integer): TWeatherKind;
begin
  case ACode of
    0: Result := wkClear;
    1, 2: Result := wkPartlyCloudy;
    3: Result := wkCloudy;
    45, 48: Result := wkFog;
    51, 53, 55, 56, 57: Result := wkDrizzle;
    61, 63, 65, 66, 67: Result := wkRain;
    71, 73, 75, 77: Result := wkSnow;
    80, 81, 82: Result := wkShowers;
    85, 86: Result := wkSnowShowers;
    95, 96, 99: Result := wkThunder;
  else
    Result := wkUnknown;
  end;
end;

function WeatherKindText(AKind: TWeatherKind): string;
begin
  case AKind of
    wkClear: Result := Tr('WxClear');
    wkPartlyCloudy: Result := Tr('WxPartlyCloudy');
    wkCloudy: Result := Tr('WxCloudy');
    wkFog: Result := Tr('WxFog');
    wkDrizzle: Result := Tr('WxDrizzle');
    wkRain: Result := Tr('WxRain');
    wkSnow: Result := Tr('WxSnow');
    wkThunder: Result := Tr('WxThunder');
    wkShowers: Result := Tr('WxShowers');
    wkSnowShowers: Result := Tr('WxSnowShowers');
  else
    Result := Tr('WxUnknown');
  end;
end;

// Cache access / Доступ к кэшу

function GetCachedWeather: TWeatherInfo;
begin
  GWeatherLock.Enter;
  try
    Result := GCached;
  finally
    GWeatherLock.Leave;
  end;
  // Another location was selected: the old data is not shown
  // Выбрано другое место: старые данные не показываются
  if Result.Valid and (WeatherConfig <> nil) then
    if (Abs(Result.Lat - WeatherConfig.Lat) > 0.000001) or
       (Abs(Result.Lon - WeatherConfig.Lon) > 0.000001) then
      Result.Valid := False;
end;

function WeatherVersion: Integer;
begin
  GWeatherLock.Enter;
  try
    Result := GVersion;
  finally
    GWeatherLock.Leave;
  end;
end;

function CurrentWeatherKind: TWeatherKind;
var
  Info: TWeatherInfo;
begin
  Info := GetCachedWeather;
  if Info.Valid then Result := Info.Kind else Result := wkUnknown;
end;

// Open-Meteo always returns Celsius; the display unit is a user choice.
// Open-Meteo всегда возвращает Цельсий; единица вывода — выбор пользователя.
function WeatherTempText(ACelsius: Double; ACompact: Boolean): string;
var
  V: Double;
  U: Char;
begin
  if (WeatherConfig <> nil) and WeatherConfig.Fahrenheit then
  begin
    V := ACelsius * 9 / 5 + 32;
    U := 'F';
  end
  else
  begin
    V := ACelsius;
    U := 'C';
  end;
  Result := Format('%.0f', [V]);
  if ACompact then Result := Result + #176 + U
  else Result := Result + ' ' + #176 + U;
end;

function WeatherLastError: string;
begin
  GWeatherLock.Enter;
  try
    Result := GLastError;
  finally
    GWeatherLock.Leave;
  end;
end;

// HTTP helpers / Вспомогательные функции HTTP

function HttpGetText(const AUrl: string; out AText, AError: string): Boolean;
var
  Client: THTTPClient;
  Resp: IHTTPResponse;
begin
  Result := False;
  AText := '';
  AError := '';
  Client := THTTPClient.Create;
  try
    Client.ConnectionTimeout := 8000;
    Client.ResponseTimeout := 8000;
    Client.UserAgent := 'StartMenuXE/1.0';
    try
      Resp := Client.Get(AUrl);
      if Resp.StatusCode = 200 then
      begin
        AText := Resp.ContentAsString(TEncoding.UTF8);
        Result := True;
      end
      else
        AError := 'HTTP ' + IntToStr(Resp.StatusCode);
    except
      on E: Exception do
        AError := E.Message;
    end;
  finally
    Client.Free;
  end;
end;

function ApiLanguage: string;
begin
  if SameText(CurrentLang, 'russian') then Result := 'ru'
  else if SameText(CurrentLang, 'german') then Result := 'de'
  else if SameText(CurrentLang, 'chinesesimplified') then Result := 'zh'
  else if SameText(CurrentLang, 'chinesetraditional') then Result := 'zh'
  else if SameText(CurrentLang, 'spanish') then Result := 'es'
  else if SameText(CurrentLang, 'portuguesebrazil') then Result := 'pt'
  else if SameText(CurrentLang, 'french') then Result := 'fr'
  else if SameText(CurrentLang, 'japanese') then Result := 'ja'
  else if SameText(CurrentLang, 'arabic') then Result := 'ar'
  else if SameText(CurrentLang, 'italian') then Result := 'it'
  else if SameText(CurrentLang, 'korean') then Result := 'ko'
  else if SameText(CurrentLang, 'turkish') then Result := 'tr'
  else Result := 'en';
end;

function FetchWeather(const ALat, ALon: Double; out AInfo: TWeatherInfo;
  out AError: string): Boolean;
var
  Text: string;
  Root: TJSONValue;
  Obj, Cur: TJSONObject;
  Code: Integer;
  Temp: Double;
  FS: TFormatSettings;
  Url: string;
begin
  Result := False;
  AInfo.Valid := False;
  AInfo.Kind := wkUnknown;
  AInfo.Temperature := 0;
  AInfo.Lat := ALat;
  AInfo.Lon := ALon;
  AInfo.City := '';
  AInfo.Updated := 0;
  AError := '';
  FS := TFormatSettings.Invariant;
  Url := 'https://api.open-meteo.com/v1/forecast?latitude=' +
    Format('%.6f', [ALat], FS) + '&longitude=' + Format('%.6f', [ALon], FS) +
    '&current=temperature_2m,weather_code&timezone=auto';
  if not HttpGetText(Url, Text, AError) then Exit;
  Root := TJSONObject.ParseJSONValue(Text);
  if Root = nil then
  begin
    AError := 'Invalid JSON';
    Exit;
  end;
  try
    if not (Root is TJSONObject) then
    begin
      AError := 'Invalid JSON';
      Exit;
    end;
    Obj := TJSONObject(Root);
    if not Obj.TryGetValue<TJSONObject>('current', Cur) then
    begin
      AError := 'No current weather';
      Exit;
    end;
    Temp := Cur.GetValue<Double>('temperature_2m', 0);
    Code := Cur.GetValue<Integer>('weather_code', -1);
    AInfo.Temperature := Temp;
    AInfo.Kind := WmoToKind(Code);
    AInfo.Valid := True;
    Result := True;
  finally
    Root.Free;
  end;
end;

function SearchCities(const AName: string; out AError: string): TCityResults;
var
  Text, Url: string;
  Root: TJSONValue;
  Arr: TJSONArray;
  V: TJSONValue;
  O: TJSONObject;
  C: TCityResult;
  I: Integer;
begin
  Result := nil;
  AError := '';
  Url := 'https://geocoding-api.open-meteo.com/v1/search?name=' +
    TNetEncoding.URL.Encode(Trim(AName)) + '&count=8&language=' + ApiLanguage +
    '&format=json';
  if not HttpGetText(Url, Text, AError) then Exit;
  Root := TJSONObject.ParseJSONValue(Text);
  if Root = nil then
  begin
    AError := 'Invalid JSON';
    Exit;
  end;
  try
    if not (Root is TJSONObject) then
    begin
      AError := 'Invalid JSON';
      Exit;
    end;
    if not TJSONObject(Root).TryGetValue<TJSONArray>('results', Arr) then Exit;
    SetLength(Result, Arr.Count);
    I := 0;
    for V in Arr do
      if V is TJSONObject then
      begin
        O := TJSONObject(V);
        C.Name := O.GetValue<string>('name', '');
        C.Region := O.GetValue<string>('admin1', '');
        C.Country := O.GetValue<string>('country', '');
        C.Lat := O.GetValue<Double>('latitude', 0);
        C.Lon := O.GetValue<Double>('longitude', 0);
        if C.Name <> '' then
        begin
          Result[I] := C;
          Inc(I);
        end;
      end;
    SetLength(Result, I);
  finally
    Root.Free;
  end;
end;

// Background refresh / Фоновое обновление

procedure RefreshWeatherAsync(AForce: Boolean);
var
  Lat, Lon, City: string;
  LatV, LonV: Double;
  Fresh: Boolean;
  StartThread: Boolean;
begin
  if (WeatherConfig = nil) or not WeatherConfig.Configured then Exit;
  LatV := WeatherConfig.Lat;
  LonV := WeatherConfig.Lon;
  // The tile shows only the short city name; the form keeps the full caption.
  // Плитка показывает только короткое название; форма хранит полную подпись.
  City := WeatherConfig.CityShort;
  if City = '' then City := WeatherConfig.City;
  Lat := Format('%.6f', [LatV], TFormatSettings.Invariant);
  Lon := Format('%.6f', [LonV], TFormatSettings.Invariant);

  GWeatherLock.Enter;
  try
    if GRefreshing then
    begin
      // An explicit refresh (new location or the button) is repeated afterwards
      // Явное обновление (новое место или кнопка) повторяется затем
      if AForce then GRefreshPending := True;
      Exit;
    end;
    Fresh := GCached.Valid and
      (Lat = Format('%.6f', [GCached.Lat], TFormatSettings.Invariant)) and
      (Lon = Format('%.6f', [GCached.Lon], TFormatSettings.Invariant)) and
      ((Now - GCached.Updated) * MSecsPerDay < WEATHER_REFRESH_MS);
    StartThread := AForce or not Fresh;
    if StartThread then
    begin
      GRefreshing := True;
      GLastError := '';
      Inc(GVersion);
    end
    else
      Exit;
  finally
    GWeatherLock.Leave;
  end;

  TThread.CreateAnonymousThread(
    procedure
    var
      Info: TWeatherInfo;
      Error: string;
      Pending: Boolean;
    begin
      Pending := False;
      try
        try
          if FetchWeather(LatV, LonV, Info, Error) then
          begin
            Info.City := City;
            Info.Updated := Now;
            GWeatherLock.Enter;
            try
              GCached := Info;
              GLastError := '';
              Inc(GVersion);
            finally
              GWeatherLock.Leave;
            end;
          end
          else
          begin
            GWeatherLock.Enter;
            try
              GLastError := Error;
              Inc(GVersion);
            finally
              GWeatherLock.Leave;
            end;
          end;
        finally
          GWeatherLock.Enter;
          try
            GRefreshing := False;
            Pending := GRefreshPending;
            GRefreshPending := False;
          finally
            GWeatherLock.Leave;
          end;
        end;
      except
        // A network error must never escape the worker thread
        // Сетевая ошибка не должна покидать фоновый поток
      end;
      if Pending then RefreshWeatherAsync(True);
    end).Start;
end;

// Weather icons: PNG files from "Icons\Weather" next to the program; if a file
// is missing or broken, the icon is drawn in code (no external dependency).
// Значки погоды: PNG-файлы из папки "Icons\Weather" рядом с программой; если файл
// отсутствует или повреждён, значок рисуется кодом (без внешней зависимости).

function WeatherIconName(AKind: TWeatherKind): string;
begin
  case AKind of
    wkClear: Result := 'clear.png';
    wkPartlyCloudy: Result := 'partly_cloudy.png';
    wkCloudy: Result := 'cloudy.png';
    wkFog: Result := 'fog.png';
    wkDrizzle: Result := 'drizzle.png';
    wkRain: Result := 'rain.png';
    wkSnow: Result := 'snow.png';
    wkThunder: Result := 'thunder.png';
    wkShowers: Result := 'showers.png';
    wkSnowShowers: Result := 'snow_showers.png';
  else
    Result := 'unknown.png';
  end;
end;

function TryGetWeatherIcon(AKind: TWeatherKind): TPngImage;
var
  FileName: string;
  Png: TPngImage;
begin
  if not GIconLoaded[AKind] then
  begin
    GIconLoaded[AKind] := True;
    FileName := WeatherIconsDir + WeatherIconName(AKind);
    if FileExists(FileName) then
    begin
      Png := TPngImage.Create;
      try
        try
          Png.LoadFromFile(FileName);
          GIconCache[AKind] := Png;
          Png := nil;
        except
          // Broken PNG: fall back to the built-in drawing
          // Повреждённый PNG: перейти к встроенной отрисовке
        end;
      finally
        Png.Free;
      end;
    end;
  end;
  Result := GIconCache[AKind];
end;

procedure FreeWeatherIcons;
var
  K: TWeatherKind;
begin
  for K := Low(TWeatherKind) to High(TWeatherKind) do
    if GIconCache[K] <> nil then
    begin
      GIconCache[K].Free;
      GIconCache[K] := nil;
    end;
  GScaledIcons.Clear;
end;

// Weather icon pre-scaled to the drawing size (cached; do not free).
// Значок погоды, уменьшенный до размера отрисовки (кэш; не освобождать).
function ScaledWeatherIcon(AKind: TWeatherKind; AW, AH: Integer): TPngImage;
var
  Key: string;
  Src: TPngImage;
begin
  Result := nil;
  Src := TryGetWeatherIcon(AKind);
  if Src = nil then Exit;
  if AW < 1 then AW := 1;
  if AH < 1 then AH := 1;
  Key := IntToStr(Ord(AKind)) + '|' + IntToStr(AW) + 'x' + IntToStr(AH);
  if not GScaledIcons.TryGetValue(Key, Result) then
  begin
    Result := ScalePng(Src, AW, AH);
    GScaledIcons.Add(Key, Result);
  end;
end;

procedure DrawWeatherIcon(ACanvas: TCanvas; const ARect: TRect; AKind: TWeatherKind);
var
  W, H, CX, CY: Integer;
  Scale: Double;
  Icon: TPngImage;

  function PX(V: Double): Integer;
  begin
    Result := CX + Round(V * Scale);
  end;

  function PY(V: Double): Integer;
  begin
    Result := CY + Round(V * Scale);
  end;

  procedure FillEllipseF(AColor: TColor; AX1, AY1, AX2, AY2: Double);
  begin
    ACanvas.Brush.Style := bsSolid;
    ACanvas.Brush.Color := AColor;
    ACanvas.Pen.Style := psClear;
    ACanvas.Ellipse(PX(AX1), PY(AY1), PX(AX2), PY(AY2));
  end;

  procedure FillRectF(AColor: TColor; AX1, AY1, AX2, AY2: Double);
  begin
    ACanvas.Brush.Style := bsSolid;
    ACanvas.Brush.Color := AColor;
    ACanvas.Pen.Style := psClear;
    ACanvas.Rectangle(PX(AX1), PY(AY1), PX(AX2), PY(AY2));
  end;

  procedure StrokeF(AColor: TColor; AX1, AY1, AX2, AY2, AWidth: Double);
  begin
    ACanvas.Brush.Style := bsSolid;
    ACanvas.Pen.Style := psSolid;
    ACanvas.Pen.Color := AColor;
    ACanvas.Pen.Width := Max(1, Round(AWidth * Scale));
    ACanvas.MoveTo(PX(AX1), PY(AY1));
    ACanvas.LineTo(PX(AX2), PY(AY2));
  end;

  procedure DrawSun(ACX, ACY, ARadius: Double; ARays: Boolean);
  var
    K: Integer;
    Ang: Double;
  begin
    if ARays then
      for K := 0 to 7 do
      begin
        Ang := K * Pi / 4;
        StrokeF($004DD3FF,
          ACX + Cos(Ang) * (ARadius + 5), ACY + Sin(Ang) * (ARadius + 5),
          ACX + Cos(Ang) * (ARadius + 13), ACY + Sin(Ang) * (ARadius + 13), 3.2);
      end;
    FillEllipseF($004DD3FF, ACX - ARadius, ACY - ARadius,
      ACX + ARadius, ACY + ARadius);
  end;

  procedure DrawCloud(AOffsetX, AOffsetY: Double; AColor: TColor);
  begin
    FillEllipseF(AColor, AOffsetX - 42, AOffsetY - 6, AOffsetX + 4, AOffsetY + 36);
    FillEllipseF(AColor, AOffsetX - 18, AOffsetY - 26, AOffsetX + 28, AOffsetY + 18);
    FillEllipseF(AColor, AOffsetX + 2, AOffsetY - 10, AOffsetX + 46, AOffsetY + 36);
    FillRectF(AColor, AOffsetX - 40, AOffsetY + 12, AOffsetX + 42, AOffsetY + 36);
  end;

  procedure DrawRain(ACount: Integer; ALength, ALeft: Double);
  var
    K: Integer;
    DX: Double;
  begin
    for K := 0 to ACount - 1 do
    begin
      DX := ALeft + K * 22;
      StrokeF($00FFA34E, DX, 38, DX - 6, 38 + ALength, 4);
    end;
  end;

  procedure DrawSnow(ACount: Integer; ALeft: Double);
  var
    K: Integer;
    DX: Double;
  begin
    for K := 0 to ACount - 1 do
    begin
      DX := ALeft + K * 24;
      StrokeF($00FFFFFF, DX - 5, 44, DX + 5, 44, 2.4);
      StrokeF($00FFFFFF, DX, 39, DX, 49, 2.4);
      StrokeF($00FFFFFF, DX - 4, 40, DX + 4, 48, 2.4);
      StrokeF($00FFFFFF, DX + 4, 40, DX - 4, 48, 2.4);
    end;
  end;

  procedure DrawFogLines;
  begin
    StrokeF($00F2EDE8, -36, 28, 36, 28, 5);
    StrokeF($00F2EDE8, -28, 38, 40, 38, 5);
    StrokeF($00F2EDE8, -36, 48, 28, 48, 5);
  end;

  procedure DrawBolt;
  begin
    ACanvas.Brush.Style := bsSolid;
    ACanvas.Brush.Color := $004DD3FF;
    ACanvas.Pen.Style := psClear;
    ACanvas.Polygon([
      Point(PX(5), PY(24)), Point(PX(-10), PY(42)), Point(PX(-3), PY(42)),
      Point(PX(-7), PY(50)), Point(PX(10), PY(32)), Point(PX(2), PY(32)),
      Point(PX(12), PY(24))]);
  end;

begin
  W := ARect.Right - ARect.Left;
  H := ARect.Bottom - ARect.Top;
  if (W <= 2) or (H <= 2) then Exit;
  Icon := ScaledWeatherIcon(AKind, W, H);
  if Icon <> nil then
  begin
    Icon.Draw(ACanvas, ARect);
    Exit;
  end;
  if W < H then Scale := W / 100 else Scale := H / 100;
  CX := (ARect.Left + ARect.Right) div 2;
  CY := (ARect.Top + ARect.Bottom) div 2;

  case AKind of
    wkClear:
      DrawSun(0, -4, 26, True);
    wkPartlyCloudy:
      begin
        DrawSun(-14, -14, 18, True);
        DrawCloud(10, 10, $00F2EDE8);
      end;
    wkCloudy:
      begin
        DrawCloud(-6, -6, $00C2B7AE);
        DrawCloud(8, 10, $00F2EDE8);
      end;
    wkFog:
      begin
        DrawCloud(0, -10, $00F2EDE8);
        DrawFogLines;
      end;
    wkDrizzle:
      begin
        DrawCloud(0, -4, $00F2EDE8);
        DrawRain(3, 8, -22);
      end;
    wkRain:
      begin
        DrawCloud(0, -4, $00F2EDE8);
        DrawRain(3, 10, -22);
      end;
    wkShowers:
      begin
        DrawCloud(-2, -6, $00F2EDE8);
        DrawRain(2, 10, -14);
      end;
    wkSnow, wkSnowShowers:
      begin
        DrawCloud(0, -4, $00F2EDE8);
        DrawSnow(3, -26);
      end;
    wkThunder:
      begin
        DrawCloud(0, -10, $00C2B7AE);
        DrawBolt;
      end;
  else
    DrawCloud(0, 0, $00C2B7AE);
  end;
  ACanvas.Brush.Style := bsSolid;
  ACanvas.Pen.Style := psSolid;
  ACanvas.Pen.Width := 1;
end;

initialization
  GWeatherLock := TCriticalSection.Create;
  GScaledIcons := TObjectDictionary<string, TPngImage>.Create([doOwnsValues]);
  FillChar(GCached, SizeOf(GCached), 0);
  GCached.Kind := wkUnknown;
  GVersion := 0;
  GRefreshing := False;
  GRefreshPending := False;
  GLastError := '';
  WeatherConfig := TWeatherConfig.Create;
  WeatherConfig.Load;

finalization
  FreeWeatherIcons;
  GScaledIcons.Free;
  WeatherConfig.Free;
  GWeatherLock.Free;

end.
