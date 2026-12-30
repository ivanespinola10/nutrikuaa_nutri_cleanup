import '../config/app_build_info.dart';
class CommercialPolicy {
  CommercialPolicy._();

  static const version = NutriBuildInfo.isProduction
      ? 'commercial-1.0.0-v1' : 'commercial-2026-12-rc4';
  static const _vaultNotice = NutriBuildInfo.isProduction
      ? 'La base privada se cifra con tu contraseña local. Conservá un respaldo cifrado independiente y verificá que puedas restaurarlo.'
      : 'Esta versión candidata solo admite datos ficticios.';
  static const _purchaseNotice = NutriBuildInfo.isProduction
      ? 'Comprá desde https://nutri.nutrikuaa.com y conservá tu clave en un lugar seguro.'
      : 'La demo de prueba no admite compras.';
  static const title = 'Privacidad y condiciones de uso';

  static const privacy = '''Nutrikuaa Nutri — privacidad local

Nutrikuaa Nutri está diseñado para trabajar principalmente en el dispositivo del profesional. Los datos de pacientes, evaluaciones, objetivos, alimentos propios, recetas y planes se almacenan localmente. La versión web no utiliza Firebase para almacenar ni sincronizar expedientes clínicos.

El profesional es responsable de controlar el acceso a su equipo, mantener el sistema operativo y el navegador protegidos, realizar copias de seguridad cifradas y gestionar los archivos PDF o backups que decida compartir o exportar. Los nuevos backups exportados desde la aplicación se cifran con contraseña. $_vaultNotice La contraseña local y la de respaldo no se envían a Nutrikuaa y no pueden recuperarse. El catálogo público USDA no contiene datos clínicos y no necesita cifrado.

El navegador puede negar la persistencia del almacenamiento. Borrar datos del sitio, cambiar de perfil o dispositivo, o perder la contraseña puede impedir recuperar los expedientes; conserva copias cifradas externas. Cierra la aplicación cuando termines de trabajar. El cifrado no protege contra un equipo comprometido ni contra el acceso a una sesión ya desbloqueada. Las bases locales de versiones anteriores pueden permanecer sin cifrar; no se migran ni eliminan automáticamente.

El usuario puede archivar un paciente o eliminar definitivamente su expediente local desde la aplicación. La eliminación definitiva borra del dispositivo la ficha, mediciones, objetivos, observaciones, consultas y planes vinculados. No elimina copias previamente exportadas, backups externos ni documentos que el profesional haya compartido.

Para comprar o activar Premium se requiere conexión. Dodo Payments procesa la compra y los datos necesarios para emitir y gestionar la licencia. El servicio de licencias de Nutrikuaa recibe la clave y un identificador aleatorio de instalación; conserva identificadores comerciales, un hash con clave secreta y el permiso firmado. No se envían expedientes ni planes al servicio de licencias. Para consultas de privacidad o soporte: soporte@nutrikuaa.com. No envíes datos clínicos por correo.

La base USDA y el catálogo regional se distribuyen como referencias. Verificá la fuente y las unidades antes de usar un alimento. Un dato ausente no equivale a cero. Las bases importadas por el profesional permanecen en su biblioteca local y el profesional declara tener derecho a utilizarlas.

Esta política describe el funcionamiento técnico del producto y no sustituye las obligaciones legales, profesionales o de conservación documental aplicables en cada país.''';

  static const terms = '''Condiciones de uso

Nutrikuaa Nutri es una herramienta de apoyo para profesionales de nutrición. Los cálculos, planes sugeridos, Nutri IA, alertas y documentos requieren revisión profesional antes de utilizarse o entregarse a un paciente. La aplicación no diagnostica ni sustituye el juicio clínico.

Nutri IA funciona como asistente local y genera borradores a partir de los alimentos disponibles en las bases activas. El validador automático detecta incompatibilidades y desviaciones evidentes, pero no garantiza la idoneidad clínica de un plan.

El profesional es responsable de verificar composición, alérgenos, porciones, marcas, etiquetado y fuentes de los alimentos utilizados, especialmente cuando provienen de bases importadas por el propio usuario.

Licencia y precio

La versión gratuita admite hasta tres pacientes activos y documentos con marca gratuita. Nutrikuaa Nutri Premium 1.0 permite pacientes activos ilimitados y personalizar los PDF. El precio base es USD 39,90 en un pago único, sin renovación automática. Revisá el importe final, los impuestos y la moneda en Dodo Payments antes de pagar. $_purchaseNotice

Entrega y activación

Dodo Payments envía la clave al correo de compra. En la aplicación oficial, abrí Configuración, elegí Activar Premium e ingresá la clave. La licencia de Nutri 1.0 no vence y admite hasta tres activaciones. Cada perfil de navegador puede utilizar una. Para cambiar de dispositivo, guardá un respaldo cifrado y desactivá la instalación anterior desde Configuración antes de borrar sus datos. Si ya no tenés acceso, contactá a soporte.

Se requiere conexión para comprar, activar, validar o liberar una instalación. Después de activar, el permiso firmado se comprueba localmente. Sin conexión no se detectan revocaciones ni reembolsos. Desactivar una instalación no elimina tus expedientes. La licencia no sincroniza ni recupera los datos locales.

Reembolsos y actualizaciones

Para solicitar una revisión escribí a soporte@nutrikuaa.com con el correo de compra y el número de pedido. No envíes claves, contraseñas, respaldos ni datos de pacientes. La solicitud se revisa según las condiciones de la compra en Dodo Payments y los derechos aplicables. Desinstalar la aplicación o desactivar una instalación no solicita un reembolso.

La licencia corresponde a Nutrikuaa Nutri 1.0. Antes de actualizar, guardá una copia cifrada externa. Si una futura versión tuviera un costo adicional, se informará antes de la compra.''';
}
