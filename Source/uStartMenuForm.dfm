object StartMenuForm: TStartMenuForm
  Left = 0
  Top = 0
  BorderStyle = bsNone
  Caption = 'HybridStart'
  ClientHeight = 472
  ClientWidth = 500
  Color = clWhite
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -12
  Font.Name = 'Segoe UI'
  Font.Style = []
  KeyPreview = True
  Position = poDesigned
  TextHeight = 15
  object PopupTile: TPopupMenu
    OnPopup = TileMenuPopup
    Left = 24
    Top = 24
    object miTileOpen: TMenuItem
      Caption = 'Open'
      OnClick = TileOpenClick
    end
    object miTileRefreshSep: TMenuItem
      Caption = '-'
      Visible = False
    end
    object miTileRefresh: TMenuItem
      Caption = 'Refresh'
      Visible = False
      OnClick = TileRefreshClick
    end
    object miTileDocSep: TMenuItem
      Caption = '-'
      Visible = False
    end
    object miTilePictures: TMenuItem
      Caption = 'Pictures'
      Hint = 'shell:My Pictures'
      Visible = False
      OnClick = TileDocumentsClick
    end
    object miTileVideos: TMenuItem
      Caption = 'Videos'
      Hint = 'shell:My Video'
      Visible = False
      OnClick = TileDocumentsClick
    end
    object miTileMusic: TMenuItem
      Caption = 'Music'
      Hint = 'shell:My Music'
      Visible = False
      OnClick = TileDocumentsClick
    end
    object miTileRunAs: TMenuItem
      Caption = 'Run as administrator'
      OnClick = TileRunAsClick
    end
    object miTileSep1: TMenuItem
      Caption = '-'
    end
    object miTileUnpin: TMenuItem
      Caption = 'Unpin from Start'
      OnClick = TileUnpinClick
    end
    object miTileResize: TMenuItem
      Caption = 'Resize'
      object miTileSmall: TMenuItem
        Tag = 1
        Caption = 'Small'
        GroupIndex = 1
        RadioItem = True
        OnClick = TileSizeClick
      end
      object miTileLarge: TMenuItem
        Tag = 2
        Caption = 'Large'
        GroupIndex = 1
        RadioItem = True
        OnClick = TileSizeClick
      end
    end
    object miTileRename: TMenuItem
      Caption = 'Rename...'
      OnClick = TileRenameClick
    end
    object miTileSep2: TMenuItem
      Tag = 4
      Caption = '-'
    end
    object miTileLocation: TMenuItem
      Tag = 3
      Caption = 'Open file location'
      OnClick = TileLocationClick
    end
  end
  object PopupComputer: TPopupMenu
    OnPopup = TileMenuPopup
    Left = 64
    Top = 24
    object miPcOpen: TMenuItem
      Caption = 'Open'
      OnClick = TileOpenClick
    end
    object miPcManage: TMenuItem
      Caption = 'Manage'
      Hint = 'compmgmt.msc'
      OnClick = CmdClick
    end
    object miComputerSep1: TMenuItem
      Caption = '-'
    end
    object miPcUnpin: TMenuItem
      Caption = 'Unpin from Start'
      OnClick = TileUnpinClick
    end
    object miPcResize: TMenuItem
      Caption = 'Resize'
      object miPcSmall: TMenuItem
        Tag = 1
        Caption = 'Small'
        GroupIndex = 1
        RadioItem = True
        OnClick = TileSizeClick
      end
      object miPcLarge: TMenuItem
        Tag = 2
        Caption = 'Large'
        GroupIndex = 1
        RadioItem = True
        OnClick = TileSizeClick
      end
    end
    object miPcRename: TMenuItem
      Caption = 'Rename...'
      OnClick = TileRenameClick
    end
    object miComputerSep2: TMenuItem
      Caption = '-'
    end
    object miPcNetwork: TMenuItem
      Caption = 'Network'
      Hint = 'shell:NetworkPlacesFolder'
      OnClick = CmdClick
    end
    object miPcMapDrive: TMenuItem
      Caption = 'Map network drive...'
      Hint = 'cmd:mapdrive'
      OnClick = CmdClick
    end
    object miPcDisconnect: TMenuItem
      Caption = 'Disconnect network drive...'
      Hint = 'cmd:disconnectdrive'
      OnClick = CmdClick
    end
    object miComputerSep3: TMenuItem
      Caption = '-'
    end
    object miPcShowDesktop: TMenuItem
      Caption = 'Show on desktop'
      Hint = 'rundll32|shell32.dll,Control_RunDLL desk.cpl,,5'
      OnClick = CmdClick
    end
    object miPcSysParams: TMenuItem
      Caption = 'System settings'
      Hint = 'control|sysdm.cpl'
      OnClick = CmdClick
    end
    object miPcSettings: TMenuItem
      Caption = 'Settings'
      Hint = 'ms-settings:'
      OnClick = CmdClick
    end
    object miComputerSep4: TMenuItem
      Caption = '-'
    end
    object miPcProperties: TMenuItem
      Caption = 'Properties'
      Hint = 'explorer|shell:::{BB06C0E4-D293-4f75-8A90-CB05B6477EEE}'
      OnClick = CmdClick
    end
  end
  object PopupControl: TPopupMenu
    OnPopup = TileMenuPopup
    Left = 104
    Top = 24
    object miCpOpen: TMenuItem
      Caption = 'Open'
      OnClick = TileOpenClick
    end
    object miControlSep1: TMenuItem
      Caption = '-'
    end
    object miCpUnpin: TMenuItem
      Caption = 'Unpin from Start'
      OnClick = TileUnpinClick
    end
    object miCpResize: TMenuItem
      Caption = 'Resize'
      object miCpSmall: TMenuItem
        Tag = 1
        Caption = 'Small'
        GroupIndex = 1
        RadioItem = True
        OnClick = TileSizeClick
      end
      object miCpLarge: TMenuItem
        Tag = 2
        Caption = 'Large'
        GroupIndex = 1
        RadioItem = True
        OnClick = TileSizeClick
      end
    end
    object miCpRename: TMenuItem
      Caption = 'Rename...'
      OnClick = TileRenameClick
    end
    object miControlSep2: TMenuItem
      Caption = '-'
    end
    object miCpDevMgr: TMenuItem
      Caption = 'Device Manager'
      Hint = 'devmgmt.msc'
      OnClick = CmdClick
    end
    object miCpPrograms: TMenuItem
      Caption = 'Programs and Features'
      Hint = 'control|appwiz.cpl'
      OnClick = CmdClick
    end
    object miCpApps: TMenuItem
      Caption = 'Apps and features'
      Hint = 'ms-settings:appsfeatures'
      OnClick = CmdClick
    end
    object miCpNetwork: TMenuItem
      Caption = 'Network connections'
      Hint = 'control|ncpa.cpl'
      OnClick = CmdClick
    end
    object miCpDisks: TMenuItem
      Caption = 'Disk management'
      Hint = 'diskmgmt.msc'
      OnClick = CmdClick
    end
    object miCpServices: TMenuItem
      Caption = 'Services'
      Hint = 'services.msc'
      OnClick = CmdClick
    end
    object miCpDisplay: TMenuItem
      Caption = 'Display'
      Hint = 'ms-settings:display'
      OnClick = CmdClick
    end
    object miCpPower: TMenuItem
      Caption = 'Power options'
      Hint = 'control|powercfg.cpl'
      OnClick = CmdClick
    end
    object miCpStartup: TMenuItem
      Caption = 'Startup apps'
      Hint = 'ms-settings:startupapps'
      OnClick = CmdClick
    end
  end
  object PopupQuickLeft: TPopupMenu
    Left = 144
    Top = 24
    object miQlSettings: TMenuItem
      Caption = 'Settings'
      Hint = 'ms-settings:'
      OnClick = CmdClick
    end
    object miQlControl: TMenuItem
      Caption = 'Control Panel'
      Hint = 'shell:ControlPanelFolder'
      OnClick = CmdClick
    end
  end
  object PopupQuickCtl: TPopupMenu
    Left = 184
    Top = 24
    object miQcSettings: TMenuItem
      Caption = 'Settings'
      Hint = 'ms-settings:'
      OnClick = CmdClick
    end
    object miQcControl: TMenuItem
      Caption = 'Control Panel'
      Hint = 'shell:ControlPanelFolder'
      OnClick = CmdClick
    end
    object miQuickCtlSep1: TMenuItem
      Caption = '-'
    end
    object miQcDevMgr: TMenuItem
      Caption = 'Device Manager'
      Hint = 'devmgmt.msc'
      OnClick = CmdClick
    end
    object miQcPrograms: TMenuItem
      Caption = 'Programs and Features'
      Hint = 'control|appwiz.cpl'
      OnClick = CmdClick
    end
    object miQcApps: TMenuItem
      Caption = 'Apps and features'
      Hint = 'ms-settings:appsfeatures'
      OnClick = CmdClick
    end
    object miQcNetwork: TMenuItem
      Caption = 'Network connections'
      Hint = 'control|ncpa.cpl'
      OnClick = CmdClick
    end
    object miQcDisks: TMenuItem
      Caption = 'Disk management'
      Hint = 'diskmgmt.msc'
      OnClick = CmdClick
    end
    object miQcServices: TMenuItem
      Caption = 'Services'
      Hint = 'services.msc'
      OnClick = CmdClick
    end
    object miQcDisplay: TMenuItem
      Caption = 'Display'
      Hint = 'ms-settings:display'
      OnClick = CmdClick
    end
    object miQcPower: TMenuItem
      Caption = 'Power options'
      Hint = 'control|powercfg.cpl'
      OnClick = CmdClick
    end
    object miQcStartup: TMenuItem
      Caption = 'Startup apps'
      Hint = 'ms-settings:startupapps'
      OnClick = CmdClick
    end
    object miQuickCtlSep2: TMenuItem
      Caption = '-'
    end
    object miQcChange: TMenuItem
      Caption = 'Change this button...'
      OnClick = QuickChangeClick
    end
  end
  object PopupQuick: TPopupMenu
    OnPopup = QuickMenuPopup
    Left = 224
    Top = 24
    object miQkControl: TMenuItem
      Caption = 'Control Panel / Settings'
      Hint = 'control'
      OnClick = QuickPickClick
    end
    object miQkComputer: TMenuItem
      Caption = 'Computer'
      Hint = 'computer'
      OnClick = QuickPickClick
    end
    object miQkDocuments: TMenuItem
      Caption = 'Documents'
      Hint = 'documents'
      OnClick = QuickPickClick
    end
    object miQkPictures: TMenuItem
      Caption = 'Pictures'
      Hint = 'pictures'
      OnClick = QuickPickClick
    end
    object miQkVideos: TMenuItem
      Caption = 'Videos'
      Hint = 'videos'
      OnClick = QuickPickClick
    end
    object miQkMusic: TMenuItem
      Caption = 'Music'
      Hint = 'music'
      OnClick = QuickPickClick
    end
    object miQkRun: TMenuItem
      Caption = 'Run'
      Hint = 'run'
      OnClick = QuickPickClick
    end
    object miQkNetwork: TMenuItem
      Caption = 'Network'
      Hint = 'network'
      OnClick = QuickPickClick
    end
    object miQkDownloads: TMenuItem
      Caption = 'Downloads'
      Hint = 'downloads'
      OnClick = QuickPickClick
    end
    object miQkPowerShell: TMenuItem
      Caption = 'Windows PowerShell'
      Hint = 'powershell'
      OnClick = QuickPickClick
    end
    object miQkCmd: TMenuItem
      Caption = 'Command Prompt'
      Hint = 'cmd'
      OnClick = QuickPickClick
    end
    object miQuickSep1: TMenuItem
      Caption = '-'
    end
    object miQkCustom: TMenuItem
      Caption = 'Custom entry...'
      Hint = 'custom'
      OnClick = QuickPickClick
    end
    object miQuickSep2: TMenuItem
      Caption = '-'
    end
    object miQkRemove: TMenuItem
      Caption = 'Remove'
    end
  end
  object PopupGrid: TPopupMenu
    Left = 264
    Top = 24
    object miGridAddSmall: TMenuItem
      Caption = 'Add small tile'
      object miGridSmallFile: TMenuItem
        Tag = 11
        Caption = 'Choose file...'
        OnClick = GridAddClick
      end
      object miGridSmallFolder: TMenuItem
        Tag = 12
        Caption = 'Choose folder...'
        OnClick = GridAddClick
      end
    end
    object miGridAddLarge: TMenuItem
      Caption = 'Add large tile'
      object miGridLargeFile: TMenuItem
        Tag = 21
        Caption = 'Choose file...'
        OnClick = GridAddClick
      end
      object miGridLargeFolder: TMenuItem
        Tag = 22
        Caption = 'Choose folder...'
        OnClick = GridAddClick
      end
    end
  end
  object PopupProgram: TPopupMenu
    OnPopup = ProgMenuPopup
    Left = 304
    Top = 24
    object miProgOpen: TMenuItem
      Caption = 'Open'
      OnClick = ProgOpenClick
    end
    object miProgRunAs: TMenuItem
      Caption = 'Run as administrator'
      OnClick = ProgRunAsClick
    end
    object miProgLocation: TMenuItem
      Caption = 'Open file location'
      OnClick = ProgLocationClick
    end
    object miProgramSep1: TMenuItem
      Caption = '-'
    end
    object miProgPin: TMenuItem
      Caption = 'Pin to Start menu'
      OnClick = ProgPinListClick
    end
    object miProgUnpin: TMenuItem
      Caption = 'Unpin from Start menu'
      OnClick = ProgUnpinListClick
    end
    object miProgPinSmall: TMenuItem
      Caption = 'Pin as small tile'
      OnClick = ProgPinSmallClick
    end
    object miProgPinLarge: TMenuItem
      Caption = 'Pin as large tile'
      OnClick = ProgPinLargeClick
    end
    object miProgramSep2: TMenuItem
      Caption = '-'
    end
    object miProgDelete: TMenuItem
      Caption = 'Delete'
      OnClick = ProgDeleteClick
    end
  end
  object PopupFolder: TPopupMenu
    OnPopup = FolderMenuPopup
    Left = 344
    Top = 24
    object miFolderOpen: TMenuItem
      Caption = 'Open'
      OnClick = FolderOpenClick
    end
    object miFolderLocation: TMenuItem
      Caption = 'Open file location'
      OnClick = FolderLocationClick
    end
    object miFolderSep1: TMenuItem
      Tag = 5
      Caption = '-'
    end
    object miFolderDelete: TMenuItem
      Tag = 5
      Caption = 'Delete'
      OnClick = FolderDeleteClick
    end
  end
  object PopupPower: TPopupMenu
    Left = 384
    Top = 24
    object miPowSwitch: TMenuItem
      Tag = 6
      Caption = 'Switch user'
      OnClick = PowerItemClick
    end
    object miPowSignOut: TMenuItem
      Tag = 5
      Caption = 'Sign out'
      OnClick = PowerItemClick
    end
    object miPowLock: TMenuItem
      Tag = 4
      Caption = 'Lock'
      OnClick = PowerItemClick
    end
    object miPowerSep1: TMenuItem
      Caption = '-'
    end
    object miPowMore: TMenuItem
      Caption = 'More'
      object miMoreSettings: TMenuItem
        Caption = 'Settings...'
        OnClick = MoreSettingsClick
      end
      object miMoreAbout: TMenuItem
        Caption = 'About...'
        OnClick = MoreAboutClick
      end
      object miMoreExit: TMenuItem
        Caption = 'Exit'
        OnClick = MoreExitClick
      end
    end
  end
  object PopupPowerMenu: TPopupMenu
    Left = 432
    Top = 24
    object miPwrSleep: TMenuItem
      Tag = 2
      Caption = 'Sleep'
      OnClick = PowerItemClick
    end
    object miPwrHibernate: TMenuItem
      Tag = 3
      Caption = 'Hibernate'
      OnClick = PowerItemClick
    end
    object miPwrSep1: TMenuItem
      Caption = '-'
    end
    object miPwrRestart: TMenuItem
      Tag = 1
      Caption = 'Restart'
      OnClick = PowerItemClick
    end
    object miPwrUpdRestart: TMenuItem
      Tag = 7
      Caption = 'Update and restart'
      Visible = False
      OnClick = PowerItemClick
    end
    object miPwrSep2: TMenuItem
      Caption = '-'
    end
    object miPwrShutdown: TMenuItem
      Caption = 'Shut down'
      OnClick = PowerItemClick
    end
    object miPwrUpdShutdown: TMenuItem
      Tag = 8
      Caption = 'Update and shut down'
      Visible = False
      OnClick = PowerItemClick
    end
  end
  object Timer: TTimer
    Interval = 250
    OnTimer = TimerTimer
    Left = 24
    Top = 72
  end
end
