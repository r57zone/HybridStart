unit uShellUtils;

// Shell helper functions: system image lists, icon indices, launching targets,
// power actions, Windows version. No VCL dependency.
// Вспомогательные функции оболочки: системные списки изображений, индексы значков,
// запуск целей, действия питания, версия Windows. Без зависимости от VCL.

interface

uses
  Winapi.Windows, Winapi.ShellAPI, Winapi.ShlObj, Winapi.ActiveX,
  Winapi.CommCtrl, System.SysUtils, System.Classes, System.Generics.Collections,
  System.Win.ComObj;

const
  SHIL_LARGE = 0;       // 32x32 (DPI-skaliert)
  SHIL_SMALL = 1;       // 16x16
  SHIL_EXTRALARGE = 2;  // 48x48
  SHIL_JUMBO = 4;       // 256x256

type
  TPowerAction = (paShutdown, paRestart, paSleep, paHibernate, paLock, paSignOut, paSwitchUser,
    paUpdateRestart, paUpdateShutdown);

type
  // WOW64: under 64-bit Windows a 32-bit process sees "System32" as "SysWOW64".
  // SnippingTool, msconfig, osk ... are missing there -> icons/launching fail.
  // The redirection is therefore disabled only briefly (per thread) for file/icon access.
  // WOW64: под 64-битной Windows 32-битный процесс видит "System32" как "SysWOW64".
  // Там отсутствуют, например, SnippingTool, msconfig, osk ... -> значки/запуск не работают.
  // Поэтому перенаправление отключается лишь ненадолго (для потока) на время доступа к файлам/значкам.
  TFsRedirState = record
    Old: Pointer;
    Active: Boolean;
  end;

// 32-bit process under 64-bit Windows: otherwise %ProgramFiles% / %CommonProgramFiles%
// point to "Program Files (x86)" (the Math Input Panel is missing there, for example).
// Sets the 64-bit values.
// 32-битный процесс под 64-битной Windows: иначе %ProgramFiles% / %CommonProgramFiles%
// указывают на "Program Files (x86)" (там нет, например, панели ввода формул).
// Устанавливает 64-битные значения.
procedure FixWow64Environment;

function FsRedirOff: TFsRedirState;
procedure FsRedirOn(const AState: TFsRedirState);
function FileExistsNative(const APath: string): Boolean;

function SysImageList(AKind: Integer): HIMAGELIST;
function SysIconSize(AKind: Integer): Integer;
function IconIndexForPath(const APath: string): Integer;
function IconIndexForShellName(const AName: string): Integer;
// Common entry point: "shell:..."/"::{..." -> PIDL path, otherwise a file path.
// Общая точка входа: "shell:..."/"::{..." -> путь через PIDL, иначе путь к файлу.
function IconIndexForTarget(const ATarget: string): Integer;
procedure DrawSysIcon(DC: HDC; AKind, AIndex, X, Y: Integer);
// Like DrawSysIcon, but source = list AKind (e.g. 48 px) and output at ASize x ASize px
// Как DrawSysIcon, но источник — список AKind (напр. 48 px), вывод в ASize x ASize px
procedure DrawSysIconScaled(DC: HDC; AKind, AIndex, X, Y, ASize: Integer);

function ExecuteTarget(const ATarget, AParams: string; AElevated: Boolean = False;
  AWnd: HWND = 0): Boolean;
// Target of a shortcut (.lnk); empty if it cannot be resolved (e.g. Store apps)
// Цель ярлыка (.lnk); пусто, если не удаётся разрешить (например, Store-приложения)
function ResolveShortcutTarget(const ALnk: string): string;
// Move a file to the Recycle Bin (the shell shows the prompt/UAC); True = deleted
// Переместить файл в корзину (оболочка показывает запрос/UAC); True = удалено
function DeleteToRecycleBin(const APath: string; AWnd: HWND = 0;
  ASilent: Boolean = False): Boolean;
procedure OpenFileLocation(const APath: string);
procedure DoPowerAction(AAction: TPowerAction);
// Windows is waiting for a restart after installed updates (quick registry check)
// Windows ожидает перезагрузку после установленных обновлений (быстрая проверка реестра)
function PendingUpdates: Boolean;

function IsWindows11: Boolean;
function ExpandEnv(const S: string): string;
// Localized display name (e.g. a folder with desktop.ini / LocalizedResourceName)
// Локализованное отображаемое имя (например, папка с desktop.ini / LocalizedResourceName)
function GetLocalizedName(const APath: string): string;

implementation

type
  TSHGetImageList = function(iImageList: Integer; const riid: TGUID;
    out ppv: Pointer): HRESULT; stdcall;

const
  SHUTDOWN_REASON_OTHER = 0;   // SHTDN_REASON_MAJOR_OTHER
  SHUTDOWN_RESTART = $00000004;
  SHUTDOWN_POWEROFF = $00000008;
  SHUTDOWN_INSTALL_UPDATES = $00000040;
  IID_IImageList: TGUID = '{46EB5926-582E-4017-9FDF-E8998DAA0950}';

