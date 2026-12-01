import 'dart:io';
import 'dart:ui';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import '../../../services/security_service.dart';
import '../../../core/astrology_match_data.dart';
import '../../../core/nakshatra_names.dart';
import '../../../core/india_location_data.dart';
import '../../../core/profile_date_utils.dart';
import '../../../core/professional_education_data.dart';
import '../../../core/profile_income_data.dart';
import '../../../core/profile_relationship_data.dart';
import '../../../core/religion_caste_data.dart';
import '../../../core/signup_completion.dart';
import '../../../core/world_location_data.dart';
import '../../../services/supabase_service.dart';
import '../../../services/app_localizations.dart';
import '../../../services/face_validation_service.dart';
import '../../../widgets/searchable_option_field.dart';
import 'partner_caste_picker.dart';
import 'package:adithyamatrimony/theme/app_colors.dart';

class _LastTwoVisibleController extends TextEditingController {
  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    final visibleText = text.length <= 2
        ? text
        : '${'•' * (text.length - 2)}${text.substring(text.length - 2)}';
    return TextSpan(style: style, text: visibleText);
  }
}

class SignupFieldsWidget extends StatefulWidget {
  static const List<String> sectionTitles = [
    'Personal Details',
    'Professional & Physical',
    'Looking For',
    'Family Details',
    'Final Details',
  ];

  final GlobalKey<FormState> formKey;
  final int sectionIndex;
  final bool basicProfileOnly;
  final ValueChanged<Map<String, dynamic>>? onDataChanged;
  final XFile? selectedImageFile;
  final ValueChanged<XFile?>? onImageChanged;
  final ValueChanged<bool>? onPhotoUploadingChanged;
  final Map<String, dynamic> initialData;
  final String initialReferralCode;
  final String initialPhone;

  const SignupFieldsWidget({
    super.key,
    required this.formKey,
    this.sectionIndex = 0,
    this.basicProfileOnly = false,
    this.onDataChanged,
    this.selectedImageFile,
    this.onImageChanged,
    this.onPhotoUploadingChanged,
    this.initialData = const {},
    this.initialReferralCode = '',
    this.initialPhone = '',
  });

  @override
  State<SignupFieldsWidget> createState() => _SignupFieldsWidgetState();
}

class _SignupFieldsWidgetState extends State<SignupFieldsWidget> {
  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _otherNameController = TextEditingController();
  final _phoneController = _LastTwoVisibleController();
  final _confirmPhoneController = TextEditingController();
  final _dobController = TextEditingController();
  final _jobController = TextEditingController();
  final _jobOtherController = TextEditingController();
  final _educationController = TextEditingController();
  final _educationOtherController = TextEditingController();
  final _schoolController = TextEditingController();
  final _collegeController = TextEditingController();
  final _universityController = TextEditingController();
  final _motherTongueOtherController = TextEditingController();
  final _religionOtherController = TextEditingController();
  final _partnerReligionOtherController = TextEditingController();
  final _casteOtherController = TextEditingController();
  final _subcasteController = TextEditingController();
  final _cityOtherController = TextEditingController();
  final _currentCityController = TextEditingController();
  final _stayReasonOtherController = TextEditingController();
  final _primaryAddressStayPeriodController = TextEditingController();
  final _heightController = TextEditingController();
  final _weightController = TextEditingController();
  final _pinCodeController = TextEditingController();
  final _houseNameNumberController = TextEditingController();
  final _streetNameController = TextEditingController();
  final _villageController = TextEditingController();
  final _parentsContactController = TextEditingController();
  String _parentsResidingCountry = 'India';
  final _parentsNameController = TextEditingController();
  final _parentsJobController = TextEditingController();
  final _referralController = TextEditingController();
  final _birthTimeHourController = TextEditingController();
  final _birthTimeMinuteController = TextEditingController();
  final _birthCityOtherController = TextEditingController();
  final _birthDistrictController = TextEditingController();
  final ImagePicker _picker = ImagePicker();

  XFile? _selectedImageFile;
  String? _uploadedProfileImageUrl;
  bool _isPhotoBusy = false;
  bool _isGettingLocation = false;
  double _photoProgress = 0;
  String _citizenshipSelection = 'Indian';
  String? _workingStatusSelection;
  String _selectedGender = '';
  final ValueNotifier<int> _completion = ValueNotifier<int>(0);
  String _selectedMaritalStatus = 'Single';
  String _lookingFor = kDefaultLookingFor;
  String? _selectedYearlyIncome;
  String _profileManagedBy = 'self';
  String _partnerMaritalStatus = 'Single';
  final Set<String> _partnerReligions = {};
  String? _selectedState;
  String? _selectedDistrict;
  final _districtOtherController = TextEditingController();
  String? _selectedCity;
  String? _stayDuration;
  String? _stayReasonSelection;
  String? _jobSelection;
  String? _educationSelection;
  String? _motherTongueSelection;
  String? _religionSelection;
  String? _casteSelection;
  final Set<String> _partnerCastes = {};
  String? _complexionSelection;
  String? _birthStateSelection;
  String _birthCountry = 'India';
  Map<String, List<String>> _worldStates = {};
  String? _birthDistrictSelection;
  String? _birthCitySelection;
  String _birthTimePeriod = 'AM';
  String? _horoscopeStarSelection;
  bool _astrologyOptedIn = false;
  bool _currentCitySameAsPrimaryAddress = false;
  bool _truthfulnessConfirmed = true;

  @override
  void initState() {
    super.initState();
    _selectedImageFile = widget.selectedImageFile;
    _referralController.text = widget.initialReferralCode.trim();
    _phoneController.text = _lastTenPhoneDigits(widget.initialPhone);
    _restoreInitialData(widget.initialData);
    _completion.value = signupCompletionPercent(_collectData());
    WorldLocationData.load().then((data) {
      if (mounted) setState(() => _worldStates = data);
    });
    for (final controller in [
      _firstNameController,
      _lastNameController,
      _otherNameController,
      _phoneController,
      _dobController,
      _jobController,
      _educationController,
      _schoolController,
      _collegeController,
      _universityController,
      _currentCityController,
      _primaryAddressStayPeriodController,
      _heightController,
      _weightController,
      _pinCodeController,
      _houseNameNumberController,
      _streetNameController,
      _villageController,
      _parentsContactController,
      _parentsNameController,
      _parentsJobController,
      _referralController,
      _birthTimeHourController,
      _birthTimeMinuteController,
      _birthDistrictController,
      _districtOtherController,
      _birthCityOtherController,
    ]) {
      controller.addListener(_notifyChanged);
    }
    _jobOtherController.addListener(() {
      if (_jobSelection == kProfessionalOtherOption) {
        _jobController.text = _jobOtherController.text;
      }
    });
    _educationOtherController.addListener(() {
      if (_educationSelection == kProfessionalOtherOption) {
        _educationController.text = _educationOtherController.text;
      }
    });
    _motherTongueOtherController.addListener(_notifyChanged);
    _religionOtherController.addListener(_notifyChanged);
    _partnerReligionOtherController.addListener(_notifyChanged);
    _casteOtherController.addListener(_notifyChanged);
    _subcasteController.addListener(_notifyChanged);
    _stayReasonOtherController.addListener(() {
      if (_stayReasonSelection == kLocationOther) {
        _notifyChanged();
      }
    });
    _cityOtherController.addListener(() {
      if (_selectedCity == kLocationOther) _notifyChanged();
    });
  }

