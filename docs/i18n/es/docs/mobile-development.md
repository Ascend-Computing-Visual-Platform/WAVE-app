# Guía de desarrollo del MVP de HarmonyOS Phone

[English](../../../mobile-development.md) · [简体中文](../../zh-CN/docs/mobile-development.md) · [繁體中文](../../zh-TW/docs/mobile-development.md) · [日本語](../../ja/docs/mobile-development.md) · [Français](../../fr/docs/mobile-development.md) · **Español**

## Línea base del entorno

| Herramienta | Versión / ruta auditada |
|---|---|
| DevEco Studio | `243.24978.46.36.611300`, `E:\DevEco Studio` |
| HarmonyOS SDK | `6.1.1.125`, API 24 |
| OHPM | `6.1.2.285` |
| Hvigor / plugin | `6.24.4` |
| Node / JBR | Integrados en DevEco Studio, JBR 21 |

El proyecto utiliza ArkTS, ArkUI, Stage/UIAbility, Navigation, Camera Kit, Asset Store Kit, Network Kit, Image Kit, OHPM y Hvigor Wrapper. El SDK objetivo es `6.1.1(24)`, el SDK compatible es `6.0.0(20)`, el tipo de dispositivo es únicamente `phone` y el nombre del paquete (`bundle name`) es `com.wavecloud.mobile`. La estructura y la configuración del proyecto siguen la plantilla local DevEco Empty Ability y las definiciones `d.ts` de API 24.

## Apertura y compilación

En DevEco Studio, seleccione **Open** y abra:

```text
D:\GitHub\WAVE\repos\WAVE-app
```

> No abra el proyecto a través de `D:\GitHub\WAVE-app`. Esa ruta es un NTFS junction; Hvigor 6.x verifica
> `fs.realpathSync.native(moduleDir) === moduleDir`, de modo que resolver el junction a su ruta real provoca
> `00303149 Configuration Error / Path not found`, impide el reconocimiento del módulo y deja vacías las configuraciones Run.

Espere a que se complete la sincronización de OHPM/Hvigor al abrir por primera vez. El mismo flujo puede reproducirse desde la línea de comandos:

```powershell
cd D:\GitHub\WAVE\repos\WAVE-app
& 'E:\DevEco Studio\tools\ohpm\bin\ohpm.bat' install --all
.\hvigorw.bat test --mode module -p module=entry@default -p product=default --no-daemon
.\hvigorw.bat assembleHap --mode module -p product=default `
  -p module=entry@default -p buildMode=debug --no-daemon
```

`hvigorw.bat` lee primero `DEVECO_STUDIO_HOME` y, si no está definido, recurre localmente a `E:\DevEco Studio`, utilizando Node, JBR, SDK y Hvigor integrados en el IDE sin descargar el SDK automáticamente.

Salida de compilación:

```text
mobile\harmony\entry\build\default\outputs\default\entry-default-unsigned.hap
```

## Firma y dispositivos

El repositorio omite `signingConfig` deliberadamente. Para depuración local, combine el contenido de `local-signing.json5` (ignorado por Git) en `build-profile.json5` con `products[].signingConfig` apuntando a `default`; los materiales de firma se encuentran en `D:\Doc\真·学习资料\揭榜挂帅` (`wavecloud_release.p12`, `WAVE Release Profile 2026Release.p7b`, `WAVE Release 2026.cer`). Este conjunto de firma de publicación ha sido verificado para instalarse en el emulador Pura 90 (HarmonyOS 6.1.1 API 24). Restaure el archivo con `git checkout -- build-profile.json5` antes de hacer commit. Nunca suba a Git claves privadas de certificados, contraseñas, perfiles ni archivos personales de firma.

De forma alternativa, utilice **Project Structure / Signing Configs** en DevEco para generar automáticamente una configuración de firma de depuración. En el lado del dispositivo, ejecute `.\scripts\run-on-emulator.ps1` para compilar, instalar y lanzar en un solo paso.

Para la primera aceptación en dispositivo físico, siga la lista de verificación manual en `docs/mobile-testing.md`, prestando especial atención a la denegación/reintento de `CAMERA`, la recreación de Surface, la limpieza entre primer y segundo plano, los resúmenes sin conexión y la cancelación de solicitudes.

## Compilación de demostración

`-p buildMode=demo` genera un paquete de demostración (`DEMO_MODE=true`) para grabar videos de presentación de funciones sin conectarse a un backend. Consulte [Compilación de demostración y guion de grabación](demo-recording.md) para ver los pasos de compilación, instalación y grabación. Conserve la entrada `demo` dentro de `buildModeSet` en el `build-profile.json5` raíz; tenga cuidado de no eliminarla al revertir cambios locales de firma.

## Integración con el backend

El cliente invoca exclusivamente `/api/v1` de WAVE-cloud. El valor predeterminado de depuración se encuentra en `entry/build-profile.json5`, y la pantalla de inicio de sesión en modo `debug` permite cambiar la dirección del servidor. En un teléfono, `127.0.0.1` apunta al propio teléfono, por lo que las pruebas de integración deben usar una IP de red local (LAN) o un dominio HTTPS accesible desde el teléfono conservando `/api/v1`. El inicio de sesión en modo `release` oculta el cambio de dirección y usa por defecto `https://wave-acvp-cloud.site/api/v1`; `entry/hvigorfile.ts` resuelve las sobrescrituras en orden de prioridad: parámetro Hvigor `waveReleaseApiBaseUrl`, variable de entorno `WAVE_RELEASE_API_BASE_URL` y luego el valor predeterminado de `release`. Las sobrescrituras deben usar HTTPS; las URL inválidas fallan antes de compilar.

