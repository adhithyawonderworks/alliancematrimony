import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../core/nakshatra_names.dart';
import '../../core/profile_date_utils.dart';
import '../../services/supabase_service.dart';
import '../../services/app_localizations.dart';
import '../../widgets/photo_viewer.dart';
import '../../widgets/copy_profile_code.dart';
import '../../widgets/profile_action_helpers.dart';
import '../../widgets/report_user_bottom_sheet.dart';
import '../chat_screen/chat_conversation_screen.dart';
import 'browse_profiles_screen.dart';
import 'nakshatra_porutham_screen.dart';
import 'widgets/similar_profiles_section.dart';
import 'widgets/missing_information_request_widget.dart';

import 'package:adithyamatrimony/theme/app_colors.dart';

class ProfileDetailsScreen extends StatefulWidget {
  final MatrimonyProfile profile;
  final bool hasInterest;
  final bool isSaved;
  final VoidCallback onMessage;
  final VoidCallback? onSave;
  final Future<bool> Function(bool saved)? onSaveAsync;
  final Future<void> Function() onInterest;

  /// Set when opened from a received interest: shows Accept/Decline instead of
  /// the send/undo interest controls. Values: pending, accepted, declined.
  final String? receivedStatus;
  final Future<void> Function()? onAccept;
  final Future<void> Function()? onDecline;

  const ProfileDetailsScreen({
    super.key,
    required this.profile,
    required this.hasInterest,
    required this.onMessage,
    required this.onInterest,
    this.isSaved = false,
    this.onSave,
    this.onSaveAsync,
    this.receivedStatus,
    this.onAccept,
    this.onDecline,
  });

  @override
  State<ProfileDetailsScreen> createState() => _ProfileDetailsScreenState();
}

class _ProfileDetailsScreenState extends State<ProfileDetailsScreen> {
  late bool hasInterest = widget.hasInterest;
  late bool isSaved = widget.isSaved;
  bool _isRequestingCommunication = false;
  bool _isSaving = false;
  bool _communicationPolicyLoaded = false;
  String? _contactMembershipStatus;
  bool _communicationLoadFailed = false;
  bool _contactDetailsOptedIn = false;
  String? _contactDetailsRequestStatus;
  Map<String, dynamic>? _communicationDetails;
  List<String> _extraPhotos = [];
  String _drinkingStatus = '';
  String _smokingStatus = '';
  List<String> _ownedAssets = [];
  Map<String, dynamic> _profileDetails = {};
  String _bio = '';
  bool _bioLoadFailed = false;

  @override
  void initState() {
    super.initState();
    if (SupabaseService.instance.currentUserId != null) {
      _recordView();
    }
    if (!hasInterest && widget.receivedStatus == null) {
      SupabaseService.instance.hasSentInterest(profile.id).then((sent) {
        if (mounted && sent) setState(() => hasInterest = true);
      });
    }
    SupabaseService.instance.fetchProfileExtraPhotos(profile.id).then((urls) {
      if (mounted) setState(() => _extraPhotos = urls);
    });
    SupabaseService.instance.fetchProfileLifestyle(profile.id).then((details) {
      if (!mounted || details == null) return;
      setState(() {
        _drinkingStatus = (details['drinking_status'] ?? '').toString();
        _smokingStatus = (details['smoking_status'] ?? '').toString();
        _ownedAssets = ((details['owned_assets'] as List?) ?? const [])
            .whereType<String>()
            .toList();
      });
    });
    SupabaseService.instance.fetchDiscoverProfileDetails(profile.id).then((
      details,
    ) {
      if (!mounted || details == null) return;
      setState(() => _profileDetails = details);
    });
    _loadBio();
    _loadCommunicationAccess();
  }