function InitiateShutdownW(lpMachineName, lpMessage: PWideChar;
  dwGracePeriod, dwShutdownFlags, dwReason: DWORD): DWORD; stdcall;
  external 'advapi32.dll' name 'InitiateShutdownW';

var
  GLists: array[0..4] of HIMAGELIST;
  GSizes: array[0..4] of Integer;
  GGetImageList: TSHGetImageList;
  GGetImageListLoaded: Boolean;

function SysImageList(AKind: Integer): HIMAGELIST;
var
  P: Pointer;
  CX, CY: Integer;
begin
  if (AKind < 0) or (AKind > 4) then Exit(0);
  if GLists[AKind] <> 0 then Exit(GLists[AKind]);
  if not GGetImageListLoaded then
  begin
    GGetImageListLoaded := True;
    GGetImageList := GetProcAddress(GetModuleHandle('shell32.dll'), 'SHGetImageList');
  end;
  Result := 0;
  if Assigned(GGetImageList) and SUCCEEDED(GGetImageList(AKind, IID_IImageList, P)) then
  begin
    // The system image list belongs to the process; the pointer stays referenced on purpose.
    // Системный список изображений принадлежит процессу; указатель намеренно остаётся.
    GLists[AKind] := HIMAGELIST(P);
    if ImageList_GetIconSize(GLists[AKind], CX, CY) then GSizes[AKind] := CX;
    Result := GLists[AKind];
  end;
end;

function SysIconSize(AKind: Integer): Integer;
begin
  SysImageList(AKind);
  Result := GSizes[AKind];
  if Result = 0 then Result := 32;
end;

type
  TWow64Disable = function(var AOld: Pointer): BOOL; stdcall;
  TWow64Revert = function(AOld: Pointer): BOOL; stdcall;

function FsRedirOff: TFsRedirState;
var
  Fn: TWow64Disable;
begin
  Result.Old := nil;
  Result.Active := False;
  Fn := GetProcAddress(GetModuleHandle('kernel32.dll'), 'Wow64DisableWow64FsRedirection');
  if Assigned(Fn) then
    Result.Active := Fn(Result.Old);
end;

procedure FsRedirOn(const AState: TFsRedirState);
var
  Fn: TWow64Revert;
begin
  if not AState.Active then Exit;
  Fn := GetProcAddress(GetModuleHandle('kernel32.dll'), 'Wow64RevertWow64FsRedirection');
  if Assigned(Fn) then Fn(AState.Old);
end;

function FileExistsNative(const APath: string): Boolean;
var
  St: TFsRedirState;
begin
  St := FsRedirOff;
  try
    Result := FileExists(APath);
  finally
    FsRedirOn(St);
  end;
end;

const
  // Indices from here on: private icons (file + index), not the system image list
  // Индексы отсюда: собственные значки (файл + индекс), не системный список
  PRIVATE_ICON_BASE = $10000000;

function PrivateExtractIconsW(szFileName: PWideChar; nIconIndex, cxIcon, cyIcon: Integer;
  phicon: PHandle; piconid: PUINT; nIcons, flags: UINT): UINT; stdcall;
  external 'user32.dll' name 'PrivateExtractIconsW';

var
  GPrivLock: TObject;
  GPrivKeys: TDictionary<string, Integer>;
  GPrivFiles: TList<string>;
  GPrivIdx: TList<Integer>;
  GPrivIcons: TDictionary<Integer, HICON>;
  GWow64: Integer = -1;

function IsWow64Proc: Boolean;
type
  TFn = function(AProcess: THandle; var AWow: BOOL): BOOL; stdcall;
var
  Fn: TFn;
  W: BOOL;
begin
  if GWow64 < 0 then
  begin
    GWow64 := 0;
    Fn := GetProcAddress(GetModuleHandle('kernel32.dll'), 'IsWow64Process');
    if Assigned(Fn) then
    begin
      W := False;
      if Fn(GetCurrentProcess, W) and W then GWow64 := 1;
    end;
  end;
  Result := GWow64 = 1;
end;

procedure FixWow64Environment;

  procedure Map(const ATo, AFrom: string);
  var
    V: string;
  begin
    V := GetEnvironmentVariable(AFrom);
    if V <> '' then SetEnvironmentVariable(PChar(ATo), PChar(V));
  end;

begin
  if not IsWow64Proc then Exit;
  Map('ProgramFiles', 'ProgramW6432');
  Map('CommonProgramFiles', 'CommonProgramW6432');
end;

// Icon directly from file + index (independent of the shell); returns a private index or -1
// Значок прямо из файла + индекс (независимо от оболочки); возвращает приватный индекс или -1
function IconIndexForIconFile(const AFile: string; AIdx: Integer): Integer;
var
  Key: string;
  H: HICON;
  N: UINT;
  St: TFsRedirState;
