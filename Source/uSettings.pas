unit uSettings;

// Persistence: pinned tiles (tiles.json) and usage counters (usage.json)
// Хранение: закреплённые плитки (tiles.json) и счётчики использования (usage.json)
// under %APPDATA%\StartMenuXE. Writes are atomic (tmp + MoveFileEx).
// в %APPDATA%\StartMenuXE. Запись атомарная (tmp + MoveFileEx).

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.IOUtils,
  System.JSON, System.Generics.Collections, System.Generics.Defaults, System.IniFiles,
  System.Win.Registry, uLang, uPaths;

type
  TTileSize = (tsSmall, tsLarge);

  TTileData = class
  public
    // Translation key (default tiles), empty otherwise
    // Ключ перевода (стандартные плитки), иначе пусто
    Key: string;
    Caption: string;
    // Path, "shell:...", "::{CLSID}" or a URI (ms-settings:)
    // Путь, "shell:...", "::{CLSID}" или URI (ms-settings:)
    Target: string;
    Params: string;
    Size: TTileSize;
    // Grid position in cells (0-based), -1 = not placed yet
    // Позиция в сетке в ячейках (с 0), -1 = ещё не размещена
    Col, Row: Integer;
    // Runtime: index in the system image list (-1 = unknown)
    // Во время работы: индекс в системном списке изображений (-1 = неизвестно)
    IconIndex: Integer;
    constructor Create(const ACaption, ATarget: string; ASize: TTileSize;
      const AParams: string = '');
    constructor CreateKey(const AKey, ATarget: string; ASize: TTileSize);
    function DisplayCaption: string;
  end;

  TTileStore = class
  private
    FItems: TObjectList<TTileData>;
    FFileName: string;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Load;
    procedure Save;
    procedure LoadDefaults;
    function IndexOfTarget(const ATarget: string): Integer;
    function Pin(const ACaption, ATarget: string; ASize: TTileSize;
      const AParams: string = ''): TTileData;
    procedure Unpin(AItem: TTileData);
    procedure Move(AFrom, ATo: Integer);
    // Number of columns required by the stored positions (0 = none)
    // Число столбцов, нужных для сохранённых позиций (0 = нет)
    function RequiredColumns: Integer;
    property Items: TObjectList<TTileData> read FItems;
  end;

  TUsageStore = class
  private
    FCounts: TDictionary<string, Integer>;
    FFileName: string;
    FDirty: Boolean;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Load;
    procedure Save;
    procedure Hit(const APath: string);
    function Count(const APath: string): Integer;
    // Returns the paths of the N most frequently used entries
    // Возвращает пути N самых часто используемых записей
    function Top(N: Integer): TArray<string>;
  end;

const
  QUICK_SLOTS = 10;

type
  // Application settings: settings.ini in the data folder (next to the exe)
  // Настройки приложения: settings.ini в папке данных (рядом с exe)
  TAppSettings = class
  public
    // Theme folder under Themes (default: Default)
    // Папка темы в Themes (по умолчанию: Default)
    Theme: string;
    // Smooth (animated) mouse-wheel scrolling of the tile grid
    // Плавная (анимированная) прокрутка плиток колесом мыши
    SmoothScroll: Boolean;
    // Rounded corners of the tiles
    // Скруглённые углы плиток
    RoundTiles: Boolean;
    // Rounded top corners of the left app list (the list, "All Programs" and
    // search form a single block; no inner cutouts)
    // Скруглённые верхние углы списка приложений слева (список, «Все программы»
    // и поиск — единый блок без внутренних вырезов)
    RoundList: Boolean;
    // Rounded corners of the Start menu window
    // Скруглённые углы окна «Пуск»
    RoundWindow: Boolean;
    // Rounded search field and bottom corners of the search area
    // Скруглённое поле поиска и нижние углы области поиска
    RoundSearch: Boolean;
    // Rounded buttons (power, more, quick launch)
    // Скруглённые кнопки (питание, дополнительно, быстрый доступ)
    RoundButtons: Boolean;
    // Gap (10 px) between the Start menu and the taskbar
    // Отступ (10 px) между меню «Пуск» и панелью задач
    GapFromTaskbar: Boolean;
    // Show the Start menu in the center of the monitor work area
    // Выводить меню «Пуск» по центру рабочей области монитора
    CenterMenu: Boolean;
    // Start menu opacity in percent (10..100, default 100 = opaque)
    // Непрозрачность меню «Пуск» в процентах (10..100, по умолчанию 100 — непрозрачно)
    Opacity: Integer;
    // Last window size (0 = default)
    // Последний размер окна (0 = по умолчанию)
    WindowWidth, WindowHeight: Integer;
    // Quick launch items at the bottom (10 slots): IDs like "documents", "control", "run"
    // or "custom|<path>" for a custom entry (shortcut/EXE). Empty slots are hidden;
    // if not all fit into the width, the remaining ones are hidden but still saved.
    // Быстрые элементы внизу (10 мест): ID вида "documents", "control", "run"
    // или "custom|<путь>" для своего элемента (ярлык/EXE). Пустые места скрыты;
    // если всё не помещается по ширине, остальные скрываются, но сохраняются.
    Quick: TStringList;
    constructor Create;
    destructor Destroy; override;
    procedure SetDefaultQuick;
    procedure Load;
    procedure Save;
    function FileName: string;
  end;