  void _restoreInitialData(Map<String, dynamic> data) {
    String value(String key) => (data[key] ?? '').toString();
    String? option(String key, List<String> options) {
      final candidate = value(key);
      return options.contains(candidate) ? candidate : null;
    }

    _firstNameController.text = value('first_name');
    _lastNameController.text = value('last_name');
    _otherNameController.text = value('other_name');
    final initialPhone = value('phone').isEmpty
        ? widget.initialPhone
        : value('phone');
    _phoneController.text = _lastTenPhoneDigits(initialPhone);
    _confirmPhoneController.text = _phoneController.text;
    _dobController.text = value('dob');
    _otherNameController.text = value('other_name');
    _jobController.text = value('job').replaceFirst(' (user added)', '');
    _jobSelection = kOccupationOptions.contains(value('job'))
        ? value('job')
        : value('job').isEmpty
        ? null
        : kProfessionalOtherOption;
    if (_jobSelection == kProfessionalOtherOption) {
      _jobOtherController.text = _jobController.text;
    }
    _educationController.text = value(
      'education',
    ).replaceFirst(' (user added)', '');
    _educationSelection = kEducationOptions.contains(value('education'))
        ? value('education')
        : value('education').isEmpty
        ? null
        : kProfessionalOtherOption;
    if (_educationSelection == kProfessionalOtherOption) {
      _educationOtherController.text = _educationController.text;
    }
    _schoolController.text = value('school_name');
    _collegeController.text = value('college_name');
    _universityController.text = value('university_name');
    _motherTongueOtherController.text = value(
      'mother_tongue',
    ).replaceFirst(' (user added)', '');
    _religionOtherController.text = value(
      'religion',
    ).replaceFirst(' (user added)', '');
    _partnerReligionOtherController.text = value(
      'partner_religion',
    ).replaceFirst(' (user added)', '');
    _casteOtherController.text = value(
      'caste',
    ).replaceFirst(' (user added)', '');
    _subcasteController.text = value('subcaste');
    _currentCityController.text = value('current_city');
    _cityOtherController.text = value('city').replaceFirst(' (user added)', '');
    _stayReasonOtherController.text = value(
      'stay_reason',
    ).replaceFirst(' (user added)', '');
    _primaryAddressStayPeriodController.text = value(
      'primary_address_stay_period',
    );
    _heightController.text = value('height_cm');
    _weightController.text = value('weight_kg');
    _pinCodeController.text = value('pincode');
    _houseNameNumberController.text = value('house_name_number');
    _streetNameController.text = value('street_name');
    _villageController.text = value('village');
    _parentsNameController.text = value('parents_name');
    _parentsJobController.text = value('parents_job');
    _parentsResidingCountry = value('parents_residing_country').isEmpty
        ? 'India'
        : value('parents_residing_country');
    _parentsContactController.text = value(
      'parents_contact',
    ).replaceFirst('+91', '').trim();
    if (data.containsKey('referred_by_code')) {
      _referralController.text = value('referred_by_code');
    }
    _selectedGender = option('gender', kProfileGenders) ?? '';
    _selectedMaritalStatus =
        option('marital_status', kMaritalStatuses) ?? 'Single';
    _lookingFor = value('looking_for').isEmpty
        ? kDefaultLookingFor
        : value('looking_for');
    _profileManagedBy =
        option('profile_managed_by', kProfileCreators) ?? 'self';
    _partnerMaritalStatus =
        option('partner_marital_status', kPartnerMaritalOptions) ?? 'Single';
    _selectedYearlyIncome = option('yearly_income', kYearlyIncomeOptions);
    _workingStatusSelection = option('working_status', const [
      'Working',
      'Student',
      'Not working',
    ]);
    _citizenshipSelection = value('citizenship').isEmpty
        ? 'Indian'
        : value('citizenship');
    _religionSelection = value('religion').contains(' (user added)')
        ? kOtherOption
        : option('religion', kReligions);
    _casteSelection = _religionSelection == null
        ? null
        : value('caste').contains(' (user added)')
        ? kOtherOption
        : option('caste', castesFor(_religionSelection));
    _selectedState = option('state_name', kIndianStatesAndUnionTerritories);
    _selectedDistrict = _selectedState == null
        ? null
        : option('district', districtsForState(_selectedState!));
    _selectedCity = _selectedDistrict == null
        ? null
        : option('city', citiesForDistrict(_selectedDistrict!));
    _stayDuration = value('stay_duration').isEmpty
        ? null
        : value('stay_duration');
    _stayReasonSelection = value('stay_reason').contains(' (user added)')
        ? kLocationOther
        : option('stay_reason', kStayReasonOptions);
    _currentCitySameAsPrimaryAddress =
        data['current_city_same_as_primary_address'] == true;
    _complexionSelection = value('complexion').isEmpty
        ? null
        : value('complexion');
    final birthTime = RegExp(
      r'^(\d{1,2}):(\d{2})\s*(AM|PM)$',
      caseSensitive: false,
    ).firstMatch(value('horoscope_birth_time').toUpperCase());
    if (birthTime != null) {
      _birthTimeHourController.text = birthTime.group(1)!;
      _birthTimeMinuteController.text = birthTime.group(2)!;
      _birthTimePeriod = birthTime.group(3)!.toUpperCase();
    }
    _astrologyOptedIn =
        value('horoscope_star').isNotEmpty ||
        value('birth_city').isNotEmpty ||
        birthTime != null;
    _horoscopeStarSelection = value('horoscope_star').isEmpty
        ? null
        : value('horoscope_star');
    _birthCountry = value('birth_country').isEmpty
        ? 'India'
        : value('birth_country');
    _birthStateSelection = value('birth_state').isEmpty
        ? null
        : value('birth_state');
    _birthDistrictSelection = value('birth_district').isEmpty
        ? null
        : value('birth_district');
    _birthCitySelection = value('birth_city').isEmpty
        ? null
        : value('birth_city');
    _birthDistrictController.text = value('birth_district');
    _birthCityOtherController.text = value(
      'birth_city',
    ).replaceFirst(' (user added)', '');
    _partnerReligions
      ..clear()
      ..addAll(
        value('partner_religion')
            .split(',')
            .map((religion) => religion.trim())
            .where((religion) => religion.isNotEmpty),
      );
    _partnerCastes
      ..clear()
      ..addAll(splitPartnerCastes(value('partner_caste')));
    _uploadedProfileImageUrl = value('image_url').startsWith('http')
        ? value('image_url')
        : null;
    _truthfulnessConfirmed = data['truthfulness_confirmed'] != false;
  }

  String _lastTenPhoneDigits(String phone) {
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    return digits.length > 10 ? digits.substring(digits.length - 10) : digits;
  }

