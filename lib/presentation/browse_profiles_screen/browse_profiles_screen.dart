import '../../core/partner_preference_matching.dart';
import '../../core/profile_filter.dart';
import '../../core/profile_recommendation.dart';
import '../../widgets/partner_match_comparison.dart';
import '../../widgets/paid_messaging_alert.dart';
import 'dart:convert';
import 'dart:ui';

import 'package:flutter/material.dart';
import '../../widgets/notification_bell_button.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/guest_profile_link.dart';

import '../../routes/app_routes.dart';
import '../../services/supabase_service.dart';
import '../../core/profile_relationship_data.dart';
import '../../core/profile_date_utils.dart';
import '../../core/religion_caste_data.dart';
import '../../widgets/empty_state_widget.dart';
import './widgets/browse_filter_chips_widget.dart';
import './widgets/profile_card_widget.dart';
import './profile_details_screen.dart';
import './profile_search_screen.dart';
import '../chat_screen/chat_conversation_screen.dart';
import 'package:adithyamatrimony/theme/app_colors.dart';

String _withUnit(String value, String unit) {
  final trimmed = value.trim();
  if (trimmed.isEmpty || trimmed.toLowerCase().endsWith(unit)) return trimmed;
  return '$trimmed $unit';
}

class MatrimonyProfile {
  final String id;
  final String firstName;
  final String maskedLastName;
  final int age;
  final String maritalStatus;
  final String lookingFor;
  final String job;
  final String yearlyIncome;
  final String place;
  final String heightCm;
  final String weightKg;
  final String religion;
  final String gender;
  final String caste;
  final String imageUrl;
  final String semanticLabel;
  final bool isVerified;
  final bool isNew;
  final String education;
  final String motherTongue;
  final String horoscopeStar;
  final String horoscopeRasi;
  final String complexion;
  final String currentCity;
  final String schoolName;
  final String collegeName;
  final String universityName;
  final String district;
  final String birthCity;
  final String birthDistrict;
  final String birthState;
  final bool addressVerified;
  final bool isOnline;
  final DateTime? createdAt;
  final String profileCode;

  const MatrimonyProfile({
    required this.id,
    required this.firstName,
    required this.maskedLastName,
    required this.age,
    required this.maritalStatus,
    this.lookingFor = kDefaultLookingFor,
    required this.job,
    required this.yearlyIncome,
    required this.place,
    required this.heightCm,
    required this.weightKg,
    required this.religion,
    required this.gender,
    required this.caste,
    required this.imageUrl,
    required this.semanticLabel,
    required this.isVerified,
    required this.isNew,
    required this.education,
    required this.motherTongue,
    required this.horoscopeStar,
    required this.horoscopeRasi,
    required this.complexion,
    required this.currentCity,
    required this.schoolName,
    required this.collegeName,
    required this.universityName,
    this.district = '',
    required this.birthCity,
    required this.birthDistrict,
    required this.birthState,
    required this.addressVerified,
    this.isOnline = false,
    this.createdAt,
    this.profileCode = '',
  });

  String get displayName =>
      maskedLastName.isEmpty ? firstName : '$firstName $maskedLastName';

  String get shareText => guestProfileShareText(profileCode);

  factory MatrimonyProfile.fromMap(Map<String, dynamic> map) {
    final lastName = (map['last_name'] ?? '').toString();
    final storedAge = int.tryParse((map['age'] ?? '').toString()) ?? 0;
    final dob = (map['dob'] ?? '').toString();
    return MatrimonyProfile(
      id: (map['user_id'] ?? '').toString(),
      firstName: (map['first_name'] ?? '').toString(),
      maskedLastName: lastName,
      age: storedAge > 0 ? storedAge : profileAgeFromDateOfBirth(dob) ?? 0,
      maritalStatus: (map['marital_status'] ?? '').toString(),
      lookingFor: (map['looking_for'] ?? kDefaultLookingFor).toString(),
      job: (map['job'] ?? '').toString(),
      yearlyIncome: (map['yearly_income'] ?? '').toString(),
      place: (map['place'] ?? '').toString(),
      heightCm: _withUnit((map['height_cm'] ?? '').toString(), 'cm'),
      weightKg: _withUnit((map['weight_kg'] ?? '').toString(), 'kg'),
      religion: (map['religion'] ?? '').toString(),
      gender: (map['gender'] ?? '').toString(),
      caste: (map['caste'] ?? '').toString(),
      imageUrl: (map['image_url'] ?? '').toString(),
      semanticLabel: 'Profile photo of ${(map['first_name'] ?? 'member')}',
      isVerified: map['is_verified'] == true,
      isNew:
          DateTime.tryParse(
            (map['created_at'] ?? '').toString(),
          )?.isAfter(DateTime.now().subtract(const Duration(days: 14))) ??
          false,
      education: (map['education'] ?? '').toString(),
      motherTongue: (map['mother_tongue'] ?? '').toString(),
      horoscopeStar: (map['horoscope_star'] ?? '').toString(),
      horoscopeRasi: (map['horoscope_rasi'] ?? '').toString(),
      complexion: (map['complexion'] ?? '').toString(),
      currentCity: (map['current_city'] ?? '').toString(),
      schoolName: (map['school_name'] ?? '').toString(),
      collegeName: (map['college_name'] ?? '').toString(),
      universityName: (map['university_name'] ?? '').toString(),
      district: (map['district'] ?? '').toString(),
      birthCity: (map['birth_city'] ?? '').toString(),
      birthDistrict: (map['birth_district'] ?? '').toString(),
      birthState: (map['birth_state'] ?? '').toString(),
      addressVerified: map['address_verified'] == true,
      isOnline: map['is_online'] == true,
      createdAt: DateTime.tryParse((map['created_at'] ?? '').toString()),
      profileCode: (map['profile_code'] ?? '').toString(),
    );
  }
}

