unit uProgramCache;

// Start menu program list.
//
// Caching strategy
// ----------------
// 1. At startup the tree is loaded from %LOCALAPPDATA%\StartMenuXE\programs.cache
// (a text file, a few milliseconds) -> the menu is usable immediately.
// 2. A background thread (low priority) rescans both "Programs" folders, warms
// the icon cache, writes the cache back and passes the finished tree to the UI
// thread via a window message. The UI thread swaps the pointer; there are no
// shared mutable structures.
// 3. Afterwards the same thread watches both folders via FindFirstChangeNotification
// (no polling). Changes are debounced and trigger a rescan.
// 4. Icons: only system image list indices (no bitmap copying). A thread-safe
// dictionary path -> index prevents duplicate shell calls.
// Список программ меню «Пуск».
//
// Стратегия кэширования
// ---------------------
// 1. При запуске дерево загружается из %LOCALAPPDATA%\StartMenuXE\programs.cache
// (текстовый файл, несколько миллисекунд) -> меню сразу доступно.
// 2. Фоновый поток (низкий приоритет) заново сканирует обе папки "Programs",
// прогревает кэш значков, записывает кэш обратно и передаёт готовое дерево
// потоку интерфейса через оконное сообщение. Поток интерфейса подменяет
// указатель; общих изменяемых структур нет.
// 3. Затем тот же поток следит за обеими папками через FindFirstChangeNotification
// (без опроса). Изменения объединяются с задержкой и запускают повторное сканирование.
// 4. Значки: только индексы системного списка изображений (без копирования
// битмапов). Потокобезопасный словарь путь -> индекс предотвращает повторные
// вызовы оболочки.

interface

uses
  Winapi.Windows, Winapi.Messages, Winapi.ActiveX, Winapi.ShellAPI, Winapi.ShlObj,
  Winapi.PropKey, System.Math, System.SysUtils, System.Classes, System.IOUtils,
  System.SyncObjs, System.Generics.Collections, System.Generics.Defaults,
  uSettings, uShellUtils, uLang;

const
  WM_TREE_READY = WM_APP + 41;
  WM_DESKTOP_READY = WM_APP + 42;

type
  TAppNode = class
  public
    Name: string;
    LowerName: string;
    // .lnk/.url or the first folder path / .lnk/.url или первый путь папки
    Path: string;
    // Command-line parameters for virtual search entries (e.g. control.exe applets)
    // Параметры командной строки виртуальных записей поиска (напр. апплеты control.exe)
    Params: string;
    // Icon source when it differs from Path; empty = Path
    // Источник значка, если он отличается от Path; пусто = Path
    IconTarget: string;
    // Lower-case search aliases separated by ';' / Псевдонимы поиска в нижнем регистре через ';'
    Keywords: string;
    // Search-only virtual entry (curated Control Panel applets): no .lnk, only Open
    // Виртуальная запись только для поиска (апплеты Панели управления): без .lnk, только «Открыть»
    SearchOnly: Boolean;
    IsFolder: Boolean;
    Children: TObjectList<TAppNode>;
    constructor Create(const AName, APath: string; AIsFolder: Boolean);
    destructor Destroy; override;
    function FindChild(const AName: string; AFolder: Boolean): TAppNode;
    function RemoveDescendant(ANode: TAppNode): Boolean;
    procedure SortRecursive;
  end;

  TScanThread = class;

  TProgramCache = class
  private
    FWnd: HWND;
    FRoot: TAppNode;
    FFlat: TList<TAppNode>;
    FByPath: TDictionary<string, TAppNode>;
    // Shortcuts from the Desktop (including its subfolders) - search only
    // Ярлыки с рабочего стола (включая подпапки) — только для поиска
    FDesktop: TObjectList<TAppNode>;
    // Curated Control Panel applets - virtual, search only (not in FRoot/cache)
    // Отобранные апплеты Панели управления — виртуальные, только для поиска (не в FRoot/кэше)
    FControlPanel: TObjectList<TAppNode>;
    // Lower-case names of virtual search entries (to skip duplicate Desktop shortcuts)
    // Имена виртуальных записей поиска в нижнем регистре (для отсева дубликатов ярлыков стола)
    FVirtualNames: TDictionary<string, Byte>;
    // Aliases by lower-case entry name, so a real Start menu shortcut that
    // replaces an identical curated entry keeps its search aliases
    // Псевдонимы по имени в нижнем регистре: реальный ярлык «Главного меню»,
    // заменяющий одноимённый апплет, сохраняет его псевдонимы поиска
    FCpAliases: TDictionary<string, string>;
    // Lower-case names of program list entries (to skip duplicates in search)
    // Имена записей списка программ в нижнем регистре (для отсева дубликатов в поиске)
    FNames: TDictionary<string, Byte>;
    FThread: TScanThread;
    FOnChanged: TNotifyEvent;
    procedure WndProc(var Msg: TMessage);
    procedure BuildControlPanel;
    procedure Adopt(ANewRoot: TAppNode);
    procedure AdoptDesktop(ANewDesktop: TObjectList<TAppNode>);
    procedure Rebuild;
    procedure Index(ANode: TAppNode);
    procedure LoadFromDisk;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Start;
    procedure Rescan;
    // Removes an entry from the tree immediately (after deletion); references become invalid
    // Немедленно удаляет запись из дерева (после удаления); ссылки на неё становятся недействительными
    procedure RemoveNode(ANode: TAppNode);
    function Search(const AQuery: string; AUsage: TUsageStore): TList<TAppNode>;
    function FindByPath(const APath: string): TAppNode;
    property Root: TAppNode read FRoot;
    property OnChanged: TNotifyEvent read FOnChanged write FOnChanged;
  end;

  TScanThread = class(TThread)
  private
    FOwnerWnd: HWND;
    FStop, FRescan: TEvent;
    procedure DoScan;
    procedure DoDesktopScan;
  protected
    procedure Execute; override;
  public
    constructor Create(AOwnerWnd: HWND);
    destructor Destroy; override;
    procedure RequestStop;
    procedure RequestRescan;
  end;

