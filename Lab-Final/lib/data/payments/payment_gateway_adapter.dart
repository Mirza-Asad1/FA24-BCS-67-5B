import 'package:flutter/foundation.dart';

@immutable
class GatewayInitiationResult {
  const GatewayInitiationResult._({
    required this.configured,
    required this.message,
    this.checkoutReference,
  });

  factory GatewayInitiationResult.notConfigured(String message) =>
      GatewayInitiationResult._(configured: false, message: message);

  factory GatewayInitiationResult.initiated({
    required String checkoutReference,
    required String message,
  }) =>
      GatewayInitiationResult._(
        configured: true,
        checkoutReference: checkoutReference,
        message: message,
      );

  final bool configured;
  final String message;
  final String? checkoutReference;
}

/// Abstract adapter interface for Pakistan payment gateways (e.g. JazzCash,
/// Easypaisa, PayFast, card processor).
///
/// SECURITY RULE (Brief §8, §13): Client code must NEVER mark a digital payment
/// as successful on its own. Digital success comes strictly from trusted
/// server-side gateway verification / verified webhooks.
abstract interface class PaymentGatewayAdapter {
  String get providerName;
  bool get isLiveConfigured;

  Future<GatewayInitiationResult> initiateDigitalPayment({
    required String bookingId,
    required int amountPkr,
    required String customerEmail,
  });
}

/// Honest default adapter shipped before merchant credentials are supplied.
class UnconfiguredPaymentGatewayAdapter implements PaymentGatewayAdapter {
  const UnconfiguredPaymentGatewayAdapter();

  @override
  String get providerName => 'Unconfigured';

  @override
  bool get isLiveConfigured => false;

  @override
  Future<GatewayInitiationResult> initiateDigitalPayment({
    required String bookingId,
    required int amountPkr,
    required String customerEmail,
  }) async {
    return GatewayInitiationResult.notConfigured(
      'Online payment gateway is not configured yet. Please record Cash payment after service completion until merchant credentials and server webhook verification are enabled.',
    );
  }
}
