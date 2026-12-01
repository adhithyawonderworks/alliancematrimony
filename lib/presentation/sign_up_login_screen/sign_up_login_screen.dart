import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../routes/app_routes.dart';
import '../../services/app_localizations.dart';
import '../../services/notification_opt_in_service.dart';
import '../../services/supabase_service.dart';
import './widgets/auth_background_widget.dart';
import './widgets/auth_form_widget.dart';
import './widgets/language_selector_widget.dart';
import 'package:adithyamatrimony/theme/app_colors.dart';

class SignUpLoginScreen extends StatefulWidget {
  final String initialReferralCode;
  final String initialEmail;
  final bool startInSignup;
  final bool paidSignup;
  final bool completeProfile;

  const SignUpLoginScreen({
    super.key,
    this.initialReferralCode = '',
    this.initialEmail = '',
    this.startInSignup = false,
    this.paidSignup = false,
    this.completeProfile = false,
  });

  @override
  State<SignUpLoginScreen> createState() => _SignUpLoginScreenState();
}

class _SignUpLoginScreenState extends State<SignUpLoginScreen> {
  late bool _isLogin = widget.completeProfile
      ? SupabaseService.instance.currentUserId == null
      : !widget.startInSignup &&
            widget.initialReferralCode.trim().isEmpty &&
            !widget.paidSignup;
  late bool _resumeProfileCompletion = widget.completeProfile;
  bool _paidProfileCompletion = false;
  final AppLocalizations _localizations = AppLocalizations();