const
  // Allowed Start menu opacity range (percent)
  // Допустимый диапазон непрозрачности меню «Пуск» (проценты)
  OPACITY_MIN = 10;
  OPACITY_MAX = 100;

var
  // Created in the .dpr
  // Создаётся в .dpr
  AppSettings: TAppSettings;

function LocalDataDir: string;
function GetAutoStart: Boolean;
procedure SetAutoStart(AValue: Boolean);
procedure AtomicWriteText(const AFileName, AText: string);

implementation

function LocalDataDir: string;
begin
  Result := IncludeTrailingPathDelimiter(GetEnvironmentVariable('LOCALAPPDATA')) + 'StartMenuXE\';
  ForceDirectories(Result);
end;

procedure AtomicWriteText(const AFileName, AText: string);
var
  Tmp: string;
begin
  Tmp := AFileName + '.tmp';
  TFile.WriteAllText(Tmp, AText, TEncoding.UTF8);
  if not MoveFileEx(PChar(Tmp), PChar(AFileName), MOVEFILE_REPLACE_EXISTING or MOVEFILE_WRITE_THROUGH) then
    DeleteFile(PChar(Tmp));
end;

const
  RUN_KEY = 'Software\Microsoft\Windows\CurrentVersion\Run';
  RUN_NAME = 'StartMenuXE';

function GetAutoStart: Boolean;
var
  Reg: TRegistry;
begin
  Reg := TRegistry.Create(KEY_READ);
  try
    Reg.RootKey := HKEY_CURRENT_USER;
    Result := Reg.OpenKeyReadOnly(RUN_KEY) and Reg.ValueExists(RUN_NAME);
  finally
    Reg.Free;
  end;
end;

procedure SetAutoStart(AValue: Boolean);
var
  Reg: TRegistry;
begin
  Reg := TRegistry.Create(KEY_WRITE);
  try
    Reg.RootKey := HKEY_CURRENT_USER;
    if Reg.OpenKey(RUN_KEY, True) then
      if AValue then
        Reg.WriteString(RUN_NAME, '"' + ParamStr(0) + '"')
      else if Reg.ValueExists(RUN_NAME) then
        Reg.DeleteValue(RUN_NAME);
  finally
    Reg.Free;
  end;
end;

// TAppSettings

constructor TAppSettings.Create;
begin
  inherited;
  Theme := 'Default';
  SmoothScroll := True;
  RoundTiles := False;
  RoundList := False;
  RoundWindow := False;
  RoundSearch := False;
  RoundButtons := False;
  GapFromTaskbar := False;
  CenterMenu := False;
  Opacity := OPACITY_MAX;
  Quick := TStringList.Create;
  SetDefaultQuick;
end;

destructor TAppSettings.Destroy;
begin
  Quick.Free;
  inherited;
end;

procedure TAppSettings.SetDefaultQuick;
begin
  Quick.Clear;
  Quick.Add('documents');
  Quick.Add('control');
  Quick.Add('run');
  while Quick.Count < QUICK_SLOTS do Quick.Add('');
end;

function TAppSettings.FileName: string;
begin
  Result := DataDir + 'settings.ini';
end;

procedure TAppSettings.Load;
var
  Ini: TMemIniFile;
  I: Integer;
  V: string;
