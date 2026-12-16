import 'dart:async';
import 'dart:convert';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/install_referral_code.dart';
import '../../../core/password_policy.dart';
import './signup_fields_widget.dart';
import '../../../services/supabase_service.dart';
import 'package:adithyamatrimony/theme/app_colors.dart';

/// India country indicator and dialing code.
class _IndiaPrefix extends StatelessWidget {
  const _IndiaPrefix();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 12, right: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'IN',
            style: TextStyle(
              fontFamily: 'Plus Jakarta Sans',
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppColors.text,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            '+91',
            style: TextStyle(
              fontFamily: 'Plus Jakarta Sans',
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppColors.text,
            ),
          ),
        ],
      ),
    );
  }
}

// Signup steps enum
enum _SignupStep {
  agreement,
  emailEntry, // Step 1: enter email + password
  profileForm, // Step 2: fill full profile & create account
}

class AuthFormWidget extends StatefulWidget {
  final bool isLogin;
  final VoidCallback onToggleMode;
  final VoidCallback onAuthSuccess;
  final String initialReferralCode;

  /// Email passed from the post-payment deep link.
  final String initialEmail;

  /// Payment is complete, so show the full profile form instead of checkout.
  final bool paidSignup;
  final bool resumeProfileCompletion;
  final bool requireExistingAccount;

  const AuthFormWidget({
    super.key,
    required this.isLogin,
    required this.onToggleMode,
    required this.onAuthSuccess,
    this.initialReferralCode = '',
    this.initialEmail = '',
    this.paidSignup = false,
    this.resumeProfileCompletion = false,
    this.requireExistingAccount = false,
  });

  @override
  State<AuthFormWidget> createState() => _AuthFormWidgetState();
}

