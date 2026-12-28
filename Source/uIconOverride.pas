unit uIconOverride;

// External PNG icons from the "Icons" folder. A matching file replaces the
// system icon of a tile, a program list row or a quick launch button.
// Внешние PNG-значки из папки "Icons". Найденный файл заменяет системный
// значок плитки, строки списка программ или кнопки быстрого доступа.

interface

uses
  Vcl.Imaging.pngimage;

// PNG from "Icons" for the item, or nil to use the system icon.
// Lookup order (first existing file wins):
//   1. executable name (notepad.exe -> notepad.png) - language independent;
//   2. well-known shell target (ms-settings: -> settings.png);
//   3. tile key (TileDocuments.png) - stable for virtual items;
//   4. caption on screen (Блокнот.png) - matches the current language.
// PNG из "Icons" для элемента или nil для системного значка.
// Порядок поиска (первый найденный файл):
//   1. имя exe (notepad.exe -> notepad.png) - не зависит от языка;
//   2. известная цель оболочки (ms-settings: -> settings.png);
//   3. ключ плитки (TileDocuments.png) - стабилен для виртуальных элементов;
//   4. подпись на экране (Блокнот.png) - совпадает с текущим языком.
function IconOverrideFor(const ATarget, ACaption, AKey: string): TPngImage;

// Same, pre-scaled to ASize x ASize with a box filter (cached; do not free).
// То же, но заранее уменьшено до ASize x ASize box-фильтром (кэш; не освобождать).
function IconOverrideScaledFor(const ATarget, ACaption, AKey: string;
  ASize: Integer): TPngImage;

// Resolves and caches only the matching file path (no image is loaded).
// Safe to call from a worker thread; the UI loads the image later.
// Разрешает и кэширует только путь к подходящему файлу (изображение не
// загружается). Можно вызывать из фонового потока; интерфейс загрузит картинку позже.
procedure PreloadIconPath(const ATarget, ACaption, AKey: string);

implementation

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Generics.Collections,
  System.SyncObjs, uPaths, uShellUtils, uPngScale;

type
  // Cached lookup result and the tick when it was checked
  // Результат поиска и время проверки
  TPathHit = record
    Path: string;
    Tick: Cardinal;
  end;

const
  // Re-check missing/old paths after this interval, so a PNG added while the
  // program is running is picked up without a full per-paint disk scan.
  // Через этот интервал пути проверяются заново, чтобы добавленный на ходу PNG
  // подхватывался без проверки диска при каждой перерисовке.
  PATH_TTL_MS = 3000;

var
  // Source images by file path / исходные изображения по пути файла
  GCache: TObjectDictionary<string, TPngImage>;
  // Pre-scaled images by "path|size" / уменьшенные по "путь|размер"
  GScaled: TObjectDictionary<string, TPngImage>;
  // Resolved file paths / найденные пути к файлам
  GPaths: TDictionary<string, TPathHit>;
  GPathLock: TCriticalSection;

type
  TNameList = array of string;

// Characters invalid in a Windows file name become "_".
// Недопустимые в имени файла Windows символы заменяются на "_".
function SafeFileName(const AName: string): string;
var
  I: Integer;
