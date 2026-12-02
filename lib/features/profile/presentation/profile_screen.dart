import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/demo/demo_marketplace.dart';
import '../../../core/widgets/preview_notice.dart';
import '../../account/presentation/account_screen.dart';

/// Perfil ficticio para revisar identidad pública y acceso a publicaciones.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(demoMarketplaceProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Tu perfil')),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const AccountEntryCard(),
            const SizedBox(height: 12),
            const PreviewNotice(
              text:
                  'Perfil de ejemplo. Podés editarlo para '
                  'probar el diseño; no se crea una cuenta real.',
            ),
            const SizedBox(height: 28),
            Center(
              child: CircleAvatar(
                radius: 38,
                backgroundColor: Theme.of(context).colorScheme.primaryContainer,
                child: const Icon(Icons.person_outline_rounded, size: 42),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              state.profile.name,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 6),
            Text(
              state.profile.city.isEmpty
                  ? 'Agregá tu ciudad · Bolivia'
                  : '${state.profile.city} · Bolivia',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 18),
            OutlinedButton.icon(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => const _EditProfileDialog(),
              ),
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Editar perfil de ejemplo'),
            ),
            const SizedBox(height: 24),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                Chip(
                  label: Text('${state.ownProductIds.length} vistas previas'),
                ),
                Chip(label: Text('${state.favoriteIds.length} favoritos')),
              ],
            ),
            const SizedBox(height: 16),
            Card(
              child: ListTile(
                leading: const Icon(Icons.inventory_2_outlined),
                title: const Text('Mis publicaciones'),
                subtitle: const Text('Vistas previas guardadas en esta sesión'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => context.go('/profile/listings'),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Tu información pública',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            const Text(
              'El perfil muestra nombre y ciudad. '
              'Tu dirección exacta no se solicita en esta vista previa.',
            ),
          ],
        ),
      ),
    );
  }
}

/// Usa controladores propios para que cancelar el diálogo conserve el perfil.
class _EditProfileDialog extends ConsumerStatefulWidget {
  const _EditProfileDialog();
  @override
  ConsumerState<_EditProfileDialog> createState() => _EditProfileDialogState();
}

class _EditProfileDialogState extends ConsumerState<_EditProfileDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _city;

  @override
  void initState() {
    super.initState();
    final profile = ref.read(demoMarketplaceProvider).profile;
    _name = TextEditingController(text: profile.name);
    _city = TextEditingController(text: profile.city);
  }

  @override
  void dispose() {
    _name.dispose();
    _city.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Editar perfil de ejemplo'),
    scrollable: true,
    content: Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextFormField(
            key: const ValueKey('profile-name'),
            controller: _name,
            maxLength: 60,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(labelText: 'Nombre visible'),
            validator: (value) => (value?.trim().length ?? 0) >= 2
                ? null
                : 'Escribí al menos 2 caracteres.',
          ),
          const SizedBox(height: 16),
          TextFormField(
            key: const ValueKey('profile-city'),
            controller: _city,
            maxLength: 60,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Ciudad'),
            validator: (value) =>
                (value?.trim().length ?? 0) >= 2 ? null : 'Indicá una ciudad.',
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Cancelar'),
      ),
      FilledButton(
        key: const ValueKey('save-profile-preview'),
        onPressed: () {
          if (!_formKey.currentState!.validate()) return;
          ref
              .read(demoMarketplaceProvider.notifier)
              .updateProfile(name: _name.text, city: _city.text);
          Navigator.of(context).pop();
        },
        child: const Text('Guardar'),
      ),
    ],
  );
}
