# Acceso controlado para testers — beta web

Esta beta es para **pacientes ficticios**. El login y la lista de invitados
controlan el uso normal de la interfaz y registran accesos; Hosting continúa
sirviendo los archivos estáticos a cualquiera que conozca la URL. La base
local del navegador no está cifrada. No usar datos de salud reales ni
considerar el login un mecanismo de custodia de expedientes clínicos.

## Configuración inicial (proyecto `nutrikuaa-nutri`)

1. En Firebase Console, entrar al proyecto **nutrikuaa-nutri**. En
   Authentication → Sign-in method, habilitar **Email/Password** y **Google**.
   El tester puede registrarse por sí mismo; el registro no concede acceso
   hasta que Nutrikuaa apruebe la solicitud.
2. Authentication → Settings → Authorized domains: verificar
   `nutrikuaa-nutri.web.app` y `localhost` para Chrome local. Si se usa otro
   dominio, añadirlo. En Authentication → Templates, personalizar las plantillas
   de **verificación de correo** y **restablecimiento de contraseña** con la
   marca y contacto de Nutrikuaa.
3. Crear Cloud Firestore en modo producción. En el proyecto correcto, desplegar
   `firestore.rules` antes de enviar invitaciones:

   ```powershell
   firebase deploy --only firestore:rules --project nutrikuaa-nutri
   ```

   Esto sustituye las reglas Firestore del proyecto **nutrikuaa-nutri**. Revisar
   primero si el proyecto ya tiene otras colecciones que deban conservar acceso.
4. Configuración del proyecto → Tus apps: registrar una **app web** en ese
   proyecto, sin activar Analytics. Copiar `apiKey`, `appId` y
   `messagingSenderId` a un archivo local llamado `tester_firebase.local.json`
   a partir de `tester_firebase.example.json`. Cambiar el correo de contacto
   por uno **real y atendido**. No publicar un aviso con un contacto ficticio.
   La configuración web de Firebase no es una contraseña; no agregar cuentas
   administrativas o claves de servicio al repositorio.
5. Enviar al nutricionista únicamente la URL de la beta. El tester elige
   **Continuar con Google** o **correo y contraseña**. Si usa correo, Firebase
   crea la cuenta y envía automáticamente el correo de verificación. Tras
   verificar, la app crea `testers/{uid}` con `approved=false`, correo,
   proveedor y fecha de solicitud.
6. Firestore → `testers`: revisar la solicitud y cambiar únicamente
   `approved` de `false` a `true` para aceptar al tester. No es necesario
   crear usuarios, copiar UID ni entregar contraseñas manualmente. Para revocar,
   volver a `approved=false` o deshabilitar la cuenta en Authentication.
7. Comprobar con un tester aprobado y otro pendiente/no aprobado. El segundo
   podrá autenticarse y verificar su correo, pero permanecerá en la pantalla
   **Solicitud registrada** y no podrá abrir la base local de pacientes.

## VS Code / Chrome

```powershell
git fetch origin
git switch --track origin/feature/public-beta-freemium
Copy-Item tester_firebase.example.json tester_firebase.local.json
# Rellenar tester_firebase.local.json con los valores del proyecto y el correo.
flutter pub get
dart run tools/setup_sqlite_web.dart
flutter run -d chrome --web-port 8080 --dart-define-from-file=tester_firebase.local.json
```

Si la rama ya existe localmente, usar `git switch feature/public-beta-freemium`
y `git pull --ff-only`. Para compilar, usar el mismo parámetro:

```powershell
flutter build web --release --dart-define-from-file=tester_firebase.local.json
```

Con la configuración lista y tras aprobar el resultado en Chrome, usar el
script de despliegue protegido desde la rama `feature/public-beta-freemium`:

```powershell
.\scripts\deploy_beta.ps1
```

El script exige un repositorio limpio, valida `tester_firebase.local.json`,
ejecuta analyze/tests, prepara SQLite Web, compila con los valores locales y
despliega `firestore:rules` y `hosting:nutri` al proyecto
`nutrikuaa-nutri`. Usa la sesión activa de Firebase CLI; no almacena
credenciales ni claves administrativas en GitHub.

Para repetir únicamente el build y despliegue después de un QA ya aprobado:

```powershell
.\scripts\deploy_beta.ps1 -SkipTests
```

El despliegue reemplaza la web publicada. No ejecutarlo hasta decidir abrir la
beta. El código en GitHub no cambia la web por sí solo.

## Lista y revocación

- Authentication → Users: listado de cuentas y proveedores. Firestore →
  `testers`: correo verificado, proveedor, fecha de solicitud y estado
  `approved`. `tester_consents/{uid}/versions/beta-2026-11-30-v2`: fecha
  de aceptación. `tester_activity/{uid}`: última entrada completada.
- Para revocar, poner `approved = false`; la sesión con conexión activa deja
  de mostrar el programa. También se puede deshabilitar la cuenta en Auth.
  Una pestaña desconectada o archivos locales del dispositivo no pueden
  borrarse remotamente con este diseño.
- El registro indica quién aceptó y abrió la app. No registra tareas, tiempo
  de uso, pacientes, PDF ni feedback; recoger sugerencias por otro canal.
- Usar **un perfil de Chrome distinto por tester**. La app bloquea una cuenta
  diferente en el mismo perfil tras un primer acceso, pues la base local tiene
  un nombre compartido y no se elimina al cerrar sesión.
- El profesional puede borrar sus registros locales en Chrome y las copias
  exportadas por separado. Para solicitudes de eliminación de cuenta y
  registros de acceso, atender el correo indicado en la invitación.

## Política y límites

El texto visible en `TesterAccessPolicy` es una versión de trabajo de las
condiciones de una beta. Actualizar versión, texto y reglas si cambia el
tratamiento; cada tester volverá a aceptar. Revisarlo jurídicamente según los
mercados antes de cargar datos reales o vender licencias. Inventariar tráfico,
cookies y almacenamiento de la versión desplegada antes de hacer afirmaciones
absolutas. El login de testers es separado de la futura activación de una
licencia de compra única con Lemon Squeezy.
