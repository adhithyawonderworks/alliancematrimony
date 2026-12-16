import 'package:adithyamatrimony/core/install_referral_code.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('accepts new and legacy Play install referral codes', () {
    expect(isSupportedInstallReferralCode('RF123ABC'), isTrue);
    expect(isSupportedInstallReferralCode('EXT0123456789ABCDEF'), isTrue);
    expect(isSupportedInstallReferralCode('RF12345'), isFalse);
    expect(isSupportedInstallReferralCode('RF123ABZ'), isFalse);
  });
}
