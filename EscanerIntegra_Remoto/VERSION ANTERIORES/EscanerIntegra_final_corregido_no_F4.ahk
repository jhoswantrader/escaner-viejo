#Requires AutoHotkey v2.0
#SingleInstance Force
; ==========================================
; EJECUTAR COMO ADMINISTRADOR
; ==========================================
if !A_IsAdmin {
    try {
        Run('*RunAs "' A_ScriptFullPath '"')
    }
    ExitApp()
}
SetDefaultMouseSpeed(0)
CoordMode("Mouse", "Client")
SetTitleMatchMode(2)
; ==========================================
; CONFIGURACION
; ==========================================
PAUSA_STANDARD := 1300
PAUSA_CORTA := 1200
UltimoCampoTipo := "producto"
UltimoCampoIndice := 1
; ==========================================
; ARCHIVOS DE GUARDADO
; ==========================================
CarpetaGuardado := A_ScriptDir "\Escaneos"
ArchivoRecuperacion := CarpetaGuardado "\Recuperacion_automatica.txt"
DirCreate(CarpetaGuardado)
; Guardar una copia del estado anterior para poder
; restaurarlo si se elige cerrar sin guardar.
ArchivoRecuperacionInicialExistia := FileExist(ArchivoRecuperacion) ? true : false
ContenidoRecuperacionInicial := ""
if ArchivoRecuperacionInicialExistia {
    try {
        ContenidoRecuperacionInicial := FileRead(ArchivoRecuperacion, "UTF-8")
    } catch as err {
        MsgBox(
            "No se pudo leer el archivo de recuperación anterior.`n`n"
            . err.Message,
            "Error de recuperación",
            "Icon!"
        )
        ExitApp()
    }
}
; ==========================================
; CONEXION CON LA APP MOVIL
; ==========================================
CarpetaRemota := "C:\EscanerIntegraRemoto"
ArchivoLoteRemoto := CarpetaRemota "\lote_pendiente.tsv"
ArchivoLoteProcesando := CarpetaRemota "\lote_procesando.tsv"
ArchivoLoteError := CarpetaRemota "\lote_error.tsv"
ArchivoEstadoRemoto := CarpetaRemota "\estado.txt"
LoteEnEjecucion := false
DirCreate(CarpetaRemota)
; ==========================================
; VENTANA PRINCIPAL
; ==========================================
MiGui := Gui("+AlwaysOnTop +ToolWindow", "Escáner Integra - 10 productos")
MiGui.SetFont("s9", "Segoe UI")
MiGui.AddText("xm w650", "Escanea PRODUCTO y luego PANTALLA.")
MiGui.AddText("xm y+3 w650", "El cursor avanzará automáticamente. CORE y DISPLAY se configuran por fila.")
MiGui.AddText("xm y+12 w25", "#")
MiGui.AddText("x+5 w190", "Código del producto")
MiGui.AddText("x+8 w190", "Código pantalla digital")
MiGui.AddText("x+8 w65", "Modo CORE")
MiGui.AddText("x+4 w75", "Modo Display")
EditProductos := []
EditPantallas := []
ChecksCore := []
ChecksDisplay := []
Loop 10 {
    n := A_Index
    MiGui.AddText("xm y+8 w25", n ".")
    ep := MiGui.AddEdit("x+5 w190")
    et := MiGui.AddEdit("x+8 w190")
    core := MiGui.AddCheckbox("x+8 w65", "CORE")
    display := MiGui.AddCheckbox("x+4 w75", "DISPLAY")
    EditProductos.Push(ep)
    EditPantallas.Push(et)
    ChecksCore.Push(core)
    ChecksDisplay.Push(display)
    ep.OnEvent("Change", RegistrarCambio.Bind("producto", n))
    et.OnEvent("Change", RegistrarCambio.Bind("pantalla", n))
    core.OnEvent("Click", GuardarAutomaticamente)
    display.OnEvent("Click", GuardarAutomaticamente)
}
; ==========================================
; BOTONES PRINCIPALES
; ==========================================
BtnProcesar := MiGui.AddButton("xm y+15 w190 h35", "Procesar todos")
BtnProcesar.OnEvent("Click", ProcesarTodos)
BtnCargar := MiGui.AddButton("x+8 w190 h35", "Cargar TXT")
BtnCargar.OnEvent("Click", CargarTXT)
BtnGuardar := MiGui.AddButton("x+8 w190 h35", "Guardar copia TXT")
BtnGuardar.OnEvent("Click", GuardarCopiaManual)
; Botones inferiores ajustados al ancho del contenido.
BtnMinimizar := MiGui.AddButton("xm y+8 w290 h30", "Minimizar ventana")
BtnMinimizar.OnEvent("Click", MinimizarVentana)
BtnLimpiar := MiGui.AddButton("x+8 w290 h30", "Limpiar todas las filas")
BtnLimpiar.OnEvent("Click", LimpiarFilas)
MiGui.OnEvent("Close", ConfirmarCierre)
MiGui.Show("x" (A_ScreenWidth - 615) " y0 w600")
EditProductos[1].Focus()
; ==========================================
; RECUPERAR DATOS DE UNA SESION ANTERIOR
; ==========================================
if FileExist(ArchivoRecuperacion) {
    respuesta := MsgBox(
        "Se encontró un guardado automático anterior.`n`n"
        . "¿Deseas recuperar los productos y pantallas?",
        "Recuperar escaneo",
        "YesNo Icon?"
    )
    if (respuesta = "Yes")
        CargarDesdeArchivo(ArchivoRecuperacion)
}
; ==========================================
; ATAJOS DE TECLADO
; ==========================================
#HotIf WinActive("Escáner Integra")
Enter::AvanzarEscaneo()
F2::AlternarCoreFila()
Esc::ConfirmarCierre()
#HotIf
; ==========================================
; MINIMIZAR VENTANA
; ==========================================
MinimizarVentana(*) {
    global MiGui
    WinMinimize("ahk_id " MiGui.Hwnd)
}
; ==========================================
; RECORDAR EL CAMPO MODIFICADO
; ==========================================
RegistrarCambio(tipo, indice, ctrl, *) {
    global UltimoCampoTipo, UltimoCampoIndice
    UltimoCampoTipo := tipo
    UltimoCampoIndice := indice
    GuardarAutomaticamente()
}
; ==========================================
; AVANCE AUTOMATICO DEL ESCANEO
; Producto -> Pantalla -> Producto siguiente
; ==========================================
AvanzarEscaneo() {
    global EditProductos, EditPantallas
    global UltimoCampoTipo, UltimoCampoIndice, BtnProcesar
    n := UltimoCampoIndice
    if (UltimoCampoTipo = "producto") {
        EditPantallas[n].Focus()
        UltimoCampoTipo := "pantalla"
        return
    }
    if (UltimoCampoTipo = "pantalla") {
        if (n < EditProductos.Length) {
            EditProductos[n + 1].Focus()
            UltimoCampoIndice := n + 1
            UltimoCampoTipo := "producto"
        } else {
            BtnProcesar.Focus()
        }
    }
}
; ==========================================
; F2: ALTERNAR CORE DE LA FILA ACTUAL
; ==========================================
AlternarCoreFila() {
    global ChecksCore, UltimoCampoIndice
    n := UltimoCampoIndice
    if (n >= 1 && n <= ChecksCore.Length) {
        ChecksCore[n].Value := !ChecksCore[n].Value
        GuardarAutomaticamente()
    }
}
; ==========================================
; GUARDAR DATOS EN FORMATO TXT
; ==========================================
CrearContenidoTXT() {
    global EditProductos, EditPantallas, ChecksCore, ChecksDisplay
    contenido := "# Escaner Integra - Datos guardados`r`n"
    contenido .= "# Producto [TAB] Pantalla [TAB] CORE [TAB] DISPLAY`r`n"
    Loop 10 {
        n := A_Index
        producto := EditProductos[n].Value
        pantalla := EditPantallas[n].Value
        core := ChecksCore[n].Value ? "1" : "0"
        display := ChecksDisplay[n].Value ? "1" : "0"
        contenido .= producto "`t" pantalla "`t" core "`t" display "`r`n"
    }
    return contenido
}
; ==========================================
; GUARDADO AUTOMATICO
; ==========================================
GuardarAutomaticamente(*) {
    global ArchivoRecuperacion
    try {
        contenido := CrearContenidoTXT()
        if FileExist(ArchivoRecuperacion)
            FileDelete(ArchivoRecuperacion)
        FileAppend(contenido, ArchivoRecuperacion, "UTF-8")
    } catch as err {
        ToolTip("No se pudo guardar automáticamente: " err.Message)
        SetTimer(() => ToolTip(), -4000)
    }
}
; ==========================================
; CREAR COPIA CON FECHA Y HORA
; ==========================================
GuardarCopiaConHora() {
    global CarpetaGuardado
    DirCreate(CarpetaGuardado)
    fechaHora := FormatTime(A_Now, "yyyy-MM-dd_HH-mm-ss")
    archivo := CarpetaGuardado "\Escaneos_" fechaHora ".txt"
    contenido := CrearContenidoTXT()
    FileAppend(contenido, archivo, "UTF-8")
    return archivo
}
; ==========================================
; BOTON GUARDAR COPIA TXT
; ==========================================
GuardarCopiaManual(*) {
    try {
        archivo := GuardarCopiaConHora()
        GuardarAutomaticamente()
        MsgBox(
            "Los datos se guardaron correctamente.`n`n"
            . "Archivo:`n" archivo,
            "Guardado completado",
            "Iconi"
        )
    } catch as err {
        MsgBox(
            "No se pudo guardar el archivo.`n`n" err.Message,
            "Error de guardado",
            "Icon!"
        )
    }
}
; ==========================================
; BOTON CARGAR TXT
; ==========================================
CargarTXT(*) {
    archivo := FileSelect(
        1,
        A_ScriptDir,
        "Selecciona el archivo TXT que deseas cargar",
        "Archivos de texto (*.txt)"
    )
    if (archivo = "")
        return
    CargarDesdeArchivo(archivo)
}
; ==========================================
; LEER TXT Y RELLENAR LOS CAMPOS
; ==========================================
CargarDesdeArchivo(archivo) {
    global EditProductos, EditPantallas, ChecksCore, ChecksDisplay
    global UltimoCampoTipo, UltimoCampoIndice
    try {
        contenido := FileRead(archivo, "UTF-8")
    } catch as err {
        MsgBox(
            "No se pudo leer el archivo.`n`n" err.Message,
            "Error al cargar",
            "Icon!"
        )
        return
    }
    lineas := StrSplit(contenido, "`n")
    Loop 10 {
        n := A_Index
        EditProductos[n].Value := ""
        EditPantallas[n].Value := ""
        ChecksCore[n].Value := 0
        ChecksDisplay[n].Value := 0
    }
    fila := 0
    for linea in lineas {
        linea := RTrim(linea, "`r")
        if (linea = "" || SubStr(linea, 1, 1) = "#")
            continue
        partes := StrSplit(linea, "`t")
        if (partes.Length < 3)
            continue
        fila++
        if (fila > 10)
            break
        EditProductos[fila].Value := partes[1]
        EditPantallas[fila].Value := partes[2]
        ChecksCore[fila].Value := partes[3] = "1" ? 1 : 0
        ChecksDisplay[fila].Value := (partes.Length >= 4 && partes[4] = "1") ? 1 : 0
    }
    UltimoCampoTipo := "producto"
    UltimoCampoIndice := 1
    GuardarAutomaticamente()
    EditProductos[1].Focus()
    MsgBox(
        "Archivo cargado correctamente.`n`n"
        . "Filas recuperadas: " fila,
        "Carga completada",
        "Iconi"
    )
}
; ==========================================
; LIMPIAR TODAS LAS FILAS
; ==========================================
LimpiarFilas(*) {
    global EditProductos, EditPantallas, ChecksCore, ChecksDisplay
    global UltimoCampoTipo, UltimoCampoIndice
    respuesta := MsgBox(
        "¿Deseas limpiar todos los productos, pantallas y selecciones CORE?",
        "Confirmar limpieza",
        "YesNo Icon?"
    )
    if (respuesta != "Yes")
        return
    Loop 10 {
        n := A_Index
        EditProductos[n].Value := ""
        EditPantallas[n].Value := ""
        ChecksCore[n].Value := 0
        ChecksDisplay[n].Value := 0
    }
    UltimoCampoTipo := "producto"
    UltimoCampoIndice := 1
    GuardarAutomaticamente()
    EditProductos[1].Focus()
}
; ==========================================
; CONFIRMAR CIERRE
; SI = GUARDAR Y CERRAR
; NO = CERRAR SIN GUARDAR LOS CAMBIOS ACTUALES
; ==========================================
ConfirmarCierre(*) {
    global MiGui
    global ArchivoRecuperacion
    global ArchivoRecuperacionInicialExistia
    global ContenidoRecuperacionInicial
    global LoteEnEjecucion
    opciones := "Owner" MiGui.Hwnd " Icon?"
    if LoteEnEjecucion {
        respuestaProceso := MsgBox(
            "Hay un lote en ejecución.`n`n"
            . "¿Deseas forzar el cierre y detener el procesamiento?",
            "Proceso en ejecución",
            opciones
        )
        if (respuestaProceso != "Yes")
            return 1
    }
    respuesta := MsgBox(
        "¿Cómo deseas cerrar Escáner Integra?`n`n"
        . "SÍ: guardar los datos y cerrar definitivamente.`n"
        . "NO: cerrar sin guardar los cambios de esta sesión.",
        "Cerrar Escáner Integra",
        "Owner" MiGui.Hwnd " YesNo Icon?"
    )
    if (respuesta = "Yes") {
        try {
            contenido := CrearContenidoTXT()
            if FileExist(ArchivoRecuperacion)
                FileDelete(ArchivoRecuperacion)
            FileAppend(contenido, ArchivoRecuperacion, "UTF-8")
            archivo := GuardarCopiaConHora()
            MsgBox(
                "Datos guardados correctamente.`n`n"
                . "Copia creada:`n" archivo,
                "Escáner Integra",
                "Owner" MiGui.Hwnd " Iconi"
            )
        } catch as err {
            respuestaError := MsgBox(
                "No se pudo guardar correctamente.`n`n"
                . err.Message "`n`n"
                . "¿Deseas cerrar de todos modos?",
                "Error al guardar",
                "Owner" MiGui.Hwnd " YesNo Icon!"
            )
            if (respuestaError != "Yes")
                return 1
        }
    } else {
        try {
            if FileExist(ArchivoRecuperacion)
                FileDelete(ArchivoRecuperacion)
            if ArchivoRecuperacionInicialExistia {
                archivoAnterior := FileOpen(
                    ArchivoRecuperacion,
                    "w",
                    "UTF-8"
                )
                if !IsObject(archivoAnterior)
                    throw Error("No se pudo restaurar el guardado anterior.")
                archivoAnterior.Write(ContenidoRecuperacionInicial)
                archivoAnterior.Close()
            }
        } catch as err {
            MsgBox(
                "No se pudo restaurar el guardado anterior.`n`n"
                . err.Message,
                "Error al cerrar",
                "Owner" MiGui.Hwnd " Icon!"
            )
            return 1
        }
    }
    ExitApp()
    return 1
}
; ==========================================
; PROCESAR TODOS LOS PRODUCTOS
; ==========================================
ProcesarTodos(*) {
    global EditProductos, EditPantallas, ChecksCore, ChecksDisplay
    global UltimoCampoTipo, UltimoCampoIndice, LoteEnEjecucion
    if LoteEnEjecucion {
        MsgBox("Ya hay un lote en ejecución. Espera a que termine.", "Proceso ocupado", "Icon!")
        return
    }
    productos := []
    Loop 10 {
        n := A_Index
        producto := Trim(EditProductos[n].Value)
        pantalla := Trim(EditPantallas[n].Value)
        esCore := ChecksCore[n].Value
        esDisplay := ChecksDisplay[n].Value
        if (producto = "" && pantalla = "")
            continue
        if (producto = "" || pantalla = "") {
            MsgBox(
                "La fila " n " está incompleta.`n"
                . "Completa el producto y su pantalla antes de procesar.",
                "Fila incompleta",
                "Icon!"
            )
            if (producto = "")
                EditProductos[n].Focus()
            else
                EditPantallas[n].Focus()
            UltimoCampoIndice := n
            UltimoCampoTipo := producto = "" ? "producto" : "pantalla"
            return
        }
        productos.Push({
            producto: producto,
            pantalla: pantalla,
            core: esCore,
            display: esDisplay
        })
    }
    if (productos.Length = 0) {
        MsgBox("Escanea al menos un producto y su pantalla.", "Sin productos", "Icon!")
        EditProductos[1].Focus()
        return
    }
    if !WinExist("ahk_exe Suite.exe") {
        MsgBox(
            "No se encontró Suite.exe. Abre el programa e inténtalo de nuevo.",
            "Suite.exe no encontrado",
            "Icon!"
        )
        return
    }
    GuardarAutomaticamente()
    LoteEnEjecucion := true
    procesados := 0
    for item in productos {
        try {
            ProcesarUnProducto(
                item.producto,
                item.pantalla,
                item.core,
                item.display
            )
            procesados += 1
            GuardarAutomaticamente()
        } catch as err {
            try {
                RecuperarSuiteAlInicio()
            }
            ActualizarEstadoRemoto("Error, inténtalo de nuevo")
            MsgBox(
                "Error, inténtalo de nuevo.`n`n"
                . "Producto: " item.producto "`n"
                . "Pantalla: " item.pantalla "`n"
                . "Completados: " procesados "`n`n"
                . "Detalle: " err.Message "`n`n"
                . "Los datos se conservarán para revisarlos.",
                "Error de procesamiento",
                "Icon!"
            )
            LoteEnEjecucion := false
            return
        }
    }
    try {
        GuardarCopiaConHora()
    }
    Loop 10 {
        n := A_Index
        EditProductos[n].Value := ""
        EditPantallas[n].Value := ""
        ChecksCore[n].Value := 0
        ChecksDisplay[n].Value := 0
    }
    UltimoCampoTipo := "producto"
    UltimoCampoIndice := 1
    GuardarAutomaticamente()
    EditProductos[1].Focus()
    LoteEnEjecucion := false
    ToolTip("Proceso completado: " procesados " producto(s).")
    SetTimer(() => ToolTip(), -3000)
}
; ==========================================
; PROCESAR UN PRODUCTO Y SU PANTALLA
; ==========================================
ProcesarUnProducto(CodProd, CodPantalla, ModoCore, ModoDisplay := false) {
    global PAUSA_STANDARD, PAUSA_CORTA
    if (ModoCore && ModoDisplay)
        formato := "2_2_core_Display"
    else if ModoCore
        formato := "2_2_core"
    else if ModoDisplay
        formato := "2_2_Display"
    else
        formato := "2_2"
    if !WinExist("ahk_exe Suite.exe")
        throw Error("Suite.exe dejó de estar disponible.")
    WinActivate("ahk_exe Suite.exe")
    if !WinWaitActive("ahk_exe Suite.exe", , 5)
        throw Error("No se pudo activar Suite.exe.")
    EsperarYVerificar(PAUSA_STANDARD)
    ; 1. Buscar producto
    HacerClicControl(
        "WindowsForms10.EDIT.app.0.2f5a4f0_r7_ad11",
        339,
        45
    )
    Send("^a")
    Send("{Backspace}")
    SendText(CodProd)
    Send("{Enter}")
    EsperarYVerificar(PAUSA_STANDARD)
    ; 2. Abrir producto: localizar el control del resultado (170x40).
    ; No usar solo ClassNN porque Suite.exe reutiliza ad11 para
    ; otros botones, incluido F4 - ELIMINAR (110x40).
    HacerDobleClicResultadoProducto()
    EsperarYVerificar(PAUSA_STANDARD)
    ; 3. Abrir enlace de etiquetas
    HacerClicControl(
        "WindowsForms10.Window.b.app.0.2f5a4f0_r7_ad155",
        178,
        662
    )
    EsperarYVerificar(PAUSA_STANDARD)
    ; 4. Código de pantalla
    HacerClicControl(
        "WindowsForms10.EDIT.app.0.2f5a4f0_r7_ad11",
        245,
        22
    )
    Send("^a")
    Send("{Backspace}")
    SendText(CodPantalla)
    EsperarYVerificar(PAUSA_STANDARD)
    ; 5. Formato normal o CORE
    HacerClicControl(
        "WindowsForms10.EDIT.app.0.2f5a4f0_r7_ad12",
        273,
        69
    )
    Send("^a")
    Send("{Backspace}")
    SendText(formato)
    EsperarYVerificar(PAUSA_CORTA)
    ; 6. Asignar pantalla
    HacerClicControl(
        "WindowsForms10.Window.b.app.0.2f5a4f0_r7_ad12",
        373,
        138
    )
    EsperarYVerificar(PAUSA_STANDARD)
    ; 7. Salir del enlace de etiquetas
    HacerClicControl(
        "WindowsForms10.Window.b.app.0.2f5a4f0_r7_ad11",
        53,
        128
    )
    EsperarYVerificar(PAUSA_CORTA)
    ; 8. Salir de información del artículo
    HacerClicControl(
        "WindowsForms10.Window\.b.app.0.2f5a4f0_r7_ad1104",
        49,
        744
    )
    EsperarYVerificar(PAUSA_CORTA)
    ; 9. Limpiar búsqueda
    HacerClicControl(
        "WindowsForms10.EDIT.app.0.2f5a4f0_r7_ad11",
        315,
        43
    )
    Send("^a")
    Send("{Backspace}")
    EsperarYVerificar(PAUSA_STANDARD)
}
; ==========================================
; DOBLE CLIC EN EL RESULTADO DEL PRODUCTO
; Identifica el control por ClassNN y tamaño, para no pulsar F4 - ELIMINAR.
; ==========================================
HacerDobleClicResultadoProducto() {
    claseResultado := "WindowsForms10.Window.b.app.0.2f5a4f0_r7_ad11"
    ventanas := WinGetList("ahk_exe Suite.exe")

    for hwnd in ventanas {
        ventana := "ahk_id " hwnd
        try {
            ControlGetPos(&x, &y, &w, &h, claseResultado, ventana)
            ; El resultado de producto informado mide 170x40.
            ; F4 - ELIMINAR mide 110x40, por lo que queda excluido.
            if (w = 170 && h = 40) {
                controlHwnd := ControlGetHwnd(claseResultado, ventana)
                if !controlHwnd
                    continue
                WinActivate(ventana)
                if !WinWaitActive(ventana, , 2)
                    throw Error("No se pudo activar la ventana del resultado del producto.")
                ControlClick(claseResultado, ventana, , "Left", 2)
                EsperarYVerificar(150)
                return true
            }
        } catch as err {
            ; Si el control no existe en esta ventana, continuar buscando.
            if InStr(err.Message, "No se pudo activar")
                throw err
        }
    }
    throw Error("No se encontró el resultado del producto de 170x40. No se pulsó ningún botón alternativo.")
}