  @override
  void didUpdateWidget(covariant SignupFieldsWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selectedImageFile != oldWidget.selectedImageFile) {
      _selectedImageFile = widget.selectedImageFile;
    }
    if (widget.initialReferralCode != oldWidget.initialReferralCode &&
        widget.initialReferralCode.trim().isNotEmpty) {
      _referralController.text = widget.initialReferralCode.trim();
    }
    if (oldWidget.initialData.isEmpty && widget.initialData.isNotEmpty) {
      _restoreInitialData(widget.initialData);
    }
  }

  // First name must be a single word; last name may contain multiple
  // words/initials (e.g. "D. K." or "Sharma Rao").
  static final RegExp _firstNamePattern = RegExp(r"^[A-Za-z'-]+$");
  static final RegExp _lastNamePattern = RegExp(r"^[A-Za-z][A-Za-z'.\- ]*$");

  String? _validateFirstName(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return 'First name is required';
    if (trimmed.contains(' ') || !_firstNamePattern.hasMatch(trimmed)) {
      return 'First name must be a single word';
    }
    return null;
  }

  String? _validateLastName(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return 'Last name is required';
    if (!_lastNamePattern.hasMatch(trimmed)) return 'Enter a valid last name';
    return null;
  }

  String _userAddedValue(String value) {
    final trimmed = value.trim();
    return trimmed.isEmpty ? '' : '$trimmed (user added)';
  }

  String get _partnerGender => switch (_selectedGender) {
    'Male' => 'Female',
    'Female' => 'Male',
    _ => '',
  };

  bool _nameWarningShown = false;

  Future<bool> _confirmPermanent(String title, String message) async {
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          FilledButton(
            key: const Key('permanent-continue'),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text('Continue'),
          ),
        ],
      ),
    );
    return confirmed == true;
  }

  Future<void> _warnNameLocked() async {
    if (_nameWarningShown) return;
    _nameWarningShown = true;
    await _confirmPermanent(
      'Name cannot be changed later',
      'Please enter your name carefully. It cannot be changed later.',
    );
  }

  Future<void> _selectGender(String gender) async {
    if (gender == _selectedGender) return;
    final confirmed = await _confirmPermanent(
      'Gender cannot be changed later',
      'You selected $gender. Your gender cannot be changed later.',
    );
    if (!confirmed || !mounted) return;
    setState(() => _selectedGender = gender);
    _notifyChanged();
  }

  String _birthCityValue() =>
      _birthCountry != 'India' || _birthCitySelection == kLocationOther
      ? _birthCityOtherController.text.trim()
      : (_birthCitySelection ?? '');

  String _birthDistrictValue() => _birthCountry != 'India'
      ? ''
      : _birthDistrictSelection == 'Other district'
      ? _birthDistrictController.text.trim()
      : (_birthDistrictSelection ?? '');

  String _districtValue() => _selectedDistrict == 'Other district'
      ? _districtOtherController.text.trim()
      : (_selectedDistrict ?? '');

  Future<void> _fillLocationFromDevice() async {
    if (_isGettingLocation) return;
    setState(() => _isGettingLocation = true);
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw StateError('Turn on location services and try again.');
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied) {
        throw StateError('Location permission was not granted.');
      }
      if (permission == LocationPermission.deniedForever) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text(
                'Allow location access in Settings, or enter your location manually.',
              ),
              action: SnackBarAction(
                label: 'Settings',
                onPressed: Geolocator.openAppSettings,
              ),
            ),
          );
        }
        return;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(seconds: 15),
        ),
      );
      final placemarks = await placemarkFromCoordinates(
        position.latitude,
        position.longitude,
      );
      if (placemarks.isEmpty) {
        throw StateError(
          'Could not identify your location. Enter it manually.',
        );
      }
      final place = placemarks.first;
      final stateName = place.administrativeArea?.trim() ?? '';
      final districtName = place.subAdministrativeArea?.trim() ?? '';
      final cityName = [place.locality, place.subLocality, place.name]
          .whereType<String>()
          .map((value) => value.trim())
          .firstWhere((value) => value.isNotEmpty, orElse: () => '');
      final state = kIndianStatesAndUnionTerritories.cast<String?>().firstWhere(
        (value) => value?.toLowerCase() == stateName.toLowerCase(),
        orElse: () => null,
      );
      if (state == null || (place.country ?? '').toLowerCase() != 'india') {
        throw StateError(
          'Automatic location is available for India. Enter your location manually.',
        );
      }

      final districtOptions = districtsForState(state);
      final district = districtOptions.cast<String?>().firstWhere(
        (value) => value?.toLowerCase() == districtName.toLowerCase(),
        orElse: () => null,
      );
      final selectedDistrict =
          district ??
          (districtOptions.contains('Other district')
              ? 'Other district'
              : null);
      final cityOptions = selectedDistrict == null
          ? const <String>[]
          : citiesForDistrict(selectedDistrict);
      final city = cityOptions.cast<String?>().firstWhere(
        (value) => value?.toLowerCase() == cityName.toLowerCase(),
        orElse: () => null,
      );

      if (!mounted) return;
      setState(() {
        _selectedState = state;
        _selectedDistrict = selectedDistrict;
        _districtOtherController.text = district == null ? districtName : '';
        _selectedCity =
            city ??
            (cityOptions.contains(kLocationOther) ? kLocationOther : null);
        _cityOtherController.text = city == null ? cityName : '';
      });
      _notifyChanged();
      if (selectedDistrict == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'State was filled, but the district was not recognized. Please select it manually.',
            ),
          ),
        );
      }
    } on LocationServiceDisabledException {
      _showLocationError('Turn on location services and try again.');
    } on PermissionDeniedException {
      _showLocationError(
        'Location permission was not granted. Enter your location manually.',
      );
    } catch (error) {
      _showLocationError(
        error is StateError
            ? error.message.toString()
            : 'Could not get your location. Enter it manually.',
      );
    } finally {
      if (mounted) setState(() => _isGettingLocation = false);
    }
  }

  void _showLocationError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  String _parentPhoneValue() {
    final phone = _parentsContactController.text.trim();
    if (_parentsResidingCountry != 'India') {
      return phone.replaceAll(RegExp(r'[\s()-]'), '');
    }
    return '+91 $phone';
  }

  Map<String, dynamic> _collectData() {
    final dob = _dobController.text.trim();
    final religion = _religionSelection == kOtherOption
        ? _userAddedValue(_religionOtherController.text)
        : (_religionSelection ?? '');
    if (widget.basicProfileOnly) {
      return {
        'first_name': _firstNameController.text.trim(),
        'last_name': _lastNameController.text.trim(),
        'phone': '+91${_phoneController.text.trim()}',
        'dob': dob,
        'age': profileAgeFromDateOfBirth(dob) ?? 0,
        'gender': _selectedGender,
        'marital_status': _selectedMaritalStatus,
        'religion': religion,
        'caste': _casteSelection == kOtherOption
            ? _userAddedValue(_casteOtherController.text)
            : (_casteSelection ?? ''),
        'looking_for': _lookingFor,
        'profile_managed_by': _profileManagedBy,
        'referred_by_code': _referralController.text.trim(),
        'image_url': _uploadedProfileImageUrl ?? '',
        'truthfulness_confirmed': _truthfulnessConfirmed,
      };
    }
    return {
      'first_name': _firstNameController.text.trim(),
      'last_name': _lastNameController.text.trim(),
      'other_name': _otherNameController.text.trim(),
      'phone': '+91${_phoneController.text.trim()}',
      'dob': dob,
      'age': profileAgeFromDateOfBirth(dob) ?? 0,
      'birth_city': _astrologyOptedIn ? _birthCityValue() : '',
      'astrology_opted_in': _astrologyOptedIn,
      'birth_district': _astrologyOptedIn ? _birthDistrictValue() : '',
      'birth_state': _astrologyOptedIn ? (_birthStateSelection ?? '') : '',
      'birth_country': _astrologyOptedIn ? _birthCountry : '',
      'horoscope_birth_time':
          _astrologyOptedIn &&
              _birthTimeHourController.text.trim().isNotEmpty &&
              _birthTimeMinuteController.text.trim().isNotEmpty
          ? '${_birthTimeHourController.text.trim().padLeft(2, '0')}:${_birthTimeMinuteController.text.trim().padLeft(2, '0')} $_birthTimePeriod'
          : '',
      'horoscope_star': _astrologyOptedIn
          ? (_horoscopeStarSelection ?? '')
          : '',
      'gender': _selectedGender,
      'marital_status': _selectedMaritalStatus,
      'looking_for': _lookingFor,
      'profile_managed_by': _profileManagedBy,
      'partner_gender': _partnerGender,
      'partner_marital_status': _partnerMaritalStatus,
      'partner_religion_mode': _partnerReligions.isEmpty
          ? 'any_religion'
          : 'religion_only',
      'partner_religion': _partnerReligions.isEmpty
          ? 'No religion preference'
          : _partnerReligions
                .map(
                  (religion) => religion == kOtherOption
                      ? _userAddedValue(_partnerReligionOtherController.text)
                      : religion,
                )
                .where((religion) => religion.isNotEmpty)
                .join(', '),
      'partner_caste': _partnerCastes.join(kPartnerCasteDelimiter),
      'working_status': _workingStatusSelection ?? '',
      'citizenship': _citizenshipSelection,
      'job':
          _workingStatusSelection == 'Working' &&
              _jobSelection == kProfessionalOtherOption
          ? _userAddedValue(_jobController.text)
          : _workingStatusSelection == 'Working'
          ? _jobController.text.trim()
          : '',
      'yearly_income': _workingStatusSelection == 'Not working'
          ? ''
          : (_selectedYearlyIncome ?? ''),
      'education': _educationSelection == kProfessionalOtherOption
          ? _userAddedValue(_educationController.text)
          : _educationController.text.trim(),
      'school_name': _schoolController.text.trim(),
      'college_name': _showsHigherEducationFields
          ? _collegeController.text.trim()
          : '',
      'university_name': _showsHigherEducationFields
          ? _universityController.text.trim()
          : '',
      'mother_tongue': _motherTongueSelection == 'Other'
          ? _userAddedValue(_motherTongueOtherController.text)
          : (_motherTongueSelection ?? ''),
      'religion': religion,
      'caste': _casteSelection == kOtherOption
          ? _userAddedValue(_casteOtherController.text)
          : (_casteSelection ?? ''),
      'subcaste': _subcasteController.text.trim(),
      'state_name': _selectedState ?? '',
      'district': _districtValue(),
      'city': _selectedCity == kLocationOther
          ? _userAddedValue(_cityOtherController.text)
          : (_selectedCity ?? ''),
      'place': _composePlace(),
      'current_city': _currentCitySameAsPrimaryAddress
          ? _composePlace()
          : _currentCityController.text.trim(),
      'current_city_same_as_primary_address': _currentCitySameAsPrimaryAddress,
      'primary_address': _composePlace(),
      'primary_address_stay_period': _primaryAddressStayPeriodController.text
          .trim(),
      'stay_duration': _currentCitySameAsPrimaryAddress
          ? ''
          : (_stayDuration ?? ''),
      'stay_reason': _currentCitySameAsPrimaryAddress
          ? ''
          : (_stayReasonSelection == kLocationOther
                ? _userAddedValue(_stayReasonOtherController.text)
                : (_stayReasonSelection ?? '')),
      'height_cm': _heightController.text.trim(),
      'weight_kg': _weightController.text.trim(),
      'pincode': _pinCodeController.text.trim(),
      'house_name_number': _houseNameNumberController.text.trim(),
      'street_name': _streetNameController.text.trim(),
      'village': _villageController.text.trim(),
      'complexion': _complexionSelection ?? '',
      'parents_name': _parentsNameController.text.trim(),
      'parents_job': _parentsJobController.text.trim(),
      'parents_residing_country': _parentsResidingCountry,
      'parents_contact': _parentPhoneValue(),
      'truthfulness_confirmed': _truthfulnessConfirmed,
      'referred_by_code': _referralController.text.trim(),
      'image_url': _uploadedProfileImageUrl ?? '',
    };
  }

  bool get _showsHigherEducationFields =>
      _educationSelection != 'High School' &&
      _educationSelection != 'Higher Secondary';

  String _composePlace() {
    final city = _selectedCity == kLocationOther
        ? _cityOtherController.text.trim()
        : (_selectedCity ?? '');
    if (city.isEmpty) return '';
    return _selectedState == null ? city : '$city, $_selectedState';
  }

  void _onStateSelected(String? value) {
    setState(() {
      _selectedState = value;
      _selectedDistrict = null;
      _districtOtherController.clear();
      _selectedCity = null;
      _cityOtherController.clear();
    });
    _notifyChanged();
  }

  void _onDistrictSelected(String? value) {
    setState(() {
      _selectedDistrict = value;
      _districtOtherController.clear();
      _selectedCity = null;
      _cityOtherController.clear();
    });
    _notifyChanged();
  }

  void _onCitySelected(String? value) {
    setState(() => _selectedCity = value);
    _notifyChanged();
  }

  void _onStayReasonSelected(String? value) {
    setState(() {
      _stayReasonSelection = value;
    });
    _notifyChanged();
  }

  void _notifyChanged() {
    final data = _collectData();
    _completion.value = signupCompletionPercent(data);
    widget.onDataChanged?.call(data);
  }

  void _onJobSelected(String? value) {
    setState(() {
      _jobSelection = value;
      _jobController.text = value == kProfessionalOtherOption
          ? _jobOtherController.text
          : (value ?? '');
    });
    _notifyChanged();
  }

  void _onEducationSelected(String? value) {
    setState(() {
      _educationSelection = value;
      _educationController.text = value == kProfessionalOtherOption
          ? _educationOtherController.text
          : (value ?? '');
      if (value == 'High School' || value == 'Higher Secondary') {
        _collegeController.clear();
        _universityController.clear();
      }
    });
    _notifyChanged();
  }

  Future<void> _pickImage(ImageSource source) async {
    if (_isPhotoBusy) return;
    SecurityService.instance.skipNextLock = true;
    setState(() => _isPhotoBusy = true);
    widget.onPhotoUploadingChanged?.call(true);
    XFile? pickedForRetry;
    try {
      final pickedFile = await _picker.pickImage(
        source: source,
        imageQuality: 92,
        maxWidth: 1200,
        preferredCameraDevice: CameraDevice.front,
      );
      if (pickedFile == null || !mounted) return;
      pickedForRetry = pickedFile;
      final faceError = await FaceValidationService.validate(pickedFile);
      if (faceError != null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(faceError)));
        return;
      }
      await _uploadPicked(pickedFile);
    } catch (error) {
      if (!mounted) return;
      _showUploadFailure(error, pickedForRetry, source);
    } finally {
      if (mounted) {
        setState(() {
          _isPhotoBusy = false;
          _photoProgress = 0;
        });
      }
      widget.onPhotoUploadingChanged?.call(false);
    }
  }

  Future<void> _uploadPicked(XFile pickedFile) async {
    setState(() {
      _selectedImageFile = pickedFile;
      _uploadedProfileImageUrl = null;
    });
    widget.onImageChanged?.call(_selectedImageFile);
    _notifyChanged();
    final uploadedUrl = await SupabaseService.instance.uploadProfilePhoto(
      pickedFile,
      onProgress: (p) {
        if (mounted) setState(() => _photoProgress = p);
      },
    );
    if (!mounted) return;
    setState(() => _uploadedProfileImageUrl = uploadedUrl);
    _notifyChanged();
  }

  void _showUploadFailure(Object error, XFile? file, ImageSource source) {
    setState(() {
      _selectedImageFile = null;
      _uploadedProfileImageUrl = null;
    });
    widget.onImageChanged?.call(null);
    _notifyChanged();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(photoUploadErrorMessage(error)),
          duration: const Duration(seconds: 8),
          action: file != null && photoUploadIsRetryable(error)
              ? SnackBarAction(
                  label: 'Retry',
                  onPressed: () => _retryUpload(file, source),
                )
              : null,
        ),
      );
  }

  Future<void> _retryUpload(XFile file, ImageSource source) async {
    if (_isPhotoBusy) return;
    setState(() => _isPhotoBusy = true);
    widget.onPhotoUploadingChanged?.call(true);
    try {
      await _uploadPicked(file);
    } catch (error) {
      if (mounted) _showUploadFailure(error, file, source);
    } finally {
      if (mounted) {
        setState(() {
          _isPhotoBusy = false;
          _photoProgress = 0;
        });
      }
      widget.onPhotoUploadingChanged?.call(false);
    }
  }

  void _showPhotoPickerSheet() {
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
              'Add Profile Photo',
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
              onTap: () {
                Navigator.pop(ctx);
                _pickImage(ImageSource.gallery);
              },
            ),
            ListTile(
              leading: const Icon(
                Icons.camera_alt_rounded,
                color: Color(0xFFC8556A),
              ),
              title: Text(
                'Take a Photo',
                style: TextStyle(
                  fontFamily: 'Plus Jakarta Sans',
                  color: AppColors.text,
                ),
              ),
              onTap: () {
                Navigator.pop(ctx);
                _pickImage(ImageSource.camera);
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _completion.dispose();
    _phoneController.dispose();
    _confirmPhoneController.dispose();
    _dobController.dispose();
    _jobController.dispose();
    _jobOtherController.dispose();
    _educationController.dispose();
    _educationOtherController.dispose();
    _schoolController.dispose();
    _collegeController.dispose();
    _universityController.dispose();
    _motherTongueOtherController.dispose();
    _religionOtherController.dispose();
    _partnerReligionOtherController.dispose();
    _casteOtherController.dispose();
    _subcasteController.dispose();
    _currentCityController.dispose();
    _cityOtherController.dispose();
    _stayReasonOtherController.dispose();
    _primaryAddressStayPeriodController.dispose();
    _heightController.dispose();
    _weightController.dispose();
    _pinCodeController.dispose();
    _houseNameNumberController.dispose();
    _streetNameController.dispose();
    _villageController.dispose();
    _parentsContactController.dispose();
    _parentsNameController.dispose();
    _parentsJobController.dispose();
    _referralController.dispose();
    _birthTimeHourController.dispose();
    _birthTimeMinuteController.dispose();
    _birthCityOtherController.dispose();
    _birthDistrictController.dispose();
    _districtOtherController.dispose();
    _firstNameController.dispose();
    _lastNameController.dispose();
    _otherNameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.basicProfileOnly) {
      return Column(
        children: [
          _buildSection(
            title: 'Basic Details',
            icon: Icons.person_outline_rounded,
            children: [
              FormField<String>(
                validator: (_) =>
                    _uploadedProfileImageUrl?.startsWith('http') == true
                    ? null
                    : 'Profile photo is required',
                builder: (state) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildPhotoUpload(),
                    if (state.hasError) ...[
                      const SizedBox(height: 4),
                      Text(
                        state.errorText!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),
              _buildField(
                controller: _firstNameController,
                label: AppLocalizations().get('first_name'),
                hint: 'e.g. Priya',
                icon: Icons.badge_outlined,
                isRequiredLabel: true,
                validator: _validateFirstName,
                onTap: _warnNameLocked,
              ),
              const SizedBox(height: 14),
              _buildField(
                controller: _lastNameController,
                label: AppLocalizations().get('last_name'),
                hint: 'e.g. Sharma',
                icon: Icons.badge_outlined,
                isRequiredLabel: true,
                validator: _validateLastName,
                onTap: _warnNameLocked,
              ),
              const SizedBox(height: 14),
              _buildField(
                controller: _dobController,
                label: AppLocalizations().get('dob'),
                hint: 'DD/MM/YYYY',
                icon: Icons.cake_outlined,
                readOnly: true,
                onTap: _selectDateOfBirth,
                suffixIcon: IconButton(
                  icon: Icon(
                    Icons.calendar_month_outlined,
                    size: 18,
                    color: AppColors.muted,
                  ),
                  onPressed: _selectDateOfBirth,
                ),
                validator: _validateDateOfBirth,
              ),
              const SizedBox(height: 14),
              _buildGenderSelector(),
              const SizedBox(height: 14),
              FormField<String>(
                key: const ValueKey('basic-religion'),
                validator: (_) =>
                    _religionSelection == null ? 'Select your religion' : null,
                builder: (state) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SearchableOptionField(
                      label: AppLocalizations().get('religion'),
                      value: _religionSelection,
                      options: kReligions,
                      onChanged: (value) {
                        if (value == _religionSelection) return;
                        setState(() {
                          _religionSelection = value;
                          _casteSelection = null;
                          _partnerCastes.clear();
                          _casteOtherController.clear();
                        });
                        state.didChange(value);
                        _notifyChanged();
                      },
                    ),
                    if (state.hasError) ...[
                      const SizedBox(height: 4),
                      Text(
                        state.errorText!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (_religionSelection == kOtherOption) ...[
                const SizedBox(height: 14),
                _buildField(
                  controller: _religionOtherController,
                  label: 'Enter Religion',
                  hint: 'Enter your religion',
                  icon: Icons.edit_outlined,
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Enter your religion'
                      : null,
                ),
              ],
              if (_religionSelection != null) ...[
                const SizedBox(height: 14),
                FormField<String>(
                  key: ValueKey('basic-caste-$_religionSelection'),
                  validator: (_) => _casteSelection == null
                      ? 'Select your caste or community'
                      : null,
                  builder: (state) => Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SearchableOptionField(
                        label: 'Caste / Community',
                        value: _casteSelection,
                        options: castesFor(_religionSelection),
                        onChanged: (value) {
                          setState(() => _casteSelection = value);
                          state.didChange(value);
                          _notifyChanged();
                        },
                      ),
                      if (state.hasError) ...[
                        const SizedBox(height: 4),
                        Text(
                          state.errorText!,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
              if (_casteSelection == kOtherOption) ...[
                const SizedBox(height: 14),
                _buildField(
                  controller: _casteOtherController,
                  label: 'Enter Caste / Community',
                  hint: 'Enter your caste or community',
                  icon: Icons.edit_outlined,
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Enter your caste or community'
                      : null,
                ),
              ],
              const SizedBox(height: 14),
              _buildDropdownField(
                label: 'Marital Status',
                value: _selectedMaritalStatus,
                options: kMaritalStatuses,
                onChanged: (value) {
                  if (value == null) return;
                  setState(() => _selectedMaritalStatus = value);
                  _notifyChanged();
                },
              ),
              const SizedBox(height: 14),
              _buildDropdownField(
                label: 'Looking for',
                value: _lookingFor,
                options: kLookingForOptions,
                onChanged: (value) {
                  if (value == null) return;
                  setState(() => _lookingFor = value);
                  _notifyChanged();
                },
              ),
            ],
          ),
        ],
      );
    }

    return Column(
      children: [
        _buildSectionProgress(),
        const SizedBox(height: 16),
        if (widget.sectionIndex == 0)
          _buildSection(
            title: 'Personal Details',
            icon: Icons.person_outline_rounded,
            children: [
              FormField<String>(
                validator: (_) =>
                    _uploadedProfileImageUrl?.startsWith('http') == true
                    ? null
                    : 'Profile photo is required',
                builder: (state) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildPhotoUpload(),
                    if (state.hasError) ...[
                      const SizedBox(height: 4),
                      Text(
                        state.errorText!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),
              _buildField(
                controller: _firstNameController,
                label: AppLocalizations().get('first_name'),
                hint: 'e.g. Priya',
                icon: Icons.badge_outlined,
                isRequiredLabel: true,
                validator: _validateFirstName,
                onTap: _warnNameLocked,
              ),
              const SizedBox(height: 14),
              _buildField(
                controller: _lastNameController,
                label: AppLocalizations().get('last_name'),
                hint: 'e.g. Sharma',
                icon: Icons.badge_outlined,
                isRequiredLabel: true,
                validator: _validateLastName,
                onTap: _warnNameLocked,
              ),
              const SizedBox(height: 14),
              _buildField(
                controller: _otherNameController,
                label: 'Other Name',
                hint: 'e.g. nickname or alias (optional)',
                icon: Icons.badge_outlined,
                isOptional: true,
              ),
              const SizedBox(height: 14),
              _buildGenderSelector(),
              const SizedBox(height: 14),
              _buildMotherTongueField(),
              const SizedBox(height: 14),
              SearchableOptionField(
                label: AppLocalizations().get('religion'),
                value: _religionSelection,
                options: kReligions,
                onChanged: (value) {
                  if (value == _religionSelection) return;
                  setState(() {
                    _religionSelection = value;
                    _casteSelection = null;
                    _partnerCastes.clear();
                    _casteOtherController.clear();
                  });
                  _notifyChanged();
                },
              ),
              if (_religionSelection == kOtherOption) ...[
                const SizedBox(height: 14),
                _buildField(
                  controller: _religionOtherController,
                  label: 'Enter Religion',
                  hint: 'Enter your religion',
                  icon: Icons.edit_outlined,
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Enter your religion'
                      : null,
                ),
              ],
              if (_religionSelection != null) ...[
                const SizedBox(height: 14),
                SearchableOptionField(
                  key: ValueKey('caste-$_religionSelection'),
                  label: 'Caste / Community',
                  value: _casteSelection,
                  options: castesFor(_religionSelection),
                  onChanged: (value) {
                    if (value == _casteSelection) return;
                    setState(() {
                      _casteSelection = value;
                      _partnerCastes.clear();
                      if (value != null && value != kOtherOption) {
                        _partnerCastes.add(value);
                      }
                    });
                    _notifyChanged();
                  },
                ),
              ],
              if (_casteSelection == kOtherOption) ...[
                const SizedBox(height: 14),
                _buildField(
                  controller: _casteOtherController,
                  label: 'Enter Caste / Community',
                  hint: 'Enter your caste or community',
                  icon: Icons.edit_outlined,
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Enter your caste or community'
                      : null,
                ),
              ],
              const SizedBox(height: 14),
              if (_religionSelection != null) ...[
                const SizedBox(height: 14),
                Builder(
                  builder: (context) {
                    final suggestions = subcastesFor(_casteSelection);
                    return _buildField(
                      controller: _subcasteController,
                      label: 'Subcaste',
                      hint: 'Enter subcaste (optional)',
                      icon: Icons.account_tree_outlined,
                      isOptional: true,
                      suffixIcon: suggestions.isEmpty
                          ? null
                          : PopupMenuButton<String>(
                              tooltip: 'Choose a suggested subcaste',
                              icon: const Icon(Icons.expand_more_rounded),
                              onSelected: (value) {
                                _subcasteController.text = value;
                                _notifyChanged();
                              },
                              itemBuilder: (_) => suggestions
                                  .map(
                                    (value) => PopupMenuItem<String>(
                                      value: value,
                                      child: Text(value),
                                    ),
                                  )
                                  .toList(),
                            ),
                    );
                  },
                ),
              ],
              _buildDropdownField(
                label: 'Marital Status',
                value: _selectedMaritalStatus,
                options: kMaritalStatuses,
                onChanged: (value) {
                  if (value != null) {
                    setState(() => _selectedMaritalStatus = value);
                    _notifyChanged();
                  }
                },
              ),
              const SizedBox(height: 14),
              _buildProfileCreatorField(),
              const SizedBox(height: 14),
              _buildField(
                controller: _dobController,
                label: AppLocalizations().get('dob'),
                hint: 'DD/MM/YYYY',
                icon: Icons.cake_outlined,
                readOnly: true,
                onTap: _selectDateOfBirth,
                suffixIcon: IconButton(
                  icon: Icon(
                    Icons.calendar_month_outlined,
                    size: 18,
                    color: AppColors.muted,
                  ),
                  onPressed: _selectDateOfBirth,
                ),
                validator: _validateDateOfBirth,
              ),
              const SizedBox(height: 14),
              _buildField(
                controller: _phoneController,
                label: 'Mobile Number',
                hint: '10-digit mobile number',
                icon: Icons.phone_outlined,
                keyboardType: TextInputType.phone,
                maxLength: 10,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(10),
                ],
                validator: (value) => RegExp(r'^\d{10}$').hasMatch(value ?? '')
                    ? null
                    : 'Enter a valid 10-digit mobile number',
              ),
              const SizedBox(height: 14),
              _buildField(
                controller: _confirmPhoneController,
                label: 'Confirm Mobile Number',
                hint: 'Re-enter your 10-digit number',
                icon: Icons.phone_android_rounded,
                keyboardType: TextInputType.phone,
                maxLength: 10,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(10),
                ],
                validator: (value) {
                  if (!RegExp(r'^\d{10}$').hasMatch(value ?? '')) {
                    return 'Enter a valid 10-digit mobile number';
                  }
                  if (value != _phoneController.text) {
                    _phoneController.clear();
                    _confirmPhoneController.clear();
                    return 'Numbers do not match. Both fields were cleared.';
                  }
                  return null;
                },
              ),
            ],
          ),
        const SizedBox(height: 16),
        if (widget.sectionIndex == 1)
          _buildSection(
            title: 'Professional & Physical',
            icon: Icons.work_outline_rounded,
            children: [
              _buildDropdownField(
                label: 'Current working status',
                value: _workingStatusSelection,
                options: const ['Working', 'Student', 'Not working'],
                onChanged: (value) {
                  setState(() {
                    _workingStatusSelection = value;
                    if (value != 'Working') {
                      _jobSelection = null;
                      _jobController.clear();
                      _jobOtherController.clear();
                    }
                    if (value == 'Not working') {
                      _selectedYearlyIncome = null;
                    }
                  });
                  _notifyChanged();
                },
              ),
              if (_workingStatusSelection == 'Working') ...[
                const SizedBox(height: 14),
                _buildOptionField(
                  otherController: _jobOtherController,
                  options: kOccupationOptions,
                  selectedValue: _jobSelection,
                  onSelected: _onJobSelected,
                  label: AppLocalizations().get('occupation'),
                  hint: 'Select occupation',
                  icon: Icons.business_center_outlined,
                  requireOther: true,
                ),
              ],
              if (_workingStatusSelection != 'Not working') ...[
                const SizedBox(height: 14),
                _buildDropdownField(
                  label: 'Yearly Income',
                  value: _selectedYearlyIncome,
                  options: kYearlyIncomeOptions,
                  onChanged: (value) {
                    setState(() => _selectedYearlyIncome = value);
                    _notifyChanged();
                  },
                ),
              ],
              const SizedBox(height: 14),
              _buildOptionField(
                otherController: _educationOtherController,
                options: kEducationOptions,
                selectedValue: _educationSelection,
                onSelected: _onEducationSelected,
                label: AppLocalizations().get('education'),
                hint: 'Select education',
                icon: Icons.school_outlined,
              ),
              const SizedBox(height: 14),
              _buildField(
                controller: _schoolController,
                label: 'School',
                hint: 'School name',
                icon: Icons.school_outlined,
              ),
              if (_showsHigherEducationFields) ...[
                const SizedBox(height: 14),
                _buildField(
                  controller: _collegeController,
                  label: 'College',
                  hint: 'College name',
                  icon: Icons.account_balance_outlined,
                ),
                const SizedBox(height: 14),
                _buildField(
                  controller: _universityController,
                  label: 'University',
                  hint: 'University name',
                  icon: Icons.account_balance_rounded,
                ),
              ],
              const SizedBox(height: 14),
              Row(
                children: [
                  Icon(
                    Icons.location_on_outlined,
                    size: 16,
                    color: Color(0xFFC8556A),
                  ),
                  SizedBox(width: 8),
                  Text(
                    'Address Details',
                    style: TextStyle(
                      fontFamily: 'Plus Jakarta Sans',
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.text,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: _isGettingLocation
                      ? null
                      : _fillLocationFromDevice,
                  icon: _isGettingLocation
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.my_location_rounded, size: 18),
                  label: Text(
                    _isGettingLocation
                        ? 'Getting location...'
                        : 'Use current location',
                  ),
                ),
              ),
              Text(
                'Location is used only to fill your city and district. Exact coordinates are not stored.',
                style: TextStyle(fontSize: 11, color: AppColors.muted),
              ),
              const SizedBox(height: 10),
              _buildDropdownField(
                label: 'Citizenship',
                value: _citizenshipSelection,
                options: _citizenshipOptions,
                onChanged: (value) {
                  if (value == null) return;
                  setState(() => _citizenshipSelection = value);
                  _notifyChanged();
                },
              ),
              const SizedBox(height: 14),
              _buildField(
                controller: _houseNameNumberController,
                label: 'House Name / Number',
                hint: 'Enter house name or number',
                icon: Icons.home_outlined,
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Enter house name or number'
                    : null,
              ),
              const SizedBox(height: 14),
              _buildField(
                controller: _streetNameController,
                label: 'Street Name',
                hint: 'Enter street name',
                icon: Icons.signpost_outlined,
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Enter street name'
                    : null,
              ),
              const SizedBox(height: 14),
              _buildField(
                controller: _villageController,
                label: 'Village',
                hint: 'Enter village',
                icon: Icons.holiday_village_outlined,
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Enter village'
                    : null,
              ),
              const SizedBox(height: 14),
              _buildDropdownField(
                label: 'State / Union Territory',
                value: _selectedState,
                options: kIndianStatesAndUnionTerritories,
                onChanged: _onStateSelected,
              ),
              const SizedBox(height: 14),
              _buildDropdownField(
                key: ValueKey('district-$_selectedState'),
                label: 'District',
                value: _selectedDistrict,
                options: _selectedState == null
                    ? const []
                    : districtsForState(_selectedState)
                          .where(
                            (district) => district != 'No district preference',
                          )
                          .toList(),
                onChanged: _onDistrictSelected,
              ),
              if (_selectedDistrict == 'Other district') ...[
                const SizedBox(height: 14),
                _buildField(
                  controller: _districtOtherController,
                  label: 'Enter District',
                  hint: 'Enter your district',
                  icon: Icons.map_outlined,
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Enter your district'
                      : null,
                ),
              ],
              const SizedBox(height: 14),
              _buildDropdownField(
                key: ValueKey('city-$_selectedState-$_selectedDistrict'),
                label: 'City',
                value: _selectedCity,
                options: _selectedDistrict == null
                    ? const []
                    : citiesForDistrict(_selectedDistrict),
                onChanged: _onCitySelected,
              ),
              const SizedBox(height: 14),
              _buildField(
                controller: _pinCodeController,
                label: 'Pincode',
                hint: '6-digit pincode',
                icon: Icons.pin_drop_outlined,
                keyboardType: TextInputType.number,
                validator: (value) =>
                    value == null || !RegExp(r'^\d{6}$').hasMatch(value.trim())
                    ? 'Enter a valid 6-digit pincode'
                    : null,
              ),
              if (_selectedCity == kLocationOther) ...[
                const SizedBox(height: 14),
                _buildField(
                  controller: _cityOtherController,
                  label: 'Enter City',
                  hint: 'Enter city or town',
                  icon: Icons.edit_location_alt_outlined,
                ),
              ],
              const SizedBox(height: 14),
              _buildSameAddressField(),
              const SizedBox(height: 14),
              _buildField(
                controller: _primaryAddressStayPeriodController,
                label: 'Primary Address Stay Period',
                hint: 'e.g. Since birth, 10 years',
                icon: Icons.home_outlined,
              ),
              if (!_currentCitySameAsPrimaryAddress) ...[
                const SizedBox(height: 14),
                _buildField(
                  controller: _currentCityController,
                  label: 'Current City',
                  hint: 'Where do you currently live?',
                  icon: Icons.location_on_outlined,
                ),
              ],
              if (!_currentCitySameAsPrimaryAddress) ...[
                const SizedBox(height: 14),
                _buildDropdownField(
                  label: 'Duration of Stay',
                  value: _stayDuration,
                  options: kStayDurationOptions,
                  onChanged: (value) {
                    setState(() => _stayDuration = value);
                    _notifyChanged();
                  },
                ),
                const SizedBox(height: 14),
                _buildDropdownField(
                  label: 'Reason for Stay',
                  value: _stayReasonSelection,
                  options: kStayReasonOptions,
                  onChanged: _onStayReasonSelected,
                ),
                if (_stayReasonSelection == kLocationOther) ...[
                  const SizedBox(height: 14),
                  _buildField(
                    controller: _stayReasonOtherController,
                    label: 'Other Reason',
                    hint: 'Enter reason for staying here',
                    icon: Icons.edit_note_rounded,
                  ),
                ],
              ],
              Row(
                children: [
                  Expanded(
                    child: _buildField(
                      controller: _heightController,
                      label: 'Height (cm)',
                      hint: '165',
                      icon: Icons.height_rounded,
                      keyboardType: TextInputType.number,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildField(
                      controller: _weightController,
                      label: 'Weight (kg)',
                      hint: '58',
                      icon: Icons.monitor_weight_outlined,
                      keyboardType: TextInputType.number,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _buildDropdownField(
                label: 'Complexion',
                value: _complexionSelection,
                options: const ['Light', 'Medium', 'Deep'],
                onChanged: (value) {
                  setState(() => _complexionSelection = value);
                  _notifyChanged();
                },
              ),
              const SizedBox(height: 14),
              _buildAstrologySection(),
            ],
          ),
        const SizedBox(height: 16),
        if (widget.sectionIndex == 2)
          _buildSection(
            title: 'Looking For',
            icon: Icons.favorite_border_rounded,
            children: [
              _buildDropdownField(
                label: 'Looking for',
                value: _lookingFor,
                options: kLookingForOptions,
                onChanged: (value) {
                  if (value == null) return;
                  setState(() => _lookingFor = value);
                  _notifyChanged();
                },
              ),
              const SizedBox(height: 14),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Religion (select all that apply)',
                  style: TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.muted,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: kReligions
                    .map(
                      (religion) => FilterChip(
                        label: Text(religion),
                        selected: _partnerReligions.contains(religion),
                        onSelected: (_) {
                          setState(() {
                            if (!_partnerReligions.add(religion)) {
                              _partnerReligions.remove(religion);
                            }
                          });
                          _notifyChanged();
                        },
                      ),
                    )
                    .toList(),
              ),
              if (_partnerReligions.contains(kOtherOption)) ...[
                const SizedBox(height: 12),
                _buildField(
                  controller: _partnerReligionOtherController,
                  label: 'Other Religion',
                  hint: 'Enter the religion you are looking for',
                  icon: Icons.edit_outlined,
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Enter a religion'
                      : null,
                ),
              ],
              const SizedBox(height: 14),
              _buildPartnerCasteField(),
              const SizedBox(height: 14),
              Text(
                'Looking for: $_partnerGender',
                style: TextStyle(
                  fontFamily: 'Plus Jakarta Sans',
                  fontSize: 12,
                  color: AppColors.muted,
                ),
              ),
              const SizedBox(height: 14),
              _buildDropdownField(
                label: 'Marital Status',
                value: _partnerMaritalStatus,
                options: kPartnerMaritalOptions,
                onChanged: (value) {
                  if (value != null) {
                    setState(() => _partnerMaritalStatus = value);
                    _notifyChanged();
                  }
                },
              ),
            ],
          ),
        const SizedBox(height: 16),
        if (widget.sectionIndex == 3)
          _buildSection(
            title: AppLocalizations().get('family_info'),
            icon: Icons.family_restroom_rounded,
            children: [
              _buildField(
                controller: _parentsNameController,
                label: "Parent's Name",
                hint: "Father's / Mother's name",
                icon: Icons.people_outline_rounded,
              ),
              const SizedBox(height: 14),
              _buildField(
                controller: _parentsJobController,
                label: "Parent's Occupation",
                hint: 'e.g. Retired Government Officer',
                icon: Icons.work_history_outlined,
              ),
              const SizedBox(height: 14),
              _buildDropdownField(
                label: "Parent's Residing Country",
                value: _parentsResidingCountry,
                options: [
                  'India',
                  ...kPartnerCountries.where(
                    (country) => country != 'Other country',
                  ),
                  'Other country',
                ],
                onChanged: (value) {
                  if (value == null) return;
                  setState(() {
                    _parentsResidingCountry = value;
                    _parentsContactController.clear();
                  });
                  _notifyChanged();
                },
              ),
              const SizedBox(height: 14),
              _buildField(
                controller: _parentsContactController,
                label: "Parent's Contact Number",
                hint: _parentsResidingCountry == 'India'
                    ? '10-digit number'
                    : '+country code and phone number',
                icon: Icons.call_outlined,
                keyboardType: TextInputType.phone,
                prefixText: _parentsResidingCountry == 'India' ? '+91 ' : null,
                maxLength: _parentsResidingCountry == 'India' ? 10 : null,
                inputFormatters: _parentsResidingCountry == 'India'
                    ? [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(10),
                      ]
                    : null,
                validator: (value) {
                  final phone = value?.trim() ?? '';
                  if (_parentsResidingCountry == 'India') {
                    return RegExp(r'^\d{10}$').hasMatch(phone)
                        ? null
                        : 'Enter a valid 10-digit number';
                  }
                  final normalized = phone.replaceAll(RegExp(r'[\s()-]'), '');
                  return RegExp(r'^\+\d{8,15}$').hasMatch(normalized)
                      ? null
                      : 'Enter the number with its country code, e.g. +1 5551234567';
                },
              ),
            ],
          ),
        const SizedBox(height: 16),
        if (widget.sectionIndex == 4)
          CheckboxListTile(
            value: _truthfulnessConfirmed,
            onChanged: (value) {
              setState(() => _truthfulnessConfirmed = value ?? false);
              _notifyChanged();
            },
            contentPadding: const EdgeInsets.symmetric(horizontal: 4),
            activeColor: const Color(0xFFC8556A),
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(
              'I confirm that all details I provide are true.',
              style: TextStyle(
                fontFamily: 'Plus Jakarta Sans',
                fontSize: 12,
                color: AppColors.text,
              ),
            ),
          ),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _buildProfileCreatorField() => _buildDropdownField(
    label: AppLocalizations().get('profile_created_by'),
    value: _profileManagedBy,
    options: kProfileCreators,
    labels: kProfileCreatorLabels,
    onChanged: (value) {
      if (value != null) {
        setState(() => _profileManagedBy = value);
        _notifyChanged();
      }
    },
  );

  Widget _buildSectionProgress() {
    final sectionTitles = widget.basicProfileOnly
        ? const ['Basic Details']
        : SignupFieldsWidget.sectionTitles;
    final index = widget.sectionIndex.clamp(0, sectionTitles.length - 1);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Step ${index + 1} of ${sectionTitles.length}',
          style: TextStyle(
            fontFamily: 'Plus Jakarta Sans',
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: AppColors.muted,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          sectionTitles[index],
          style: TextStyle(
            fontFamily: 'Plus Jakarta Sans',
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: AppColors.text,
          ),
        ),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: (index + 1) / sectionTitles.length,
            minHeight: 4,
            backgroundColor: AppColors.border,
            valueColor: const AlwaysStoppedAnimation(Color(0xFFC8556A)),
          ),
        ),
        const SizedBox(height: 10),
        ValueListenableBuilder<int>(
          valueListenable: _completion,
          builder: (context, percent, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Profile completion',
                    style: TextStyle(
                      fontFamily: 'Plus Jakarta Sans',
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColors.muted,
                    ),
                  ),
                  Text(
                    '$percent%',
                    style: TextStyle(
                      fontFamily: 'Plus Jakarta Sans',
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFFC8556A),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: percent / 100,
                  minHeight: 6,
                  backgroundColor: AppColors.border,
                  valueColor: const AlwaysStoppedAnimation(Color(0xFFC8556A)),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAstrologySection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Material(
          color: Colors.transparent,
          child: SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: Text(
              'Add astrology details',
              style: TextStyle(
                fontFamily: 'Plus Jakarta Sans',
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.text,
              ),
            ),
            value: _astrologyOptedIn,
            activeColor: const Color(0xFFC8556A),
            onChanged: (value) {
              setState(() => _astrologyOptedIn = value);
              _notifyChanged();
            },
          ),
        ),
        if (_astrologyOptedIn) ...[
          const SizedBox(height: 8),
          Text(
            'Astrology Details (Optional)',
            style: TextStyle(
              fontFamily: 'Plus Jakarta Sans',
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.text,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _buildField(
                  controller: _birthTimeHourController,
                  label: 'Hour',
                  hint: 'HH',
                  icon: Icons.schedule_outlined,
                  compact: true,
                  keyboardType: TextInputType.number,
                  maxLength: 2,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(2),
                  ],
                  validator: (value) {
                    if ((value ?? '').trim().isEmpty &&
                        _birthTimeMinuteController.text.trim().isEmpty) {
                      return null;
                    }
                    final hour = int.tryParse(value ?? '');
                    return hour == null || hour < 1 || hour > 12
                        ? 'Use 1-12'
                        : null;
                  },
                ),
              ),
              Padding(
                padding: EdgeInsets.only(top: 30),
                child: Text(
                  ':',
                  style: TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: AppColors.text,
                  ),
                ),
              ),
              Expanded(
                child: _buildField(
                  controller: _birthTimeMinuteController,
                  label: 'Minute',
                  hint: 'MM',
                  icon: Icons.schedule_outlined,
                  compact: true,
                  keyboardType: TextInputType.number,
                  maxLength: 2,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(2),
                  ],
                  validator: (value) {
                    if ((value ?? '').trim().isEmpty &&
                        _birthTimeHourController.text.trim().isEmpty) {
                      return null;
                    }
                    final minute = int.tryParse(value ?? '');
                    return minute == null || minute < 0 || minute > 59
                        ? 'Use 0-59'
                        : null;
                  },
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 86,
                child: _buildDropdownField(
                  label: 'AM / PM',
                  value: _birthTimePeriod,
                  options: const ['AM', 'PM'],
                  onChanged: (value) {
                    if (value == null) return;
                    setState(() => _birthTimePeriod = value);
                    _notifyChanged();
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SearchableOptionField(
            label: 'Country of Birth',
            value: _birthCountry,
            options: [
              'India',
              ..._worldStates.keys.where((country) => country != 'India'),
            ],
            onChanged: (value) {
              if (value == null || value == _birthCountry) return;
              setState(() {
                _birthCountry = value;
                _birthStateSelection = null;
                _birthDistrictSelection = null;
                _birthCitySelection = null;
                _birthDistrictController.clear();
                _birthCityOtherController.clear();
              });
              _notifyChanged();
            },
          ),
          const SizedBox(height: 14),
          _buildDropdownField(
            key: ValueKey('birth-state-$_birthCountry'),
            label: 'State of Birth',
            value: _birthStateSelection,
            options: _birthCountry == 'India'
                ? kIndianStatesAndUnionTerritories
                : (_worldStates[_birthCountry] ?? const <String>[]),
            onChanged: (value) {
              setState(() {
                _birthStateSelection = value;
                _birthDistrictSelection = null;
                _birthCitySelection = null;
                _birthDistrictController.clear();
                _birthCityOtherController.clear();
              });
              _notifyChanged();
            },
          ),
          if (_birthStateSelection != null && _birthCountry != 'India') ...[
            const SizedBox(height: 12),
            _buildField(
              controller: _birthCityOtherController,
              label: 'City of Birth',
              hint: 'Enter city or town',
              icon: Icons.location_city_outlined,
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'Enter city of birth'
                  : null,
            ),
          ],
          if (_birthStateSelection != null && _birthCountry == 'India') ...[
            const SizedBox(height: 14),
            _buildDropdownField(
              key: ValueKey('birth-district-$_birthStateSelection'),
              label: 'District of Birth',
              value: _birthDistrictSelection,
              options: districtsForState(_birthStateSelection)
                  .where((district) => district != 'No district preference')
                  .toList(),
              onChanged: (value) {
                setState(() {
                  _birthDistrictSelection = value;
                  _birthDistrictController.clear();
                  _birthCitySelection = null;
                  _birthCityOtherController.clear();
                });
                _notifyChanged();
              },
            ),
            if (_birthDistrictSelection == 'Other district') ...[
              const SizedBox(height: 12),
              _buildField(
                controller: _birthDistrictController,
                label: 'Enter District',
                hint: 'Enter district of birth',
                icon: Icons.map_outlined,
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Enter district of birth'
                    : null,
              ),
            ],
            const SizedBox(height: 14),
            _buildDropdownField(
              key: ValueKey(
                'birth-city-$_birthStateSelection-$_birthDistrictSelection',
              ),
              label: 'City of Birth',
              value: _birthCitySelection,
              options: _birthDistrictSelection == null
                  ? const []
                  : citiesForDistrict(_birthDistrictSelection),
              onChanged: (value) {
                setState(() {
                  _birthCitySelection = value;
                  _birthCityOtherController.clear();
                });
                _notifyChanged();
              },
            ),
            if (_birthCitySelection == kLocationOther) ...[
              const SizedBox(height: 12),
              _buildField(
                controller: _birthCityOtherController,
                label: 'Enter City of Birth',
                hint: 'Enter city or town',
                icon: Icons.location_city_outlined,
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Enter city of birth'
                    : null,
              ),
            ],
          ],
          const SizedBox(height: 14),
          _buildDropdownField(
            label: 'Birth Star (Nakshatra)',
            value: _horoscopeStarSelection,
            options: kBirthStars,
            labels: kBirthStars.map(localizedStar).toList(),
            onChanged: (value) {
              setState(() => _horoscopeStarSelection = value);
              _notifyChanged();
            },
          ),
        ],
      ],
    );
  }

  Widget _buildSection({
    required String title,
    required IconData icon,
    required List<Widget> children,
  }) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.line5,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.line10, width: 1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 16, color: const Color(0xFFC8556A)),
                  const SizedBox(width: 8),
                  Text(
                    title,
                    style: TextStyle(
                      fontFamily: 'Plus Jakarta Sans',
                      fontSize: 13,
                      color: AppColors.text,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              ...children,
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPhotoUpload() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text(
            'Profile Photo (Required)',
            style: TextStyle(
              fontFamily: 'Plus Jakarta Sans',
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.text,
            ),
          ),
        ),
        GestureDetector(
          onTap: _isPhotoBusy ? null : _showPhotoPickerSheet,
          child: Container(
            width: double.infinity,
            height: 90,
            decoration: BoxDecoration(
              color: AppColors.line10,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: AppColors.line20,
                width: 1,
                style: BorderStyle.solid,
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (_selectedImageFile != null)
                    Image.file(
                      File(_selectedImageFile!.path),
                      fit: BoxFit.cover,
                    )
                  else if (_uploadedProfileImageUrl != null)
                    CachedNetworkImage(
                      imageUrl: _uploadedProfileImageUrl!,
                      fit: BoxFit.cover,
                    )
                  else
                    Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.add_photo_alternate_outlined,
                          size: 28,
                          color: Color(0xFFC8556A),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Upload Profile Photo',
                          style: TextStyle(
                            fontFamily: 'Plus Jakarta Sans',
                            fontSize: 13,
                            color: AppColors.muted,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Required to continue',
                          style: TextStyle(
                            fontFamily: 'Plus Jakarta Sans',
                            fontSize: 11,
                            color: AppColors.muted2,
                          ),
                        ),
                      ],
                    ),
                  if (_isPhotoBusy)
                    ColoredBox(
                      color: const Color(0x66000000),
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              width: 56,
                              height: 56,
                              child: CircularProgressIndicator(
                                value: _photoProgress > 0
                                    ? _photoProgress
                                    : null,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              _photoProgress > 0
                                  ? 'Uploading ${(_photoProgress * 100).round()}%'
                                  : 'Checking photo…',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (_selectedImageFile != null ||
                      _uploadedProfileImageUrl != null)
                    Positioned(
                      bottom: 8,
                      right: 8,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: AppColors.bg.withAlpha(191),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 5,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.edit_outlined, size: 12),
                              SizedBox(width: 4),
                              Text('Change'),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            'You can turn off photo viewing in Settings.',
            style: TextStyle(
              fontFamily: 'Plus Jakarta Sans',
              fontSize: 11,
              color: AppColors.muted,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildGenderSelector() {
    return FormField<String>(
      key: ValueKey('gender-$_selectedGender'),
      initialValue: _selectedGender,
      validator: (_) => _selectedGender.isEmpty ? 'Select your gender' : null,
      builder: (state) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _genderSelectorBody(),
          if (state.hasError)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                state.errorText!,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.error,
                  fontSize: 12,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _genderSelectorBody() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Gender',
          style: TextStyle(
            fontFamily: 'Plus Jakarta Sans',
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppColors.muted,
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: kProfileGenders.map((g) {
            final isSelected = _selectedGender == g;
            return Expanded(
              child: GestureDetector(
                onTap: () => _selectGender(g),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.only(right: 8),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? const Color(0xFFC8556A).withAlpha(51)
                        : AppColors.line10,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isSelected
                          ? const Color(0xFFC8556A)
                          : AppColors.line20,
                      width: 1,
                    ),
                  ),
                  child: Text(
                    g,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'Plus Jakarta Sans',
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: isSelected
                          ? const Color(0xFFC8556A)
                          : AppColors.muted,
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildMotherTongueField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildDropdownField(
          label: AppLocalizations().get('mother_tongue'),
          value: _motherTongueSelection,
          options: kMotherTongueOptions,
          onChanged: (value) {
            setState(() => _motherTongueSelection = value);
            _notifyChanged();
          },
        ),
        if (_motherTongueSelection == 'Other') ...[
          const SizedBox(height: 12),
          _buildField(
            controller: _motherTongueOtherController,
            label: 'Other mother tongue',
            hint: 'Enter language',
            icon: Icons.translate_rounded,
          ),
        ],
      ],
    );
  }

  Widget _buildSameAddressField() => Material(
    color: Colors.transparent,
    child: SwitchListTile.adaptive(
      contentPadding: EdgeInsets.zero,
      title: Text(
        'Current city same as primary address',
        style: TextStyle(
          fontFamily: 'Plus Jakarta Sans',
          fontSize: 12,
          color: AppColors.text,
        ),
      ),
      value: _currentCitySameAsPrimaryAddress,
      activeColor: const Color(0xFFC8556A),
      onChanged: (value) {
        setState(() => _currentCitySameAsPrimaryAddress = value);
        _notifyChanged();
      },
    ),
  );

  List<String> get _partnerCasteOptions {
    final religions = _partnerReligions
        .where((religion) => religion != kOtherOption)
        .toList();
    if (religions.isEmpty && _religionSelection != null) {
      religions.add(_religionSelection!);
    }
    return {
      for (final religion in religions)
        ...castesFor(religion).where((caste) => caste != kOtherOption),
    }.toList();
  }

  Widget _buildPartnerCasteField() {
    final selected = _partnerCastes.toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Caste / Community (select all that apply)',
          style: TextStyle(
            fontFamily: 'Plus Jakarta Sans',
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppColors.muted,
          ),
        ),
        const SizedBox(height: 6),
        InkWell(
          key: const ValueKey('partner-caste-field'),
          borderRadius: BorderRadius.circular(12),
          onTap: () async {
            final result = await showPartnerCastePicker(
              context,
              options: _partnerCasteOptions,
              selected: _partnerCastes,
            );
            if (result == null || !mounted) return;
            setState(() {
              _partnerCastes
                ..clear()
                ..addAll(result);
            });
            _notifyChanged();
          },
          child: InputDecorator(
            decoration: InputDecoration(
              filled: true,
              fillColor: AppColors.line10,
              suffixIcon: const Icon(Icons.search_rounded),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: AppColors.line20),
              ),
            ),
            child: Text(
              selected.isEmpty
                  ? 'No caste preference - tap to search or choose'
                  : '${selected.length} selected',
              style: TextStyle(fontSize: 13, color: AppColors.text),
            ),
          ),
        ),
        if (selected.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              for (final caste in selected)
                InputChip(
                  label: Text(caste),
                  onDeleted: () {
                    setState(() => _partnerCastes.remove(caste));
                    _notifyChanged();
                  },
                ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildDropdownField({
    Key? key,
    required String label,
    required String? value,
    required List<String> options,
    List<String>? labels,
    required ValueChanged<String?> onChanged,
  }) {
    return Column(
      key: key,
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
        DropdownButtonFormField<String>(
          initialValue: value,
          isExpanded: true,
          dropdownColor: AppColors.surface,
          style: TextStyle(
            fontFamily: 'Plus Jakarta Sans',
            fontSize: 13,
            color: AppColors.text,
          ),
          decoration: InputDecoration(
            filled: true,
            fillColor: AppColors.line10,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 12,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: AppColors.line20),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: AppColors.line20),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(
                color: Color(0xFFC8556A),
                width: 1.5,
              ),
            ),
          ),
          items: [
            for (var index = 0; index < options.length; index++)
              DropdownMenuItem(
                value: options[index],
                child: Text(labels == null ? options[index] : labels[index]),
              ),
          ],
          validator: (selected) => selected == null || selected.isEmpty
              ? '$label is required'
              : null,
          onChanged: onChanged,
        ),
      ],
    );
  }

  Widget _buildOptionField({
    required TextEditingController otherController,
    required List<String> options,
    required String? selectedValue,
    required ValueChanged<String?> onSelected,
    required String label,
    required String hint,
    required IconData icon,
    bool requireOther = false,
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
        DropdownButtonFormField<String>(
          initialValue: selectedValue,
          isExpanded: true,
          dropdownColor: AppColors.surface,
          style: TextStyle(
            fontFamily: 'Plus Jakarta Sans',
            fontSize: 13,
            color: AppColors.text,
          ),
          icon: Icon(Icons.keyboard_arrow_down_rounded, color: AppColors.muted),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(
              fontFamily: 'Plus Jakarta Sans',
              fontSize: 13,
              color: AppColors.muted2,
            ),
            prefixIcon: Icon(icon, size: 16, color: AppColors.muted),
            filled: true,
            fillColor: AppColors.line10,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 12,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: AppColors.line20),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: AppColors.line20),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(
                color: Color(0xFFC8556A),
                width: 1.5,
              ),
            ),
          ),
          items: [
            for (final option in options)
              DropdownMenuItem(value: option, child: Text(option)),
          ],
          validator: (selected) => selected == null || selected.isEmpty
              ? '$label is required'
              : null,
          onChanged: onSelected,
        ),
        if (selectedValue == kProfessionalOtherOption) ...[
          const SizedBox(height: 12),
          _buildField(
            controller: otherController,
            label: 'Specify $label',
            hint: 'Enter $label',
            icon: icon,
            validator: requireOther
                ? (value) => value == null || value.trim().isEmpty
                      ? 'Enter $label'
                      : null
                : null,
          ),
        ],
      ],
    );
  }

  List<String> get _citizenshipOptions {
    final options =
        _worldStates.keys
            .map((country) => country == 'India' ? 'Indian' : country)
            .toSet()
            .toList()
          ..sort();
    if (!options.contains('Indian')) options.insert(0, 'Indian');
    return options;
  }

  Widget _buildField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    TextInputType? keyboardType,
    bool obscureText = false,
    Widget? suffixIcon,
    String? Function(String?)? validator,
    ValueChanged<String>? onChanged,
    bool isOptional = false,
    bool readOnly = false,
    bool isRequiredLabel = false,
    VoidCallback? onTap,
    String? prefixText,
    int? maxLength,
    List<TextInputFormatter>? inputFormatters,
    bool compact = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RichText(
          text: TextSpan(
            text: label,
            style: TextStyle(
              fontFamily: 'Plus Jakarta Sans',
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.muted,
            ),
            children: isRequiredLabel
                ? const [
                    TextSpan(
                      text: ' *',
                      style: TextStyle(color: Color(0xFFB91C1C)),
                    ),
                  ]
                : null,
          ),
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
            child: TextFormField(
              controller: controller,
              obscureText: obscureText,
              keyboardType: keyboardType,
              readOnly: readOnly,
              onTap: onTap,
              onChanged: onChanged,
              maxLength: maxLength,
              inputFormatters: inputFormatters,
              textAlign: compact ? TextAlign.center : TextAlign.start,
              style: TextStyle(
                fontFamily: 'Plus Jakarta Sans',
                fontSize: 13,
                color: AppColors.text,
              ),
              decoration: InputDecoration(
                hintText: hint,
                hintStyle: TextStyle(
                  fontFamily: 'Plus Jakarta Sans',
                  fontSize: 13,
                  color: AppColors.muted2,
                ),
                prefixIcon: compact
                    ? null
                    : Icon(icon, size: 16, color: AppColors.muted),
                suffixIcon: suffixIcon,
                prefixText: prefixText,
                counterText: '',
                filled: true,
                fillColor: AppColors.line10,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: AppColors.line20, width: 1),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: AppColors.line20, width: 1),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(
                    color: Color(0xFFC8556A),
                    width: 1.5,
                  ),
                ),
                errorBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(
                    color: Color(0xFFB91C1C),
                    width: 1,
                  ),
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 12,
                ),
              ),
              validator: isOptional
                  ? validator
                  : validator ??
                        (value) => value == null || value.trim().isEmpty
                            ? '$label is required'
                            : null,
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _selectDateOfBirth() async {
    final now = DateTime.now();
    final lastSelectableDate = now.subtract(const Duration(days: 365 * 16));
    final picked = await showDatePicker(
      context: context,
      locale: const Locale('en', 'GB'),
      fieldHintText: 'dd/mm/yyyy',
      initialDate: DateTime(now.year - 25, now.month, now.day),
      firstDate: DateTime(1950),
      lastDate: lastSelectableDate,
      helpText: 'Select date of birth',
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.dark(
              primary: Color(0xFFC8556A),
              onPrimary: Colors.white,
              surface: AppColors.bg,
              onSurface: AppColors.text,
            ),
            dialogTheme: DialogThemeData(backgroundColor: AppColors.bg),
            textButtonTheme: TextButtonThemeData(
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFFC8556A),
              ),
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked == null || !mounted) return;
    _dobController.text =
        '${picked.day.toString().padLeft(2, '0')}/'
        '${picked.month.toString().padLeft(2, '0')}/'
        '${picked.year.toString().padLeft(4, '0')}';
    _notifyChanged();
  }

  int _calculateAge(DateTime dob) {
    final now = DateTime.now();
    var age = now.year - dob.year;
    if (now.month < dob.month ||
        (now.month == dob.month && now.day < dob.day)) {
      age--;
    }
    return age;
  }

  String? _validateDateOfBirth(String? value) {
    if (value == null || value.isEmpty) return 'Date of birth required';
    final dob = parseProfileDateOfBirth(value);
    if (dob == null) return 'Date of birth required';
    final age = _calculateAge(dob);
    final minAge = _selectedGender == 'Female' ? 18 : 21;
    if (age < minAge) {
      return 'You must be at least $minAge years old to register';
    }
    return null;
  }
}
