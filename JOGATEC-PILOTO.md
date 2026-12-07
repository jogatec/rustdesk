# JOGATEC Remote Support — piloto
Base: RustDesk OSS 1.5.4; licencia AGPL-3.0, atribuciones originales conservadas.
Nombre técnico de servicio/configuración: JogatecRemote. Interfaz: JOGATEC Remote Support.
Servidor ID: remoto.jogatecsac.com; relay: remoto.jogatecsac.com:21117; API vacía.
La clave pública está en src/common.rs. No contiene contraseñas ni claves privadas.
P2P conserva el comportamiento OSS; relay de respaldo. Acceso desatendido requiere configuración autorizada por equipo.

## Prueba del piloto
1. Descargar el artefacto de Actions JOGATEC-Remote-Support-Windows-x64 y comprobar SHA256SUMS.txt.
2. En Windows 10/11 x64 limpio, ejecutar JogatecRemote.exe; comprobar español, logo, ID y estado listo sin configurar servidor manualmente.
3. Entre dos redes probar conexión P2P y después relay bloqueando UDP solo en equipos de laboratorio; verificar cifrado y consentimiento.
4. Probar archivos, portapapeles, multimonitor, autenticación y denegación de acceso.
5. Instalar MSI como administrador; comprobar servicio JogatecRemote, inicio tras reinicio, acceso desatendido configurado y reinicio remoto autorizado.
6. Probar actualización/desinstalación, reconexión y convivencia con RustDesk existente antes de ampliar de 20 a 380 equipos.

## Pendientes de aceptación
Compatibilidad con servidor OSS 1.1.16: no validada hasta completar conexiones reales. No modificar servidor operativo.
Binarios sin firma digital: Windows SmartScreen/UAC puede mostrar editor desconocido. Firmar EXE, DLL y MSI con certificado de JOGATEC antes de distribución general; no desactivar protecciones.
Distribuir licencia y acceso al código fuente correspondiente, incluyendo submódulos e instrucciones de compilación. No publicar release definitiva sin aprobación.
Workflow derivado de .github/workflows/flutter-build.yml oficial, limitado a Windows x64; artefactos expiran en 30 días.
