unit uLang;

// Translations from UTF-8 INI files in the "Lang" folder: <Language>.ini
// Переводы из UTF-8 INI-файлов в папке "Lang": <Язык>.ini
// Sections: [Info] Name, [Strings] texts, [UI] captions, [Folders] folder names.
// Секции: [Info] Name, [Strings] тексты, [UI] подписи, [Folders] имена папок.
// The language is detected from Windows; "-lang <Name>" overrides it (debug).
// Язык определяется по Windows; "-lang <Имя>" переопределяет его (отладка).

interface

uses
  System.Classes;

var
  CurrentLang: string = 'english';

// AOverride = '' -> detect from the Windows UI language.
// AOverride = '' -> определить по языку интерфейса Windows.
procedure InitLanguage(const AOverride: string);
function Tr(const AKey: string): string;
// Sets all owner component captions by name (section [UI]).
// Устанавливает подписи компонентов владельца по имени (секция [UI]).
procedure TranslateComponent(AOwner: TComponent);
// Folder names: section [Folders] in <Language>.ini (empty = keep raw name).
// Имена папок: секция [Folders] в <Language>.ini (пусто = исходное имя).
function FolderCaption(const ARawName: string): string;

implementation

uses
  Winapi.Windows, System.SysUtils, System.IniFiles, System.TypInfo,
  System.Generics.Collections, uPaths;

var
  GStrings: TDictionary<string, string>;
  GUI: TDictionary<string, string>;
  GFolderCaps: TDictionary<string, string>;

procedure Add(const AKey, AValue: string);
begin
  GStrings.AddOrSetValue(AKey, AValue);
end;

procedure TableEn;
begin
  Add('TileComputer', 'Computer');
  Add('TileControlPanel', 'Control Panel');
  Add('TileSettings', 'Settings');
  Add('TileDocuments', 'Documents');
  Add('TileDownloads', 'Downloads');
  Add('TilePictures', 'Pictures');
  Add('TileMusic', 'Music');
  Add('TileVideos', 'Videos');
  Add('TileNetwork', 'Network');
  Add('TileRecycle', 'Recycle Bin');
  Add('TileRun', 'Run');
  Add('TileCmd', 'Command Prompt');
  Add('TileTaskMgr', 'Task Manager');
  Add('TileDevMgmt', 'Device Manager');
  Add('TileAppWiz', 'Programs and Features');
  Add('TileAdminTools', 'Administrative Tools');
  // Curated Control Panel applets (search-only virtual entries) and their search aliases
  // Отобранные апплеты Панели управления (виртуальные записи только для поиска) и их псевдонимы
  Add('CpRegedit', 'Registry Editor');
  Add('CpGameControllers', 'Game Controllers');
  Add('CpMouse', 'Mouse');
  Add('CpKeyboard', 'Keyboard');
  Add('CpDesktopIcons', 'Desktop Icon Settings');
  Add('CpFolderOptions', 'File Explorer Options');
  Add('CpDateTime', 'Date and Time');
  Add('CpPower', 'Power Options');
  Add('CpSound', 'Sound');
  Add('CpNetworkConn', 'Network Connections');
  Add('CpSystem', 'System');
  Add('CpFirewall', 'Windows Defender Firewall');
  Add('CpCompMgmt', 'Computer Management');
  Add('CpDiskMgmt', 'Disk Management');
  Add('CpServices', 'Services');
  Add('CpEventViewer', 'Event Viewer');
  Add('CpTaskScheduler', 'Task Scheduler');
  Add('CpMsConfig', 'System Configuration');
  Add('CpDiskCleanup', 'Disk Cleanup');
  Add('CpWindowsFeatures', 'Windows Features');
  Add('CpRegion', 'Region');
  Add('CpInternet', 'Internet Options');
  Add('CpRegeditAlias', 'regedit;registry editor;registry');
  Add('CpGameControllersAlias', 'joy.cpl;game controllers;gamepad;joystick');
  Add('CpMouseAlias', 'main.cpl;mouse.cpl;mouse;mouse properties');
  Add('CpKeyboardAlias', 'keyboard;main.cpl;keyboard properties');
  Add('CpDesktopIconsAlias', 'desk.cpl;desktop icon settings;desktop icons;show desktop icons');
  Add('CpAppWizAlias', 'appwiz.cpl;uninstall;uninstall a program;uninstall programs;programs and features');
  Add('CpFolderOptionsAlias', 'folders;folder options;file explorer options;explorer options');
  Add('CpDateTimeAlias', 'timedate.cpl;date and time;date;time');
  Add('CpPowerAlias', 'powercfg.cpl;power options;power plan;power plans');
  Add('CpSoundAlias', 'mmsys.cpl;sound;audio;volume');
  Add('CpNetworkConnAlias', 'ncpa.cpl;network connections;network;network adapters');
  Add('CpSystemAlias', 'sysdm.cpl;system;system properties;environment variables');
  Add('CpFirewallAlias', 'firewall.cpl;firewall;windows firewall;windows defender firewall');
  Add('CpDevMgmtAlias', 'devmgmt.msc;device manager');
  Add('CpCompMgmtAlias', 'compmgmt.msc;computer management');
  Add('CpDiskMgmtAlias', 'diskmgmt.msc;disk management;disks');
  Add('CpServicesAlias', 'services.msc;services');
  Add('CpEventViewerAlias', 'eventvwr.msc;event viewer;event log;events');
  Add('CpTaskSchedulerAlias', 'taskschd.msc;task scheduler;scheduler');
  Add('CpMsConfigAlias', 'msconfig;msconfig.exe;system configuration;startup');
  Add('CpDiskCleanupAlias', 'cleanmgr;cleanmgr.exe;disk cleanup');
  Add('CpWindowsFeaturesAlias', 'optionalfeatures;optionalfeatures.exe;windows features;turn windows features on or off');
  Add('CpRegionAlias', 'intl.cpl;region;language;formats');
  Add('CpInternetAlias', 'inetcpl.cpl;internet options;internet;internet properties');
  Add('ProgNotepad', 'Notepad');
  Add('ProgCalc', 'Calculator');
  Add('ProgPaint', 'Paint');
  Add('ProgSnip', 'Snipping Tool');
  Add('ProgPowerShell', 'Windows PowerShell');
  Add('ProgExplorer', 'File Explorer');
  Add('AllPrograms', 'All Programs');
  Add('Back', 'Back');
  Add('Search', 'Search programs and files');
  Add('Power', 'Power');
  Add('Shutdown', 'Shut down');
  Add('More', 'More options');
  Add('Settings', 'Settings');
  Add('Documents', 'Documents');
  Add('Pictures', 'Pictures');
  Add('AboutText', 'HybridStart');
  Add('SettingsResetConfirm', 'Reset the tiles to the default layout?');
  Add('QuickControl', 'Control Panel / Settings');
  Add('RenameTitle', 'Rename tile');
  Add('RenamePrompt', 'Name:');
  Add('GridTitle', 'Choose a program or script');
  Add('GridFolderTitle', 'Choose a folder');
  Add('GridFilter', 'Programs and scripts (*.exe;*.bat)|*.exe;*.bat|All files (*.*)|*.*');
  Add('QuickTitle', 'Choose a program or shortcut');
  Add('QuickFilter', 'Programs and shortcuts (*.exe;*.lnk)|*.exe;*.lnk|All files (*.*)|*.*');
  Add('Weather', 'Weather');
  Add('WeatherAttribution', 'Weather data by Open-Meteo.com (CC BY 4.0)');
  Add('WeatherNotConfigured', 'Choose a city or enter coordinates');
  Add('WeatherLoading', 'Loading weather...');
  Add('WeatherNoResults', 'No matching cities found');
  Add('WeatherInvalidCoords', 'Invalid coordinates. Latitude: -90..90, longitude: -180..180.');
  Add('WeatherFetchFailed', 'Could not load weather');
  Add('WeatherUpdated', 'Updated:');
  Add('WxClear', 'Clear');
  Add('WxPartlyCloudy', 'Partly cloudy');
  Add('WxCloudy', 'Cloudy');
  Add('WxFog', 'Fog');
  Add('WxDrizzle', 'Drizzle');
  Add('WxRain', 'Rain');
  Add('WxSnow', 'Snow');
  Add('WxThunder', 'Thunderstorm');
  Add('WxShowers', 'Showers');
  Add('WxSnowShowers', 'Snow showers');
  Add('WxUnknown', 'Unknown');
