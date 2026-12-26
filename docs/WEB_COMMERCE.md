# Web, compra única y licenciamiento

**Estado:** arquitectura de lanzamiento en desarrollo. Los pagos reales siguen
bloqueados hasta completar QA y la aprobación comercial.

## Oferta V1

- Acceso gratuito inmediato, sin registro obligatorio.
- Hasta tres pacientes activos en la versión gratuita.
- Premium inicial: USD 39,90, pago único.
- Sin suscripción ni publicidad.
- Licencia sin vencimiento, con hasta tres activaciones.
- Uso offline después de una activación válida.
- Los datos de pacientes no se almacenan en Dodo Payments, Firebase ni en el
  servicio de licencias.

## Flujo de compra

1. El profesional prueba Nutrikuaa Nutri sin crear una cuenta.
2. Pulsa **Comprar Premium — USD 39,90**.
3. La app abre el checkout oficial de Dodo Payments.
4. Dodo procesa el pago y entrega la clave de licencia.
5. El profesional introduce la clave en Nutrikuaa Nutri.
6. El servicio de licencias valida la activación y el producto.
7. Nutrikuaa guarda una autorización verificable para habilitar Premium offline.

La redirección del checkout nunca se considera prueba suficiente de pago. Una
licencia de otro producto Nutrikuaa debe rechazarse y, si una activación fue
consumida durante esa comprobación, debe liberarse.

## Separación de responsabilidades

La app no contiene claves privadas de Dodo ni claves privadas de firma. El
cliente de licencias se mantiene separado de las reglas Free/Premium para poder
cambiar de proveedor sin reescribir el producto.

La configuración actual se suministra por build:

- `NUTRI_DODO_PRODUCT_ID`
- `NUTRI_DODO_CHECKOUT_URL`
- `NUTRI_LICENSE_SERVICE_URL`
- `NUTRI_LICENSE_PUBLIC_KEY_BASE64`
- `NUTRI_DODO_ENVIRONMENT` (por defecto `test`)
- `NUTRI_ALLOW_LIVE_DODO` (por defecto `false`)

El modo live debe permanecer bloqueado hasta la autorización comercial.

## Offline y seguridad

Una respuesta de activación de Dodo no se tratará por sí sola como una
autorización offline. La autorización persistida debe ser resistente a
modificaciones y verificable localmente. Para Web, donde el almacenamiento del
navegador es manipulable por el propio cliente, se prioriza un permiso firmado
por un servicio serverless mínimo y verificable con una clave pública incluida
en la aplicación.

La compra única no implica conexión permanente. Una falla temporal de red no
debe convertir automáticamente una licencia válida en Free. Revocaciones,
reembolsos y cambios de dispositivo requieren una política explícita que
reconozca las limitaciones del funcionamiento offline.

## Distribución y privacidad

La versión web usa almacenamiento local por origen. Los datos guardados en un
dominio anterior no aparecen automáticamente en otro dominio; la transición se
hace mediante exportación e importación de respaldo.

Los backups cifrados, la restauración y la recuperación de licencia forman
parte de los criterios de salida. La plataforma comercial 1.0 será Web/PWA (Chrome y Edge). La distribución nativa Windows queda fuera del alcance. El cifrado de SQLite activo es una puerta obligatoria antes de expedientes reales; la persistencia del navegador no sustituye el cifrado ni el backup.

## Puertas de salida

- CI verde: analyze, tests y build web release.
- Acceso gratuito sin cuenta y onboarding local versionado.
- Límite Free de tres pacientes activos sin borrar datos existentes.
- PDF gratuito identificado y personalización reservada a Premium.
- Activación, validación, desactivación y producto incorrecto probados.
- Autorización Premium offline verificable.
- Separación estricta entre test y live.
- Backup/restore cifrado probado en instalación limpia.
- Revisión de almacenamiento local, CSP y tráfico de red.
- Dodo Test Mode E2E antes de cualquier pago real.

## Build RC web

Ejecutar `dart run tools/setup_sqlite_web.dart`, `flutter build web --release --pwa-strategy=none --no-web-resources-cdn` y `python3 tools/build_web_pwa.py`. El worker propio precarga exclusivamente recursos públicos del build y verifica SHA-256; las peticiones de licencia y los datos privados no se cachean. No activar live. La instalación requiere una primera carga online completa y suficiente espacio. Cerrar todas las pestañas para activar una nueva versión. El navegador puede negar la persistencia o perder sus datos si se borra el sitio: mantener copias cifradas externas. La política CSP se prueba primero en modo Report-Only; no implica que la protección esté cerrada.

## Transición desde la beta a la base cifrada

Antes de actualizar el sitio beta, exportar un respaldo cifrado desde la versión anterior y verificar que su contraseña y restauración funcionen. La versión candidata usa una ruta privada nueva; no sobrescribe ni borra la base anterior. Tras desbloquear la nueva base, restaurar el respaldo y comparar pacientes, recetas, planes, perfil, PDF y configuraciones. No limpiar los datos del sitio para liberar la base antigua: eso también podría eliminar la nueva base y la autorización local. La eliminación selectiva de datos legados y la validación de recuperación son pendientes de aceptación. Mantener la beta y la versión candidata separadas hasta que se cierre la migración. Los expedientes reales están prohibidos durante RC.