- Las compilaciones `debug` permiten HTTP en LAN para pruebas locales.
- Las compilaciones `release` usan por defecto `https://wave-acvp-cloud.site/api/v1`; los scripts rechazan dominios de ejemplo, direcciones privadas/internas, URLs que no sean HTTPS o rutas que no terminen en `/api/v1`. En tiempo de ejecución, `ApiClient.requireAllowedTransport()` rechaza además conexiones no HTTPS y sobrescrituras personalizadas de dirección.
- Asegúrese de que el teléfono y el backend puedan comunicarse entre sí, que los cortafuegos/puertas de enlace permitan el puerto de la API y que la cadena de certificados HTTPS sea de confianza.

Antes de ejecutar inferencias, la cuenta actual debe haber subido un archivo `.onnx` ejecutable en WAVE y haberlo asociado al proyecto seleccionado. El cliente lista únicamente los modelos ONNX legibles por el usuario actual en ese proyecto, no incluye modelos de muestra fijos y nunca genera predicciones falsas en caso de fallo.

## Configuración del libro mayor Mock

La recarga simulada está deshabilitada por defecto. Habilítela explícitamente solo en entornos locales de desarrollo o demostración:

```text
COMPUTE_MOCK_GRANT_ENABLED=true
```

Manténgala en `false` en producción. El nuevo `/compute/account/mock-grant` emplea céntimos enteros, claves de idempotencia con alcance de propietario y `BillingLedger`; el antiguo `/compute/account/dev-grant` está protegido por el mismo interruptor. Ninguno se conecta a pasarelas de pago reales ni a billeteras de proveedores.

## Convenciones de seguridad y código

- Defina primero interfaces ArkTS explícitas para las cargas útiles de la API; no introduzca `any`/`unknown` en el código fuente.
- Las páginas nunca deben construir directamente solicitudes HTTP, encabezados Bearer ni URLs concretas de servicios; el manejo de envolturas, estados, errores, tiempos de espera y cancelaciones está centralizado en `ApiClient`.
- Las contraseñas se usan únicamente para la solicitud activa de inicio de sesión y se borran al completarse; los tokens de acceso se almacenan únicamente en Asset Store y en memoria.
- Preferences guarda solo resúmenes depurados; nunca tokens, contraseñas, fotogramas sin procesar, registros completos ni hiperparámetros.
- Las rutas de cámara deben detener temporizadores/solicitudes y liberar `PixelMap`/`ImageSource`/`Packer`/sesión/salida/entrada ante fallos, interrupciones del sistema, ocultación de página o destrucción.
- Los textos sobre Jobs deben distinguir entre estados del plano de control, ejecución real del Training Agent y acciones remotas de proveedores. Los precios Mock, cotizaciones, vistas previas y comprobaciones de disponibilidad nunca deben presentarse como recursos creados.
- Ejecute al menos las pruebas pertinentes de `pytest`, Hypium y `assembleHap` en cada cambio; ejecute la batería completa de regresión del backend antes de cada publicación.