class BrowseProfilesScreen extends StatefulWidget {
  const BrowseProfilesScreen({super.key});

  /// Bumped when the Discover tab is tapped so the list resets to all profiles.
  static final ValueNotifier<int> discoverTapped = ValueNotifier<int>(0);

  @override
  State<BrowseProfilesScreen> createState() => _BrowseProfilesScreenState();
}

class _BrowseProfilesScreenState extends State<BrowseProfilesScreen> {
  // TODO: Replace with [Riverpod/Bloc] for production
  bool _isLoading = true;
  bool _showSearchBar = false;
  bool _recommendedOnly = true;
  bool _savedOnly = false;
  RangeValues _ageRange = const RangeValues(18, 60);
  String _activeFilter = 'All';
  String _religionFilter = _anyOption;
  String _casteFilter = _anyOption;
  String _maritalFilter = 'Single';
  String _educationFilter = 'Any';
  String _locationFilter = '';
  String _searchQuery = '';
  Set<String> _savedProfileIds = {};
  Set<String> _sentInterestIds = {};
  Map<String, dynamic> _myPreferences = {};
  static const String _anyOption = 'Any';
  static const List<String> _filterOptions = ['All', 'New', 'Verified'];
  List<MatrimonyProfile> _profiles = [];
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();

  // ignore: unused_field
  static const List<Map<String, dynamic>> _profileMaps = [
    {
      'id': 'p001',
      'firstName': 'Kavitha',
      'maskedLastName': 'Subramaniam',
      'age': 26,
      'job': 'Software Engineer',
      'place': 'Chennai, Tamil Nadu',
      'heightCm': '163 cm',
      'religion': 'Hindu',
      'caste': 'Brahmin',
      'imageUrl':
          'https://img.rocket.new/generatedImages/rocket_gen_img_19205d2aa-1763296356182.png',
      'semanticLabel':
          'Young Indian woman with long dark hair smiling warmly in professional attire',
      'isVerified': true,
      'isNew': false,
      'education': 'B.Tech Computer Science',
      'motherTongue': 'Tamil',
    },
    {
      'id': 'p002',
      'firstName': 'Ananya',
      'maskedLastName': 'Krishnamurthy',
      'age': 24,
      'job': 'Doctor (MBBS)',
      'place': 'Bengaluru, Karnataka',
      'heightCm': '158 cm',
      'religion': 'Hindu',
      'caste': 'Vellalar',
      'imageUrl':
          'https://img.rocket.new/generatedImages/rocket_gen_img_11024eed6-1773839583061.png',
      'semanticLabel':
          'South Indian woman in traditional saree with floral jewelry smiling',
      'isVerified': true,
      'isNew': true,
      'education': 'MBBS, MD',
      'motherTongue': 'Kannada',
    },
    {
      'id': 'p003',
      'firstName': 'Deepika',
      'maskedLastName': 'Narayanan',
      'age': 28,
      'job': 'Bank Manager',
      'place': 'Coimbatore, Tamil Nadu',
      'heightCm': '160 cm',
      'religion': 'Hindu',
      'caste': 'Mudaliar',
      'imageUrl':
          'https://img.rocket.new/generatedImages/rocket_gen_img_1bfc4a653-1763295413296.png',
      'semanticLabel':
          'Indian woman in formal office wear with confident expression',
      'isVerified': false,
      'isNew': false,
      'education': 'MBA Finance',
      'motherTongue': 'Tamil',
    },
    {
      'id': 'p004',
      'firstName': 'Meenakshi',
      'maskedLastName': 'Venkataraman',
      'age': 25,
      'job': 'Teacher',
      'place': 'Madurai, Tamil Nadu',
      'heightCm': '155 cm',
      'religion': 'Hindu',
      'caste': 'Nadar',
      'imageUrl':
          'https://images.unsplash.com/photo-1697312929925-9746319ae875',
      'semanticLabel':
          'Young Indian woman with traditional bindi and earrings in garden setting',
      'isVerified': true,
      'isNew': true,
      'education': 'B.Ed, M.A. Literature',
      'motherTongue': 'Tamil',
    },
    {
      'id': 'p005',
      'firstName': 'Preethi',
      'maskedLastName': 'Balasubramanian',
      'age': 27,
      'job': 'Data Analyst',
      'place': 'Hyderabad, Telangana',
      'heightCm': '162 cm',
      'religion': 'Hindu',
      'caste': 'Chettiar',
      'imageUrl':
          'https://img.rocket.new/generatedImages/rocket_gen_img_14b3a32aa-1772054739413.png',
      'semanticLabel':
          'Professional Indian woman at laptop smiling in modern office',
      'isVerified': true,
      'isNew': false,
      'education': 'B.Sc Statistics, MS Data Science',
      'motherTongue': 'Telugu',
    },
    {
      'id': 'p006',
      'firstName': 'Saranya',
      'maskedLastName': 'Chandrasekaran',
      'age': 23,
      'job': 'Chartered Accountant',
      'place': 'Trichy, Tamil Nadu',
      'heightCm': '157 cm',
      'religion': 'Hindu',
      'caste': 'Pillai',
      'imageUrl':
          'https://images.unsplash.com/photo-1614855918624-d184f79a112a',
      'semanticLabel':
          'Indian woman in traditional silk saree with gold jewelry at temple',
      'isVerified': false,
      'isNew': true,
      'education': 'B.Com, CA Final',
      'motherTongue': 'Tamil',
    },
    {
      'id': 'p007',
      'firstName': 'Nithya',
      'maskedLastName': 'Raghunathan',
      'age': 29,
      'job': 'Civil Engineer',
      'place': 'Pune, Maharashtra',
      'heightCm': '165 cm',
      'religion': 'Hindu',
      'caste': 'Iyengar',
      'imageUrl':
          'https://images.unsplash.com/photo-1675018996213-dab82e090a2e',
      'semanticLabel':
          'Indian woman in casual western wear smiling outdoors in sunny setting',
      'isVerified': true,
      'isNew': false,
      'education': 'B.E. Civil Engineering',
      'motherTongue': 'Tamil',
    },
    {
      'id': 'p008',
      'firstName': 'Lavanya',
      'maskedLastName': 'Parthasarathy',
      'age': 26,
      'job': 'Pharmacist',
      'place': 'Kochi, Kerala',
      'heightCm': '159 cm',
      'religion': 'Hindu',
      'caste': 'Nair',
      'imageUrl':
          'https://images.unsplash.com/photo-1604247618324-3656e0c5b24b',
      'semanticLabel':
          'Young South Indian woman with jasmine flowers in hair wearing kurta',
      'isVerified': true,
      'isNew': true,
      'education': 'B.Pharm',
      'motherTongue': 'Malayalam',
    },
  ];