begin
  Key := LowerCase(AFile) + '|' + IntToStr(AIdx);
  TMonitor.Enter(GPrivLock);
  try
    if GPrivKeys.TryGetValue(Key, Result) then Exit;
  finally
    TMonitor.Exit(GPrivLock);
  end;
  H := 0;
  St := FsRedirOff;
  try
    N := PrivateExtractIconsW(PWideChar(AFile), AIdx, 32, 32, @H, nil, 1, 0);
  finally
    FsRedirOn(St);
  end;
  if (N = 0) or (N = $FFFFFFFF) or (H = 0) then Exit(-1);
  DestroyIcon(H);
  TMonitor.Enter(GPrivLock);
  try
    Result := PRIVATE_ICON_BASE + GPrivFiles.Add(AFile);
    GPrivIdx.Add(AIdx);
    GPrivKeys.AddOrSetValue(Key, Result);
  finally
    TMonitor.Exit(GPrivLock);
  end;
end;

procedure DrawPrivateIcon(DC: HDC; AKind, AIdx, X, Y, ASize: Integer);
var
  Sz, Key, Idx: Integer;
  H: HICON;
  F: string;
  N: UINT;
  St: TFsRedirState;
begin
  if ASize > 0 then Sz := ASize else Sz := SysIconSize(AKind);
  Key := AIdx * 4096 + Sz;
  TMonitor.Enter(GPrivLock);
  try
    if (AIdx < 0) or (AIdx >= GPrivFiles.Count) then Exit;
    if not GPrivIcons.TryGetValue(Key, H) then H := 0;
    F := GPrivFiles[AIdx];
    Idx := GPrivIdx[AIdx];
  finally
    TMonitor.Exit(GPrivLock);
  end;
  if H = 0 then
  begin
    St := FsRedirOff;
    try
      N := PrivateExtractIconsW(PWideChar(F), Idx, Sz, Sz, @H, nil, 1, 0);
    finally
      FsRedirOn(St);
    end;
    if (N = 0) or (N = $FFFFFFFF) then H := 0;
    TMonitor.Enter(GPrivLock);
    try
      // Remember 0 too: no new attempt / Запоминать и 0: без повторной попытки
      GPrivIcons.AddOrSetValue(Key, H);
    finally
      TMonitor.Exit(GPrivLock);
    end;
  end;
  if H <> 0 then DrawIconEx(DC, X, Y, H, Sz, Sz, 0, 0, DI_NORMAL);
end;

// Shortcut whose target (or icon file) exists only in the 64-bit System32: fetch the
// icon directly from the file because the shell cannot find it in the 32-bit process.
// Ярлык, цель (или файл значка) которого есть только в 64-битном System32: значок
// берётся прямо из файла, так как оболочка не находит его в 32-битном процессе.
function IconIndexForHiddenLink(const ALnk: string): Integer;
var
  SL: IShellLink;
  PF: IPersistFile;
  Buf: array[0..MAX_PATH] of Char;
  FD: TWin32FindData;
  Src, Ext: string;
  Idx: Integer;
  St: TFsRedirState;
  Nat, Vis: Boolean;
  FI: TSHFileInfo;
begin
  Result := -1;
  if not IsWow64Proc then Exit;
  Src := '';
  Idx := 0;
  Nat := False;
  St := FsRedirOff;
  try
    try
      SL := CreateComObject(CLSID_ShellLink) as IShellLink;
      PF := SL as IPersistFile;
      if Succeeded(PF.Load(PChar(ALnk), STGM_READ)) then
      begin
        Buf[0] := #0;
        if Succeeded(SL.GetIconLocation(Buf, MAX_PATH, Idx)) then Src := ExpandEnv(string(Buf));
        if Src = '' then
        begin
          Idx := 0;
          Buf[0] := #0;
          if Succeeded(SL.GetPath(Buf, MAX_PATH, FD, 0)) then Src := string(Buf);
        end;
        if Src <> '' then Nat := FileExists(Src);
      end;
    except
      Src := '';
    end;
  finally
    FsRedirOn(St);
  end;
  if (Src = '') or not Nat then Exit;
  Vis := FileExists(Src);                      // view of the 32-bit process / видимость для 32-битного процесса
  if Vis then Exit;
  Ext := LowerCase(ExtractFileExt(Src));
  if (Ext = '.exe') or (Ext = '.dll') or (Ext = '.ico') or (Ext = '.cpl') or (Ext = '.scr') then
    Result := IconIndexForIconFile(Src, Idx)
  else
  begin
    // Not an icon file (e.g. .msc): get the file type/file icon from the shell
    // Не файл значка (напр. .msc): получить значок типа/файла через оболочку
    FillChar(FI, SizeOf(FI), 0);
    St := FsRedirOff;
    try
      if SHGetFileInfo(PChar(Src), 0, FI, SizeOf(FI), SHGFI_SYSICONINDEX) <> 0 then
        Result := FI.iIcon;
    finally
      FsRedirOn(St);
    end;
  end;
