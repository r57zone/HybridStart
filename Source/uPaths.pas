unit uPaths;

// Storage locations. Configuration and tile data live in the application folder
// (portable). If it is not writable (e.g. Program Files), the app falls back to
// %APPDATA%\StartMenuXE.
// Расположение данных. Конфигурация и данные плиток хранятся в папке приложения
// (портативно). Если она недоступна для записи (например, Program Files),
// используется %APPDATA%\StartMenuXE.

interface

function ExeDir: string;
function DataDir: string;
// Folder with the language files (*.ini): "Lang" next to the exe or up to 3 levels above
// Папка с языковыми файлами (*.ini): "Lang" рядом с exe или до 3 уровней выше
function LangDir: string;
// Folder with the themes (subfolders with theme.ini + PNG images): "Themes" like LangDir
// Папка с темами (подпапки с theme.ini + PNG-изображениями): "Themes" как LangDir
function ThemesDir: string;
// Folder with the general PNG icons: "Icons" like LangDir
// Папка с общими PNG-значками: "Icons" как LangDir
function IconsDir: string;
// Folder with the weather PNG icons: "Icons\Weather" like LangDir;
// the legacy "WeatherIcons" folder is still accepted.
// Папка с PNG-значками погоды: "Icons\Weather" как LangDir;
// старая папка "WeatherIcons" тоже поддерживается.
function WeatherIconsDir: string;

implementation

uses
  System.SysUtils, System.Classes;

var
  GDataDir: string;

function ExeDir: string;
begin
  Result := ExtractFilePath(ParamStr(0));
end;

function IsWritable(const ADir: string): Boolean;
var
  FS: TFileStream;
  Probe: string;
begin
  Probe := ADir + '.write_test.tmp';
  try
    FS := TFileStream.Create(Probe, fmCreate);
    FS.Free;
    DeleteFile(Probe);
    Result := True;
  except
    Result := False;
  end;
end;

function DataDir: string;
begin
  if GDataDir = '' then
  begin
    if IsWritable(ExeDir) then
      GDataDir := ExeDir
    else
    begin
      GDataDir := IncludeTrailingPathDelimiter(GetEnvironmentVariable('APPDATA')) + 'StartMenuXE\';
      ForceDirectories(GDataDir);
    end;
  end;
  Result := GDataDir;
end;

function LangDir: string;
var
  I: Integer;
  Base: string;
begin
  Base := ExeDir;
  for I := 0 to 3 do
  begin
    if DirectoryExists(Base + 'Lang') then Exit(Base + 'Lang\');
    Base := Base + '..\';
  end;
  Result := ExeDir + 'Lang\';
end;

function ThemesDir: string;
var
  I: Integer;
  Base: string;
begin
  Base := ExeDir;
  for I := 0 to 3 do
  begin
    if DirectoryExists(Base + 'Themes') then Exit(Base + 'Themes\');
    Base := Base + '..\';
  end;
  Result := ExeDir + 'Themes\';
end;

function IconsDir: string;
var
  I: Integer;
  Base: string;
begin
  Base := ExeDir;
  for I := 0 to 3 do
  begin
    if DirectoryExists(Base + 'Icons') then Exit(Base + 'Icons\');
    Base := Base + '..\';
  end;
  Result := ExeDir + 'Icons\';
end;

function WeatherIconsDir: string;
var
  I: Integer;
  Base: string;
begin
  Base := ExeDir;
  for I := 0 to 3 do
  begin
    if DirectoryExists(Base + 'Icons\Weather') then Exit(Base + 'Icons\Weather\');
    Base := Base + '..\';
  end;
  // Legacy location: "WeatherIcons" next to the exe
  // Прежнее расположение: "WeatherIcons" рядом с exe
  Base := ExeDir;
  for I := 0 to 3 do
  begin
    if DirectoryExists(Base + 'WeatherIcons') then Exit(Base + 'WeatherIcons\');
    Base := Base + '..\';
  end;
  Result := ExeDir + 'Icons\Weather\';
end;

end.
