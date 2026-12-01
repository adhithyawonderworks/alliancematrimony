import 'dart:async';
import '../../widgets/photo_cropper.dart';
import 'package:flutter/material.dart';
import 'dart:convert';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/india_location_data.dart';
import '../../core/profile_date_utils.dart';
import '../../core/profile_relationship_data.dart';
import '../../core/password_policy.dart';
import '../../core/premium_purchase_config.dart';
import '../../services/supabase_service.dart';
import '../../services/face_validation_service.dart';
import '../../services/security_service.dart';
import '../../services/app_localizations.dart';
import '../../services/notification_opt_in_service.dart';
import '../../services/push_notification_service.dart';
import '../../routes/app_routes.dart';
import './widgets/edit_family_section_widget.dart';
import './widgets/edit_personal_section_widget.dart';
import './widgets/edit_preferences_section_widget.dart';
import './widgets/display_settings_widget.dart';
import './widgets/account_deletion_dialog.dart';
import './widgets/language_settings_widget.dart';
import './widgets/lifestyle_preferences_widget.dart';
import './widgets/more_photos_widget.dart';
import './widgets/marriage_goals_widget.dart';
import './widgets/email_verification_widget.dart';
import './widgets/guest_profile_visibility_widget.dart';
import './widgets/owned_assets_widget.dart';
import './widgets/physical_appearance_widget.dart';
import './widgets/profile_bio_widget.dart';
import './widgets/profile_choice_field.dart';
import './widgets/profile_completeness_widget.dart';
import './widgets/profile_completion_tips_widget.dart';
import './widgets/profile_hero_widget.dart';
import './widgets/profile_info_section_widget.dart';
import './widgets/referral_section_widget.dart';
import './widgets/security_settings_widget.dart';
import '../sign_up_login_screen/widgets/post_signup_onboarding_screen.dart';
import 'package:adithyamatrimony/theme/app_colors.dart';

class MyProfileData {
  final String firstName;
  final String lastName;
  final String otherName;
  final int age;
  final String gender;
  final String maritalStatus;
  final String lookingFor;
  final String profileManagedBy;
  final String dob;
  final String birthCity;
  final String birthDistrict;
  final String birthState;
  final String birthTime;
  final String job;
  final String yearlyIncome;
  final String education;
  final String schoolName;
  final String collegeName;
  final String universityName;
  final String place;
  final String countryName;
  final String stateName;
  final String city;
  final String currentCity;
  final bool currentCitySameAsPrimaryAddress;
  final String stayDuration;
  final String stayReason;
  final String primaryAddress;
  final String primaryAddressStayPeriod;
  final String heightCm;
  final String weightKg;
  final String drinkingStatus;
  final String smokingStatus;
  final String religion;
  final String caste;
  final String motherTongue;
  final String facebookLink;
  final String parentsName;
  final String parentsJob;
  final String fatherName;
  final String fatherBirthStar;
  final bool fatherIsDeceased;
  final String fatherJob;
  final String motherName;
  final String motherBirthStar;
  final bool motherIsDeceased;
  final String motherJob;
  final List<Map<String, dynamic>> siblings;
  final String email;
  final String phone;
  final String imageUrl;
  final String semanticLabel;
  final bool isPaid;
  final bool isVerified;
  final String profileCode;
  final String referralCode;
  final int referralCount;
  final int referralCredits;
  final String partnerAgeRange;
  final String partnerAgeMin;
  final String partnerAgeMax;
  final String partnerHeightRange;
  final String partnerHeightCm;
  final String partnerHeightFeet;
  final String partnerHeightInches;
  final String partnerReligion;
  final String partnerReligionMode;
  final String partnerCaste;
  final String partnerGender;
  final String partnerMaritalStatus;
  final String partnerPlace;
  final String partnerLocationMode;
  final String partnerState;
  final String partnerDistrict;
  final String partnerCountry;
  final String partnerLanguage;
  final String partnerLanguages;

  const MyProfileData({
    required this.firstName,
    required this.lastName,
    this.otherName = '',
    required this.age,
    required this.gender,
    this.maritalStatus = 'Single',
    this.lookingFor = kDefaultLookingFor,
    this.profileManagedBy = 'self',
    required this.dob,
    this.birthCity = '',
    this.birthDistrict = '',
    this.birthState = '',
    this.birthTime = '',
    required this.job,
    this.yearlyIncome = '',
    required this.education,
    this.schoolName = '',
    this.collegeName = '',
    this.universityName = '',
    required this.place,
    this.countryName = 'India',
    this.stateName = '',
    this.city = '',
    this.currentCity = '',
    this.currentCitySameAsPrimaryAddress = false,
    this.stayDuration = '',
    this.stayReason = '',
    this.primaryAddress = '',
    this.primaryAddressStayPeriod = '',
    required this.heightCm,
    required this.weightKg,
    this.drinkingStatus = '',
    this.smokingStatus = '',
    required this.religion,
    required this.caste,
    required this.motherTongue,
    required this.facebookLink,
    required this.parentsName,
    required this.parentsJob,
    this.fatherName = '',
    this.fatherBirthStar = '',
    this.fatherIsDeceased = false,
    this.fatherJob = '',
    this.motherName = '',
    this.motherBirthStar = '',
    this.motherIsDeceased = false,
    this.motherJob = '',
    this.siblings = const [],
    required this.email,
    required this.phone,
    required this.imageUrl,
    required this.semanticLabel,
    required this.isPaid,
    required this.isVerified,
    this.profileCode = '',
    required this.referralCode,
    required this.referralCount,
    required this.referralCredits,
    required this.partnerAgeRange,
    this.partnerAgeMin = '',
    this.partnerAgeMax = '',
    required this.partnerHeightRange,
    this.partnerHeightCm = '',
    this.partnerHeightFeet = '',
    this.partnerHeightInches = '',
    required this.partnerReligion,
    this.partnerReligionMode = 'any_religion',
    this.partnerCaste = '',
    this.partnerGender = 'No preference',
    this.partnerMaritalStatus = 'Single',
    required this.partnerPlace,
    this.partnerLocationMode = 'India',
    this.partnerState = '',
    this.partnerDistrict = 'No district preference',
    this.partnerCountry = '',
    this.partnerLanguage = 'No preference',
    this.partnerLanguages = '',
  });

  factory MyProfileData.fromMap(Map<String, dynamic> map) {
    final dob = (map['dob'] ?? '').toString();
    final storedAge = int.tryParse((map['age'] ?? '').toString()) ?? 0;
    final motherTongue = (map['motherTongue'] ?? map['mother_tongue'] ?? '')
        .toString();
    final savedPartnerLanguage = (map['partner_language'] ?? '').toString();
    return MyProfileData(
      firstName: (map['firstName'] ?? map['first_name'] ?? '') as String,
      lastName: (map['lastName'] ?? map['last_name'] ?? '') as String,
      otherName: (map['otherName'] ?? map['other_name'] ?? '') as String,
      age: storedAge > 0 ? storedAge : profileAgeFromDateOfBirth(dob) ?? 0,
      gender: (map['gender'] ?? '') as String,
      maritalStatus:
          (map['maritalStatus'] ?? map['marital_status'] ?? 'Single') as String,
      lookingFor:
          (map['lookingFor'] ?? map['looking_for'] ?? kDefaultLookingFor)
              as String,
      profileManagedBy:
          (map['profileManagedBy'] ?? map['profile_managed_by'] ?? 'self')
              as String,
      dob: dob,
      birthCity: (map['birth_city'] ?? map['birthCity'] ?? '') as String,
      birthDistrict:
          (map['birth_district'] ?? map['birthDistrict'] ?? '') as String,
      birthState: (map['birth_state'] ?? map['birthState'] ?? '') as String,
      birthTime: formatBirthTime12Hour(
        (map['horoscope_birth_time'] ?? map['birthTime'] ?? '').toString(),
      ),
      job: (map['job'] ?? '') as String,
      yearlyIncome:
          (map['yearly_income'] ?? map['yearlyIncome'] ?? '') as String,
      education: (map['education'] ?? '') as String,
      schoolName: (map['school_name'] ?? map['schoolName'] ?? '') as String,
      collegeName: (map['college_name'] ?? map['collegeName'] ?? '') as String,
      universityName:
          (map['university_name'] ?? map['universityName'] ?? '') as String,
      place: (map['place'] ?? '') as String,
      countryName:
          (map['country_name'] ?? map['countryName'] ?? 'India') as String,
      stateName: (map['stateName'] ?? map['state_name'] ?? '') as String,
      city: (map['city'] ?? '') as String,
      currentCity: (map['currentCity'] ?? map['current_city'] ?? '') as String,
      currentCitySameAsPrimaryAddress:
          (map['current_city_same_as_primary_address'] ?? false) as bool,
      stayDuration:
          (map['stayDuration'] ?? map['stay_duration'] ?? '') as String,
      stayReason: (map['stayReason'] ?? map['stay_reason'] ?? '') as String,
      primaryAddress:
          (map['primary_address'] ?? map['primaryAddress'] ?? '') as String,
      primaryAddressStayPeriod:
          (map['primary_address_stay_period'] ??
                  map['primaryAddressStayPeriod'] ??
                  '')
              as String,
      heightCm: (map['heightCm'] ?? map['height_cm'] ?? '') as String,
      weightKg: (map['weightKg'] ?? map['weight_kg'] ?? '') as String,
      drinkingStatus: (map['drinking_status'] ?? '').toString(),
      smokingStatus: (map['smoking_status'] ?? '').toString(),
      religion: (map['religion'] ?? '') as String,
      caste: (map['caste'] ?? '') as String,
      motherTongue: motherTongue,
      facebookLink:
          (map['facebookLink'] ?? map['facebook_link'] ?? '') as String,
      parentsName: (map['parentsName'] ?? map['parents_name'] ?? '') as String,
      parentsJob: (map['parentsJob'] ?? map['parents_job'] ?? '') as String,
      fatherName: (map['fatherName'] ?? map['father_name'] ?? '') as String,
      fatherBirthStar:
          (map['father_horoscope_star'] ?? map['fatherBirthStar'] ?? '')
              as String,
      fatherIsDeceased:
          (map['fatherIsDeceased'] ?? map['father_is_deceased'] ?? false)
              as bool,
      fatherJob: (map['fatherJob'] ?? map['father_job'] ?? '') as String,
      motherName: (map['motherName'] ?? map['mother_name'] ?? '') as String,
      motherBirthStar:
          (map['mother_horoscope_star'] ?? map['motherBirthStar'] ?? '')
              as String,
      motherIsDeceased:
          (map['motherIsDeceased'] ?? map['mother_is_deceased'] ?? false)
              as bool,
      motherJob: (map['motherJob'] ?? map['mother_job'] ?? '') as String,
      siblings: ((map['siblings'] as List?) ?? const [])
          .whereType<Map>()
          .map((sibling) => Map<String, dynamic>.from(sibling))
          .toList(),
      email: (map['email'] ?? '') as String,
      phone: (map['phone'] ?? '') as String,
      imageUrl: (map['imageUrl'] ?? map['image_url'] ?? '') as String,
      semanticLabel:
          (map['semanticLabel'] ?? map['semantic_label'] ?? '') as String,
      isPaid:
          kTemporaryFullAccess ||
          ((map['isPaid'] ?? map['is_paid'] ?? false) as bool),
      isVerified: ((map['imageUrl'] ?? map['image_url'] ?? '') as String)
          .trim()
          .isNotEmpty,
      profileCode: (map['profile_code'] ?? '') as String,
      referralCode:
          (map['referralCode'] ?? map['referral_code'] ?? '') as String,
      referralCount:
          (map['referralCount'] ?? map['referral_count'] ?? 0) as int,
      referralCredits:
          (map['referralCredits'] ?? map['referral_credits'] ?? 0) as int,
      partnerAgeRange:
          (map['partnerAgeRange'] ?? map['partner_age_range'] ?? '') as String,
      partnerAgeMin: (map['partner_age_min'] ?? '') as String,
      partnerAgeMax: (map['partner_age_max'] ?? '') as String,
      partnerHeightRange:
          (map['partnerHeightRange'] ?? map['partner_height_range'] ?? '')
              as String,
      partnerHeightCm: (map['partner_height_cm'] ?? '') as String,
      partnerHeightFeet: (map['partner_height_feet'] ?? '') as String,
      partnerHeightInches: (map['partner_height_inches'] ?? '') as String,
      partnerReligion:
          (map['partnerReligion'] ?? map['partner_religion'] ?? '') as String,
      partnerReligionMode:
          (map['partner_religion_mode'] ?? 'any_religion') as String,
      partnerCaste: (map['partner_caste'] ?? '') as String,
      partnerGender:
          (map['partnerGender'] ?? map['partner_gender'] ?? 'No preference')
              as String,
      partnerMaritalStatus:
          (map['partnerMaritalStatus'] ??
                  map['partner_marital_status'] ??
                  'Single')
              as String,
      partnerPlace:
          (map['partnerPlace'] ?? map['partner_place'] ?? '') as String,
      partnerLocationMode: (map['partner_location_mode'] ?? 'India') as String,
      partnerState: (map['partner_state'] ?? '') as String,
      partnerDistrict:
          (map['partner_district'] ?? 'No district preference') as String,
      partnerCountry: (map['partner_country'] ?? '') as String,
      partnerLanguage: savedPartnerLanguage.isNotEmpty
          ? savedPartnerLanguage
          : (motherTongue.isNotEmpty ? motherTongue : 'No preference'),
      partnerLanguages: (map['partner_languages'] ?? '') as String,
    );
  }

