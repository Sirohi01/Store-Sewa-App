import '../../../database/app_database.dart';
import '../domain/billing_service.dart';

extension BillPayment on DbBill {
  PaymentMethod get method => PaymentMethod.values.byNameOrOther(paymentMethod);

  PaymentAllocation get payment => cashAmount == null &&
          upiAmount == null &&
          khataAmount == null
      ? PaymentAllocation.single(method, total)
      : PaymentAllocation(cash: cashAmount, upi: upiAmount, khata: khataAmount);
}

extension on List<PaymentMethod> {
  PaymentMethod byNameOrOther(String name) => firstWhere(
        (method) => method.name == name,
        orElse: () => PaymentMethod.other,
      );
}
