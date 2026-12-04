import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../application/account_providers.dart';
import '../domain/account_repository.dart';
import '../../listings/application/listing_providers.dart';

/// Cada ruta tiene su propio formulario: la contraseña no se conserva al pasar
/// de ingreso a registro. La recuperación solo admite una sesión autenticada.
enum AuthFormMode { signIn, signUp, forgotPassword, updatePassword }

/// Presenta un formulario desplazable y valida antes de llamar al repositorio.
/// Ningún error de configuración se convierte en una cuenta simulada.
class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({required this.mode, super.key});
  final AuthFormMode mode;
  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  bool _busy = false;
  bool _hidePassword = true;
  String? _error;
  String? _message;

  bool get _changing => widget.mode == AuthFormMode.updatePassword;
  bool get _creating => widget.mode == AuthFormMode.signUp;
  bool get _forgot => widget.mode == AuthFormMode.forgotPassword;
  String get _title => switch (widget.mode) {
    AuthFormMode.signIn => 'Ingresá a Tradeflux',
    AuthFormMode.signUp => 'Creá tu cuenta',
    AuthFormMode.forgotPassword => 'Recuperá tu cuenta',
    AuthFormMode.updatePassword => 'Elegí una nueva contraseña',
  };

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    // Además del botón deshabilitado, esta guarda impide solicitudes duplicadas
    // desde el teclado. Solo se envían datos después de validar todo el formulario.
    if (_busy || !_formKey.currentState!.validate()) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _busy = true;
      _error = null;
      _message = null;
    });
    final repository = ref.read(accountRepositoryProvider);
    try {
      switch (widget.mode) {
        case AuthFormMode.signIn:
          await repository.signIn(_email.text, _password.text);
        case AuthFormMode.signUp:
          final needsConfirmation = await repository.signUp(
            _email.text,
            _password.text,
          );
          if (mounted && needsConfirmation) {
            setState(
              () => _message = 'Si el correo puede registrarse, recibirás un enlace para confirmar tu cuenta. Abrilo en este dispositivo y luego ingresá.',
            );
          }
        case AuthFormMode.forgotPassword:
          await repository.requestPasswordReset(_email.text);
          // La respuesta es igual exista o no la cuenta, para no revelar qué
          // correos están registrados. El enlace se abre en este dispositivo.
          if (mounted) {
            setState(
              () => _message = 'Si existe una cuenta con ese correo, recibirás un enlace para recuperar el acceso. Abrilo en este dispositivo.',
            );
          }
        case AuthFormMode.updatePassword:
          await repository.updatePassword(_password.text);
      }
      if (!mounted) return;
      _password.clear();
      _confirmation.clear();
      ref.read(accountConnectionIssueProvider.notifier).setIssue(false);
      ref.read(accountSessionProvider.notifier).synchronize();
      if (_changing) context.go('/account');
    } on AccountFailure catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) {
        setState(
          () =>
              _error = 'No pudimos completar la solicitud. Intentá nuevamente.',
        );
      }
    } finally {
      // La sesión puede redirigir y destruir esta pantalla mientras la operación
      // está pendiente. mounted evita modificar un formulario que ya no existe.
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final available = ref.watch(accountRepositoryProvider).available;
    final live = ref.watch(listingRepositoryProvider) != null;
    final connectionIssue = ref.watch(accountConnectionIssueProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Cuenta de Tradeflux')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Form(
                key: _formKey,
                child: AutofillGroup(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        _title,
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _changing
                            ? 'Guardá una contraseña que solo conozcas vos.'
                            : live
                            ? 'Ingresá para publicar productos y gestionar tus anuncios.'
                            : 'Tu cuenta es real. El catálogo y los chats de esta versión siguen siendo ejemplos.',
                      ),
                      const SizedBox(height: 20),
                      if (!available)
                        const _FormNotice(
                          text: 'Las cuentas todavía no están disponibles. Podés seguir explorando la demostración.',
                        ),
                      if (connectionIssue)
                        const _FormNotice(
                          text: 'No pudimos validar el enlace o renovar la sesión. Revisá tu conexión; si el enlace venció, pedí uno nuevo.',
                        ),
                      if (_error != null)
                        _FormNotice(text: _error!, error: true),
                      if (_message != null) _FormNotice(text: _message!),
                      if (!_changing) ...[
                        TextFormField(
                          key: const ValueKey('account-email'),
                          controller: _email,
                          enabled: !_busy,
                          keyboardType: TextInputType.emailAddress,
                          autofillHints: const [AutofillHints.email],
                          autocorrect: false,
                          textCapitalization: TextCapitalization.none,
                          textInputAction: _forgot
                              ? TextInputAction.done
                              : TextInputAction.next,
                          maxLength: 254,
                          decoration: const InputDecoration(
                            labelText: 'Correo electrónico',
                          ),
                          validator: validateAccountEmail,
                          onFieldSubmitted: _forgot ? (_) => _submit() : null,
                        ),
                        const SizedBox(height: 16),
                      ],
                      if (!_forgot) ...[
                        TextFormField(
                          key: const ValueKey('account-password'),
                          controller: _password,
                          enabled: !_busy,
                          obscureText: _hidePassword,
                          autocorrect: false,
                          enableSuggestions: false,
                          autofillHints: [
                            _creating || _changing
                                ? AutofillHints.newPassword
                                : AutofillHints.password,
                          ],
                          textInputAction: _creating || _changing
                              ? TextInputAction.next
                              : TextInputAction.done,
                          decoration: InputDecoration(
                            labelText: 'Contraseña',
                            helperText: _creating || _changing
                                ? 'Al menos 8 caracteres.'
                                : null,
                            suffixIcon: IconButton(
                              tooltip: _hidePassword
                                  ? 'Mostrar contraseña'
                                  : 'Ocultar contraseña',
                              onPressed: () => setState(
                                () => _hidePassword = !_hidePassword,
                              ),
                              icon: Icon(
                                _hidePassword
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                              ),
                            ),
                          ),
                          validator: _creating || _changing
                              ? validateNewPassword
                              : (value) => value == null || value.isEmpty
                                    ? 'Escribí tu contraseña.'
                                    : null,
                          onFieldSubmitted: _creating || _changing
                              ? null
                              : (_) => _submit(),
                        ),
                        const SizedBox(height: 16),
                      ],
                      if (_creating || _changing) ...[
                        TextFormField(
                          key: const ValueKey('account-password-confirmation'),
                          controller: _confirmation,
                          enabled: !_busy,
                          obscureText: _hidePassword,
                          autocorrect: false,
                          enableSuggestions: false,
                          textInputAction: TextInputAction.done,
                          decoration: const InputDecoration(
                            labelText: 'Repetí la contraseña',
                          ),
                          validator: (value) =>
                              value == _password.text &&
                                  (value?.isNotEmpty ?? false)
                              ? null
                              : 'Las contraseñas deben coincidir.',
                          onFieldSubmitted: (_) => _submit(),
                        ),
                        const SizedBox(height: 16),
                      ],
                      FilledButton(
                        key: const ValueKey('account-submit'),
                        onPressed: available && !_busy ? _submit : null,
                        child: Text(
                          _busy
                              ? 'Un momento…'
                              : switch (widget.mode) {
                                  AuthFormMode.signIn => 'Ingresar',
                                  AuthFormMode.signUp => 'Crear cuenta',
                                  AuthFormMode.forgotPassword =>
                                    'Enviar enlace',
                                  AuthFormMode.updatePassword =>
                                    'Guardar contraseña',
                                },
                        ),
                      ),
                      if (widget.mode == AuthFormMode.signIn) ...[
                        TextButton(
                          onPressed: _busy
                              ? null
                              : () => context.push('/auth/forgot'),
                          child: const Text('Olvidé mi contraseña'),
                        ),
                        TextButton(
                          onPressed: _busy
                              ? null
                              : () => context.push('/auth/register'),
                          child: const Text('Crear una cuenta'),
                        ),
                      ],
                      if (_creating || _forgot)
                        TextButton(
                          onPressed: _busy
                              ? null
                              : () => context.go('/auth/login'),
                          child: const Text('Volver al ingreso'),
                        ),
                      if (!_changing)
                        TextButton(
                          onPressed: _busy ? null : () => context.go('/home'),
                          child: Text(
                            live
                                ? 'Explorar productos'
                                : 'Seguir explorando la demostración',
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FormNotice extends StatelessWidget {
  const _FormNotice({required this.text, this.error = false});
  final String text;
  final bool error;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 20),
    child: Semantics(
      liveRegion: true,
      child: Text(
        text,
        style: TextStyle(
          color: error ? Theme.of(context).colorScheme.error : null,
        ),
      ),
    ),
  );
}
