import 'package:dale_u/core/theme/vendor_look.dart';
import 'package:dale_u/features/buyer/presentation/viewmodels/buyer_view_model.dart';
import 'package:dale_u/features/buyer/presentation/widgets/link_code_field.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Pide el código de otro vendedor. Devuelve `true` si quedó vinculado.
Future<bool> showAddVendorSheet(BuildContext context) async {
  final linked = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: VendorLook.background,
    builder: (sheetContext) => Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(sheetContext).viewInsets.bottom,
      ),
      child: const _AddVendorSheet(),
    ),
  );
  return linked ?? false;
}

class _AddVendorSheet extends StatefulWidget {
  const _AddVendorSheet();

  @override
  State<_AddVendorSheet> createState() => _AddVendorSheetState();
}

class _AddVendorSheetState extends State<_AddVendorSheet> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final buyer = context.watch<BuyerViewModel>();
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Otro vendedor', style: BuyerLook.title),
            const SizedBox(height: 6),
            Text(
              'Escribe el código de 6 letras que te dio ese vendedor. Tus otras deudas no se tocan.',
              style: BuyerLook.body,
            ),
            const SizedBox(height: 16),
            LinkCodeField(controller: _controller),
            if (buyer.errorMessage != null) ...[
              const SizedBox(height: 8),
              Text(buyer.errorMessage!, style: BuyerLook.dangerText),
            ],
            const SizedBox(height: 12),
            VendorPrimaryButton(
              label: 'Vincular',
              busy: buyer.saving,
              size: VendorControlSize.compact,
              onPressed: buyer.saving
                  ? null
                  : () async {
                      final ok = await buyer.linkWithCode(_controller.text);
                      if (ok && context.mounted) {
                        Navigator.of(context).pop(true);
                      }
                    },
            ),
          ],
        ),
      ),
    );
  }
}