end;

// Folder with a desktop.ini icon (Pictures, Music, Videos): icon directly from IconResource.
// "Documents" deliberately uses the shell's default icon (SHGetFileInfo).
// Папка со значком из desktop.ini (Изображения, Музыка, Видео): значок прямо из IconResource.
// «Документы» намеренно используют стандартный значок оболочки (SHGetFileInfo).
function IconIndexForFolderIni(ACsidl: Integer): Integer;
var
  Dir: array[0..MAX_PATH] of Char;
  Buf: array[0..1023] of Char;
  Ini, Res, FileName: string;
  P, Idx: Integer;
begin
  Result := -1;
  Dir[0] := #0;
  if not SHGetSpecialFolderPath(0, @Dir[0], ACsidl, False) then Exit;
  Ini := IncludeTrailingPathDelimiter(string(Dir)) + 'desktop.ini';
  Idx := 0;
  FileName := '';

  Buf[0] := #0;
  GetPrivateProfileString('.ShellClassInfo', 'IconResource', '', Buf, Length(Buf), PChar(Ini));
  Res := Trim(string(Buf));
  if Res <> '' then
  begin
    P := LastDelimiter(',', Res);
    if P > 0 then
    begin
      FileName := Copy(Res, 1, P - 1);
      Idx := StrToIntDef(Trim(Copy(Res, P + 1, MaxInt)), 0);
    end
    else
      FileName := Res;
  end
  else
  begin
    Buf[0] := #0;
    GetPrivateProfileString('.ShellClassInfo', 'IconFile', '', Buf, Length(Buf), PChar(Ini));
    FileName := Trim(string(Buf));
    Idx := Integer(GetPrivateProfileInt('.ShellClassInfo', 'IconIndex', 0, PChar(Ini)));
  end;

  FileName := ExpandEnv(FileName);
  if FileName <> '' then Result := IconIndexForIconFile(FileName, Idx);
end;

function IconIndexForPath(const APath: string): Integer;
var
  FI: TSHFileInfo;
  St: TFsRedirState;
  Ext: string;
begin
  Result := -1;
  if SameText(ExtractFileExt(APath), '.lnk') then
  begin
    Result := IconIndexForHiddenLink(APath);
    if Result >= 0 then Exit;
  end;
  // A 64-bit System32 file is invisible in the 32-bit process view: the shell
  // image list gives a generic "blank page" icon for it, so extract the real
  // icon directly from the file (same approach as for shortcuts above).
  // Файл 64-битного System32 не виден в 32-битном процессе: системный список
  // изображений отдаёт для него общий значок «пустого листа», поэтому настоящий
  // значок извлекается прямо из файла (как для ярлыков выше).
  if IsWow64Proc and FileExistsNative(APath) and not FileExists(APath) then
  begin
    Ext := LowerCase(ExtractFileExt(APath));
    if (Ext = '.exe') or (Ext = '.dll') or (Ext = '.ico') or (Ext = '.cpl') or (Ext = '.scr') then
    begin
      Result := IconIndexForIconFile(APath, 0);
      if Result >= 0 then Exit;
    end;
  end;
  FillChar(FI, SizeOf(FI), 0);
  // Resolve shortcuts to System32 programs correctly / Правильно разрешать ярлыки на программы System32
  St := FsRedirOff;
  try
    if SHGetFileInfo(PChar(APath), 0, FI, SizeOf(FI), SHGFI_SYSICONINDEX) <> 0 then
      Result := FI.iIcon;
  finally
    FsRedirOn(St);
  end;
end;

// Known shell folders via CSIDL (more reliable than "shell:..." names for icons)
// Известные папки оболочки через CSIDL (надёжнее, чем имена "shell:..." для значков)
function CsidlForShellName(const AName: string): Integer;
var
  N: string;
begin
  N := LowerCase(Copy(AName, 7, MaxInt));
  if (N = 'personal') or (N = 'mydocuments') then Result := CSIDL_PERSONAL
  else if N = 'my pictures' then Result := CSIDL_MYPICTURES
  else if N = 'my music' then Result := CSIDL_MYMUSIC
  else if N = 'my video' then Result := CSIDL_MYVIDEO
  else if N = 'mycomputerfolder' then Result := CSIDL_DRIVES
  else if N = 'controlpanelfolder' then Result := CSIDL_CONTROLS
  else if (N = 'networkplacesfolder') or (N = 'networkplaces') then Result := CSIDL_NETWORK
  else if N = 'recyclebinfolder' then Result := CSIDL_BITBUCKET
  else if N = 'common administrative tools' then Result := CSIDL_COMMON_ADMINTOOLS
  else Result := -1;
end;

