# Registro de pruebas de preparación para publicación en HarmonyOS AppGallery

[English](../../../mobile-testing.md) · [简体中文](../../zh-CN/docs/mobile-testing.md) · [繁體中文](../../zh-TW/docs/mobile-testing.md) · [日本語](../../ja/docs/mobile-testing.md) · [Français](../../fr/docs/mobile-testing.md) · **Español**

Para consultar la reproducción más reciente del fallo de revisión de la versión 2.0.0 y la verificación de publicación, consulte [Registro de correcciones 2026-11-19](../../../release/appgallery-fixes-2026-11-19.md). El contenido del 2026-08-03 a continuación es un registro histórico y no puede utilizarse como evidencia de aprobación para la versión actual ni para un paquete con firma de producción.

## Verificación de seguimiento del editor individual (2026-08-03)

- Rama aislada: `codex/appgallery-personal-release`
- Línea base tras fusión: `origin/master@9f864c3`
- Nombre de paquete (Bundle Name): `com.wavecloud.mobile`
- Versión: `1.0.0 (1000000)`
- Nuevo HAP debug sin firmar: 829,179 bytes
- SHA-256: `03E1749781E9CE007DCE1E1D29544F461164835A1DE6AF050AC389ADFEEDA383`
- Dispositivo: emulador HarmonyOS 6.1.0.126(SP1DEVC00E120R4P11) Phone, x86_64

La compilación final se instaló sobre los datos existentes mediante `hdc install -r` sin borrar los datos de la aplicación. El arranque en frío se detuvo en la pantalla de consentimiento de privacidad `2026-08-03-v3`, y la sesión de inicio anterior no se restauró antes del consentimiento; tanto la Política de privacidad como el Acuerdo de usuario se abrieron correctamente desde la pantalla, mostrando al responsable del tratamiento de información personal `mratgnothing`, el teléfono de contacto y la dirección de contacto/registro en Nanjing sin ningún marcador de posición sin rellenar. El permiso `CAMERA` permaneció en `-1`, demostrando que la pantalla de primer inicio no activó la autorización de la cámara.

Solo después de pulsar «Aceptar y continuar» la aplicación restauró la sesión de inicio existente e ingresó a la consola móvil; tras otra detención forzada y arranque en frío, tanto el estado de consentimiento v3 como la sesión existente se restauraron con normalidad. La pestaña Proyectos cargó el espacio de trabajo actual y 1 proyecto de nivel raíz sin errores. Al entrar en la pantalla de Cámara se mostró primero el aviso de uso de carga con `CAMERA` aún en `-1`; solo tras pulsar «Entender y solicitar permiso de cámara» apareció el cuadro de diálogo del sistema operativo. Al seleccionar «Denegar» se mostró «Permiso de cámara denegado; las demás funciones de la consola siguen disponibles» junto con un acceso de reintento tras actualizar los ajustes del sistema, el permiso permaneció en `-1` y la aplicación no se cerró inesperadamente.

Los registros del proceso registraron únicamente dos entradas de ciclo de vida propias de la aplicación (`EntryAbility created` y `WAVE page loaded`), sin filtración de tokens, contraseñas, imágenes ni cargas útiles completas de la API. Las transiciones entre segundo y primer plano mediante Inicio/reapertura se completaron sin cierres inesperados; las entradas concurrentes de QoS `errno=4` en los registros del sistema procedían de componentes del sistema del emulador y no de fallos de la aplicación.

CodeLinter devolvió `defects=[]` en los 26 archivos ArkTS y en el resumen del proyecto; las comprobaciones de tipos Hypium/ArkTS y la compilación del HAP debug pasaron todas. Las compuertas estrictas de publicación bloquearon como se esperaba, siendo las únicas entradas externas de compilación la `WAVE_RELEASE_API_BASE_URL` real y los materiales privados de firma del usuario.

Los tres documentos legales HTML se renderizaron en Chromium real con un viewport de 390×844. La inspección inicial detectó desbordamiento horizontal causado por el modelo de caja predeterminado; tras cambiar a `border-box`, las tres páginas midieron `clientWidth=390`, `scrollWidth=390` y `bodyWidth=390` sin desbordamiento horizontal.

En esta ejecución no se realizaron captura con cámara concedida, inferencia real de imágenes ni una matriz de dispositivos Phone físicos, y los resultados de depuración sin firmar en emulador no se reclaman como evidencia de publicación en tienda. La aceptación pendiente sigue requiriendo un backend HTTPS de producción accesible, una cuenta de revisión, materiales de firma privados válidos, URLs públicas reales de privacidad/acuerdo y un Phone físico.

---

> Fecha de verificación: 2026-08-03
>
> Rama: `release/appgallery-readiness`
>
> Línea base de WAVE-app: `origin/master`@`da822f9`; línea base de WAVE-cloud: `origin/dev`@`c1db36a`

## Comandos automatizados

```powershell
# Pruebas unitarias de funciones puras de HarmonyOS
cd D:\GitHub\WAVE-app
./scripts/release/check-repository-static.ps1
./scripts/release/run-code-linter.ps1
.\hvigorw.bat test --mode module -p module=entry@default -p product=default --no-daemon

# HAP debug sin firmar
.\hvigorw.bat assembleHap --mode module -p product=default `
  -p module=entry@default -p buildMode=debug --no-daemon

