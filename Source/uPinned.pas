unit uPinned;

// Programs pinned in the program list (like Windows 7).
// Location: %APPDATA%\Microsoft\Internet Explorer\Quick Launch\User Pinned\StartMenu\
// Each entry is a shortcut (.lnk/.url/.appref-ms) in this folder.
// Закреплённые программы в списке программ (как в Windows 7).
// Расположение: %APPDATA%\Microsoft\Internet Explorer\Quick Launch\User Pinned\StartMenu\
// Каждый элемент — ярлык (.lnk/.url/.appref-ms) в этой папке.

interface

uses
  Winapi.Windows, Winapi.ShlObj, Winapi.ActiveX, System.SysUtils, System.Classes,
  System.Generics.Collections, System.Generics.Defaults, System.Win.ComObj,
  uProgramCache, uShellUtils;

type
  TPinnedStore = class
  private
    FDir: string;
    FItems: TObjectList<TAppNode>;
  public
    constructor Create;
    destructor Destroy; override;
    // Reloads the folder (small, so done each time the menu opens).
    // Note: old TAppNode references become invalid.
    // Перечитывает папку (она небольшая, поэтому при каждом открытии меню).
    // Внимание: старые ссылки на TAppNode при этом становятся недействительными.
    procedure Reload;
    function Pin(ANode: TAppNode): Boolean;
    procedure Unpin(ANode: TAppNode);
    function Contains(ANode: TAppNode): Boolean;
    property Items: TObjectList<TAppNode> read FItems;
    property Dir: string read FDir;
  end;

implementation

function IsShortcutExt(const AExt: string): Boolean;
begin
  Result := SameText(AExt, '.lnk') or SameText(AExt, '.url') or SameText(AExt, '.appref-ms');
end;

function CreateShortcut(const ATarget, ALnkPath: string): Boolean;
var
  SL: IShellLink;
  PF: IPersistFile;
  Target: string;
begin
  Result := False;
  try
    Target := ExpandEnv(ATarget);
    SL := CreateComObject(CLSID_ShellLink) as IShellLink;
    SL.SetPath(PChar(Target));
    SL.SetWorkingDirectory(PChar(ExtractFilePath(Target)));
    PF := SL as IPersistFile;
    Result := Succeeded(PF.Save(PChar(ALnkPath), True));
  except
    Result := False;
  end;
end;

// TPinnedStore

constructor TPinnedStore.Create;
begin
  inherited;
  FItems := TObjectList<TAppNode>.Create(True);
  FDir := IncludeTrailingPathDelimiter(GetEnvironmentVariable('APPDATA')) +
    'Microsoft\Internet Explorer\Quick Launch\User Pinned\StartMenu\';
  if not DirectoryExists(FDir) then ForceDirectories(FDir);
end;

destructor TPinnedStore.Destroy;
begin
  FItems.Free;
  inherited;
end;

procedure TPinnedStore.Reload;
var
  SR: TSearchRec;
  Nm: string;
begin
  FItems.Clear;
  if FindFirst(FDir + '*', faAnyFile, SR) = 0 then
  try
    repeat
      if SR.Attr and (faDirectory or faHidden or faSysFile) <> 0 then Continue;
      if not IsShortcutExt(ExtractFileExt(SR.Name)) then Continue;
      Nm := GetLocalizedName(FDir + SR.Name);
      if SameText(ExtractFileExt(Nm), ExtractFileExt(SR.Name)) then Nm := ChangeFileExt(Nm, '');
      if Nm = '' then Nm := ChangeFileExt(SR.Name, '');
      FItems.Add(TAppNode.Create(Nm, FDir + SR.Name, False));
    until FindNext(SR) <> 0;
  finally
    FindClose(SR);
  end;
  FItems.Sort(TComparer<TAppNode>.Construct(
    function(const A, B: TAppNode): Integer
    begin
      Result := CompareText(A.Name, B.Name);
    end));
end;

function TPinnedStore.Pin(ANode: TAppNode): Boolean;
var
  Dest: string;
begin
  Result := False;
  if (ANode = nil) or ANode.IsFolder then Exit;
  if not DirectoryExists(FDir) then ForceDirectories(FDir);
  if IsShortcutExt(ExtractFileExt(ANode.Path)) then
  begin
    Dest := FDir + ExtractFileName(ANode.Path);
    Result := FileExists(Dest) or CopyFile(PChar(ANode.Path), PChar(Dest), True);
  end
  else
  begin
    Dest := FDir + ANode.Name + '.lnk';
    Result := FileExists(Dest) or CreateShortcut(ANode.Path, Dest);
  end;
end;

procedure TPinnedStore.Unpin(ANode: TAppNode);
begin
  if (ANode <> nil) and Contains(ANode) then DeleteFile(PChar(ANode.Path));
end;

function TPinnedStore.Contains(ANode: TAppNode): Boolean;
begin
  Result := (ANode <> nil) and (FItems.IndexOf(ANode) >= 0);
end;

end.
