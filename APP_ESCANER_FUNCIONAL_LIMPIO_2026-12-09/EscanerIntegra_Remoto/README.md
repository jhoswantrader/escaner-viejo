# Escáner Integra remoto (Android + AutoHotkey v2)

## IP configurada
La app apunta a `http://172.16.14.153:8766`. Esa es la IPv4 que compartiste.
El teléfono y la PC deben estar conectados a la misma red Wi-Fi y poder comunicarse entre sí.

## Archivos
- `EscanerIntegra.ahk`: tu script existente, integrado con recepción de lotes remotos. Se conserva la secuencia de clics de `ProcesarUnProducto`.
- `servidor.py`: servidor HTTP local para recibir los lotes.
- `flutter_main.dart`: contenido completo para `lib/main.dart`.
- `AndroidManifest_instrucciones.md`: permisos y configuración Android.

## 1. Configurar AutoHotkey
1. Haz una copia de seguridad de tu `.ahk` actual.
2. Copia `EscanerIntegra.ahk` a tu carpeta de trabajo y ejecútalo con AutoHotkey v2.
3. El script crea `C:\EscanerIntegraRemoto` automáticamente.
4. Mantén Escáner Integra y Suite.exe abiertos. Suite.exe debe estar visible y la sesión de Windows desbloqueada mientras procesa lotes.

## 2. Configurar el servidor Python
1. Instala Python 3 si no está instalado.
2. Copia `servidor.py` en `C:\EscanerIntegraRemoto` (o ejecútalo desde donde lo guardaste; el script creará la carpeta de intercambio).
3. En PowerShell ejecuta:
   `py C:\EscanerIntegraRemoto\servidor.py`
   Si guardaste el archivo en otra ruta, sustituye la ruta del comando.
4. Permite Python en el Firewall de Windows solo para redes privadas. Si hace falta, crea una regla de entrada TCP para el puerto `8766` en perfil **Privado**. No publiques este puerto en Internet.
5. Comprueba desde el navegador del teléfono `http://172.16.14.153:8766/estado`. Debe mostrar JSON con el estado.

## 3. Crear la app Android
En PowerShell:
```powershell
flutter create escaner_remoto
cd escaner_remoto
flutter pub add http mobile_scanner
```
Reemplaza todo `lib/main.dart` por el contenido de `flutter_main.dart` de este paquete.
Aplica los cambios descritos en `AndroidManifest_instrucciones.md`.
Luego:
```powershell
flutter build apk --release
```
APK esperado: `build\app\outputs\flutter-apk\app-release.apk`.

## Seguridad
El token de la app y del servidor debe coincidir. Cámbialo en ambos si compartes los archivos con otra persona. Solo debe usarse en una red de confianza. El servidor escucha en todas las interfaces de la PC, pero el firewall debe limitar el acceso a la red privada.

## Funcionamiento
1. Escanea código del producto.
2. Escanea código de pantalla.
3. Marca CORE si corresponde.
4. Repite hasta 10 filas.
5. Pulsa **Enviar lote**.
6. AutoHotkey recogerá el lote y llamará a la función original `ProcesarUnProducto` para cada fila.
7. La app puede actualizar el estado con el botón de recarga.