// Thread-safe icon index cache (target -> system image list index).
// Потокобезопасный кэш индексов значков (цель -> индекс системного списка изображений).
function CachedIconIndex(const ATarget: string): Integer;

function CacheFileName: string;
function ProgramsDirs: TArray<string>;

implementation

const
  // Remember failures only briefly: on the very first access (e.g. during the
  // background scan) the shell sometimes returns -1 and then the correct icon
  // right after. If remembered permanently, the tile would stay empty forever.
  // Неудачи запоминаем ненадолго: при самом первом обращении (например, во время
  // фонового сканирования) оболочка иногда возвращает -1, а затем сразу верный
  // значок. При постоянном запоминании плитка осталась бы пустой навсегда.
  ICON_MISS_RETRY_MS = 2000;

var
  GIconLock: TCriticalSection;
  GIcons: TDictionary<string, Integer>;
  // Target -> GetTickCount of the failed attempt / Цель -> GetTickCount неудачной попытки
  GIconMiss: TDictionary<string, Cardinal>;

function CachedIconIndex(const ATarget: string): Integer;
var
  K: string;
  MissTick: Cardinal;
begin
  K := LowerCase(ATarget);
  GIconLock.Enter;
  try
    if GIcons.TryGetValue(K, Result) then Exit;
    if GIconMiss.TryGetValue(K, MissTick) and (GetTickCount - MissTick < ICON_MISS_RETRY_MS) then
      Exit(-1);
  finally
    GIconLock.Leave;
  end;
  // Outside the lock (may take a while) / Вне блокировки (может занять время)
  Result := IconIndexForTarget(ATarget);
  GIconLock.Enter;
  try
    if Result >= 0 then
    begin
      GIcons.AddOrSetValue(K, Result);
      GIconMiss.Remove(K);
    end
    else
      GIconMiss.AddOrSetValue(K, GetTickCount);
  finally
    GIconLock.Leave;
  end;
end;

function CacheFileName: string;
begin
  Result := LocalDataDir + 'programs.cache';
end;

function ProgramsDirs: TArray<string>;
var
  PD, AD: string;
begin
  PD := GetEnvironmentVariable('ProgramData');
  AD := GetEnvironmentVariable('APPDATA');
  SetLength(Result, 2);
  Result[0] := IncludeTrailingPathDelimiter(AD) + 'Microsoft\Windows\Start Menu\Programs\';
  Result[1] := IncludeTrailingPathDelimiter(PD) + 'Microsoft\Windows\Start Menu\Programs\';
end;

// Desktop folders: the user's Desktop (may be redirected to OneDrive by the
// shell) and the shared Desktop. Search looks for shortcuts in both, including
// all subfolders.
// Папки рабочего стола: рабочий стол пользователя (оболочка может перенести его
// в OneDrive) и общий рабочий стол. Поиск ищет ярлыки в обеих, включая все подпапки.
function DesktopDirs: TArray<string>;
var
  Buf: array[0..MAX_PATH] of Char;
  D: string;
  I: Integer;
begin
  Result := nil;
  if SHGetSpecialFolderPath(0, @Buf[0], CSIDL_DESKTOPDIRECTORY, False) then
    Result := Result + [IncludeTrailingPathDelimiter(string(Buf))];
  if SHGetSpecialFolderPath(0, @Buf[0], CSIDL_COMMON_DESKTOPDIRECTORY, False) then
  begin
    D := IncludeTrailingPathDelimiter(string(Buf));
    if D <> '' then
    begin
      for I := 0 to High(Result) do
        if SameText(Result[I], D) then Exit;
      Result := Result + [D];
    end;
  end;
end;

// TAppNode

constructor TAppNode.Create(const AName, APath: string; AIsFolder: Boolean);
begin
  inherited Create;
  Name := AName;
  // Case-insensitive search / Поиск без учёта регистра
  LowerName := AName.ToLowerInvariant;
  Path := APath;
  IsFolder := AIsFolder;
  if AIsFolder then Children := TObjectList<TAppNode>.Create(True);
end;

destructor TAppNode.Destroy;
begin
  Children.Free;
  inherited;
end;

function TAppNode.FindChild(const AName: string; AFolder: Boolean): TAppNode;
var
  N: TAppNode;
begin
  if Children <> nil then
    for N in Children do
      if (N.IsFolder = AFolder) and SameText(N.Name, AName) then Exit(N);
  Result := nil;
end;

function TAppNode.RemoveDescendant(ANode: TAppNode): Boolean;
var
  N: TAppNode;
begin
  Result := False;
  if Children = nil then Exit;
  if Children.Remove(ANode) >= 0 then Exit(True);
  for N in Children do
    if N.RemoveDescendant(ANode) then Exit(True);
end;

procedure TAppNode.SortRecursive;
var
  N: TAppNode;
begin
  if Children = nil then Exit;
  Children.Sort(TComparer<TAppNode>.Construct(
    function(const A, B: TAppNode): Integer
    begin
      if A.IsFolder <> B.IsFolder then
        // Apps first, then folders / Сначала приложения, затем папки
        Result := Ord(A.IsFolder) - Ord(B.IsFolder)
      else
        Result := CompareText(A.Name, B.Name);
    end));
  for N in Children do N.SortRecursive;
end;

// Scan helpers (run in the background thread, touch only local data)
// Вспомогательные функции сканирования (работают в фоновом потоке, только локальные данные)

procedure ScanDir(const ADir: string; ANode: TAppNode; AStop: TEvent);
var
  SR: TSearchRec;
  Sub, Leaf: TAppNode;
  Ext, Nm, DN, Suf: string;
