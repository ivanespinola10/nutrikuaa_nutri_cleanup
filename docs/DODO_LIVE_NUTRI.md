# Nutrikuaa Nutri Premium · Preparación LIVE

Producto confirmado en el panel LIVE por Iván el 27 de diciembre de 2026.
- ID: `pdt_0NuzyzqOzYLoq6nOs3HEt`
- Precio base: USD 39,90, pago único.
- Licencia automática por correo, sin vencimiento, tres activaciones.
- Los duplicados quedaron archivados según el titular.
- Enlace verificado en el checkout público: https://checkout.dodopayments.com/buy/pdt_0NuzyzqOzYLoq6nOs3HEt?quantity=1

## Estado

El cliente y servidor solo aceptan este producto en LIVE. El producto/clave pública QA son independientes. El archivo `config/dodo_live_pending.json` contiene los parámetros públicos y mantiene los cobros bloqueados. La clave pública de producción aún debe generarse. El checkout LIVE fue abierto el 27/12/2026: mostró Nutrikuaa Nutri Premium, la licencia incluida y el importe USD 39,90 (IVA USD 0,00 en esa sesión). No se envió ningún pago. La aprobación y la emisión posterior de una licencia real siguen por comprobar. No publicar todavía el enlace de compra.

## Preparación pendiente

En el proyecto Firebase `nutrikuaa-nutri`, comprobar si existen las versiones de los secretos `NUTRI_LICENSE_SIGNING_PRIVATE_KEY_PEM` y `NUTRI_LICENSE_HASH_SECRET`. Si existen, preservar las claves y recuperar la clave pública correspondiente por una vía segura. Para una primera instalación, generar un par Ed25519 independiente y un secreto aleatorio de 32 bytes en el equipo autorizado, conservarlos de forma segura y usar Firebase Secret Manager. No copiar las claves QA, no incluir secretos en Git ni compartirlos en chat. Las operaciones de licencia usan la API de licencias con la propia clave del comprador; esta integración no requiere copiar el API token de Pro.

Para comprobar el proyecto desde el equipo autorizado, ejecutar `npx -y firebase-tools@latest functions:list --project nutrikuaa-nutri`. Comprobar la existencia de los dos secretos por sus metadatos en Firebase Secret Manager (no usar el comando de acceso al valor). Para una instalación que nunca tuvo secretos LIVE, `node tools/prepare_dodo_live.cjs --init` prepara claves locales y los parámetros bloqueados. Si ya existen secretos LIVE, conservarlos; no regenerarlos ni ejecutar --init para sustituirlos. El script no contacta servicios ni despliega nada.

En `functions/.env.nutrikuaa-nutri` configurar el ID LIVE, `NUTRI_DODO_ENVIRONMENT=live`, `NUTRI_ALLOW_LIVE_DODO=false` inicialmente y los orígenes exactos `https://nutri.nutrikuaa.com,https://nutrikuaa-nutri.web.app`. Desplegar reglas y función selectivamente solo en el proyecto Nutri. Antes de habilitar LIVE, completar la aceptación clínica descrita en RELEASE_READINESS_1.0.md, verificar el catálogo empaquetado y los respaldos; validar la función, la experiencia de activación y la disponibilidad comercial. Cambiar los flags solo para el release aprobado. No alterar Pro ni su proyecto Firebase.

La publicación y habilitación de cobros siguen pendientes.
