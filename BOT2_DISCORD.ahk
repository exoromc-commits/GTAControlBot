#NoEnv
#RequireAdmin
#SingleInstance Force
#Persistent
SendMode Input
SetWorkingDir %A_ScriptDir%
SetTitleMatchMode, 2
FileEncoding, UTF-8
SetKeyDelay, 40, 40

; ==========================================================
; SISTEMA DE AUTO RESPUESTA PARA SA-MP
; AutoHotkey v1.1
; ==========================================================

global IniPath := A_ScriptDir "\AutoRespuesta.ini"
global ChatPath := A_MyDocuments "\GTA San Andreas User Files\SAMP\chatlog.txt"

global Mensaje := "Dame chaleco|Pasa chaleco|Rota chaleco"
global Precio := 400
global ToggleKey := "F3"

global RespuestaEspera := "Espera {TIEMPO} segundos.|Todavia falta {TIEMPO}|Aun no podes."
global RespuestaLejos := "Estas demasiado lejos.|Acercate mas.|Tenes que acercarte."
global RespuestaCombate := "No podes ofrecer chaleco en combate.|Espera un momento y volve a intentar.|Cuando termine el combate te doy."

global RetardoAccion := 250
global IntervaloMinimo := 1000

; ==========================================================
; CONFIGURACION DE COMIDA Y BEBIDA
; ==========================================================

global ComidaActivada := 0
global IntervaloComidaSegundos := 10800

global PanelContadorVisible := 1
global ContadorY := 100

global PizzaDelay1 := 1000
global PizzaDelay2 := 7000
global PizzaDelay3 := 7000
global PizzaDelay4 := 5000

global AquariusDelay1 := 1000
global AquariusDelay2 := 5000
global AquariusDelay3 := 5000
global AquariusDelay4 := 5000

global ComidaTiempoAcumulado := 0
global ComidaRutinaActiva := false
global ComidaPaso := 0

; Contador de tiempo de juego.
global GTAAnterior := false
global GTAEnEspera := false
global GTAInicioTick := 0
global ComidaUltimoTick := 0
global EsperaSpawnMs := 10000

; Tiempos de pulsaciones.
global DuracionTeclaY := 150
global EsperaDespuesY := 350
global DuracionEnter := 100
global DuracionCombinacion := 150

global SistemaActivo := false
global ChatBusy := false

; Integracion con Discord (el bot externo deposita comandos aqui).
global DiscordActivado := 0
global DiscordInboxPath := A_ScriptDir "\discord_inbox.txt"
global DiscordProcesando := false
global DiscordToken := ""
global DiscordChannelID := "1578675360147578880"
global DiscordCommand := "!hablar"
global DiscordMaxLength := 120
global DiscordBotPID := 0
global DiscordBotExe := A_ScriptDir "\GTAControlBot.exe"
global DiscordBotConfigPath := A_ScriptDir "\DiscordBot.ini"
global DiscordBotLogPath := A_ScriptDir "\DiscordBot.log"
global DiscordStatusControl := ""

global LastCommandTick := 0
global LastServerReplyTick := 0

global ReglasTexto := ""
global ChatFile := ""
global TextoPendiente := ""

; ==========================================================
; CARGAR CONFIGURACION
; ==========================================================

IniRead, Mensaje, %IniPath%, Config, Mensaje, Dame chaleco
IniRead, Precio, %IniPath%, Config, Precio, 400
IniRead, ToggleKey, %IniPath%, Config, TeclaAlternar, F3

IniRead, RespuestaEspera, %IniPath%, Config, RespuestaEspera, Espera {TIEMPO} segundos.
IniRead, RespuestaLejos, %IniPath%, Config, RespuestaLejos, Estas demasiado lejos.
IniRead, RespuestaCombate, %IniPath%, Config, RespuestaCombate, No podes ofrecer chaleco en combate.|Espera un momento y volve a intentar.|Cuando termine el combate te doy.

IniRead, RetardoAccion, %IniPath%, Config, RetardoAccion, 250
IniRead, IntervaloMinimo, %IniPath%, Config, IntervaloMinimo, 1000
IniRead, DiscordActivado, %IniPath%, Discord, Activado, 0
IniRead, DiscordToken, %IniPath%, Discord, Token,
IniRead, DiscordChannelID, %IniPath%, Discord, CanalID, 1578675360147578880
IniRead, DiscordCommand, %IniPath%, Discord, Comando, !hablar
IniRead, DiscordMaxLength, %IniPath%, Discord, LongitudMaxima, 120

IniRead, ComidaActivada, %IniPath%, Comida, Activada, 0
IniRead, IntervaloComidaSegundos, %IniPath%, Comida, IntervaloSegundos, 10800

IniRead, PanelContadorVisible, %IniPath%, Comida, MostrarContador, 1
IniRead, ContadorY, %IniPath%, Comida, ContadorY, 100

IniRead, PizzaDelay1, %IniPath%, Comida, PizzaDelay1, 1000
IniRead, PizzaDelay2, %IniPath%, Comida, PizzaDelay2, 7000
IniRead, PizzaDelay3, %IniPath%, Comida, PizzaDelay3, 7000
IniRead, PizzaDelay4, %IniPath%, Comida, PizzaDelay4, 5000

IniRead, AquariusDelay1, %IniPath%, Comida, AquariusDelay1, 1000
IniRead, AquariusDelay2, %IniPath%, Comida, AquariusDelay2, 5000
IniRead, AquariusDelay3, %IniPath%, Comida, AquariusDelay3, 5000
IniRead, AquariusDelay4, %IniPath%, Comida, AquariusDelay4, 5000

if (Precio < 400 || Precio > 1000)
    Precio := 400

if (RetardoAccion < 0)
    RetardoAccion := 250

if (IntervaloMinimo < 0)
    IntervaloMinimo := 1000

if (ComidaActivada != 1)
    ComidaActivada := 0

if (DiscordActivado != 1)
    DiscordActivado := 0

if (IntervaloComidaSegundos < 1 || IntervaloComidaSegundos > 86400)
    IntervaloComidaSegundos := 10800

if (PanelContadorVisible != 1)
    PanelContadorVisible := 0

if ContadorY is not integer
    ContadorY := 100

if (ContadorY < 0 || ContadorY > 10000)
    ContadorY := 100

if (PizzaDelay1 < 0 || PizzaDelay1 > 600000)
    PizzaDelay1 := 1000
if (PizzaDelay2 < 0 || PizzaDelay2 > 600000)
    PizzaDelay2 := 7000
if (PizzaDelay3 < 0 || PizzaDelay3 > 600000)
    PizzaDelay3 := 7000
if (PizzaDelay4 < 0 || PizzaDelay4 > 600000)
    PizzaDelay4 := 5000

if (AquariusDelay1 < 0 || AquariusDelay1 > 600000)
    AquariusDelay1 := 1000
if (AquariusDelay2 < 0 || AquariusDelay2 > 600000)
    AquariusDelay2 := 5000
