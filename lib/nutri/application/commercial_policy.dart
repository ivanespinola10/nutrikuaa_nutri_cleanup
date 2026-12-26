class CommercialPolicy {
  CommercialPolicy._();

  static const version = 'commercial-2026-12-rc3';
  static const title = 'Privacidad y condiciones de uso';

  static const privacy = '''Nutrikuaa Nutri — privacidad local

Nutrikuaa Nutri está diseñado para trabajar principalmente en el dispositivo del profesional. Los datos de pacientes, evaluaciones, objetivos, alimentos propios, recetas y planes se almacenan localmente. La versión web no utiliza Firebase para almacenar ni sincronizar expedientes clínicos.

El profesional es responsable de controlar el acceso a su equipo, mantener el sistema operativo y el navegador protegidos, realizar copias de seguridad cifradas y gestionar los archivos PDF o backups que decida compartir o exportar. Los nuevos backups exportados desde la aplicación se cifran con contraseña. Esta versión candidata incorpora una base privada cifrada y protegida por contraseña local. La integración aún debe superar las pruebas de seguridad: utiliza únicamente datos ficticios hasta la autorización de producción. La contraseña local y la de respaldo no se envían a Nutrikuaa y no pueden recuperarse. El catálogo público USDA no contiene datos clínicos y no necesita cifrado.

El navegador puede negar la persistencia del almacenamiento. Borrar datos del sitio, cambiar de perfil o dispositivo, o perder la contraseña puede impedir recuperar los expedientes; conserva copias cifradas externas. Cierra la aplicación cuando termines de trabajar. El cifrado no protege contra un equipo comprometido ni contra el acceso a una sesión ya desbloqueada. Las bases locales de versiones anteriores pueden permanecer sin cifrar; no se migran ni eliminan automáticamente.

El usuario puede archivar un paciente o eliminar definitivamente su expediente local desde la aplicación. La eliminación definitiva borra del dispositivo la ficha, mediciones, objetivos, observaciones, consultas y planes vinculados. No elimina copias previamente exportadas, backups externos ni documentos que el profesional haya compartido.

Para comprar o activar Premium se requiere conexión. Dodo Payments procesa la compra y los datos necesarios para emitir y gestionar la licencia. El servicio de licencias de Nutrikuaa recibe la clave y un identificador aleatorio de instalación; conserva identificadores comerciales, un hash con clave secreta y el permiso firmado. No se envían expedientes ni planes al servicio de licencias. Para consultas de privacidad o soporte: soporte@nutrikuaa.com. No envíes datos clínicos por correo.

La base oficial USDA se distribuye como catálogo local de referencia. Las bases importadas por el profesional permanecen en su biblioteca local y el profesional declara tener derecho a utilizarlas.

Esta política describe el funcionamiento técnico del producto y no sustituye las obligaciones legales, profesionales o de conservación documental aplicables en cada país.''';

  static const terms = '''Condiciones de uso

Nutrikuaa Nutri es una herramienta de apoyo para profesionales de nutrición. Los cálculos, planes sugeridos, Nutri IA, alertas y documentos requieren revisión profesional antes de utilizarse o entregarse a un paciente. La aplicación no diagnostica ni sustituye el juicio clínico.

Nutri IA funciona como asistente local y genera borradores a partir de los alimentos disponibles en las bases activas. El validador automático detecta incompatibilidades y desviaciones evidentes, pero no garantiza la idoneidad clínica de un plan.

El profesional es responsable de verificar composición, alérgenos, porciones, marcas, etiquetado y fuentes de los alimentos utilizados, especialmente cuando provienen de bases importadas por el propio usuario.

Premium tiene un precio de USD 39,90, pago único, sin vencimiento y hasta tres activaciones. Cada perfil de navegador puede representar una instalación diferente. Requiere conexión para activar, validar o liberar una instalación. Después de activar, el permiso firmado se verifica localmente sin iniciar sesión. La revocación o el reembolso no se detectan mientras el dispositivo permanezca desconectado. Desactivar la licencia no elimina los expedientes. La versión gratuita admite hasta tres pacientes activos y documentos con marca gratuita. Las condiciones de reembolso y actualizaciones deben publicarse antes de habilitar compras reales.''';
}