  Future<void> _recordView() async {
    try {
      await SupabaseService.instance.recordProfileView(profile.id);
    } catch (error) {
      debugPrint('Could not record profile view: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not save this view for the search filter.'),
          ),
        );
      }
    }
  }

  Future<void> _loadBio() async {
    try {
      final bio = await SupabaseService.instance.fetchDiscoverProfileBio(
        profile.id,
      );
      if (mounted) {
        setState(() {
          _bio = bio ?? '';
          _bioLoadFailed = false;
        });
      }
    } catch (error) {
      debugPrint('Unable to load profile bio: $error');
      if (mounted) setState(() => _bioLoadFailed = true);
    }
  }

  Future<void> _loadCommunicationAccess() async {
    final service = SupabaseService.instance;
    if (mounted) {
      setState(() {
        _communicationPolicyLoaded = false;
        _communicationLoadFailed = false;
        _communicationDetails = null;
      });
    }
    try {
      final membershipStatus = await service.profileContactMembershipStatus(
        profile.id,
      );
      if (membershipStatus != 'eligible') {
        if (mounted) {
          setState(() {
            _contactMembershipStatus = membershipStatus;
            _communicationPolicyLoaded = true;
          });
        }
        return;
      }
      final optedIn = await service.profileAllowsContactDetails(profile.id);
      final requestStatus = optedIn
          ? null
          : await service.fetchContactDetailsRequestStatus(profile.id);
      if (!mounted) return;
      setState(() {
        _communicationPolicyLoaded = true;
        _contactMembershipStatus = membershipStatus;
        _contactDetailsOptedIn = optedIn;
        _contactDetailsRequestStatus = requestStatus;
      });
      if (optedIn || requestStatus == 'approved') {
        final details = await service.fetchProfileCommunicationDetails(
          profile.id,
        );
        if (mounted) setState(() => _communicationDetails = details);
      }
    } catch (error) {
      debugPrint('Could not load contact access: $error');
      if (mounted) {
        setState(() {
          _communicationPolicyLoaded = true;
          _communicationLoadFailed = true;
        });
      }
    }
  }

  Future<void> _requestCommunicationDetails() async {
    if (_isRequestingCommunication) return;
    setState(() => _isRequestingCommunication = true);
    final requestId = await SupabaseService.instance
        .requestProfileContactDetails(profile.id);
    if (!mounted) return;
    setState(() {
      _isRequestingCommunication = false;
      if (requestId != null) _contactDetailsRequestStatus = 'pending';
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          requestId == null
              ? 'Unable to request contact details. An active premium membership may be required.'
              : 'Your request was sent to the profile owner.',
        ),
      ),
    );
  }

  MatrimonyProfile get profile => widget.profile;
  VoidCallback get onMessage => widget.onMessage;
  VoidCallback? get onSave {
    if (widget.onSaveAsync != null) {
      return () async {
        if (_isSaving) return;
        setState(() => _isSaving = true);
        final next = !isSaved;
        final success = await widget.onSaveAsync!(next);
        if (!mounted) return;
        setState(() {
          _isSaving = false;
          if (success) isSaved = next;
        });
      };
    }
    return widget.onSave == null
        ? null
        : () {
            widget.onSave!();
            setState(() => isSaved = !isSaved);
          };
  }

  Future<void> onInterest() async {
    if (!hasInterest && widget.receivedStatus == null) {
      final saved = await saveProfileForAction(context, profile.id);
      if (!mounted || !saved) return;
      setState(() => isSaved = true);
    }
    await widget.onInterest();
    if (!mounted) return;
    final sent = await SupabaseService.instance.hasSentInterest(profile.id);
    if (mounted) setState(() => hasInterest = sent);
  }

  Future<void> _messageProfile() async {
    final saved = await saveProfileForAction(context, profile.id);
    if (!mounted || !saved) return;
    setState(() => isSaved = true);
    onMessage();
  }

  Future<void> _openSimilarProfile(MatrimonyProfile candidate) async {
    final service = SupabaseService.instance;
    Set<String> savedIds;
    try {
      savedIds = await service.fetchSavedProfileIds(throwOnError: true);
    } catch (error) {
      debugPrint('Could not open similar profile: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Unable to open profile. Try again.')),
        );
      }
      return;
    }
    if (!mounted) return;
    final saved = savedIds.contains(candidate.id);
    await Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        builder: (detailsContext) => ProfileDetailsScreen(
          profile: candidate,
          hasInterest: false,
          isSaved: saved,
          onMessage: () => openDiscoverProfileChat(detailsContext, candidate),
          onSaveAsync: (next) async {
            final success = await service.setProfileSaved(
              candidate.id,
              saved: next,
            );
            if (detailsContext.mounted && !success) {
              ScaffoldMessenger.of(detailsContext).showSnackBar(
                const SnackBar(
                  content: Text('Unable to update saved profile.'),
                ),
              );
            }
            return success;
          },
          onInterest: () async {
            final sent = await service.hasSentInterest(candidate.id);
            final success = sent
                ? await service.withdrawInterest(candidate.id)
                : await service.sendInterest(candidate.id);
            if (!detailsContext.mounted) return;
            ScaffoldMessenger.of(detailsContext).showSnackBar(
              SnackBar(
                content: Text(
                  success
                      ? sent
                            ? 'Interest withdrawn'
                            : 'Interest sent'
                      : 'Unable to update interest.',
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  static Color get _background => AppColors.bg;
  static Color get _surface => AppColors.surface;
  static Color get _surfaceRaised =>
      AppColors.isLight ? AppColors.surfaceAlt : const Color(0xFF281D2B);
  static const _accent = Color(0xFFC8556A);
  static const _warmAccent = Color(0xFFE8A87C);
  static Color get _primaryText => AppColors.text;
  static Color get _mutedText => AppColors.muted;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _background,
      body: CustomScrollView(
        slivers: [
          _buildPhotoHeader(context),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 116),
            sliver: SliverList.list(
              children: [
                _buildProfileSummary(),
                if (_bioLoadFailed)
                  TextButton(
                    onPressed: _loadBio,
                    child: Text(AppLocalizations().get('bio_load_error')),
                  ),
                _buildSection(
                  AppLocalizations().get('about_me'),
                  Icons.person_outline_rounded,
                  [
                    if (!_bioLoadFailed) (AppLocalizations().get('bio'), _bio),
                    ('Gender', profile.gender),
                    ('Age', profile.age > 0 ? '${profile.age} years' : ''),
                    ('Height', _formatHeight(profile.heightCm)),
                    ('Weight', profile.weightKg),
                    ('Marital status', profile.maritalStatus),
                    ('Mother tongue', profile.motherTongue),
                    ('Looking for', profile.lookingFor),
                    ('Profile managed by', _profileManagedBy),
                    ('Profile code', profile.profileCode),
                    ('Drinking', _drinkingStatus),
                    ('Smoking', _smokingStatus),
                  ],
                ),
                _buildSection(
                  'Religious Details',
                  Icons.auto_awesome_outlined,
                  [
                    ('Religion', profile.religion),
                    ('Community', profile.caste),
                    ('Complexion', profile.complexion),
                    ('Place of birth', _birthPlace),
                  ],
                ),
                _buildSection('Astrology Details', Icons.nights_stay_outlined, [
                  ('Date of birth', _profileDetail('dob')),
                  (
                    'Birth time',
                    formatBirthTime12Hour(
                      _profileDetail('horoscope_birth_time'),
                    ),
                  ),
                  ('Birth place', _profileDetail('horoscope_birth_place')),
                  ('Birth star', localizedStar(profile.horoscopeStar)),
                  ('Rasi', profile.horoscopeRasi),
                ]),
                OutlinedButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => NakshatraPoruthamScreen(
                        profileStar: profile.horoscopeStar,
                        profileGender: profile.gender,
                        loadOwnProfile: SupabaseService.instance.fetchProfile,
                      ),
                    ),
                  ),
                  icon: const Icon(Icons.nights_stay_outlined),
                  label: const Text('Check Nakshatra Porutham'),
                ),
                if (profile.horoscopeStar.isNotEmpty ||
                    profile.horoscopeRasi.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(
                      'Astrology information is for reference. Consult an astrologer independently for a full reading.',
                      style: TextStyle(
                        fontFamily: 'Plus Jakarta Sans',
                        fontSize: 12,
                        color: AppColors.muted,
                      ),
                    ),
                  ),
                _buildSection('Education & Career', Icons.school_outlined, [
                  ('Education', profile.education),
                  ('School', profile.schoolName),
                  ('College', profile.collegeName),
                  ('University', profile.universityName),
                  ('Occupation', profile.job),
                  ('Yearly income', profile.yearlyIncome),
                ]),
                _buildSection('Current Location', Icons.location_on_outlined, [
                  ('Current location', profile.currentCity),
                  ('Permanent location', profile.place),
                  ('Permanent city', _profileDetail('city')),
                  ('Permanent state', _profileDetail('state_name')),
                  (
                    'Current and permanent location are the same',
                    _profileDetails['current_city_same_as_primary_address'] ==
                            true
                        ? 'Yes'
                        : '',
                  ),
                  ('Time at current location', _profileDetail('stay_duration')),
                  (
                    'Reason for current location',
                    _profileDetail('stay_reason'),
                  ),
                  (
                    'Time at permanent location',
                    _profileDetail('primary_address_stay_period'),
                  ),
                ]),
                _buildSection(
                  'Family Details',
                  Icons.family_restroom_rounded,
                  _familyRows,
                ),
                _buildSection(
                  'Partner Preferences',
                  Icons.favorite_border_rounded,
                  [
                    ('Age range', _partnerAgeRange),
                    ('Height', _partnerHeightRange),
                    ('Gender', _profileDetail('partner_gender')),
                    (
                      'Marital status',
                      _profileDetail('partner_marital_status'),
                    ),
                    ('Religion', _partnerReligion),
                    (
                      'Community',
                      _profileDetail('partner_religion_mode') ==
                              'religion_caste'
                          ? _profileDetail('partner_caste')
                          : '',
                    ),
                    ('Location', _profileDetail('partner_place')),
                    (
                      'Location preference',
                      _profileDetail('partner_location_mode'),
                    ),
                    ('State', _profileDetail('partner_state')),
                    ('District', _profileDetail('partner_district')),
                    ('Country', _profileDetail('partner_country')),
                    ('Mother tongue', _profileDetail('partner_language')),
                    ('Other languages', _profileDetail('partner_languages')),
                  ],
                ),
                if (_ownedAssets.isNotEmpty)
                  _buildSection('Assets owned', Icons.home_outlined, [
                    ('Assets', _ownedAssets.join(', ')),
                  ]),
                if (_extraPhotos.isNotEmpty) _buildExtraPhotos(),
                _buildCommunicationDetails(),
                _buildMissingInformationWidget(),
                SimilarProfilesSection(
                  profile: profile,
                  onView: _openSimilarProfile,
                  onChat: (candidate) async {
                    if (!await saveProfileForAction(context, candidate.id)) {
                      return;
                    }
                    if (context.mounted) {
                      await openDiscoverProfileChat(context, candidate);
                    }
                  },
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: _buildBottomActions(context),
      ),
    );
  }

  String get _birthPlace => [
    profile.birthCity,
    profile.birthDistrict,
    profile.birthState,
  ].where((part) => part.trim().isNotEmpty).join(', ');

  String _formatHeight(String heightCm) {
    final cm = double.tryParse(
      heightCm.trim().replaceAll(RegExp(r'[^0-9.]'), ''),
    );
    if (cm == null || cm <= 0) return heightCm;
    final totalInches = (cm / 2.54).round();
    final feet = totalInches ~/ 12;
    final inches = totalInches % 12;
    return '$heightCm ($feet\'$inches\")';
  }

  String _profileDetail(String key) =>
      (_profileDetails[key] ?? '').toString().trim();

  String get _profileManagedBy {
    switch (_profileDetail('profile_managed_by')) {
      case 'father':
        return 'Father';
      case 'mother':
        return 'Mother';
      case 'sibling':
        return 'Sibling';
      case 'self':
        return 'Self';
      default:
        return '';
    }
  }

  String get _partnerAgeRange {
    final range = _profileDetail('partner_age_range');
    if (range.isNotEmpty) return range;
    return [
      _profileDetail('partner_age_min'),
      _profileDetail('partner_age_max'),
    ].where((value) => value.isNotEmpty).join(' - ');
  }

  String get _partnerHeightRange {
    final range = _profileDetail('partner_height_range');
    if (range.isNotEmpty) return range;
    final centimeters = _profileDetail('partner_height_cm');
    final feet = _profileDetail('partner_height_feet');
    final inches = _profileDetail('partner_height_inches');
    return [
      if (centimeters.isNotEmpty) '$centimeters cm',
      if (feet.isNotEmpty) '$feet ft${inches.isNotEmpty ? ' $inches in' : ''}',
    ].join(' / ');
  }

  String get _partnerReligion =>
      _profileDetail('partner_religion_mode') == 'any_religion'
      ? 'No preference'
      : _profileDetail('partner_religion');

  List<(String, String)> get _familyRows {
    final hasStructuredParentDetails =
        _profileDetail('father_name').isNotEmpty ||
        _profileDetail('father_horoscope_star').isNotEmpty ||
        _profileDetail('father_job').isNotEmpty ||
        _profileDetails['father_is_deceased'] == true ||
        _profileDetail('mother_name').isNotEmpty ||
        _profileDetail('mother_horoscope_star').isNotEmpty ||
        _profileDetail('mother_job').isNotEmpty ||
        _profileDetails['mother_is_deceased'] == true;
    final rows = <(String, String)>[];
    if (hasStructuredParentDetails) {
      rows.addAll([
        ("Father's Name", _profileDetail('father_name')),
        ("Father's Birth Star", _profileDetail('father_horoscope_star')),
        ("Father's Occupation", _profileDetail('father_job')),
        (
          "Father's Status",
          _profileDetails['father_is_deceased'] == true ? 'Passed away' : '',
        ),
        ("Mother's Name", _profileDetail('mother_name')),
        ("Mother's Birth Star", _profileDetail('mother_horoscope_star')),
        ("Mother's Occupation", _profileDetail('mother_job')),
        (
          "Mother's Status",
          _profileDetails['mother_is_deceased'] == true ? 'Passed away' : '',
        ),
      ]);
    } else {
      rows.addAll([
        ("Parents' Name", _profileDetail('parents_name')),
        ("Parents' Occupation", _profileDetail('parents_job')),
      ]);
    }
    final siblings = _profileDetails['siblings'];
    if (siblings is List) {
      var index = 0;
      for (final item in siblings.whereType<Map>()) {
        final details = <String>[
          if ((item['name'] ?? '').toString().trim().isNotEmpty)
            item['name'].toString(),
          if ((item['birthStar'] ?? '').toString().trim().isNotEmpty)
            'Birth star: ${item['birthStar']}',
          if (item['isMarried'] == true) 'Married',
          if ((item['job'] ?? '').toString().trim().isNotEmpty)
            'Occupation: ${item['job']}',
          if (item['hasChildren'] == true) 'Has children',
        ];
        if (details.isEmpty) continue;
        index++;
        rows.add((
          '${(item['relationship'] ?? 'Sibling').toString()} $index',
          details.join(' · '),
        ));
      }
    }
    return rows;
  }

  Widget _buildExtraPhotos() {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'More photos',
            style: TextStyle(
              fontFamily: 'Plus Jakarta Sans',
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: _primaryText,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Tap a photo to view it full screen',
            style: TextStyle(
              fontFamily: 'Plus Jakarta Sans',
              fontSize: 12,
              color: _mutedText,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final url in _extraPhotos)
                GestureDetector(
                  onTap: () => showPhotoViewer(
                    context,
                    CachedNetworkImageProvider(url),
                    onReport: () => _reportPhoto(context, url),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: CachedNetworkImage(
                      imageUrl: url,
                      width: 96,
                      height: 96,
                      fit: BoxFit.cover,
                      memCacheWidth: 288,
                      maxWidthDiskCache: 288,
                      placeholder: (_, __) =>
                          ColoredBox(color: AppColors.surfaceHigh),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCommunicationDetails() {
    final details = _communicationDetails;
    final isRevealed = details != null;
    final rows = <(String, String)>[
      ('Email', (details?['email'] ?? '').toString()),
      ('Phone', (details?['phone'] ?? '').toString()),
      ('Address', (details?['address'] ?? '').toString()),
    ];
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.contact_phone_outlined, size: 19, color: _warmAccent),
              SizedBox(width: 9),
              Expanded(
                child: Text(
                  'Communication Details',
                  style: TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: _primaryText,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (final row in rows)
            _detailRow(
              row.$1,
              isRevealed && row.$2.isNotEmpty ? row.$2 : 'Protected',
            ),
          if (!_communicationPolicyLoaded)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: LinearProgressIndicator(),
            )
          else if (_communicationLoadFailed)
            TextButton(
              onPressed: _loadCommunicationAccess,
              child: const Text('Could not load contact access. Retry'),
            )
          else if (_contactMembershipStatus == 'viewer_not_paid')
            const Text(
              'An active paid membership is required to view contact details.',
            )
          else if (_contactMembershipStatus == 'owner_not_paid')
            const Text('Contact details are available only for paid profiles.')
          else if (_contactDetailsOptedIn && _communicationDetails == null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'The profile owner allows contact details to be shown to premium members.',
                style: TextStyle(
                  fontFamily: 'Plus Jakarta Sans',
                  fontSize: 12,
                  color: _mutedText,
                ),
              ),
            )
          else if (_contactDetailsRequestStatus == 'approved' &&
              _communicationDetails == null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'Your request was approved. An active premium membership is required to view these details.',
                style: TextStyle(
                  fontFamily: 'Plus Jakarta Sans',
                  fontSize: 12,
                  color: _mutedText,
                ),
              ),
            )
          else if (!_contactDetailsOptedIn &&
              _contactDetailsRequestStatus == 'pending')
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'Your request is waiting for the profile owner.',
                style: TextStyle(
                  fontFamily: 'Plus Jakarta Sans',
                  fontSize: 12,
                  color: _mutedText,
                ),
              ),
            )
          else if (!_contactDetailsOptedIn)
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _isRequestingCommunication
                    ? null
                    : _requestCommunicationDetails,
                icon: _isRequestingCommunication
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.visibility_outlined),
                label: const Text('Request reveal details'),
                style: FilledButton.styleFrom(
                  backgroundColor: _accent,
                  foregroundColor: Colors.white,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildPhotoHeader(BuildContext context) {
    final expandedHeight = (MediaQuery.sizeOf(context).height * 0.58).clamp(
      280.0,
      480.0,
    );
    final topPadding = MediaQuery.paddingOf(context).top;
    return SliverAppBar(
      pinned: true,
      expandedHeight: expandedHeight,
      backgroundColor: _surface,
      leading: IconButton(
        tooltip: 'Back',
        onPressed: () => Navigator.of(context).maybePop(),
        icon: const Icon(Icons.arrow_back_rounded),
        style: IconButton.styleFrom(
          foregroundColor: Colors.white,
          backgroundColor: Colors.black54,
        ),
      ),
      actions: [
        PopupMenuButton<String>(
          tooltip: 'Profile options',
          color: _surface,
          icon: const CircleAvatar(
            backgroundColor: Colors.black54,
            child: Icon(Icons.more_vert_rounded, color: Colors.white),
          ),
          onSelected: (action) {
            if (action == 'reveal_photos') {
              showPhotoRevealDialog(context, profile.id);
            } else if (action == 'report') {
              ReportUserBottomSheet.show(
                context,
                reportedUserId: profile.id,
                reportedUserName: profile.displayName,
              );
            }
          },
          itemBuilder: (_) => const [
            PopupMenuItem(
              value: 'reveal_photos',
              child: Text('Reveal my photos'),
            ),
            PopupMenuItem(value: 'report', child: Text('Report profile')),
          ],
        ),
      ],
      flexibleSpace: LayoutBuilder(
        builder: (context, constraints) {
          final collapsed =
              (1 -
                      (constraints.maxHeight - topPadding - kToolbarHeight) /
                          (expandedHeight - kToolbarHeight))
                  .clamp(0.0, 1.0);
          return FlexibleSpaceBar(
            centerTitle: true,
            titlePadding: const EdgeInsets.fromLTRB(72, 0, 72, 16),
            expandedTitleScale: 1.15,
            collapseMode: MediaQuery.of(context).disableAnimations
                ? CollapseMode.none
                : CollapseMode.parallax,
            title: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    profile.displayName,
                    key: const ValueKey('profile-header-name'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Color.lerp(Colors.white, _primaryText, collapsed),
                      fontFamily: 'Plus Jakarta Sans',
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (profile.isVerified) ...[
                  const SizedBox(width: 5),
                  const Tooltip(
                    message: 'Photo accepted',
                    child: Icon(
                      Icons.verified_rounded,
                      color: Color(0xFF4ADE80),
                      size: 16,
                    ),
                  ),
                ],
              ],
            ),
            background: _buildHeaderPhoto(context),
          );
        },
      ),
    );
  }

  Widget _buildHeaderPhoto(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(
          color: _surfaceRaised,
          child: profile.imageUrl.isEmpty
              ? Icon(Icons.person_rounded, size: 96, color: _mutedText)
              : GestureDetector(
                  onTap: () {
                    if (_extraPhotos.isNotEmpty) {
                      _showPhotoGallery(context);
                    } else {
                      showPhotoViewer(
                        context,
                        CachedNetworkImageProvider(profile.imageUrl),
                        onReport: () => _reportPhoto(context, profile.imageUrl),
                      );
                    }
                  },
                  child: CachedNetworkImage(
                    imageUrl: profile.imageUrl,
                    fit: BoxFit.cover,
                    placeholder: (_, __) =>
                        const Center(child: CircularProgressIndicator()),
                    errorWidget: (_, __, ___) =>
                        Icon(Icons.person_rounded, size: 96, color: _mutedText),
                  ),
                ),
        ),
        const IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.black38, Colors.transparent, Colors.black87],
              ),
            ),
          ),
        ),
        if (_extraPhotos.isNotEmpty)
          Positioned(
            right: 16,
            bottom: 16,
            child: IgnorePointer(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.photo_library_outlined,
                      size: 14,
                      color: Colors.white,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${_extraPhotos.length + 1}',
                      style: const TextStyle(color: Colors.white),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  Map<String, String> _getMissingFields() {
    final missing = <String, String>{};

    // Check basic info fields
    if (_bio.trim().isEmpty) missing['Bio'] = 'Tell about yourself';
    if (profile.education.isEmpty)
      missing['Education'] = 'Your educational background';
    if (profile.job.isEmpty) missing['Occupation'] = 'Your profession/job';
    if (profile.yearlyIncome.isEmpty)
      missing['Annual Income'] = 'Your income range';
    if (profile.collegeName.isEmpty && profile.schoolName.isEmpty) {
      missing['School/College'] = 'Educational institutions';
    }

    // Check family info
    if (_profileDetail('parents_name').isEmpty &&
        _profileDetail('father_name').isEmpty &&
        _profileDetail('mother_name').isEmpty) {
      missing["Parents' Info"] = "Your parents' details";
    }

    // Check lifestyle
    if (_drinkingStatus.isEmpty)
      missing['Drinking Habits'] = 'Your drinking preference';
    if (_smokingStatus.isEmpty)
      missing['Smoking Habits'] = 'Your smoking preference';

    // Check additional photos
    if (_extraPhotos.isEmpty)
      missing['More Photos'] = 'Additional photos of yourself';

    // Check partner preferences
    if (_partnerAgeRange.isEmpty) {
      missing['Partner Age'] = 'Preferred partner age';
    }
    if (_profileDetail('partner_religion').isEmpty &&
        _profileDetail('partner_religion_mode') != 'any_religion') {
      missing['Partner Religion'] = 'Religious preferences';
    }

    return missing;
  }

  Widget _buildMissingInformationWidget() {
    final missingFields = _getMissingFields();

    if (missingFields.isEmpty) {
      return const SizedBox.shrink();
    }

    return MissingInformationRequestWidget(
      profileUserId: profile.id,
      profileDisplayName: profile.displayName,
      missingFields: missingFields,
      onRequestSent: () {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Profile owner will get a notification to complete their profile',
              ),
              duration: Duration(seconds: 3),
            ),
          );
        }
      },
    );
  }

  Widget _buildProfileSummary() {
    return Container(
      margin: const EdgeInsets.only(top: 12, bottom: 14),
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.line10),
      ),
      child: Column(
        children: [
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              if (profile.age > 0) _heroTag('${profile.age} years'),
              if (profile.profileCode.isNotEmpty)
                CopyProfileCode(
                  code: profile.profileCode,
                  label: 'ID: ${profile.profileCode}',
                  style: TextStyle(fontSize: 11, color: _primaryText),
                ),
              if (profile.place.isNotEmpty) _heroTag(profile.place),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _quickAction(
                  icon: Icons.chat_bubble_outline_rounded,
                  label: 'Message',
                  color: _warmAccent,
                  onTap: _messageProfile,
                ),
              ),
              if (widget.receivedStatus == null)
                Expanded(
                  child: _quickAction(
                    icon: Icons.favorite_border_rounded,
                    label: hasInterest ? 'Undo interest' : 'Interest',
                    color: _accent,
                    onTap: () => onInterest(),
                  ),
                ),
              if (onSave != null)
                Expanded(
                  child: _quickAction(
                    icon: isSaved
                        ? Icons.bookmark_rounded
                        : Icons.bookmark_border_rounded,
                    label: isSaved ? 'Saved' : 'Save',
                    color: isSaved ? const Color(0xFFF5D76E) : _warmAccent,
                    onTap: onSave,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  void _showPhotoGallery(BuildContext context) {
    final allPhotos = [profile.imageUrl, ..._extraPhotos];
    showPhotoGallery(
      context,
      allPhotos.map((url) => CachedNetworkImageProvider(url)).toList(),
      onReport: (index) => _reportPhoto(context, allPhotos[index]),
    );
  }

  void _reportPhoto(BuildContext context, String url) {
    ReportUserBottomSheet.show(
      context,
      reportedUserId: profile.id,
      reportedUserName: profile.displayName,
      photoPath: SupabaseService.instance.profilePhotoObjectPath(url),
    );
  }

  Widget _heroTag(String label) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: _surfaceRaised,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: AppColors.line10),
    ),
    child: Text(
      label,
      style: TextStyle(
        fontFamily: 'Plus Jakarta Sans',
        fontSize: 11,
        color: _primaryText,
      ),
    ),
  );

  Widget _quickAction({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback? onTap,
  }) => TextButton(
    onPressed: onTap,
    style: TextButton.styleFrom(foregroundColor: color),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 22),
        const SizedBox(height: 4),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontFamily: 'Plus Jakarta Sans', fontSize: 11),
        ),
      ],
    ),
  );

  Widget _buildSection(
    String title,
    IconData icon,
    List<(String, String)> rows,
  ) {
    final visibleRows = rows
        .where((row) => row.$2.trim().isNotEmpty)
        .toList(growable: false);
    if (visibleRows.isEmpty) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 19, color: _warmAccent),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: _primaryText,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ...visibleRows.map((row) => _detailRow(row.$1, row.$2)),
        ],
      ),
    );
  }

  Widget _detailRow(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 9),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontFamily: 'Plus Jakarta Sans',
            fontSize: 12,
            color: _mutedText,
          ),
        ),
        const SizedBox(height: 4),
        if (label == 'Profile code')
          CopyProfileCode(
            code: value,
            label: value,
            style: TextStyle(
              fontFamily: 'Plus Jakarta Sans',
              fontSize: 15,
              color: _primaryText,
            ),
          )
        else
          Text(
            value,
            style: TextStyle(
              fontFamily: 'Plus Jakarta Sans',
              fontSize: 15,
              color: _primaryText,
            ),
          ),
      ],
    ),
  );

  Widget _buildBottomActions(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
    decoration: BoxDecoration(
      color: _surface,
      border: Border(top: BorderSide(color: AppColors.line10)),
      borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withAlpha(70),
          blurRadius: 18,
          offset: const Offset(0, -5),
        ),
      ],
    ),
    child: widget.receivedStatus != null
        ? _buildReceivedActions(context)
        : Row(
            children: [
              Expanded(
                child: Text(
                  hasInterest ? 'You have shown interest' : 'Interested?',
                  style: TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: _primaryText,
                  ),
                ),
              ),
              Expanded(
                flex: 2,
                child: FilledButton(
                  onPressed: () async {
                    await onInterest();
                    if (context.mounted) Navigator.of(context).pop();
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: _accent,
                    disabledBackgroundColor: _surfaceRaised,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(
                    hasInterest ? 'Undo interest' : 'Express interest',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filledTonal(
                tooltip: 'Message',
                onPressed: _messageProfile,
                style: IconButton.styleFrom(
                  foregroundColor: _warmAccent,
                  backgroundColor: _surfaceRaised,
                ),
                icon: const Icon(Icons.chat_bubble_outline_rounded),
              ),
            ],
          ),
  );

  Widget _buildReceivedActions(BuildContext context) {
    final status = widget.receivedStatus;
    final name = profile.displayName;
    if (status != 'pending') {
      return Row(
        children: [
          Expanded(
            child: Text(
              status == 'accepted'
                  ? 'You accepted $name\'s interest'
                  : 'You declined $name\'s interest',
              style: TextStyle(
                fontFamily: 'Plus Jakarta Sans',
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: _primaryText,
              ),
            ),
          ),
          IconButton.filledTonal(
            tooltip: 'Message',
            onPressed: _messageProfile,
            style: IconButton.styleFrom(
              foregroundColor: _warmAccent,
              backgroundColor: _surfaceRaised,
            ),
            icon: const Icon(Icons.chat_bubble_outline_rounded),
          ),
        ],
      );
    }
    return Row(
      children: [
        Expanded(
          child: OutlinedButton(
            onPressed: () async {
              await widget.onDecline?.call();
              if (context.mounted) Navigator.of(context).pop();
            },
            style: OutlinedButton.styleFrom(
              foregroundColor: _mutedText,
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: const Text('Decline'),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 2,
          child: FilledButton(
            onPressed: () async {
              await widget.onAccept?.call();
              if (context.mounted) Navigator.of(context).pop();
            },
            style: FilledButton.styleFrom(
              backgroundColor: _accent,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: const Text('Accept interest'),
          ),
        ),
      ],
    );
  }
}
