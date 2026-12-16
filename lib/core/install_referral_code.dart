bool isSupportedInstallReferralCode(String code) =>
    RegExp(r'^(?:EXT[A-F0-9]{16}|RF[A-F0-9]{6})$').hasMatch(code);