function IconIndexForShellName(const AName: string): Integer;
var
  PIDL: PItemIDList;
  FI: TSHFileInfo;
  Attr: ULONG;
  Csidl: Integer;
begin
  Result := -1;
  PIDL := nil;
  Attr := 0;
  Csidl := -1;
  if SameText(Copy(AName, 1, 6), 'shell:') then Csidl := CsidlForShellName(AName);
  if Csidl >= 0 then
  begin
    if Failed(SHGetSpecialFolderLocation(0, Csidl, PIDL)) then PIDL := nil;
  end
  else if Failed(SHParseDisplayName(PChar(AName), nil, PIDL, 0, Attr)) then
    PIDL := nil;
  case Csidl of
    // Pictures/Music/Videos: icon directly from desktop.ini.
    // "Documents" (CSIDL_PERSONAL) keeps the shell's default icon.
    // Изображения/Музыка/Видео: значок прямо из desktop.ini.
    // «Документы» (CSIDL_PERSONAL) остаются со стандартным значком оболочки.
    CSIDL_MYPICTURES, CSIDL_MYMUSIC, CSIDL_MYVIDEO:
      begin
        Result := IconIndexForFolderIni(Csidl);
        if Result >= 0 then
        begin
          if PIDL <> nil then CoTaskMemFree(PIDL);
          Exit;
        end;
      end;
  end;
  if PIDL <> nil then
  try
    FillChar(FI, SizeOf(FI), 0);
    if SHGetFileInfo(PChar(PIDL), 0, FI, SizeOf(FI), SHGFI_PIDL or SHGFI_SYSICONINDEX) <> 0 then
      Result := FI.iIcon;
  finally
    CoTaskMemFree(PIDL);
  end;
end;

function IconIndexForTarget(const ATarget: string): Integer;
var
  P, Idx: Integer;
  F: string;
begin
  // Private icon syntax "file|index" (also negative resource IDs), e.g.
  // "%windir%\System32\joy.cpl|0" or "%windir%\System32\msconfig.exe|-3000".
  // Частный синтаксис значка "файл|индекс" (в т.ч. отрицательные ID ресурсов).
  P := LastDelimiter('|', ATarget);
  if P > 0 then
  begin
    F := ExpandEnv(Copy(ATarget, 1, P - 1));
    Idx := StrToIntDef(Copy(ATarget, P + 1, MaxInt), 0);
    Result := IconIndexForIconFile(F, Idx);
    if Result >= 0 then Exit;
    Exit(IconIndexForPath(F));
  end;
  if SameText(Copy(ATarget, 1, 6), 'shell:') or (Copy(ATarget, 1, 2) = '::') then
    Result := IconIndexForShellName(ATarget)
  else if SameText(Copy(ATarget, 1, 12), 'ms-settings:') then
    Result := IconIndexForShellName('shell:ControlPanelFolder')
  else if SameText(ATarget, 'weather:') then
    // Drawn in code, no shell icon / Рисуется кодом, без системного значка
    Result := -1
  else
    Result := IconIndexForPath(ExpandEnv(ATarget));
end;

procedure DrawSysIcon(DC: HDC; AKind, AIndex, X, Y: Integer);
var
  IL: HIMAGELIST;
begin
  if AIndex >= PRIVATE_ICON_BASE then
  begin
    DrawPrivateIcon(DC, AKind, AIndex - PRIVATE_ICON_BASE, X, Y, 0);
    Exit;
  end;
  IL := SysImageList(AKind);
  if (IL <> 0) and (AIndex >= 0) then
    ImageList_Draw(IL, AIndex, DC, X, Y, ILD_TRANSPARENT);
end;

procedure DrawSysIconScaled(DC: HDC; AKind, AIndex, X, Y, ASize: Integer);
var
  IL: HIMAGELIST;
  H: HICON;
begin
  if AIndex >= PRIVATE_ICON_BASE then
  begin
    DrawPrivateIcon(DC, AKind, AIndex - PRIVATE_ICON_BASE, X, Y, ASize);
    Exit;
  end;
  IL := SysImageList(AKind);
  if (IL = 0) or (AIndex < 0) then Exit;
  H := ImageList_GetIcon(IL, AIndex, ILD_TRANSPARENT);
  if H = 0 then Exit;
  try
    DrawIconEx(DC, X, Y, H, ASize, ASize, 0, 0, DI_NORMAL);
  finally
    DestroyIcon(H);
  end;
end;

function GetLocalizedName(const APath: string): string;
var
  FI: TSHFileInfo;
begin
  FillChar(FI, SizeOf(FI), 0);
  if SHGetFileInfo(PChar(APath), 0, FI, SizeOf(FI), SHGFI_DISPLAYNAME) <> 0 then
    Result := FI.szDisplayName
  else
    Result := ExtractFileName(ExcludeTrailingPathDelimiter(APath));
end;

function ExpandEnv(const S: string): string;
var
  Buf: array[0..MAX_PATH * 2] of Char;