begin
  Ini := TMemIniFile.Create(FileName, TEncoding.UTF8);
  try
    Theme := Trim(Ini.ReadString('General', 'Theme', 'Default'));
    if Theme = '' then Theme := 'Default';
    SmoothScroll := Ini.ReadBool('General', 'SmoothScroll', True);
    RoundTiles := Ini.ReadBool('General', 'RoundTiles', False);
    RoundList := Ini.ReadBool('General', 'RoundList', False);
    RoundWindow := Ini.ReadBool('General', 'RoundWindow', False);
    RoundSearch := Ini.ReadBool('General', 'RoundSearch', False);
    RoundButtons := Ini.ReadBool('General', 'RoundButtons', False);
    GapFromTaskbar := Ini.ReadBool('General', 'GapFromTaskbar', False);
    CenterMenu := Ini.ReadBool('General', 'CenterMenu', False);
    Opacity := Ini.ReadInteger('General', 'Opacity', OPACITY_MAX);
    if Opacity < OPACITY_MIN then Opacity := OPACITY_MIN;
    if Opacity > OPACITY_MAX then Opacity := OPACITY_MAX;
    WindowWidth := Ini.ReadInteger('Window', 'Width', 0);
    WindowHeight := Ini.ReadInteger('Window', 'Height', 0);
    SetDefaultQuick;
    for I := 0 to QUICK_SLOTS - 1 do
    begin
      V := Trim(Ini.ReadString('Quick', 'Slot' + IntToStr(I), ''));
      if V <> '' then Quick[I] := V;
    end;
  finally
    Ini.Free;
  end;
end;

procedure TAppSettings.Save;
var
  Ini: TMemIniFile;
  I: Integer;
begin
  Ini := TMemIniFile.Create(FileName, TEncoding.UTF8);
  try
    Ini.WriteString('General', 'Theme', Theme);
    Ini.WriteBool('General', 'SmoothScroll', SmoothScroll);
    Ini.WriteBool('General', 'RoundTiles', RoundTiles);
    Ini.WriteBool('General', 'RoundList', RoundList);
    Ini.WriteBool('General', 'RoundWindow', RoundWindow);
    Ini.WriteBool('General', 'RoundSearch', RoundSearch);
    Ini.WriteBool('General', 'RoundButtons', RoundButtons);
    Ini.WriteBool('General', 'GapFromTaskbar', GapFromTaskbar);
    Ini.WriteBool('General', 'CenterMenu', CenterMenu);
    Ini.WriteInteger('General', 'Opacity', Opacity);
    Ini.WriteInteger('Window', 'Width', WindowWidth);
    Ini.WriteInteger('Window', 'Height', WindowHeight);
    for I := 0 to Quick.Count - 1 do
      Ini.WriteString('Quick', 'Slot' + IntToStr(I), Quick[I]);
    Ini.UpdateFile;
  finally
    Ini.Free;
  end;
end;

// TTileData

constructor TTileData.Create(const ACaption, ATarget: string; ASize: TTileSize;
  const AParams: string);
begin
  inherited Create;
  Caption := ACaption;
  Target := ATarget;
  Params := AParams;
  Size := ASize;
  Col := -1;
  Row := -1;
  IconIndex := -1;
end;

constructor TTileData.CreateKey(const AKey, ATarget: string; ASize: TTileSize);
begin
  Create('', ATarget, ASize);
  Key := AKey;
end;

function TTileData.DisplayCaption: string;
begin
  if Key <> '' then Result := Tr(Key) else Result := Caption;
end;

// TTileStore

constructor TTileStore.Create;
begin
  inherited;
  FItems := TObjectList<TTileData>.Create(True);
  FFileName := DataDir + 'tiles.json';
end;

destructor TTileStore.Destroy;
begin
  FItems.Free;
  inherited;
end;

procedure TTileStore.LoadDefaults;
begin
  FItems.Clear;
  FItems.Add(TTileData.CreateKey('TileComputer', 'shell:MyComputerFolder', tsLarge));
  FItems.Add(TTileData.CreateKey('TileDocuments', 'shell:Personal', tsLarge));
  FItems.Add(TTileData.CreateKey('TileDownloads', 'shell:Downloads', tsSmall));
  FItems.Add(TTileData.CreateKey('TilePictures', 'shell:My Pictures', tsSmall));
  FItems.Add(TTileData.CreateKey('TileMusic', 'shell:My Music', tsSmall));
  FItems.Add(TTileData.CreateKey('TileVideos', 'shell:My Video', tsSmall));
end;