if (AquariusDelay3 < 0 || AquariusDelay3 > 600000)
    AquariusDelay3 := 5000
if (AquariusDelay4 < 0 || AquariusDelay4 > 600000)
    AquariusDelay4 := 5000

if (ToggleKey = "")
    ToggleKey := "F3"

if (Mensaje = "" || Mensaje = "ERROR")
    Mensaje := "Dame chaleco"

if (RespuestaEspera = "" || RespuestaEspera = "ERROR")
    RespuestaEspera := "Espera {TIEMPO} segundos."

if (RespuestaLejos = "" || RespuestaLejos = "ERROR")
    RespuestaLejos := "Estas demasiado lejos."

if (RespuestaCombate = "" || RespuestaCombate = "ERROR")
    RespuestaCombate := "No podes ofrecer chaleco en combate.|Espera un momento y volve a intentar.|Cuando termine el combate te doy."

; ==========================================================
; CARGAR REGLAS PERSONALIZADAS
; ==========================================================

IniRead, CantidadReglas, %IniPath%, RespuestasPersonalizadas, Cantidad, 0

Loop, %CantidadReglas%
{
    Numero := A_Index
    IniRead, ReglaTemporal, %IniPath%, RespuestasPersonalizadas, Regla%Numero%,

    if (ReglaTemporal != "")
        ReglasTexto .= ReglaTemporal "`n"
}

; ==========================================================
; INICIAR SISTEMA
; ==========================================================

Hotkey, %ToggleKey%, ToggleAutomation, On UseErrorLevel

if (ErrorLevel)
{
    MsgBox, 48, Error, No se pudo registrar la tecla de activacion.
    ExitApp
}

AbrirChatlog()

CrearContador()

SetTimer, RevisarChat, 100
SetTimer, ControlarComida, 1000
SetTimer, RevisarDiscord, 250
SetTimer, ActualizarEstadoDiscord, 1000
OnExit, AlCerrarHKB
if (DiscordActivado)
    IniciarBotDiscord()

ActualizarVentanaContador()

TrayTip, AutoRespuesta SA-MP, Sistema iniciado. Presiona %ToggleKey% para activar., 3, 1

return


; ==========================================================
; ATAJOS
; ==========================================================

!e::
Gosub, MostrarConfig
return

!r::
Gosub, MostrarReglas
return

F12::
ExitApp
return


; ==========================================================
; ACTIVAR / DESACTIVAR
; ==========================================================

ToggleAutomation:

SistemaActivo := !SistemaActivo

if (SistemaActivo)
    ToolTip, AUTO RESPUESTA ACTIVADA
else
    ToolTip, AUTO RESPUESTA DESACTIVADA

SetTimer, QuitarTooltip, -1200

if (IsObject(ChatFile))
{
    ChatFile.Seek(0, 2)
    TextoPendiente := ""
}

return


QuitarTooltip:
ToolTip
return


; ==========================================================
; VENTANA DEL CONTADOR
; ==========================================================

CrearContador()
{
    global

    Gui, Timer:New, +AlwaysOnTop -Caption +ToolWindow +Border
    Gui, Timer:Color, 000000
    Gui, Timer:Font, s9 cFFFFFF, Arial

    Gui, Timer:Add, Text, x12 y8 w255 Center, RUTINA DE COMIDA Y BEBIDA

    Gui, Timer:Font, s17 c00D8FF Bold, Arial
    Gui, Timer:Add, Text, x12 y32 w255 Center vTxtTiempoRestante, 03:00:00

    Gui, Timer:Font, s9 cFFFFFF Norm, Arial
    Gui, Timer:Add, Text, x12 y65 w255 Center vTxtEstadoComida, Esperando GTA...

    Gui, Timer:Font, s8 cAAAAAA, Arial
    Gui, Timer:Add, Text, x12 y87 w255 Center vTxtTiempoJuego, Tiempo de juego: 00:00:00

    Gui, Timer:Show, Hide w280 h112, Contador de comida

    ActualizarVisibilidadContador()
}


ActualizarVisibilidadContador()
{
    global ComidaActivada
    global PanelContadorVisible
    global ContadorY

    if (ComidaActivada && PanelContadorVisible)
        Gui, Timer:Show, % "x10 y" ContadorY " NoActivate"
    else
        Gui, Timer:Hide
}


ActualizarVentanaContador()
{
    global ComidaActivada, ComidaTiempoAcumulado
    global IntervaloComidaSegundos, ComidaRutinaActiva
    global GTAAnterior, GTAEnEspera, GTAInicioTick
    global EsperaSpawnMs

    if (!ComidaActivada)
    {
        GuiControl, Timer:, TxtTiempoRestante, DESACTIVADO
        GuiControl, Timer:, TxtEstadoComida, Rutina desactivada
        GuiControl, Timer:, TxtTiempoJuego, Tiempo de juego: pausado
        return
    }

    TiempoObjetivo := IntervaloComidaSegundos * 1000
    Restante := TiempoObjetivo - ComidaTiempoAcumulado

    if (Restante < 0)
        Restante := 0

    Horas := Floor(Restante / 3600000)
    Minutos := Floor(Mod(Restante, 3600000) / 60000)
    Segundos := Floor(Mod(Restante, 60000) / 1000)

    TextoTiempo := Format("{:02}:{:02}:{:02}", Horas, Minutos, Segundos)

    GuiControl, Timer:, TxtTiempoRestante, %TextoTiempo%

    HorasJuego := Floor(ComidaTiempoAcumulado / 3600000)
    MinutosJuego := Floor(Mod(ComidaTiempoAcumulado, 3600000) / 60000)
    SegundosJuego := Floor(Mod(ComidaTiempoAcumulado, 60000) / 1000)

    TextoJuego := Format("Tiempo de juego: {:02}:{:02}:{:02}", HorasJuego, MinutosJuego, SegundosJuego)

    GuiControl, Timer:, TxtTiempoJuego, %TextoJuego%

    if (ComidaRutinaActiva)
    {
        Estado := "Ejecutando rutina..."
    }
    else if (!GTAAnterior)
    {
        Estado := "Esperando que abras GTA..."
    }
    else if (GTAEnEspera)
    {
        Transcurrido := A_TickCount - GTAInicioTick
        EsperaRestante := Ceil((EsperaSpawnMs - Transcurrido) / 1000)

        if (EsperaRestante < 0)
            EsperaRestante := 0

        Estado := "Esperando personaje: " EsperaRestante " segundos"
    }
    else if (Restante <= 0)
    {
        Estado := "Listo: esperando estar en el juego"
    }
    else
    {
        Estado := "Contando tiempo de juego"
    }

    GuiControl, Timer:, TxtEstadoComida, %Estado%
}


; ==========================================================
; CONFIGURACION PRINCIPAL
; ==========================================================

MostrarConfig:

Gui, Main:Destroy
Gui, Main:Color, 000000
Gui, Main:Font, s9 cFFFFFF, Arial

Gui, Main:Add, Tab2, x10 y10 w540 h455 vPestanaConfig, GENERAL|COMIDA Y BEBIDA|DISCORD BOT

