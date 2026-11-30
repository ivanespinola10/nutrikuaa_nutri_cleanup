class TesterAccessPolicy {
  static const version = 'beta-2026-11-30-v2';
  static const title = 'Privacidad y condiciones de prueba';

  static const privacy = '''Nutrikuaa Nutri — prueba cerrada

Responsable de la prueba: Nutrikuaa Solutions. Contacto para consultas, acceso, rectificación o eliminación de los datos de la prueba: el correo indicado en esta pantalla.

Para administrar el acceso se utiliza Firebase Authentication y Cloud Firestore. Puedes registrarte con correo y contraseña o acceder con Google. En el registro por correo, Firebase envía un enlace de verificación; también puede enviar correos de recuperación de contraseña. Nutrikuaa no recibe ni almacena tu contraseña.

Después de verificar tu correo, la aplicación crea una solicitud de acceso asociada a tu UID con tu correo, proveedor de autenticación, estado de aprobación y fecha de solicitud. El acceso continúa cerrado hasta que Nutrikuaa aprueba esa solicitud. También se registra la versión de estas condiciones aceptada y la fecha del último ingreso. Cada tester puede consultar únicamente su propio estado desde la aplicación.

Pacientes, mediciones, alimentos propios, recetas y planes se almacenan en la base local de este navegador; la prueba no los sincroniza con Firestore. Los PDF y archivos de respaldo que descargues quedan bajo tu control. Un respaldo sin contraseña puede exponer su contenido. El almacenamiento activo del navegador aún no está cifrado y al cerrar sesión permanece en este perfil de Chrome.

Usa únicamente pacientes ficticios. Evita computadoras compartidas. Para otro tester, usa otro perfil de Chrome. Si borras datos del sitio o cambias de navegador, puedes perder el trabajo local salvo que guardes un respaldo. Nutrikuaa puede revocar el acceso o deshabilitar la cuenta; los archivos exportados y los datos locales de tu dispositivo deben eliminarse por separado.

No se usa esta prueba para publicidad personalizada. Antes del lanzamiento comercial se publicará una política revisada por mercado y se definirá la conservación y los derechos aplicables.''';

  static const terms = '''Condiciones de la beta cerrada

El registro de una cuenta no concede acceso automático. La participación es personal y revocable y requiere aprobación de Nutrikuaa. La herramienta está en evaluación; sus cálculos y documentos requieren revisión profesional. No ingreses información de pacientes reales ni uses el resultado para tomar decisiones clínicas en esta etapa.

Puedes comunicar errores y sugerencias al contacto indicado. Compartir un PDF o un respaldo es una acción tuya; verifica su contenido antes de enviarlo. El acceso beta no otorga una licencia comercial ni define todavía las condiciones de la futura compra única.

Al aceptar, se registra la versión de estas condiciones y la fecha de aceptación asociadas a tu cuenta. Puedes dejar de probar la app y solicitar la eliminación de tu cuenta y de los registros de acceso escribiendo al contacto indicado. Esa solicitud no elimina datos guardados en tu navegador ni copias que hayas exportado.''';
}