  Map<String, dynamic> toSupabaseMap() {
    return {
      'first_name': firstName,
      'last_name': lastName,
      'other_name': otherName,
      'age': age,
      'gender': gender,
      'marital_status': maritalStatus,
      'looking_for': lookingFor,
      'profile_managed_by': profileManagedBy,
      'dob': dob,
      'birth_city': birthCity,
      'birth_district': birthDistrict,
      'birth_state': birthState,
      'horoscope_birth_time': birthTime,
      'job': job,
      'yearly_income': yearlyIncome,
      'education': education,
      'school_name': schoolName,
      'college_name': collegeName,
      'university_name': universityName,
      'place': place,
      'country_name': countryName,
      'state_name': stateName,
      'city': city,
      'current_city': currentCity,
      'current_city_same_as_primary_address': currentCitySameAsPrimaryAddress,
      'stay_duration': stayDuration,
      'stay_reason': stayReason,
      'primary_address': primaryAddress,
      'primary_address_stay_period': primaryAddressStayPeriod,
      'height_cm': heightCm,
      'weight_kg': weightKg,
      'drinking_status': drinkingStatus,
      'smoking_status': smokingStatus,
      'religion': religion,
      'caste': caste,
      'mother_tongue': motherTongue,
      'facebook_link': facebookLink,
      'parents_name': parentsName,
      'parents_job': parentsJob,
      'father_name': fatherName,
      'father_horoscope_star': fatherBirthStar,
      'father_is_deceased': fatherIsDeceased,
      'father_job': fatherJob,
      'mother_name': motherName,
      'mother_horoscope_star': motherBirthStar,
      'mother_is_deceased': motherIsDeceased,
      'mother_job': motherJob,
      'siblings': siblings,
      'phone': phone,
      'image_url': imageUrl,
      'is_paid': isPaid,
      // is_verified is intentionally omitted: it's admin-only (see DB trigger
      // trg_prevent_self_verification) and must never be sent by the client.
      'referral_code': referralCode,
      'referral_count': referralCount,
      'referral_credits': referralCredits,
      'partner_age_range': partnerAgeRange,
      'partner_age_min': partnerAgeMin,
      'partner_age_max': partnerAgeMax,
      'partner_height_range': partnerHeightRange,
      'partner_height_cm': partnerHeightCm,
      'partner_height_feet': partnerHeightFeet,
      'partner_height_inches': partnerHeightInches,
      'partner_religion': partnerReligion,
      'partner_religion_mode': partnerReligionMode,
      'partner_caste': partnerCaste,
      'partner_gender': partnerGender,
      'partner_marital_status': partnerMaritalStatus,
      'partner_place': partnerPlace,
      'partner_location_mode': partnerLocationMode,
      'partner_state': partnerState,
      'partner_district': partnerDistrict,
      'partner_country': partnerCountry,
      'partner_language': partnerLanguage,
      'partner_languages': partnerLanguages,
    };
  }

  MyProfileData copyWithEdits({
    String? firstName,
    String? lastName,
    String? otherName,
    String? gender,
    String? maritalStatus,
    String? lookingFor,
    String? profileManagedBy,
    String? dob,
    String? birthCity,
    String? birthDistrict,
    String? birthState,
    String? birthTime,
    String? motherTongue,
    String? religion,
    String? caste,
    String? job,
    String? yearlyIncome,
    String? education,
    String? schoolName,
    String? collegeName,
    String? universityName,
    String? place,
    String? countryName,
    String? stateName,
    String? city,
    String? currentCity,
    bool? currentCitySameAsPrimaryAddress,
    String? stayDuration,
    String? stayReason,
    String? primaryAddress,
    String? primaryAddressStayPeriod,
    String? heightCm,
    String? weightKg,
    String? drinkingStatus,
    String? smokingStatus,
    String? imageUrl,
    String? facebookLink,
    String? parentsName,
    String? parentsJob,
    String? fatherName,
    String? fatherBirthStar,
    bool? fatherIsDeceased,
    String? fatherJob,
    String? motherName,
    String? motherBirthStar,
    bool? motherIsDeceased,
    String? motherJob,
    List<Map<String, dynamic>>? siblings,
    String? partnerAgeRange,
    String? partnerAgeMin,
    String? partnerAgeMax,
    String? partnerHeightRange,
    String? partnerHeightCm,
    String? partnerHeightFeet,
    String? partnerHeightInches,
    String? partnerReligion,
    String? partnerReligionMode,
    String? partnerCaste,
    String? partnerGender,
    String? partnerMaritalStatus,
    String? partnerPlace,
    String? partnerLocationMode,
    String? partnerState,
    String? partnerDistrict,
    String? partnerCountry,
    String? partnerLanguage,
    String? partnerLanguages,
  }) {
    final updatedDob = dob ?? this.dob;
    return MyProfileData(
      firstName: firstName ?? this.firstName,
      lastName: lastName ?? this.lastName,
      otherName: otherName ?? this.otherName,
      age: profileAgeFromDateOfBirth(updatedDob) ?? age,
      gender: gender ?? this.gender,
      maritalStatus: maritalStatus ?? this.maritalStatus,
      lookingFor: lookingFor ?? this.lookingFor,
      profileManagedBy: profileManagedBy ?? this.profileManagedBy,
      dob: updatedDob,
      birthCity: birthCity ?? this.birthCity,
      birthDistrict: birthDistrict ?? this.birthDistrict,
      birthState: birthState ?? this.birthState,
      birthTime: formatBirthTime12Hour(birthTime ?? this.birthTime),
      job: job ?? this.job,
      yearlyIncome: yearlyIncome ?? this.yearlyIncome,
      education: education ?? this.education,
      schoolName: schoolName ?? this.schoolName,
      collegeName: collegeName ?? this.collegeName,
      universityName: universityName ?? this.universityName,
      place: place ?? this.place,
      countryName: countryName ?? this.countryName,
      stateName: stateName ?? this.stateName,
      city: city ?? this.city,
      currentCity: currentCity ?? this.currentCity,
      currentCitySameAsPrimaryAddress:
          currentCitySameAsPrimaryAddress ??
          this.currentCitySameAsPrimaryAddress,
      stayDuration: stayDuration ?? this.stayDuration,
      stayReason: stayReason ?? this.stayReason,
      primaryAddress: primaryAddress ?? this.primaryAddress,
      primaryAddressStayPeriod:
          primaryAddressStayPeriod ?? this.primaryAddressStayPeriod,
      heightCm: heightCm ?? this.heightCm,
      weightKg: weightKg ?? this.weightKg,
      drinkingStatus: drinkingStatus ?? this.drinkingStatus,
      smokingStatus: smokingStatus ?? this.smokingStatus,
      religion: religion ?? this.religion,
      caste: caste ?? this.caste,
      motherTongue: motherTongue ?? this.motherTongue,
      facebookLink: facebookLink ?? this.facebookLink,
      parentsName: parentsName ?? this.parentsName,
      parentsJob: parentsJob ?? this.parentsJob,
      fatherName: fatherName ?? this.fatherName,
      fatherBirthStar: fatherBirthStar ?? this.fatherBirthStar,
      fatherIsDeceased: fatherIsDeceased ?? this.fatherIsDeceased,
      fatherJob: fatherJob ?? this.fatherJob,
      motherName: motherName ?? this.motherName,
      motherBirthStar: motherBirthStar ?? this.motherBirthStar,
      motherIsDeceased: motherIsDeceased ?? this.motherIsDeceased,
      motherJob: motherJob ?? this.motherJob,
      siblings: siblings ?? this.siblings,
      email: email,
      phone: phone,
      imageUrl: imageUrl ?? this.imageUrl,
      semanticLabel: semanticLabel,
      isPaid: isPaid,
      isVerified: (imageUrl ?? this.imageUrl).trim().isNotEmpty,
      profileCode: profileCode,
      referralCode: referralCode,
      referralCount: referralCount,
      referralCredits: referralCredits,
      partnerAgeRange: partnerAgeRange ?? this.partnerAgeRange,
      partnerAgeMin: partnerAgeMin ?? this.partnerAgeMin,
      partnerAgeMax: partnerAgeMax ?? this.partnerAgeMax,
      partnerHeightRange: partnerHeightRange ?? this.partnerHeightRange,
      partnerHeightCm: partnerHeightCm ?? this.partnerHeightCm,
      partnerHeightFeet: partnerHeightFeet ?? this.partnerHeightFeet,
      partnerHeightInches: partnerHeightInches ?? this.partnerHeightInches,
      partnerReligion: partnerReligion ?? this.partnerReligion,
      partnerReligionMode: partnerReligionMode ?? this.partnerReligionMode,
      partnerCaste: partnerCaste ?? this.partnerCaste,
      partnerGender: partnerGender ?? this.partnerGender,
      partnerMaritalStatus: partnerMaritalStatus ?? this.partnerMaritalStatus,
      partnerPlace: partnerPlace ?? this.partnerPlace,
      partnerLocationMode: partnerLocationMode ?? this.partnerLocationMode,
      partnerState: partnerState ?? this.partnerState,
      partnerDistrict: partnerDistrict ?? this.partnerDistrict,
      partnerCountry: partnerCountry ?? this.partnerCountry,
      partnerLanguage: partnerLanguage ?? this.partnerLanguage,
      partnerLanguages: partnerLanguages ?? this.partnerLanguages,
    );
  }
}

class MyProfileScreen extends StatefulWidget {
  static Future<bool> Function()? _savePendingEdits;

