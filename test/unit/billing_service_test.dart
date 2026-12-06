import 'package:flutter_test/flutter_test.dart';
import 'package:adshield/services/billing/billing_service.dart';

void main() {
  test('obfuscatedAccountId produces deterministic 64-char SHA-256 hex', () {
    final id1 = BillingService.obfuscatedAccountId('user-123');
    final id2 = BillingService.obfuscatedAccountId('user-123');
    final id3 = BillingService.obfuscatedAccountId('user-456');

    expect(id1, equals(id2));
    expect(id1.length, equals(64));
    expect(id1, isNot(equals(id3)));
  });
}
