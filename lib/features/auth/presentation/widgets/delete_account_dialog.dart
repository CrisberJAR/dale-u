import 'package:dale_u/core/theme/vendor_look.dart';
import 'package:dale_u/features/auth/presentation/viewmodels/auth_view_model.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Pide confirmación y elimina la cuenta (exigido por Google Play).
/// Devuelve `true` si la cuenta se eliminó.
Future<bool> confirmAndDeleteAccount(
  BuildContext context, {
  required bool isVendor,
}) async {
  final what = isVendor
      ? 'Se borran para siempre tus clientes, sus fiados y pagos, tu ruta y '
            'tus pedidos, en este teléfono y en la nube.'
      : 'Se borran tus datos y tus vínculos con los vendedores. '
            'Tus deudas siguen anotadas en la libreta del vendedor.';
  final go = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: VendorLook.surface,
      title: Text('¿Eliminar tu cuenta?', style: VendorLook.subtitle),
      content: Text('$what\n\nNo se puede deshacer.', style: VendorLook.body),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text('Cancelar', style: VendorLook.subtitle),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text('Eliminar', style: VendorLook.dangerText),
        ),
      ],
    ),
  );
  if (go != true || !context.mounted) return false;

  final auth = context.read<AuthViewModel>();
  final messenger = ScaffoldMessenger.maybeOf(context);
  final navigator = Navigator.of(context, rootNavigator: true);
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => PopScope(
      canPop: false,
      child: AlertDialog(
        backgroundColor: VendorLook.surface,
        content: Row(
          children: [
            CircularProgressIndicator(color: VendorLook.ink),
            const SizedBox(width: 20),
            Expanded(child: Text('Eliminando…', style: VendorLook.body)),
          ],
        ),
      ),
    ),
  );
  final error = await auth.deleteAccount();
  if (navigator.canPop()) navigator.pop();
  if (error != null) {
    messenger?.showSnackBar(SnackBar(content: Text(error)));
    return false;
  }
  return true;
}