begin
  if FindFirst(ADir + '*', faAnyFile, SR) <> 0 then Exit;
  try
    repeat
      if AStop.WaitFor(0) = wrSignaled then Exit;
      if (SR.Name = '.') or (SR.Name = '..') then Continue;
      // desktop.ini etc. / desktop.ini и т. п.
      if SR.Attr and (faHidden or faSysFile) <> 0 then Continue;
      if SR.Attr and faDirectory <> 0 then
      begin
        // Display name: 1. language file, 2. localized directory name without "— Windows"
        // Отображаемое имя: 1. языковой файл, 2. локализованное имя каталога без "— Windows"
        DN := FolderCaption(SR.Name);
        if DN = '' then
        begin
          DN := GetLocalizedName(ADir + SR.Name);
          if DN = '' then DN := SR.Name;
          // The language file can also rename the displayed name
          // Языковой файл может переименовать и отображаемое имя
          Nm := FolderCaption(DN);
          if Nm <> '' then DN := Nm
          else
          for Suf in [' — Windows', ' - Windows'] do
            if (Length(DN) > Length(Suf)) and SameText(Copy(DN, Length(DN) - Length(Suf) + 1, MaxInt), Suf) then
              DN := Copy(DN, 1, Length(DN) - Length(Suf));
        end;
        Sub := ANode.FindChild(DN, True);
        if Sub = nil then
        begin
          Sub := TAppNode.Create(DN, ADir + SR.Name, True);
          ANode.Children.Add(Sub);
        end;
        ScanDir(ADir + SR.Name + '\', Sub, AStop);
      end
      else
      begin
        Ext := LowerCase(ExtractFileExt(SR.Name));
        if (Ext = '.lnk') or (Ext = '.url') or (Ext = '.appref-ms') then
        begin
          // Localized display names (desktop.ini [LocalizedFileNames] -> e.g. "Task Manager")
          // Локализованные отображаемые имена (desktop.ini [LocalizedFileNames] -> напр. "Диспетчер задач")
          Nm := GetLocalizedName(ADir + SR.Name);
          if SameText(ExtractFileExt(Nm), Ext) then Nm := ChangeFileExt(Nm, '');
          if Nm = '' then Nm := ChangeFileExt(SR.Name, '');
          // User before all users / Пользователь раньше общих
          if ANode.FindChild(Nm, False) = nil then
          begin
            Leaf := TAppNode.Create(Nm, ADir + SR.Name, False);
            ANode.Children.Add(Leaf);
          end;
        end;
      end;
    until FindNext(SR) <> 0;
  finally
    FindClose(SR);
  end;
end;

procedure PruneEmpty(ANode: TAppNode);
var
  I: Integer;
begin
  if ANode.Children = nil then Exit;
  for I := ANode.Children.Count - 1 downto 0 do
    if ANode.Children[I].IsFolder then
    begin
      PruneEmpty(ANode.Children[I]);
      if ANode.Children[I].Children.Count = 0 then ANode.Children.Delete(I);
    end;
end;

procedure CollectNames(ANode: TAppNode; ADict: TDictionary<string, Byte>);
var
  N: TAppNode;
begin
  if ANode.LowerName <> '' then ADict.AddOrSetValue(ANode.LowerName, 1);
  if ANode.Children = nil then Exit;
  for N in ANode.Children do CollectNames(N, ADict);
end;

// Packaged (UWP) apps and registered desktop apps are not files in the Start
// Menu folders: Windows exposes them through the virtual "AppsFolder" shell
// namespace. Only entries with a real AppUserModelID are added; ordinary
// shortcuts (their AUMID is a path), the system Settings app and Bing Weather
// are skipped - Settings/Weather already have our own entries.
// Пакетные (UWP) и зарегистрированные классические приложения не лежат файлами
// в папках «Главного меню»: Windows показывает их через виртуальное
// пространство имён «AppsFolder». Добавляются только элементы с настоящим
// AppUserModelID; обычные ярлыки (их AUMID — путь), системные «Параметры» и
// погода Bing пропускаются — для «Параметров» и погоды у нас свои пункты.
procedure AddStartApps(ARoot: TAppNode; AStop: TEvent);
const
  APPS_FOLDER = 'shell:::{4234d49b-0245-4df3-b780-3893943456e1}';
  SKIP_SETTINGS = 'windows.immersivecontrolpanel_';
  SKIP_WEATHER = 'Microsoft.BingWeather_';
  // Shell-generated IDs for ordinary shortcuts (already scanned as .lnk)
  // Сгенерированные оболочкой ID обычных ярлыков (уже просканированы как .lnk)
  SKIP_AUTOGEN = 'Microsoft.AutoGenerated.';
var
  Desk, Fld: IShellFolder;
  Enum: IEnumIDList;
  RootPidl, Pidl: PItemIDList;
  Fetched, Attr: ULONG;
  Item: IShellItem2;
  IdPtr, NamePtr: LPWSTR;
  Id, AppName, Lower: string;
  Names: TDictionary<string, Byte>;
begin
  if (ARoot = nil) or Failed(SHGetDesktopFolder(Desk)) then Exit;
  RootPidl := nil;
  Attr := 0;
  if Failed(SHParseDisplayName(PChar(APPS_FOLDER), nil, RootPidl, 0, Attr)) or
     (RootPidl = nil) then Exit;
  try
    if Failed(Desk.BindToObject(RootPidl, nil, IShellFolder, Fld)) then Exit;
  finally
    CoTaskMemFree(RootPidl);
  end;
  if Failed(Fld.EnumObjects(0, SHCONTF_NONFOLDERS, Enum)) then Exit;
  Names := TDictionary<string, Byte>.Create;
  try
    CollectNames(ARoot, Names);
    while (AStop.WaitFor(0) <> wrSignaled) and
          (Enum.Next(1, Pidl, Fetched) = 0) and (Fetched = 1) do
    try
      Item := nil;
      if Failed(SHCreateItemWithParent(nil, Fld, Pidl, IID_IShellItem2, Item)) then
        Continue;
      IdPtr := nil;
      if Failed(Item.GetString(PKEY_AppUserModel_ID, IdPtr)) or (IdPtr = nil) then
        Continue;
      try
        Id := IdPtr;
      finally
        CoTaskMemFree(IdPtr);
      end;
      // Paths/CLSID paths/URLs are ordinary shortcuts that were scanned already
      // Пути/CLSID-пути/URL — обычные ярлыки, уже просканированные
      if (Id = '') or (Id[1] = '{') then Continue;
      if (Pos('\', Id) > 0) or (Pos('/', Id) > 0) or (Pos(':', Id) > 0) or
         (Pos(';', Id) > 0) then Continue;
      if SameText(Copy(Id, 1, Length(SKIP_AUTOGEN)), SKIP_AUTOGEN) then Continue;
      if SameText(Copy(Id, 1, Length(SKIP_SETTINGS)), SKIP_SETTINGS) then Continue;
      if SameText(Copy(Id, 1, Length(SKIP_WEATHER)), SKIP_WEATHER) then Continue;
      NamePtr := nil;
      if Failed(Item.GetDisplayName(SIGDN_NORMALDISPLAY, NamePtr)) or (NamePtr = nil) then
        Continue;
      try
        AppName := Trim(NamePtr);
      finally
        CoTaskMemFree(NamePtr);
      end;
      if AppName = '' then Continue;
      Lower := AppName.ToLowerInvariant;
      // Same name already in the Start Menu folders -> no duplicate
      // Такое имя уже есть в папках «Главного меню» -> без дубликата
      if Names.ContainsKey(Lower) then Continue;
      Names.Add(Lower, 1);
      ARoot.Children.Add(TAppNode.Create(AppName, 'shell:AppsFolder\' + Id, False));
    finally
      CoTaskMemFree(Pidl);
    end;
  finally
    Names.Free;
  end;
end;

procedure WarmIcons(ANode: TAppNode; AStop: TEvent);
var
  N: TAppNode;
begin
  if ANode.Children = nil then Exit;
  for N in ANode.Children do
  begin
    if AStop.WaitFor(0) = wrSignaled then Exit;
    if N.IsFolder then WarmIcons(N, AStop) else CachedIconIndex(N.Path);
  end;
end;

// Desktop shortcuts for search: .lnk/.url/.appref-ms in the Desktop folders and
// all their subfolders. Depth and item count are capped so a junction loop or a
// huge folder can never stall the scan.
// Ярлыки рабочего стола для поиска: .lnk/.url/.appref-ms в папках рабочего
// стола и всех их подпапках. Глубина и число элементов ограничены, чтобы цикл
// из junction-ссылок или огромная папка не могли затормозить сканирование.
const
  DESKTOP_MAX_DEPTH = 8;
  DESKTOP_MAX_ITEMS = 1000;

procedure ScanDesktopDir(const ADir: string; ADepth: Integer;
  AList: TObjectList<TAppNode>; ANames: TDictionary<string, Byte>; AStop: TEvent);
var
  SR: TSearchRec;
  Ext, Nm, Full, Lower: string;
begin
  if ADepth > DESKTOP_MAX_DEPTH then Exit;
  if FindFirst(ADir + '*', faAnyFile, SR) <> 0 then Exit;
  try
    repeat
      if AStop.WaitFor(0) = wrSignaled then Exit;
      if AList.Count >= DESKTOP_MAX_ITEMS then Exit;
      if (SR.Name = '.') or (SR.Name = '..') then Continue;
      // desktop.ini etc. / desktop.ini и т. п.
      if SR.Attr and (faHidden or faSysFile) <> 0 then Continue;
      Full := ADir + SR.Name;
      if SR.Attr and faDirectory <> 0 then
        ScanDesktopDir(Full + '\', ADepth + 1, AList, ANames, AStop)
      else
      begin
        Ext := LowerCase(ExtractFileExt(SR.Name));
        if (Ext = '.lnk') or (Ext = '.url') or (Ext = '.appref-ms') then
        begin
          Nm := GetLocalizedName(Full);
          if SameText(ExtractFileExt(Nm), Ext) then Nm := ChangeFileExt(Nm, '');
          if Nm = '' then Nm := ChangeFileExt(SR.Name, '');
          Lower := Nm.ToLowerInvariant;
          if Lower = '' then Continue;
          // The user's Desktop is scanned first: its item wins over the shared one
          // Сначала сканируется рабочий стол пользователя: его запись важнее общей
          if ANames.ContainsKey(Lower) then Continue;
          ANames.Add(Lower, 1);
          AList.Add(TAppNode.Create(Nm, Full, False));
          CachedIconIndex(Full);
        end;
      end;
    until FindNext(SR) <> 0;
  finally
    FindClose(SR);
  end;
end;

procedure ScanDesktop(AList: TObjectList<TAppNode>; AStop: TEvent);
var
  Names: TDictionary<string, Byte>;
  D: string;
begin
  Names := TDictionary<string, Byte>.Create;
  try
    for D in DesktopDirs do
      if DirectoryExists(D) then
        ScanDesktopDir(D, 0, AList, Names, AStop);
  finally
    Names.Free;
  end;
end;

procedure WriteNode(ANode: TAppNode; ADepth: Integer; SB: TStringBuilder);
var
  N: TAppNode;
begin
  if ANode.Children = nil then Exit;
  for N in ANode.Children do
  begin
    SB.Append(ADepth).Append(#9);
    if N.IsFolder then SB.Append('F') else SB.Append('A');
    SB.Append(#9).Append(N.Name).Append(#9).Append(N.Path).Append(#10);
    if N.IsFolder then WriteNode(N, ADepth + 1, SB);
  end;
end;

// TScanThread

constructor TScanThread.Create(AOwnerWnd: HWND);
begin
  inherited Create(True);
  FOwnerWnd := AOwnerWnd;
  FStop := TEvent.Create(nil, True, False, '');
  FRescan := TEvent.Create(nil, False, False, '');
  Priority := tpLower;
end;

destructor TScanThread.Destroy;
begin
  FStop.Free;
  FRescan.Free;
  inherited;
end;

procedure TScanThread.RequestStop;
begin
  FStop.SetEvent;
end;

procedure TScanThread.RequestRescan;
begin
  FRescan.SetEvent;
end;

// Virtual "Settings" entry (ms-settings:) in the Windows "System Tools" folder.
// The folder is called "Служебные"/"Systemprogramme" depending on the language; it is
// recognized by its displayed name or its directory name. No entry is added to the
// real Start menu shortcut, so Windows itself stays unchanged.
// Виртуальная запись «Параметры» (ms-settings:) в папке Windows "System Tools".
// Папка называется «Служебные»/"Systemprogramme" в зависимости от языка; она
// распознаётся по отображаемому или по имени каталога. В настоящий ярлык меню
// «Пуск» запись не добавляется, чтобы сама Windows оставалась неизменной.
procedure AddSettingsEntry(ARoot: TAppNode);
var
  N, Folder: TAppNode;
  Cap: string;
begin
  Folder := nil;
  Cap := FolderCaption('System Tools');
  if Cap = '' then Cap := 'System Tools';
  for N in ARoot.Children do
    if N.IsFolder and (SameText(N.Name, Cap) or
      SameText(ExtractFileName(ExcludeTrailingPathDelimiter(N.Path)), 'System Tools')) then
    begin
      Folder := N;
      Break;
    end;
  if Folder = nil then Exit;
  Cap := Tr('TileSettings');
  if Folder.FindChild(Cap, False) = nil then
    Folder.Children.Add(TAppNode.Create(Cap, 'ms-settings:', False));
end;

// Virtual "Weather" entry (weather:) at the top level of the program list.
// It has no file: the Start menu form opens the weather form for this target.
// Виртуальная запись «Погода» (weather:) в корне списка программ.
// У неё нет файла: форма меню открывает форму погоды для этой цели.
procedure AddWeatherEntry(ARoot: TAppNode);
var
  Cap: string;
  N: TAppNode;
begin
  Cap := Tr('Weather');
  if Cap = '' then Cap := 'Weather';
  // Find by target, not by name: the cached name may be in another language
  // Искать по цели, а не по имени: имя в кэше может быть на другом языке
  for N in ARoot.Children do
    if SameText(N.Path, 'weather:') then
    begin
      if not SameText(N.Name, Cap) then
      begin
        N.Name := Cap;
        N.LowerName := Cap.ToLowerInvariant;
      end;
      Exit;
    end;
  ARoot.Children.Add(TAppNode.Create(Cap, 'weather:', False));
end;

procedure TScanThread.DoScan;
var
  Root: TAppNode;
  D: string;
  SB: TStringBuilder;
begin
  Root := TAppNode.Create('', '', True);
  try
    for D in ProgramsDirs do
      if DirectoryExists(D) then ScanDir(D, Root, FStop);
    AddStartApps(Root, FStop);
    if FStop.WaitFor(0) = wrSignaled then
    begin
      FreeAndNil(Root);
      Exit;
    end;
    AddSettingsEntry(Root);
    AddWeatherEntry(Root);
    PruneEmpty(Root);
    Root.SortRecursive;
    WarmIcons(Root, FStop);
    SB := TStringBuilder.Create;
    try
      WriteNode(Root, 0, SB);
      try
        AtomicWriteText(CacheFileName, SB.ToString);
      except
        // The cache is optional / Кэш необязателен
      end;
    finally
      SB.Free;
    end;
    // Ownership passes to the UI thread / Владение переходит потоку интерфейса
    if not PostMessage(FOwnerWnd, WM_TREE_READY, 0, LPARAM(Root)) then
      FreeAndNil(Root)
    else
      Root := nil;
  except
    Root.Free;
  end;
end;

procedure TScanThread.DoDesktopScan;
var
  List: TObjectList<TAppNode>;
begin
  List := TObjectList<TAppNode>.Create(True);
  try
    ScanDesktop(List, FStop);
    if FStop.WaitFor(0) = wrSignaled then
    begin
      List.Free;
      Exit;
    end;
    List.Sort(TComparer<TAppNode>.Construct(
      function(const A, B: TAppNode): Integer
      begin
        Result := CompareText(A.Name, B.Name);
      end));
    if not PostMessage(FOwnerWnd, WM_DESKTOP_READY, 0, LPARAM(List)) then
      List.Free
    else
      List := nil;
  except
    List.Free;
  end;
end;

procedure TScanThread.Execute;
const
  MAX_NOTIFY = 4;   // 2 Programs folders + user/public Desktop / 2 папки «Программы» + рабочие столы
var
  H: array[0..MAX_NOTIFY + 1] of THandle;
  Notify: array[0..MAX_NOTIFY - 1] of THandle;
  IsDesktop: array[0..MAX_NOTIFY - 1] of Boolean;
  Dirs, Desktop: TArray<string>;
  I, N, R, Count, AIdx: Integer;
begin
  CoInitializeEx(nil, COINIT_APARTMENTTHREADED);
  try
    Count := 0;
    for I := 0 to MAX_NOTIFY - 1 do
    begin
      Notify[I] := INVALID_HANDLE_VALUE;
      IsDesktop[I] := False;
    end;
    Dirs := ProgramsDirs;
    for I := 0 to High(Dirs) do
      if (Count < MAX_NOTIFY) and DirectoryExists(Dirs[I]) then
      begin
        Notify[Count] := FindFirstChangeNotification(PChar(Dirs[I]), True,
          FILE_NOTIFY_CHANGE_FILE_NAME or FILE_NOTIFY_CHANGE_DIR_NAME or FILE_NOTIFY_CHANGE_LAST_WRITE);
        Inc(Count);
      end;
    Desktop := DesktopDirs;
    for I := 0 to High(Desktop) do
      if (Count < MAX_NOTIFY) and DirectoryExists(Desktop[I]) then
      begin
        Notify[Count] := FindFirstChangeNotification(PChar(Desktop[I]), True,
          FILE_NOTIFY_CHANGE_FILE_NAME or FILE_NOTIFY_CHANGE_DIR_NAME or FILE_NOTIFY_CHANGE_LAST_WRITE);
        IsDesktop[Count] := True;
        Inc(Count);
      end;
    try
      DoScan;
      DoDesktopScan;
      while not Terminated do
      begin
        N := 0;
        H[N] := FStop.Handle; Inc(N);
        H[N] := FRescan.Handle; Inc(N);
        for I := 0 to Count - 1 do
          if Notify[I] <> INVALID_HANDLE_VALUE then
          begin
            H[N] := Notify[I];
            Inc(N);
          end;
        R := WaitForMultipleObjects(N, @H[0], False, INFINITE);
        if R = WAIT_OBJECT_0 then Break;
        if R = WAIT_FAILED then Break;
        // Debounce: installers write many files in a row
        // Задержка: установщики записывают много файлов подряд
        if FStop.WaitFor(1500) = wrSignaled then Break;
        AIdx := Integer(R - WAIT_OBJECT_0) - 2;   // 1 = manual rescan, >= 2 = folder notify
        for I := 0 to Count - 1 do
          if Notify[I] <> INVALID_HANDLE_VALUE then FindNextChangeNotification(Notify[I]);
        if R = WAIT_OBJECT_0 + 1 then
        begin
          DoScan;
          DoDesktopScan;
        end
        // Desktop change: only the (cheap) desktop list is rebuilt, not the whole tree
        // Изменение на рабочем столе: перестраивается только (дешёвый) список ярлыков
        else if (AIdx >= 0) and (AIdx < Count) and IsDesktop[AIdx] then
          DoDesktopScan
        else
          DoScan;
      end;
    finally
      for I := 0 to Count - 1 do
        if Notify[I] <> INVALID_HANDLE_VALUE then FindCloseChangeNotification(Notify[I]);
    end;
  finally
    CoUninitialize;
  end;
end;

// TProgramCache

// Curated Control Panel applets: search-only virtual entries. They are not added
// to FRoot/FFlat/FNames, so they never appear in "All Programs", frequent list,
// pinning or programs.cache; Search merges them (names deduplicated against the
// program tree). Commands and names live in the language files (Cp* keys).
// Отобранные апплеты Панели управления: виртуальные записи только для поиска. Они не
// попадают в FRoot/FFlat/FNames, поэтому не показываются в «Все программы», частом
// списке, закреплении и programs.cache; Search подмешивает их (имена сверяются с деревом
// программ). Команды и названия — в языковых файлах (ключи Cp*).
procedure TProgramCache.BuildControlPanel;
const
  // Control Panel shell namespace; applets are addressed by CLSID and get
  // their authentic Windows icon from the shell image list
  // Пространство имён Панели управления: апплеты адресуются по CLSID и получают
  // настоящий значок Windows из системного списка изображений
  CP_NS = '::{26EE0668-A00A-44D7-9371-BEB064C98683}\0\::';
var
  Entry: TAppNode;

  function CpIcon(const AClsid: string): string;
  begin
    Result := CP_NS + AClsid;
  end;

  procedure Add(const ANameKey, APath, AParams, AIconTarget, AAliasKey: string);
  begin
    Entry := TAppNode.Create(Tr(ANameKey), ExpandEnv(APath), False);
    Entry.Params := AParams;
    if AIconTarget <> '' then Entry.IconTarget := ExpandEnv(AIconTarget);
    Entry.Keywords := Tr(AAliasKey).ToLowerInvariant;
    Entry.SearchOnly := True;
    FControlPanel.Add(Entry);
    FVirtualNames.AddOrSetValue(Entry.LowerName, 1);
    if Entry.Keywords <> '' then
      FCpAliases.AddOrSetValue(Entry.LowerName, Entry.Keywords);
  end;

begin
  // Key applets of Windows 10/11 only; obsolete XP-era dialogs (mouse.cpl,
  // wuaucpl.cpl, hdwwiz.cpl, ...) are intentionally omitted.
  // Только ключевые апплеты Windows 10/11; устаревшие диалоги эпохи XP
  // (mouse.cpl, wuaucpl.cpl, hdwwiz.cpl, ...) намеренно не включены.
  // Icons: shell CLSID paths for Control Panel namespace applets; resource
  // icons ("file|index") from the applet's own module for the others.
  // Значки: пути CLSID оболочки для апплетов Панели управления; значки ресурсов
  // ("файл|индекс") из собственного модуля апплета для остальных.
  Add('CpRegedit', '%windir%\regedit.exe', '', '%windir%\regedit.exe|0', 'CpRegeditAlias');
  Add('CpCmd', '%windir%\System32\cmd.exe', '', '%windir%\System32\cmd.exe|0', 'CpCmdAlias');
  Add('CpTaskMgr', '%windir%\System32\Taskmgr.exe', '', '%windir%\System32\Taskmgr.exe|0',
    'CpTaskMgrAlias');
  Add('CpControlPanel', '%windir%\System32\control.exe', '',
    '%windir%\System32\control.exe|0', 'CpControlPanelAlias');
  Add('CpExplorer', '%windir%\explorer.exe', '', '%windir%\explorer.exe|0',
    'CpExplorerAlias');
  Add('CpBluetooth', 'ms-settings:bluetooth', '', '%windir%\System32\bthprops.cpl|0',
    'CpBluetoothAlias');
  Add('CpGameControllers', '%windir%\System32\joy.cpl', '', '%windir%\System32\joy.cpl|0',
    'CpGameControllersAlias');
  // mouse.cpl does not exist on Win10/11; main.cpl opens Mouse Properties
  Add('CpMouse', '%windir%\System32\main.cpl', '',
    CpIcon('{6C8EEC18-8D75-41B2-A177-8831D59D2D50}'), 'CpMouseAlias');
  // Applet pages with arguments are started via control.exe
  Add('CpKeyboard', '%windir%\System32\control.exe', 'keyboard',
    CpIcon('{725BE8F7-668E-4C7B-8F90-46BDB0936430}'), 'CpKeyboardAlias');
  Add('CpDesktopIcons', '%windir%\System32\control.exe', 'desk.cpl,,5',
    '%windir%\System32\desk.cpl|0', 'CpDesktopIconsAlias');
  Add('TileAppWiz', '%windir%\System32\appwiz.cpl', '',
    CpIcon('{7B81BE6A-CE2B-4676-A29E-EB907A5126C5}'), 'CpAppWizAlias');
  Add('CpFolderOptions', '%windir%\System32\control.exe', 'folders',
    CpIcon('{6DFD7C5C-2451-11D3-A299-00C04F8EF6AF}'), 'CpFolderOptionsAlias');
  Add('CpDateTime', '%windir%\System32\timedate.cpl', '',
    CpIcon('{E2E7934B-DCE5-43C4-9576-7FE4F75E7480}'), 'CpDateTimeAlias');
  Add('CpPower', '%windir%\System32\powercfg.cpl', '',
    CpIcon('{025A5937-A6BE-4686-A844-36FE4BEC8B6D}'), 'CpPowerAlias');
  Add('CpSound', '%windir%\System32\mmsys.cpl', '',
    CpIcon('{F2DDFC82-8F12-4CDD-B7DC-D4FE1425AA4D}'), 'CpSoundAlias');
  Add('CpNetworkConn', '%windir%\System32\ncpa.cpl', '',
    CpIcon('{7007ACC7-3202-11D1-AAD2-00805FC1270E}'), 'CpNetworkConnAlias');
  Add('CpSystem', '%windir%\System32\sysdm.cpl', '',
    CpIcon('{BB06C0E4-D293-4F75-8A90-CB05B6477EEE}'), 'CpSystemAlias');
  Add('CpFirewall', '%windir%\System32\firewall.cpl', '',
    CpIcon('{4026492F-2F69-46B8-B9BF-5654FC07E423}'), 'CpFirewallAlias');
  Add('TileDevMgmt', '%windir%\System32\devmgmt.msc', '',
    CpIcon('{74246BFC-4C96-11D0-ABEF-0020AF6B0B7A}'), 'CpDevMgmtAlias');
  Add('CpCompMgmt', '%windir%\System32\compmgmt.msc', '', '%windir%\System32\Mycomput.dll|2',
    'CpCompMgmtAlias');
  Add('CpDiskMgmt', '%windir%\System32\diskmgmt.msc', '', '%windir%\System32\dmdskres.dll|0',
    'CpDiskMgmtAlias');
  Add('CpServices', '%windir%\System32\services.msc', '', '%windir%\System32\filemgmt.dll|0',
    'CpServicesAlias');
  Add('CpEventViewer', '%windir%\System32\eventvwr.msc', '',
    '%windir%\System32\miguiresource.dll|0', 'CpEventViewerAlias');
  Add('CpTaskScheduler', '%windir%\System32\taskschd.msc', '',
    '%windir%\System32\miguiresource.dll|1', 'CpTaskSchedulerAlias');
  Add('CpMsConfig', '%windir%\System32\msconfig.exe', '', '%windir%\System32\msconfig.exe|0',
    'CpMsConfigAlias');
  Add('CpDiskCleanup', '%windir%\System32\cleanmgr.exe', '',
    '%windir%\System32\cleanmgr.exe|0', 'CpDiskCleanupAlias');
  Add('CpWindowsFeatures', '%windir%\System32\optionalfeatures.exe', '',
    '%windir%\System32\optionalfeatures.exe|0', 'CpWindowsFeaturesAlias');
  Add('CpRegion', '%windir%\System32\intl.cpl', '',
    CpIcon('{62D8ED13-C9D0-4CE8-A914-47DD628FB1B0}'), 'CpRegionAlias');
  Add('CpInternet', '%windir%\System32\inetcpl.cpl', '',
    CpIcon('{A3DD4F92-658A-410F-84FD-6FBBBEF2FFFE}'), 'CpInternetAlias');
end;

constructor TProgramCache.Create;
begin
  inherited;
  FFlat := TList<TAppNode>.Create;
  FByPath := TDictionary<string, TAppNode>.Create;
  FDesktop := TObjectList<TAppNode>.Create(True);
  FControlPanel := TObjectList<TAppNode>.Create(True);
  FVirtualNames := TDictionary<string, Byte>.Create;
  FCpAliases := TDictionary<string, string>.Create;
  FNames := TDictionary<string, Byte>.Create;
  FRoot := TAppNode.Create('', '', True);
  FWnd := AllocateHWnd(WndProc);
  BuildControlPanel;
end;

destructor TProgramCache.Destroy;
begin
  if FThread <> nil then
  begin
    FThread.RequestStop;
    FThread.WaitFor;
    FThread.Free;
  end;
  DeallocateHWnd(FWnd);
  FFlat.Free;
  FByPath.Free;
  FDesktop.Free;
  FControlPanel.Free;
  FVirtualNames.Free;
  FCpAliases.Free;
  FNames.Free;
  FRoot.Free;
  inherited;
end;

procedure TProgramCache.Start;
begin
  // Immediate data for the first open / Данные сразу для первого открытия
  LoadFromDisk;
  FThread := TScanThread.Create(FWnd);
  FThread.Start;
end;

procedure TProgramCache.Rescan;
begin
  if FThread <> nil then FThread.RequestRescan;
end;

procedure TProgramCache.WndProc(var Msg: TMessage);
begin
  if Msg.Msg = WM_TREE_READY then
    Adopt(TAppNode(Msg.LParam))
  else if Msg.Msg = WM_DESKTOP_READY then
    AdoptDesktop(TObjectList<TAppNode>(Msg.LParam))
  else
    Msg.Result := DefWindowProc(FWnd, Msg.Msg, Msg.WParam, Msg.LParam);
end;

procedure TProgramCache.Adopt(ANewRoot: TAppNode);
begin
  FRoot.Free;
  FRoot := ANewRoot;
  Rebuild;
  if Assigned(FOnChanged) then FOnChanged(Self);
end;

function SameDesktopList(A, B: TObjectList<TAppNode>): Boolean;
var
  I: Integer;
begin
  Result := False;
  if (A = nil) or (B = nil) or (A.Count <> B.Count) then Exit;
  for I := 0 to A.Count - 1 do
    if (A[I].Name <> B[I].Name) or (A[I].Path <> B[I].Path) then Exit;
  Result := True;
end;

procedure TProgramCache.AdoptDesktop(ANewDesktop: TObjectList<TAppNode>);
begin
  if ANewDesktop = nil then Exit;
  if SameDesktopList(FDesktop, ANewDesktop) then
  begin
    ANewDesktop.Free;
    Exit;
  end;
  FDesktop.Free;
  FDesktop := ANewDesktop;
  if Assigned(FOnChanged) then FOnChanged(Self);
end;

procedure TProgramCache.Index(ANode: TAppNode);
var
  N: TAppNode;
begin
  if ANode.Children = nil then Exit;
  for N in ANode.Children do
    if N.IsFolder then Index(N)
    else
    begin
      FFlat.Add(N);
      FByPath.AddOrSetValue(LowerCase(N.Path), N);
      FNames.AddOrSetValue(N.LowerName, 1);
    end;
end;

procedure TProgramCache.Rebuild;
begin
  FFlat.Clear;
  FByPath.Clear;
  FNames.Clear;
  Index(FRoot);
end;

procedure TProgramCache.LoadFromDisk;
var
  Lines: TArray<string>;
  Stack: TList<TAppNode>;
  Line: string;
  Parts: TArray<string>;
  Depth: Integer;
  Node: TAppNode;
begin
  if not TFile.Exists(CacheFileName) then Exit;
  Stack := TList<TAppNode>.Create;
  try
    try
      Lines := TFile.ReadAllLines(CacheFileName, TEncoding.UTF8);
      FRoot.Children.Clear;
      Stack.Add(FRoot);
      for Line in Lines do
      begin
        Parts := Line.Split([#9]);
        if Length(Parts) < 4 then Continue;
        Depth := StrToIntDef(Parts[0], -1);
        if (Depth < 0) or (Depth >= Stack.Count) then Continue;
        while Stack.Count > Depth + 1 do Stack.Delete(Stack.Count - 1);
        Node := TAppNode.Create(Parts[2], Parts[3], Parts[1] = 'F');
        Stack[Depth].Children.Add(Node);
        if Node.IsFolder then Stack.Add(Node);
      end;
    except
      FRoot.Children.Clear;
    end;
  finally
    Stack.Free;
  end;
  AddSettingsEntry(FRoot);
  AddWeatherEntry(FRoot);
  Rebuild;
end;

procedure TProgramCache.RemoveNode(ANode: TAppNode);
begin
  if FRoot.RemoveDescendant(ANode) then Rebuild;
end;

function TProgramCache.FindByPath(const APath: string): TAppNode;
begin
  if not FByPath.TryGetValue(LowerCase(APath), Result) then Result := nil;
end;

function TProgramCache.Search(const AQuery: string; AUsage: TUsageStore): TList<TAppNode>;
var
  Q: string;
  Scored: TList<TPair<TAppNode, Integer>>;
  N: TAppNode;
  Item: TPair<TAppNode, Integer>;

  procedure AddMatch(ANode: TAppNode);
  var
    P, Score: Integer;
    Kw: string;
  begin
    P := Pos(Q, ANode.LowerName);
    if P > 0 then
    begin
      if P = 1 then Score := 300
      else if ANode.LowerName[P - 1] in [' ', '-', '_', '.', '('] then Score := 200
      else Score := 100;
    end
    else
    begin
      // Real Start menu shortcuts inherit aliases of the same-named curated
      // entry that was hidden by deduplication (e.g. regedit, cmd)
      // Реальные ярлыки «Главного меню» наследуют псевдонимы одноимённого
      // отобранного апплета, скрытого дедупликацией (напр. regedit, cmd)
      Kw := ANode.Keywords;
      if Kw = '' then FCpAliases.TryGetValue(ANode.LowerName, Kw);
      if (Kw = '') or (Pos(Q, Kw) = 0) then Exit;
      // Alias hit ranks below a name hit / Совпадение по псевдониму ниже совпадения по имени
      Score := 80;
    end;
    if AUsage <> nil then Inc(Score, Min(AUsage.Count(ANode.Path), 50));
    Scored.Add(TPair<TAppNode, Integer>.Create(ANode, Score));
  end;

begin
  Result := TList<TAppNode>.Create;
  Q := Trim(AQuery).ToLowerInvariant;
  if Q = '' then Exit;
  Scored := TList<TPair<TAppNode, Integer>>.Create;
  try
    for N in FFlat do AddMatch(N);
    // Curated Control Panel applets, unless the Start menu has the same name
    // Отобранные апплеты Панели управления, если в «Главном меню» нет записи с тем же именем
    for N in FControlPanel do
      if not FNames.ContainsKey(N.LowerName) then AddMatch(N);
    // Desktop shortcuts, unless a Start menu entry or Control Panel applet has the same name
    // Ярлыки рабочего стола, если в «Главном меню» или среди апплетов нет записи с тем же именем
    for N in FDesktop do
      if not FNames.ContainsKey(N.LowerName) and
         not FVirtualNames.ContainsKey(N.LowerName) then AddMatch(N);
    Scored.Sort(TComparer<TPair<TAppNode, Integer>>.Construct(
      function(const A, B: TPair<TAppNode, Integer>): Integer
      begin
        Result := B.Value - A.Value;
        if Result = 0 then Result := CompareText(A.Key.Name, B.Key.Name);
      end));
    for Item in Scored do
    begin
      Result.Add(Item.Key);
      if Result.Count >= 60 then Break;
    end;
  finally
    Scored.Free;
  end;
end;

initialization
  GIconLock := TCriticalSection.Create;
  GIcons := TDictionary<string, Integer>.Create;
  GIconMiss := TDictionary<string, Cardinal>.Create;

finalization
  GIconMiss.Free;
  GIcons.Free;
  GIconLock.Free;

end.