  @override
  void initState() {
    super.initState();
    _localizations.addListener(_onLanguageChanged);
    // Stay logged in: Supabase persists the session locally, so if a valid
    // session already exists we skip straight past the login screen.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_checkExistingSession());
    });
  }

  Future<void> _checkExistingSession() async {
    if (!mounted) return;
    if (Supabase.instance.client.auth.currentSession != null) {
      if (await SupabaseService.instance.hasProfileRecord()) {
        if (mounted) await _routeFromExistingProfile();
      } else {
        final paid = await _claimExistingMembership();
        if (widget.completeProfile && !paid && mounted) {
          _showMembershipClaimFailure();
        }
        if (mounted) {
          _startProfileCompletion(paid: paid);
        }
      }
    }
  }

  @override
  void dispose() {
    _localizations.removeListener(_onLanguageChanged);
    super.dispose();
  }

  void _onLanguageChanged() {
    if (mounted) setState(() {});
  }

  void _onAuthSuccess() {
    unawaited(_routeAfterAuthentication());
  }

  Future<void> _routeAfterAuthentication() async {
    if (!mounted) return;
    if (await SupabaseService.instance.hasProfileRecord()) {
      if (mounted) await _routeFromExistingProfile();
    } else {
      final paid = await _claimExistingMembership();
      if (widget.completeProfile && !paid && mounted) {
        _showMembershipClaimFailure();
      }
      if (mounted) {
        _startProfileCompletion(paid: paid);
      }
    }
  }

  Future<void> _routeFromExistingProfile() async {
    final user = Supabase.instance.client.auth.currentUser;
    final phone = (user?.userMetadata?['membership_phone'] ?? '').toString();
    await SupabaseService.instance.claimMembership(phone);
    if (mounted) _navigateToDiscover();
  }

  Future<bool> _claimExistingMembership() async {
    final user = Supabase.instance.client.auth.currentUser;
    final phone = (user?.userMetadata?['membership_phone'] ?? '').toString();
    return SupabaseService.instance.claimMembership(phone);
  }

  void _showMembershipClaimFailure() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Payment could not be verified yet. Your basic profile is saved; please retry payment or contact support.',
        ),
      ),
    );
  }

  void _navigateToDiscover() {
    context.go(AppRoutes.browseProfilesScreen);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final navigatorContext =
          appRouter.routerDelegate.navigatorKey.currentContext;
      final userId = SupabaseService.instance.currentUserId;
      if (navigatorContext != null && userId != null) {
        unawaited(
          NotificationOptInService.maybePromptAfterSignIn(
            navigatorContext,
            userId: userId,
          ),
        );
      }
    });
  }

  void _startProfileCompletion({bool paid = false}) {
    if (!mounted) return;
    setState(() {
      _resumeProfileCompletion = true;
      _paidProfileCompletion = paid;
      _isLogin = false;
    });
  }

  void _toggleMode() {
    setState(() => _isLogin = !_isLogin);
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final isTablet = size.width >= 600;

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Stack(
        children: [
          const AuthBackgroundWidget(),
          SafeArea(
            child: SingleChildScrollView(
              child: isTablet ? _buildTabletLayout() : _buildPhoneLayout(),
            ),
          ),
          if (_isLogin)
            SafeArea(
              child: Align(
                alignment: Alignment.topRight,
                child: IconButton(
                  tooltip: 'Search profile',
                  icon: const Icon(Icons.search_rounded),
                  onPressed: () => context.push(AppRoutes.guestProfileScreen),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildPhoneLayout() {
    return Column(
      children: [
        const SizedBox(height: 40),
        _buildLogoSection(),
        const SizedBox(height: 16),
        const LanguageSelectorWidget(),
        const SizedBox(height: 24),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: AuthFormWidget(
            isLogin: _isLogin,
            onToggleMode: _toggleMode,
            onAuthSuccess: _onAuthSuccess,
            initialReferralCode: widget.initialReferralCode,
            initialEmail: widget.initialEmail,
            paidSignup: widget.paidSignup || _paidProfileCompletion,
            resumeProfileCompletion: _resumeProfileCompletion,
            requireExistingAccount:
                widget.completeProfile &&
                SupabaseService.instance.currentUserId == null,
          ),
        ),
        const SizedBox(height: 100),
      ],
    );
  }

  Widget _buildTabletLayout() {
    return Center(
      child: SizedBox(
        width: 480,
        child: Column(
          children: [
            const SizedBox(height: 60),
            _buildLogoSection(),
            const SizedBox(height: 16),
            const LanguageSelectorWidget(),
            const SizedBox(height: 24),
            AuthFormWidget(
              isLogin: _isLogin,
              onToggleMode: _toggleMode,
              onAuthSuccess: _onAuthSuccess,
              initialReferralCode: widget.initialReferralCode,
              initialEmail: widget.initialEmail,
              paidSignup: widget.paidSignup || _paidProfileCompletion,
              resumeProfileCompletion: _resumeProfileCompletion,
              requireExistingAccount:
                  widget.completeProfile &&
                  SupabaseService.instance.currentUserId == null,
            ),
            const SizedBox(height: 60),
          ],
        ),
      ),
    );
  }

  Widget _buildLogoSection() {
    return Column(
      children: [
        // The icon PNG has a transparent margin with a dark glow fringe; scale
        // it past the box and clip to a rounded square to hide the outline.
        ClipRRect(
          borderRadius: BorderRadius.circular(17),
          child: SizedBox(
            width: 72,
            height: 72,
            child: Transform.scale(
              scale: 1.08,
              child: Image.asset(
                'assets/images/alliance_app_icon.png',
                fit: BoxFit.cover,
                semanticLabel: 'Alliance Matrimony',
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        RichText(
          text: TextSpan(
            children: [
              TextSpan(
                text: 'Alliance',
                style: TextStyle(
                  fontFamily: 'Plus Jakarta Sans',
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                  color: AppColors.text,
                ),
              ),
              const TextSpan(
                text: ' Matrimony',
                style: TextStyle(
                  fontFamily: 'Plus Jakarta Sans',
                  fontSize: 26,
                  fontWeight: FontWeight.w400,
                  color: Color(0xFFC8556A),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Text(
          _localizations.get('tagline'),
          style: TextStyle(
            fontFamily: 'Plus Jakarta Sans',
            fontSize: 13,
            color: AppColors.muted,
          ),
        ),
      ],
    );
  }
}
