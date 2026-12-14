import 'package:dale_u/core/config/legal_links.dart';
import 'package:dale_u/core/theme/look_view_model.dart';
import 'package:dale_u/core/theme/vendor_look.dart';
import 'package:dale_u/features/auth/presentation/viewmodels/auth_view_model.dart';
import 'package:dale_u/features/auth/presentation/widgets/delete_account_dialog.dart';
import 'package:dale_u/features/buyer/presentation/viewmodels/buyer_view_model.dart';
import 'package:dale_u/features/buyer/presentation/widgets/add_vendor_sheet.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Lo que el cliente usa de vez en cuando: no compite con su deuda.
class BuyerProfilePage extends StatelessWidget {
  const BuyerProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<AuthViewModel>().session;
    final look = context.watch<LookViewModel>();
    final isLinked = context.watch<BuyerViewModel>().isLinked;
    final email = session?.email ?? '';

    return Theme(
      data: VendorLook.theme(Theme.of(context)),
      child: Scaffold(
        backgroundColor: VendorLook.background,
        appBar: AppBar(
          backgroundColor: VendorLook.background,
          foregroundColor: VendorLook.ink,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          centerTitle: false,
          title: Text('Mi perfil', style: BuyerLook.title),
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            children: [
              Text(
                session?.displayName ?? 'Cliente',
                style: BuyerLook.title.copyWith(fontSize: 16),
              ),
              if (email.isNotEmpty) Text(email, style: BuyerLook.body),
              const SizedBox(height: 16),
              VendorSurface(
                child: Column(
                  children: [
                    // Sin vínculos, el código se escribe en la principal.
                    if (isLinked) ...[
                      _ProfileRow(
                        icon: Icons.person_add_alt,
                        label: 'Agregar otro vendedor',
                        onTap: () => _addVendor(context),
                      ),
                      const _RowDivider(),
                    ],
                    _ProfileRow(
                      icon: Icons.palette_outlined,
                      label: 'Cambiar diseño',
                      value: look.isBakery ? 'Cálido' : 'Original',
                      onTap: look.toggle,
                    ),
                    const _RowDivider(),
                    _ProfileRow(
                      icon: Icons.privacy_tip_outlined,
                      label: 'Política de privacidad',
                      onTap: () => LegalLinks.openPrivacy(context),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              VendorSecondaryButton(
                label: 'Cerrar sesión',
                size: VendorControlSize.compact,
                onPressed: () => _signOut(context),
              ),
              const SizedBox(height: 24),
              Center(
                child: TextButton(
                  onPressed: () => _deleteAccount(context),
                  child: Text(
                    'Eliminar mi cuenta',
                    style: BuyerLook.dangerText,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Al vincular vuelve a la principal, donde aparece el vendedor nuevo.
  Future<void> _addVendor(BuildContext context) async {
    final navigator = Navigator.of(context);
    final linked = await showAddVendorSheet(context);
    if (linked) _backToHome(navigator);
  }

  /// Esta pantalla está encima de la de entrada: se cierra primero para no
  /// taparla.
  void _signOut(BuildContext context) {
    final auth = context.read<AuthViewModel>();
    _backToHome(Navigator.of(context));
    auth.signOut();
  }

  Future<void> _deleteAccount(BuildContext context) async {
    final navigator = Navigator.of(context);
    final deleted = await confirmAndDeleteAccount(context, isVendor: false);
    if (deleted) _backToHome(navigator);
  }

  void _backToHome(NavigatorState navigator) {
    if (navigator.mounted) navigator.popUntil((route) => route.isFirst);
  }
}

class _ProfileRow extends StatelessWidget {
  const _ProfileRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.value,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  /// Valor actual. Si falta, la fila lleva a otro lado y muestra la flecha.
  final String? value;

  @override
  Widget build(BuildContext context) {
    final current = value;
    return ListTile(
      minTileHeight: 52,
      horizontalTitleGap: 12,
      leading: Icon(icon, size: 20, color: VendorLook.muted),
      title: Text(
        label,
        style: BuyerLook.subtitle.copyWith(
          fontSize: 15,
          color: VendorLook.ink,
        ),
      ),
      trailing: current == null
          ? Icon(Icons.chevron_right, size: 20, color: VendorLook.muted)
          : Text(current, style: BuyerLook.body),
      onTap: onTap,
    );
  }
}

class _RowDivider extends StatelessWidget {
  const _RowDivider();

  @override
  Widget build(BuildContext context) {
    return Divider(
      height: 1,
      thickness: 1,
      indent: 16,
      endIndent: 16,
      color: VendorLook.wheat.withValues(alpha: 0.6),
    );
  }
}
