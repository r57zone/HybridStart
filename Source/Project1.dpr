program Project1;

uses
  Winapi.Windows,
  System.SysUtils,
  Vcl.Forms,
  uPaths in 'uPaths.pas',
  uLang in 'uLang.pas',
  uSettings in 'uSettings.pas',
  uWeather in 'uWeather.pas',
  uShellUtils in 'uShellUtils.pas',
  uProgramCache in 'uProgramCache.pas',
  uIconOverride in 'uIconOverride.pas',
  uPngScale in 'uPngScale.pas',
  uRestart in 'uRestart.pas',
  uPinned in 'uPinned.pas',
  uInputHooks in 'uInputHooks.pas',
  uTaskbar in 'uTaskbar.pas',
  uTheme in 'uTheme.pas',
  uTileGrid in 'uTileGrid.pas',
  uProgramList in 'uProgramList.pas',
  uSettingsForm in 'uSettingsForm.pas' {SettingsForm},
  uWeatherForm in 'uWeatherForm.pas' {WeatherForm},
  uStartMenuForm in 'uStartMenuForm.pas' {StartMenuForm};

{$R *.res}

// Reads "-lang <Language>" from the command line (for debugging).
// Читает "-lang <Язык>" из командной строки (для отладки).
function LangOverride: string;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to ParamCount do
    if SameText(ParamStr(I), '-lang') and (I < ParamCount) then
      Result := ParamStr(I + 1);
end;

const
  APP_VERSION = '1.0';

var
  Mutex: THandle;

begin
  AppVersion := APP_VERSION;
  // Only one instance: otherwise two hooks would process the same Win key.
  // If this instance replaces a running one ("Apply" in the settings form),
  // wait until the old process exits.
  // Только один экземпляр: иначе два хука обрабатывали бы одну клавишу Win.
  // Если этот экземпляр заменяет запущенный («Применить» в настройках),
  // ждём завершения старого процесса.
  WaitForPredecessor;
  Mutex := CreateMutex(nil, True, 'StartMenuXE.SingleInstance');
  if GetLastError = ERROR_ALREADY_EXISTS then Exit;

  // 32-bit on 64-bit Windows: use the 64-bit program folders.
  // 32 бита под 64-битной Windows: использовать 64-битные папки программ.
  FixWow64Environment;

  AppSettings := TAppSettings.Create;
  AppSettings.Load;
  InitLanguage(LangOverride);

  Application.Initialize;
  Application.MainFormOnTaskbar := False;
  Application.ShowMainForm := False;
  Application.Title := 'StartMenuXE';
  Application.CreateForm(TStartMenuForm, StartMenuForm);
  // The hidden TApplication window carries WS_EX_APPWINDOW. If it becomes visible
  // (e.g. when showing the menu), the app appears in the taskbar. So mark it
  // permanently as a tool window and hide it.
  // Скрытое окно TApplication имеет WS_EX_APPWINDOW. Если оно станет видимым
  // (например, при показе меню), приложение появится на панели задач. Поэтому
  // помечаем его постоянно как tool window и скрываем.
  SetWindowLong(Application.Handle, GWL_EXSTYLE,
    (GetWindowLong(Application.Handle, GWL_EXSTYLE) or WS_EX_TOOLWINDOW) and not WS_EX_APPWINDOW);
  ShowWindow(Application.Handle, SW_HIDE);
  Application.Run;
  AppSettings.Free;
  CloseHandle(Mutex);
end.