; ==========================================
; CLIC POR CONTROL CON RESPALDO DE COORDENADAS
; ==========================================
HacerClicControl(ClassNN, FallbackX := 0, FallbackY := 0, ClickCount := 1) {
    ; Se usa ClassNN dentro de la ventana activa de Suite.exe.
    ; Las coordenadas se conservan en la firma por compatibilidad,
    ; pero ya no se usan como respaldo: así no se pulsa otro control
    ; si la ventana se mueve.
    if !WinExist("ahk_exe Suite.exe")
        throw Error("Suite.exe no está disponible.")
    hwnd := WinGetID("A")
    procesoActivo := ""
    if hwnd {
        try procesoActivo := WinGetProcessName("ahk_id " hwnd)
    }
    if (!hwnd || procesoActivo != "Suite.exe")
        hwnd := WinExist("ahk_exe Suite.exe")
    ventana := "ahk_id " hwnd
    try {
        controlHwnd := ControlGetHwnd(ClassNN, ventana)
    } catch {
        throw Error("No se encontró el control " ClassNN " en la ventana activa.")
    }
    if !controlHwnd
        throw Error("El control " ClassNN " no está disponible.")
    WinActivate(ventana)
    WinWaitActive(ventana, , 2)
    try ControlFocus(ClassNN, ventana)
    ControlClick(ClassNN, ventana, , "Left", ClickCount)
    EsperarYVerificar(150)
}
; ==========================================
; ESPERAR Y VIGILAR ERRORES EMERGENTES
; ==========================================
EsperarYVerificar(milisegundos) {
    transcurrido := 0
    while (transcurrido < milisegundos) {
        Sleep(100)
        transcurrido += 100
        if DetectarYCerrarPopupError()
            throw Error("Suite.exe mostró una ventana de error.")
    }
    ; Una comprobación final cubre errores que aparezcan al terminar la espera.
    if DetectarYCerrarPopupError()
        throw Error("Suite.exe mostró una ventana de error.")
}
; ==========================================
; DETECTAR BOTÓN ACEPTAR EN VENTANA DE ERROR
; ==========================================
DetectarYCerrarPopupError() {
    try {
        ventanas := WinGetList("ahk_exe Suite.exe")
    } catch {
        return false
    }
    for hwnd in ventanas {
        ventana := "ahk_id " hwnd
        try {
            texto := Trim(ControlGetText("Button1", ventana))
            if (texto = "Aceptar") {
                ControlClick("Button1", ventana)
                Sleep(250)
                return true
            }
        }
    }
    return false
}
; ==========================================
; RECUPERAR SUITE.EXE HASTA LA VENTANA DE BUSQUEDA
; ==========================================
RecuperarSuiteAlInicio() {
    ; Si el mensaje modal todavía está abierto, cerrarlo primero.
    Loop 3 {
        if !DetectarYCerrarPopupError()
            break
        Sleep(200)
    }
    ; Primero intenta salir de la pantalla de asignación y luego
    ; de la ficha del artículo, usando los controles ESC - SALIR.
    ClickControlByClassAndText(
        "WindowsForms10.Window.b.app.0.2f5a4f0_r7_ad11",
        "ESC - SALIR"
    )
    Sleep(350)
    ClickControlByClassAndText(
        "WindowsForms10.Window.b.app.0.2f5a4f0_r7_ad1104",
        "ESC - SALIR"
    )
    Sleep(500)
    ; Si queda en una pantalla intermedia, repetir ESC con límite.
    Loop 3 {
        if VentanaBusquedaProductoDisponible()
            return true
        if !ClickControlByClassAndText(
            "WindowsForms10.Window.b.app.0.2f5a4f0_r7_ad11",
            "ESC - SALIR"
        )
            break
        Sleep(400)
        if !ClickControlByClassAndText(
            "WindowsForms10.Window.b.app.0.2f5a4f0_r7_ad1104",
            "ESC - SALIR"
        )
            Sleep(250)
        if VentanaBusquedaProductoDisponible()
            return true
    }
    return VentanaBusquedaProductoDisponible()
}
; ==========================================
; LOCALIZAR Y PULSAR UN CONTROL POR CLASE Y TEXTO
; ==========================================
ClickControlByClassAndText(ClassNN, TextoEsperado) {
    try {
        ventanas := WinGetList("ahk_exe Suite.exe")
    } catch {
        return false
    }
    ; Primero se intenta con la ventana activa y luego con las demás.
    activa := WinGetID("A")
    orden := []
    if activa
        orden.Push(activa)
    for hwnd in ventanas {
        if (hwnd != activa)
            orden.Push(hwnd)
    }
    for hwnd in orden {
        ventana := "ahk_id " hwnd
        try {
            texto := Trim(ControlGetText(ClassNN, ventana))
            if (texto = TextoEsperado) {
                ControlClick(ClassNN, ventana)
                return true
            }
        }
    }
    return false
}
; ==========================================
; COMPROBAR QUE VOLVIMOS A LA BUSQUEDA DE PRODUCTOS
; ==========================================
VentanaBusquedaProductoDisponible() {
    try {
        ventanas := WinGetList("ahk_exe Suite.exe")
    } catch {
        return false
    }
    for hwnd in ventanas {
        ventana := "ahk_id " hwnd
        try {
            ControlGetPos(&x, &y, &w, &h,
                "WindowsForms10.EDIT.app.0.2f5a4f0_r7_ad11",
                ventana
            )
            if (w = 401 && h = 14)
                return true
        }
    }
    return false
}
; ==========================================
; COMPROBAR SI EXISTE UN CONTROL
; ==========================================
ControlExist(ClassNN, WinTitle) {
    try {
        Hwnd := ControlGetHwnd(ClassNN, WinTitle)
        return Hwnd ? true : false
    } catch {
        return false
    }
}
; ==========================================
; RECEPCION Y PROCESAMIENTO DE LOTES REMOTOS
; ==========================================
SetTimer(RevisarLoteRemoto, 1000)
ActualizarEstadoRemoto("Listo para recibir lotes")
ActualizarEstadoRemoto(mensaje) {
    global ArchivoEstadoRemoto
    temporal := ArchivoEstadoRemoto ".tmp"
    try {
        if FileExist(temporal)
            FileDelete(temporal)
        FileAppend(mensaje, temporal, "UTF-8")
        if FileExist(ArchivoEstadoRemoto)
            FileDelete(ArchivoEstadoRemoto)
        FileMove(temporal, ArchivoEstadoRemoto, 1)
    } catch {
        ; El estado es informativo: no interrumpir el procesamiento.
    }
}
RevisarLoteRemoto() {
    global LoteEnEjecucion
    global ArchivoLoteRemoto, ArchivoLoteProcesando, ArchivoLoteError
    if LoteEnEjecucion
        return
    if !FileExist(ArchivoLoteRemoto)
        return
    if FileExist(ArchivoLoteProcesando)
        return
    try {
        FileMove(ArchivoLoteRemoto, ArchivoLoteProcesando)
    } catch {
        return
    }
    lote := []
    try {
        contenido := FileRead(ArchivoLoteProcesando, "UTF-8")
        lineas := StrSplit(contenido, "`n")
        for linea in lineas {
            linea := RTrim(linea, "`r")
            if (Trim(linea) = "")
                continue
            partes := StrSplit(linea, "`t")
            if (partes.Length != 3 && partes.Length != 4)
                throw Error("Una fila remota tiene un formato incorrecto.")
            producto := Trim(partes[1])
            pantalla := Trim(partes[2])
            coreTexto := Trim(partes[3])
            displayTexto := partes.Length >= 4 ? Trim(partes[4]) : "0"
            if (producto = "" || pantalla = "")
                throw Error("Hay una fila sin producto o pantalla.")
            if (InStr(producto, "`n") || InStr(producto, "`r")
                || InStr(pantalla, "`n") || InStr(pantalla, "`r"))
                throw Error("Un código contiene saltos de línea.")
            if (coreTexto != "0" && coreTexto != "1")
                throw Error("El valor CORE de una fila no es válido.")
            if (displayTexto != "0" && displayTexto != "1")
                throw Error("El valor DISPLAY de una fila no es válido.")
            lote.Push({
                producto: producto,
                pantalla: pantalla,
                core: coreTexto = "1",
                display: displayTexto = "1"
            })
        }
        if (lote.Length < 1 || lote.Length > 10)
            throw Error("El lote debe contener entre 1 y 10 productos.")
        if !WinExist("ahk_exe Suite.exe")
            throw Error("Suite.exe no está abierto.")
        LoteEnEjecucion := true
        total := lote.Length
        completados := 0
        ActualizarEstadoRemoto("Procesando 0/" total)
        for item in lote {
            ActualizarEstadoRemoto(
                "Procesando " completados "/" total
                . " - Producto " item.producto
            )
            ProcesarUnProducto(item.producto, item.pantalla, item.core, item.display)
            completados += 1
            ActualizarEstadoRemoto("Procesando " completados "/" total)
        }
        GuardarRegistroLoteRemoto(lote)
        if FileExist(ArchivoLoteProcesando)
            FileDelete(ArchivoLoteProcesando)
        LoteEnEjecucion := false
        ActualizarEstadoRemoto("Completado: " completados " producto(s)")
    } catch as err {
        try {
            RecuperarSuiteAlInicio()
        }
        ActualizarEstadoRemoto("Error, inténtalo de nuevo")
        try {
            if FileExist(ArchivoLoteProcesando) {
                if FileExist(ArchivoLoteError)
                    FileDelete(ArchivoLoteError)
                FileMove(ArchivoLoteProcesando, ArchivoLoteError, 1)
            }
        }
        LoteEnEjecucion := false
    }
}
; ==========================================
; GUARDAR REGISTRO DE LOTE REMOTO
; ==========================================
GuardarRegistroLoteRemoto(lote) {
    global CarpetaRemota
    fechaHora := FormatTime(A_Now, "yyyy-MM-dd_HH-mm-ss")
    archivo := CarpetaRemota "\Lote_remoto_" fechaHora ".txt"
    contenido := "# Lote remoto completado`r`n"
    contenido .= "# Producto [TAB] Pantalla [TAB] CORE [TAB] DISPLAY`r`n"
    for item in lote {
        contenido .= item.producto "`t"
            . item.pantalla "`t"
            . (item.core ? "1" : "0") "`t"
            . (item.HasOwnProp("display") && item.display ? "1" : "0") "`r`n"
    }
    FileAppend(contenido, archivo, "UTF-8")
}
