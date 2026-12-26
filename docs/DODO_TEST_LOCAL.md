# Prueba integral de Dodo TEST (sin despliegue)

Producto TEST: Nutrikuaa Nutri Premium; USD 39,90; tres activaciones; no vence.
El checkout ya fue validado por el propietario. Nunca usar datos clínicos reales.

## Windows

En una copia de trabajo independiente de la rama QA, ejecutar Probar-Dodo-TEST.cmd.
Requiere Node 22, Java 21 para Firestore, Python 3, Flutter >=3.50.3 (Dart >=3.12.2) y
conexión inicial. No instala ni actualiza el SDK ni despliega Firebase. Puede descargar
dependencias y emuladores oficiales. No usa credenciales de Dodo API. Genera un par
Ed25519 y un secreto HMAC locales, ignorados por Git. No compartir functions/.secret.local.
Si Flutter no está disponible, ejecutar solo `node tools/prepare_dodo_qa.cjs`; la clave
PÚBLICA impresa permite preparar un build QA en CI sin transmitir el secreto.

El proyecto demo-nutri-dodo es local: Firestore almacena registros de licencias de prueba
y nada clínico. Puerto web aislado: 18765; Functions 5001; Firestore 8082.
Nunca publicar este build. La app no habilita su checkout o activación QA fuera del
origen local exacto. El servidor de prueba solo escucha loopback.

## Aceptación
1. Abrir Chrome/Edge en http://127.0.0.1:18765/; crear contraseña local de prueba.
2. Configuración > Activar Premium: pegar la licencia TEST del correo, sin compartirla.
3. Comprobar Premium, crear cuatro pacientes ficticios y generar PDF personalizado.
4. Desconectar la red; cerrar y reabrir la app; confirmar que Premium sigue activo.
5. Reconectar: Validar licencia y luego Desactivar instalación; verificar que vuelve a Gratis y conserva datos.
6. Revisar el contador en Dodo. No borrar el directorio .nutri-dodo-qa ni el perfil del navegador:
    perder sus datos puede dejar una activación consumida. Cerrar la prueba normalmente
    para exportar el estado emulado. Si falla la activación de forma incierta, revisar
    instancias en Dodo antes de reintentar.

Las llaves de firma y el producto LIVE serán distintos. No habilitar producción hasta
cerrar la seguridad clínica y la validación comercial E2E. Esta prueba no cubre
la revocación durante desconexión, que solo se detecta al validar en línea.
