; TotalTeca 2026 – instalador de Windows (Inno Setup 6).
; Lo compila GitHub (.github/workflows/compilar.yml) con los mismos archivos que la portable, pero sin
; «portable.txt»: así el programa sabe que está instalado (ajustes en %APPDATA%\TotalTeca y copias de
; seguridad en Documentos\TotalTeca\Copias de seguridad).
;
; Datos que pasa la compilación con /D:
;   Version       versión del programa (p. ej. 1.0.0)
;   Origen        carpeta con los archivos del programa
;   Salida        carpeta donde se deja el instalador
;   NombreSalida  nombre del instalador, sin «.exe»

#ifndef Version
  #define Version "1.0.0"
#endif
#ifndef Origen
  #define Origen "..\app\build\windows\x64\runner\Release"
#endif
#ifndef Salida
  #define Salida "salida"
#endif
#ifndef NombreSalida
  #define NombreSalida "TotalTeca-" + Version + "-Windows-x64-instalador"
#endif

[Setup]
; Identificador fijo: con él Windows y las versiones nuevas reconocen la instalación anterior.
AppId={{63E17C2D-DD4B-4DF0-A812-22AC453DE46A}
AppName=TotalTeca 2026
AppVersion={#Version}
AppVerName=TotalTeca 2026 {#Version}
AppPublisher=KnX
AppPublisherURL=https://github.com/K4rnyx-lab/TotalTeca
AppSupportURL=https://github.com/K4rnyx-lab/TotalTeca
AppComments=Catalogador y gestor multimedia. Creado por KnX & Claude (Anthropic).
AppCopyright=KnX & Claude (Anthropic)
VersionInfoVersion={#Version}.0
VersionInfoDescription=Instalador de TotalTeca 2026
VersionInfoProductName=TotalTeca 2026
VersionInfoCompany=KnX

; «Solo para mí» (sin administrador) o «Para todos» (con él). En los dos casos se puede elegir
; cualquier carpeta o unidad. Por defecto: %LOCALAPPDATA%\Programs\TotalTeca 2026 o
; Archivos de programa\TotalTeca 2026.
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
DefaultDirName={autopf}\TotalTeca 2026
; Al actualizar: misma carpeta y mismo modo que la vez anterior, sin preguntar.
UsePreviousAppDir=yes
UsePreviousPrivileges=yes
DisableDirPage=auto
DisableProgramGroupPage=yes
DefaultGroupName=TotalTeca 2026
UsedUserAreasWarning=no

; Solo Windows 10/11 de 64 bits (en PC con ARM funciona emulado).
MinVersion=10.0
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible

; Si TotalTeca está abierto, se pide cerrarlo (el programa crea esta señal). No se cierra a la
; fuerza: se perderían los catálogos sin guardar.
AppMutex=TotalTeca2026,Global\TotalTeca2026
CloseApplications=no
RestartApplications=no

ChangesAssociations=yes
SetupIconFile=..\app\windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\TotalTeca.exe
UninstallDisplayName=TotalTeca 2026
WizardStyle=modern
ShowLanguageDialog=no
OutputDir={#Salida}
OutputBaseFilename={#NombreSalida}
Compression=lzma2/ultra64
SolidCompression=yes

[Languages]
Name: "es"; MessagesFile: "compiler:Languages\Spanish.isl"

[Messages]
es.PrivilegesRequiredOverrideTitle=¿Para quién instalar TotalTeca?
es.PrivilegesRequiredOverrideInstruction=Elige para quién se instala
es.PrivilegesRequiredOverrideText1=TotalTeca 2026 puede instalarse para todos los usuarios de este equipo (necesita permisos de administrador) o solo para ti. En los dos casos podrás elegir la carpeta o la unidad.
es.PrivilegesRequiredOverrideText2=TotalTeca 2026 puede instalarse solo para ti o para todos los usuarios de este equipo (necesita permisos de administrador). En los dos casos podrás elegir la carpeta o la unidad.
es.PrivilegesRequiredOverrideAllUsers=Para &todos los usuarios (necesita administrador)
es.PrivilegesRequiredOverrideAllUsersRecommended=Para &todos los usuarios (necesita administrador)
es.PrivilegesRequiredOverrideCurrentUser=Solo para &mí (sin administrador)
es.PrivilegesRequiredOverrideCurrentUserRecommended=Solo para &mí (sin administrador, recomendado)
es.SetupAppRunningError=TotalTeca está abierto.%n%nCiérralo (guarda antes los catálogos que tengas sin guardar) y pulsa Aceptar para seguir, o Cancelar para salir.
es.UninstallAppRunningError=TotalTeca está abierto.%n%nCiérralo (guarda antes los catálogos que tengas sin guardar) y pulsa Aceptar para seguir, o Cancelar para salir.

[Tasks]
Name: "menuinicio"; Description: "Crear un acceso en el menú Inicio (con el manual y el Léeme)"; GroupDescription: "Accesos:"
Name: "escritorio"; Description: "Crear un icono en el escritorio"; GroupDescription: "Accesos:"
Name: "asociar"; Description: "Abrir los catálogos de TotalTeca (.tteca) con doble clic"; GroupDescription: "Archivos:"
Name: "asociarcol"; Description: "Abrir las colecciones de catálogos (.ttcol) con doble clic"; GroupDescription: "Archivos:"

[Files]
Source: "{#Origen}\*"; Excludes: "portable.txt"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[InstallDelete]
; Si alguien copió aquí una portable, sin este archivo el programa vuelve a comportarse como instalado.
Type: files; Name: "{app}\portable.txt"

[Icons]
; Sin acceso al desinstalador: Windows 10/11 lo oculta en el menú Inicio. Se desinstala con el botón
; derecho sobre TotalTeca 2026 en el menú Inicio → Desinstalar, o desde Configuración > Aplicaciones.
Name: "{autoprograms}\TotalTeca 2026\TotalTeca 2026"; Filename: "{app}\TotalTeca.exe"; Comment: "Catalogador y gestor multimedia"; Tasks: menuinicio
Name: "{autoprograms}\TotalTeca 2026\Manual de TotalTeca 2026"; Filename: "{app}\Manual de TotalTeca 2026.pdf"; Tasks: menuinicio
Name: "{autoprograms}\TotalTeca 2026\Léeme"; Filename: "{app}\Léeme.txt"; Tasks: menuinicio
Name: "{autodesktop}\TotalTeca 2026"; Filename: "{app}\TotalTeca.exe"; Comment: "Catalogador y gestor multimedia"; Tasks: escritorio

[Registry]
; Asociación de .tteca (solo para este usuario o para todos, según cómo se instale: HKA).
; Los .cba de CD Bank no se asocian. Las colecciones (.ttcol), con su propia casilla.
Root: HKA; Subkey: "Software\Classes\.tteca"; ValueType: string; ValueName: ""; ValueData: "TotalTeca.Catalogo"; Flags: uninsdeletevalue; Tasks: asociar
Root: HKA; Subkey: "Software\Classes\.tteca\OpenWithProgids"; ValueType: string; ValueName: "TotalTeca.Catalogo"; ValueData: ""; Flags: uninsdeletevalue; Tasks: asociar
Root: HKA; Subkey: "Software\Classes\TotalTeca.Catalogo"; ValueType: string; ValueName: ""; ValueData: "Catálogo de TotalTeca"; Flags: uninsdeletekey; Tasks: asociar
Root: HKA; Subkey: "Software\Classes\TotalTeca.Catalogo\DefaultIcon"; ValueType: string; ValueName: ""; ValueData: """{app}\TotalTeca.exe"",0"; Tasks: asociar
Root: HKA; Subkey: "Software\Classes\TotalTeca.Catalogo\shell\open\command"; ValueType: string; ValueName: ""; ValueData: """{app}\TotalTeca.exe"" ""%1"""; Tasks: asociar
; Colecciones (.ttcol): la lista de catálogos que se abren todos de una vez.
Root: HKA; Subkey: "Software\Classes\.ttcol"; ValueType: string; ValueName: ""; ValueData: "TotalTeca.Coleccion"; Flags: uninsdeletevalue; Tasks: asociarcol
Root: HKA; Subkey: "Software\Classes\.ttcol\OpenWithProgids"; ValueType: string; ValueName: "TotalTeca.Coleccion"; ValueData: ""; Flags: uninsdeletevalue; Tasks: asociarcol
Root: HKA; Subkey: "Software\Classes\TotalTeca.Coleccion"; ValueType: string; ValueName: ""; ValueData: "Colección de catálogos de TotalTeca"; Flags: uninsdeletekey; Tasks: asociarcol
Root: HKA; Subkey: "Software\Classes\TotalTeca.Coleccion\DefaultIcon"; ValueType: string; ValueName: ""; ValueData: """{app}\TotalTeca.exe"",0"; Tasks: asociarcol
Root: HKA; Subkey: "Software\Classes\TotalTeca.Coleccion\shell\open\command"; ValueType: string; ValueName: ""; ValueData: """{app}\TotalTeca.exe"" ""%1"""; Tasks: asociarcol
Root: HKA; Subkey: "Software\Classes\Applications\TotalTeca.exe"; ValueType: string; ValueName: "FriendlyAppName"; ValueData: "TotalTeca 2026"; Flags: uninsdeletekey
Root: HKA; Subkey: "Software\Classes\Applications\TotalTeca.exe\SupportedTypes"; ValueType: string; ValueName: ".tteca"; ValueData: ""
Root: HKA; Subkey: "Software\Classes\Applications\TotalTeca.exe\SupportedTypes"; ValueType: string; ValueName: ".ttcol"; ValueData: ""

[Run]
Filename: "{app}\TotalTeca.exe"; Description: "Abrir TotalTeca 2026"; Flags: nowait postinstall skipifsilent runasoriginaluser

[Code]
// Al desinstalar: ¿borrar también los ajustes y las copias de seguridad? (No por defecto).
// Los catálogos (.tteca) nunca se tocan, estén donde estén.

// «Documentos» puede estar en otra unidad ({userdocs} es la de verdad). Por si acaso, también se
// miran Documents y Documentos dentro de la carpeta del usuario (versiones anteriores del programa).
function CarpetaCopias(Documentos: String): String;
begin
  Result := AddBackslash(Documentos) + 'TotalTeca\Copias de seguridad';
end;

function DocumentosUsuario(Cual: Integer): String;
begin
  case Cual of
    0: Result := ExpandConstant('{userdocs}');
    1: Result := AddBackslash(GetEnv('USERPROFILE')) + 'Documents';
  else
    Result := AddBackslash(GetEnv('USERPROFILE')) + 'Documentos';
  end;
end;

procedure BorrarCopias(Documentos: String);
var
  Carpeta: String;
begin
  Carpeta := CarpetaCopias(Documentos);
  if DirExists(Carpeta) then
  begin
    DelTree(Carpeta, True, True, True);
    // La carpeta «TotalTeca» de Documentos solo se quita si se ha quedado vacía.
    RemoveDir(ExtractFileDir(Carpeta));
  end;
end;

procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
var
  Ajustes: String;
begin
  if (CurUninstallStep <> usPostUninstall) or UninstallSilent then
    Exit;
  Ajustes := ExpandConstant('{userappdata}\TotalTeca');
  if not DirExists(Ajustes) and not DirExists(CarpetaCopias(DocumentosUsuario(0))) and
     not DirExists(CarpetaCopias(DocumentosUsuario(1))) and not DirExists(CarpetaCopias(DocumentosUsuario(2))) then
    Exit;
  if MsgBox('TotalTeca 2026 se ha desinstalado.' + #13#10#13#10 +
            '¿Quieres borrar también tus ajustes y las copias de seguridad automáticas?' + #13#10#13#10 +
            '  • Ajustes: ' + Ajustes + #13#10 +
            '  • Copias de seguridad: ' + CarpetaCopias(DocumentosUsuario(0)) + #13#10#13#10 +
            'Tus catálogos (.tteca) no se borran nunca, estén donde estén.' + #13#10 +
            'Si vas a volver a instalar TotalTeca, pulsa No para conservarlos.',
            mbConfirmation, MB_YESNO or MB_DEFBUTTON2) = IDYES then
  begin
    DelTree(Ajustes, True, True, True);
    BorrarCopias(DocumentosUsuario(0));
    BorrarCopias(DocumentosUsuario(1));
    BorrarCopias(DocumentosUsuario(2));
  end;
end;