class _AuthFormWidgetState extends State<AuthFormWidget>
    with TickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _signupEmailCodeController = TextEditingController();
  final _membershipPhoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _referralCodeController = TextEditingController();
  final _draftStorage = const FlutterSecureStorage();
  bool _isLoading = false;
  bool _isPhotoUploading = false;
  bool _isTransitioning = false;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _agreementChecked = true;
  bool _isSendingSignupEmailCode = false;
  bool _isVerifyingSignupEmailCode = false;
  String? _signupEmailCodeSentFor;
  String? _verifiedSignupEmail;
  String? _signupEmailVerificationError;
  String? _signupEmailVerificationMessage;
  DateTime? _agreementAcceptedAt;

  // Signup step state
  _SignupStep _signupStep = _SignupStep.emailEntry;
  int _profileSectionIndex = 0;

  // Profile data collected from the form
  Map<String, dynamic> _profileData = {};
  XFile? _selectedProfileImage;
  Timer? _draftSaveTimer;

  late AnimationController _fadeController;
  late Animation<double> _fadeAnim;

  @override
  void initState() {
    super.initState();
    _emailController.text = widget.initialEmail;
    _referralCodeController.text = widget.initialReferralCode.trim();
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android &&
        widget.initialReferralCode.trim().isEmpty &&
        !widget.resumeProfileCompletion) {
      unawaited(_loadInstallReferral());
    }
    if (widget.resumeProfileCompletion) {
      final user = SupabaseService.instance.client.auth.currentUser;
      _emailController.text = user?.email ?? widget.initialEmail;
      _membershipPhoneController.text = _savedMembershipPhone();
      _agreementAcceptedAt = DateTime.tryParse(
        (user?.userMetadata?['truthfulness_agreement_accepted_at'] ?? '')
            .toString(),
      );
      unawaited(_restoreSignupDraft());
    }
    if (!widget.isLogin) {
      _signupStep =
          widget.resumeProfileCompletion && _agreementAcceptedAt != null
          ? _SignupStep.profileForm
          : _SignupStep.agreement;
    }
    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 350),
    );
    _fadeAnim = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeOutCubic,
    );
    _fadeController.forward();
  }

  Future<void> _loadInstallReferral() async {
    try {
      final code = await const MethodChannel('alliancematrimony/install_referrer')
          .invokeMethod<String>('getReferralCode')
          .timeout(const Duration(seconds: 10));
      if (mounted && _referralCodeController.text.isEmpty && code != null &&
          isSupportedInstallReferralCode(code)) {
        setState(() => _referralCodeController.text = code);
      }
    } on PlatformException catch (error) {
      debugPrint('Could not read Play install referrer: ${error.message}');
    } on MissingPluginException catch (error) {
      debugPrint('Could not read Play install referrer: $error');
    } on TimeoutException {
      debugPrint('Timed out reading Play install referrer.');
    }
  }

  @override
  void didUpdateWidget(covariant AuthFormWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.isLogin &&
        (oldWidget.isLogin ||
            (!oldWidget.resumeProfileCompletion &&
                widget.resumeProfileCompletion))) {
      _agreementAcceptedAt = null;
      if (widget.resumeProfileCompletion) {
        final user = SupabaseService.instance.client.auth.currentUser;
        _agreementAcceptedAt = DateTime.tryParse(
          (user?.userMetadata?['truthfulness_agreement_accepted_at'] ?? '')
              .toString(),
        );
      }
      if (widget.resumeProfileCompletion) {
        final user = SupabaseService.instance.client.auth.currentUser;
        _emailController.text = user?.email ?? _emailController.text;
        _membershipPhoneController.text = _savedMembershipPhone();
        unawaited(_restoreSignupDraft());
      }
      _signupStep =
          widget.resumeProfileCompletion && _agreementAcceptedAt != null
          ? _SignupStep.profileForm
          : _SignupStep.agreement;
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _signupEmailCodeController.dispose();
    _membershipPhoneController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _referralCodeController.dispose();
    _draftSaveTimer?.cancel();
    _fadeController.dispose();
    super.dispose();
  }

  void _animateTransition(VoidCallback stateChange) {
    if (_isTransitioning) return;
    setState(() => _isTransitioning = true);
    _fadeController.reverse().then((_) {
      if (!mounted) return;
      setState(stateChange);
      _fadeController.forward().then((_) {
        if (!mounted) return;
        setState(() => _isTransitioning = false);
        unawaited(_saveDraft());
      });
    });
  }

  String? get _draftKey {
    final email =
        (_emailController.text.isNotEmpty
                ? _emailController.text
                : SupabaseService.instance.currentUserEmail ?? '')
            .trim()
            .toLowerCase();
    if (email.isEmpty) return null;
    return 'signup_profile_draft_$email';
  }

  Future<void> _restoreSignupDraft() async {
    final key = _draftKey;
    if (key == null) return;
    try {
      final encoded = await _draftStorage.read(key: key);
      if (encoded == null) {
        final profile = await SupabaseService.instance.fetchProfile();
        if (profile == null || !mounted) return;
        setState(() => _profileData = profile);
        return;
      }
      if (!mounted) return;
      final draft = jsonDecode(encoded);
      if (draft is! Map) return;
      final profile = draft['profile'];
      if (profile is! Map) return;
      setState(() {
        _profileData = Map<String, dynamic>.from(profile);
        _profileSectionIndex = 0;
        final referral = (_profileData['referred_by_code'] ?? '').toString();
        if (referral.isNotEmpty) _referralCodeController.text = referral;
      });
    } catch (_) {
      return;
    }
  }

  void _onSignupDataChanged(Map<String, dynamic> data) {
    _profileData = data;
    _draftSaveTimer?.cancel();
    _draftSaveTimer = Timer(const Duration(milliseconds: 700), _saveDraft);
  }

  Future<void> _saveDraft({bool showConfirmation = false}) async {
    final key = _draftKey;
    if (key == null || _profileData.isEmpty) return;
    try {
      await _draftStorage.write(
        key: key,
        value: jsonEncode({
          'profile': _profileData,
          'section': _profileSectionIndex,
          'saved_at': DateTime.now().toUtc().toIso8601String(),
        }),
      );
      if (showConfirmation && mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text('Draft saved securely on this device.'),
            ),
          );
      }
    } catch (_) {
      if (showConfirmation && mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(content: Text('Could not save the draft.')),
          );
      }
    }
  }

  Future<void> _clearDraft() async {
    final key = _draftKey;
    if (key == null) return;
    try {
      await _draftStorage.delete(key: key);
    } catch (_) {}
  }

  String _savedMembershipPhone() {
    final rawPhone = SupabaseService
        .instance
        .client
        .auth
        .currentUser
        ?.userMetadata?['membership_phone'];
    final digits = (rawPhone ?? '').toString().replaceAll(RegExp(r'\D'), '');
    return digits.length > 10 ? digits.substring(digits.length - 10) : digits;
  }

  static const _maxLoginAttempts = 3;
  static const _loginLockDuration = Duration(hours: 24);
  DateTime? _loginLockedUntil;

  String _lockKey(String identifier) =>
      'login_lock_${identifier.trim().toLowerCase()}';

  Future<({int failures, DateTime? lockedUntil})> _readLoginLock(
    String identifier,
  ) async {
    try {
      final raw = await _draftStorage.read(key: _lockKey(identifier));
      if (raw == null) return (failures: 0, lockedUntil: null);
      final data = jsonDecode(raw) as Map<String, dynamic>;
      final until = DateTime.tryParse((data['until'] ?? '').toString());
      if (until != null && until.isAfter(DateTime.now().toUtc())) {
        return (failures: _maxLoginAttempts, lockedUntil: until);
      }
      if (until != null) {
        await _draftStorage.delete(key: _lockKey(identifier));
        return (failures: 0, lockedUntil: null);
      }
      return (
        failures: (data['failures'] as num?)?.toInt() ?? 0,
        lockedUntil: null,
      );
    } catch (_) {
      return (failures: 0, lockedUntil: null);
    }
  }

  Future<DateTime?> _recordFailedLogin(String identifier) async {
    final state = await _readLoginLock(identifier);
    final failures = state.failures + 1;
    final until = failures >= _maxLoginAttempts
        ? DateTime.now().toUtc().add(_loginLockDuration)
        : null;
    try {
      await _draftStorage.write(
        key: _lockKey(identifier),
        value: jsonEncode({
          'failures': failures,
          if (until != null) 'until': until.toIso8601String(),
        }),
      );
    } catch (_) {}
    return until;
  }

  Future<void> _clearLoginLock(String identifier) async {
    try {
      await _draftStorage.delete(key: _lockKey(identifier));
    } catch (_) {}
  }

  void _handleSubmit() async {
    if (_isLoading || _isPhotoUploading || _isTransitioning) return;
    if (widget.isLogin) {
      final identifier = _emailController.text.trim();
      final password = _passwordController.text;
      if (!_isValidIdentifier(identifier)) {
        _showError('Enter a valid email or 10-digit mobile number');
        return;
      }
      final lock = await _readLoginLock(identifier);
      if (lock.lockedUntil != null) {
        if (mounted) setState(() => _loginLockedUntil = lock.lockedUntil);
        return;
      }
      if (_loginLockedUntil != null && mounted) {
        setState(() => _loginLockedUntil = null);
      }
      if (password.isEmpty) {
        _showError('Enter your password');
        return;
      }
      setState(() => _isLoading = true);
      final email = await SupabaseService.instance.resolveLoginEmail(
        identifier,
      );
      if (email == null) {
        if (mounted) setState(() => _isLoading = false);
        _showError('No account found for this mobile number.');
        return;
      }
      final error = await SupabaseService.instance.signInWithPassword(
        email,
        password,
      );
      if (mounted) setState(() => _isLoading = false);
      if (error != null) {
        final normalizedError = error.toLowerCase();
        final wrongPassword =
            normalizedError.contains('invalid login credentials') ||
            normalizedError.contains('invalid email or password') ||
            normalizedError.contains('invalid password');
        if (wrongPassword) {
          final until = await _recordFailedLogin(identifier);
          if (until != null) {
            if (mounted) setState(() => _loginLockedUntil = until);
            return;
          }
        }
        _showError(
          wrongPassword
              ? 'Check your password and try again.'
              : 'Login failed: $error',
        );
        return;
      }
      await _clearLoginLock(identifier);
      widget.onAuthSuccess();
      return;
    }

    // Signup flow
    switch (_signupStep) {
      case _SignupStep.agreement:
        if (!_agreementChecked) {
          _showError('Please check the agreement box to continue');
          return;
        }
        _agreementAcceptedAt = DateTime.now().toUtc();
        _animateTransition(
          () => _signupStep = widget.resumeProfileCompletion
              ? _SignupStep.profileForm
              : _SignupStep.emailEntry,
        );
        break;
      case _SignupStep.emailEntry:
        final email = _emailController.text.trim();
        final enteredPhone = _membershipPhoneController.text.trim();
        final password = _passwordController.text;
        final confirmPassword = _confirmPasswordController.text;
        if (!_isValidEmail(email)) {
          _showError('Enter a valid email address');
          return;
        }
        if (_verifiedSignupEmail != _normalizeEmail(email)) {
          _showError('Verify your email address before creating an account');
          return;
        }
        if (!RegExp(r'^\d{10}$').hasMatch(enteredPhone)) {
          _showError('Enter a 10-digit mobile number');
          return;
        }
        final passwordError = PasswordPolicy.validate(password);
        if (passwordError != null) {
          _showError(passwordError);
          return;
        }
        if (password != confirmPassword) {
          _showError('Passwords do not match');
          return;
        }
        setState(() => _isLoading = true);
        final phoneTaken = await _checkPhoneRegistered('+91$enteredPhone');
        if (!mounted) return;
        if (phoneTaken == null || phoneTaken) {
          setState(() => _isLoading = false);
          if (phoneTaken == true) {
            _showError(
              'This mobile number is already registered with another account.',
            );
          }
          return;
        }
        if (_membershipPhoneController.text.trim() != enteredPhone ||
            _emailController.text.trim() != email ||
            _verifiedSignupEmail != _normalizeEmail(email) ||
            _passwordController.text != password ||
            _confirmPasswordController.text != confirmPassword) {
          setState(() => _isLoading = false);
          _showError('Your details changed. Please try again.');
          return;
        }
        final metadata = <String, dynamic>{
          'truthfulness_agreement_accepted_at': _agreementAcceptedAt
              ?.toIso8601String(),
          'profile_completion_required': true,
        };
        if (enteredPhone.isNotEmpty) {
          metadata['membership_phone'] = enteredPhone;
        }
        final error = await SupabaseService.instance.signUpWithPassword(
          email,
          password,
          metadata: metadata,
        );
        if (error != null) {
          if (mounted) setState(() => _isLoading = false);
          _showError('Sign up failed: $error');
          return;
        }
        final claimed = widget.paidSignup
            ? await SupabaseService.instance.claimMembership(enteredPhone)
            : false;
        if (mounted) setState(() => _isLoading = false);
        if (widget.paidSignup && !claimed) {
          _showError(
            'Payment could not be verified yet. You can continue as a free member and pay later.',
          );
        }
        _profileSectionIndex = 0;
        _animateTransition(() => _signupStep = _SignupStep.profileForm);
        break;

      case _SignupStep.profileForm:
        final invalidFields = _formKey.currentState?.validateGranularly() ?? {};
        if (invalidFields.isNotEmpty) {
          final firstInvalid = invalidFields.first;
          if (firstInvalid.context.mounted) {
            await Scrollable.ensureVisible(
              firstInvalid.context,
              duration: const Duration(milliseconds: 350),
              curve: Curves.easeOutCubic,
              alignment: 0.15,
            );
          }
          return;
        }
        if (_profileSectionIndex == 0) {
          final uploadedPhoto = (_profileData['image_url'] as String? ?? '')
              .startsWith('http');
          if (!uploadedPhoto) {
            _showError(
              'Upload a profile photo and wait for it to finish before continuing.',
            );
            return;
          }
        }
        if (_profileData['truthfulness_confirmed'] != true) {
          _showError('Please confirm that your profile details are true.');
          return;
        }
        final imageUrl = _profileData['image_url'] as String? ?? '';
        if (_membershipPhoneController.text.isNotEmpty &&
            (_profileData['phone'] ?? '').toString() !=
                '+91${_membershipPhoneController.text.trim()}') {
          _showError(
            'Your mobile number must match the number used for your account.',
          );
          return;
        }
        if (!imageUrl.startsWith('http')) {
          _showError('Please wait for your profile photo to finish uploading.');
          return;
        }
        setState(() => _isLoading = true);
        final phoneTaken = await _checkPhoneRegistered(
          (_profileData['phone'] ?? '').toString(),
        );
        if (!mounted) return;
        if (phoneTaken == null || phoneTaken) {
          setState(() => _isLoading = false);
          if (phoneTaken == true) {
            _showError(
              'This mobile number is already registered with another account.',
            );
          }
          return;
        }
        final confirmed = await _confirmSignupDetails();
        if (!mounted) return;
        if (!confirmed) {
          setState(() => _isLoading = false);
          return;
        }
        try {
          if (_profileData.isEmpty) {
            throw Exception('Complete the profile form before continuing.');
          }
          _profileData['truthfulness_confirmed_at'] = _agreementAcceptedAt
              ?.toIso8601String();
          await SupabaseService.instance.upsertProfile(_profileData);
          await SupabaseService.instance.recordTruthfulnessSubmission(
            acceptedAt: _agreementAcceptedAt!,
            profileSnapshot: _profileData,
          );
          await SupabaseService.instance.client.auth.updateUser(
            UserAttributes(data: {'profile_completion_required': false}),
          );
        } catch (error) {
          if (mounted) {
            setState(() => _isLoading = false);
            _showError(error.toString().replaceFirst('Exception: ', ''));
          }
          return;
        }
        if (!mounted) return;
        setState(() => _isLoading = false);
        _draftSaveTimer?.cancel();
        await _clearDraft();
        if (!mounted) return;
        await _showProfileCreatedDialog();
        if (!mounted) return;
        widget.onAuthSuccess();
        break;
    }
  }

  bool _isValidEmail(String value) =>
      RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value);

  Future<bool?> _checkPhoneRegistered(String phone) async {
    try {
      return await SupabaseService.instance.isPhoneRegistered(phone);
    } on Exception catch (error) {
      debugPrint('Unable to check mobile number: $error');
    } on StateError catch (error) {
      debugPrint('Unable to check mobile number: $error');
    }
    if (mounted) {
      _showError('Unable to check the mobile number. Please try again.');
    }
    return null;
  }

  String _normalizeEmail(String email) => email.trim().toLowerCase();

  void _onSignupEmailChanged(String value) {
    final email = _normalizeEmail(value);
    setState(() {
      if (_signupEmailCodeSentFor != null && _signupEmailCodeSentFor != email) {
        _signupEmailCodeSentFor = null;
        _signupEmailCodeController.clear();
        _signupEmailVerificationMessage = null;
      }
      if (_verifiedSignupEmail != null && _verifiedSignupEmail != email) {
        _verifiedSignupEmail = null;
        _signupEmailCodeController.clear();
        _signupEmailVerificationMessage = null;
      }
      _signupEmailVerificationError = null;
    });
  }

  Future<void> _sendSignupEmailVerificationCode() async {
    if (_isSendingSignupEmailCode || _isVerifyingSignupEmailCode) return;
    final email = _normalizeEmail(_emailController.text);
    if (!_isValidEmail(email)) {
      setState(() {
        _signupEmailVerificationError = 'Enter a valid email address.';
        _signupEmailVerificationMessage = null;
      });
      return;
    }

    setState(() {
      _isSendingSignupEmailCode = true;
      _signupEmailVerificationError = null;
      _signupEmailVerificationMessage = null;
    });
    final error = await SupabaseService.instance
        .sendSignupEmailVerificationCode(email);
    if (!mounted) return;
    setState(() {
      _isSendingSignupEmailCode = false;
      _signupEmailVerificationError = error;
      if (error == null) {
        _signupEmailCodeSentFor = email;
        _signupEmailCodeController.clear();
        _signupEmailVerificationMessage = 'A verification code was sent.';
      }
    });
  }

  Future<void> _verifySignupEmailCode() async {
    if (_isSendingSignupEmailCode || _isVerifyingSignupEmailCode) return;
    final email = _normalizeEmail(_emailController.text);
    final code = _signupEmailCodeController.text.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      setState(() {
        _signupEmailVerificationError = 'Enter the 6-digit code.';
        _signupEmailVerificationMessage = null;
      });
      return;
    }

    setState(() {
      _isVerifyingSignupEmailCode = true;
      _signupEmailVerificationError = null;
    });
    final error = await SupabaseService.instance.verifySignupEmailCode(
      email,
      code,
    );
    if (!mounted) return;
    setState(() {
      _isVerifyingSignupEmailCode = false;
      _signupEmailVerificationError = error;
      if (error == null) {
        _verifiedSignupEmail = email;
        _signupEmailVerificationMessage = 'Email address verified.';
      }
    });
  }

  bool _isValidIdentifier(String value) =>
      (value.contains('@') && value.length > 2) ||
      RegExp(r'^\d{10}$').hasMatch(value);

  Future<void> _sendPasswordResetEmail() async {
    if (_isLoading) return;
    final identifier = _emailController.text.trim();
    if (identifier.isEmpty) {
      _showError('Enter your account email or mobile number first.');
      return;
    }
    setState(() => _isLoading = true);
    final email = _isValidIdentifier(identifier)
        ? await SupabaseService.instance.resolveLoginEmail(identifier)
        : null;
    if (email == null) {
      if (mounted) setState(() => _isLoading = false);
      _showError('Enter your email or mobile number first');
      return;
    }
    final error = await SupabaseService.instance.sendPasswordResetEmail(email);
    if (!mounted) return;
    setState(() => _isLoading = false);
    if (error != null) {
      _showError('Unable to send password reset email: $error');
      return;
    }
    await _clearLoginLock(identifier);
    if (!mounted) return;
    setState(() => _loginLockedUntil = null);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'If that account exists, a password reset link has been sent.',
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _goToPreviousProfileSection() {
    if (_profileSectionIndex == 0) return;
    _animateTransition(() => _profileSectionIndex--);
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            msg,
            style: const TextStyle(fontFamily: 'Plus Jakarta Sans'),
          ),
          backgroundColor: const Color(0xFFB91C1C),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
  }

  Future<bool> _confirmSignupDetails() async {
    final phone = (_profileData['phone'] ?? '').toString();
    return await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Confirm your details'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Email: ${_emailController.text.trim()}'),
                const SizedBox(height: 8),
                Text('Mobile: $phone'),
                const SizedBox(height: 8),
                Text('Password: ${_passwordController.text}'),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('OK'),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<void> _showProfileCreatedDialog() async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.surface,
        content: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0.65, end: 1),
          duration: const Duration(milliseconds: 650),
          curve: Curves.elasticOut,
          builder: (context, scale, child) =>
              Transform.scale(scale: scale, child: child),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.celebration_rounded,
                size: 58,
                color: Color(0xFFE8A87C),
              ),
              SizedBox(height: 14),
              Text(
                'Congratulations!',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Plus Jakarta Sans',
                  fontSize: 21,
                  fontWeight: FontWeight.w700,
                  color: AppColors.text,
                ),
              ),
              SizedBox(height: 8),
              Text(
                'Your profile has been created. You can complete the remaining details later in My Profile.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textSoft),
              ),
            ],
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  String get _submitButtonLabel {
    if (widget.isLogin) {
      return 'Login';
    }
    switch (_signupStep) {
      case _SignupStep.agreement:
        return 'Continue';
      case _SignupStep.emailEntry:
        return 'Create Account';
      case _SignupStep.profileForm:
        return 'Create Profile';
    }
  }

  bool get _showSubmitButton {
    return true;
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _fadeAnim,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.surface.withAlpha(191),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: AppColors.line20, width: 1),
            ),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_signupStep != _SignupStep.agreement) ...[
                      if (!widget.requireExistingAccount || !widget.isLogin)
                        _buildModeToggle(),
                      if (!widget.requireExistingAccount || !widget.isLogin)
                        const SizedBox(height: 24),
                      if (!widget.isLogin) _buildSignupStepIndicator(),
                      if (!widget.isLogin) const SizedBox(height: 20),
                    ],
                    if (widget.isLogin)
                      _buildLoginContent()
                    else
                      _buildSignupStepContent(),
                    const SizedBox(height: 20),
                    if (!widget.isLogin &&
                        _signupStep == _SignupStep.profileForm)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          if (_profileSectionIndex > 0)
                            TextButton.icon(
                              onPressed: _isLoading || _isTransitioning
                                  ? null
                                  : _goToPreviousProfileSection,
                              icon: const Icon(
                                Icons.arrow_back_rounded,
                                size: 18,
                              ),
                              label: const Text('Back'),
                              style: TextButton.styleFrom(
                                foregroundColor: AppColors.textSoft,
                              ),
                            )
                          else
                            const SizedBox.shrink(),
                          TextButton.icon(
                            onPressed: _isLoading || _isPhotoUploading
                                ? null
                                : () => _saveDraft(showConfirmation: true),
                            icon: const Icon(
                              Icons.bookmark_add_outlined,
                              size: 18,
                            ),
                            label: const Text('Save draft'),
                          ),
                        ],
                      ),
                    if (_showSubmitButton) _buildSubmitButton(),
                    if (_signupStep != _SignupStep.agreement &&
                        !widget.requireExistingAccount) ...[
                      const SizedBox(height: 16),
                      _buildToggleLink(),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSignupStepIndicator() {
    final steps = [
      ('Email', Icons.email_outlined),
      ('Profile', Icons.person_outline_rounded),
    ];

    int activeIndex;
    switch (_signupStep) {
      case _SignupStep.agreement:
        activeIndex = 0;
        break;
      case _SignupStep.emailEntry:
        activeIndex = 0;
        break;
      case _SignupStep.profileForm:
        activeIndex = 1;
        break;
    }

    return Row(
      children: List.generate(steps.length * 2 - 1, (i) {
        if (i.isOdd) {
          final stepIndex = i ~/ 2;
          final isDone = stepIndex < activeIndex;
          return Expanded(
            child: Container(
              height: 2,
              color: isDone ? const Color(0xFF4ADE80) : AppColors.line20,
            ),
          );
        }
        final stepIndex = i ~/ 2;
        final isDone = stepIndex < activeIndex;
        final isActive = stepIndex == activeIndex;
        return Column(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isDone
                    ? AppColors.isLight
                          ? const Color(0xFFE8F5EC)
                          : const Color(0xFF0D3D22)
                    : isActive
                    ? const Color(0xFFC8556A)
                    : AppColors.line10,
                border: Border.all(
                  color: isDone
                      ? const Color(0xFF2D7A4F)
                      : isActive
                      ? const Color(0xFFC8556A)
                      : AppColors.line20,
                  width: 1.5,
                ),
              ),
              child: isDone
                  ? Icon(
                      Icons.check_rounded,
                      size: 16,
                      color: AppColors.isLight
                          ? const Color(0xFF23623B)
                          : const Color(0xFF4ADE80),
                    )
                  : Icon(
                      steps[stepIndex].$2,
                      size: 16,
                      color: isActive ? Colors.white : AppColors.muted,
                    ),
            ),
            const SizedBox(height: 4),
            Text(
              steps[stepIndex].$1,
              style: TextStyle(
                fontFamily: 'Plus Jakarta Sans',
                fontSize: 10,
                fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
                color: isDone
                    ? const Color(0xFF4ADE80)
                    : isActive
                    ? AppColors.text
                    : AppColors.muted,
              ),
            ),
          ],
        );
      }),
    );
  }

  Widget _buildLoginContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildStepHeader(
          icon: Icons.lock_outline_rounded,
          title: 'Welcome Back',
          subtitle: 'Enter your email or mobile number and password',
        ),
        const SizedBox(height: 16),
        if (_loginLockedUntil != null) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0x26B91C1C),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFB91C1C)),
            ),
            child: Text(
              'Login restricted for 24 hours after 3 incorrect password '
              'attempts. Please tap "Forgot password?" to reset your password.',
              style: TextStyle(
                fontFamily: 'Plus Jakarta Sans',
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppColors.text,
              ),
            ),
          ),
          const SizedBox(height: 14),
        ],
        _buildGlassField(
          controller: _emailController,
          label: 'Email or Mobile Number',
          hint: 'you@example.com or 10-digit number',
          icon: Icons.person_outline_rounded,
          keyboardType: TextInputType.emailAddress,
          validator: (v) => _isValidIdentifier((v ?? '').trim())
              ? null
              : 'Enter valid email or mobile number',
        ),
        const SizedBox(height: 14),
        _buildGlassField(
          controller: _passwordController,
          label: 'Password',
          hint: 'Enter your password',
          icon: Icons.lock_outline_rounded,
          obscureText: _obscurePassword,
          suffixIcon: IconButton(
            icon: Icon(
              _obscurePassword
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined,
              size: 18,
              color: AppColors.muted,
            ),
            onPressed: () =>
                setState(() => _obscurePassword = !_obscurePassword),
          ),
          validator: (v) =>
              (v == null || v.length < 6) ? 'Min 6 characters' : null,
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: _isLoading ? null : _sendPasswordResetEmail,
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFFC8556A),
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
              minimumSize: const Size(0, 36),
            ),
            child: const Text(
              'Forgot password?',
              style: TextStyle(
                fontFamily: 'Plus Jakarta Sans',
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSignupStepContent() {
    switch (_signupStep) {
      case _SignupStep.agreement:
        return _buildAgreementStep();
      case _SignupStep.emailEntry:
        return _buildEmailPasswordStep();
      case _SignupStep.profileForm:
        return SignupFieldsWidget(
          formKey: _formKey,
          basicProfileOnly: true,
          sectionIndex: _profileSectionIndex,
          initialData: _profileData,
          initialReferralCode: _referralCodeController.text,
          initialPhone: _membershipPhoneController.text,
          selectedImageFile: _selectedProfileImage,
          onPhotoUploadingChanged: (isUploading) {
            if (mounted) setState(() => _isPhotoUploading = isUploading);
          },
          onImageChanged: (file) {
            setState(() => _selectedProfileImage = file);
          },
          onDataChanged: _onSignupDataChanged,
        );
    }
  }

  Widget _buildAgreementStep() {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.fact_check_outlined,
            color: Color(0xFFC8556A),
            size: 30,
          ),
          const SizedBox(height: 16),
          Text(
            'Declaration of truthful information',
            style: TextStyle(
              fontFamily: 'Plus Jakarta Sans',
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: AppColors.text,
            ),
          ),
          SizedBox(height: 12),
          Text(
            'I agree that all details I provide in my profile are true and accurate. This information is bound by the law of the land: if any detail is found to be false, I will be legally responsible, and the application owners are not liable for any loss or problem faced by users because of incorrect information.',
            style: TextStyle(
              fontFamily: 'Plus Jakarta Sans',
              fontSize: 14,
              height: 1.6,
              color: Color(0xFFB7A8BC),
            ),
          ),
          const SizedBox(height: 20),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Checkbox(
                value: _agreementChecked,
                onChanged: (value) =>
                    setState(() => _agreementChecked = value ?? false),
                activeColor: const Color(0xFFC8556A),
                side: const BorderSide(color: Color(0xFF9A8A9E), width: 2),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: GestureDetector(
                    onTap: () =>
                        setState(() => _agreementChecked = !_agreementChecked),
                    child: const Text(
                      'I agree that all details I provide in my profile are true and accurate',
                      style: TextStyle(
                        fontFamily: 'Plus Jakarta Sans',
                        fontSize: 13,
                        height: 1.5,
                        color: Color(0xFFCCBDD0),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildEmailPasswordStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildStepHeader(
          icon: Icons.email_outlined,
          title: 'Create Your Account',
          subtitle: widget.paidSignup
              ? 'Payment received. Enter the membership email and mobile number, verify your email, and set a password'
              : 'Enter your email address and mobile number, verify your email, and set a password',
        ),
        const SizedBox(height: 16),
        _buildGlassField(
          controller: _emailController,
          label: 'Email',
          hint: 'you@example.com',
          icon: Icons.email_outlined,
          keyboardType: TextInputType.emailAddress,
          readOnly: _isSendingSignupEmailCode || _isVerifyingSignupEmailCode,
          onChanged: _onSignupEmailChanged,
          validator: (v) => _isValidEmail((v ?? '').trim())
              ? null
              : 'Enter a valid email address',
        ),
        const SizedBox(height: 8),
        if (_verifiedSignupEmail == _normalizeEmail(_emailController.text))
          Row(
            children: [
              const Icon(
                Icons.verified_rounded,
                size: 18,
                color: Color(0xFF2D7A4F),
              ),
              const SizedBox(width: 8),
              Text(
                'Email address verified.',
                style: TextStyle(
                  fontFamily: 'Plus Jakarta Sans',
                  fontSize: 12,
                  color: AppColors.text,
                ),
              ),
            ],
          )
        else ...[
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed:
                  _isSendingSignupEmailCode ||
                      !_isValidEmail(_emailController.text.trim())
                  ? null
                  : _sendSignupEmailVerificationCode,
              icon: _isSendingSignupEmailCode
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.mark_email_read_outlined, size: 18),
              label: Text(
                _signupEmailCodeSentFor ==
                        _normalizeEmail(_emailController.text)
                    ? 'Resend verification code'
                    : 'Send verification code',
              ),
            ),
          ),
          if (_signupEmailCodeSentFor ==
              _normalizeEmail(_emailController.text)) ...[
            const SizedBox(height: 8),
            TextFormField(
              controller: _signupEmailCodeController,
              enabled: !_isVerifyingSignupEmailCode,
              keyboardType: TextInputType.number,
              autofillHints: const [AutofillHints.oneTimeCode],
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(6),
              ],
              decoration: const InputDecoration(
                labelText: 'Email verification code',
                counterText: '',
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _isVerifyingSignupEmailCode
                    ? null
                    : _verifySignupEmailCode,
                child: _isVerifyingSignupEmailCode
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Verify email code'),
              ),
            ),
          ],
        ],
        if (_signupEmailVerificationMessage != null) ...[
          const SizedBox(height: 6),
          Text(
            _signupEmailVerificationMessage!,
            style: TextStyle(
              fontFamily: 'Plus Jakarta Sans',
              fontSize: 12,
              color: AppColors.text,
            ),
          ),
        ],
        if (_signupEmailVerificationError != null) ...[
          const SizedBox(height: 6),
          Text(
            _signupEmailVerificationError!,
            style: const TextStyle(
              fontFamily: 'Plus Jakarta Sans',
              fontSize: 12,
              color: Color(0xFFB91C1C),
            ),
          ),
        ],
        const SizedBox(height: 14),
        _buildGlassField(
          controller: _membershipPhoneController,
          label: 'Mobile Number',
          hint: '10-digit mobile number',
          icon: Icons.phone_outlined,
          prefix: const _IndiaPrefix(),
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(10),
          ],
          validator: (v) => RegExp(r'^\d{10}$').hasMatch((v ?? '').trim())
              ? null
              : 'Enter a 10-digit mobile number',
        ),
        const SizedBox(height: 14),
        _buildGlassField(
          controller: _passwordController,
          label: 'Password',
          hint: 'Create a password (min 8 characters)',
          icon: Icons.lock_outline_rounded,
          obscureText: _obscurePassword,
          suffixIcon: IconButton(
            icon: Icon(
              _obscurePassword
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined,
              size: 18,
              color: AppColors.muted,
            ),
            onPressed: () =>
                setState(() => _obscurePassword = !_obscurePassword),
          ),
          validator: PasswordPolicy.validate,
        ),
        PasswordRequirements(
          controller: _passwordController,
          textColor: AppColors.muted,
        ),
        const SizedBox(height: 14),
        _buildGlassField(
          controller: _confirmPasswordController,
          label: 'Confirm Password',
          hint: 'Re-enter your password',
          icon: Icons.lock_outline_rounded,
          obscureText: _obscureConfirmPassword,
          suffixIcon: IconButton(
            icon: Icon(
              _obscureConfirmPassword
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined,
              size: 18,
              color: AppColors.muted,
            ),
            onPressed: () => setState(
              () => _obscureConfirmPassword = !_obscureConfirmPassword,
            ),
          ),
          validator: (v) =>
              (v == null || v.isEmpty) ? 'Please confirm your password' : null,
        ),
        const SizedBox(height: 14),
        _buildGlassField(
          controller: _referralCodeController,
          label: 'Referral Code (Optional)',
          hint: 'Enter a referral code',
          icon: Icons.discount_outlined,
          readOnly: widget.initialReferralCode.trim().isNotEmpty,
        ),
      ],
    );
  }

  Widget _buildStepHeader({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: const Color(0xFFC8556A).withAlpha(30),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: const Color(0xFFC8556A).withAlpha(80),
              width: 1,
            ),
          ),
          child: Icon(icon, size: 20, color: const Color(0xFFC8556A)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontFamily: 'Plus Jakarta Sans',
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppColors.text,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: TextStyle(
                  fontFamily: 'Plus Jakarta Sans',
                  fontSize: 12,
                  color: AppColors.muted,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildGlassField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    TextInputType? keyboardType,
    bool obscureText = false,
    bool readOnly = false,
    Widget? suffixIcon,
    Widget? prefix,
    List<TextInputFormatter>? inputFormatters,
    ValueChanged<String>? onChanged,
    String? Function(String?)? validator,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontFamily: 'Plus Jakarta Sans',
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppColors.muted,
          ),
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
            child: TextFormField(
              controller: controller,
              obscureText: obscureText,
              keyboardType: keyboardType,
              inputFormatters: inputFormatters,
              readOnly: readOnly,
              style: TextStyle(
                fontFamily: 'Plus Jakarta Sans',
                fontSize: 14,
                color: AppColors.text,
              ),
              decoration: InputDecoration(
                hintText: hint,
                prefixIcon:
                    prefix ?? Icon(icon, size: 18, color: AppColors.muted),
                suffixIcon: suffixIcon,
                filled: true,
                fillColor: AppColors.line10,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: AppColors.line20, width: 1),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: AppColors.line20, width: 1),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(
                    color: Color(0xFFC8556A),
                    width: 1.5,
                  ),
                ),
                errorBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(
                    color: Color(0xFFB91C1C),
                    width: 1,
                  ),
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 14,
                ),
              ),
              onChanged: onChanged,
              validator: validator,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSubmitButton() {
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: ElevatedButton(
        onPressed: _isLoading || _isPhotoUploading || _isTransitioning
            ? null
            : _handleSubmit,
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFFC8556A),
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: _isLoading || _isPhotoUploading
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : Text(
                _isTransitioning ? 'Please wait...' : _submitButtonLabel,
                style: const TextStyle(
                  fontFamily: 'Plus Jakarta Sans',
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
      ),
    );
  }

  Widget _buildToggleLink() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          widget.isLogin
              ? "Don't have an account? "
              : 'Already have an account? ',
          style: TextStyle(
            fontFamily: 'Plus Jakarta Sans',
            fontSize: 13,
            color: AppColors.muted,
          ),
        ),
        GestureDetector(
          onTap: widget.onToggleMode,
          child: Text(
            widget.isLogin ? 'Sign Up' : 'Login',
            style: const TextStyle(
              fontFamily: 'Plus Jakarta Sans',
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Color(0xFFC8556A),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildModeToggle() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        GestureDetector(
          onTap: widget.isLogin ? null : widget.onToggleMode,
          child: Text(
            'Login',
            style: TextStyle(
              fontFamily: 'Plus Jakarta Sans',
              fontSize: 14,
              fontWeight: widget.isLogin ? FontWeight.w700 : FontWeight.w400,
              color: widget.isLogin ? const Color(0xFFC8556A) : AppColors.muted,
            ),
          ),
        ),
        const SizedBox(width: 24),
        GestureDetector(
          onTap: widget.isLogin ? widget.onToggleMode : null,
          child: Text(
            'Sign Up',
            style: TextStyle(
              fontFamily: 'Plus Jakarta Sans',
              fontSize: 14,
              fontWeight: !widget.isLogin ? FontWeight.w700 : FontWeight.w400,
              color: !widget.isLogin
                  ? const Color(0xFFC8556A)
                  : AppColors.muted,
            ),
          ),
        ),
      ],
    );
  }
}

