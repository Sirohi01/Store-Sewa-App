import 'package:decimal/decimal.dart';

import '../../../core/utils/decimal_x.dart';

final _upiAddress = RegExp(r'^[a-zA-Z0-9._-]{1,256}@[a-zA-Z0-9.-]{1,64}$');

bool isUpiAddress(String value) => _upiAddress.hasMatch(value.trim());

String upiPaymentUri({
  required String upiId,
  required String payee,
  required Decimal amount,
  required String reference,
}) {
  if (!isUpiAddress(upiId) || amount <= Decimal.zero) {
    throw ArgumentError('Valid UPI address and positive amount required.');
  }
  final parameters = {
    'pa': upiId.trim(),
    'pn': payee,
    'am': Dec.moneyString(amount),
    'cu': 'INR',
    'tr': reference,
  };
  final query = parameters.entries
      .map((entry) => '${entry.key}=${Uri.encodeComponent(entry.value)}')
      .join('&');
  return 'upi://pay?$query';
}
