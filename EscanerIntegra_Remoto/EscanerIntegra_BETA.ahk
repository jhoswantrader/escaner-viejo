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
PAUSA_STANDARD := 1600
PAUSA_CORTA := 1500
IP_SERVIDOR_MOVIL := "172.16.14.141"
PUERTO_SERVIDOR_MOVIL := 8766
UltimoCampoTipo := "producto"
UltimoCampoIndice := 1
global RutaSuite := "C:\Program Files (x86)\Informatica Unix\Integra - Software de gestion empresarial\Suite.exe"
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
MiGui.AddText("xm y+3 w650", "Servidor de la app móvil: http://" IP_SERVIDOR_MOVIL ":" PUERTO_SERVIDOR_MOVIL)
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
            resultado := ProcesarUnProducto(
                item.producto,
                item.pantalla,
                item.core,
                item.display
            )
            if (resultado != false)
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



ManejarErrorAsignacion() {
    tituloError := "Validación ahk_class #32770 ahk_exe Suite.exe"

    if !WinExist(tituloError)
        return false

    textoError := ""
    try {
        textoError := WinGetText(tituloError)

    if !InStr(textoError, "No se ha podido asignar la etiqueta")
        return false

    try {
        ControlClick("Button1", tituloError)
    } catch {
        WinActivate(tituloError)
        WinWaitActive(tituloError, , 2)
        Send("{Enter}")
    }

    Sleep(500)
    return true
}
}


ReabrirListaArticulos() {
    tituloLista := "Integra - LISTA DE ARTÍCULOS ahk_exe Suite.exe"
    tituloMenu := "MENÚ PRINCIPAL DEL SISTEMA ahk_exe Suite.exe"

    ; Si la lista ya está abierta, no repetir el menú.
    if WinExist(tituloLista)
        return true

    ; Esperar a que Integra vuelva al menú principal.
    if !WinWait(tituloMenu, , 5)
        throw Error("No se encontró el menú principal de Integra Suite.")

    WinActivate(tituloMenu)

    if !WinWaitActive(tituloMenu, , 5)
        throw Error("No se pudo activar el menú principal.")

    CoordMode("Mouse", "Client")

    ; Repetir el segundo clic del menú.
    Click(1188, 107)
    Sleep(1500)

    ; Repetir el tercer clic del menú.
    Click(1315, 172)
    Sleep(1800)

    ; Confirmar que se abrió la lista.
    if !WinWait(tituloLista, , 10)
        throw Error("Se repitieron los clics del menú, pero no abrió la lista de artículos.")

    return true
}


; ==========================================
; PROCESAR UN PRODUCTO Y SU PANTALLA
; AUTOMATIZACION CORREGIDA
; AUTOHOTKEY V2
; ==========================================