begin
  if Pos('%', S) = 0 then Exit(S);
  if ExpandEnvironmentStrings(PChar(S), Buf, Length(Buf)) > 0 then
    Result := Buf
  else
    Result := S;
end;

// Reads the target, arguments and working folder from a .lnk file.
// Читает цель, аргументы и рабочую папку из файла .lnk.
function ReadShortcut(const ALnk: string; out ATarget, AArgs, AWorkDir: string): Boolean;
var
  SL: IShellLink;
  PF: IPersistFile;
  Buf: array[0..MAX_PATH] of Char;
  FD: TWin32FindData;
begin
  Result := False;
  ATarget := '';
  AArgs := '';
  AWorkDir := '';
  if not SameText(ExtractFileExt(ALnk), '.lnk') then Exit;
  try
    SL := CreateComObject(CLSID_ShellLink) as IShellLink;
    PF := SL as IPersistFile;
    if not Succeeded(PF.Load(PChar(ALnk), STGM_READ)) then Exit;
    if Succeeded(SL.GetPath(Buf, MAX_PATH, FD, 0)) then ATarget := Buf;
    if Succeeded(SL.GetArguments(Buf, MAX_PATH)) then AArgs := Buf;
    if Succeeded(SL.GetWorkingDirectory(Buf, MAX_PATH)) then AWorkDir := Buf;
    Result := (ATarget <> '');
  except
    Result := False;
  end;
end;

// 32-bit process: a shortcut made by a 64-bit installer can resolve to
// "Program Files (x86)" (WOW64 substitutes the shell's Program Files folder),
// while the program is installed in "Program Files". Returns an existing path.
// 32-битный процесс: ярлык от 64-битной программы установки может указывать на
// "Program Files (x86)" (WOW64 подменяет папку Program Files оболочки), хотя
// программа установлена в "Program Files". Возвращает существующий путь.
function ExistingShortcutTarget(const ATarget, AWorkDir: string): string;
var
  Alt: string;
begin
  Result := ExpandEnv(ATarget);
  if Result = '' then Exit;
  if FileExistsNative(Result) or DirectoryExists(Result) then Exit;
  // 1) The shortcut's working folder + the target file name
  // 1) Рабочая папка ярлыка + имя целевого файла
  if Trim(AWorkDir) <> '' then
  begin
    Alt := IncludeTrailingPathDelimiter(ExpandEnv(AWorkDir)) + ExtractFileName(Result);
    if FileExistsNative(Alt) or DirectoryExists(Alt) then Exit(Alt);
  end;
  // 2) The same path under the real "Program Files"
  // 2) Тот же путь в настоящей папке "Program Files"
  Alt := StringReplace(Result, '\Program Files (x86)\', '\Program Files\',
    [rfIgnoreCase]);
  if (Alt <> Result) and (FileExistsNative(Alt) or DirectoryExists(Alt)) then
    Exit(Alt);
end;

// Fallback launch of a shortcut: the shell cannot start it (see above), so the
// program is started directly with the shortcut's arguments and folder.
// Резервный запуск ярлыка: оболочка не может его запустить (см. выше), поэтому
// программа запускается напрямую с аргументами и папкой из ярлыка.
function LaunchShortcutDirect(const ALnk, AParams: string; AElevated: Boolean;
  AWnd: HWND): Boolean;
var
  Target, Args, Dir: string;
  Verb: PChar;
begin
  Result := False;
  if not ReadShortcut(ALnk, Target, Args, Dir) then Exit;
  Target := ExistingShortcutTarget(Target, Dir);
  if (Target = '') or not (FileExistsNative(Target) or DirectoryExists(Target)) then
    Exit;
  if AParams <> '' then
  begin
    if Args <> '' then Args := Args + ' ';
    Args := Args + AParams;
  end;
  if AElevated then Verb := 'runas' else Verb := nil;
  Result := ShellExecute(AWnd, Verb, PChar(Target), PChar(Args),
    PChar(ExpandEnv(Dir)), SW_SHOWNORMAL) > 32;
end;

// Activation of packaged apps (UWP) and apps registered with an AppUserModelID.
// ShellExecute does not reliably start the virtual "shell:AppsFolder\..." names,
// so the documented Application Activation Manager is used; if it refuses an
// unpackaged app, the shell is asked via Explorer (the usual fallback).
// Активация пакетных приложений (UWP) и приложений с AppUserModelID.
// ShellExecute ненадёжно запускает виртуальные имена «shell:AppsFolder\...»,
// поэтому используется документированный Application Activation Manager; если
// он отказывает непакетному приложению, запрос передаётся оболочке через Explorer
// (обычный резервный способ).
const
  CLSID_ApplicationActivationManager: TGUID = '{45BA127D-10A8-46EA-8AB7-56EA9078943C}';
  IID_IApplicationActivationManager: TGUID = '{2E941141-7F97-4756-BA1D-9DECDE894A3D}';

