unit uRestart;

// Restarting the program (the "Apply" button in the settings form).
// The new instance is started at once, but it waits until the current one
// exits: only then does the single-instance mutex become free. The PID of the
// previous process is passed in "-wait-for <pid>".
// Перезапуск программы (кнопка «Применить» в настройках).
// Новый экземпляр запускается сразу, но ждёт завершения текущего: только тогда
// освобождается mutex единственного экземпляра. PID предыдущего процесса
// передаётся в "-wait-for <pid>".

interface

// Called at startup before the single-instance mutex is created.
// Вызывается при запуске до создания mutex единственного экземпляра.
procedure WaitForPredecessor;

// Starts a new instance of this program and terminates the current one.
// Запускает новый экземпляр программы и завершает текущий.
procedure RestartProgram;

implementation

uses
  Winapi.Windows, System.SysUtils, Vcl.Forms;

const
  WAIT_PARAM = '-wait-for';
  // Safety limit: do not block forever if the old process hangs
  // Ограничение: не ждать вечно, если старый процесс завис
  WAIT_MS = 10000;

procedure WaitForPredecessor;
var
  I: Integer;
  Pid: DWORD;
  H: THandle;
begin
  for I := 1 to ParamCount - 1 do
    if SameText(ParamStr(I), WAIT_PARAM) then
    begin
      Pid := DWORD(StrToIntDef(ParamStr(I + 1), 0));
      if Pid = 0 then Exit;
      H := OpenProcess(SYNCHRONIZE, False, Pid);
      if H <> 0 then
      begin
        WaitForSingleObject(H, WAIT_MS);
        CloseHandle(H);
      end;
      Exit;
    end;
end;

procedure RestartProgram;
var
  Exe, CmdLine: string;
  SI: TStartupInfo;
  PI: TProcessInformation;
begin
  Exe := ExpandFileName(ParamStr(0));
  CmdLine := '"' + Exe + '" ' + WAIT_PARAM + ' ' + IntToStr(GetCurrentProcessId);
  FillChar(SI, SizeOf(SI), 0);
  SI.cb := SizeOf(SI);
  if CreateProcess(PChar(Exe), PChar(CmdLine), nil, nil, False, 0, nil,
    PChar(ExtractFilePath(Exe)), SI, PI) then
  begin
    CloseHandle(PI.hThread);
    CloseHandle(PI.hProcess);
  end;
  Application.Terminate;
end;

end.