ProcesarUnProducto(CodProd, CodPantalla, ModoCore, ModoDisplay := false) {
    global PAUSA_STANDARD, PAUSA_CORTA

    ; 1. Determinar el orden de los formatos
    if (ModoCore && ModoDisplay) {
        formatos := [
            "2_2_core_Display",
            "2_2_core",
            "2_2_Display",
            "2_2"
        ]
    } else if ModoCore {
        formatos := [
            "2_2_core",
            "2_2",
            "2_2_core_Display",
            "2_2_Display"
        ]
    } else if ModoDisplay {
        formatos := [
            "2_2_Display",
            "2_2",
            "2_2_core_Display",
            "2_2_core"
        ]
    } else {
        formatos := [
            "2_2",
            "2_2_core",
            "2_2_Display",
            "2_2_core_Display"
        ]
    }

    if !WinExist("ahk_exe Suite.exe")
        throw Error("Suite.exe dejó de estar disponible.")

    WinActivate("ahk_exe Suite.exe")

    if !WinWaitActive("ahk_exe Suite.exe", , 5)
        throw Error("No se pudo activar Suite.exe.")

    CoordMode("Mouse", "Client")
    Sleep(PAUSA_STANDARD)

    ; 2. Buscar producto
    HacerClicControl(
        "WindowsForms10.EDIT.app.0.2f5a4f0_r7_ad11",
        339,
        45
    )
    Send("^a")
    Send("{Backspace}")
    SendText(CodProd)
    Send("{Enter}")
    Sleep(PAUSA_STANDARD)

    ; 3. Abrir artículo
    Click(607, 119, 2)
    Sleep(PAUSA_STANDARD)

    ; 3.1. Validar que el artículo encontrado sea correcto.
    if !ValidarNombreArticulo()
        return false

    ; 4. Abrir enlace de etiquetas
    HacerClicControl(
        "WindowsForms10.Window.b.app.0.2f5a4f0_r7_ad172",
        178,
        662
    )
    Sleep(5000)

    ; 5. Completar los dos códigos en la ventana Enlace etiquetas digitales
    ventanaEtiquetas := "Integra - Enlace etiquetas digitales ahk_exe Suite.exe"

    if !WinWait(ventanaEtiquetas, , 10)
        throw Error("No se abrió la ventana Enlace etiquetas digitales.")

    WinActivate(ventanaEtiquetas)

    if !WinWaitActive(ventanaEtiquetas, , 5)
        throw Error("No se pudo activar Enlace etiquetas digitales.")

    ; 5.1. Escribir código del producto en el primer campo
    campoCodigoProducto := "WindowsForms10.EDIT.app.0.2f5a4f0_r7_ad11"

    if !ControlExist(campoCodigoProducto, ventanaEtiquetas)
        throw Error("No se encontró el campo del código del producto en Enlace etiquetas digitales.")

    ControlFocus(campoCodigoProducto, ventanaEtiquetas)
    Send("^a")
    Send("{Backspace}")
    SendText(CodProd)
    Sleep(PAUSA_STANDARD)

    ; 5.2. Escribir código de pantalla en el segundo campo
    campoCodigoPantalla := "WindowsForms10.EDIT.app.0.2f5a4f0_r7_ad12"

    if !ControlExist(campoCodigoPantalla, ventanaEtiquetas)
        throw Error("No se encontró el campo del código de pantalla en Enlace etiquetas digitales.")

    ControlFocus(campoCodigoPantalla, ventanaEtiquetas)
    Send("^a")
    Send("{Backspace}")
    SendText(CodPantalla)
    Sleep(PAUSA_STANDARD)

    ; 6. Probar cada combinación en la misma pantalla
    formatosProbados := []

    for formato in formatos {
        ; Escribir el formato actual
        HacerClicControl(
            "WindowsForms10.EDIT.app.0.2f5a4f0_r7_ad12",
            273,
            69
        )
        Send("^a")
        Send("{Backspace}")
        SendText(formato)
        Sleep(PAUSA_CORTA)

        ; Intentar asignar
        HacerClicControl(
            "WindowsForms10.Window.b.app.0.2f5a4f0_r7_ad12",
            373,
            138
        )

        ; Esperar el resultado
        errorAsignacion := false
        inicioEspera := A_TickCount

        while (A_TickCount - inicioEspera < PAUSA_STANDARD) {
            if DetectarYCerrarPopupError() {
                errorAsignacion := true
                break
            }
            Sleep(150)
        }

        ; Comprobación final del mensaje de error
        if !errorAsignacion {
            if DetectarYCerrarPopupError()
                errorAsignacion := true
        }

        if errorAsignacion {
            formatosProbados.Push(formato)
            Sleep(PAUSA_CORTA)

            ; No salir del artículo.
            ; Continuar con la siguiente combinación.
            continue
        }

        ; Si no se detectó error, se considera
        ; terminado el intento y se sale del ciclo.
        break
    }

    ; 7. Si fallaron todas las combinaciones, salir del artículo
    ; y marcar este producto como no procesado para continuar el lote.
    if (formatosProbados.Length = formatos.Length) {
        SalirDelArticuloTrasError()
        return false
    }

    ; 8. Salir del enlace de etiquetas después del intento
    HacerClicControl(
        "WindowsForms10.Window.b.app.0.2f5a4f0_r7_ad11",
        53,
        128
    )
    Sleep(PAUSA_CORTA)

    ; 9. Salir de información del artículo
    HacerClicControl(
        "WindowsForms10.Window.b.app.0.2f5a4f0_r7_ad1121",
        49,
        744
    )
    Sleep(PAUSA_CORTA)

    ; 10. Limpiar búsqueda
    HacerClicControl(
        "WindowsForms10.EDIT.app.0.2f5a4f0_r7_ad11",
        315,
        43
    )
    Send("^a")
    Send("{Backspace}")
    Sleep(PAUSA_STANDARD)

    ; 11. Asegurar regreso a la lista al terminar
    if !WinExist("Integra - LISTA DE ARTÍCULOS ahk_exe Suite.exe")
        ReabrirListaArticulos()
}


; ==========================================
; FORMATEAR LISTA DE FORMATOS PROBADOS
; ==========================================