# Regresión completa del backend
cd D:\GitHub\WAVE-cloud
.\.venv\Scripts\python.exe -m pytest backend/tests -q -p no:cacheprovider

# Comprobaciones de sintaxis y parches
.\.venv\Scripts\python.exe -m compileall -q backend/app backend/tests
git diff --check
```

## Resultados verificados

| Alcance | Resultado | Evidencia / cobertura |
|---|---|---|
| Compilación estricta de ArkTS | Aprobado | HarmonyOS 6.1.1 API 24; todas las rutas de Camera/Network/Asset Store/Image Kit compilaron |
| Compilación en modo release | `BLOCKED` | No se proporcionó una `WAVE_RELEASE_API_BASE_URL` real; la prueba negativa del wrapper confirmó el fallo inmediato en lugar de fingir aprobación con un dominio de ejemplo |
| Hypium | 12/12 aprobadas | OverlayMapper 6, DatasetCollectionService 3, versión de política de privacidad 1, limpieza de sesión en memoria 1, redacción de errores sensibles 1 |
| Huawei CodeLinter | Aprobado | Los 26 archivos en `entry/src/main/ets` y el resumen del proyecto devolvieron `defects=[]` |
| Compuerta estática de publicación | `CODE_ONLY_PASS` | JSON/JSON5 38, Markdown 23; advirtió explícitamente que la URL de producción real y la firma no estaban configuradas |
| Cobertura de OverlayMapper | lines 92.86%, functions 100%, branches 77.78% | `entry/.test/default/outputs/test/reports/inference/index.html`; artefactos de prueba excluidos de Git |
| Regresión completa `pytest` del backend | 596 aprobadas, 2 omitidas | Código de salida 0; 558 advertencias de obsolescencia de dependencias preexistentes; 314.10 s |
| `pytest` de solicitud de eliminación | 3/3 aprobadas | Auth, confirmación fija, crear/consultar/reutilizar/revocar, eliminación instantánea deshabilitada por defecto |
| Pruebas de migración Alembic | 1 aprobada, 2 omitidas | Actualización/existencia de tablas/reversión en SQLite aprobadas; URLs de PostgreSQL/MySQL sin configurar, por lo que se omitieron |
| HAP debug sin firmar | Compilación aprobada | 829,179 bytes; la única advertencia de Hvigor fue la ausencia de `signingConfig` |

HAP final sin firmar:

```text
entry\build\default\outputs\default\entry-default-unsigned.hap
SHA-256 03E1749781E9CE007DCE1E1D29544F461164835A1DE6AF050AC389ADFEEDA383
```

## Lista de verificación de aceptación manual / en dispositivo físico

Los siguientes elementos requieren firma válida, un HarmonyOS Phone físico, un backend de producción accesible, una cuenta de revisión y modelos ONNX propiedad del usuario. Dado que el entorno local no cumplió esas condiciones, ninguno se marca como aprobado:

- Instalación del HAP firmado, inicio, diseño compacto de 4 pestañas, modo oscuro, áreas seguras y comprobación de estabilidad en transiciones entre primer y segundo plano;
- Concesión inicial, denegación y denegación permanente seguida de reactivación de `CAMERA` en los ajustes del sistema en un Phone físico;
- Cámara trasera ocupada por otra aplicación, interrupciones del sistema, recreación de Surface, cambios de orientación y navegación entre pantallas;
- Comunicación LAN/HTTPS entre Phone y WAVE-cloud, 401, tiempos de espera, cancelación, resúmenes sin conexión y reintento manual;
- Selección/cancelación en `PhotoViewPicker`, límite de 20 MB, conversión a JPEG, carga a conjuntos de datos con escritura y URLs de vista previa firmadas;
- Modelo ONNX real propiedad del usuario devolviendo predicciones dependientes del modelo sobre fotogramas JPEG de Cámara con cuadros delimitadores geométricamente alineados con Preview Surface;
- 5/2/1/0.5 FPS, JPEG con lado máximo de 640 px, contrapresión de una sola solicitud en vuelo, limitación por congestión RTT, memoria y comportamiento térmico en distintos Phones;
- Firma de publicación, cadena de certificados HTTPS y aceptación del paquete de publicación.

## Interpretación de la evidencia

El éxito de Hvigor demuestra que el código ArkTS, los recursos, los permisos y la configuración del proyecto actuales se empaquetan correctamente con la cadena de herramientas local de API 24. Hypium demuestra que la lógica local de transformación de coordenadas, validación de URLs, versiones de políticas, limpieza de sesión y redacción de errores pasa las pruebas. CodeLinter confirma cero defectos estáticos. `pytest` demuestra que los permisos del servidor, la validación, la idempotencia, las migraciones y las respuestas compatibles superan la regresión.

Esta evidencia **no** demuestra la instalación firmada, el ciclo de vida de Camera Kit en Phone, las redes móviles reales, el entrenamiento real en la nube, la facturación real de proveedores ni la precisión de un modelo específico. Los Jobs en cola, las cotizaciones, las vistas previas, las comprobaciones de disponibilidad, las simulaciones y los asientos del libro mayor Mock no constituyen evidencia de un ciclo cerrado de ejecución real.