  @override
  void initState() {
    super.initState();
    SupabaseService.instance.savedProfileChanges.addListener(_onSavedChanged);
    BrowseProfilesScreen.discoverTapped.addListener(_showAllProfiles);
    _restoreFilters();
    _loadProfiles();
  }

  void _onSavedChanged() {
    final change = SupabaseService.instance.savedProfileChanges.value;
    if (change == null || !mounted) return;
    setState(() {
      if (change.saved) {
        _savedProfileIds.add(change.id);
      } else {
        _savedProfileIds.remove(change.id);
      }
    });
  }

  double get _minAge =>
      (_myPreferences['gender'] ?? '').toString().toLowerCase() == 'female'
      ? 21
      : 18;

  void _showAllProfiles() {
    if (!mounted) return;
    setState(() {
      _savedOnly = false;
      _recommendedOnly = true;
      _activeFilter = 'All';
      _religionFilter = _anyOption;
      _casteFilter = _anyOption;
      _maritalFilter = 'Single';
      _educationFilter = _anyOption;
      _locationFilter = '';
      _ageRange = RangeValues(_minAge, 60);
      _showSearchBar = false;
      _searchQuery = '';
      _searchController.clear();
      _searchFocusNode.unfocus();
    });
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
    _saveFilters();
    _loadProfiles();
  }

  String get _filtersKey =>
      'browse_filters_${SupabaseService.instance.currentUserId ?? 'anon'}';