Gui, Main:Tab, 1
Gui, Main:Font, s9 cFFFFFF

Gui, Main:Add, Text, x25 y55 w175, Frases para activar comando:
Gui, Main:Font, c000000
Gui, Main:Add, Edit, x205 y52 w320 vEdMensaje, %Mensaje%

Gui, Main:Font, s9 cFFFFFF
Gui, Main:Add, Text, x25 y88 w175, Precio (400 a 1000):
Gui, Main:Font, c000000
Gui, Main:Add, Edit, x205 y85 w100 vEdPrecio, %Precio%

Gui, Main:Font, s9 cFFFFFF
Gui, Main:Add, Text, x25 y121 w175, Tecla activar/desactivar:
Gui, Main:Font, c000000
Gui, Main:Add, Edit, x205 y118 w100 vEdTecla, %ToggleKey%

Gui, Main:Font, s9 cFFFFFF
Gui, Main:Add, Text, x25 y155 w500, Respuestas cuando hay tiempo de espera:
Gui, Main:Font, c000000
Gui, Main:Add, Edit, x25 y176 w500 h38 vEdEspera, %RespuestaEspera%

Gui, Main:Font, s8 cAAAAAA
Gui, Main:Add, Text, x25 y216 w500, Varias respuestas separadas por |. Usa {TIEMPO} para los segundos.

Gui, Main:Font, s9 cFFFFFF
Gui, Main:Add, Text, x25 y245 w500, Respuestas cuando la persona esta lejos:
Gui, Main:Font, c000000
Gui, Main:Add, Edit, x25 y266 w500 h38 vEdLejos, %RespuestaLejos%

Gui, Main:Font, s9 cFFFFFF
Gui, Main:Add, Text, x25 y315 w500, Respuestas cuando no puede ofrecer chaleco en combate:
Gui, Main:Font, c000000
Gui, Main:Add, Edit, x25 y336 w500 h38 vEdCombate, %RespuestaCombate%

Gui, Main:Font, s9 cFFFFFF
Gui, Main:Add, Text, x25 y385 w170, Retardo antes de accionar (ms):
Gui, Main:Font, c000000
Gui, Main:Add, Edit, x200 y382 w90 vEdRetardo, %RetardoAccion%

Gui, Main:Font, s9 cFFFFFF
Gui, Main:Add, Text, x315 y385 w115, Intervalo minimo (ms):
Gui, Main:Font, c000000
Gui, Main:Add, Edit, x440 y382 w85 vEdIntervalo, %IntervaloMinimo%

; ==========================================================
; PESTAÑA COMIDA Y BEBIDA
; ==========================================================

Gui, Main:Tab, 2
Gui, Main:Font, s9 cFFFFFF

OpcionComida := ComidaActivada ? "Checked" : ""
Gui, Main:Add, Checkbox, x25 y55 vEdComidaActivada %OpcionComida%, Activar rutina automatica

Gui, Main:Add, Text, x315 y55 w130, Repetir cada (segundos):
Gui, Main:Font, c000000
Gui, Main:Add, Edit, x450 y52 w75 vEdIntervaloComida, %IntervaloComidaSegundos%

Gui, Main:Font, s8 cAAAAAA
Gui, Main:Add, Text, x315 y78 w220, 10800 segundos = 3 horas

Gui, Main:Font, s9 c00D8FF
Gui, Main:Add, Text, x25 y100 w500, PIZZA - tiempos de espera (milisegundos)

Gui, Main:Font, s9 cFFFFFF
Gui, Main:Add, Text, x25 y135 w115, Antes del Y 1:
Gui, Main:Font, c000000
Gui, Main:Add, Edit, x140 y132 w100 vEdPizza1, %PizzaDelay1%

Gui, Main:Font, s9 cFFFFFF
Gui, Main:Add, Text, x285 y135 w115, Antes del Y 2:
Gui, Main:Font, c000000
Gui, Main:Add, Edit, x400 y132 w100 vEdPizza2, %PizzaDelay2%

Gui, Main:Font, s9 cFFFFFF
Gui, Main:Add, Text, x25 y175 w115, Antes del Y 3:
Gui, Main:Font, c000000
Gui, Main:Add, Edit, x140 y172 w100 vEdPizza3, %PizzaDelay3%

Gui, Main:Font, s9 cFFFFFF
Gui, Main:Add, Text, x285 y175 w115, Antes de sacar pizza:
Gui, Main:Font, c000000
Gui, Main:Add, Edit, x400 y172 w100 vEdPizza4, %PizzaDelay4%

Gui, Main:Font, s9 c00D8FF
Gui, Main:Add, Text, x25 y230 w500, AQUARIUS - tiempos de espera (milisegundos)

Gui, Main:Font, s9 cFFFFFF
Gui, Main:Add, Text, x25 y265 w115, Antes del Y 1:
Gui, Main:Font, c000000
Gui, Main:Add, Edit, x140 y262 w100 vEdAqua1, %AquariusDelay1%

Gui, Main:Font, s9 cFFFFFF
Gui, Main:Add, Text, x285 y265 w115, Antes del Y 2:
Gui, Main:Font, c000000
Gui, Main:Add, Edit, x400 y262 w100 vEdAqua2, %AquariusDelay2%

Gui, Main:Font, s9 cFFFFFF
Gui, Main:Add, Text, x25 y305 w115, Antes del Y 3:
Gui, Main:Font, c000000
Gui, Main:Add, Edit, x140 y302 w100 vEdAqua3, %AquariusDelay3%

Gui, Main:Font, s9 cFFFFFF
Gui, Main:Add, Text, x285 y305 w115, Antes del Y 4:
Gui, Main:Font, c000000
Gui, Main:Add, Edit, x400 y302 w100 vEdAqua4, %AquariusDelay4%

; OPCIONES DEL PANEL CONTADOR

Gui, Main:Font, s9 cFFFFFF
OpcionPanel := PanelContadorVisible ? "Checked" : ""
Gui, Main:Add, Checkbox, x25 y355 vEdMostrarContador %OpcionPanel%, Mostrar panel del contador

Gui, Main:Add, Text, x285 y355 w115, Posicion vertical (Y):
Gui, Main:Font, c000000
Gui, Main:Add, Edit, x400 y352 w100 vEdContadorY, %ContadorY%

; ==========================================================
; PESTAÑA DISCORD BOT
; ==========================================================

Gui, Main:Tab, 3
Gui, Main:Font, s9 cFFFFFF
OpcionDiscord := DiscordActivado ? "Checked" : ""
Gui, Main:Add, Checkbox, x25 y55 vEdDiscordActivado %OpcionDiscord%, Activar el bot de Discord junto con HKB

Gui, Main:Font, s9 cFFFFFF
Gui, Main:Add, Text, x25 y95 w150, Token del bot:
Gui, Main:Font, c000000
Gui, Main:Add, Edit, x180 y92 w345 h25 Password vEdDiscordToken, %DiscordToken%

