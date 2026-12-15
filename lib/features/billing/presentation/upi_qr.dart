import 'dart:math' as math;

import 'package:barcode/barcode.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/services/preferences_service.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/decimal_x.dart';
import '../domain/upi_payment.dart';

Future<String?> editUpiId(
    BuildContext context, PreferencesService prefs) async {
  final s = context.s;
  final form = GlobalKey<FormState>();
  var value = prefs.upiId ?? '';
  final result = await showDialog<String>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(s.shopUpiId),
      content: Form(
        key: form,
        child: TextFormField(
          initialValue: value,
          autofocus: true,
          textInputAction: TextInputAction.done,
          keyboardType: TextInputType.emailAddress,
          autocorrect: false,
          maxLength: 96,
          decoration:
              InputDecoration(labelText: s.shopUpiId, hintText: 'shop@bank'),
          onChanged: (text) => value = text.trim(),
          validator: (text) =>
              value.isEmpty || isUpiAddress(value) ? null : s.invalidUpiId,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: Text(s.cancel),
        ),
        FilledButton(
          onPressed: () {
            if (form.currentState!.validate())
              Navigator.pop(dialogContext, value);
          },
          child: Text(s.save),
        ),
      ],
    ),
  );
  if (result != null) await prefs.setUpiId(result);
  return result;
}

Future<void> showUpiQr(
  BuildContext context,
  PreferencesService prefs,
  Decimal amount,
) async {
  final s = context.s;
  var address = prefs.upiId ?? '';
  if (!isUpiAddress(address)) {
    address = await editUpiId(context, prefs) ?? '';
    if (!context.mounted || !isUpiAddress(address)) return;
  }
  final uri = upiPaymentUri(
    upiId: address,
    payee: prefs.shopName?.trim().isNotEmpty == true
        ? prefs.shopName!.trim()
        : s.appName,
    amount: amount,
    reference: 'KS${DateTime.now().microsecondsSinceEpoch}',
  );
  await showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(s.upiQr),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('₹${Dec.moneyString(amount)}',
                style: Theme.of(dialogContext).textTheme.headlineMedium),
            const SizedBox(height: AppSpacing.sm),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 240),
              child: AspectRatio(
                aspectRatio: 1,
                child: CustomPaint(painter: _QrPainter(uri)),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(address, textAlign: TextAlign.center),
            const SizedBox(height: AppSpacing.sm),
            Text(s.upiManualHint, textAlign: TextAlign.center),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: Text(s.close),
        ),
      ],
    ),
  );
}

class _QrPainter extends CustomPainter {
  const _QrPainter(this.data);

  final String data;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);
    final inset = math.min(size.width, size.height) * 0.12;
    final ink = Paint()
      ..color = Colors.black
      ..isAntiAlias = false;
    for (final bar in Barcode.qrCode()
        .make(data,
            width: size.width - inset * 2,
            height: size.height - inset * 2,
            drawText: false)
        .whereType<BarcodeBar>()) {
      if (bar.black) {
        canvas.drawRect(
          Rect.fromLTRB(
            (inset + bar.left).roundToDouble(),
            (inset + bar.top).roundToDouble(),
            (inset + bar.left + bar.width).roundToDouble(),
            (inset + bar.top + bar.height).roundToDouble(),
          ),
          ink,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_QrPainter oldDelegate) => oldDelegate.data != data;
}