// Migrates legacy dotted tile keys to the current PascalCase names.
// Переводит старые ключи плиток с точками в актуальные имена PascalCase.
function NormalizeTileKey(const AKey: string): string;
begin
  if SameText(AKey, 'tile.computer') then Result := 'TileComputer'
  else if SameText(AKey, 'tile.controlpanel') then Result := 'TileControlPanel'
  else if SameText(AKey, 'tile.settings') then Result := 'TileSettings'
  else if SameText(AKey, 'tile.documents') then Result := 'TileDocuments'
  else if SameText(AKey, 'tile.downloads') then Result := 'TileDownloads'
  else if SameText(AKey, 'tile.pictures') then Result := 'TilePictures'
  else if SameText(AKey, 'tile.music') then Result := 'TileMusic'
  else if SameText(AKey, 'tile.videos') then Result := 'TileVideos'
  else if SameText(AKey, 'tile.network') then Result := 'TileNetwork'
  else if SameText(AKey, 'tile.recycle') then Result := 'TileRecycle'
  else if SameText(AKey, 'tile.run') then Result := 'TileRun'
  else if SameText(AKey, 'tile.cmd') then Result := 'TileCmd'
  else if SameText(AKey, 'tile.taskmgr') then Result := 'TileTaskMgr'
  else if SameText(AKey, 'tile.devmgmt') then Result := 'TileDevMgmt'
  else if SameText(AKey, 'tile.appwiz') then Result := 'TileAppWiz'
  else if SameText(AKey, 'tile.admintools') then Result := 'TileAdminTools'
  else Result := AKey;
end;

procedure TTileStore.Load;
var
  Root: TJSONValue;
  Arr: TJSONArray;
  V: TJSONValue;
  O: TJSONObject;
  Sz, Key, NK: string;
  I: Integer;
  Changed, Migrated: Boolean;
begin
  Migrated := False;
  if not TFile.Exists(FFileName) then
  begin
    LoadDefaults;
    Save;
    Exit;
  end;
  FItems.Clear;
  try
    Root := TJSONObject.ParseJSONValue(TFile.ReadAllText(FFileName, TEncoding.UTF8));
    try
      if (Root is TJSONObject) and TJSONObject(Root).TryGetValue<TJSONArray>('tiles', Arr) then
        for V in Arr do
          if V is TJSONObject then
          begin
            O := TJSONObject(V);
            Sz := O.GetValue<string>('size', 'small');
            FItems.Add(TTileData.Create(
              O.GetValue<string>('caption', ''),
              O.GetValue<string>('target', ''),
              TTileSize(Ord(SameText(Sz, 'large'))),
              O.GetValue<string>('params', '')));
            Key := O.GetValue<string>('key', '');
            NK := NormalizeTileKey(Key);
            FItems.Last.Key := NK;
            if NK <> Key then Migrated := True;
            FItems.Last.Col := O.GetValue<Integer>('col', -1);
            FItems.Last.Row := O.GetValue<Integer>('row', -1);
          end;
    finally
      Root.Free;
    end;
  except
    FItems.Clear;
  end;
  // The former default tiles "Control Panel" and "Settings" are gone;
  // "Settings" now lives in "All Programs > System Tools".
  // Only automatically created tiles (with a key) are removed; user-pinned
  // entries without a key are kept.
  // Прежние стандартные плитки «Панель управления» и «Параметры» убраны;
  // «Параметры» теперь в «Все программы > Служебные».
  // Удаляются только автоматически созданные плитки (с ключом); закреплённые
  // вручную записи без ключа сохраняются.
  Changed := False;
  for I := FItems.Count - 1 downto 0 do
    if SameText(FItems[I].Key, 'TileControlPanel') or SameText(FItems[I].Key, 'TileSettings') then
    begin
      FItems.Delete(I);
      Changed := True;
    end;
  if Changed or Migrated then Save;
  if FItems.Count = 0 then
    LoadDefaults;
end;

procedure TTileStore.Save;
var
  Root, O: TJSONObject;
  Arr: TJSONArray;
  T: TTileData;
