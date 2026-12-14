# Limitaciones conocidas y límites de veracidad del MVP de HarmonyOS Phone

[English](../../../mobile-known-limitations.md) · [简体中文](../../zh-CN/docs/mobile-known-limitations.md) · [繁體中文](../../zh-TW/docs/mobile-known-limitations.md) · [日本語](../../ja/docs/mobile-known-limitations.md) · [Français](../../fr/docs/mobile-known-limitations.md) · **Español**

> Fecha de estado: 2026-08-03. Este documento distingue entre capacidades verificadas, implementadas (pendientes de aceptación en dispositivo), simuladas (Mock), solo de contrato y bloqueadas por la capa de ejecución.

## Estado de entrega

| Capacidad | Estado | Límite exacto |
|---|---|---|
| Proyecto Phone en ArkTS/ArkUI | Compilado y verificado | Supera la compilación estricta de API 24 y el empaquetado de HAP debug sin firmar |
| Inicio de sesión, recuperación de sesión y consola de 4 pestañas | Implementado, pendiente de aceptación en dispositivo | Invoca APIs reales de WAVE; sin evidencia de cuenta/firma/instalación en dispositivo en esta ejecución |
| Proyectos, conjuntos de datos, modelos, versiones, actividad y detalles de Job | Implementado, pendiente de aceptación en dispositivo | Lee recursos propiedad del servidor; la lista de proyectos sigue siendo solo de nivel raíz |
| Recolección de imagen individual para conjuntos de datos | Implementado, pendiente de aceptación en dispositivo | Selección con `PhotoViewPicker`, conversión JPEG acotada, escrituras de propietario/colaborador y exploración de imágenes recientes; no demuestra captura con Camera Kit |
| Asistente de entrenamiento de 6 pasos | Implementado (plano de control) | Validate/quote/preview reales y creación idempotente de Job en estado `queued`; no implica que el entrenamiento se haya ejecutado |
| Entrenamiento real | Bloqueado por la capa de ejecución de WAVE | Los Jobs en estado `queued` siguen requiriendo un Training Agent autenticado y el envío/notificación real de un proveedor |
| Creación de trabajos de prueba (`test-job`) | No implementado, bloqueado por la capa de ejecución de WAVE | El backend carece de un contrato auditable de creación/ejecución de `test-job`; botón deshabilitado con explicación |
| Saldo Mock y recarga simulada | Mock | Escribe únicamente en el libro mayor de pruebas de la plataforma; no representa pagos reales, activos retirables ni billeteras de proveedores |
| Captura de fotogramas con Camera Kit e inferencia ONNX real | Implementado, pendiente de aceptación en dispositivo | El servidor ejecuta ONNX Runtime CPU real con alcance de propietario; no avala hardware telefónico específico ni precisión de modelos |
| Renderizado de cuadros delimitadores | Implementado y probado unitariamente | Las funciones puras de cover/contain, recorte/escala, espejo y rotación pasan 6/6; la geometría física de Surface no está verificada |
| Clasificación / segmentación / seguimiento | Solo contratos estructurados | Tipos estrictos reservados para Top-K, máscaras poligonales/RLE e ID/tiempo de seguimiento; renderizado visual completo no implementado |
| Puerta de privacidad en el primer inicio y revocación | Implementado, compilado y probado unitariamente; pendiente de aceptación en dispositivo | Sin recuperación de sesión, llamadas de red ni solicitudes de cámara antes del consentimiento; la revocación detiene solicitudes y borra tokens, resúmenes y registro de consentimiento |
| Solicitud de eliminación de cuenta y datos | Implementado (API + UI del cliente) | Genera un ID de solicitud consultable para revisión manual; no implica que el almacenamiento de objetos, copias de seguridad o registros legalmente retenidos se hayan eliminado |

## Compilación y dispositivos

- El artefacto de compilación es `entry-default-unsigned.hap`; el repositorio no contiene `signingConfig`, claves privadas de certificados ni contraseñas.
- No hubo un HarmonyOS Phone físico/emulador, materiales de firma válidos ni cuenta real disponibles en el entorno de escritorio durante esa ejecución, por lo que no existe evidencia de instalación de HAP firmado, inicio, diálogos de permisos ni comportamiento frente a cierres entre primer y segundo plano.
- Camera Preview Surface, la contención de cámara/interrupciones del sistema, los cambios de orientación y los distintos tamaños de pantalla de Phone aún requieren verificación en dispositivos físicos.
- El wrapper recurre localmente a `E:\DevEco Studio`; otras máquinas deben configurar `DEVECO_STUDIO_HOME`.

## Sesiones, red y modo sin conexión