Gui, Main:Font, s9 cFFFFFF
Gui, Main:Add, Text, x25 y135 w150, ID del canal:
Gui, Main:Font, c000000
Gui, Main:Add, Edit, x180 y132 w345 h25 vEdDiscordChannelID, %DiscordChannelID%

Gui, Main:Font, s9 cFFFFFF
Gui, Main:Add, Text, x25 y175 w150, Comando:
Gui, Main:Font, c000000
Gui, Main:Add, Edit, x180 y172 w150 h25 vEdDiscordCommand, %DiscordCommand%

Gui, Main:Font, s9 cFFFFFF
Gui, Main:Add, Text, x25 y215 w150, Max. caracteres:
Gui, Main:Font, c000000
Gui, Main:Add, Edit, x180 y212 w80 h25 vEdDiscordMaxLength, %DiscordMaxLength%

Gui, Main:Font, s8 cAAAAAA
Gui, Main:Add, Text, x25 y255 w500, El bot escucha solamente el canal indicado y procesa mensajes como !hablar hola chicos.
Gui, Main:Add, Text, x25 y278 w500, Requiere Message Content Intent activado en Discord Developer Portal.
Gui, Main:Add, Text, x25 y301 w500, GTAControlBot.exe debe estar junto al archivo BOT2_DISCORD.ahk.
Gui, Main:Add, Text, x25 y324 w500, El token se guarda localmente en DiscordBot.ini. No compartas ese archivo.
Gui, Main:Add, Text, x25 y365 w500, Estado del bot:
Gui, Main:Add, Text, x120 y365 w390 vTxtEstadoDiscord, Detenido
DiscordStatusControl := "TxtEstadoDiscord"
Gui, Main:Add, Button, x25 y400 w145 h30 gDiscordIniciarManual, INICIAR BOT
Gui, Main:Add, Button, x180 y400 w145 h30 gDiscordDetenerManual, DETENER BOT
Gui, Main:Add, Button, x335 y400 w190 h30 gDiscordAbrirLog, ABRIR REGISTRO

Gui, Main:Tab

Gui, Main:Font, s9 cFFFFFF
Gui, Main:Add, Button, x15 y477 w175 h32 gGuardarConfig, GUARDAR CONFIGURACION
Gui, Main:Add, Button, x200 y477 w175 h32 gMostrarReglas, RESPUESTAS PERSONALIZADAS
Gui, Main:Add, Button, x385 y477 w155 h32 gCerrarConfig, CERRAR

Gui, Main:Font, s8 cAAAAAA
Gui, Main:Add, Text, x15 y515 w525 Center, ALT + E: Abrir configuracion | ALT + R: Respuestas | F12: Salir

Gui, Main:Show, w560 h545, AutoRespuesta SA-MP
Gui, Main:+LastFound
MainHwnd := WinExist()
Gosub, ActualizarEstadoDiscord
return


DiscordIniciarManual:
Gui, Main:Submit, NoHide
; Tomar los valores visibles de la pestana y validar/guardar con el boton principal.
if (!DiscordActivado)
{
    MsgBox, 48, Discord, Primero marca la opcion para activar el bot y pulsa GUARDAR CONFIGURACION.
    return
}
IniciarBotDiscord()
Gosub, ActualizarEstadoDiscord
return

DiscordDetenerManual:
DetenerBotDiscord()
Gosub, ActualizarEstadoDiscord
return

DiscordAbrirLog:
if (FileExist(DiscordBotLogPath))
    Run, notepad.exe "%DiscordBotLogPath%"
else
    MsgBox, 64, Discord, Todavia no existe el registro. Inicia el bot para generar uno.
return

ActualizarEstadoDiscord:
if (!DiscordStatusControl)
    return
EstadoDiscord := "Detenido"
if (DiscordBotPID)
{
    Process, Exist, %DiscordBotPID%
    if (ErrorLevel)
        EstadoDiscord := "Proceso iniciado - verificando conexion (ver DiscordBot.log)"
    else
        DiscordBotPID := 0
}
if (WinExist("ahk_id " . MainHwnd))
    GuiControl, Main:, %DiscordStatusControl%, %EstadoDiscord%
return


CerrarConfig:
Gui, Main:Hide
return


; ==========================================================
; GUARDAR CONFIGURACION
; ==========================================================

GuardarConfig:

Gui, Main:Submit, NoHide

EdMensaje := Trim(EdMensaje)
EdEspera := Trim(EdEspera)
EdLejos := Trim(EdLejos)
EdCombate := Trim(EdCombate)
EdTecla := Trim(EdTecla)
EdDiscordToken := Trim(EdDiscordToken)
EdDiscordChannelID := Trim(EdDiscordChannelID)
EdDiscordCommand := Trim(EdDiscordCommand)

EdComidaActivada := EdComidaActivada ? 1 : 0
EdMostrarContador := EdMostrarContador ? 1 : 0
EdDiscordActivado := EdDiscordActivado ? 1 : 0

if (EdDiscordActivado)
{
    if (EdDiscordToken = "")
    {
        MsgBox, 48, Discord, Falta el token del bot.
        return
    }
    if EdDiscordChannelID is not integer
    {
        MsgBox, 48, Discord, La ID del canal debe contener solamente numeros.
        return
    }
    if (StrLen(EdDiscordChannelID) < 15 || StrLen(EdDiscordChannelID) > 22)
    {
        MsgBox, 48, Discord, La ID del canal no parece valida.
        return
    }
    if (EdDiscordCommand = "" || InStr(EdDiscordCommand, " "))
    {
        MsgBox, 48, Discord, El comando debe ser una palabra, por ejemplo !hablar.
        return
    }
}

if EdDiscordMaxLength is not integer
{
    MsgBox, 48, Discord, El maximo de caracteres debe ser un numero.
    return
}
if (EdDiscordMaxLength < 1 || EdDiscordMaxLength > 500)
{
    MsgBox, 48, Discord, El maximo debe estar entre 1 y 500.
    return
}

if (EdMensaje = "")
{
    MsgBox, 48, Atencion, Tenes que escribir al menos una frase.
    return
}

if EdPrecio is not integer
{
    MsgBox, 48, Atencion, El precio debe ser un numero.
    return
}

if (EdPrecio < 400 || EdPrecio > 1000)
{
    MsgBox, 48, Atencion, El precio debe estar entre 400 y 1000.
    return
}

if (EdTecla = "")
{
    MsgBox, 48, Atencion, Tenes que indicar una tecla.
    return
}

if EdRetardo is not integer
{
    MsgBox, 48, Atencion, El retardo debe ser un numero.
    return
}

if EdIntervalo is not integer
{
    MsgBox, 48, Atencion, El intervalo debe ser un numero.
    return
}

if (EdRetardo < 0 || EdIntervalo < 0)
{
    MsgBox, 48, Atencion, Los tiempos no pueden ser negativos.
    return
}

if EdIntervaloComida is not integer
{
    MsgBox, 48, Atencion, El intervalo de comida debe ser un numero de segundos.
    return
}

