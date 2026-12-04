import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../application/account_providers.dart';
import '../domain/account_repository.dart';
import '../../listings/application/listing_providers.dart';

/// Entrada a la cuenta real desde Perfil. En el modo de demostración, la
/// identidad de ejemplo permanece separada y no equivale a una sesión.
class AccountEntryCard extends ConsumerWidget {
  const AccountEntryCard({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(accountSessionProvider);
    return Card(
      child: ListTile(
        leading: const Icon(Icons.account_circle_outlined),
        title: const Text('Cuenta de Tradeflux'),
        subtitle: Text(
          session == null
              ? 'Registrarte o ingresar a tu cuenta'
              : 'Ver mi cuenta y mi perfil privado',
        ),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () => context.push('/account'),
      ),
    );
  }
}

/// Solo existe detrás de la ruta autenticada. La clave por titular descarta
/// formularios y respuestas anteriores cuando cambia la identidad de la sesión.
class AccountScreen extends ConsumerStatefulWidget {
  const AccountScreen({required this.userId, super.key});
  final String userId;
  @override
  ConsumerState<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends ConsumerState<AccountScreen> {
  bool _signingOut = false;
  String? _error;

  Future<void> _signOut() async {
    if (_signingOut) return;
    setState(() {
      _signingOut = true;
      _error = null;
    });
    try {
      await ref.read(accountRepositoryProvider).signOut();
      if (mounted) ref.read(accountSessionProvider.notifier).synchronize();
    } on AccountFailure catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'No pudimos cerrar la sesión. Intentá nuevamente.',
        );
      }
    } finally {
      if (mounted) setState(() => _signingOut = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(accountSessionProvider);
    final profile = ref.watch(accountProfileProvider(widget.userId));
    return Scaffold(
      appBar: AppBar(title: const Text('Mi cuenta')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text(
              session?.email ?? '',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            const Text(
              'Estos datos pertenecen a tu cuenta. Por ahora solo vos podés consultar este perfil.',
            ),
            const SizedBox(height: 24),
            profile.when(
              data: (value) => _AccountProfileForm(
                key: ValueKey(widget.userId),
                userId: widget.userId,
                profile: value,
              ),
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => Column(
                children: [
                  Text(
                    error is AccountFailure
                        ? error.message
                        : 'No pudimos cargar tu perfil.',
                  ),
                  TextButton(
                    onPressed: () =>
                        ref.invalidate(accountProfileProvider(widget.userId)),
                    child: const Text('Reintentar'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            if (ref.watch(listingRepositoryProvider) != null)
              OutlinedButton.icon(
                onPressed: () => context.go('/profile/listings'),
                icon: const Icon(Icons.inventory_2_outlined),
                label: const Text('Mis publicaciones'),
              ),
            OutlinedButton(
              onPressed: _signingOut
                  ? null
                  : () => context.push('/auth/password'),
              child: const Text('Cambiar contraseña'),
            ),
            if (_error != null)
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            TextButton(
              key: const ValueKey('account-sign-out'),
              onPressed: _signingOut ? null : _signOut,
              child: Text(
                _signingOut
                    ? 'Cerrando sesión…'
                    : 'Cerrar sesión en este dispositivo',
              ),
            ),
            TextButton(
              onPressed: () => context.go('/home'),
              child: Text(
                ref.watch(listingRepositoryProvider) == null
                    ? 'Volver al catálogo de ejemplo'
                    : 'Volver al catálogo',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AccountProfileForm extends ConsumerStatefulWidget {
  const _AccountProfileForm({
    required this.userId,
    required this.profile,
    super.key,
  });
  final String userId;
  final AccountProfile profile;
  @override
  ConsumerState<_AccountProfileForm> createState() =>
      _AccountProfileFormState();
}

class _AccountProfileFormState extends ConsumerState<_AccountProfileForm> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.profile.name);
  late final _city = TextEditingController(text: widget.profile.city);
  bool _busy = false;
  String? _status;
  @override
  void dispose() {
    _name.dispose();
    _city.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy || !_formKey.currentState!.validate()) return;
    // El ID del formulario debe seguir siendo el de la sesión. Esta revisión
    // evita enviar un borrador viejo si se cerró sesión durante una edición.
    if (ref.read(accountSessionProvider)?.userId != widget.userId) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _busy = true;
      _status = null;
    });
    try {
      await ref
          .read(accountRepositoryProvider)
          .saveProfile(AccountProfile(name: _name.text, city: _city.text));
      if (mounted) setState(() => _status = 'Perfil guardado en tu cuenta.');
    } on AccountFailure catch (error) {
      if (mounted) setState(() => _status = error.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _status = 'No pudimos guardar el perfil. Intentá nuevamente.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Form(
    key: _formKey,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextFormField(
          key: const ValueKey('account-name'),
          controller: _name,
          enabled: !_busy,
          decoration: const InputDecoration(labelText: 'Nombre visible'),
          maxLength: 60,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          validator: validateProfileText,
        ),
        const SizedBox(height: 16),
        TextFormField(
          key: const ValueKey('account-city'),
          controller: _city,
          enabled: !_busy,
          decoration: const InputDecoration(labelText: 'Ciudad de Bolivia'),
          maxLength: 60,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.done,
          validator: validateProfileText,
          onFieldSubmitted: (_) => _save(),
        ),
        const SizedBox(height: 16),
        if (_status != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Semantics(liveRegion: true, child: Text(_status!)),
          ),
        FilledButton(
          key: const ValueKey('account-save-profile'),
          onPressed: _busy ? null : _save,
          child: Text(_busy ? 'Guardando…' : 'Guardar mi perfil'),
        ),
      ],
    ),
  );
}