- El backend emite únicamente tokens de acceso, sin refresh token, API de renovación ni endpoint de revocación en el servidor. Un 401 real borra las credenciales en Asset Store y regresa al inicio de sesión.
- Las compilaciones `debug` permiten alternar entre endpoints HTTP/HTTPS accesibles desde el teléfono; las compilaciones `release` fijan la URL pública HTTPS `/api/v1` inyectada en compilación y ocultan el selector de dirección. El dominio de producción, los certificados de publicación y la puerta de enlace pública siguen siendo requisitos externos previos.
- La Política de privacidad, el Acuerdo de usuario y la Guía de eliminación se redactaron para el editor individual `mratgnothing`, un equipo no constituido de 8 personas, un número de teléfono público y una dirección de contacto/registro en Nanjing, pero todavía faltan la lista de subencargados de producción, el correo público y las URLs públicas reales; aún no están listos para el envío final a tienda.
- Preferences almacena en caché únicamente resúmenes de usuario, espacio de trabajo, proyecto y Job; nunca guarda tokens, contraseñas, fotogramas sin procesar, registros completos, hiperparámetros ni historial de métricas.
- El modo sin conexión permite leer resúmenes en caché, deshabilita todas las operaciones de escritura, muestra las marcas de tiempo de la caché y admite reintento manual. No constituye entrenamiento sin conexión ni inferencia en el dispositivo.
- No se encontró un cliente Socket.IO en ArkTS verificado en API 24; los Jobs emplean sondeo REST en primer plano cada 5 segundos y detienen el sondeo en segundo plano.

## Proyectos, Jobs y ejecución

- La API de proyectos del espacio de trabajo devuelve solo proyectos de nivel raíz; los proyectos dentro de carpetas anidadas no se agregan recursivamente en el MVP.
- El cliente móvil permite subir imágenes individuales a conjuntos de datos con permiso de escritura; no ofrece cargas masivas de datos/modelos, anotación, Workflow Canvas ni edición de arquitectura de modelos.
- `pause`/`resume`/`retry`/`cancel` son transiciones de estado del plano de control con esquema fijo marcadas con `control_plane_only=true`; no prueban que un proceso de entrenamiento subyacente se haya pausado o reanudado.
- La detención en la nube se reenvía a través del adaptador del proveedor con confirmación secundaria en la interfaz; la terminación real debe confirmarse mediante actualizaciones posteriores de estado del proveedor o del Job.
- Los registros del Job devuelven solo una cola acotada reciente, y tanto el historial de métricas como los registros se limitan en el servidor a las últimas 100 entradas; el teléfono no almacena historiales completos en caché.

## Facturación y proveedores

- `COMPUTE_MOCK_GRANT_ENABLED` tiene el valor `false` por defecto. Incluso cuando está habilitado, los montos están restringidos a céntimos enteros acotados auditados mediante claves de idempotencia con alcance de propietario e identificadores únicos de `BillingLedger`.
- El `mock_price` de SKU, el inventario, las cotizaciones, la disponibilidad de proveedores, las vistas previas, las comprobaciones previas (`preflight`) y las simulaciones nunca garantizan disponibilidad real, precios reales ni recursos creados en la nube.
- Las canalizaciones reales existentes en el backend para AutoDL/ModelArts no significan que un trabajo real haya tenido éxito automáticamente solo por existir la interfaz móvil. PAI todavía no cuenta con evidencia de aceptación con cuenta real.
- Las compilaciones `release` ocultan los controles de escritura de recarga Mock y los diagnósticos internos de Provider/Training Agent; el código Mock/simulación se conserva únicamente para depuración y pruebas controladas del servidor y no representa capacidad de pago.

## Inferencia

- El cliente captura fotogramas a una frecuencia configurable de 5/2/1/0.5 FPS (por defecto 2 FPS), recomprimiendo mediante Image Kit a JPEG con lado máximo ≤640 y calidad 72; no se producen cargas concurrentes mientras haya una solicitud en vuelo.
- Bajo congestión de RTT, el intervalo se reduce de forma adaptativa hasta un mínimo de 2 segundos; esto no es transmisión de video ni inferencia sin conexión en el dispositivo.
- El servidor acepta archivos JPEG/PNG/WebP no vacíos de hasta 20 MB; los errores de decodificación o entradas/salidas ONNX incompatibles devuelven errores reales y el cliente nunca sintetiza predicciones fijas.
- El ID de solicitud, la versión del modelo, la latencia de ONNX y la latencia total del servidor son mediciones reales. Nunca se fabrican desgloses de preprocesamiento ni posprocesamiento que no se midan de forma independiente.