if (EdIntervaloComida < 1 || EdIntervaloComida > 86400)
{
    MsgBox, 48, Atencion, El intervalo debe estar entre 1 y 86400 segundos (24 horas).
    return
}

if EdContadorY is not integer
{
    MsgBox, 48, Atencion, La posicion vertical del contador debe ser un numero entero.
    return
}

if (EdContadorY < 0 || EdContadorY > 10000)
{
    MsgBox, 48, Atencion, La posicion vertical debe estar entre 0 y 10000.
    return
}

for _, CampoDelay in [EdPizza1, EdPizza2, EdPizza3, EdPizza4, EdAqua1, EdAqua2, EdAqua3, EdAqua4]
{
    if CampoDelay is not integer
    {
        MsgBox, 48, Atencion, Todos los retardos deben ser numeros enteros.
        return
    }

    if (CampoDelay < 0 || CampoDelay > 600000)
    {
        MsgBox, 48, Atencion, Los retardos deben estar entre 0 y 600000 ms.
        return
    }
}

TeclaAnterior := ToggleKey

Mensaje := EdMensaje
Precio := EdPrecio
ToggleKey := EdTecla

RespuestaEspera := EdEspera
RespuestaLejos := EdLejos
RespuestaCombate := EdCombate

RetardoAccion := EdRetardo
IntervaloMinimo := EdIntervalo

ComidaActivada := EdComidaActivada
IntervaloComidaSegundos := EdIntervaloComida
DiscordActivado := EdDiscordActivado
DiscordToken := EdDiscordToken
DiscordChannelID := EdDiscordChannelID
DiscordCommand := EdDiscordCommand
DiscordMaxLength := EdDiscordMaxLength

PanelContadorVisible := EdMostrarContador
ContadorY := EdContadorY

PizzaDelay1 := EdPizza1
PizzaDelay2 := EdPizza2
PizzaDelay3 := EdPizza3
PizzaDelay4 := EdPizza4

AquariusDelay1 := EdAqua1
AquariusDelay2 := EdAqua2
AquariusDelay3 := EdAqua3
AquariusDelay4 := EdAqua4

IniWrite, %Mensaje%, %IniPath%, Config, Mensaje
IniWrite, %Precio%, %IniPath%, Config, Precio
IniWrite, %ToggleKey%, %IniPath%, Config, TeclaAlternar

IniWrite, %RespuestaEspera%, %IniPath%, Config, RespuestaEspera
IniWrite, %RespuestaLejos%, %IniPath%, Config, RespuestaLejos
IniWrite, %RespuestaCombate%, %IniPath%, Config, RespuestaCombate

IniWrite, %RetardoAccion%, %IniPath%, Config, RetardoAccion
IniWrite, %IntervaloMinimo%, %IniPath%, Config, IntervaloMinimo
IniWrite, %DiscordActivado%, %IniPath%, Discord, Activado
IniWrite, %DiscordToken%, %IniPath%, Discord, Token
IniWrite, %DiscordChannelID%, %IniPath%, Discord, CanalID
IniWrite, %DiscordCommand%, %IniPath%, Discord, Comando
IniWrite, %DiscordMaxLength%, %IniPath%, Discord, LongitudMaxima

ReiniciarBotDiscord()

IniWrite, %ComidaActivada%, %IniPath%, Comida, Activada
IniWrite, %IntervaloComidaSegundos%, %IniPath%, Comida, IntervaloSegundos

IniWrite, %PanelContadorVisible%, %IniPath%, Comida, MostrarContador
IniWrite, %ContadorY%, %IniPath%, Comida, ContadorY

IniWrite, %PizzaDelay1%, %IniPath%, Comida, PizzaDelay1
IniWrite, %PizzaDelay2%, %IniPath%, Comida, PizzaDelay2
IniWrite, %PizzaDelay3%, %IniPath%, Comida, PizzaDelay3
IniWrite, %PizzaDelay4%, %IniPath%, Comida, PizzaDelay4

IniWrite, %AquariusDelay1%, %IniPath%, Comida, AquariusDelay1
IniWrite, %AquariusDelay2%, %IniPath%, Comida, AquariusDelay2
IniWrite, %AquariusDelay3%, %IniPath%, Comida, AquariusDelay3
IniWrite, %AquariusDelay4%, %IniPath%, Comida, AquariusDelay4

Hotkey, %TeclaAnterior%, ToggleAutomation, Off UseErrorLevel
Hotkey, %ToggleKey%, ToggleAutomation, On UseErrorLevel

if (ErrorLevel)
{
    MsgBox, 48, Error, No se pudo registrar la nueva tecla.
    return
}

ActualizarVisibilidadContador()
ActualizarVentanaContador()

MsgBox, 64, Configuracion, La configuracion se guardo correctamente.

return


MainGuiClose:
Gui, Main:Hide
return


; ==========================================================
; EDITOR DE RESPUESTAS PERSONALIZADAS
; ==========================================================

MostrarReglas:

Gui, Rules:Destroy
Gui, Rules:Color, 000000
Gui, Rules:Font, s10 cFFFFFF, Arial

Gui, Rules:Add, Text, x15 y12 w450 Center, RESPUESTAS PERSONALIZADAS
Gui, Rules:Add, Text, x15 y42 w450, Escribi una regla por linea con este formato:

Gui, Rules:Font, s9 c00FF00
Gui, Rules:Add, Text, x15 y65 w450, hola=hola|hola que tal|hola como va?

Gui, Rules:Font, s9 cFFFFFF
Gui, Rules:Add, Text, x15 y95 w450, Sin *: coincide exactamente con el mensaje del jugador. Con *: busca dentro del mensaje o linea del servidor.

Gui, Rules:Font, c000000
Gui, Rules:Add, Edit, x15 y140 w450 h210 vEdReglas WantReturn, %ReglasTexto%

Gui, Rules:Font, s9 cFFFFFF
Gui, Rules:Add, Button, x15 y365 w215 h35 gGuardarReglas, GUARDAR REGLAS
Gui, Rules:Add, Button, x250 y365 w215 h35 gCerrarReglas, CERRAR

Gui, Rules:Show, w480 h420, Respuestas personalizadas
return


GuardarReglas:

Gui, Rules:Submit, NoHide
ReglasTexto := EdReglas

IniDelete, %IniPath%, RespuestasPersonalizadas

Cantidad := 0

Loop, Parse, ReglasTexto, `n
{
    ReglaTemporal := A_LoopField
    StringReplace, ReglaTemporal, ReglaTemporal, `r,, All
    ReglaTemporal := Trim(ReglaTemporal)

    if (ReglaTemporal = "")
        continue

    PosIgual := InStr(ReglaTemporal, "=")

    if (PosIgual < 2)
        continue

    FraseTemporal := Trim(SubStr(ReglaTemporal, 1, PosIgual - 1))
    RespuestaTemporal := Trim(SubStr(ReglaTemporal, PosIgual + 1))

    if (FraseTemporal = "" || RespuestaTemporal = "")
        continue

    Cantidad++
    IniWrite, %ReglaTemporal%, %IniPath%, RespuestasPersonalizadas, Regla%Cantidad%
}