end;

// Returns a locale string like "Russian" for the current UI language.
// Возвращает строку локали вида "Russian" для текущего языка интерфейса.
function GetLocaleInformation(Flag: LCTYPE): string;
var
  Buf: array[0..255] of Char;
begin
  if GetLocaleInfo((DWORD(SORT_DEFAULT) shl 16) or Word(GetUserDefaultUILanguage),
    Flag, Buf, Length(Buf)) <= 0 then
    Result := ''
  else
    Result := Buf;
end;

// Chooses <Language>.ini from the locale; falls back to English.ini.
// Выбирает <Language>.ini по локали; иначе English.ini.
function DefaultLanguageFile: string;
var
  Name: string;
begin
  Name := Trim(GetLocaleInformation(LOCALE_SENGLANGUAGE));
  if SameText(Name, 'Chinese (Simplified)') then
    Name := 'ChineseSimplified'
  else if SameText(Name, 'Chinese (Traditional)') then
    Name := 'ChineseTraditional'
  else if SameText(Name, 'Portuguese') and
    SameText(Trim(GetLocaleInformation(LOCALE_SENGCOUNTRY)), 'Brazil') then
    Name := 'PortugueseBrazil';
  if Name = '' then Name := 'English';
  Result := Name + '.ini';
  if not FileExists(LangDir + Result) then Result := 'English.ini';
end;

// True for real keys (skips comment lines parsed as keys, e.g. "# En ...").
// True для настоящих ключей (пропускает строки-комментарии вида "# En ...").
function IsKey(const K: string): Boolean;
begin
  Result := (K <> '') and (K[1] <> '#') and (K[1] <> ';');
end;

procedure LoadFile(const ABase: string);
var
  Ini: TMemIniFile;
  Keys: TStringList;
  K: string;
