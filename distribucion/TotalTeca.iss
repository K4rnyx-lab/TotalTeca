; TotalTeca 2026 – instalador de Windows (Inno Setup 6).
; Lo compila GitHub (.github/workflows/compilar.yml) con los mismos archivos que la portable, pero sin
; «portable.txt»: así el programa sabe que está instalado (ajustes en %APPDATA%\TotalTeca y copias de
; seguridad en Documentos\TotalTeca\Copias de seguridad).
;
; Datos que pasa la compilación con /D:
;   Version       versión del programa (p. ej. 1.1.0)
;   Origen        carpeta con los archivos del programa
;   Salida        carpeta donde se deja el instalador
;   NombreSalida  nombre del instalador, sin «.exe»

#ifndef Version
  #define Version "1.1.0"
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
; Idioma: se pregunta al empezar (decidido por el usuario en la n269), con el de Windows ya marcado
; (castellano en un Windows en español; si no, inglés).
ShowLanguageDialog=yes
LanguageDetectionMethod=uilanguage
OutputDir={#Salida}
OutputBaseFilename={#NombreSalida}
Compression=lzma2/ultra64
SolidCompression=yes

[Languages]
; El primero es el que se usa si Windows no está en ninguno de los dos idiomas.
Name: "en"; MessagesFile: "compiler:Default.isl"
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
en.PrivilegesRequiredOverrideTitle=Who should TotalTeca be installed for?
en.PrivilegesRequiredOverrideInstruction=Choose who it is installed for
en.PrivilegesRequiredOverrideText1=TotalTeca 2026 can be installed for all users of this computer (requires administrator permission) or for you only. In both cases you can choose the folder or the drive.
en.PrivilegesRequiredOverrideText2=TotalTeca 2026 can be installed for you only or for all users of this computer (requires administrator permission). In both cases you can choose the folder or the drive.
en.PrivilegesRequiredOverrideAllUsers=Install for &all users (requires administrator)
en.PrivilegesRequiredOverrideAllUsersRecommended=Install for &all users (requires administrator)
en.PrivilegesRequiredOverrideCurrentUser=Install for &me only (no administrator)
en.PrivilegesRequiredOverrideCurrentUserRecommended=Install for &me only (no administrator, recommended)
en.SetupAppRunningError=TotalTeca is open.%n%nClose it (first save any catalogs with unsaved changes) and click OK to continue, or Cancel to exit.
en.UninstallAppRunningError=TotalTeca is open.%n%nClose it (first save any catalogs with unsaved changes) and click OK to continue, or Cancel to exit.

[CustomMessages]
es.TareaMenu=Crear un acceso en el menú Inicio (con el manual y el Léeme)
es.TareaEscritorio=Crear un icono en el escritorio
es.TareaAsociar=Abrir los catálogos de TotalTeca (.tteca) con doble clic
es.TareaAsociarCol=Abrir las colecciones de catálogos (.ttcol) con doble clic
es.GrupoAccesos=Accesos:
es.GrupoArchivos=Archivos:
es.Comentario=Catalogador y gestor multimedia
es.NombreManual=Manual de TotalTeca 2026
es.NombreLeeme=Léeme
es.TipoCatalogo=Catálogo de TotalTeca
es.TipoColeccion=Colección de catálogos de TotalTeca
es.AbrirPrograma=Abrir TotalTeca 2026
es.Desinstalado=TotalTeca 2026 se ha desinstalado.
es.BorrarPregunta=¿Quieres borrar también tus ajustes y las copias de seguridad automáticas?
es.BorrarAjustes=Ajustes
es.BorrarCopias=Copias de seguridad
es.BorrarNunca=Tus catálogos (.tteca) no se borran nunca, estén donde estén.
es.BorrarNo=Si vas a volver a instalar TotalTeca, pulsa No para conservarlos.
en.TareaMenu=Create a Start menu shortcut (with the manual and the Readme)
en.TareaEscritorio=Create a desktop icon
en.TareaAsociar=Open TotalTeca catalogs (.tteca) with a double click
en.TareaAsociarCol=Open catalog collections (.ttcol) with a double click
en.GrupoAccesos=Shortcuts:
en.GrupoArchivos=Files:
en.Comentario=Media cataloger and manager
en.NombreManual=TotalTeca 2026 Manual
en.NombreLeeme=Readme
en.TipoCatalogo=TotalTeca catalog
en.TipoColeccion=TotalTeca catalog collection
en.AbrirPrograma=Open TotalTeca 2026
en.Desinstalado=TotalTeca 2026 has been uninstalled.
en.BorrarPregunta=Do you also want to delete your settings and the automatic backups?
en.BorrarAjustes=Settings
en.BorrarCopias=Backups
en.BorrarNunca=Your catalogs (.tteca) are never deleted, wherever they are.
en.BorrarNo=If you are going to install TotalTeca again, click No to keep them.

[Tasks]
Name: "menuinicio"; Description: "{cm:TareaMenu}"; GroupDescription: "{cm:GrupoAccesos}"
Name: "escritorio"; Description: "{cm:TareaEscritorio}"; GroupDescription: "{cm:GrupoAccesos}"
Name: "asociar"; Description: "{cm:TareaAsociar}"; GroupDescription: "{cm:GrupoArchivos}"
Name: "asociarcol"; Description: "{cm:TareaAsociarCol}"; GroupDescription: "{cm:GrupoArchivos}"

[Files]
Source: "{#Origen}\*"; Excludes: "portable.txt"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[InstallDelete]
; Si alguien copió aquí una portable, sin este archivo el programa vuelve a comportarse como instalado.
Type: files; Name: "{app}\portable.txt"
; Accesos de la versión anterior con otro nombre (al cambiar el idioma del instalador).
Type: files; Name: "{autoprograms}\TotalTeca 2026\Manual de TotalTeca 2026.lnk"
Type: files; Name: "{autoprograms}\TotalTeca 2026\TotalTeca 2026 Manual.lnk"
Type: files; Name: "{autoprograms}\TotalTeca 2026\Léeme.lnk"
Type: files; Name: "{autoprograms}\TotalTeca 2026\Readme.lnk"

[Icons]
; Sin acceso al desinstalador: Windows 10/11 lo oculta en el menú Inicio. Se desinstala con el botón
; derecho sobre TotalTeca 2026 en el menú Inicio → Desinstalar, o desde Configuración > Aplicaciones.
; El manual y el Léeme, en el idioma del instalador (los dos van en la carpeta del programa).
Name: "{autoprograms}\TotalTeca 2026\TotalTeca 2026"; Filename: "{app}\TotalTeca.exe"; Comment: "{cm:Comentario}"; Tasks: menuinicio
Name: "{autoprograms}\TotalTeca 2026\{cm:NombreManual}"; Filename: "{app}\Manual de TotalTeca 2026.pdf"; Languages: es; Tasks: menuinicio
Name: "{autoprograms}\TotalTeca 2026\{cm:NombreManual}"; Filename: "{app}\TotalTeca 2026 Manual.pdf"; Languages: en; Tasks: menuinicio
Name: "{autoprograms}\TotalTeca 2026\{cm:NombreLeeme}"; Filename: "{app}\Léeme.txt"; Languages: es; Tasks: menuinicio
Name: "{autoprograms}\TotalTeca 2026\{cm:NombreLeeme}"; Filename: "{app}\Readme.txt"; Languages: en; Tasks: menuinicio
Name: "{autodesktop}\TotalTeca 2026"; Filename: "{app}\TotalTeca.exe"; Comment: "{cm:Comentario}"; Tasks: escritorio

[Registry]
; Asociación de .tteca (solo para este usuario o para todos, según cómo se instale: HKA).
; Los .cba de CD Bank no se asocian. Las colecciones (.ttcol), con su propia casilla.
Root: HKA; Subkey: "Software\Classes\.tteca"; ValueType: string; ValueName: ""; ValueData: "TotalTeca.Catalogo"; Flags: uninsdeletevalue; Tasks: asociar
Root: HKA; Subkey: "Software\Classes\.tteca\OpenWithProgids"; ValueType: string; ValueName: "TotalTeca.Catalogo"; ValueData: ""; Flags: uninsdeletevalue; Tasks: asociar
Root: HKA; Subkey: "Software\Classes\TotalTeca.Catalogo"; ValueType: string; ValueName: ""; ValueData: "{cm:TipoCatalogo}"; Flags: uninsdeletekey; Tasks: asociar
Root: HKA; Subkey: "Software\Classes\TotalTeca.Catalogo\DefaultIcon"; ValueType: string; ValueName: ""; ValueData: """{app}\TotalTeca.exe"",0"; Tasks: asociar
Root: HKA; Subkey: "Software\Classes\TotalTeca.Catalogo\shell\open\command"; ValueType: string; ValueName: ""; ValueData: """{app}\TotalTeca.exe"" ""%1"""; Tasks: asociar
; Colecciones (.ttcol): la lista de catálogos que se abren todos de una vez.
Root: HKA; Subkey: "Software\Classes\.ttcol"; ValueType: string; ValueName: ""; ValueData: "TotalTeca.Coleccion"; Flags: uninsdeletevalue; Tasks: asociarcol
Root: HKA; Subkey: "Software\Classes\.ttcol\OpenWithProgids"; ValueType: string; ValueName: "TotalTeca.Coleccion"; ValueData: ""; Flags: uninsdeletevalue; Tasks: asociarcol
Root: HKA; Subkey: "Software\Classes\TotalTeca.Coleccion"; ValueType: string; ValueName: ""; ValueData: "{cm:TipoColeccion}"; Flags: uninsdeletekey; Tasks: asociarcol
Root: HKA; Subkey: "Software\Classes\TotalTeca.Coleccion\DefaultIcon"; ValueType: string; ValueName: ""; ValueData: """{app}\TotalTeca.exe"",0"; Tasks: asociarcol
Root: HKA; Subkey: "Software\Classes\TotalTeca.Coleccion\shell\open\command"; ValueType: string; ValueName: ""; ValueData: """{app}\TotalTeca.exe"" ""%1"""; Tasks: asociarcol
Root: HKA; Subkey: "Software\Classes\Applications\TotalTeca.exe"; ValueType: string; ValueName: "FriendlyAppName"; ValueData: "TotalTeca 2026"; Flags: uninsdeletekey
Root: HKA; Subkey: "Software\Classes\Applications\TotalTeca.exe\SupportedTypes"; ValueType: string; ValueName: ".tteca"; ValueData: ""
Root: HKA; Subkey: "Software\Classes\Applications\TotalTeca.exe\SupportedTypes"; ValueType: string; ValueName: ".ttcol"; ValueData: ""

[INI]
; Idioma elegido en el instalador: el programa lo trae marcado en la ventana del idioma de su primer arranque
; (pedido por el usuario en la n270).
Filename: "{app}\idioma.ini"; Section: "TotalTeca"; Key: "idioma"; String: "{language}"; Flags: uninsdeletesection

[UninstallDelete]
Type: files; Name: "{app}\idioma.ini"

[Run]
Filename: "{app}\TotalTeca.exe"; Description: "{cm:AbrirPrograma}"; Flags: nowait postinstall skipifsilent runasoriginaluser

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
  if MsgBox(CustomMessage('Desinstalado') + #13#10#13#10 +
            CustomMessage('BorrarPregunta') + #13#10#13#10 +
            '  • ' + CustomMessage('BorrarAjustes') + ': ' + Ajustes + #13#10 +
            '  • ' + CustomMessage('BorrarCopias') + ': ' + CarpetaCopias(DocumentosUsuario(0)) + #13#10#13#10 +
            CustomMessage('BorrarNunca') + #13#10 +
            CustomMessage('BorrarNo'),
            mbConfirmation, MB_YESNO or MB_DEFBUTTON2) = IDYES then
  begin
    DelTree(Ajustes, True, True, True);
    BorrarCopias(DocumentosUsuario(0));
    BorrarCopias(DocumentosUsuario(1));
    BorrarCopias(DocumentosUsuario(2));
  end;
end;
