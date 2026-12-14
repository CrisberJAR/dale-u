import 'package:dale_u/core/theme/vendor_look.dart';
import 'package:flutter/material.dart';

/// Casilla para el código de 6 letras que da el vendedor.
class LinkCodeField extends StatelessWidget {
  const LinkCodeField({super.key, required this.controller});

  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      textCapitalization: TextCapitalization.characters,
      textAlign: TextAlign.center,
      style: BuyerLook.title,
      maxLength: 8,
      decoration: InputDecoration(
        counterText: '',
        hintText: 'ABC23X',
        hintStyle: BuyerLook.body,
        filled: true,
        fillColor: VendorLook.surface,
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(VendorLook.radius),
          borderSide: VendorLook.cardBorder,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(VendorLook.radius),
          borderSide: VendorLook.thickBorder,
        ),
      ),
    );
  }
}