  Future<void> _saveFilters() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _filtersKey,
      jsonEncode({
        'filter': _activeFilter,
        'religion': _religionFilter,
        'caste': _casteFilter,
        'marital': _maritalFilter,
        'education': _educationFilter,
        'location': _locationFilter,
        'ageStart': _ageRange.start,
        'ageEnd': _ageRange.end,
      }),
    );
  }

  Future<void> _restoreFilters() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_filtersKey);
      if (raw == null || !mounted) return;
      final saved = jsonDecode(raw) as Map<String, dynamic>;
      final filter = saved['filter'] as String?;
      setState(() {
        if (filter != null && _filterOptions.contains(filter)) {
          _activeFilter = filter;
        }
        _religionFilter = saved['religion'] as String? ?? _religionFilter;
        _casteFilter = saved['caste'] as String? ?? _casteFilter;
        _maritalFilter = saved['marital'] as String? ?? _maritalFilter;
        final education = saved['education'] as String?;
        if (education != null && kEducationFilterOptions.contains(education)) {
          _educationFilter = education;
        }
        _locationFilter = saved['location'] as String? ?? _locationFilter;
        final start = (saved['ageStart'] as num?)?.toDouble();
        final end = (saved['ageEnd'] as num?)?.toDouble();
        if (start != null && end != null && start <= end) {
          _ageRange = RangeValues(
            start.clamp(_minAge, 60),
            end.clamp(_minAge, 60),
          );
        }
      });
    } catch (_) {
      // Corrupt saved filters are ignored; defaults apply.
    }
  }

  Future<void> _loadProfiles() async {
    final service = SupabaseService.instance;
    final results = await Future.wait([
      service.discoverProfiles(),
      service.fetchSavedProfileIds(),
      service.fetchSentInterestIds(),
      service.fetchProfile(),
    ]);
    if (!mounted) return;
    setState(() {
      _profiles = (results[0] as List<Map<String, dynamic>>)
          .map(MatrimonyProfile.fromMap)
          .where((profile) => profile.id.isNotEmpty)
          .toList();
      _savedProfileIds = results[1] as Set<String>;
      _sentInterestIds = results[2] as Set<String>;
      _myPreferences = results[3] as Map<String, dynamic>? ?? {};
      if (_ageRange.start < _minAge) {
        _ageRange = RangeValues(
          _minAge,
          _ageRange.end < _minAge ? 60 : _ageRange.end,
        );
      }
      _isLoading = false;
    });
    _maybeShowPhotoNudge();
  }

  bool _photoNudgeChecked = false;

  String get _photoNudgeKey =>
      'photo_nudge_next_${SupabaseService.instance.currentUserId ?? 'anon'}';

  /// Asks members with a single photo to add more; "Remind me" snoozes it for
  /// 2 days, after which the prompt appears again until more photos exist.
  Future<void> _maybeShowPhotoNudge() async {
    if (_photoNudgeChecked || _myPreferences.isEmpty) return;
    _photoNudgeChecked = true;
    final extras = _myPreferences['extra_photo_paths'];
    if (extras is List && extras.isNotEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final next = prefs.getInt(_photoNudgeKey) ?? 0;
      if (DateTime.now().millisecondsSinceEpoch < next) return;
      if (!mounted) return;
      final addNow = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Add more photos'),
          content: const Text(
            'Your profile has only 1 photo. Profiles with more photos get '
            'more interests. Add a few now to stand out!',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Remind me in 2 days'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Add photos'),
            ),
          ],
        ),
      );
      await prefs.setInt(
        _photoNudgeKey,
        DateTime.now().add(const Duration(days: 2)).millisecondsSinceEpoch,
      );
      if (addNow == true && mounted) {
        context.go(AppRoutes.myProfileScreen);
      }
    } catch (_) {
      // The reminder is best effort; never block browsing.
    }
  }

  int _recommendationScore(MatrimonyProfile profile) {
    var score = 0;
    final religion = (_myPreferences['partner_religion'] ?? '').toString();
    final place = (_myPreferences['partner_place'] ?? '').toString();
    final ageRange = (_myPreferences['partner_age_range'] ?? '').toString();
    if (religion.isNotEmpty &&
        profile.religion.toLowerCase() == religion.toLowerCase()) {
      score += 3;
    }
    if (place.isNotEmpty &&
        profile.place.toLowerCase().contains(place.toLowerCase())) {
      score += 2;
    }
    final ages = RegExp(
      r'\d+',
    ).allMatches(ageRange).map((match) => int.parse(match.group(0)!)).toList();
    if (ages.length >= 2 && profile.age >= ages[0] && profile.age <= ages[1]) {
      score += 2;
    }
    if (profile.isVerified) score++;
    final ownStar = (_myPreferences['horoscope_star'] ?? '')
        .toString()
        .trim()
        .toLowerCase();
    if (ownStar.isNotEmpty &&
        profile.horoscopeStar.trim().toLowerCase() == ownStar) {
      score += 3;
    }
    return score;
  }

  Future<void> _toggleSaved(MatrimonyProfile profile) async {
    final willSave = !_savedProfileIds.contains(profile.id);
    final success = await SupabaseService.instance.setProfileSaved(
      profile.id,
      saved: willSave,
    );
    if (!mounted || !success) return;
    setState(() {
      if (willSave) {
        _savedProfileIds.add(profile.id);
      } else {
        _savedProfileIds.remove(profile.id);
      }
    });
  }

  Future<bool> _sendInterest(MatrimonyProfile profile) async {
    if (_sentInterestIds.contains(profile.id)) {
      return _withdrawInterest(profile);
    }
    final success = await SupabaseService.instance.sendInterest(profile.id);
    if (!mounted) return false;
    if (success) {
      setState(() => _sentInterestIds.add(profile.id));
      final messenger = ScaffoldMessenger.of(context);
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(
          content: const Text('Interest sent'),
          duration: const Duration(seconds: 3),
          persist: false,
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () => _withdrawInterest(profile),
          ),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to send interest. Try again.')),
      );
    }
    return success;
  }

  Future<bool> _withdrawInterest(MatrimonyProfile profile) async {
    final withdrawn = await SupabaseService.instance.withdrawInterest(
      profile.id,
    );
    if (!mounted) return false;
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    if (withdrawn) {
      setState(() => _sentInterestIds.remove(profile.id));
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Interest withdrawn'),
          duration: Duration(seconds: 2),
        ),
      );
    } else {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Unable to undo this interest.'),
          duration: Duration(seconds: 3),
        ),
      );
    }
    return withdrawn;
  }

  Future<void> _openProfileChat(MatrimonyProfile profile) async {
    final service = SupabaseService.instance;
    final status = await service.requestChat(profile.id);
    if (!mounted) return;
    if (status == 'not_paid') {
      await showPaidMessagingAlert(context);
      return;
    }
    if (status == 'pending') {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Message request sent.')));
      return;
    }
    if (status != 'accepted') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to send a message request.')),
      );
      return;
    }
    final conversationId = await service.getOrCreateConversation(profile.id);
    if (!mounted || conversationId == null) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ChatConversationScreen(
          conversationId: conversationId,
          name: profile.displayName,
          avatarUrl: profile.imageUrl,
          isOnline: false,
          otherUserId: profile.id,
        ),
      ),
    );
  }

  void _openSearchScreen() {
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(builder: (_) => const ProfileSearchScreen()),
    );
  }

  @override
  void dispose() {
    SupabaseService.instance.savedProfileChanges.removeListener(
      _onSavedChanged,
    );
    BrowseProfilesScreen.discoverTapped.removeListener(_showAllProfiles);
    _scrollController.dispose();
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  List<MatrimonyProfile> get _filteredProfiles {
    final query = _searchQuery.trim().toLowerCase();
    final ownGender = (_myPreferences['gender'] ?? '').toString().toLowerCase();
    final requiredGender = switch (ownGender) {
      'male' => 'female',
      'female' => 'male',
      _ => '',
    };
    final discoveryPrefs = discoveryPreferences(_myPreferences);
    final religionMode =
        (discoveryPrefs['partner_religion_mode'] ?? 'any_religion').toString();
    final preferredReligions = (discoveryPrefs['partner_religion'] ?? '')
        .toString()
        .split(',')
        .map((religion) => religion.trim().toLowerCase())
        .where((religion) => religion.isNotEmpty)
        .toSet();
    Iterable<MatrimonyProfile> results = _profiles.where((profile) {
      if (requiredGender.isNotEmpty &&
          profile.gender.toLowerCase() != requiredGender) {
        return false;
      }
      final ownLookingFor =
          (_myPreferences['looking_for'] ?? kDefaultLookingFor)
              .toString()
              .toLowerCase();
      if (profile.lookingFor.toLowerCase() != ownLookingFor) return false;
      if (religionMode != 'any_religion' && preferredReligions.isNotEmpty) {
        final profileReligions = profile.religion
            .split(',')
            .map((religion) => religion.trim().toLowerCase())
            .where((religion) => religion.isNotEmpty);
        if (!profileReligions.any(preferredReligions.contains)) return false;
      }
      return true;
    });

    int? preferenceMatch(MatrimonyProfile profile) =>
        partnerPreferenceMatchPercent(
          candidate: PartnerMatchProfile(
            age: profile.age,
            maritalStatus: profile.maritalStatus,
            religion: profile.religion,
            caste: profile.caste,
            place: profile.place,
            heightCm: profile.heightCm,
          ),
          preferences: discoveryPrefs,
        );

    if (_savedOnly) {
      results = results.where(
        (profile) => _savedProfileIds.contains(profile.id),
      );
    }

    results = results.where(
      (profile) => profileMatchesFilter(
        FilterableProfile(
          age: profile.age,
          firstName: profile.firstName,
          displayName: profile.displayName,
          job: profile.job,
          place: profile.place,
          currentCity: profile.currentCity,
          birthCity: profile.birthCity,
          birthDistrict: profile.birthDistrict,
          birthState: profile.birthState,
          religion: profile.religion,
          caste: profile.caste,
          education: profile.education,
          collegeName: profile.collegeName,
          universityName: profile.universityName,
          motherTongue: profile.motherTongue,
          maritalStatus: profile.maritalStatus,
          isNew: profile.isNew,
          isVerified: profile.isVerified,
        ),
        ProfileFilterCriteria(
          ageMin: _ageRange.start,
          ageMax: _ageRange.end,
          ageLowerBound: _minAge,
          education: _educationFilter,
          location: _locationFilter,
          religion: _religionFilter,
          caste: _casteFilter,
          maritalStatus: _maritalFilter,
          query: query,
          activeFilter: _activeFilter,
        ),
      ),
    );

    final profiles = results.toList();
    if (_recommendedOnly && !_savedOnly) {
      return selectRecommendationPool(
        profiles,
        preferenceMatch: preferenceMatch,
        score: _recommendationScore,
      );
    }
    return profiles.where((profile) {
      final match = preferenceMatch(profile);
      return match == null || match == 100;
    }).toList();
  }

  void _showFilterSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      isScrollControlled: true,
      useSafeArea: true,
      // The shell's floating nav bar would otherwise cover the Apply button.
      useRootNavigator: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        final maxSheetHeight = MediaQuery.sizeOf(sheetContext).height * 0.88;
        var selectedAgeRange = RangeValues(
          _ageRange.start < _minAge ? _minAge : _ageRange.start,
          _ageRange.end,
        );
        var selectedFilter = _activeFilter;
        var selectedReligion = _religionFilter;
        var selectedCaste = _casteFilter;
        var selectedMarital = _maritalFilter;
        var selectedEducation = _educationFilter;
        var showMoreOptions = false;
        final locationController = TextEditingController(text: _locationFilter);
        return StatefulBuilder(
          builder: (sheetContext, setModalState) => ConstrainedBox(
            constraints: BoxConstraints(maxHeight: maxSheetHeight),
            child: Column(
              mainAxisSize: MainAxisSize.max,
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Browse Filters',
                            style: TextStyle(
                              fontFamily: 'Plus Jakarta Sans',
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: AppColors.text,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            'Age ${selectedAgeRange.start.round()} - ${selectedAgeRange.end.round()}',
                            style: TextStyle(
                              fontFamily: 'Plus Jakarta Sans',
                              color: AppColors.textSoft,
                            ),
                          ),
                          RangeSlider(
                            values: selectedAgeRange,
                            min: _minAge,
                            max: 60,
                            divisions: (60 - _minAge).round(),
                            activeColor: const Color(0xFFC8556A),
                            onChanged: (value) =>
                                setModalState(() => selectedAgeRange = value),
                          ),
                          Wrap(
                            spacing: 8,
                            runSpacing: 10,
                            children: _filterOptions.map((filter) {
                              final isSelected = selectedFilter == filter;
                              return ChoiceChip(
                                label: Text(
                                  filter,
                                  style: TextStyle(
                                    fontFamily: 'Plus Jakarta Sans',
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: isSelected
                                        ? Colors.white
                                        : AppColors.muted,
                                  ),
                                ),
                                selected: isSelected,
                                onSelected: (_) => setModalState(
                                  () => selectedFilter = filter,
                                ),
                                backgroundColor: AppColors.surfaceHigh,
                                selectedColor: const Color(0xFFC8556A),
                                side: BorderSide(
                                  color: isSelected
                                      ? const Color(0xFFC8556A)
                                      : AppColors.line20,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                ),
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 14),
                          if (showMoreOptions) ...[
                            _filterDropdown(
                              label: 'Religion',
                              value: selectedReligion,
                              options: [_anyOption, ...kReligions],
                              onChanged: (v) => setModalState(() {
                                selectedReligion = v;
                                selectedCaste = _anyOption;
                              }),
                            ),
                            _searchableFilterField(
                              label: 'Caste',
                              value: selectedCaste,
                              options: [
                                _anyOption,
                                ...?kCastesByReligion[selectedReligion],
                              ],
                              onChanged: (v) =>
                                  setModalState(() => selectedCaste = v),
                            ),
                            _filterDropdown(
                              label: 'Marital status',
                              value: selectedMarital,
                              options: [_anyOption, ...kMaritalStatuses],
                              onChanged: (v) =>
                                  setModalState(() => selectedMarital = v),
                            ),
                            _filterDropdown(
                              label: 'Education',
                              value: selectedEducation,
                              options: kEducationFilterOptions,
                              onChanged: (v) =>
                                  setModalState(() => selectedEducation = v),
                            ),
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: TextField(
                                controller: locationController,
                                textInputAction: TextInputAction.done,
                                style: TextStyle(
                                  fontFamily: 'Plus Jakarta Sans',
                                  fontSize: 14,
                                  color: AppColors.text,
                                ),
                                decoration: InputDecoration(
                                  labelText:
                                      'Location (city, district or state)',
                                  labelStyle: TextStyle(color: AppColors.muted),
                                  prefixIcon: Icon(
                                    Icons.location_on_outlined,
                                    color: AppColors.muted2,
                                  ),
                                  filled: true,
                                  fillColor: AppColors.line10,
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: BorderSide(
                                      color: AppColors.line20,
                                    ),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: BorderSide(
                                      color: AppColors.line20,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextButton.icon(
                        onPressed: () => setModalState(
                          () => showMoreOptions = !showMoreOptions,
                        ),
                        icon: Icon(
                          showMoreOptions
                              ? Icons.expand_less_rounded
                              : Icons.tune_rounded,
                        ),
                        label: Text(
                          showMoreOptions
                              ? 'Fewer filter options'
                              : 'More filter options',
                        ),
                      ),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: () {
                            setState(() {
                              _ageRange = selectedAgeRange;
                              _activeFilter = selectedFilter;
                              _religionFilter = selectedReligion;
                              _casteFilter = selectedCaste;
                              _maritalFilter = selectedMarital;
                              _educationFilter = selectedEducation;
                              _locationFilter = locationController.text.trim();
                            });
                            _saveFilters();
                            Navigator.pop(sheetContext);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFC8556A),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: const Text(
                            'Apply filters',
                            style: TextStyle(
                              fontFamily: 'Plus Jakarta Sans',
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _searchableFilterField({
    required String label,
    required String value,
    required List<String> options,
    required ValueChanged<String> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Autocomplete<String>(
        initialValue: TextEditingValue(text: value),
        optionsBuilder: (text) {
          final query = text.text.trim().toLowerCase();
          if (query.isEmpty) return const Iterable<String>.empty();
          return options.where(
            (option) => option.toLowerCase().contains(query),
          );
        },
        onSelected: onChanged,
        fieldViewBuilder: (context, controller, focusNode, onSubmitted) =>
            TextField(
              controller: controller,
              focusNode: focusNode,
              onSubmitted: (_) => onSubmitted(),
              style: TextStyle(
                fontFamily: 'Plus Jakarta Sans',
                fontSize: 14,
                color: AppColors.text,
              ),
              decoration: InputDecoration(
                labelText: label,
                hintText: 'Search caste',
                labelStyle: TextStyle(color: AppColors.muted),
                prefixIcon: Icon(Icons.search_rounded, color: AppColors.muted2),
                filled: true,
                fillColor: AppColors.surfaceAlt,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: AppColors.line20),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: AppColors.line20),
                ),
              ),
            ),
        optionsViewBuilder: (context, onSelected, suggestions) => Align(
          alignment: Alignment.topLeft,
          child: Material(
            color: AppColors.surface,
            elevation: 6,
            borderRadius: BorderRadius.circular(12),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 220),
              child: ListView(
                padding: EdgeInsets.zero,
                shrinkWrap: true,
                children: [
                  for (final option in suggestions)
                    ListTile(
                      dense: true,
                      title: Text(
                        option,
                        style: TextStyle(color: AppColors.text),
                      ),
                      onTap: () => onSelected(option),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _filterDropdown({
    required String label,
    required String value,
    required List<String> options,
    required ValueChanged<String> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: DropdownButtonFormField<String>(
        // initialValue is only read once, so re-key when the value or
        // options change (e.g. caste after the religion changes).
        key: ValueKey('$label|$value|${options.length}'),
        initialValue: options.contains(value) ? value : _anyOption,
        isExpanded: true,
        dropdownColor: AppColors.surfaceHigh,
        style: TextStyle(
          fontFamily: 'Plus Jakarta Sans',
          fontSize: 14,
          color: AppColors.text,
        ),
        decoration: InputDecoration(
          labelText: label,
          labelStyle: TextStyle(color: AppColors.muted),
          filled: true,
          fillColor: AppColors.line10,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: AppColors.line20),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: AppColors.line20),
          ),
        ),
        items: options
            .map((o) => DropdownMenuItem(value: o, child: Text(o)))
            .toList(),
        onChanged: (v) {
          if (v != null) onChanged(v);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: RefreshIndicator(
        color: const Color(0xFFC8556A),
        backgroundColor: AppColors.surface,
        onRefresh: () async {
          await _loadProfiles();
        },
        child: CustomScrollView(
          controller: _scrollController,
          slivers: [
            _buildGlassAppBar(),
            SliverToBoxAdapter(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                    child: SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<String>(
                        segments: const [
                          ButtonSegment(
                            value: 'recommended',
                            icon: Icon(Icons.auto_awesome_rounded, size: 17),
                            label: Text('Recommended'),
                          ),
                          ButtonSegment(
                            value: 'saved',
                            icon: Icon(Icons.bookmark_rounded, size: 17),
                            label: Text('Saved'),
                          ),
                        ],
                        selected: {_savedOnly ? 'saved' : 'recommended'},
                        showSelectedIcon: false,
                        onSelectionChanged: (selection) => setState(() {
                          _savedOnly = selection.first == 'saved';
                          _recommendedOnly = !_savedOnly;
                        }),
                        style: ButtonStyle(
                          foregroundColor: WidgetStateProperty.resolveWith(
                            (states) => states.contains(WidgetState.selected)
                                ? Colors.white
                                : AppColors.textSoft,
                          ),
                          backgroundColor: WidgetStateProperty.resolveWith(
                            (states) => states.contains(WidgetState.selected)
                                ? const Color(0xFFC8556A)
                                : AppColors.surface,
                          ),
                          side: WidgetStateProperty.all(
                            BorderSide(color: AppColors.border),
                          ),
                        ),
                      ),
                    ),
                  ),
                  BrowseFilterChipsWidget(
                    activeFilter: _activeFilter,
                    onFilterChanged: (f) {
                      setState(() => _activeFilter = f);
                      _saveFilters();
                    },
                  ),
                ],
              ),
            ),
            if (_showSearchBar)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.line20, width: 1),
                    ),
                    child: TextField(
                      controller: _searchController,
                      focusNode: _searchFocusNode,
                      onChanged: (value) {
                        setState(() => _searchQuery = value);
                      },
                      style: TextStyle(
                        fontFamily: 'Plus Jakarta Sans',
                        fontSize: 14,
                        color: AppColors.text,
                      ),
                      decoration: InputDecoration(
                        hintText: 'Search by name, job, city or community',
                        hintStyle: TextStyle(
                          fontFamily: 'Plus Jakarta Sans',
                          fontSize: 13,
                          color: AppColors.muted,
                        ),
                        prefixIcon: const Icon(
                          Icons.search_rounded,
                          color: Color(0xFFC8556A),
                        ),
                        suffixIcon: _searchQuery.isNotEmpty
                            ? IconButton(
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() => _searchQuery = '');
                                },
                                icon: Icon(
                                  Icons.close_rounded,
                                  color: AppColors.muted,
                                ),
                              )
                            : null,
                        border: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 14,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            if (_isLoading)
              _buildSkeletonProfiles()
            else if (_filteredProfiles.isEmpty)
              SliverFillRemaining(
                child: EmptyStateWidget(
                  icon: Icons.favorite_border_rounded,
                  title: 'No profiles found',
                  subtitle:
                      'Try adjusting your filters or search to find more compatible matches',
                  ctaLabel: 'Clear Filters',
                  onCta: () {
                    setState(() {
                      _activeFilter = 'All';
                      _religionFilter = _anyOption;
                      _casteFilter = _anyOption;
                      _maritalFilter = 'Single';
                      _educationFilter = _anyOption;
                      _locationFilter = '';
                      _ageRange = RangeValues(_minAge, 60);
                      _searchQuery = '';
                      _searchController.clear();
                    });
                    _saveFilters();
                  },
                ),
              )
            else
              _buildProfileList(),
          ],
        ),
      ),
    );
  }

  Widget _buildGlassAppBar() {
    return SliverAppBar(
      pinned: true,
      backgroundColor: Colors.transparent,
      flexibleSpace: ClipRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 6.0, sigmaY: 6.0),
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.bg.withAlpha(179),
              border: Border(
                bottom: BorderSide(color: AppColors.line10, width: 1),
              ),
            ),
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Row(
                      children: [
                        Image.asset(
                          'assets/images/alliance_app_icon.png',
                          width: 34,
                          height: 34,
                          fit: BoxFit.contain,
                          semanticLabel: 'Alliance Matrimony',
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              'Alliance Matrimony',
                              maxLines: 1,
                              style: TextStyle(
                                fontFamily: 'Plus Jakarta Sans',
                                fontSize: 26,
                                fontWeight: FontWeight.w800,
                                color: AppColors.text,
                              ),
                            ),
                          ),
                        ),
                        const NotificationBellButton(),
                      ],
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        IconButton(
                          tooltip: 'Daily recommendations',
                          icon: Icon(
                            Icons.swipe_rounded,
                            color: AppColors.text,
                            size: 22,
                          ),
                          onPressed: () => context.push(
                            AppRoutes.dailyRecommendationsScreen,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Live activity',
                          icon: Icon(
                            Icons.bolt_rounded,
                            color: AppColors.text,
                            size: 22,
                          ),
                          onPressed: () =>
                              context.push(AppRoutes.liveActivityScreen),
                        ),
                        IconButton(
                          tooltip: 'Search profiles',
                          icon: Icon(
                            Icons.search_rounded,
                            color: AppColors.text,
                            size: 22,
                          ),
                          onPressed: _openSearchScreen,
                        ),
                        IconButton(
                          tooltip: 'Filters',
                          icon: Icon(
                            Icons.tune_rounded,
                            color: AppColors.text,
                            size: 22,
                          ),
                          onPressed: _showFilterSheet,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
      toolbarHeight: 114,
    );
  }

  Widget _buildProfileList() {
    final profiles = _filteredProfiles;
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate((context, index) {
          final profile = profiles[index % profiles.length];
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Column(
              children: [
                if (_recommendedOnly &&
                    index > 0 &&
                    index % profiles.length == 0)
                  Padding(
                    key: ValueKey('recommendation-cycle-$index'),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: const Text('Showing recommendations again'),
                  ),
                _AnimatedProfileCard(
                  index: index,
                  profile: profile,
                  matchCheckAction: PartnerMatchCheckButton(
                    viewer: MatchComparisonProfile.fromMap(
                      _myPreferences,
                      name: 'Your profile',
                    ),
                    candidate: MatchComparisonProfile(
                      name: profile.displayName,
                      imageUrl: profile.imageUrl,
                      age: profile.age,
                      maritalStatus: profile.maritalStatus,
                      religion: profile.religion,
                      caste: profile.caste,
                      gender: profile.gender,
                      motherTongue: profile.motherTongue,
                      place: profile.place.isNotEmpty
                          ? profile.place
                          : profile.currentCity,
                      heightCm: profile.heightCm,
                    ),
                    loadCandidatePreferences: () => SupabaseService.instance
                        .fetchPartnerPreferenceDetails(profile.id),
                    isSaved: _savedProfileIds.contains(profile.id),
                    onSave: () async {
                      if (_savedProfileIds.contains(profile.id)) return true;
                      final saved = await SupabaseService.instance
                          .setProfileSaved(profile.id, saved: true);
                      if (mounted && saved) {
                        setState(() => _savedProfileIds.add(profile.id));
                      }
                      return saved;
                    },
                  ),
                  hasInterest: _sentInterestIds.contains(profile.id),
                  isSaved: _savedProfileIds.contains(profile.id),
                  onInterest: () async {
                    await _sendInterest(profile);
                  },
                  onTap: () => Navigator.of(context, rootNavigator: true).push(
                    MaterialPageRoute<void>(
                      builder: (_) => ProfileDetailsScreen(
                        profile: profile,
                        hasInterest: _sentInterestIds.contains(profile.id),
                        isSaved: _savedProfileIds.contains(profile.id),
                        onMessage: () => _openProfileChat(profile),
                        onSave: () => _toggleSaved(profile),
                        onInterest: () async {
                          await _sendInterest(profile);
                        },
                      ),
                    ),
                  ),
                  onSave: () => _toggleSaved(profile),
                  onChat: () => _openProfileChat(profile),
                  onBlock: () async {
                    final success = await SupabaseService.instance.blockUser(
                      profile.id,
                    );
                    if (!mounted || !context.mounted) return;
                    if (success) {
                      setState(
                        () => _profiles.removeWhere(
                          (item) => item.id == profile.id,
                        ),
                      );
                    }
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          success
                              ? 'Profile blocked'
                              : 'Unable to block profile',
                        ),
                      ),
                    );
                  },
                  onHide: () async {
                    final success = await SupabaseService.instance.hideProfile(
                      profile.id,
                    );
                    if (!mounted || !context.mounted) return;
                    if (success) {
                      setState(
                        () => _profiles.removeWhere(
                          (item) => item.id == profile.id,
                        ),
                      );
                    }
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          success
                              ? 'Profile hidden. Reveal it from Hidden Profiles in Settings.'
                              : 'Unable to hide profile. Try again.',
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          );
        }, childCount: _recommendedOnly ? null : profiles.length),
      ),
    );
  }

  Widget _buildSkeletonProfiles() {
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, index) => Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Container(
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  LayoutBuilder(
                    builder: (context, constraints) => SizedBox(
                      height: (constraints.maxWidth / 1.1).clamp(0.0, 360.0),
                      child: Container(
                        decoration: BoxDecoration(
                          color: AppColors.surfaceHigh,
                          borderRadius: BorderRadius.circular(20),
                        ),
                      ),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _SkeletonBox(width: 140, height: 14),
                        SizedBox(height: 10),
                        _SkeletonBox(width: 110, height: 11),
                        SizedBox(height: 7),
                        _SkeletonBox(width: 180, height: 11),
                        SizedBox(height: 7),
                        _SkeletonBox(width: 150, height: 11),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          childCount: 6,
        ),
      ),
    );
  }
}

class _SkeletonBox extends StatelessWidget {
  final double width;
  final double height;
  const _SkeletonBox({required this.width, required this.height});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: AppColors.surfaceHigh,
        borderRadius: BorderRadius.circular(6),
      ),
    );
  }
}

class _AnimatedProfileCard extends StatefulWidget {
  final int index;
  final MatrimonyProfile profile;
  final Widget matchCheckAction;
  final bool hasInterest;
  final bool isSaved;
  final VoidCallback onInterest;
  final VoidCallback onTap;
  final VoidCallback onSave;
  final VoidCallback onBlock;
  final VoidCallback onHide;
  final VoidCallback onChat;

  const _AnimatedProfileCard({
    required this.index,
    required this.profile,
    required this.matchCheckAction,
    required this.hasInterest,
    required this.isSaved,
    required this.onInterest,
    required this.onTap,
    required this.onSave,
    required this.onBlock,
    required this.onHide,
    required this.onChat,
  });

  @override
  State<_AnimatedProfileCard> createState() => _AnimatedProfileCardState();
}

class _AnimatedProfileCardState extends State<_AnimatedProfileCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _fadeAnim;
  late Animation<Offset> _slideAnim;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _fadeAnim = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    _slideAnim = Tween<Offset>(
      begin: const Offset(0, 0.08),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));

    Future.delayed(
      Duration(milliseconds: (widget.index * 60).clamp(0, 400)),
      () {
        if (mounted) _controller.forward();
      },
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _fadeAnim,
      child: SlideTransition(
        position: _slideAnim,
        child: ProfileCardWidget(
          profile: widget.profile,
          matchCheckAction: widget.matchCheckAction,
          hasInterest: widget.hasInterest,
          onInterest: widget.onInterest,
          onTap: widget.onTap,
          isSaved: widget.isSaved,
          onSave: widget.onSave,
          onBlock: widget.onBlock,
          onHide: widget.onHide,
          onChat: widget.onChat,
        ),
      ),
    );
  }
}