FormatearLista(lista) {
    resultado := ""

    for indice, formato in lista {
        if (indice > 1)
            resultado .= ", "

        resultado .= formato
    }

    return resultado
}

; ==========================================
; CLIC POR CONTROL CON RESPALDO DE COORDENADAS
; ==========================================
HacerClicControl(ClassNN, FallbackX, FallbackY, ClickCount := 1) {
    if !WinExist("ahk_exe Suite.exe")
        throw Error("Suite.exe no está disponible.")

    WinActivate("ahk_exe Suite.exe")

    if !WinWaitActive("ahk_exe Suite.exe", , 5)
        throw Error("No se pudo activar Suite.exe.")

    if ControlExist(ClassNN, "ahk_exe Suite.exe") {
        ControlClick(
            ClassNN,
            "ahk_exe Suite.exe",
            ,
            "Left",
            ClickCount
        )
    } else {
        Click(FallbackX, FallbackY, ClickCount)
    }
}

; ==========================================
; ESPERAR Y VIGILAR ERRORES EMERGENTES
; ==========================================
EsperarYVerificar(milisegundos) {
    transcurrido := 0

    while (transcurrido < milisegundos) {
        if DetectarYCerrarPopupError()
            throw Error("Suite.exe mostró una ventana de error.")

        Sleep(100)
        transcurrido += 100
    }

    ; Comprobación final
    if DetectarYCerrarPopupError()
        throw Error("Suite.exe mostró una ventana de error.")
}


