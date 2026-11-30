import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../application/tester_access_policy.dart';
import '../config/tester_firebase_options.dart';
import '../data/app_settings_repository.dart';
import '../data/database_platform.dart';
import '../localization/nutri_i18n.dart';
import 'nutri_main_shell.dart';

/// The browser database is opened only after the account and current policy
/// have been checked. Hosting assets themselves remain publicly downloadable.
class TesterAccessGate extends StatefulWidget {
  const TesterAccessGate({super.key});

  @override
  State<TesterAccessGate> createState() => _TesterAccessGateState();
}

class _TesterAccessGateState extends State<TesterAccessGate> {
  Future<void>? _activation;
  Future<void>? _registration;
  String? _activeUid;
  String? _registrationUid;

  Future<void> _ensureTesterRegistration(User user) async {
    final ref = FirebaseFirestore.instance.collection('testers').doc(user.uid);
    final current = await ref.get();
    if (current.exists) return;

    final provider = user.providerData
        .map((item) => item.providerId)
        .firstWhere(
          (id) => id == 'google.com' || id == 'password',
          orElse: () => 'password',
        );

    await ref.set({
      'approved': false,
      'email': user.email ?? '',
      'provider': provider,
      'requestedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> _activate(User user) async {
    final profile = await SharedPreferences.getInstance();
    final previous = profile.getString('nutri_tester_browser_uid');
    if (previous != null && previous != user.uid) {
      throw StateError(
        'Este perfil de Chrome ya contiene datos locales de otro tester. '
        'Abre un perfil de Chrome distinto para evitar mezclar fichas.',
      );
    }
    await configureDatabasePlatform();
    final settings = await AppSettingsRepository().load();
    NutriI18n.setLanguage(settings.languageCode);
    await profile.setString('nutri_tester_browser_uid', user.uid);
    await FirebaseFirestore.instance
        .collection('tester_activity')
        .doc(user.uid)
        .set({'lastSeenAt': FieldValue.serverTimestamp()});
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.userChanges(),
      builder: (context, auth) {
        if (auth.hasError) return _message('No se pudo verificar la sesión.');
        if (!auth.hasData) {
          _activeUid = null;
          _activation = null;
          _registrationUid = null;
          _registration = null;
          return const TesterLoginPage();
        }

        final user = auth.data!;
        if (!user.emailVerified) {
          return TesterEmailVerificationPage(user: user);
        }

        if (_registrationUid != user.uid) {
          _registrationUid = user.uid;
          _registration = _ensureTesterRegistration(user);
        }

        return FutureBuilder<void>(
          future: _registration,
          builder: (context, registration) {
            if (registration.hasError) {
              return _message(
                'No se pudo registrar la solicitud de acceso. '
                'Comprueba tu conexión e inténtalo de nuevo.',
              );
            }
            if (registration.connectionState != ConnectionState.done) {
              return const _AccessLoading();
            }

            return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
              stream: FirebaseFirestore.instance
                  .collection('testers')
                  .doc(user.uid)
                  .snapshots(),
              builder: (context, access) {
                if (access.hasError) {
                  return _message(
                    'No se pudo comprobar la invitación. '
                    'Comprueba la conexión y las reglas de acceso.',
                  );
                }
                if (!access.hasData) return const _AccessLoading();

                final data = access.data!.data();
                if (data?['approved'] != true) {
                  return _pendingApproval(user);
                }

                return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                  stream: FirebaseFirestore.instance
                      .collection('tester_consents')
                      .doc(user.uid)
                      .collection('versions')
                      .doc(TesterAccessPolicy.version)
                      .snapshots(),
                  builder: (context, consent) {
                    if (consent.hasError) {
                      return _message(
                        'No se pudo consultar la aceptación de políticas.',
                      );
                    }
                    if (!consent.hasData) return const _AccessLoading();
                    if (!consent.data!.exists) {
                      return TesterConsentPage(user: user);
                    }
                    if (_activeUid != user.uid) {
                      _activeUid = user.uid;
                      _activation = _activate(user);
                    }
                    return FutureBuilder<void>(
                      future: _activation,
                      builder: (context, ready) {
                        if (ready.hasError) {
                          return _message(ready.error.toString());
                        }
                        if (ready.connectionState != ConnectionState.done) {
                          return const _AccessLoading();
                        }
                        return NutriMainShell(
                          onSignOut: () => FirebaseAuth.instance.signOut(),
                        );
                      },
                    );
                  },
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _pendingApproval(User user) => Scaffold(
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.mark_email_read_outlined,
                      size: 42,
                      color: Color(0xFF176B57),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Solicitud registrada',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'La cuenta ${user.email ?? ''} ya está verificada. '
                      'Nutrikuaa debe aprobar tu acceso a esta beta cerrada.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'No necesitas crear otra cuenta ni enviar tu UID.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 18),
                    TextButton(
                      onPressed: () => FirebaseAuth.instance.signOut(),
                      child: const Text('Cerrar sesión'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

  Widget _message(String message) => Scaffold(
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.lock_outline, size: 36),
                    const SizedBox(height: 16),
                    Text(message, textAlign: TextAlign.center),
                    const SizedBox(height: 16),
                    TextButton(
                      onPressed: () => FirebaseAuth.instance.signOut(),
                      child: const Text('Cerrar sesión'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
}

class _AccessLoading extends StatelessWidget {
  const _AccessLoading();

  @override
  Widget build(BuildContext context) => const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
}

void showTesterPolicy(BuildContext context) {
  showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text(TesterAccessPolicy.title),
      content: SizedBox(
        width: 650,
        child: SingleChildScrollView(
          child: SelectableText(
            '${TesterAccessPolicy.privacy}\n\n'
            'Contacto: ${TesterFirebaseOptions.contact}\n\n'
            '${TesterAccessPolicy.terms}\n\n'
            'Versión: ${TesterAccessPolicy.version}',
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cerrar'),
        ),
      ],
    ),
  );
}

class TesterLoginPage extends StatefulWidget {
  const TesterLoginPage({super.key});

  @override
  State<TesterLoginPage> createState() => _TesterLoginPageState();
}

class _TesterLoginPageState extends State<TesterLoginPage> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  bool _emailMode = false;
  bool _registering = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _signInGoogle() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final provider = GoogleAuthProvider();
      if (kIsWeb) {
        await FirebaseAuth.instance.signInWithPopup(provider);
      } else {
        await FirebaseAuth.instance.signInWithProvider(provider);
      }
    } on FirebaseAuthException catch (error) {
      if (mounted) {
        setState(
          () => _error =
              'No se pudo iniciar sesión con Google. '
              '${error.message ?? 'Comprueba la configuración de Firebase.'}',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'No se pudo iniciar sesión con Google. Inténtalo de nuevo.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submitEmail() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      final email = _email.text.trim();
      final password = _password.text;
      if (email.isEmpty || !email.contains('@')) {
        throw StateError('Escribe un correo válido.');
      }
      if (password.isEmpty) {
        throw StateError('Escribe tu contraseña.');
      }

      if (_registering) {
        final credential =
            await FirebaseAuth.instance.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );
        await FirebaseAuth.instance.setLanguageCode('es');
        await credential.user?.sendEmailVerification();
      } else {
        await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: email,
          password: password,
        );
      }
    } on FirebaseAuthException catch (error) {
      if (!mounted) return;
      String message = 'No se pudo completar el acceso.';
      if (error.code == 'email-already-in-use') {
        message = 'Ese correo ya tiene una cuenta. Inicia sesión.';
      } else if (error.code == 'weak-password') {
        message = 'La contraseña no cumple la política de seguridad.';
      } else if (error.code == 'invalid-email') {
        message = 'El formato del correo no es válido.';
      } else if (error.code == 'invalid-credential' ||
          error.code == 'user-not-found' ||
          error.code == 'wrong-password') {
        message = 'Correo o contraseña incorrectos.';
      }
      setState(() => _error = message);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resetPassword() async {
    if (_busy) return;
    final email = _email.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      setState(() => _error = 'Escribe tu correo antes de recuperar acceso.');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await FirebaseAuth.instance.setLanguageCode('es');
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Si la cuenta existe, Firebase enviará las instrucciones de recuperación.',
            ),
          ),
        );
      }
    } on FirebaseAuthException {
      if (mounted) {
        setState(() => _error = 'No se pudo enviar el correo de recuperación.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Icon(
                        Icons.eco_outlined,
                        size: 48,
                        color: Color(0xFF176B57),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Nutrikuaa Nutri',
                        style: Theme.of(context).textTheme.headlineSmall,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Beta cerrada para nutricionistas',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 24),
                      if (!_emailMode) ...[
                        FilledButton.icon(
                          onPressed: _busy ? null : _signInGoogle,
                          icon: const Icon(Icons.account_circle_outlined),
                          label: const Text('Continuar con Google'),
                        ),
                        const SizedBox(height: 10),
                        OutlinedButton(
                          onPressed: _busy
                              ? null
                              : () => setState(() {
                                    _emailMode = true;
                                    _registering = false;
                                    _error = null;
                                  }),
                          child: const Text(
                            'Continuar con correo y contraseña',
                          ),
                        ),
                      ] else ...[
                        Text(
                          _registering
                              ? 'Crear cuenta de tester'
                              : 'Iniciar sesión',
                          style: Theme.of(context).textTheme.titleLarge,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          controller: _email,
                          keyboardType: TextInputType.emailAddress,
                          autofillHints: const [AutofillHints.email],
                          decoration: const InputDecoration(
                            labelText: 'Correo electrónico',
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _password,
                          obscureText: true,
                          autofillHints: _registering
                              ? const [AutofillHints.newPassword]
                              : const [AutofillHints.password],
                          decoration: const InputDecoration(
                            labelText: 'Contraseña',
                          ),
                          onSubmitted: (_) => _submitEmail(),
                        ),
                        if (_error != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 12),
                            child: Text(
                              _error!,
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.error,
                              ),
                            ),
                          ),
                        const SizedBox(height: 18),
                        FilledButton(
                          onPressed: _busy ? null : _submitEmail,
                          child: Text(
                            _registering ? 'Crear cuenta' : 'Entrar',
                          ),
                        ),
                        if (!_registering)
                          TextButton(
                            onPressed: _busy ? null : _resetPassword,
                            child: const Text('Recuperar acceso'),
                          ),
                        TextButton(
                          onPressed: _busy
                              ? null
                              : () => setState(() {
                                    _registering = !_registering;
                                    _error = null;
                                  }),
                          child: Text(
                            _registering
                                ? 'Ya tengo cuenta'
                                : 'No tengo cuenta · registrarme',
                          ),
                        ),
                        TextButton(
                          onPressed: _busy
                              ? null
                              : () => setState(() {
                                    _emailMode = false;
                                    _registering = false;
                                    _error = null;
                                  }),
                          child: const Text('Volver a Google'),
                        ),
                      ],
                      if (_error != null && !_emailMode)
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Text(
                            _error!,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      const SizedBox(height: 12),
                      TextButton(
                        onPressed: () => showTesterPolicy(context),
                        child: const Text(
                          'Privacidad y condiciones de prueba',
                        ),
                      ),
                      const Text(
                        'Sólo para pruebas con pacientes ficticios. '
                        'El trabajo se guarda en este navegador.',
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}

class TesterEmailVerificationPage extends StatefulWidget {
  const TesterEmailVerificationPage({required this.user, super.key});

  final User user;

  @override
  State<TesterEmailVerificationPage> createState() =>
      _TesterEmailVerificationPageState();
}

class _TesterEmailVerificationPageState
    extends State<TesterEmailVerificationPage> {
  bool _busy = false;
  String? _message;

  Future<void> _resend() async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await FirebaseAuth.instance.setLanguageCode('es');
      await widget.user.sendEmailVerification();
      if (mounted) {
        setState(
          () => _message =
              'Correo de verificación enviado. Revisa también spam.',
        );
      }
    } on FirebaseAuthException {
      if (mounted) {
        setState(() => _message = 'No se pudo reenviar el correo todavía.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reload() async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await widget.user.reload();
      await FirebaseAuth.instance.currentUser?.getIdTokenResult(true);
      final current = FirebaseAuth.instance.currentUser;
      if (mounted && current?.emailVerified != true) {
        setState(
          () => _message =
              'El correo aún no figura verificado. Abre el enlace recibido '
              'y vuelve a comprobar.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.mark_email_unread_outlined,
                      size: 44,
                      color: Color(0xFF176B57),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Verifica tu correo',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Firebase envió un enlace a ${widget.user.email ?? 'tu correo'}. '
                      'Necesitamos verificarlo antes de registrar la solicitud '
                      'de acceso a la beta.',
                      textAlign: TextAlign.center,
                    ),
                    if (_message != null) ...[
                      const SizedBox(height: 12),
                      Text(_message!, textAlign: TextAlign.center),
                    ],
                    const SizedBox(height: 18),
                    FilledButton(
                      onPressed: _busy ? null : _reload,
                      child: const Text('Ya verifiqué · comprobar'),
                    ),
                    TextButton(
                      onPressed: _busy ? null : _resend,
                      child: const Text('Reenviar correo'),
                    ),
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () => FirebaseAuth.instance.signOut(),
                      child: const Text('Usar otra cuenta'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
}

class TesterConsentPage extends StatefulWidget {
  const TesterConsentPage({required this.user, super.key});
  final User user;

  @override
  State<TesterConsentPage> createState() => _TesterConsentPageState();
}

class _TesterConsentPageState extends State<TesterConsentPage> {
  bool _checked = false;
  bool _busy = false;
  String? _error;

  Future<void> _accept() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await FirebaseFirestore.instance
          .collection('tester_consents')
          .doc(widget.user.uid)
          .collection('versions')
          .doc(TesterAccessPolicy.version)
          .set({
        'version': TesterAccessPolicy.version,
        'acceptedAt': FieldValue.serverTimestamp(),
      });
      if (mounted) setState(() {});
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'No se pudo registrar la aceptación. Comprueba tu conexión.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Condiciones de la prueba')),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                const Text(
                  'Antes de comenzar, lee las condiciones y el tratamiento '
                  'de datos de esta prueba.',
                ),
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: SelectableText(
                      '${TesterAccessPolicy.privacy}\n\n'
                      'Contacto: ${TesterFirebaseOptions.contact}\n\n'
                      '${TesterAccessPolicy.terms}\n\n'
                      'Versión: ${TesterAccessPolicy.version}',
                    ),
                  ),
                ),
                CheckboxListTile(
                  value: _checked,
                  onChanged: _busy
                      ? null
                      : (value) =>
                          setState(() => _checked = value ?? false),
                  title: const Text(
                    'Leí y acepto estas condiciones para participar '
                    'en la beta cerrada.',
                  ),
                ),
                if (_error != null)
                  Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                FilledButton(
                  onPressed: _checked && !_busy ? _accept : null,
                  child: const Text('Aceptar y continuar'),
                ),
                TextButton(
                  onPressed: () => FirebaseAuth.instance.signOut(),
                  child: const Text('No acepto; cerrar sesión'),
                ),
              ],
            ),
          ),
        ),
      );
}