begin
  Ini := TMemIniFile.Create(LangDir + ABase + '.ini', TEncoding.UTF8);
  try
    Keys := TStringList.Create;
    try
      Ini.ReadSection('Strings', Keys);
      for K in Keys do
        if IsKey(K) then GStrings.AddOrSetValue(K, Ini.ReadString('Strings', K, ''));
      Keys.Clear;
      Ini.ReadSection('UI', Keys);
      for K in Keys do
        if IsKey(K) then GUI.AddOrSetValue(K, Ini.ReadString('UI', K, ''));
    finally
      Keys.Free;
    end;
  finally
    Ini.Free;
  end;
end;

// Folder names from the [Folders] section of the language file (including English).
// Имена папок из секции [Folders] языкового файла (включая английский).
procedure LoadFolderNames(const ABase: string);
var
  Ini: TMemIniFile;
  Keys: TStringList;
  K, V: string;
begin
  if not FileExists(LangDir + ABase + '.ini') then Exit;
  Ini := TMemIniFile.Create(LangDir + ABase + '.ini', TEncoding.UTF8);
  try
    Keys := TStringList.Create;
    try
      Ini.ReadSection('Folders', Keys);
      for K in Keys do
      begin
        if not IsKey(K) then Continue;
        V := Trim(Ini.ReadString('Folders', K, ''));
        if V <> '' then GFolderCaps.AddOrSetValue(LowerCase(K), V);
      end;
    finally
      Keys.Free;
    end;
  finally
    Ini.Free;
  end;
end;

function FolderCaption(const ARawName: string): string;
begin
  if not GFolderCaps.TryGetValue(LowerCase(ARawName), Result) then Result := '';
end;

procedure InitLanguage(const AOverride: string);
var
  FileName, Base: string;
begin
  if Trim(AOverride) <> '' then
  begin
    FileName := ExtractFileName(Trim(AOverride));
    if ExtractFileExt(FileName) = '' then FileName := FileName + '.ini';
    if not FileExists(LangDir + FileName) then FileName := 'English.ini';
  end
  else
    FileName := DefaultLanguageFile;
  Base := ChangeFileExt(FileName, '');
  CurrentLang := LowerCase(Base);
  GStrings.Clear;
  GUI.Clear;
  GFolderCaps.Clear;
  // Built-in English fallback / Встроенный английский резерв
  TableEn;
  try
    // Strings and UI / Тексты и подписи
    LoadFile(Base);
  except
    // Broken file -> built-in English / Битый файл -> английский
  end;
  try
    // [Folders] / [Folders]
    LoadFolderNames(Base);
  except
    // Broken file -> no renaming / Битый файл -> без переименования
  end;
end;

function Tr(const AKey: string): string;
begin
  if not GStrings.TryGetValue(AKey, Result) then Result := AKey;
end;

// [UI] keys omit the component prefix (lbl/btn/mi); acronym domains use a dot:
// "TileOpen", "PC.Open", "CP.Services".
// Ключи [UI] без префикса компонента (lbl/btn/mi); домены-аббревиатуры с точкой:
// "TileOpen", "PC.Open", "CP.Services".
function UICaption(const AName: string; out AValue: string): Boolean;
var
  Key, Prefix, Rest: string;
begin
  if GUI.TryGetValue(AName, AValue) then Exit(True);
  if Copy(AName, 1, 3) = 'lbl' then
    Key := Copy(AName, 4, MaxInt)
  else if Copy(AName, 1, 3) = 'btn' then
    Key := Copy(AName, 4, MaxInt)
  else if Copy(AName, 1, 2) = 'mi' then
    Key := Copy(AName, 3, MaxInt)
  else
    Exit(False);
  if Key = '' then Exit(False);
  if GUI.TryGetValue(Key, AValue) then Exit(True);
  Prefix := Copy(Key, 1, 2);
  if (Prefix = 'Pc') or (Prefix = 'Cp') or (Prefix = 'Qc') or
     (Prefix = 'Qk') or (Prefix = 'Ql') then
  begin
    Rest := Copy(Key, 3, MaxInt);
    Result := (Rest <> '') and
      GUI.TryGetValue(UpperCase(Prefix) + '.' + Rest, AValue);
  end
  else
    Result := False;
end;

procedure TranslateComponent(AOwner: TComponent);
var
  I: Integer;
  C: TComponent;
  V: string;
begin
  if (AOwner <> nil) and UICaption(AOwner.Name, V) and IsPublishedProp(AOwner, 'Caption') then
    SetStrProp(AOwner, 'Caption', V);
  for I := 0 to AOwner.ComponentCount - 1 do
  begin
    C := AOwner.Components[I];
    if (C.Name <> '') and UICaption(C.Name, V) and IsPublishedProp(C, 'Caption') then
      SetStrProp(C, 'Caption', V);
  end;
end;

initialization
  GStrings := TDictionary<string, string>.Create;
  GUI := TDictionary<string, string>.Create;
  GFolderCaps := TDictionary<string, string>.Create;
  TableEn;

finalization
  GFolderCaps.Free;
  GUI.Free;
  GStrings.Free;

end.
