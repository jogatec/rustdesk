# Provisión de firma y publicaciones JOGATEC

No hay claves privadas en este repositorio. El actualizador permanece cerrado si no se compila una clave pública válida. No se despliega nada al servidor desde estos workflows.

## Android: identidad persistente

Application ID: `com.jogatec.remotesupport`. Un APK universal contiene ARM32 (armeabi-v7a), ARM64 y x86_64. La misma aplicación detecta Android TV por UiModeManager y presenta navegación con foco y mando. No se debe desinstalar para actualizar: Android conserva datos al actualizar el mismo Application ID con la misma firma.

En un equipo de custodia con JDK, fuera del repositorio:

```powershell
keytool -genkeypair -keystore JOGATEC-Android-release.jks -alias jogatec-release -keyalg RSA -keysize 3072 -validity 10000
keytool -list -v -keystore JOGATEC-Android-release.jks -alias jogatec-release
```

Guardar el keystore y sus contraseñas en una bóveda y una copia de respaldo independiente. No regenerarlo en cada compilación. Configurar mediante Settings → Secrets and variables → Actions:

- `JOGATEC_ANDROID_KEYSTORE_BASE64`: contenido Base64 del keystore.
- `JOGATEC_ANDROID_KEY_ALIAS`: `jogatec-release`.
- `JOGATEC_ANDROID_STORE_PASSWORD` y `JOGATEC_ANDROID_KEY_PASSWORD`.

Sin estos secretos, Actions entrega candidatos explícitamente `*-unsigned.apk`, que no son instalables hasta firmarlos. Nunca se usa la firma debug como identidad de distribución. Configurarlos y volver a ejecutar el job de empaquetado reutiliza las tres bibliotecas nativas.

## Manifiestos de actualización

Instalar `cryptography==50.0.0` en el equipo de custodia y usar `manifest_tool.py keygen --private <ruta fuera del repositorio> --public update-public-key.txt`. El archivo privado nunca se incorpora a los artefactos ni al repositorio.

Configurar la variable de repositorio `JOGATEC_UPDATE_PUBLIC_KEY` con la clave pública Base64 de 32 bytes. Incrementar `JOGATEC_BUILD_NUMBER` (actual: 100) de forma coordinada entre las plataformas antes de una nueva versión. Recompilar las interfaces, sin regenerar las claves.

Crear un manifiesto desde `manifest.example.json`, fijar `build`, expiración (máximo 30 días), tamaño y SHA256 de los archivos finales **después de firmarlos**. Ejecutar `manifest_tool.py sign --private <clave> --input manifest.json --output manifest.signed.json` y publicar manualmente el resultado como `https://remoto.jogatecsac.com/updates/manifest.json`, solo tras aprobación de despliegue.

El cliente exige Ed25519, HTTPS sin redirecciones, dominio fijo, formato/plataforma/arquitectura/identidad esperados, expiración, número de compilación no regresivo, tamaño y SHA256. Descarga a archivo temporal, verifica y luego renombra. No modifica ni borra el directorio de configuración, ID o agenda. La instalación es manual después de cerrar sesiones; no hay actualización silenciosa ni reinicio del servicio desde publicidad o campañas. APK: instalar encima del mismo paquete firmado; Windows instalado: MSI sobre la instalación existente; portable: conservar el directorio de configuración y sustituir/abrir el nuevo portable con el cliente cerrado.

La firma de manifiestos es independiente de Authenticode Windows y del keystore Android. Windows sigue sin Authenticode hasta disponer de un certificado o servicio autorizado de JOGATEC. Un manifiesto firmado no elimina SmartScreen.

## Campañas

Publicación manual futura en `https://remoto.jogatecsac.com/ads/campaigns.json`; ejemplo en `campaigns.example.json`. No hay código de suscripciones: la misma política se aplica a todos los clientes.

- JSON máximo 256 KiB, 30 campañas; fechas UTC y expiración máxima de caché de siete días.
- `placements`: `splash`, `banner`, `connect`; `platforms`: `desktop`, `mobile`, `tv`.
- Splash máximo tres segundos desde la apertura de interfaz, reemplazable por campaña válida; sin modal ni espera de red. Sin campaña se ve la identidad JOGATEC.
- Banner inferior con duración de 1–15 segundos, aviso al iniciar conexión no modal y cerrable; frecuencia por campaña y ubicación de 30 segundos a siete días, persistida localmente.
- Imágenes HTTPS hasta 2 MiB; caché de las imágenes de las campañas actuales, eliminación de antiguas. No hay HTML, JavaScript ni rastreo del ID, contraseña o sesiones.
- Peticiones con límite/timeout y sin redirecciones; fallo TLS, JSON inválido, recurso ausente o caché caducada no bloquean el soporte. No se deshabilita TLS para el endpoint.
- Solo la interfaz principal crea publicidad. Las ventanas de control/archivos independientes y los procesos de servicio no crean splash ni peticiones publicitarias. La interfaz se pausa cuando no está en primer plano.

## Compatibilidad y pruebas pendientes

Windows x64 usa el núcleo 1.5.4 previamente verificado y el motor Flutter 3.24.5 oficial del proyecto. No se requiere una compilación distinta de Server. Objetivos: Windows 10/11 y Server 2016/2019/2022/2025 con Desktop Experience; Server Core sin escritorio no está soportado. No se declara probado un sistema operativo sin evidencia de ejecución en esa versión.

Android minSdk 22, objetivo 36. Captura por MediaProjection con consentimiento local; control con accesibilidad y permisos OEM. En TV/TV Box, el fabricante puede omitir MediaProjection o accesibilidad o impedir control; no se evaden esas restricciones. Vídeo protegido/DRM puede mostrarse negro. La navegación con mando de la pantalla principal se adapta; las pantallas de configuración heredadas y todas las funciones de captura/control requieren pruebas físicas por modelo antes de distribución general. El APK TV es una copia del universal para evitar compilación duplicada: su equivalencia binaria no acredita compatibilidad física universal.

La prueba de emulador usa una copia firmada con una clave efímera exclusivamente de QA, nunca publicada. Prueba el arranque móvil y el diseño Leanback con mando en una imagen x86_64 Android API 30, sin acreditar capacidades de un televisor físico. Las imágenes oficiales de Android TV consultadas ofrecen x86 de 32 bits o ARM64; no se confunden con x86_64.

## Evidencia de esta entrega (2026-12-08)

Windows: run `48112487561`, código `25d32c6`, pruebas y empaquetado correctos; hashes verificados de EXE y MSI, versión MSI 1.5.4.100 y español 3082. Android: run `48120900980`, código `d8d5b3d`, universal sin firma generado y tres ABI comprobadas con servidor y clave pública JOGATEC. QA: run `48123588740`, arranque móvil y navegación Leanback con mando aprobados en API30 x86_64 aislado. El primer evento del mando puede activar el foco de la ventana antes de moverlo. No acredita captura/control en TV física ni migración/actualización sobre instalaciones reales.

Los artefactos de Actions caducan a los 30 días. Los workflows de interfaz reutilizan el núcleo y bridge de las ejecuciones indicadas; antes de su caducidad se deben conservar/republicar esos insumos o ejecutar de nuevo el procedimiento oficial del núcleo. No se han creado releases permanentes. La descarga Android verificada queda en el almacenamiento privado de la aplicación; esta primera versión requiere distribución/instalación manual del APK firmado (no incluye integración FileProvider/instalador automático).