type
  IApplicationActivationManager = interface(IUnknown)
    ['{2E941141-7F97-4756-BA1D-9DECDE894A3D}']
    function ActivateApplication(const AAppUserModelId: LPCWSTR;
      const AArguments: LPCWSTR; AOptions: Integer; out AProcessId: DWORD): HRESULT; stdcall;
    function ActivateForFile(const AAppUserModelId: LPCWSTR; const AItems: Pointer;
      const AVerb: LPCWSTR; out AProcessId: DWORD): HRESULT; stdcall;
    function ActivateForProtocol(const AAppUserModelId: LPCWSTR; const AItems: Pointer;
      out AProcessId: DWORD): HRESULT; stdcall;
  end;

function ActivateByAppId(const AAppUserModelId: string; AWnd: HWND): Boolean;
var
  Act: IApplicationActivationManager;
  Pid: DWORD;
begin
  Result := False;
  if AAppUserModelId = '' then Exit;
  try
    if Succeeded(CoCreateInstance(CLSID_ApplicationActivationManager, nil,
      CLSCTX_LOCAL_SERVER, IID_IApplicationActivationManager, Act)) then
      Result := Succeeded(Act.ActivateApplication(PChar(AAppUserModelId), nil, 0, Pid));
  except
    Result := False;
  end;
  if not Result then
    Result := ShellExecute(AWnd, nil, 'explorer.exe',
      PChar('shell:AppsFolder\' + AAppUserModelId), nil, SW_SHOWNORMAL) > 32;
end;

function ExecuteTarget(const ATarget, AParams: string; AElevated: Boolean;
  AWnd: HWND): Boolean;
var
  Verb: PChar;
  Par: PChar;
  WorkDir, Path: string;
  IsFile, IsLnk: Boolean;
  St: TFsRedirState;
begin
  // Start-menu entries of packaged/registered apps
  // Пункты «Главного меню» пакетных/зарегистрированных приложений
  if SameText(Copy(ATarget, 1, 18), 'shell:AppsFolder\') then
    Exit(ActivateByAppId(Copy(ATarget, 19, MaxInt), AWnd));
  if AElevated then Verb := 'runas' else Verb := nil;
  if AParams <> '' then Par := PChar(AParams) else Par := nil;
  WorkDir := '';
  Path := ExpandEnv(ATarget);
  IsLnk := SameText(ExtractFileExt(Path), '.lnk') and FileExists(Path);
  // File paths (not shell:/URI): launch without WOW64 redirection so shortcuts to
  // 64-bit programs in System32 work.
  // Пути к файлам (не shell:/URI): запускать без перенаправления WOW64, чтобы работали
  // ярлыки на 64-битные программы в System32.
  IsFile := (Length(Path) > 2) and (Path[2] = ':') and (Path[3] = '\');
  if IsFile then St := FsRedirOff else St.Active := False;
  try
    if IsFile and FileExists(Path) then WorkDir := ExtractFilePath(Path);
    Result := ShellExecute(AWnd, Verb, PChar(Path), Par, PChar(WorkDir), SW_SHOWNORMAL) > 32;
    // The shell could not start the shortcut (e.g. "Program Files (x86)" instead
    // of "Program Files"): start the program from the shortcut directly.
    // Оболочка не смогла запустить ярлык (например, «Program Files (x86)» вместо
    // «Program Files»): запускаем программу из ярлыка напрямую.
    if not Result and IsLnk then
      Result := LaunchShortcutDirect(Path, AParams, AElevated, AWnd);
  finally
    FsRedirOn(St);
  end;
end;

function ResolveShortcutTarget(const ALnk: string): string;
var
  Target, Args, Dir: string;
begin
  Result := '';
  if ReadShortcut(ALnk, Target, Args, Dir) then
    Result := ExistingShortcutTarget(Target, Dir);
end;

function DeleteToRecycleBin(const APath: string; AWnd: HWND;
  ASilent: Boolean): Boolean;
var
  Op: TSHFileOpStruct;
  From: string;
begin
  From := APath + #0#0;                       // double null-terminated / двойной нулевой терминатор
  FillChar(Op, SizeOf(Op), 0);
  Op.Wnd := AWnd;
  Op.wFunc := FO_DELETE;
  Op.pFrom := PChar(From);
  Op.fFlags := FOF_ALLOWUNDO;
  if ASilent then
    Op.fFlags := Op.fFlags or FOF_SILENT or FOF_NOERRORUI or FOF_NOCONFIRMATION;
  Result := (SHFileOperation(Op) = 0) and not Op.fAnyOperationsAborted and
    not FileExists(APath) and not DirectoryExists(APath);
end;

procedure OpenFileLocation(const APath: string);
var
  Target: string;
begin
  // Like Windows: show the Start menu shortcut itself (.lnk) in its folder.
  // Resolving the shortcut would open the target program's folder instead.
  // Как Windows: показать сам ярлык меню «Пуск» (.lnk) в его папке.
  // Разрешение ярлыка открывало бы папку целевой программы.
  Target := ExpandEnv(APath);
  if DirectoryExists(Target) then
    ShellExecute(0, 'open', 'explorer.exe', PChar('"' + Target + '"'), nil, SW_SHOWNORMAL)
  else if FileExistsNative(Target) then
    ShellExecute(0, 'open', 'explorer.exe', PChar('/select,"' + Target + '"'), nil, SW_SHOWNORMAL);
end;

function EnableShutdownPrivilege: Boolean;
var
  Tok: THandle;
  TP: TTokenPrivileges;
  RetLen: DWORD;
begin
  Result := False;
  if not OpenProcessToken(GetCurrentProcess, TOKEN_ADJUST_PRIVILEGES or TOKEN_QUERY, Tok) then Exit;
  try
    if LookupPrivilegeValue(nil, 'SeShutdownPrivilege', TP.Privileges[0].Luid) then
    begin
      TP.PrivilegeCount := 1;
      TP.Privileges[0].Attributes := SE_PRIVILEGE_ENABLED;
      Result := AdjustTokenPrivileges(Tok, False, TP, 0, nil, RetLen);
    end;
  finally
    CloseHandle(Tok);
  end;
end;

function PendingUpdates: Boolean;
var
  Key: HKEY;
  function Exists(const APath: string): Boolean;
  begin
    Result := RegOpenKeyEx(HKEY_LOCAL_MACHINE, PChar(APath), 0,
      KEY_READ or KEY_WOW64_64KEY, Key) = ERROR_SUCCESS;
    if Result then RegCloseKey(Key);
  end;
begin
  // After installed updates; CBS additionally reports pending component updates.
  // После установленных обновлений; CBS дополнительно сообщает об ожидающих обновлениях компонентов.
  Result := Exists('SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired') or
            Exists('SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending');
end;

procedure DoPowerAction(AAction: TPowerAction);
type
  TSetSuspendState = function(Hibernate, ForceCritical, DisableWakeEvent: BOOL): BOOL; stdcall;
var
  Lib: HMODULE;
  Suspend: TSetSuspendState;
begin
  case AAction of
    paShutdown:
      begin
        EnableShutdownPrivilege;
        ExitWindowsEx(EWX_SHUTDOWN, SHUTDOWN_REASON_OTHER);
      end;
    paRestart:
      begin
        EnableShutdownPrivilege;
        ExitWindowsEx(EWX_REBOOT, SHUTDOWN_REASON_OTHER);
      end;
    paUpdateShutdown:
      begin
        EnableShutdownPrivilege;
        InitiateShutdownW(nil, nil, 0, SHUTDOWN_POWEROFF or SHUTDOWN_INSTALL_UPDATES,
          SHUTDOWN_REASON_OTHER);
      end;
    paUpdateRestart:
      begin
        EnableShutdownPrivilege;
        InitiateShutdownW(nil, nil, 0, SHUTDOWN_RESTART or SHUTDOWN_INSTALL_UPDATES,
          SHUTDOWN_REASON_OTHER);
      end;
    paSignOut:
      ExitWindowsEx(EWX_LOGOFF, SHUTDOWN_REASON_OTHER);
    paLock:
      LockWorkStation;
    paSwitchUser:
      ShellExecute(0, 'open', 'tsdiscon.exe', nil, nil, SW_HIDE);
    paSleep, paHibernate:
      begin
        Lib := LoadLibrary('powrprof.dll');
        if Lib <> 0 then
        try
          Suspend := GetProcAddress(Lib, 'SetSuspendState');
          if Assigned(Suspend) then Suspend(AAction = paHibernate, False, False);
        finally
          FreeLibrary(Lib);
        end;
      end;
  end;
end;

function IsWindows11: Boolean;
type
  TRtlGetVersion = function(var Info: TOSVersionInfoEx): LongInt; stdcall;
var
  Fn: TRtlGetVersion;
  VI: TOSVersionInfoEx;
begin
  Result := False;
  Fn := GetProcAddress(GetModuleHandle('ntdll.dll'), 'RtlGetVersion');
  if Assigned(Fn) then
  begin
    FillChar(VI, SizeOf(VI), 0);
    VI.dwOSVersionInfoSize := SizeOf(VI);
    if Fn(VI) = 0 then Result := VI.dwBuildNumber >= 22000;
  end;
end;

initialization
  GPrivLock := TObject.Create;
  GPrivKeys := TDictionary<string, Integer>.Create;
  GPrivFiles := TList<string>.Create;
  GPrivIdx := TList<Integer>.Create;
  GPrivIcons := TDictionary<Integer, HICON>.Create;

finalization
  GPrivIcons.Free;
  GPrivIdx.Free;
  GPrivFiles.Free;
  GPrivKeys.Free;
  GPrivLock.Free;

end.