  const MyProfileScreen({super.key});

  static Future<bool> savePendingEdits() async =>
      await _savePendingEdits?.call() ?? true;

  @override
  State<MyProfileScreen> createState() => _MyProfileScreenState();
}

class _MyProfileScreenState extends State<MyProfileScreen> {
  static const _customerSupportUrl =
      'https://www.alliancematrimony.online/support.html';

  late MyProfileData _profile;
  bool _isEditMode = false;
  String? _editSection;
  bool _isSaving = false;
  bool _isLoading = true;
  bool _isSubmittingDeletionRequest = false;
  String? _membershipValidUntil;
  XFile? _selectedProfileImage;
  String? _selectedProfileImageUrl;
  final AppLocalizations _localizations = AppLocalizations();

  // Edit buffers — updated live by child widgets
  Map<String, String> _personalEdits = {};
  Map<String, String> _familyEdits = {};
  Map<String, String> _preferencesEdits = {};
  bool _profileVisible = true;
  bool _showContactDetails = false;
  String _profileManagedBy = 'self';
  final TextEditingController _horoscopeStarController =
      TextEditingController();
  final TextEditingController _horoscopeRasiController =
      TextEditingController();
  final TextEditingController _horoscopeBirthTimeController =
      TextEditingController();

  Future<void> _openCustomerSupportPage() async {
    final name = '${_profile.firstName} ${_profile.lastName}'.trim();
    final uri = Uri.parse(_customerSupportUrl).replace(
      queryParameters: {
        'name': name,
        'profileId': _profile.profileCode,
        'email': _profile.email,
        'phone': _profile.phone,
      },
    );
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication) &&
        mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to open the customer support page'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _confirmDeletionEmail(MyProfileData profile) async {
    final deletionEmail =
        (SupabaseService.instance.currentUserEmail ?? profile.email).trim();
    if (deletionEmail.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No email address is saved in this profile'),
        ),
      );
      return;
    }
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => AccountDeletionDialog(email: deletionEmail),
    );
    final requestReason = reason;
    if (requestReason == null || !mounted) return;

    setState(() => _isSubmittingDeletionRequest = true);
    final result = await SupabaseService.instance.requestAccountDeletion(
      email: deletionEmail,
      phone: profile.phone,
      profileId: profile.profileCode.isEmpty
          ? (SupabaseService.instance.currentUserId ?? '')
          : profile.profileCode,
      userId: SupabaseService.instance.currentUserId ?? '',
      reason: requestReason,
    );
    if (!mounted) return;
    setState(() => _isSubmittingDeletionRequest = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(result.message),
        duration: const Duration(seconds: 6),
      ),
    );
  }

  Future<void> _openHobbiesAndInterests() async {
    final navigator = Navigator.of(context, rootNavigator: true);
    final saved = await navigator.push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => PostSignupOnboardingScreen(
          interestsOnly: true,
          onFinished: () => navigator.pop(true),
        ),
      ),
    );
    if (saved == true && mounted) {
      await _loadProfile(silent: true);
    }
  }

  static const Map<String, dynamic> _fallbackProfileMap = {
    'firstName': 'Priya',
    'lastName': 'Sharma',
    'age': 27,
    'gender': 'Female',
    'dob': '14 March 1998',
    'job': 'Software Engineer',
    'education': 'B.Tech Computer Science, IIT Madras',
    'place': 'Chennai, Tamil Nadu',
    'heightCm': '163 cm',
    'weightKg': '55 kg',
    'religion': 'Hindu',
    'caste': 'Brahmin',
    'motherTongue': 'Tamil',
    'facebookLink': 'https://facebook.com/priya.sharma.matrimony',
    'parentsName': 'Ramesh Sharma & Lakshmi Sharma',
    'parentsJob': 'Retired IAS Officer & School Principal',
    'fatherName': 'Ramesh Sharma',
    'fatherJob': 'Retired IAS Officer',
    'motherName': 'Lakshmi Sharma',
    'motherJob': 'School Principal',
    'email': 'priya.sharma@alliancematrimony.in',
    'phone': '+91 98765 43210',
    'imageUrl':
        'https://img.rocket.new/generatedImages/rocket_gen_img_19205d2aa-1763296356182.png',
    'semanticLabel':
        'Young Indian woman with long dark hair smiling warmly in professional attire',
    'isPaid': false,
    'isVerified': true,
    'referralCode': 'PRIYA2026',
    'referralCount': 2,
    'referralCredits': 200,
    'partnerAgeRange': '28 – 34 years',
    'partnerHeightRange': '170 cm and above',
    'partnerReligion': 'Hindu',
    'partnerPlace': 'Tamil Nadu / Karnataka',
  };

  @override
  void initState() {
    super.initState();
    MyProfileScreen._savePendingEdits = _savePendingChanges;
    _profile = MyProfileData.fromMap(_fallbackProfileMap);
    _loadProfile();
    _localizations.addListener(_onLanguageChanged);
  }

  @override
  void dispose() {
    _localizations.removeListener(_onLanguageChanged);
    MyProfileScreen._savePendingEdits = null;
    _horoscopeStarController.dispose();
    _horoscopeRasiController.dispose();
    _horoscopeBirthTimeController.dispose();
    super.dispose();
  }

  void _onLanguageChanged() {
    if (mounted) setState(() {});
  }

  /// Shows a lightweight banner pinned to the TOP of the screen that
  /// dismisses itself after 1 second (used for the "Profile saved" message).
  void _showTopBanner(String message) {
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (context) => Positioned(
        top: MediaQuery.of(context).padding.top + 12,
        left: 16,
        right: 16,
        child: Material(
          color: Colors.transparent,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFC8556A), width: 1),
              boxShadow: const [
                BoxShadow(color: Colors.black45, blurRadius: 12),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.check_circle_rounded,
                  color: Color(0xFF4ADE80),
                  size: 18,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    message,
                    style: TextStyle(
                      fontFamily: 'Plus Jakarta Sans',
                      color: AppColors.text,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    Overlay.of(context).insert(entry);
    Future.delayed(const Duration(seconds: 1), () {
      entry.remove();
    });
  }

  Future<void> _loadProfile({
    bool silent = false,
    bool rethrowOnError = false,
  }) async {
    if (!silent) setState(() => _isLoading = true);
    try {
      final data = await SupabaseService.instance.fetchProfile();
      final activePurchase = await SupabaseService.instance
          .fetchActivePurchase();
      _membershipValidUntil = activePurchase?['valid_until']?.toString();
      if (data == null && rethrowOnError) {
        throw StateError('Unable to refresh your profile.');
      }
      if (data != null && mounted) {
        setState(() {
          _profile = MyProfileData.fromMap(data);
          _profileVisible = data['profile_visible'] != false;
          _showContactDetails = data['show_contact_details'] == true;
          _profileManagedBy = (data['profile_managed_by'] ?? 'self').toString();
          _horoscopeStarController.text = (data['horoscope_star'] ?? '')
              .toString();
          _horoscopeRasiController.text = (data['horoscope_rasi'] ?? '')
              .toString();
          _horoscopeBirthTimeController.text =
              (data['horoscope_birth_time'] ?? '').toString();
        });
      }
    } catch (error) {
      if (rethrowOnError) rethrow;
      debugPrint('Unable to load profile: $error');
    } finally {
      if (mounted && !silent) setState(() => _isLoading = false);
    }
  }

  String _membershipValidityLabel() {
    if (kTemporaryFullAccess) return 'Temporary full access enabled';
    final rawDate = _membershipValidUntil;
    if (rawDate == null || rawDate.isEmpty) return 'Validity date unavailable';
    final validUntil = DateTime.tryParse(rawDate)?.toLocal();
    if (validUntil == null) return 'Validity date unavailable';
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final formatted =
        '${validUntil.day} ${months[validUntil.month - 1]} ${validUntil.year}';
    return validUntil.isBefore(DateTime.now())
        ? 'Expired on $formatted'
        : 'Valid until $formatted';
  }

  Widget _buildMembershipValidityCard() {
    if (kTemporaryFullAccess) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.surfaceHigh),
        ),
        child: const Row(
          children: [
            Icon(Icons.lock_open_rounded, size: 19, color: Color(0xFF4ADE80)),
            SizedBox(width: 11),
            Expanded(
              child: Text(
                'Temporary full access enabled',
                style: TextStyle(
                  fontFamily: 'Plus Jakarta Sans',
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF4ADE80),
                ),
              ),
            ),
          ],
        ),
      );
    }
    final validUntil = _membershipValidUntil == null
        ? null
        : DateTime.tryParse(_membershipValidUntil!)?.toLocal();
    final isActive = validUntil != null && validUntil.isAfter(DateTime.now());
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.surfaceHigh),
      ),
      child: Row(
        children: [
          Icon(
            isActive ? Icons.verified_rounded : Icons.event_busy_outlined,
            size: 19,
            color: isActive ? const Color(0xFF4ADE80) : AppColors.muted,
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Profile validity',
                  style: TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.muted,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  _membershipValidityLabel(),
                  style: TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: isActive
                        ? const Color(0xFF4ADE80)
                        : AppColors.textSoft,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Map<String, dynamic> _trustSettingsSnapshot() => {
    'profile_visible': _profileVisible,
    'show_contact_details': _showContactDetails,
    'horoscope_star': _horoscopeStarController.text.trim(),
    'horoscope_rasi': _horoscopeRasiController.text.trim(),
    'horoscope_birth_time': _horoscopeBirthTimeController.text.trim(),
  };

  /// Settings sheet has no save button; changes are saved when it closes.
  Future<void> _saveTrustSettingsIfChanged(Map<String, dynamic> initial) async {
    final current = _trustSettingsSnapshot();
    if (current.entries.every((e) => initial[e.key] == e.value)) return;
    final saved = await SupabaseService.instance.updateProfileFields(current);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          saved ? 'Profile settings saved' : 'Unable to save profile settings',
        ),
      ),
    );
  }

  int _computeCompleteness(MyProfileData p) {
    int filled = 0;
    const total = 10;
    if (p.firstName.isNotEmpty) filled++;
    if (p.job.isNotEmpty) filled++;
    if (p.place.isNotEmpty) filled++;
    if (p.education.isNotEmpty) filled++;
    if (p.religion.isNotEmpty) filled++;
    if (p.parentsName.isNotEmpty ||
        p.fatherName.isNotEmpty ||
        p.motherName.isNotEmpty) {
      filled++;
    }
    if (p.partnerAgeRange.isNotEmpty) filled++;
    if (p.imageUrl.isNotEmpty) filled++;
    if (p.isPaid) filled++;
    return ((filled / total) * 100).round();
  }

  List<ProfileField> _familyProfileFields(MyProfileData profile) {
    final fields = <ProfileField>[];
    final hasStructuredParentDetails =
        profile.fatherName.isNotEmpty ||
        profile.fatherBirthStar.isNotEmpty ||
        profile.motherName.isNotEmpty ||
        profile.motherBirthStar.isNotEmpty ||
        profile.fatherJob.isNotEmpty ||
        profile.motherJob.isNotEmpty ||
        profile.fatherIsDeceased ||
        profile.motherIsDeceased;

    if (hasStructuredParentDetails) {
      if (profile.fatherName.isNotEmpty) {
        fields.add(ProfileField("Father's Name", profile.fatherName));
      }
      if (profile.fatherBirthStar.isNotEmpty) {
        fields.add(
          ProfileField("Father's Birth Star", profile.fatherBirthStar),
        );
      }
      if (profile.fatherJob.isNotEmpty) {
        fields.add(ProfileField("Father's Occupation", profile.fatherJob));
      }
      if (profile.fatherIsDeceased) {
        fields.add(ProfileField("Father's Status", 'Passed away'));
      }
      if (profile.motherName.isNotEmpty) {
        fields.add(ProfileField("Mother's Name", profile.motherName));
      }
      if (profile.motherBirthStar.isNotEmpty) {
        fields.add(
          ProfileField("Mother's Birth Star", profile.motherBirthStar),
        );
      }
      if (profile.motherJob.isNotEmpty) {
        fields.add(ProfileField("Mother's Occupation", profile.motherJob));
      }
      if (profile.motherIsDeceased) {
        fields.add(ProfileField("Mother's Status", 'Passed away'));
      }
    } else if (profile.parentsName.isNotEmpty ||
        profile.parentsJob.isNotEmpty) {
      fields.add(ProfileField("Parents' Name", profile.parentsName));
      if (profile.parentsJob.isNotEmpty) {
        fields.add(ProfileField("Father's Occupation", profile.parentsJob));
      }
    }

    final siblingsWithDetails = profile.siblings.where((sibling) {
      return (sibling['name'] ?? '').toString().trim().isNotEmpty ||
          (sibling['job'] ?? '').toString().trim().isNotEmpty ||
          (sibling['birthStar'] ?? '').toString().trim().isNotEmpty ||
          sibling['isMarried'] == true ||
          sibling['hasChildren'] == true;
    }).toList();
    for (var index = 0; index < siblingsWithDetails.length; index++) {
      final sibling = siblingsWithDetails[index];
      final details = <String>[
        if ((sibling['name'] ?? '').toString().isNotEmpty)
          sibling['name'].toString(),
        if ((sibling['birthStar'] ?? '').toString().trim().isNotEmpty)
          'Birth star: ${sibling['birthStar']}',
        if (sibling['isMarried'] == true) 'Married',
        if ((sibling['job'] ?? '').toString().isNotEmpty)
          'Occupation: ${sibling['job']}',
        if (sibling['hasChildren'] == true) 'Has children',
      ];
      final relation = (sibling['relationship'] ?? 'Sibling').toString();
      fields.add(ProfileField('$relation ${index + 1}', details.join(' · ')));
    }
    return fields;
  }

  List<ProfileField> _locationProfileFields(MyProfileData profile) {
    final parsedPlace = parseIndianPlace(profile.place);
    final city = profile.city.isNotEmpty ? profile.city : parsedPlace.city;
    final state = profile.stateName.isNotEmpty
        ? profile.stateName
        : parsedPlace.state;
    return [
      if (profile.countryName.isNotEmpty)
        ProfileField('Country', profile.countryName),
      if (state.isNotEmpty)
        ProfileField(
          profile.countryName == 'India' ? 'State / UT' : 'State / Province',
          state,
        ),
      if (city.isNotEmpty) ProfileField('City / District', city),
      if (profile.currentCity.isNotEmpty)
        ProfileField(
          'Current City',
          profile.currentCitySameAsPrimaryAddress
              ? '${profile.currentCity} (same as primary address)'
              : profile.currentCity,
        ),
      if (profile.stayDuration.isNotEmpty)
        ProfileField('Duration of Stay', profile.stayDuration),
      if (profile.stayReason.isNotEmpty)
        ProfileField('Reason for Stay', profile.stayReason),
      if (profile.primaryAddressStayPeriod.isNotEmpty)
        ProfileField(
          'Primary Address Stay Period',
          profile.primaryAddressStayPeriod,
        ),
    ];
  }

  List<ProfileField> _communicationProfileFields(MyProfileData profile) {
    final email = (SupabaseService.instance.currentUserEmail ?? profile.email)
        .trim();
    return [
      ProfileField('Email', email.isEmpty ? 'Not provided' : email),
      ProfileField(
        'Phone',
        profile.phone.trim().isEmpty ? 'Not provided' : profile.phone.trim(),
      ),
    ];
  }

  /// Build a live preview profile from current edit buffers
  MyProfileData get _liveProfile {
    if (!_isEditMode) {
      return _profile.copyWithEdits(imageUrl: _selectedProfileImageUrl);
    }
    return _profile.copyWithEdits(
      firstName: _personalEdits['firstName'],
      lastName: _personalEdits['lastName'],
      otherName: _personalEdits['otherName'],
      gender: _personalEdits['gender'],
      maritalStatus: _personalEdits['maritalStatus'],
      profileManagedBy: _profileManagedBy,
      dob: _personalEdits['dob'],
      birthCity: _personalEdits['birthCity'],
      birthDistrict: _personalEdits['birthDistrict'],
      birthState: _personalEdits['birthState'],
      birthTime: _personalEdits['birthTime'],
      motherTongue: _personalEdits['motherTongue'],
      religion: _personalEdits['religion'],
      caste: _personalEdits['caste'],
      job: _personalEdits['job'],
      yearlyIncome: _personalEdits['yearlyIncome'],
      education: _personalEdits['education'],
      schoolName: _personalEdits['schoolName'],
      collegeName: _personalEdits['collegeName'],
      universityName: _personalEdits['universityName'],
      place: _personalEdits['place'],
      countryName: _personalEdits['countryName'],
      stateName: _personalEdits['stateName'],
      city: _personalEdits['city'],
      currentCity: _personalEdits['currentCity'],
      currentCitySameAsPrimaryAddress:
          _personalEdits['currentCitySameAsPrimaryAddress'] == null
          ? null
          : _personalEdits['currentCitySameAsPrimaryAddress'] == 'true',
      stayDuration: _personalEdits['stayDuration'],
      stayReason: _personalEdits['stayReason'],
      primaryAddressStayPeriod: _personalEdits['primaryAddressStayPeriod'],
      heightCm: _personalEdits['heightCm'],
      weightKg: _personalEdits['weightKg'],
      drinkingStatus: _personalEdits['drinkingStatus'],
      smokingStatus: _personalEdits['smokingStatus'],
      facebookLink: _personalEdits['facebookLink'],
      fatherName: _familyEdits['fatherName'],
      fatherBirthStar: _familyEdits['fatherBirthStar'],
      fatherIsDeceased: _familyEdits['fatherIsDeceased'] == null
          ? null
          : _familyEdits['fatherIsDeceased'] == 'true',
      fatherJob: _familyEdits['fatherJob'],
      motherName: _familyEdits['motherName'],
      motherBirthStar: _familyEdits['motherBirthStar'],
      motherIsDeceased: _familyEdits['motherIsDeceased'] == null
          ? null
          : _familyEdits['motherIsDeceased'] == 'true',
      motherJob: _familyEdits['motherJob'],
      siblings: _familyEdits['siblings'] == null
          ? null
          : ((jsonDecode(_familyEdits['siblings']!) as List)
                .whereType<Map>()
                .map((sibling) => Map<String, dynamic>.from(sibling))
                .toList()),
      parentsName: _familyEdits['parentsName'],
      parentsJob: _familyEdits['parentsJob'],
      lookingFor: _preferencesEdits['lookingFor'],
      partnerAgeRange: _preferencesEdits['partnerAgeRange'],
      partnerAgeMin: _preferencesEdits['partnerAgeMin'],
      partnerAgeMax: _preferencesEdits['partnerAgeMax'],
      partnerHeightRange: _preferencesEdits['partnerHeightRange'],
      partnerHeightCm: _preferencesEdits['partnerHeightCm'],
      partnerHeightFeet: _preferencesEdits['partnerHeightFeet'],
      partnerHeightInches: _preferencesEdits['partnerHeightInches'],
      partnerReligion: _preferencesEdits['partnerReligion'],
      partnerReligionMode: _preferencesEdits['partnerReligionMode'],
      partnerCaste: _preferencesEdits['partnerCaste'],
      partnerGender: _preferencesEdits['partnerGender'],
      partnerMaritalStatus: _preferencesEdits['partnerMaritalStatus'],
      partnerPlace: _preferencesEdits['partnerPlace'],
      partnerLocationMode: _preferencesEdits['partnerLocationMode'],
      partnerState: _preferencesEdits['partnerState'],
      partnerDistrict: _preferencesEdits['partnerDistrict'],
      partnerCountry: _preferencesEdits['partnerCountry'],
      partnerLanguage: _preferencesEdits['partnerLanguage'],
      partnerLanguages: _preferencesEdits['partnerLanguages'],
      imageUrl: _selectedProfileImageUrl,
    );
  }

  void _scheduleProfileAutosave() {}

  bool _editing(String section) =>
      _isEditMode && (_editSection == null || _editSection == section);

  Widget _detailEditor(String section) => _withSectionActions(
    section,
    EditPersonalSectionWidget(
      key: ValueKey('$section-editor'),
      section: section,
      initialValues: _personalEdits,
      onChanged: (vals) {
        setState(() => _personalEdits = vals);
        _scheduleProfileAutosave();
      },
    ),
  );

  /// Professional, Educational, Location and Physical cards (hidden while
  /// the combined editor is open, since it already covers them).
  List<Widget> _detailSections(MyProfileData live) {
    if (_editingAll) return const [];
    Widget card(
      String section,
      String title,
      IconData icon,
      List<ProfileField> fields,
    ) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: _editSection == section
            ? _detailEditor(section)
            : ProfileInfoSectionWidget(
                title: title,
                icon: icon,
                onEdit: () => _enterEditMode(section),
                fields: fields,
              ),
      );
    }

    return [
      card('professional', 'Professional Details', Icons.work_outline_rounded, [
        ProfileField(_localizations.get('occupation'), live.job),
        if (live.yearlyIncome.isNotEmpty)
          ProfileField('Yearly Income', live.yearlyIncome),
      ]),
      card('education', 'Educational Details', Icons.school_outlined, [
        ProfileField(_localizations.get('education'), live.education),
        if (live.schoolName.isNotEmpty) ProfileField('School', live.schoolName),
        if (live.collegeName.isNotEmpty)
          ProfileField('College', live.collegeName),
        if (live.universityName.isNotEmpty)
          ProfileField('University', live.universityName),
      ]),
      card('location', 'Location Details', Icons.location_on_outlined, [
        ..._locationProfileFields(live),
      ]),
      if (_editSection == 'physical')
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: _detailEditor('physical'),
        )
      else if (!_isEditMode)
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: PhysicalAppearanceWidget(
            fallbackHeight: live.heightCm,
            fallbackWeight: live.weightKg,
            onEditMeasurements: () => _enterEditMode('physical'),
            onSaved: (values) {
              setState(() {
                _profile = _profile.copyWithEdits(
                  heightCm: values['height_cm'],
                  weightKg: values['weight_kg'],
                );
              });
            },
          ),
        ),
    ];
  }

  bool get _editingAll => _isEditMode && _editSection == null;

  Widget _withSectionActions(String section, Widget editor) {
    if (_editSection != section) return editor;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        editor,
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            TextButton.icon(
              onPressed: _isSaving ? null : _cancelEdit,
              icon: Icon(Icons.close_rounded, size: 16, color: AppColors.muted),
              label: Text(
                _localizations.get('cancel'),
                style: TextStyle(
                  fontFamily: 'Plus Jakarta Sans',
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.muted,
                ),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton.icon(
              onPressed: _isSaving ? null : _saveProfile,
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFC8556A),
                foregroundColor: Colors.white,
              ),
              icon: _isSaving
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.check_rounded, size: 16),
              label: Text(
                _isSaving
                    ? _localizations.get('saving')
                    : _localizations.get('save'),
                style: const TextStyle(
                  fontFamily: 'Plus Jakarta Sans',
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  void _enterEditMode([String? section]) {
    setState(() {
      _isEditMode = true;
      _editSection = section;
      _personalEdits = {
        'firstName': _profile.firstName,
        'lastName': _profile.lastName,
        'otherName': _profile.otherName,
        'gender': _profile.gender,
        'maritalStatus': _profile.maritalStatus,
        'lookingFor': _profile.lookingFor,
        'dob': _profile.dob,
        'birthCity': _profile.birthCity,
        'birthDistrict': _profile.birthDistrict,
        'birthState': _profile.birthState,
        'birthTime': _profile.birthTime,
        'motherTongue': _profile.motherTongue,
        'religion': _profile.religion,
        'caste': _profile.caste,
        'job': _profile.job,
        'yearlyIncome': _profile.yearlyIncome,
        'education': _profile.education,
        'schoolName': _profile.schoolName,
        'collegeName': _profile.collegeName,
        'universityName': _profile.universityName,
        'place': _profile.place,
        'countryName': _profile.countryName,
        'stateName': _profile.stateName,
        'city': _profile.city,
        'currentCity': _profile.currentCity,
        'currentCitySameAsPrimaryAddress': _profile
            .currentCitySameAsPrimaryAddress
            .toString(),
        'stayDuration': _profile.stayDuration,
        'stayReason': _profile.stayReason,
        'primaryAddressStayPeriod': _profile.primaryAddressStayPeriod,
        'heightCm': _profile.heightCm,
        'weightKg': _profile.weightKg,
        'drinkingStatus': _profile.drinkingStatus,
        'smokingStatus': _profile.smokingStatus,
        'facebookLink': _profile.facebookLink,
      };
      _familyEdits = {
        'parentsName': _profile.parentsName,
        'parentsJob': _profile.parentsJob,
        'fatherName': _profile.fatherName,
        'fatherBirthStar': _profile.fatherBirthStar,
        'fatherIsDeceased': _profile.fatherIsDeceased.toString(),
        'fatherJob': _profile.fatherJob,
        'motherName': _profile.motherName,
        'motherBirthStar': _profile.motherBirthStar,
        'motherIsDeceased': _profile.motherIsDeceased.toString(),
        'motherJob': _profile.motherJob,
        'siblings': jsonEncode(_profile.siblings),
      };
      _preferencesEdits = {
        'lookingFor': _profile.lookingFor,
        'partnerAgeRange': _profile.partnerAgeRange,
        'partnerHeightRange': _profile.partnerHeightRange,
        'partnerReligion': _profile.partnerReligion,
        'partnerGender': _profile.partnerGender,
        'partnerMaritalStatus': _profile.partnerMaritalStatus,
        'partnerPlace': _profile.partnerPlace,
        'partnerLocationMode': _profile.partnerLocationMode,
        'partnerState': _profile.partnerState,
        'partnerDistrict': _profile.partnerDistrict,
        'partnerCountry': _profile.partnerCountry,
        'partnerLanguage': _profile.partnerLanguage,
        'partnerLanguages': _profile.partnerLanguages,
        'partnerReligionMode': _profile.partnerReligionMode,
        'partnerCaste': _profile.partnerCaste,
        'partnerAgeMin': _profile.partnerAgeMin,
        'partnerAgeMax': _profile.partnerAgeMax,
        'partnerHeightCm': _profile.partnerHeightCm,
        'partnerHeightFeet': _profile.partnerHeightFeet,
        'partnerHeightInches': _profile.partnerHeightInches,
      };
    });
  }

  void _cancelEdit() {
    setState(() {
      _isEditMode = false;
      _editSection = null;
      _personalEdits = {};
      _familyEdits = {};
      _preferencesEdits = {};
    });
  }

  Future<void> _saveProfile() async {
    final updated = _liveProfile;
    if (updated.firstName.trim().isEmpty || updated.lastName.trim().isEmpty) {
      _showTopBanner('First name and last name are required.');
      return;
    }
    if ((_editSection == 'location' || _editSection == null) &&
        updated.countryName.trim().isEmpty) {
      _showTopBanner('Enter your country.');
      return;
    }
    setState(() => _isSaving = true);
    try {
      final success = await SupabaseService.instance.upsertProfile(
        updated.toSupabaseMap(),
      );
      if (!mounted) return;
      if (success) {
        _horoscopeBirthTimeController.text = updated.birthTime;
        setState(() {
          _profile = updated;
          _isEditMode = false;
          _editSection = null;
          _personalEdits = {};
          _familyEdits = {};
          _preferencesEdits = {};
          _isSaving = false;
        });
        _showTopBanner(_localizations.get('profile_saved'));
      } else {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _localizations.get('profile_save_error'),
              style: const TextStyle(fontFamily: 'Plus Jakarta Sans'),
            ),
            backgroundColor: const Color(0xFFC8556A),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e.toString().replaceFirst('Exception: ', ''),
            style: const TextStyle(
              fontFamily: 'Plus Jakarta Sans',
              fontSize: 12,
            ),
          ),
          backgroundColor: const Color(0xFFC8556A),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 6),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
    }
  }

  Future<bool> _savePendingChanges() async {
    if (!_isEditMode) return true;
    await _saveProfile();
    if (!_isEditMode) return true;
    if (!mounted) return true;
    // Save failed: never trap the user on this tab.
    final discard = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Changes not saved'),
        content: const Text(
          'We could not save your changes. Discard them and leave, or stay and try again?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Stay'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    if (discard == true && mounted) {
      _cancelEdit();
      return true;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final live = _liveProfile;
    final completeness = _computeCompleteness(live);
    final isTablet = MediaQuery.of(context).size.width >= 600;

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.bg,
        elevation: 0,
        automaticallyImplyLeading: false,
        title: Text(
          _localizations.get('my_profile'),
          style: const TextStyle(
            fontFamily: 'Plus Jakarta Sans',
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
        actions: _buildAppBarActions(),
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFFC8556A)),
            )
          : isTablet
          ? _buildTabletLayout(live, completeness)
          : _buildPhoneLayout(live, completeness),
    );
  }

  List<Widget> _buildAppBarActions() {
    if (_isEditMode) {
      return [
        TextButton.icon(
          onPressed: _cancelEdit,
          icon: Icon(Icons.close_rounded, size: 16, color: AppColors.muted),
          label: Text(
            _localizations.get('cancel'),
            style: TextStyle(
              fontFamily: 'Plus Jakarta Sans',
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.muted,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: TextButton.icon(
            onPressed: _isSaving ? null : _saveProfile,
            style: TextButton.styleFrom(
              backgroundColor: const Color(0xFFC8556A),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
            ),
            icon: _isSaving
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.check_rounded, size: 16),
            label: Text(
              _isSaving
                  ? _localizations.get('saving')
                  : _localizations.get('save_changes'),
              style: const TextStyle(
                fontFamily: 'Plus Jakarta Sans',
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ];
    }
    return [
      Padding(
        padding: const EdgeInsets.only(right: 8),
        child: TextButton.icon(
          onPressed: _enterEditMode,
          style: TextButton.styleFrom(
            backgroundColor: const Color(0xFFC8556A),
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
          ),
          icon: const Icon(Icons.edit_rounded, size: 16),
          label: Text(
            _localizations.get('edit_profile'),
            style: const TextStyle(
              fontFamily: 'Plus Jakarta Sans',
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    ];
  }

  Future<void> _confirmAndLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text('Log out', style: TextStyle(color: AppColors.text)),
        content: Text(
          'Are you sure you want to log out?',
          style: TextStyle(color: AppColors.textSoft),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Logout'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await Supabase.instance.client.auth.signOut();
    if (mounted) context.go(AppRoutes.signUpLoginScreen);
  }

  Future<void> _openProfileSettingsSheet() async {
    final newPasswordController = TextEditingController();
    final confirmPasswordController = TextEditingController();
    var revealPasswordWithConsent = false;
    var isUpdatingPassword = false;
    final notificationUserId = SupabaseService.instance.currentUserId;
    var pushNotifications =
        notificationUserId != null &&
        PushNotificationService.isConfigured &&
        await NotificationOptInService.isEnabled(notificationUserId);
    final initialTrustSettings = _trustSettingsSnapshot();

    try {
      await showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        useRootNavigator: true,
        backgroundColor: AppColors.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        builder: (sheetContext) => StatefulBuilder(
          builder: (context, setSheetState) {
            return Material(
              color: AppColors.surface,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Profile Settings',
                        style: TextStyle(
                          fontFamily: 'Plus Jakarta Sans',
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: AppColors.text,
                        ),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        'Account access',
                        style: TextStyle(
                          fontFamily: 'Plus Jakarta Sans',
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.text,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        readOnly: true,
                        initialValue:
                            SupabaseService.instance.currentUserEmail ?? '',
                        style: TextStyle(
                          fontFamily: 'Plus Jakarta Sans',
                          color: AppColors.text,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Email address',
                          prefixIcon: Icon(Icons.email_outlined),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Material(
                        color: AppColors.surface,
                        child: ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(
                            Icons.text_fields_rounded,
                            color: Color(0xFFC8556A),
                          ),
                          title: Text(
                            'Display Settings',
                            style: TextStyle(
                              fontFamily: 'Plus Jakarta Sans',
                              fontWeight: FontWeight.w700,
                              color: AppColors.text,
                            ),
                          ),
                          subtitle: Text(
                            'Change theme and text size',
                            style: TextStyle(
                              fontFamily: 'Plus Jakarta Sans',
                              color: AppColors.muted,
                            ),
                          ),
                          trailing: Icon(
                            Icons.chevron_right_rounded,
                            color: AppColors.muted2,
                          ),
                          onTap: () => showDisplaySettingsSheet(sheetContext),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Your existing password cannot be viewed. Set a new password below; it is sent securely to your account provider and is not saved in your profile.',
                        style: TextStyle(
                          fontFamily: 'Plus Jakarta Sans',
                          fontSize: 11,
                          height: 1.4,
                          color: AppColors.muted,
                        ),
                      ),
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        value: revealPasswordWithConsent,
                        activeColor: const Color(0xFFC8556A),
                        controlAffinity: ListTileControlAffinity.leading,
                        title: Text(
                          'I consent to show the new password while I type',
                          style: TextStyle(
                            fontFamily: 'Plus Jakarta Sans',
                            fontSize: 12,
                            color: AppColors.text,
                          ),
                        ),
                        onChanged: (value) => setSheetState(
                          () => revealPasswordWithConsent = value ?? false,
                        ),
                      ),
                      TextField(
                        controller: newPasswordController,
                        obscureText: !revealPasswordWithConsent,
                        autocorrect: false,
                        enableSuggestions: false,
                        style: TextStyle(color: AppColors.text),
                        decoration: const InputDecoration(
                          labelText: 'New password',
                          prefixIcon: Icon(Icons.lock_outline_rounded),
                        ),
                      ),
                      PasswordRequirements(
                        controller: newPasswordController,
                        textColor: AppColors.muted,
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: confirmPasswordController,
                        obscureText: !revealPasswordWithConsent,
                        autocorrect: false,
                        enableSuggestions: false,
                        style: TextStyle(color: AppColors.text),
                        decoration: const InputDecoration(
                          labelText: 'Confirm new password',
                          prefixIcon: Icon(Icons.lock_reset_rounded),
                        ),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: isUpdatingPassword
                              ? null
                              : () async {
                                  final password = newPasswordController.text;
                                  if (!PasswordPolicy.isValid(password)) {
                                    ScaffoldMessenger.of(
                                      this.context,
                                    ).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          PasswordPolicy.validate(password)!,
                                        ),
                                      ),
                                    );
                                    return;
                                  }
                                  if (password !=
                                      confirmPasswordController.text) {
                                    ScaffoldMessenger.of(
                                      this.context,
                                    ).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'The password entries do not match.',
                                        ),
                                      ),
                                    );
                                    return;
                                  }
                                  setSheetState(
                                    () => isUpdatingPassword = true,
                                  );
                                  final error = await SupabaseService.instance
                                      .updateAccountPassword(password);
                                  if (!sheetContext.mounted) return;
                                  setSheetState(
                                    () => isUpdatingPassword = false,
                                  );
                                  if (error == null) {
                                    newPasswordController.clear();
                                    confirmPasswordController.clear();
                                    setSheetState(
                                      () => revealPasswordWithConsent = false,
                                    );
                                  }
                                  ScaffoldMessenger.of(
                                    this.context,
                                  ).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        error == null
                                            ? 'Password updated successfully.'
                                            : 'Unable to update password: $error',
                                      ),
                                    ),
                                  );
                                },
                          icon: isUpdatingPassword
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.password_rounded),
                          label: Text(
                            isUpdatingPassword
                                ? 'Updating password'
                                : 'Update password',
                          ),
                        ),
                      ),
                      Divider(color: AppColors.line10, height: 28),
                      SwitchListTile.adaptive(
                        value: _profileVisible,
                        onChanged: (value) =>
                            setSheetState(() => _profileVisible = value),
                        activeColor: const Color(0xFFC8556A),
                        title: Text(
                          'Visible to matches',
                          style: TextStyle(
                            fontFamily: 'Plus Jakarta Sans',
                            color: AppColors.text,
                          ),
                        ),
                        subtitle: Text(
                          'Let eligible profiles view your profile',
                          style: TextStyle(
                            fontFamily: 'Plus Jakarta Sans',
                            color: AppColors.muted,
                          ),
                        ),
                      ),
                      const GuestProfileVisibilityWidget(),
                      SwitchListTile.adaptive(
                        value: _showContactDetails,
                        onChanged: (value) =>
                            setSheetState(() => _showContactDetails = value),
                        activeThumbColor: const Color(0xFFC8556A),
                        title: Text(
                          'Show details',
                          style: TextStyle(
                            fontFamily: 'Plus Jakarta Sans',
                            color: AppColors.text,
                          ),
                        ),
                        subtitle: Text(
                          'Allow eligible members to reveal your email, phone, and address',
                          style: TextStyle(
                            fontFamily: 'Plus Jakarta Sans',
                            color: AppColors.muted,
                          ),
                        ),
                      ),
                      SwitchListTile.adaptive(
                        value: pushNotifications,
                        onChanged: PushNotificationService.isConfigured
                            ? (value) async {
                                final userId = notificationUserId;
                                if (userId == null) return;
                                try {
                                  final enabled =
                                      await NotificationOptInService.setEnabled(
                                        userId: userId,
                                        enabled: value,
                                      );
                                  if (!sheetContext.mounted) return;
                                  setSheetState(
                                    () => pushNotifications = enabled,
                                  );
                                  if (value && !enabled) {
                                    ScaffoldMessenger.of(this.context)
                                      ..hideCurrentSnackBar()
                                      ..showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'Notification permission was not granted.',
                                          ),
                                        ),
                                      );
                                  }
                                } catch (error) {
                                  if (sheetContext.mounted) {
                                    setSheetState(
                                      () => pushNotifications = !value,
                                    );
                                  }
                                  if (mounted) {
                                    ScaffoldMessenger.of(this.context)
                                      ..hideCurrentSnackBar()
                                      ..showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            'Unable to update notifications: $error',
                                          ),
                                        ),
                                      );
                                  }
                                }
                              }
                            : null,
                        activeColor: const Color(0xFFC8556A),
                        title: Text(
                          'Push notifications',
                          style: TextStyle(
                            fontFamily: 'Plus Jakarta Sans',
                            color: AppColors.text,
                          ),
                        ),
                        subtitle: Text(
                          PushNotificationService.isConfigured
                              ? 'Get alerts for interests, matches, recommendations, and messages'
                              : 'Firebase push setup is required to enable device alerts',
                          style: TextStyle(
                            fontFamily: 'Plus Jakarta Sans',
                            color: AppColors.muted,
                          ),
                        ),
                      ),
                      Divider(color: AppColors.line10, height: 28),
                      Material(
                        color: AppColors.surface,
                        child: ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(
                            Icons.help_outline_rounded,
                            color: Color(0xFFC8556A),
                          ),
                          title: Text(
                            'Help',
                            style: TextStyle(
                              fontFamily: 'Plus Jakarta Sans',
                              fontWeight: FontWeight.w700,
                              color: AppColors.text,
                            ),
                          ),
                          subtitle: Text(
                            'Contact support on our website',
                            style: TextStyle(
                              fontFamily: 'Plus Jakarta Sans',
                              color: AppColors.muted,
                            ),
                          ),
                          trailing: Icon(
                            Icons.chevron_right_rounded,
                            color: AppColors.muted2,
                          ),
                          onTap: _openCustomerSupportPage,
                        ),
                      ),
                      Divider(color: AppColors.line10),
                      Material(
                        color: AppColors.surface,
                        child: ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(
                            Icons.security_rounded,
                            color: Color(0xFFC8556A),
                          ),
                          title: Text(
                            'Security Settings',
                            style: TextStyle(
                              fontFamily: 'Plus Jakarta Sans',
                              fontWeight: FontWeight.w700,
                              color: AppColors.text,
                            ),
                          ),
                          subtitle: Text(
                            'Set a passcode or fingerprint login',
                            style: TextStyle(
                              fontFamily: 'Plus Jakarta Sans',
                              color: AppColors.muted,
                            ),
                          ),
                          trailing: Icon(
                            Icons.chevron_right_rounded,
                            color: AppColors.muted2,
                          ),
                          onTap: () async {
                            await showSecuritySettingsSheet(sheetContext);
                          },
                        ),
                      ),
                      Divider(color: AppColors.line10),
                      Material(
                        color: AppColors.surface,
                        child: ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(
                            Icons.block_outlined,
                            color: Color(0xFFE57373),
                          ),
                          title: Text(
                            'Blocked profiles',
                            style: TextStyle(
                              fontFamily: 'Plus Jakarta Sans',
                              fontWeight: FontWeight.w700,
                              color: AppColors.text,
                            ),
                          ),
                          subtitle: Text(
                            'Review or unblock profiles you blocked',
                            style: TextStyle(
                              fontFamily: 'Plus Jakarta Sans',
                              color: AppColors.muted,
                            ),
                          ),
                          trailing: Icon(
                            Icons.chevron_right_rounded,
                            color: AppColors.muted2,
                          ),
                          onTap: () async {
                            await _showBlockedProfilesSheet(sheetContext);
                          },
                        ),
                      ),
                      Material(
                        color: AppColors.surface,
                        child: ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(
                            Icons.visibility_off_outlined,
                            color: Color(0xFFC8556A),
                          ),
                          title: Text(
                            'Hidden Profiles',
                            style: TextStyle(
                              fontFamily: 'Plus Jakarta Sans',
                              fontWeight: FontWeight.w700,
                              color: AppColors.text,
                            ),
                          ),
                          subtitle: Text(
                            'Review or reveal profiles you hid',
                            style: TextStyle(
                              fontFamily: 'Plus Jakarta Sans',
                              color: AppColors.muted,
                            ),
                          ),
                          trailing: Icon(
                            Icons.chevron_right_rounded,
                            color: AppColors.muted2,
                          ),
                          onTap: () async {
                            await _showHiddenProfilesSheet(sheetContext);
                          },
                        ),
                      ),
                      Divider(color: AppColors.line10),
                      Material(
                        color: AppColors.surface,
                        child: ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(
                            Icons.gpp_maybe_outlined,
                            color: Color(0xFFE57373),
                          ),
                          title: const Text(
                            'High Security',
                            style: TextStyle(
                              fontFamily: 'Plus Jakarta Sans',
                              fontWeight: FontWeight.w700,
                              color: Color(0xFFE57373),
                            ),
                          ),
                          subtitle: Text(
                            'Account deletion & data removal (passcode/fingerprint protected)',
                            style: TextStyle(
                              fontFamily: 'Plus Jakarta Sans',
                              color: AppColors.muted,
                            ),
                          ),
                          trailing: Icon(
                            Icons.chevron_right_rounded,
                            color: AppColors.muted2,
                          ),
                          onTap: () async {
                            final unlocked = await requestHighSecurityUnlock(
                              sheetContext,
                            );
                            if (unlocked && mounted && sheetContext.mounted) {
                              _showHighSecuritySheet(sheetContext);
                            }
                          },
                        ),
                      ),
                      Divider(color: AppColors.line10),
                      Material(
                        color: AppColors.surface,
                        child: ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(
                            Icons.logout_rounded,
                            color: Color(0xFFC8556A),
                          ),
                          title: Text(
                            'Logout',
                            style: TextStyle(
                              fontFamily: 'Plus Jakarta Sans',
                              fontWeight: FontWeight.w700,
                              color: AppColors.text,
                            ),
                          ),
                          subtitle: Text(
                            'Sign out of your account on this device',
                            style: TextStyle(
                              fontFamily: 'Plus Jakarta Sans',
                              color: AppColors.muted,
                            ),
                          ),
                          onTap: () async {
                            await _confirmAndLogout();
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      );
      if (!mounted) return;
      await _saveTrustSettingsIfChanged(initialTrustSettings);
    } finally {
      newPasswordController.dispose();
      confirmPasswordController.dispose();
    }
  }

  Future<void> _showBlockedProfilesSheet(BuildContext parentContext) async {
    var profilesFuture = SupabaseService.instance.fetchBlockedProfiles();
    await showModalBottomSheet<void>(
      context: parentContext,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(sheetContext).height * 0.68,
          child: StatefulBuilder(
            builder: (context, setSheetState) => Column(
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(20, 20, 20, 12),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Blocked profiles',
                      style: TextStyle(
                        fontFamily: 'Plus Jakarta Sans',
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: AppColors.text,
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: FutureBuilder<List<Map<String, dynamic>>>(
                    future: profilesFuture,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState != ConnectionState.done) {
                        return const Center(
                          child: CircularProgressIndicator(
                            color: Color(0xFFC8556A),
                          ),
                        );
                      }
                      final profiles = snapshot.data ?? const [];
                      if (profiles.isEmpty) {
                        return Center(
                          child: Text(
                            'No blocked profiles',
                            style: TextStyle(color: AppColors.muted),
                          ),
                        );
                      }
                      return ListView.separated(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: profiles.length,
                        separatorBuilder: (_, _) =>
                            Divider(height: 1, color: AppColors.line10),
                        itemBuilder: (context, index) {
                          final profile = profiles[index];
                          final firstName = (profile['first_name'] ?? 'Member')
                              .toString();
                          final lastName = (profile['last_name'] ?? '')
                              .toString();
                          final name = lastName.isEmpty
                              ? firstName
                              : '$firstName $lastName';
                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(
                              Icons.block_rounded,
                              color: Color(0xFFE57373),
                            ),
                            title: Text(
                              name,
                              style: TextStyle(color: AppColors.text),
                            ),
                            trailing: TextButton(
                              onPressed: () async {
                                final id = (profile['user_id'] ?? '')
                                    .toString();
                                if (id.isEmpty) return;
                                final unblocked = await SupabaseService.instance
                                    .unblockUser(id);
                                if (!sheetContext.mounted) return;
                                if (unblocked) {
                                  setSheetState(
                                    () => profilesFuture = SupabaseService
                                        .instance
                                        .fetchBlockedProfiles(),
                                  );
                                } else {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Unable to unblock profile. Try again.',
                                      ),
                                    ),
                                  );
                                }
                              },
                              child: const Text('Unblock'),
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showHiddenProfilesSheet(BuildContext parentContext) async {
    var profilesFuture = SupabaseService.instance.fetchHiddenProfiles();
    await showModalBottomSheet<void>(
      context: parentContext,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(sheetContext).height * 0.68,
          child: StatefulBuilder(
            builder: (context, setSheetState) => Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Hidden Profiles',
                      style: TextStyle(
                        fontFamily: 'Plus Jakarta Sans',
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: AppColors.text,
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: FutureBuilder<List<Map<String, dynamic>>>(
                    future: profilesFuture,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState != ConnectionState.done) {
                        return const Center(
                          child: CircularProgressIndicator(
                            color: Color(0xFFC8556A),
                          ),
                        );
                      }
                      final profiles = snapshot.data ?? const [];
                      if (profiles.isEmpty) {
                        return Center(
                          child: Text(
                            'No hidden profiles',
                            style: TextStyle(color: AppColors.muted),
                          ),
                        );
                      }
                      return ListView.separated(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: profiles.length,
                        separatorBuilder: (_, _) =>
                            Divider(height: 1, color: AppColors.line10),
                        itemBuilder: (context, index) {
                          final profile = profiles[index];
                          final id = (profile['user_id'] ?? '').toString();
                          final firstName = (profile['first_name'] ?? 'Member')
                              .toString();
                          final lastName = (profile['last_name'] ?? '')
                              .toString();
                          final name = lastName.isEmpty
                              ? firstName
                              : '$firstName $lastName';
                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(
                              Icons.visibility_off_outlined,
                              color: Color(0xFFC8556A),
                            ),
                            title: Text(
                              name,
                              style: TextStyle(color: AppColors.text),
                            ),
                            trailing: TextButton(
                              onPressed: id.isEmpty
                                  ? null
                                  : () async {
                                      final revealed = await SupabaseService
                                          .instance
                                          .revealProfile(id);
                                      if (!sheetContext.mounted) return;
                                      if (revealed) {
                                        setSheetState(
                                          () => profilesFuture = SupabaseService
                                              .instance
                                              .fetchHiddenProfiles(),
                                        );
                                      } else {
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          const SnackBar(
                                            content: Text(
                                              'Unable to reveal profile. Try again.',
                                            ),
                                          ),
                                        );
                                      }
                                    },
                              child: const Text('Reveal'),
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Gated content shown only after [requestHighSecurityUnlock] succeeds.
  void _showHighSecuritySheet(BuildContext parentContext) {
    showModalBottomSheet(
      context: parentContext,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.gpp_maybe_outlined, color: Color(0xFFC8556A)),
                  SizedBox(width: 10),
                  Text(
                    'High Security',
                    style: TextStyle(
                      fontFamily: 'Plus Jakarta Sans',
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: AppColors.text,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _buildDataDeletionCard(_profile),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPhoneLayout(MyProfileData live, int completeness) {
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: ProfileHeroWidget(
            profile: live,
            completenessPercent: completeness,
            selectedImageFile: _selectedProfileImage,
            onPhotoChange: _handlePhotoChange,
            onSettingsTap: _openProfileSettingsSheet,
          ),
        ),
        SliverToBoxAdapter(
          child: ProfileCompletenessWidget(percent: completeness),
        ),
        SliverToBoxAdapter(
          child: MorePhotosWidget(
            onProfilePhotoChanged: _setGalleryProfilePhoto,
          ),
        ),
        SliverToBoxAdapter(child: ProfileCompletionTipsWidget(profile: live)),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              children: [
                const SizedBox(height: 16),
                ProfileBioWidget(profile: live.toSupabaseMap()),
                const SizedBox(height: 14),
                const MarriageGoalsWidget(),
                const SizedBox(height: 14),
                _buildHobbiesAndInterestsButton(),
                const SizedBox(height: 14),
                if (!_isEditMode) ...[
                  _buildLifestylePreferences(live),
                  const SizedBox(height: 14),
                ],
                _editing('personal')
                    ? _withSectionActions(
                        'personal',
                        EditPersonalSectionWidget(
                          section: _editSection == null ? null : 'personal',
                          initialValues: _personalEdits,
                          onChanged: (vals) {
                            setState(() => _personalEdits = vals);
                            _scheduleProfileAutosave();
                          },
                        ),
                      )
                    : ProfileInfoSectionWidget(
                        title: _localizations.get('personal_info'),
                        icon: Icons.person_outline_rounded,
                        onEdit: () => _enterEditMode('personal'),
                        fields: [
                          ProfileField(
                            _localizations.get('name'),
                            '${live.firstName} ${live.lastName}'.trim(),
                          ),
                          ProfileField(
                            _localizations.get('age'),
                            '${live.age} ${_localizations.get('years')}',
                          ),
                          ProfileField(
                            _localizations.get('gender'),
                            live.gender,
                          ),
                          ProfileField('Marital Status', live.maritalStatus),
                          ProfileField(
                            _localizations.get('dob'),
                            formatDobDdMmYyyy(live.dob),
                          ),
                          if (live.birthTime.isNotEmpty)
                            ProfileField('Time of Birth', live.birthTime),
                          if (live.birthCity.isNotEmpty)
                            ProfileField('City of Birth', live.birthCity),
                          if (live.birthDistrict.isNotEmpty)
                            ProfileField(
                              'District of Birth',
                              live.birthDistrict,
                            ),
                          if (live.birthState.isNotEmpty)
                            ProfileField('State of Birth', live.birthState),
                          ProfileField(
                            _localizations.get('mother_tongue'),
                            live.motherTongue,
                          ),
                          ProfileField(
                            _localizations.get('religion'),
                            live.religion,
                          ),
                          ProfileField(_localizations.get('caste'), live.caste),
                          if (live.drinkingStatus.isNotEmpty)
                            ProfileField('Drinking', live.drinkingStatus),
                          if (live.smokingStatus.isNotEmpty)
                            ProfileField('Smoking', live.smokingStatus),
                        ],
                      ),
                const SizedBox(height: 14),
                ProfileInfoSectionWidget(
                  title: 'Contact Details',
                  icon: Icons.contact_phone_outlined,
                  fields: _communicationProfileFields(live),
                ),
                const SizedBox(height: 14),
                ..._detailSections(live),
                _editing('family')
                    ? _withSectionActions(
                        'family',
                        EditFamilySectionWidget(
                          initialValues: _familyEdits,
                          onChanged: (vals) {
                            setState(() => _familyEdits = vals);
                            _scheduleProfileAutosave();
                          },
                        ),
                      )
                    : ProfileInfoSectionWidget(
                        title: _localizations.get('family_info'),
                        icon: Icons.family_restroom_rounded,
                        onEdit: () => _enterEditMode('family'),
                        fields: _familyProfileFields(live),
                      ),
                const SizedBox(height: 14),
                const OwnedAssetsWidget(),
                const SizedBox(height: 14),
                _editing('preferences')
                    ? _withSectionActions(
                        'preferences',
                        EditPreferencesSectionWidget(
                          initialValues: _preferencesEdits,
                          profileGender: live.gender,
                          profileMotherTongue: live.motherTongue,
                          onChanged: (vals) {
                            setState(() => _preferencesEdits = vals);
                            _scheduleProfileAutosave();
                          },
                        ),
                      )
                    : ProfileInfoSectionWidget(
                        title: _localizations.get('partner_preferences'),
                        icon: Icons.favorite_border_rounded,
                        onEdit: () => _enterEditMode('preferences'),
                        footer: _partnerHealthPreferences(),
                        fields: [
                          ProfileField(
                            _localizations.get('partner_age'),
                            live.partnerAgeRange,
                          ),
                          ProfileField(
                            _localizations.get('partner_height'),
                            live.partnerHeightRange,
                          ),
                          ProfileField(
                            _localizations.get('partner_religion'),
                            live.partnerReligionMode == 'any_religion'
                                ? 'No preference'
                                : live.partnerReligion,
                          ),
                          if (live.partnerReligionMode == 'religion_caste' &&
                              live.partnerCaste.isNotEmpty)
                            ProfileField('Partner Caste', live.partnerCaste),
                          ProfileField(
                            'Looking for gender',
                            live.partnerGender,
                          ),
                          ProfileField('Looking for', live.lookingFor),
                          ProfileField(
                            'Looking for marital status',
                            live.partnerMaritalStatus,
                          ),
                          ProfileField(
                            _localizations.get('partner_location'),
                            live.partnerPlace,
                          ),
                          ProfileField('Mother tongue', live.partnerLanguage),
                          if (live.partnerLanguages.isNotEmpty)
                            ProfileField(
                              'Other languages',
                              live.partnerLanguages,
                            ),
                        ],
                      ),
                _buildTrustSafetyCard(),
                const SizedBox(height: 10),
                _buildMembershipValidityCard(),
                const SizedBox(height: 14),
                ReferralSectionWidget(
                  referralCode: live.referralCode,
                  referralCount: live.referralCount,
                  referralCredits: live.referralCredits,
                ),
                const SizedBox(height: 14),
                LanguageSettingsWidget(
                  onSettingsTap: _openProfileSettingsSheet,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHobbiesAndInterestsButton() => SizedBox(
    width: double.infinity,
    child: OutlinedButton.icon(
      onPressed: _openHobbiesAndInterests,
      icon: const Icon(Icons.interests_outlined),
      label: const Text('Hobbies & Interests'),
    ),
  );

  Widget _buildLifestylePreferences(MyProfileData live) =>
      LifestylePreferencesWidget(
        fallbackSmoking: live.smokingStatus,
        fallbackDrinking: live.drinkingStatus,
        onEditHabits: () => _enterEditMode('personal'),
        onSaved: (values) {
          setState(() {
            _profile = _profile.copyWithEdits(
              smokingStatus: values['smoking_status'],
              drinkingStatus: values['drinking_status'],
            );
          });
        },
      );

  Widget _partnerHealthPreferences() => const Column(
    children: [
      Padding(
        padding: EdgeInsets.fromLTRB(14, 12, 14, 4),
        child: Text('Additional preferences below do not affect matching.'),
      ),
      ProfileChoiceField(
        label: 'Marital statuses (display only)',
        column: 'partner_marital_status_choices',
        choices: [
          "Doesn't matter",
          'Unmarried',
          'Widower',
          'Divorced',
          'Separated',
        ],
        exclusiveChoice: "Doesn't matter",
      ),
      ProfileChoiceField(
        label: 'Partner employed in',
        column: 'partner_employment_preferences',
        choices: ['Government', 'Private', 'Business', 'Not Working'],
        includeSavedChoices: false,
      ),
      ProfileChoiceField(
        label: 'Partner physical status',
        column: 'partner_physical_status',
        otherColumn: 'partner_physical_status_other',
        defaultChoice: 'Physically fit',
        choices: physicalStatusChoices,
      ),
      ProfileChoiceField(
        label: 'Partner eating habits',
        column: 'partner_eating_habits',
        choices: eatingHabitsChoices,
      ),
      ProfileChoiceField(
        label: 'Partner smoking preference',
        column: 'partner_smoking_preferences',
        choices: smokingChoices,
      ),
      ProfileChoiceField(
        label: 'Partner drinking preference',
        column: 'partner_drinking_preferences',
        choices: drinkingChoices,
      ),
    ],
  );

  Widget _buildTrustSafetyCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.surfaceHigh),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.shield_outlined,
                  size: 16,
                  color: AppColors.textSoft,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Trust & Safety',
                      style: TextStyle(
                        fontFamily: 'Plus Jakarta Sans',
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.text,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          EmailVerificationWidget(
            onVerified: () => _loadProfile(silent: true, rethrowOnError: true),
          ),
        ],
      ),
    );
  }

  Widget _buildDataDeletionCard(MyProfileData live) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF5A2835)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.delete_forever_outlined,
                color: Color(0xFFE57373),
                size: 20,
              ),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Delete profile and data',
                  style: TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.text,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Confirm the link sent to your account email. After confirmation, your account will be deleted within 7 days.',
            style: TextStyle(
              fontFamily: 'Plus Jakarta Sans',
              fontSize: 12,
              color: AppColors.muted,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _isSubmittingDeletionRequest
                  ? null
                  : () => _confirmDeletionEmail(live),
              icon: _isSubmittingDeletionRequest
                  ? const SizedBox.square(
                      dimension: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.email_outlined, size: 17),
              label: const Text('Confirm and send deletion request'),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFFE57373),
                side: const BorderSide(color: Color(0xFF8E3E4D)),
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                textStyle: const TextStyle(
                  fontFamily: 'Plus Jakarta Sans',
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabletLayout(MyProfileData live, int completeness) {
    return SafeArea(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: MediaQuery.of(context).size.width * 0.38,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  ProfileHeroWidget(
                    profile: live,
                    completenessPercent: completeness,
                    selectedImageFile: _selectedProfileImage,
                    onPhotoChange: _handlePhotoChange,
                    onSettingsTap: _openProfileSettingsSheet,
                  ),
                  const SizedBox(height: 14),
                  ProfileCompletenessWidget(percent: completeness),
                  const SizedBox(height: 14),
                  MorePhotosWidget(
                    onProfilePhotoChanged: _setGalleryProfilePhoto,
                  ),
                  const SizedBox(height: 14),
                  _buildTrustSafetyCard(),
                  const SizedBox(height: 10),
                  _buildMembershipValidityCard(),
                  const SizedBox(height: 14),
                  ReferralSectionWidget(
                    referralCode: live.referralCode,
                    referralCount: live.referralCount,
                    referralCredits: live.referralCredits,
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(0, 20, 20, 20),
              child: Column(
                children: [
                  ProfileBioWidget(profile: live.toSupabaseMap()),
                  const SizedBox(height: 14),
                  const MarriageGoalsWidget(),
                  const SizedBox(height: 14),
                  _buildHobbiesAndInterestsButton(),
                  const SizedBox(height: 14),
                  if (!_isEditMode) ...[
                    _buildLifestylePreferences(live),
                    const SizedBox(height: 14),
                  ],
                  _editing('personal')
                      ? _withSectionActions(
                          'personal',
                          EditPersonalSectionWidget(
                            section: _editSection == null ? null : 'personal',
                            initialValues: _personalEdits,
                            onChanged: (vals) {
                              setState(() => _personalEdits = vals);
                              _scheduleProfileAutosave();
                            },
                          ),
                        )
                      : ProfileInfoSectionWidget(
                          title: _localizations.get('personal_info'),
                          icon: Icons.person_outline_rounded,
                          onEdit: () => _enterEditMode('personal'),
                          fields: [
                            ProfileField(
                              'Full Name',
                              '${live.firstName} ${live.lastName}'.trim(),
                            ),
                            ProfileField(
                              _localizations.get('age'),
                              '${live.age} ${_localizations.get('years')}',
                            ),
                            ProfileField(
                              _localizations.get('gender'),
                              live.gender,
                            ),
                            ProfileField('Marital Status', live.maritalStatus),
                            ProfileField(
                              'Date of Birth',
                              formatDobDdMmYyyy(live.dob),
                            ),
                            if (live.birthTime.isNotEmpty)
                              ProfileField('Time of Birth', live.birthTime),
                            if (live.birthCity.isNotEmpty)
                              ProfileField('City of Birth', live.birthCity),
                            if (live.birthDistrict.isNotEmpty)
                              ProfileField(
                                'District of Birth',
                                live.birthDistrict,
                              ),
                            if (live.birthState.isNotEmpty)
                              ProfileField('State of Birth', live.birthState),
                            ProfileField(
                              _localizations.get('mother_tongue'),
                              live.motherTongue,
                            ),
                            ProfileField(
                              _localizations.get('religion'),
                              live.religion,
                            ),
                            ProfileField(
                              _localizations.get('caste'),
                              live.caste,
                            ),
                          ],
                        ),
                  const SizedBox(height: 14),
                  ProfileInfoSectionWidget(
                    title: 'Contact Details',
                    icon: Icons.contact_phone_outlined,
                    fields: _communicationProfileFields(live),
                  ),
                  const SizedBox(height: 14),
                  ..._detailSections(live),
                  _editing('family')
                      ? _withSectionActions(
                          'family',
                          EditFamilySectionWidget(
                            initialValues: _familyEdits,
                            onChanged: (vals) {
                              setState(() => _familyEdits = vals);
                              _scheduleProfileAutosave();
                            },
                          ),
                        )
                      : ProfileInfoSectionWidget(
                          title: _localizations.get('family_info'),
                          icon: Icons.family_restroom_rounded,
                          onEdit: () => _enterEditMode('family'),
                          fields: _familyProfileFields(live),
                        ),
                  const SizedBox(height: 14),
                  const OwnedAssetsWidget(),
                  const SizedBox(height: 14),
                  _editing('preferences')
                      ? _withSectionActions(
                          'preferences',
                          EditPreferencesSectionWidget(
                            initialValues: _preferencesEdits,
                            profileGender: live.gender,
                            profileMotherTongue: live.motherTongue,
                            onChanged: (vals) {
                              setState(() => _preferencesEdits = vals);
                              _scheduleProfileAutosave();
                            },
                          ),
                        )
                      : ProfileInfoSectionWidget(
                          title: _localizations.get('partner_preferences'),
                          icon: Icons.favorite_border_rounded,
                          onEdit: () => _enterEditMode('preferences'),
                          footer: _partnerHealthPreferences(),
                          fields: [
                            ProfileField('Age Range', live.partnerAgeRange),
                            ProfileField(
                              _localizations.get('height'),
                              live.partnerHeightRange,
                            ),
                            ProfileField(
                              'Religion',
                              live.partnerReligionMode == 'any_religion'
                                  ? 'No preference'
                                  : live.partnerReligion,
                            ),
                            if (live.partnerReligionMode == 'religion_caste' &&
                                live.partnerCaste.isNotEmpty)
                              ProfileField(
                                _localizations.get('caste'),
                                live.partnerCaste,
                              ),
                            ProfileField(
                              'Looking for gender',
                              live.partnerGender,
                            ),
                            ProfileField(
                              'Looking for marital status',
                              live.partnerMaritalStatus,
                            ),
                            ProfileField('Location', live.partnerPlace),
                            ProfileField('Mother tongue', live.partnerLanguage),
                            if (live.partnerLanguages.isNotEmpty)
                              ProfileField(
                                'Other languages',
                                live.partnerLanguages,
                              ),
                          ],
                        ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _handlePhotoChange() async {
    final picker = ImagePicker();

    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Change Profile Photo',
              style: TextStyle(
                fontFamily: 'Plus Jakarta Sans',
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.text,
              ),
            ),
            const SizedBox(height: 16),
            ListTile(
              leading: const Icon(
                Icons.photo_library_rounded,
                color: Color(0xFFC8556A),
              ),
              title: Text(
                'Choose from Gallery',
                style: TextStyle(
                  fontFamily: 'Plus Jakarta Sans',
                  color: AppColors.text,
                ),
              ),
              onTap: () async {
                Navigator.pop(ctx);
                SecurityService.instance.skipNextLock = true;
                final picked = await picker.pickImage(
                  source: ImageSource.gallery,
                  imageQuality: 92,
                );
                if (picked == null || !mounted) return;
                if (!await _isValidFacePhoto(picked)) return;
                SecurityService.instance.skipNextLock = true;
                final pickedFile = await cropPhoto(this.context, picked);
                if (pickedFile != null && mounted) {
                  setState(() => _selectedProfileImage = pickedFile);
                  await _uploadAndSaveProfilePhoto(pickedFile);
                }
              },
            ),
            ListTile(
              leading: const Icon(
                Icons.camera_alt_rounded,
                color: Color(0xFFC8556A),
              ),
              title: Text(
                'Take a Selfie',
                style: TextStyle(
                  fontFamily: 'Plus Jakarta Sans',
                  color: AppColors.text,
                ),
              ),
              onTap: () async {
                Navigator.pop(ctx);
                SecurityService.instance.skipNextLock = true;
                final picked = await picker.pickImage(
                  source: ImageSource.camera,
                  imageQuality: 92,
                  preferredCameraDevice: CameraDevice.front,
                );
                if (picked == null || !mounted) return;
                if (!await _isValidFacePhoto(picked)) return;
                SecurityService.instance.skipNextLock = true;
                final pickedFile = await cropPhoto(this.context, picked);
                if (pickedFile != null && mounted) {
                  setState(() => _selectedProfileImage = pickedFile);
                  await _uploadAndSaveProfilePhoto(pickedFile);
                }
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Future<bool> _isValidFacePhoto(XFile photo) async {
    final error = await FaceValidationService.validate(photo);
    if (error == null) return true;
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error)));
    }

    return false;
  }

  void _setGalleryProfilePhoto(String url) {
    setState(() {
      _selectedProfileImage = null;
      _selectedProfileImageUrl = url;
      _profile = _profile.copyWithEdits(imageUrl: url);
    });
  }

  Future<void> _uploadAndSaveProfilePhoto(XFile photo) async {
    final progress = ValueNotifier<double>(0);
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PopScope(
        canPop: false,
        child: AlertDialog(
          backgroundColor: AppColors.surface,
          content: ValueListenableBuilder<double>(
            valueListenable: progress,
            builder: (_, value, __) => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Uploading photo… ${(value * 100).round()}%',
                  style: TextStyle(color: AppColors.text),
                ),
                const SizedBox(height: 12),
                LinearProgressIndicator(value: value > 0 ? value : null),
              ],
            ),
          ),
        ),
      ),
    );
    try {
      final publicUrl = await SupabaseService.instance.uploadProfilePhoto(
        photo,
        onProgress: (p) => progress.value = p,
      );
      final saved = await SupabaseService.instance.updateProfileFields({
        'image_url': publicUrl,
      });
      if (!saved) throw StateError('Could not save your profile picture.');
      if (!mounted) return;
      _setGalleryProfilePhoto(publicUrl);
    } catch (error) {
      if (!mounted) return;
      setState(() => _selectedProfileImage = null);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(photoUploadErrorMessage(error)),
          action: photoUploadIsRetryable(error)
              ? SnackBarAction(
                  label: 'Retry',
                  onPressed: () => _uploadAndSaveProfilePhoto(photo),
                )
              : null,
        ),
      );
    } finally {
      if (mounted) Navigator.of(context, rootNavigator: true).pop();
      progress.dispose();
    }
  }
}