IniWrite, %Cantidad%, %IniPath%, RespuestasPersonalizadas, Cantidad

MsgBox, 64, Reglas, Se guardaron %Cantidad% reglas correctamente.
return


CerrarReglas:
Gui, Rules:Hide
return


RulesGuiClose:
Gui, Rules:Hide
return


; ==========================================================
; ABRIR CHATLOG
; ==========================================================

AbrirChatlog()
{
    global ChatPath, ChatFile, TextoPendiente

    if (!FileExist(ChatPath))
        return false

    ChatFile := FileOpen(ChatPath, "r")

    if (!IsObject(ChatFile))
        return false

    ChatFile.Seek(0, 2)
    TextoPendiente := ""

    return true
}


; ==========================================================
; LEER CHATLOG
; ==========================================================

RevisarChat:

if (!IsObject(ChatFile))
{
    AbrirChatlog()
    return
}

if (!FileExist(ChatPath))
    return

FileGetSize, TamanoActual, %ChatPath%

if (TamanoActual < ChatFile.Pos)
{
    ChatFile.Seek(0, 0)
    TextoPendiente := ""
}

NuevosDatos := ChatFile.Read()

if (NuevosDatos = "")
    return

TextoPendiente .= NuevosDatos

Loop
{
    PosicionSalto := InStr(TextoPendiente, "`n")

    if (!PosicionSalto)
        break

    Linea := SubStr(TextoPendiente, 1, PosicionSalto - 1)
    TextoPendiente := SubStr(TextoPendiente, PosicionSalto + 1)

    StringReplace, Linea, Linea, `r,, All

    if (Trim(Linea) != "")
        ProcesarLineaChat(Linea)
}

return


; ==========================================================
; PROCESAR MENSAJES DEL CHAT
; ==========================================================

ProcesarLineaChat(Linea)
{
    global SistemaActivo
    global Mensaje, Precio
    global RespuestaEspera, RespuestaLejos, RespuestaCombate
    global IntervaloMinimo, LastCommandTick
    global LastServerReplyTick
    global ChatBusy, ComidaRutinaActiva

    if (!SistemaActivo)
        return

    if (ChatBusy || ComidaRutinaActiva)
        return

    Linea := RegExReplace(Linea, "\{[0-9A-Fa-f]{6,8}\}")

    if (RegExMatch(Linea, "i)Por favor espera\s+(\d+)\s+segundos?", EsperaMatch))
    {
        if (A_TickCount - LastServerReplyTick < IntervaloMinimo)
            return

        Respuesta := ElegirRespuesta(RespuestaEspera)
        Tiempo := EsperaMatch1

        StringReplace, Respuesta, Respuesta, {TIEMPO}, %Tiempo%, All

        if (Trim(Respuesta) != "")
            EnviarChat(Respuesta, true)

        return
    }

    if (RegExMatch(Linea, "i)Esa persona está muy lejos"))
    {
        if (A_TickCount - LastServerReplyTick < IntervaloMinimo)
            return

        Respuesta := ElegirRespuesta(RespuestaLejos)

        if (Trim(Respuesta) != "")
            EnviarChat(Respuesta, true)

        return
    }

    if (InStr(ConvertirMinusculas(Linea), ConvertirMinusculas("No puedes hacer esto en combate, espera unos segundos y reintenta")))
    {
        if (A_TickCount - LastServerReplyTick < IntervaloMinimo)
            return

        Respuesta := ElegirRespuesta(RespuestaCombate)

        if (Trim(Respuesta) != "")
            EnviarChat(Respuesta, true)

        return
    }

    EsMensajeJugador := RegExMatch(Linea, "i)^\s*(?:\[[^\]]+\]\s*)?([A-Za-z0-9_]+)\s+dice:\s*(.*)$", Coincidencia)

    if (EsMensajeJugador)
    {
        Jugador := Coincidencia1
        MensajeRecibido := Trim(Coincidencia2)
        TextoParaReglas := MensajeRecibido
    }
    else
        TextoParaReglas := Linea

    RespuestaPersonalizada := BuscarRespuestaPersonalizada(TextoParaReglas, EsMensajeJugador)

    if (RespuestaPersonalizada != "")
    {
        if (A_TickCount - LastCommandTick < IntervaloMinimo)
            return

        EnviarChat(RespuestaPersonalizada)
        return
    }

    if (!EsMensajeJugador || MensajeRecibido = "")
        return

    if (A_TickCount - LastCommandTick < IntervaloMinimo)
        return

    if (CoincideFraseMultiple(MensajeRecibido, Mensaje))
    {
        Comando := "/cubrir " Jugador " " Precio
        EnviarChat(Comando)
        return
    }
}


; ==========================================================
; COMPROBAR VARIAS FRASES DE ACTIVACION
; ==========================================================

CoincideFraseMultiple(MensajeRecibido, ListaFrases)
{
    MensajeComparar := ConvertirMinusculas(Trim(MensajeRecibido))

    Loop, Parse, ListaFrases, |
    {
        Frase := Trim(A_LoopField)

        if (Frase = "")
            continue

        FraseComparar := ConvertirMinusculas(Frase)

        if (MensajeComparar = FraseComparar)
            return true
    }

    return false
}


; ==========================================================
; BUSCAR REGLAS PERSONALIZADAS
; ==========================================================

BuscarRespuestaPersonalizada(MensajeRecibido, EsMensajeJugador := false)
{
    global ReglasTexto

    MensajeComparar := ConvertirMinusculas(Trim(MensajeRecibido))

    Loop, Parse, ReglasTexto, `n
    {
        Regla := Trim(A_LoopField)
        StringReplace, Regla, Regla, `r,, All

        if (Regla = "")
            continue

        PosIgual := InStr(Regla, "=")

        if (PosIgual < 2)
            continue

        FraseOriginal := Trim(SubStr(Regla, 1, PosIgual - 1))
        Respuestas := Trim(SubStr(Regla, PosIgual + 1))

        EsIndependiente := (SubStr(FraseOriginal, 1, 1) = "*")

        if (EsIndependiente)
        {
            Frase := ConvertirMinusculas(Trim(SubStr(FraseOriginal, 2)))

            if (Frase != "" && InStr(MensajeComparar, Frase))
                return ElegirRespuesta(Respuestas)
        }
        else if (EsMensajeJugador)
        {
            Frase := ConvertirMinusculas(FraseOriginal)

            if (MensajeComparar = Frase)
                return ElegirRespuesta(Respuestas)
        }
    }

    return ""
}


; ==========================================================
; ELEGIR UNA RESPUESTA ALEATORIA
; ==========================================================

ElegirRespuesta(Texto)
{
    Total := 0

    Loop, Parse, Texto, |
    {
        Alternativa := Trim(A_LoopField)

        if (Alternativa != "")
            Total++
    }

    if (Total = 0)
        return ""

    Random, Elegida, 1, %Total%

    Contador := 0

    Loop, Parse, Texto, |
    {
        Alternativa := Trim(A_LoopField)

        if (Alternativa = "")
            continue

        Contador++

        if (Contador = Elegida)
            return Alternativa
    }

    return ""
}


; ==========================================================
; ENVIAR MENSAJE AL CHAT
; ==========================================================

EnviarChat(Texto, EsRespuestaServidor := false)
{
    global ChatBusy, RetardoAccion
    global LastCommandTick, LastServerReplyTick

    if (ChatBusy || Trim(Texto) = "")
        return

    ChatBusy := true

    Sleep, %RetardoAccion%

    SendInput, t
    Sleep, 100

    SendInput, {Raw}%Texto%
    Sleep, 80

    SendInput, {Enter}
    Sleep, 150

    if (EsRespuestaServidor)
        LastServerReplyTick := A_TickCount
    else
        LastCommandTick := A_TickCount

    ChatBusy := false
}


; ==========================================================
; ADMINISTRACION DEL PROCESO DEL BOT DISCORD
; ==========================================================

IniciarBotDiscord()
{
    global DiscordActivado, DiscordBotExe, DiscordBotConfigPath
    global DiscordInboxPath, DiscordBotLogPath, DiscordBotPID

    if (!DiscordActivado)
        return false

    if (DiscordBotPID)
    {
        Process, Exist, %DiscordBotPID%
        if (ErrorLevel)
            return true
        DiscordBotPID := 0
    }

    if (!FileExist(DiscordBotExe))
    {
        TrayTip, GTA Control, No se encontro GTAControlBot.exe. Consulta LEEME.txt., 5, 2
        return false
    }

    ; El ejecutable GTAControlBot lee esta configuracion local; el token no va en la linea de comandos.
    global DiscordToken, DiscordChannelID, DiscordCommand, DiscordMaxLength
    IniWrite, %DiscordToken%, %DiscordBotConfigPath%, Bot, Token
    IniWrite, %DiscordChannelID%, %DiscordBotConfigPath%, Bot, ChannelID
    IniWrite, %DiscordCommand%, %DiscordBotConfigPath%, Bot, Command
    IniWrite, %DiscordMaxLength%, %DiscordBotConfigPath%, Bot, MaxLength

    Run, "%DiscordBotExe%" --config "%DiscordBotConfigPath%" --inbox "%DiscordInboxPath%" --log "%DiscordBotLogPath%", %A_ScriptDir%, Hide, DiscordBotPID
    SetTimer, ActualizarEstadoDiscord, 1000
    if (ErrorLevel)
    {
        DiscordBotPID := 0
        TrayTip, GTA Control, No se pudo iniciar el bot de Discord., 4, 2
        return false
    }

    TrayTip, GTA Control, Iniciando conexion con Discord..., 3, 1
    return true
}

DetenerBotDiscord()
{
    global DiscordBotPID
    if (DiscordBotPID)
    {
        Process, Close, %DiscordBotPID%
        DiscordBotPID := 0
    }
}

ReiniciarBotDiscord()
{
    global DiscordActivado
    DetenerBotDiscord()
    if (DiscordActivado)
        IniciarBotDiscord()
}


; ==========================================================
; COMANDOS RECIBIDOS DESDE DISCORD
; El bot oficial escribe una linea !hablar <texto> en la bandeja.
; ==========================================================

RevisarDiscord:
if (!DiscordActivado)
{
    ; Al deshabilitar la funcion, descartar comandos acumulados.
    if (FileExist(DiscordInboxPath))
        FileDelete, %DiscordInboxPath%
    return
}

if (DiscordProcesando || ChatBusy)
    return

if (!FileExist(DiscordInboxPath))
    return

FileRead, DiscordContenido, %DiscordInboxPath%
if (ErrorLevel || Trim(DiscordContenido) = "")
    return

PrimeraLinea := ""
RestoCola := ""
EncontradaPrimera := false
Loop, Parse, DiscordContenido, `n, `r
{
    if (A_LoopField = "")
        continue

    if (!EncontradaPrimera)
    {
        PrimeraLinea := A_LoopField
        EncontradaPrimera := true
    }
    else
        RestoCola .= A_LoopField "`n"
}

if (!EncontradaPrimera)
    return

; Vaciar la primera orden antes de ejecutarla para evitar repetirla.
FileDelete, %DiscordInboxPath%
if (RestoCola != "")
    FileAppend, %RestoCola%, %DiscordInboxPath%, UTF-8

; Quitar BOM UTF-8 si la cola acaba de ser creada.
PrimeraLinea := StrReplace(PrimeraLinea, Chr(65279))
PrimeraLinea := Trim(PrimeraLinea)
PrefijoDiscord := DiscordCommand " "
if (SubStr(PrimeraLinea, 1, StrLen(PrefijoDiscord)) != PrefijoDiscord)
    return

TextoDiscord := Trim(SubStr(PrimeraLinea, StrLen(PrefijoDiscord) + 1))
if (TextoDiscord = "")
    return

; Seguridad: una sola linea y limite configurable para el chat de GTA.
TextoDiscord := StrReplace(TextoDiscord, "`r", " ")
TextoDiscord := StrReplace(TextoDiscord, "`n", " ")
if (StrLen(TextoDiscord) > DiscordMaxLength)
    TextoDiscord := SubStr(TextoDiscord, 1, DiscordMaxLength)

DiscordProcesando := true

; Nunca enviar teclas a otra aplicacion: exigir que exista GTA,
; traerlo al frente y confirmar que quedo como ventana activa.
if (WinExist("ahk_exe gta_sa.exe"))
{
    WinActivate, ahk_exe gta_sa.exe
    WinWaitActive, ahk_exe gta_sa.exe,, 3

    if (WinActive("ahk_exe gta_sa.exe"))
    {
        Sleep, 350
        EnviarMensajeDiscord(TextoDiscord)
    }
    else
        TrayTip, Discord, No se pudo activar GTA. El mensaje no se envio., 3, 2
}
else
    TrayTip, Discord, GTA no esta abierto. El mensaje no se envio., 3, 2

DiscordProcesando := false
return


EnviarMensajeDiscord(Texto)
{
    global ChatBusy

    if (ChatBusy || !WinActive("ahk_exe gta_sa.exe"))
        return false

    ChatBusy := true
    SendInput, t
    Sleep, 150

    if (!WinActive("ahk_exe gta_sa.exe"))
    {
        ChatBusy := false
        return false
    }

    SendInput, {Raw}%Texto%
    Sleep, 100
    SendInput, {Enter}
    Sleep, 200
    ChatBusy := false
    return true
}


; ==========================================================
; CONTROLAR TIEMPO DE COMIDA Y CONTADOR
; ==========================================================

ControlarComida:

if (!ComidaActivada)
{
    GTAAnterior := false
    GTAEnEspera := false
    GTAInicioTick := 0
    ComidaUltimoTick := 0

    ActualizarVentanaContador()
    return
}

; Si GTA esta cerrado, se pausa el contador.
if (!WinExist("ahk_exe gta_sa.exe"))
{
    GTAAnterior := false
    GTAEnEspera := false
    GTAInicioTick := 0
    ComidaUltimoTick := 0

    ActualizarVentanaContador()
    return
}

; Detectar cuando GTA se abre.
if (!GTAAnterior)
{
    GTAAnterior := true
    GTAEnEspera := true
    GTAInicioTick := A_TickCount
    ComidaUltimoTick := 0

    ActualizarVentanaContador()
    return
}

; Esperar 10 segundos para que el jugador pueda ingresar y aparecer.
if (GTAEnEspera)
{
    if (A_TickCount - GTAInicioTick < EsperaSpawnMs)
    {
        ActualizarVentanaContador()
        return
    }

    GTAEnEspera := false
    ComidaUltimoTick := A_TickCount

    ActualizarVentanaContador()
    return
}

; Acumular tiempo real transcurrido mientras GTA esta abierto.
if (!ComidaUltimoTick)
    ComidaUltimoTick := A_TickCount

TiempoTranscurrido := A_TickCount - ComidaUltimoTick
ComidaUltimoTick := A_TickCount

if (TiempoTranscurrido > 0 && TiempoTranscurrido < 5000)
    ComidaTiempoAcumulado += TiempoTranscurrido

TiempoObjetivo := IntervaloComidaSegundos * 1000

; Ejecutar cuando se cumple el tiempo y GTA tiene el foco.
if (!ComidaRutinaActiva && ComidaTiempoAcumulado >= TiempoObjetivo && WinActive("ahk_exe gta_sa.exe"))
{
    ComidaRutinaActiva := true
    ComidaPaso := 1
    EjecutarPasoComida()
}

ActualizarVentanaContador()

return


; ==========================================================
; SECUENCIA DE COMIDA Y BEBIDA
;
; 1. ENTER
; 2. SACAR AQUARIUS
; 3. Y x4
; 4. SACAR PIZZA
; 5. Y x3
; 6. ESPACIO + 8
; ==========================================================

EjecutarPasoComida()
{
    global ComidaActivada, ComidaRutinaActiva, ComidaPaso
    global ChatBusy

    global PizzaDelay1, PizzaDelay2, PizzaDelay3, PizzaDelay4
    global AquariusDelay1, AquariusDelay2, AquariusDelay3, AquariusDelay4
    global ComidaTiempoAcumulado, ComidaUltimoTick

    if (!ComidaActivada)
    {
        ComidaRutinaActiva := false
        ComidaPaso := 0
        return
    }

    if (!ComidaRutinaActiva)
        return

    if (!WinActive("ahk_exe gta_sa.exe") || ChatBusy)
    {
        SetTimer, ReintentarPasoComida, -500
        return
    }

    switch ComidaPaso
    {
        case 1:
            PresionarEnter()
            ComidaPaso := 2
            SetTimer, AvanzarRutinaComida, -500
            return

        case 2:
            if (!EnviarComandoRutina("/heladera sacar aquarius"))
            {
                SetTimer, ReintentarPasoComida, -500
                return
            }

            ComidaPaso := 3
            SetTimer, AvanzarRutinaComida, % "-" AquariusDelay1
            return

        case 3:
            PresionarY()
            ComidaPaso := 4
            SetTimer, AvanzarRutinaComida, % "-" AquariusDelay2
            return

        case 4:
            PresionarY()
            ComidaPaso := 5
            SetTimer, AvanzarRutinaComida, % "-" AquariusDelay3
            return

        case 5:
            PresionarY()
            ComidaPaso := 6
            SetTimer, AvanzarRutinaComida, % "-" AquariusDelay4
            return

        case 6:
            PresionarY()
            ComidaPaso := 7
            SetTimer, AvanzarRutinaComida, % "-" PizzaDelay4
            return

        case 7:
            if (!EnviarComandoRutina("/heladera sacar pizza"))
            {
                SetTimer, ReintentarPasoComida, -500
                return
            }

            ComidaPaso := 8
            SetTimer, AvanzarRutinaComida, % "-" PizzaDelay1
            return

        case 8:
            PresionarY()
            ComidaPaso := 9
            SetTimer, AvanzarRutinaComida, % "-" PizzaDelay2
            return

        case 9:
            PresionarY()
            ComidaPaso := 10
            SetTimer, AvanzarRutinaComida, % "-" PizzaDelay3
            return

        case 10:
            PresionarY()
            ComidaPaso := 11
            SetTimer, AvanzarRutinaComida, -500
            return

        case 11:
            PresionarCombinacion()

            ComidaRutinaActiva := false
            ComidaPaso := 0
            ComidaTiempoAcumulado := 0
            ComidaUltimoTick := A_TickCount

            TrayTip, AutoRespuesta SA-MP, Rutina de comida y bebida completada. Nuevo contador iniciado., 3, 1

            ActualizarVentanaContador()
            return
    }
}


; ==========================================================
; PRESIONAR ENTER
; ==========================================================

PresionarEnter()
{
    global DuracionEnter

    SendEvent, {Enter up}
    SendEvent, {Enter down}

    Sleep, %DuracionEnter%

    SendEvent, {Enter up}
    Sleep, 350
}


; ==========================================================
; PRESIONAR Y
; ==========================================================

PresionarY()
{
    global DuracionTeclaY, EsperaDespuesY

    SendEvent, {y up}
    SendEvent, {y down}

    Sleep, %DuracionTeclaY%

    SendEvent, {y up}
    Sleep, %EsperaDespuesY%
}


; ==========================================================
; COMBINACION ESPACIO + 8
; ==========================================================

PresionarCombinacion()
{
    global DuracionCombinacion

    SendEvent, {Space up}
    SendEvent, {8 up}

    SendEvent, {Space down}
    SendEvent, {8 down}

    Sleep, %DuracionCombinacion%

    SendEvent, {8 up}
    SendEvent, {Space up}

    Sleep, 350
}


; ==========================================================
; TEMPORIZADORES DE LA RUTINA
; ==========================================================

AvanzarRutinaComida:
EjecutarPasoComida()
return


ReintentarPasoComida:
EjecutarPasoComida()
return


; ==========================================================
; ENVIAR COMANDOS DE LA RUTINA
; ==========================================================

EnviarComandoRutina(Comando)
{
    global ChatBusy

    if (!WinActive("ahk_exe gta_sa.exe") || ChatBusy)
        return false

    ChatBusy := true

    SendInput, t
    Sleep, 120

    SendInput, {Raw}%Comando%
    Sleep, 100

    SendInput, {Enter}
    Sleep, 200

    ChatBusy := false

    return true
}


; ==========================================================
; CONVERTIR TEXTO A MINUSCULAS
; ==========================================================

ConvertirMinusculas(Texto)
{
    StringLower, Resultado, Texto
    return Resultado
}


; ==========================================================
; CERRAR EL BOT AL SALIR DE HKB
; ==========================================================

AlCerrarHKB:
DetenerBotDiscord()
return