begin
  Result := Trim(AName);
  for I := 1 to Length(Result) do
    if CharInSet(Result[I], ['<', '>', ':', '"', '/', '\', '|', '?', '*']) then
      Result[I] := '_';
end;

procedure AddName(var AList: TNameList; const AName: string);
var
  I: Integer;
  N: string;
begin
  N := SafeFileName(AName);
  if N = '' then Exit;
  for I := 0 to High(AList) do
    if SameText(AList[I], N) then Exit;
  SetLength(AList, Length(AList) + 1);
  AList[High(AList)] := N;
end;

// File name (without extension) of the executable behind the target.
// Имя файла (без расширения) программы, на которую указывает цель.
function TargetBaseName(const ATarget: string): string;
var
  Target: string;
begin
  Result := '';
  Target := ATarget;
  if SameText(ExtractFileExt(Target), '.lnk') then
  begin
    Target := ResolveShortcutTarget(Target);
    if Target = '' then Exit;
  end;
  Target := ExpandEnv(Target);
  if FileExistsNative(Target) then
    Result := ChangeFileExt(ExtractFileName(Target), '');
end;

// Full path of the matching PNG, or '' if none.
// Полный путь подходящего PNG или '', если файла нет.
function OverridePathFor(const ATarget, ACaption, AKey: string): string;
var
  Names: TNameList;
  Name: string;
begin
  Result := '';
  Names := nil;
  AddName(Names, TargetBaseName(ATarget));
  // Language-independent names for well-known shell targets
  // Не зависящие от языка имена для известных целей оболочки
  if SameText(ATarget, 'ms-settings:') then AddName(Names, 'settings')
  else if SameText(ATarget, 'shell:ControlPanelFolder') then
  begin
    AddName(Names, 'controlpanel');
    AddName(Names, 'settings');
  end
  else if SameText(ATarget, 'shell:MyComputerFolder') then AddName(Names, 'computer')
  else if SameText(ATarget, 'shell:Personal') then AddName(Names, 'documents')
  else if SameText(ATarget, 'shell:Downloads') then AddName(Names, 'downloads')
  else if SameText(ATarget, 'shell:NetworkPlacesFolder') then AddName(Names, 'network')
  else if SameText(ATarget, 'shell:My Pictures') then AddName(Names, 'pictures')
  else if SameText(ATarget, 'shell:My Music') then AddName(Names, 'music')
  else if SameText(ATarget, 'shell:My Video') then AddName(Names, 'videos');
  AddName(Names, AKey);
  AddName(Names, ACaption);
  for Name in Names do
    if FileExists(IconsDir + Name + '.png') then Exit(IconsDir + Name + '.png');
end;

// Cached wrapper around OverridePathFor. Found paths are kept for the process
// lifetime; misses are retried after PATH_TTL_MS. Resolving a .lnk target and
// checking several files on every paint used to make scrolling noticeably heavier.
// Кэширующая обёртка над OverridePathFor. Найденные пути хранятся до конца
// работы; отсутствующие проверяются заново через PATH_TTL_MS. Разрешение
// ярлыка и проверка файлов при каждой перерисовке заметно утяжеляли прокрутку.
function ResolveOverridePath(const ATarget, ACaption, AKey: string): string;
var
  Key: string;
  Hit: TPathHit;
  Tick: Cardinal;
begin
  Key := LowerCase(ATarget) + #9 + ACaption + #9 + AKey;
  Tick := GetTickCount;
  GPathLock.Enter;
  try
    // A found path is stable for the process lifetime (the scaled image is
    // cached as well); a miss is re-checked, so a newly added PNG is picked up.
    // Найденный путь стабилен до конца работы (уменьшенная копия тоже в кэше);
    // отсутствие проверяется заново, чтобы новый PNG подхватился без перезапуска.
    if GPaths.TryGetValue(Key, Hit) and
       ((Hit.Path <> '') or (Tick - Hit.Tick < PATH_TTL_MS)) then
      Exit(Hit.Path);
  finally
    GPathLock.Leave;
  end;
  Result := OverridePathFor(ATarget, ACaption, AKey);
  GPathLock.Enter;
  try
    Hit.Path := Result;
    Hit.Tick := GetTickCount;
    GPaths.AddOrSetValue(Key, Hit);
  finally
    GPathLock.Leave;
  end;
end;

procedure PreloadIconPath(const ATarget, ACaption, AKey: string);
begin
  ResolveOverridePath(ATarget, ACaption, AKey);
end;

function IconOverrideFor(const ATarget, ACaption, AKey: string): TPngImage;
var
  Path: string;
begin
  Result := nil;
  Path := ResolveOverridePath(ATarget, ACaption, AKey);
  if Path = '' then Exit;
  if not GCache.TryGetValue(Path, Result) then
  begin
    try
      Result := TPngImage.Create;
      Result.LoadFromFile(Path);
    except
      // Broken PNG: fall back to the system icon
      // Повреждённый PNG: использовать системный значок
      FreeAndNil(Result);
      Result := nil;
    end;
    // Remember only successful loads / запоминаем только успешные загрузки
    if Result <> nil then GCache.Add(Path, Result);
  end;
end;

function IconOverrideScaledFor(const ATarget, ACaption, AKey: string;
  ASize: Integer): TPngImage;
var
  Path, Key: string;
  Png: TPngImage;
begin
  Result := nil;
  if ASize < 1 then Exit;
  Path := ResolveOverridePath(ATarget, ACaption, AKey);
  if Path = '' then Exit;
  Key := Path + '|' + IntToStr(ASize);
  if GCache.TryGetValue(Path, Png) then
  begin
    // Already loaded: return the cached scaled copy if present
    // Уже загружен: вернуть кэшированную уменьшенную копию, если есть
    if GScaled.TryGetValue(Key, Result) then Exit;
    Result := ScalePng(Png, ASize, ASize);
    GScaled.Add(Key, Result);
    Exit;
  end;
  // First use: the unscaled image is loaded by IconOverrideFor
  // Первое использование: исходное изображение загружает IconOverrideFor
  Png := IconOverrideFor(ATarget, ACaption, AKey);
  if Png = nil then Exit;
  Result := ScalePng(Png, ASize, ASize);
  GScaled.Add(Key, Result);
end;

initialization
  GCache := TObjectDictionary<string, TPngImage>.Create([doOwnsValues]);
  GScaled := TObjectDictionary<string, TPngImage>.Create([doOwnsValues]);
  GPaths := TDictionary<string, TPathHit>.Create;
  GPathLock := TCriticalSection.Create;

finalization
  GPathLock.Free;
  GPaths.Free;
  GScaled.Free;
  GCache.Free;

end.
