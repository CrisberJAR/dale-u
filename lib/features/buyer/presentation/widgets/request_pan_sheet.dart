import 'package:dale_u/core/format/money.dart';
import 'package:dale_u/core/security/input_sanitizer.dart';
import 'package:dale_u/core/theme/vendor_look.dart';
import 'package:dale_u/features/buyer/presentation/viewmodels/buyer_view_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

/// Pedir pan. Qué pan y cuánto son opcionales: se puede enviar vacío.
Future<void> showRequestPanSheet(BuildContext context, BuyerLedger ledger) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: VendorLook.background,
    builder: (sheetContext) => Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
      ),
      child: _RequestPanSheet(ledger: ledger),
    ),
  );
}

class _RequestPanSheet extends StatefulWidget {
  const _RequestPanSheet({required this.ledger});

  final BuyerLedger ledger;

  @override
  State<_RequestPanSheet> createState() => _RequestPanSheetState();
}

class _RequestPanSheetState extends State<_RequestPanSheet> {
  late final TextEditingController _note;
  late final TextEditingController _amount;
  String? _amountError;

  @override
  void initState() {
    super.initState();
    final order = context.read<BuyerViewModel>().orderOf(
      widget.ledger.account.id,
    );
    final cents = order?.amountCents;
    _note = TextEditingController(text: order?.note ?? '');
    _amount = TextEditingController(
      text: cents == null ? '' : formatSoles(cents),
    );
  }

  @override
  void dispose() {
    _note.dispose();
    _amount.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    int? cents;
    if (_amount.text.trim().isNotEmpty) {
      cents = InputSanitizer.panCentimos(parseSolesText(_amount.text));
      if (cents == null) {
        setState(() => _amountError = 'Escribe un monto entre 0.01 y 1,000.');
        return;
      }
    }
    setState(() => _amountError = null);
    final ok = await context.read<BuyerViewModel>().requestPan(
      widget.ledger,
      note: _note.text,
      amountCents: cents,
    );
    if (ok && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final buyer = context.watch<BuyerViewModel>();
    final sending = buyer.sendingPan(widget.ledger.account.id);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Pedir pan', style: BuyerLook.title),
            const SizedBox(height: 2),
            Text(
              'A ${widget.ledger.vendorLabel}. Puedes enviarlo sin llenar nada.',
              style: BuyerLook.body,
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _note,
              maxLength: InputSanitizer.maxPanNoteLength,
              textCapitalization: TextCapitalization.sentences,
              style: BuyerLook.body.copyWith(color: VendorLook.ink),
              decoration: _decoration(
                label: '¿Qué pan? (opcional)',
                hint: 'Ej. 5 francés y 2 integrales',
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _amount,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[\d.,]')),
                LengthLimitingTextInputFormatter(8),
              ],
              style: BuyerLook.body.copyWith(color: VendorLook.ink),
              decoration: _decoration(
                label: 'Monto en soles (opcional)',
                hint: 'Ej. 3.00',
                error: _amountError,
              ),
            ),
            if (buyer.errorMessage != null) ...[
              const SizedBox(height: 8),
              Text(buyer.errorMessage!, style: BuyerLook.dangerText),
            ],
            const SizedBox(height: 16),
            VendorPrimaryButton(
              label: 'Enviar pedido',
              busy: sending,
              size: VendorControlSize.compact,
              onPressed: sending ? null : _send,
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _decoration({
    required String label,
    required String hint,
    String? error,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      errorText: error,
      labelStyle: BuyerLook.body,
      hintStyle: BuyerLook.body,
      filled: true,
      fillColor: VendorLook.surface,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(VendorLook.radius),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(VendorLook.radius),
        borderSide: VendorLook.cardBorder,
      ),
    );
  }
}