begin
  Root := TJSONObject.Create;
  try
    Arr := TJSONArray.Create;
    Root.AddPair('version', TJSONNumber.Create(1));
    Root.AddPair('tiles', Arr);
    for T in FItems do
    begin
      O := TJSONObject.Create;
      O.AddPair('key', T.Key);
      O.AddPair('caption', T.Caption);
      O.AddPair('target', T.Target);
      O.AddPair('params', T.Params);
      if T.Size = tsLarge then O.AddPair('size', 'large') else O.AddPair('size', 'small');
      if (T.Col >= 0) and (T.Row >= 0) then
      begin
        O.AddPair('col', TJSONNumber.Create(T.Col));
        O.AddPair('row', TJSONNumber.Create(T.Row));
      end;
      Arr.AddElement(O);
    end;
    AtomicWriteText(FFileName, Root.ToJSON);
  finally
    Root.Free;
  end;
end;

function TTileStore.IndexOfTarget(const ATarget: string): Integer;
var
  I: Integer;
begin
  for I := 0 to FItems.Count - 1 do
    if SameText(FItems[I].Target, ATarget) then Exit(I);
  Result := -1;
end;

function TTileStore.Pin(const ACaption, ATarget: string; ASize: TTileSize;
  const AParams: string): TTileData;
var
  I: Integer;
begin
  I := IndexOfTarget(ATarget);
  if I >= 0 then Exit(FItems[I]);
  Result := TTileData.Create(ACaption, ATarget, ASize, AParams);
  FItems.Add(Result);
  Save;
end;

procedure TTileStore.Unpin(AItem: TTileData);
begin
  FItems.Remove(AItem);
  Save;
end;

procedure TTileStore.Move(AFrom, ATo: Integer);
begin
  if (AFrom = ATo) or (AFrom < 0) or (ATo < 0) or
     (AFrom >= FItems.Count) or (ATo >= FItems.Count) then Exit;
  FItems.Move(AFrom, ATo);
  Save;
end;

function TTileStore.RequiredColumns: Integer;
var
  T: TTileData;
  W: Integer;
begin
  Result := 0;
  for T in FItems do
    if (T.Col >= 0) and (T.Row >= 0) then
    begin
      if T.Size = tsLarge then W := 2 else W := 1;
      if T.Col + W > Result then Result := T.Col + W;
    end;
end;

// TUsageStore

constructor TUsageStore.Create;
begin
  inherited;
  FCounts := TDictionary<string, Integer>.Create;
  FFileName := DataDir + 'usage.json';
end;

destructor TUsageStore.Destroy;
begin
  if FDirty then Save;
  FCounts.Free;
  inherited;
end;

procedure TUsageStore.Load;
var
  Root: TJSONValue;
  P: TJSONPair;
begin
  FCounts.Clear;
  if not TFile.Exists(FFileName) then Exit;
  try
    Root := TJSONObject.ParseJSONValue(TFile.ReadAllText(FFileName, TEncoding.UTF8));
    try
      if Root is TJSONObject then
        for P in TJSONObject(Root) do
          if P.JsonValue is TJSONNumber then
            FCounts.AddOrSetValue(P.JsonString.Value, TJSONNumber(P.JsonValue).AsInt);
    finally
      Root.Free;
    end;
  except
    FCounts.Clear;
  end;
end;

procedure TUsageStore.Save;
var
  Root: TJSONObject;
  P: TPair<string, Integer>;
begin
  Root := TJSONObject.Create;
  try
    for P in FCounts do
      Root.AddPair(P.Key, TJSONNumber.Create(P.Value));
    AtomicWriteText(FFileName, Root.ToJSON);
    FDirty := False;
  finally
    Root.Free;
  end;
end;

procedure TUsageStore.Hit(const APath: string);
var
  K: string;
  N: Integer;
begin
  K := LowerCase(APath);
  if not FCounts.TryGetValue(K, N) then N := 0;
  FCounts.AddOrSetValue(K, N + 1);
  FDirty := True;
  Save;
end;

function TUsageStore.Count(const APath: string): Integer;
begin
  if not FCounts.TryGetValue(LowerCase(APath), Result) then Result := 0;
end;

function TUsageStore.Top(N: Integer): TArray<string>;
var
  L: TList<TPair<string, Integer>>;
  P: TPair<string, Integer>;
  I: Integer;
begin
  L := TList<TPair<string, Integer>>.Create;
  try
    for P in FCounts do L.Add(P);
    L.Sort(TComparer<TPair<string, Integer>>.Construct(
      function(const A, B: TPair<string, Integer>): Integer
      begin
        Result := B.Value - A.Value;
      end));
    if N > L.Count then N := L.Count;
    SetLength(Result, N);
    for I := 0 to N - 1 do Result[I] := L[I].Key;
  finally
    L.Free;
  end;
end;

end.