// ─── Single-step OTP widget ───────────────────────────────────────────────────

class _SingleOtpWidget extends StatefulWidget {
  final VoidCallback onVerify;
  final VoidCallback onResend;
  final bool isLoading;
  final Future<String?> Function(String otp)? onVerifyWithOtp;

  const _SingleOtpWidget({
    required this.onVerify,
    required this.onResend,
    required this.isLoading,
  }) : onVerifyWithOtp = null;

  @override
  State<_SingleOtpWidget> createState() => _SingleOtpWidgetState();
}

class _SingleOtpWidgetState extends State<_SingleOtpWidget> {
  final List<TextEditingController> _controllers = List.generate(
    6,
    (_) => TextEditingController(),
  );
  final List<FocusNode> _focusNodes = List.generate(6, (_) => FocusNode());
  bool _verifying = false;

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    for (final n in _focusNodes) {
      n.dispose();
    }
    super.dispose();
  }

  void _verify() async {
    final otp = _controllers.map((c) => c.text).join();
    if (otp.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'Enter all 6 digits',
            style: TextStyle(fontFamily: 'Plus Jakarta Sans'),
          ),
          backgroundColor: const Color(0xFFB91C1C),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      );
      return;
    }
    setState(() => _verifying = true);
    if (widget.onVerifyWithOtp != null) {
      final error = await widget.onVerifyWithOtp!(otp);
      if (!mounted) return;
      setState(() => _verifying = false);
      if (error != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Invalid OTP: $error',
              style: const TextStyle(fontFamily: 'Plus Jakarta Sans'),
            ),
            backgroundColor: const Color(0xFFB91C1C),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        );
        return;
      }
    } else {
      await Future.delayed(const Duration(milliseconds: 900));
      if (!mounted) return;
      setState(() => _verifying = false);
    }
    widget.onVerify();
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.line5,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.line20, width: 1),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: List.generate(6, (i) {
                  return SizedBox(
                    width: 40,
                    height: 48,
                    child: TextFormField(
                      controller: _controllers[i],
                      focusNode: _focusNodes[i],
                      textAlign: TextAlign.center,
                      maxLength: 1,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      style: TextStyle(
                        fontFamily: 'Plus Jakarta Sans',
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: AppColors.text,
                      ),
                      decoration: InputDecoration(
                        counterText: '',
                        filled: true,
                        fillColor: AppColors.line10,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(
                            color: AppColors.line20,
                            width: 1,
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(
                            color: AppColors.line20,
                            width: 1,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(
                            color: Color(0xFFC8556A),
                            width: 1.5,
                          ),
                        ),
                        contentPadding: EdgeInsets.zero,
                      ),
                      onChanged: (val) {
                        if (val.isNotEmpty && i < 5) {
                          _focusNodes[i + 1].requestFocus();
                        } else if (val.isEmpty && i > 0) {
                          _focusNodes[i - 1].requestFocus();
                        }
                      },
                    ),
                  );
                }),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _verifying ? null : _verify,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFC8556A),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      child: _verifying
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text(
                              'Verify OTP',
                              style: TextStyle(
                                fontFamily: 'Plus Jakarta Sans',
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  TextButton(
                    onPressed: widget.onResend,
                    child: Text(
                      'Resend',
                      style: TextStyle(
                        fontFamily: 'Plus Jakarta Sans',
                        fontSize: 12,
                        color: AppColors.muted,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