; ==========================================
; DETECTAR Y CERRAR MENSAJE DE ERROR
; Devuelve true si encontró y cerró el mensaje.
; Devuelve false si no encontró ningún mensaje.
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
                ; Intentar pulsar directamente el botón
                try {
                    ControlClick("Button1", ventana)
                    Sleep(350)

                    ; Si el mensaje desapareció, se cerró correctamente
                    if !WinExist(ventana)
                        return true

                    ; Comprobar si el botón sigue disponible
                    textoRestante := Trim(
                        ControlGetText("Button1", ventana)
                    )

                    if (textoRestante != "Aceptar")
                        return true
                }

                ; Alternativa: activar el mensaje y pulsar Enter
                try {
                    WinActivate(ventana)
                    if WinWaitActive(ventana, , 1) {
                        Send("{Enter}")
                        Sleep(350)
                        return true
                    }
                }

                return true
            }
        } catch {
            continue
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
        Sleep(250)
    }
    ; Primero intenta salir de la pantalla de asignación y luego
    ; de la ficha del artículo, usando los controles ESC - SALIR.
    ClickControlByClassAndText(
        "WindowsForms10.Window.b.app.0.2f5a4f0_r7_ad11",
        "ESC - SALIR"
    )
    Sleep(350)
    ClickControlByClassAndText(
        "WindowsForms10.Window.b.app.0.2f5a4f0_r7_ad1121",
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
            "WindowsForms10.Window.b.app.0.2f5a4f0_r7_ad1121",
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
            resultado := ProcesarUnProducto(item.producto, item.pantalla, item.core, item.display)

            if (resultado = false) {
                ; Código de artículo incorrecto o fallaron todos los formatos.
                ; Continuar con el siguiente producto sin contabilizarlo.
                ActualizarEstadoRemoto(
                    "Producto no procesado; continuando "
                    completados "/" total
                )
            } else {
                completados += 1
                ActualizarEstadoRemoto("Procesando " completados "/" total)
            }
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


; ============================================================
; INTEGRA - INICIO AUTOMATICO Y RECUPERACION
; AutoHotkey v2
; ============================================================

global RutaSuite := "C:\Program Files (x86)\Informatica Unix\Integra - Software de gestion empresarial\Suite.exe"
global InicioEnCurso := false
global FlujoInicioRealizado := false
global ProximoReintento := 0

; Arrancar una vez al ejecutar el script.
SetTimer(IniciarFlujoIntegra, -2000)

; Comprobar periodicamente si Suite sigue abierta.
SetTimer(SupervisarSuite, 3000)


IniciarFlujoIntegra(*) {
    global RutaSuite, InicioEnCurso, FlujoInicioRealizado
    global LoteEnEjecucion, ProximoReintento

    if InicioEnCurso || FlujoInicioRealizado
        return

    ; Evitar intentos demasiado seguidos.
    if (A_TickCount < ProximoReintento)
        return

    ; No interrumpir un lote en ejecucion.
    try {
        if LoteEnEjecucion
            return
    }

    InicioEnCurso := true

    try {
        CoordMode("Mouse", "Screen")

        ; No abrir otra instancia si Suite ya esta ejecutandose.
        if !WinExist("ahk_exe Suite.exe") {
            if !FileExist(RutaSuite)
                throw Error("No se encontro Suite.exe:`n" RutaSuite)

            Run('"' RutaSuite '"')

            ; Esperar a que aparezca la ventana del programa.
            if !WinWait("ahk_exe Suite.exe", , 30)
                throw Error("Suite.exe no inicio en 30 segundos.")
        }

        ventanaLogin := "Integra - Inicio de Sesión ahk_exe Suite.exe"

        ; Esperar el inicio de sesion.
        if WinWait(ventanaLogin, , 60) {
            WinActivate(ventanaLogin)

            if !WinWaitActive(ventanaLogin, , 15)
                throw Error("No se pudo activar Inicio de Sesion.")

            Sleep(2100)

            ; Seleccionar opcion del desplegable.
            Click(986, 520)
            Sleep(500)
            Send("{Space}")
            Sleep(400)
            Send("{Down}")
            Sleep(400)
            Send("{Enter}")
            Sleep(800)

            ; Nombre del usuario.
            Click(1018, 590)
            Sleep(500)
            Send("^a")
            SendText("ANGELICA GUANCHE")
            Sleep(800)

            ; Cedula / identificacion.
            idControl := "WindowsForms10.EDIT.app.0.2f5a4f0_r7_ad11"

            if !ControlExist(idControl, ventanaLogin)
                throw Error("No se encontro el campo de identificacion.")

            ControlFocus(idControl, ventanaLogin)
            Sleep(400)
            Send("^a")
            SendText("20295598")
            Sleep(700)
            Send("{Enter}")

            ; Esperar que el login termine.
            ventanaMenu := "MENÚ PRINCIPAL DEL SISTEMA ahk_exe Suite.exe"

            if !WinWait(ventanaMenu, , 60)
                throw Error("No aparecio el menu principal.")

            WinActivate(ventanaMenu)

            if !WinWaitActive(ventanaMenu, , 15)
                throw Error("No se pudo activar el menu principal.")

            Sleep(1200)

            ; Secuencia de clics del menu.
            Click(140, 43)
            Sleep(1000)

            Click(1188, 107)
            Sleep(1000)

            Click(1263, 172)
            Sleep(1000)


            Click(592, 272)
            Sleep(1000)

            Click(564, 298)
            Sleep(1800)

        } else {
            ; Si Suite ya esta abierta pero no muestra login,
            ; verificar si ya esta en el menu principal.
            ventanaMenu := "MENÚ PRINCIPAL DEL SISTEMA ahk_exe Suite.exe"

            if !WinExist(ventanaMenu)
                throw Error("Suite esta abierta, pero no aparece el inicio de sesion ni el menu principal.")
        }

        FlujoInicioRealizado := true
        ProximoReintento := 0
        ToolTip("Integra listo.")
        Sleep(1500)
        ToolTip()

    } catch as err {
        FlujoInicioRealizado := false

        ; Esperar antes de volver a intentarlo.
        ProximoReintento := A_TickCount + 10000

        ToolTip()
        MsgBox(
            "No se pudo completar el inicio automatico:`n`n"
            err.Message
            "`n`nSe volvera a intentar en unos segundos.",
            "Escaner Integra",
            "Iconx"
        )

    } finally {
        CoordMode("Mouse", "Client")
        InicioEnCurso := false
    }
}




RevisarYReabrirLista(*) {
    static recuperando := false

    if (recuperando)
        return

    ; Si la lista está abierta, no hacer nada.
    if WinExist("Integra - LISTA DE ARTÍCULOS ahk_exe Suite.exe")
        return

    ; Si el menú principal no existe, no ejecutar los clics.
    ventanaMenu := "MENÚ PRINCIPAL DEL SISTEMA ahk_exe Suite.exe"

    if !WinExist(ventanaMenu)
        return

    recuperando := true

    try {
        CoordMode("Mouse", "Screen")

        WinActivate(ventanaMenu)

        if !WinWaitActive(ventanaMenu, , 5)
            return

        Sleep(1000)

        ; Repetir exactamente los clics de F10.
        Click(140, 43)
        Sleep(1000)

        Click(1188, 107)
        Sleep(1000)

        Click(1263, 172)
        Sleep(1000)

        Click(592, 272)
        Sleep(1000)

        Click(564, 298)
        Sleep(1800)
    } catch as err {
        MsgBox("Error: " err.Message)
    } finally {
        recuperando := false
    }
}




SupervisarSuite(*) {
    global InicioEnCurso, FlujoInicioRealizado
    global LoteEnEjecucion

    if InicioEnCurso
        return

    ; Si Suite sigue abierta, no reiniciar su inicio.
    if WinExist("ahk_exe Suite.exe")
        return

    ; No reiniciar mientras se procesa un lote.
    if LoteEnEjecucion
        return

    ; Suite se cerró por completo.
    FlujoInicioRealizado := false

    ; El flujo de inicio comprobará si Suite ya existe.
    SetTimer(IniciarFlujoIntegra, -1500)
}
SetTimer(RevisarYReabrirLista, 1000)
SetTimer(SupervisarSuite, 1000)

F10::{
    CoordMode("Mouse", "Screen")


    Click(140, 43)
    Sleep(1000)

    Click(1188, 107)
    Sleep(1000)

    Click(1263, 172)
    Sleep(1000)

    Click(592, 272)
    Sleep(1000)

    Click(564, 298)
    Sleep(1800)

    CoordMode("Mouse", "Client")

}


; ==========================================
; COMPROBAR SI ESTÁ DISPONIBLE LA ASIGNACIÓN
; ==========================================
VentanaAsignacionDisponible() {
    try {
        return ControlGetHwnd(
            "WindowsForms10.Window.b.app.0.2f5a4f0_r7_ad12",
            "ahk_exe Suite.exe"
        ) != 0
    } catch {
        return false
    }
}



; ============================================================
; VALIDAR CÓDIGO/NOMBRE DEL ARTÍCULO
; ============================================================
ValidarNombreArticulo() {
    global PAUSA_CORTA, PAUSA_STANDARD

    ventanaArticulo :=
        "Integra - Infomación de Artículo ahk_exe Suite.exe"

    claseValidacion :=
        "WindowsForms10.EDIT.app.0.2f5a4f0_r7_ad12"

    if !WinExist(ventanaArticulo)
        throw Error("No se encontró Información de Artículo.")

    WinActivate(ventanaArticulo)

    if !WinWaitActive(ventanaArticulo, , 3)
        throw Error("No se pudo activar Información de Artículo.")

    Sleep(PAUSA_CORTA)

    ; Leer el contenido del campo correcto.
    valorArticulo := Trim(
        ControlGetText(claseValidacion, ventanaArticulo)
    )

    ; Si contiene exactamente 0, el artículo es incorrecto.
    if (valorArticulo = "0") {

        ; Salir de Información de Artículo.
        HacerClicControl(
            "WindowsForms10.Window.b.app.0.2f5a4f0_r7_ad1121",
            49,
            744
        )

        Sleep(PAUSA_STANDARD)

        ; Limpiar la búsqueda.
        HacerClicControl(
            "WindowsForms10.EDIT.app.0.2f5a4f0_r7_ad11",
            315,
            43
        )

        Send("^a")
        Send("{Backspace}")

        Sleep(PAUSA_CORTA)

        return false
    }

    return true
}


; ============================================================
; SALIR DEL ARTÍCULO CUANDO FALLAN TODOS LOS FORMATOS
; ============================================================
SalirDelArticuloTrasError() {
    global PAUSA_CORTA

    CoordMode("Mouse", "Client")

    ; 1. Salir del enlace de etiquetas digitales.
    if WinExist("Integra - Enlace etiquetas digitales ahk_exe Suite.exe") {
        HacerClicControl(
            "WindowsForms10.Window.b.app.0.2f5a4f0_r7_ad11",
            53,
            128
        )
    } else {
        Click(793, 587)
    }

    Sleep(PAUSA_CORTA)

    ; 2. Salir de información del artículo.
    if WinExist("Integra - Infomación de Artículo ahk_exe Suite.exe") {
        HacerClicControl(
            "WindowsForms10.Window.b.app.0.2f5a4f0_r7_ad1121",
            49,
            744
        )
    } else {
        Click(498, 886)
    }

    Sleep(PAUSA_CORTA)

    ; 3. Confirmar que regresó a la búsqueda.
    return VentanaBusquedaProductoDisponible()
}


; ==========================================
; DEMOSTRACIÓN PARA VIDEO
; PROBAR TODAS LAS COMBINACIONES

; INCLUSO SI ALGUNA ASIGNACIÓN TIENE ÉXITO
; ==========================================
