# Configuración AndroidManifest.xml

Abre `android/app/src/main/AndroidManifest.xml`.

Añade estas dos líneas directamente dentro de `<manifest ...>` y antes de `<application ...>`:

```xml
<uses-permission android:name="android.permission.INTERNET" />
<uses-permission android:name="android.permission.CAMERA" />
```

Dentro de la etiqueta `<application ...>` existente, añade este atributo sin borrar los demás atributos:

```xml
android:usesCleartextTraffic="true"
```

No crees una segunda etiqueta `<application>`.
