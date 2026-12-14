# WAVE App

[English](../../../README.md) · [简体中文](../zh-CN/README.md) · [繁體中文](../zh-TW/README.md) · [日本語](../ja/README.md) · [Français](../fr/README.md) · **Español**

Cliente nativo independiente de HarmonyOS Phone para WAVE. Desarrollado con ArkTS, ArkUI, Stage/UIAbility, Navigation, Camera Kit, Asset Store Kit, Network Kit, Image Kit, OHPM y Hvigor Wrapper, sin ninguna implementación de Android. Los servicios de backend son proporcionados por el repositorio independiente [WAVE-cloud](https://github.com/Ascend-Computing-Visual-Platform/WAVE-cloud).

## Implementado

| Función | Límite de implementación |
|---|---|
| Inicio de sesión y recuperación de sesión | Llamadas reales a `/api/v1/auth/login` y `/auth/me`; el token de acceso se almacena únicamente en Asset Store y las contraseñas nunca se persisten en disco |
| Consola de 4 pestañas | Inicio, Proyectos, Tareas y Yo; admite cambio de espacio de trabajo, actividad reciente, resúmenes sin conexión y resincronización |
| Proyectos y tareas | Lee proyectos de nivel raíz, conjuntos de datos, versiones, modelos y Jobs reales; los detalles incluyen métricas/loss/registros/resultados/artefactos/checkpoints |
| Recolección de imágenes para conjuntos de datos | Selecciona imágenes locales, las comprime en JPEG con lado máximo ≤1920, las sube a conjuntos de datos con permiso de escritura tras confirmación secundaria y permite explorar imágenes recientes según el contrato actual `preview_url` |
| Asistente de entrenamiento de 6 pasos | Utiliza plantillas/combinaciones reales del servidor y listas blancas de checkpoints; ejecuta validate/quote/preview y crea de forma idempotente un Job en estado `queued` tras la confirmación |
| Control de Jobs | `pause`/`resume`/`retry`/`cancel` son transiciones del plano de control con esquema fijo; la detención en la nube requiere confirmación secundaria y depende de las notificaciones posteriores del proveedor |
| Libro mayor simulado (Mock) | Céntimos enteros, clave de idempotencia, identificador único de libro mayor, deshabilitado por defecto; no representa pagos reales ni recargas de proveedores |
| Inferencia en la nube con cámara | El usuario selecciona el proyecto y el modelo ONNX dentro del proyecto; vista previa trasera; JPEG con lado máximo ≤640; 5/2/1/0.5 FPS con contrapresión de una sola solicitud en vuelo y limitación por congestión; ONNX Runtime real con alcance de propietario (`owner-scoped`); superposición de cuadros delimitadores |
| Capa de red segura | Gestión centralizada de Bearer/envoltura/estado/errores/tiempos de espera/cancelación; limpia la sesión ante 401; exige HTTPS en compilaciones que no sean DEBUG |
| Privacidad y eliminación de cuenta | Muestra la Política de privacidad y el Acuerdo de usuario locales en el primer inicio; no lee tokens, no realiza llamadas de red ni solicita acceso a la cámara antes del consentimiento; permite revocar el consentimiento (borrando credenciales y resúmenes locales) y enviar solicitudes auditables de eliminación de cuenta y datos |

La opción «Iniciar prueba» está actualmente deshabilitada porque el backend de WAVE todavía no proporciona un contrato auditable para crear/ejecutar trabajos de prueba (`test-job`). Un Job de entrenamiento en estado `queued` solo significa que está en cola; la ejecución real sigue dependiendo de la capa de Training Agent / Provider.

## Interfaz y compilación de demostración

La interfaz utiliza un sistema de diseño unificado en `entry/src/main/ets/theme/WaveTheme.ets` (paleta principal derivada del degradado morado del logotipo de WAVE). Para grabar videos de demostración de funciones, compile con `-p buildMode=demo`: las solicitudes de red son respondidas por una nube de demostración integrada con una interfaz idéntica a la compilación de producción; está deshabilitada tanto en compilaciones `release` como `debug`. Consulte [Compilación de demostración y guion de grabación](docs/demo-recording.md) para más detalles.

## Compilación rápida

Requisitos previos: DevEco Studio 6.1 y HarmonyOS API 24 SDK. Si DevEco Studio no está instalado en `E:\DevEco Studio`, configure primero `DEVECO_STUDIO_HOME`.

```powershell
cd D:\GitHub\WAVE\repos\WAVE-app
& 'E:\DevEco Studio\tools\ohpm\bin\ohpm.bat' install --all
.\hvigorw.bat test --mode module -p module=entry@default -p product=default --no-daemon
.\hvigorw.bat assembleHap --mode module -p product=default `
  -p module=entry@default -p buildMode=debug --no-daemon
```

Compilar, instalar y lanzar en el emulador Pura 90 (equivalente a pulsar Run en DevEco):

```powershell
.\scripts\run-on-emulator.ps1
```

HAP debug sin firmar: `entry\build\default\outputs\default\entry-default-unsigned.hap` (una vez configurada la firma, en el mismo directorio se genera `entry-default-signed.hap`).

Durante las pruebas de depuración en Phone, la dirección de la API en la pantalla de inicio de sesión debe ser una dirección de WAVE-cloud accesible desde el teléfono e incluir `/api/v1`. Las direcciones de bucle local (`loopback`) solo funcionan cuando el backend y el cliente se ejecutan en el mismo dispositivo. Las compilaciones `release` ocultan las direcciones de API personalizadas, las escrituras Mock y los diagnósticos internos, conectándose por defecto a `https://wave-acvp-cloud.site/api/v1`; defina `WAVE_RELEASE_API_BASE_URL` para sobrescribirla. `entry/hvigorfile.ts` valida e inyecta la dirección en tiempo de compilación tanto en el IDE como en la línea de comandos; no escriba marcadores `@param:` directamente en `buildProfileFields`.

## Preparación para publicación en AppGallery

Este repositorio nunca almacena certificados de publicación, perfiles, contraseñas, cuentas de revisión ni credenciales de AGC. Las comprobaciones de código pueden ejecutarse directamente:

```powershell
./scripts/release/check-repository-static.ps1
./scripts/release/run-code-linter.ps1
```

Tras configurar el backend HTTPS de producción verificado por el editor y la configuración local de firma de DevEco (`Signing Config`), ejecute `scripts/release/build-release.ps1 -AssembleApp` para compilar y verificar el paquete APP firmado. No considere el paquete listo para revisión hasta que se hayan completado la firma, las pruebas en dispositivo físico, el backend HTTPS público, los trámites legales/de cualificación y los pasos manuales en AGC.

## Documentación

- [Auditoría de API](docs/mobile-api-audit.md)
- [Arquitectura](docs/mobile-architecture.md)
- [Guía de desarrollo](docs/mobile-development.md)
- [Compilación de demostración y guion de grabación](docs/demo-recording.md)
- [Evidencia de pruebas](docs/mobile-testing.md)
- [Limitaciones conocidas](docs/mobile-known-limitations.md)
- [Guía de publicación en AppGallery](../../release/appgallery-release-guide.md)
- [Orden estricto de acciones manuales](../../release/manual-actions.md)
- [Bloqueadores de publicación](../../release/release-blockers.md)
- [Borrador de Política de privacidad (zh-CN)](../../legal/privacy-policy-zh-CN.md)
- [Borrador de Acuerdo de usuario (zh-CN)](../../legal/user-agreement-zh-CN.md)
- [Borrador de Guía de eliminación de datos (zh-CN)](../../legal/data-deletion-guide-zh-CN.md)

## Notas de migración

La aplicación principal se migró a este repositorio desde `mobile/harmony` en el monorrepositorio de WAVE-cloud; se conservan el historial de commits del prototipo original WAVE Camera y la vista previa web `prototype/web-preview`. El flujo de exploración y carga de imágenes de conjuntos de datos se ha reimplementado bajo la sesión en Asset Store, la capa de red centralizada y los límites HTTPS del cliente de producción.

El HAP actual no está firmado y no cuenta con evidencia completa de aceptación en Phone físico ni emulador. Que la compilación sea exitosa no demuestra el comportamiento de Camera Surface, los permisos en tiempo de ejecución, la instalación firmada, las redes móviles reales ni el entrenamiento real en la nube.
