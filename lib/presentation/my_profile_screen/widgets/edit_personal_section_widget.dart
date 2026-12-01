import 'dart:ui';
import 'package:flutter/material.dart';
import '../../../core/india_location_data.dart';
import '../../../core/professional_education_data.dart';
import '../../../core/profile_date_utils.dart';
import '../../../core/profile_income_data.dart';
import '../../../core/profile_relationship_data.dart';
import '../../../core/religion_caste_data.dart';
import '../../../core/input_validation.dart';
import '../../../services/supabase_service.dart';
import '../../../widgets/searchable_option_field.dart';
import 'package:adithyamatrimony/theme/app_colors.dart';

class EditPersonalSectionWidget extends StatefulWidget {
  final Map<String, String> initialValues;
  final void Function(Map<String, String> values) onChanged;

  /// First/last name and gender are read-only after sign-up; gender can only
  /// be changed through a support request.
  final bool namesLocked;

  /// Which part of the form to show: 'personal', 'professional', or all.
  final String? section;

  const EditPersonalSectionWidget({
    super.key,
    required this.initialValues,
    required this.onChanged,
    this.namesLocked = true,
    this.section,
  });

  @override
  State<EditPersonalSectionWidget> createState() =>
      _EditPersonalSectionWidgetState();
}

class _EditPersonalSectionWidgetState extends State<EditPersonalSectionWidget> {
  late final Map<String, TextEditingController> _controllers;
  late final TextEditingController _religionOtherController;
  late final TextEditingController _motherTongueOtherController;
  late final TextEditingController _schoolController;
  late final TextEditingController _collegeController;
  late final TextEditingController _universityController;
  late final TextEditingController _primaryAddressStayPeriodController;
  late final TextEditingController _casteOtherController;
  late final TextEditingController _jobOtherController;
  late final TextEditingController _educationOtherController;
  late final TextEditingController _countryOtherController;
  late final TextEditingController _cityOtherController;
  late final TextEditingController _stayReasonOtherController;
  String? _religionSelection;
  String? _casteSelection;
  String? _jobSelection;
  String? _educationSelection;
  String? _genderSelection;
  String? _maritalStatusSelection;
  String _countrySelection = 'India';
  String? _stateSelection;
  String? _citySelection;
  String? _stayDurationSelection;
  String? _stayReasonSelection;
  String? _motherTongueSelection;
  bool _currentCitySameAsPrimaryAddress = false;

  static const _fields = [
    {
      'key': 'firstName',
      'label': 'First Name',
      'hint': 'Enter first name',
      'required': 'true',
    },
    {
      'key': 'lastName',
      'label': 'Last Name',
      'hint': 'Enter last name',
      'required': 'true',
    },
    {
      'key': 'otherName',
      'label': 'Other Name (Optional)',
      'hint': 'Any other name you go by',
    },
    {'key': 'dob', 'label': 'Date of Birth', 'hint': 'DD/MM/YYYY'},
    {'key': 'birthTime', 'label': 'Time of Birth', 'hint': 'e.g. 07:30 PM'},
    {
      'key': 'birthCity',
      'label': 'City of Birth',
      'hint': 'Birth city or town',
    },
    {
      'key': 'birthDistrict',
      'label': 'District of Birth',
      'hint': 'Birth district',
    },
    {
      'key': 'birthState',
      'label': 'State / UT of Birth',
      'hint': 'Birth state',
    },
    {'key': 'gender', 'label': 'Gender', 'hint': 'Select gender'},
    {
      'key': 'maritalStatus',
      'label': 'Marital Status',
      'hint': 'Select marital status',
    },
    {
      'key': 'motherTongue',
      'label': 'Mother Tongue',
      'hint': 'Select language',
    },
    {'key': 'religion', 'label': 'Religion', 'hint': 'e.g. Hindu'},
    {'key': 'caste', 'label': 'Caste', 'hint': 'e.g. Brahmin'},
    {'key': 'drinkingStatus', 'label': 'Drinking', 'hint': 'Select an option'},
    {'key': 'smokingStatus', 'label': 'Smoking', 'hint': 'Select an option'},
    {'key': 'job', 'label': 'Occupation', 'hint': 'e.g. Software Engineer'},
    {
      'key': 'yearlyIncome',
      'label': 'Yearly Income',
      'hint': 'Select yearly income',
    },
    {'key': 'education', 'label': 'Education', 'hint': 'e.g. B.Tech, IIT'},
    {'key': 'schoolName', 'label': 'School', 'hint': 'School name'},
    {'key': 'collegeName', 'label': 'College', 'hint': 'College name'},
    {'key': 'universityName', 'label': 'University', 'hint': 'University name'},
    {'key': 'countryName', 'label': 'Country', 'hint': 'Select country'},
    {
      'key': 'stateName',
      'label': 'State / Union Territory',
      'hint': 'Select state or Union Territory',
    },
    {
      'key': 'city',
      'label': 'City / District',
      'hint': 'Select city or district',
    },
    {
      'key': 'primaryAddressStayPeriod',
      'label': 'Primary Address Stay Period',
      'hint': 'e.g. Since birth, 10 years',
    },
    {
      'key': 'currentCitySameAsPrimaryAddress',
      'label': 'Current city same as primary address',
      'hint': '',
    },
    {
      'key': 'currentCity',
      'label': 'Current City',
      'hint': 'Where do you currently live?',
    },
    {
      'key': 'stayDuration',
      'label': 'Duration of Stay',
      'hint': 'Select duration',
    },
    {'key': 'stayReason', 'label': 'Reason for Stay', 'hint': 'Select reason'},
    {'key': 'heightCm', 'label': 'Height (cm)', 'hint': 'e.g. 163'},
    {'key': 'weightKg', 'label': 'Weight (kg)', 'hint': 'e.g. 55'},
  ];

  static const _personalKeys = {
    'firstName',
    'lastName',
    'otherName',
    'dob',
    'birthTime',
    'birthCity',
    'birthDistrict',
    'birthState',
    'gender',
    'maritalStatus',
    'motherTongue',
    'religion',
    'caste',
    'drinkingStatus',
    'smokingStatus',
  };

  static const _lifestyleChoices = [
    'No',
    'Occasionally',
    'Yes',
    'Prefer not to say',
  ];

  static const _professionalKeys = {'job', 'yearlyIncome'};
  static const _educationKeys = {
    'education',
    'schoolName',
    'collegeName',
    'universityName',
  };

  List<Map<String, String>> get _visibleFields {
    final section = widget.section;
    if (section == null) return _fields;
    return [
      for (final f in _fields)
        if (_sectionOf(f['key']!) == section) f,
    ];
  }

  String _sectionOf(String key) => _personalKeys.contains(key)
      ? 'personal'
      : _professionalKeys.contains(key)
      ? 'professional'
      : _educationKeys.contains(key)
      ? 'education'
      : key == 'heightCm' || key == 'weightKg'
      ? 'physical'
      : 'location';

  @override
  void initState() {
    super.initState();
    _controllers = {
      for (final f in _fields)
        f['key']!: TextEditingController(
          text: f['key'] == 'dob'
              ? formatDobDdMmYyyy(widget.initialValues['dob'] ?? '')
              : widget.initialValues[f['key']] ?? '',
        ),
    };
    for (final entry in _controllers.entries) {
      entry.value.addListener(_notifyChange);
    }
    final initialGender = widget.initialValues['gender'];
    final initialMaritalStatus = widget.initialValues['maritalStatus'];
    _genderSelection = kProfileGenders.contains(initialGender)
        ? initialGender
        : null;
    _maritalStatusSelection = kMaritalStatuses.contains(initialMaritalStatus)
        ? initialMaritalStatus
        : null;

    final initialTongue = widget.initialValues['motherTongue'] ?? '';
    _motherTongueSelection = kMotherTongueOptions.contains(initialTongue)
        ? initialTongue
        : (initialTongue.isEmpty ? null : 'Other');
    _motherTongueOtherController = TextEditingController(
      text: _motherTongueSelection == 'Other' ? initialTongue : '',
    );
    _schoolController = TextEditingController(
      text: widget.initialValues['schoolName'] ?? '',
    );
    _collegeController = TextEditingController(
      text: widget.initialValues['collegeName'] ?? '',
    );
    _universityController = TextEditingController(
      text: widget.initialValues['universityName'] ?? '',
    );
    _primaryAddressStayPeriodController = TextEditingController(
      text: widget.initialValues['primaryAddressStayPeriod'] ?? '',
    );
    _currentCitySameAsPrimaryAddress =
        widget.initialValues['currentCitySameAsPrimaryAddress'] == 'true';

    final initialCountry = widget.initialValues['countryName']?.trim();
    final country = initialCountry == null || initialCountry.isEmpty
        ? 'India'
        : initialCountry;
    _countrySelection =
        country == 'India' || kPartnerCountries.contains(country)
        ? country
        : 'Other country';
    _countryOtherController = TextEditingController(
      text: _countrySelection == 'Other country' ? country : '',
    );
    final parsedPlace = parseIndianPlace(widget.initialValues['place'] ?? '');
    final initialState = widget.initialValues['stateName']?.isNotEmpty == true
        ? widget.initialValues['stateName']!
        : parsedPlace.state;
    _stateSelection = kIndianStatesAndUnionTerritories.contains(initialState)
        ? initialState
        : null;
    final initialCity = widget.initialValues['city']?.isNotEmpty == true
        ? widget.initialValues['city']!
        : parsedPlace.city;
    final cityOptions = _localitiesForState(_stateSelection);
    _citySelection = cityOptions.contains(initialCity)
        ? initialCity
        : (initialCity.isEmpty ? null : kLocationOther);
    _cityOtherController = TextEditingController(
      text: _citySelection == kLocationOther ? initialCity : '',
    );
    final initialStayDuration = widget.initialValues['stayDuration'] ?? '';
    _stayDurationSelection = kStayDurationOptions.contains(initialStayDuration)
        ? initialStayDuration
        : null;
    final initialStayReason = widget.initialValues['stayReason'] ?? '';
    _stayReasonSelection = kStayReasonOptions.contains(initialStayReason)
        ? initialStayReason
        : (initialStayReason.isEmpty ? null : kLocationOther);
    _stayReasonOtherController = TextEditingController(
      text: _stayReasonSelection == kLocationOther ? initialStayReason : '',
    );

    final initialReligion = widget.initialValues['religion'] ?? '';
    final initialCaste = widget.initialValues['caste'] ?? '';

    _religionSelection = kReligions.contains(initialReligion)
        ? initialReligion
        : (initialReligion.isEmpty ? null : kOtherOption);
    _religionOtherController = TextEditingController(
      text: _religionSelection == kOtherOption ? initialReligion : '',
    );

    final casteOptions = castesFor(_religionSelection);
    _casteSelection = casteOptions.contains(initialCaste)
        ? initialCaste
        : (initialCaste.isEmpty ? null : kOtherOption);
    _casteOtherController = TextEditingController(
      text: _casteSelection == kOtherOption ? initialCaste : '',
    );
    final initialJob = widget.initialValues['job'] ?? '';
    final initialEducation = widget.initialValues['education'] ?? '';
    _jobSelection = _selectionFor(initialJob, kOccupationOptions);
    _educationSelection = _selectionFor(initialEducation, kEducationOptions);
    _jobOtherController = TextEditingController(
      text: _jobSelection == kProfessionalOtherOption ? initialJob : '',
    );
    _educationOtherController = TextEditingController(
      text: _educationSelection == kProfessionalOtherOption
          ? initialEducation
          : '',
    );

    _religionOtherController.addListener(() {
      if (_religionSelection == kOtherOption) {
        _controllers['religion']!.text = _religionOtherController.text;
      }
    });
    _casteOtherController.addListener(() {
      if (_casteSelection == kOtherOption) {
        _controllers['caste']!.text = _casteOtherController.text;
      }
    });
    _jobOtherController.addListener(() {
      if (_jobSelection == kProfessionalOtherOption) {
        _controllers['job']!.text = _jobOtherController.text;
      }
    });
    _educationOtherController.addListener(() {
      if (_educationSelection == kProfessionalOtherOption) {
        _controllers['education']!.text = _educationOtherController.text;
      }
    });
    _cityOtherController.addListener(() {
      if (_citySelection == kLocationOther) {
        _controllers['city']!.text = _cityOtherController.text;
      }
    });
    _countryOtherController.addListener(() {
      if (_countrySelection == 'Other country') {
        _controllers['countryName']!.text = _countryOtherController.text;
      }
    });
    _motherTongueOtherController.addListener(() {
      if (_motherTongueSelection == 'Other') {
        _controllers['motherTongue']!.text = _motherTongueOtherController.text;
      }
    });
    for (final controller in [
      _schoolController,
      _collegeController,
      _universityController,
      _primaryAddressStayPeriodController,
    ]) {
      controller.addListener(_notifyChange);
    }
    _stayReasonOtherController.addListener(() {
      if (_stayReasonSelection == kLocationOther) {
        _controllers['stayReason']!.text = _stayReasonOtherController.text;
      }
    });
  }

  String? _selectionFor(String value, List<String> options) {
    if (options.contains(value)) return value;
    return value.isEmpty ? null : kProfessionalOtherOption;
  }

  List<String> _localitiesForState(String? state) {
    final options = {
      ...?kIndianCitiesByState[state],
      ...?kIndianDistrictsByState[state],
    }.toList()..sort();
    return [...options, kLocationOther];
  }

  void _notifyChange() {
    final values = {
      for (final entry in _controllers.entries) entry.key: entry.value.text,
    };
    final isIndia = _countrySelection == 'India';
    final state = isIndia
        ? (_stateSelection ?? '')
        : _controllers['stateName']!.text.trim();
    final city = isIndia
        ? (_citySelection == kLocationOther
              ? _cityOtherController.text.trim()
              : (_citySelection ?? ''))
        : _controllers['city']!.text.trim();
    values['countryName'] = _countrySelection == 'Other country'
        ? _countryOtherController.text.trim()
        : _countrySelection;
    values['stateName'] = state;
    values['city'] = city;
    values['place'] = city.isEmpty
        ? ''
        : (state.isEmpty ? city : '$city, $state');
    values['stayDuration'] = _stayDurationSelection ?? '';
    values['stayReason'] = _stayReasonSelection == kLocationOther
        ? _stayReasonOtherController.text.trim()
        : (_stayReasonSelection ?? '');
    values['schoolName'] = _schoolController.text;
    values['collegeName'] = _collegeController.text;
    values['universityName'] = _universityController.text;
    values['currentCitySameAsPrimaryAddress'] = _currentCitySameAsPrimaryAddress
        .toString();
    if (_currentCitySameAsPrimaryAddress) {
      values['currentCity'] = values['place'] ?? '';
      values['stayDuration'] = '';
      values['stayReason'] = '';
    }
    values['primaryAddressStayPeriod'] = _primaryAddressStayPeriodController
        .text
        .trim();
    values['currentCitySameAsPrimaryAddress'] = _currentCitySameAsPrimaryAddress
        .toString();
    widget.onChanged(values);
  }

  void _onReligionSelected(String? value) {
    setState(() {
      _religionSelection = value;
      _controllers['religion']!.text = value == kOtherOption
          ? _religionOtherController.text
          : (value ?? '');
      // Caste options depend on religion, so reset the caste selection.
      _casteSelection = null;
      _casteOtherController.text = '';
      _controllers['caste']!.text = '';
    });
  }

  void _onCasteSelected(String? value) {
    setState(() {
      _casteSelection = value;
      _controllers['caste']!.text = value == kOtherOption
          ? _casteOtherController.text
          : (value ?? '');
    });
  }

  void _onJobSelected(String? value) {
    setState(() {
      _jobSelection = value;
      _controllers['job']!.text = value == kProfessionalOtherOption
          ? _jobOtherController.text
          : (value ?? '');
    });
  }

  void _onEducationSelected(String? value) {
    setState(() {
      _educationSelection = value;
      _controllers['education']!.text = value == kProfessionalOtherOption
          ? _educationOtherController.text
          : (value ?? '');
    });
  }

  void _onGenderSelected(String? value) {
    setState(() => _genderSelection = value);
    _controllers['gender']!.text = value ?? '';
  }

  void _onMaritalStatusSelected(String? value) {
    setState(() => _maritalStatusSelection = value);
    _controllers['maritalStatus']!.text = value ?? '';
  }

  void _onStateSelected(String? value) {
    if (value == _stateSelection) return;
    setState(() {
      _stateSelection = value;
      _citySelection = null;
      _cityOtherController.clear();
      _controllers['city']!.clear();
      _controllers['stateName']!.text = value ?? '';
    });
    _notifyChange();
  }

  void _onCountrySelected(String? value) {
    if (value == null || value == _countrySelection) return;
    setState(() {
      _countrySelection = value;
      _stateSelection = null;
      _citySelection = null;
      _countryOtherController.clear();
      _cityOtherController.clear();
      _controllers['stateName']!.clear();
      _controllers['city']!.clear();
      _controllers['countryName']!.text = value == 'Other country' ? '' : value;
    });
    _notifyChange();
  }

  void _onCitySelected(String? value) {
    setState(() => _citySelection = value);
    _controllers['city']!.text = value == kLocationOther
        ? _cityOtherController.text
        : (value ?? '');
    _notifyChange();
  }

  void _onStayDurationSelected(String? value) {
    setState(() => _stayDurationSelection = value);
    _controllers['stayDuration']!.text = value ?? '';
  }

  void _onStayReasonSelected(String? value) {
    setState(() => _stayReasonSelection = value);
    _controllers['stayReason']!.text = value == kLocationOther
        ? _stayReasonOtherController.text
        : (value ?? '');
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    _religionOtherController.dispose();
    _casteOtherController.dispose();
    _jobOtherController.dispose();
    _educationOtherController.dispose();
    _countryOtherController.dispose();
    _cityOtherController.dispose();
    _stayReasonOtherController.dispose();
    _motherTongueOtherController.dispose();
    _schoolController.dispose();
    _collegeController.dispose();
    _universityController.dispose();
    _primaryAddressStayPeriodController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.surface.withAlpha(204),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.line10, width: 1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(),
              Divider(height: 1, color: AppColors.line10, thickness: 1),
              Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  children: [
                    for (int i = 0; i < _visibleFields.length; i++) ...[
                      _buildField(_visibleFields[i]),
                      if (i < _visibleFields.length - 1)
                        const SizedBox(height: 12),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: const Color(0xFFC8556A).withAlpha(31),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              widget.section == 'professional'
                  ? Icons.work_outline_rounded
                  : widget.section == 'education'
                  ? Icons.school_outlined
                  : widget.section == 'location'
                  ? Icons.location_on_outlined
                  : Icons.person_outline_rounded,
              size: 16,
              color: const Color(0xFFC8556A),
            ),
          ),
          const SizedBox(width: 10),
          Text(
            widget.section == 'personal'
                ? 'Personal Information'
                : widget.section == 'professional'
                ? 'Professional Details'
                : widget.section == 'education'
                ? 'Educational Details'
                : widget.section == 'location'
                ? 'Location & Physical Details'
                : 'Personal & Professional',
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

  Widget _buildField(Map<String, String> field) {
    if (field['key'] == 'dob') {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildLabel(field['label']!),
          const SizedBox(height: 4),
          TextFormField(
            controller: _controllers['dob'],
            readOnly: true,
            onTap: _selectDateOfBirth,
            style: TextStyle(
              fontFamily: 'Plus Jakarta Sans',
              fontSize: 13,
              color: AppColors.text,
            ),
            decoration: _fieldDecoration(hintText: 'Select your birth date'),
          ),
        ],
      );
    }
    if (field['key'] == 'religion') {
      return _buildReligionField(field);
    }
    if (field['key'] == 'motherTongue') {
      return _buildMotherTongueField(field);
    }
    if (field['key'] == 'caste') {
      return _buildCasteField(field);
    }
    if (field['key'] == 'job') {
      return _buildOtherChoiceField(
        field: field,
        value: _jobSelection,
        options: kOccupationOptions,
        otherController: _jobOtherController,
        onChanged: _onJobSelected,
      );
    }
    if (field['key'] == 'education') {
      return _buildOtherChoiceField(
        field: field,
        value: _educationSelection,
        options: kEducationOptions,
        otherController: _educationOtherController,
        onChanged: _onEducationSelected,
      );
    }
    if (field['key'] == 'yearlyIncome') {
      return _buildChoiceField(
        field: field,
        value: _controllers['yearlyIncome']!.text.isEmpty
            ? null
            : _controllers['yearlyIncome']!.text,
        options: kYearlyIncomeOptions,
        onChanged: (value) => _controllers['yearlyIncome']!.text = value ?? '',
      );
    }
    if (field['key'] == 'gender') {
      if (widget.namesLocked) return _buildLockedGenderField(field);
      return _buildChoiceField(
        field: field,
        value: _genderSelection,
        options: kProfileGenders,
        onChanged: _onGenderSelected,
      );
    }
    if (field['key'] == 'maritalStatus') {
      return _buildChoiceField(
        field: field,
        value: _maritalStatusSelection,
        options: kMaritalStatuses,
        onChanged: _onMaritalStatusSelected,
      );
    }
    if (field['key'] == 'drinkingStatus' || field['key'] == 'smokingStatus') {
      final controller = _controllers[field['key']]!;
      return _buildChoiceField(
        field: field,
        value: controller.text.isEmpty ? null : controller.text,
        options: [
          ..._lifestyleChoices,
          if (controller.text.isNotEmpty &&
              !_lifestyleChoices.contains(controller.text))
            controller.text,
        ],
        onChanged: (value) => controller.text = value ?? '',
      );
    }
    if (field['key'] == 'countryName') {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildChoiceField(
            field: field,
            value: _countrySelection,
            options: ['India', ...kPartnerCountries],
            onChanged: _onCountrySelected,
            keyName: 'personal_country',
          ),
          if (_countrySelection == 'Other country') ...[
            const SizedBox(height: 8),
            TextFormField(
              key: const ValueKey('personal_country_other'),
              controller: _countryOtherController,
              maxLength: 100,
              decoration: _fieldDecoration(hintText: 'Enter your country'),
            ),
          ],
        ],
      );
    }
    if (field['key'] == 'stateName' && _countrySelection != 'India') {
      return _buildTextField(
        'State / Province',
        _controllers['stateName']!,
        'Enter state or province',
        keyName: 'personal_foreign_state',
      );
    }
    if (field['key'] == 'city' && _countrySelection != 'India') {
      return _buildTextField(
        'City / District',
        _controllers['city']!,
        'Enter city or district',
        keyName: 'personal_foreign_city',
      );
    }
    if (field['key'] == 'stateName') {
      return _buildChoiceField(
        field: field,
        value: _stateSelection,
        options: kIndianStatesAndUnionTerritories,
        onChanged: _onStateSelected,
        keyName: 'personal_state',
      );
    }
    if (field['key'] == 'city') return _buildCityField(field);
    if (field['key'] == 'schoolName') {
      return _buildTextField(
        'School',
        _schoolController,
        'School name',
        keyName: 'personal_school_name',
      );
    }
    if (field['key'] == 'collegeName') {
      return _buildTextField(
        'College',
        _collegeController,
        'College name',
        keyName: 'personal_college_name',
      );
    }
    if (field['key'] == 'universityName') {
      return _buildTextField(
        'University',
        _universityController,
        'University name',
        keyName: 'personal_university_name',
      );
    }
    if (field['key'] == 'primaryAddressStayPeriod') {
      return _buildTextField(
        field['label']!,
        _primaryAddressStayPeriodController,
        field['hint']!,
      );
    }
    if (field['key'] == 'currentCitySameAsPrimaryAddress') {
      return _buildSameAddressSwitch();
    }
    if (_currentCitySameAsPrimaryAddress &&
        ['currentCity', 'stayDuration', 'stayReason'].contains(field['key'])) {
      return const SizedBox.shrink();
    }
    if (field['key'] == 'stayDuration') {
      return _buildChoiceField(
        field: field,
        value: _stayDurationSelection,
        options: kStayDurationOptions,
        onChanged: _onStayDurationSelected,
      );
    }
    if (field['key'] == 'stayReason') return _buildStayReasonField(field);
    final isLockedName =
        widget.namesLocked &&
        (field['key'] == 'firstName' || field['key'] == 'lastName');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _buildLabel(field['label']!),
            if (field['required'] == 'true')
              const Text(
                ' *',
                style: TextStyle(
                  color: Color(0xFFE57373),
                  fontWeight: FontWeight.w700,
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        TextFormField(
          key: ValueKey('personal_${field['key']}'),
          controller: _controllers[field['key']],
          readOnly: isLockedName,
          validator: (value) => _validateField(field, value),
          style: TextStyle(
            fontFamily: 'Plus Jakarta Sans',
            fontSize: 13,
            color: isLockedName ? AppColors.muted : AppColors.text,
          ),
          decoration: _fieldDecoration(hintText: field['hint']).copyWith(
            suffixIcon: isLockedName
                ? Icon(
                    Icons.lock_outline_rounded,
                    size: 16,
                    color: AppColors.muted,
                  )
                : null,
          ),
          onChanged: (value) {
            // Filter out numbers from text-only fields
            final fieldKey = field['key']!;
            if (isTextOnlyField(fieldKey)) {
              final filtered = removeNumbers(value);
              if (filtered != value) {
                _controllers[fieldKey]!.text = filtered;
                _controllers[fieldKey]!.selection = TextSelection.fromPosition(
                  TextPosition(offset: filtered.length),
                );
              }
            }
          },
        ),
        if (isLockedName)
          Padding(
            padding: EdgeInsets.only(top: 4),
            child: Text(
              'Cannot be changed after sign up',
              style: TextStyle(
                fontFamily: 'Plus Jakarta Sans',
                fontSize: 10,
                color: AppColors.muted,
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _selectDateOfBirth() async {
    final now = DateTime.now();
    final initial =
        parseProfileDateOfBirth(_controllers['dob']!.text) ??
        DateTime(now.year - 25, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isAfter(now) ? now : initial,
      firstDate: DateTime(1900),
      lastDate: now,
      locale: const Locale('en', 'GB'),
      helpText: 'Select date of birth',
      fieldHintText: 'dd/mm/yyyy',
    );
    if (picked == null || !mounted) return;
    _controllers['dob']!.text =
        '${picked.day.toString().padLeft(2, '0')}/'
        '${picked.month.toString().padLeft(2, '0')}/'
        '${picked.year.toString().padLeft(4, '0')}';
    _notifyChange();
  }

  Widget _buildMotherTongueField(Map<String, String> field) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildLabel(field['label']!),
        const SizedBox(height: 4),
        _buildDropdown(
          value: _motherTongueSelection,
          hint: field['hint']!,
          items: kMotherTongueOptions,
          onChanged: (value) {
            setState(() => _motherTongueSelection = value);
            _controllers['motherTongue']!.text = value == 'Other'
                ? _motherTongueOtherController.text
                : (value ?? '');
          },
        ),
        if (_motherTongueSelection == 'Other') ...[
          const SizedBox(height: 8),
          _buildTextField(
            'Other mother tongue',
            _motherTongueOtherController,
            'Enter language',
          ),
        ],
      ],
    );
  }

  Widget _buildSameAddressSwitch() {
    return Material(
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
          _notifyChange();
        },
      ),
    );
  }

  Widget _buildTextField(
    String label,
    TextEditingController controller,
    String hint, {
    String? keyName,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _buildLabel(label),
      const SizedBox(height: 4),
      TextFormField(
        key: keyName == null ? null : ValueKey(keyName),
        controller: controller,
        style: TextStyle(
          fontFamily: 'Plus Jakarta Sans',
          fontSize: 13,
          color: AppColors.text,
        ),
        decoration: _fieldDecoration(hintText: hint),
        onChanged: (value) {
          // Filter out numbers from text-only fields
          if (isTextOnlyField(keyName ?? '')) {
            final filtered = removeNumbers(value);
            if (filtered != value) {
              controller.text = filtered;
              controller.selection = TextSelection.fromPosition(
                TextPosition(offset: filtered.length),
              );
            }
          }
        },
      ),
    ],
  );

  Widget _buildReligionField(Map<String, String> field) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SearchableOptionField(
          key: const ValueKey('personal-religion'),
          label: field['label']!,
          value: _religionSelection,
          hint: 'Search religion',
          options: kReligions,
          onChanged: _onReligionSelected,
        ),
        if (_religionSelection == kOtherOption) ...[
          const SizedBox(height: 8),
          TextFormField(
            controller: _religionOtherController,
            style: TextStyle(
              fontFamily: 'Plus Jakarta Sans',
              fontSize: 13,
              color: AppColors.text,
            ),
            decoration: _fieldDecoration(hintText: 'Enter your religion'),
          ),
        ],
      ],
    );
  }

  Widget _buildCasteField(Map<String, String> field) {
    final casteOptions = castesFor(_religionSelection);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SearchableOptionField(
          key: ValueKey('personal-caste-$_religionSelection'),
          label: field['label']!,
          value: casteOptions.contains(_casteSelection)
              ? _casteSelection
              : null,
          hint: 'Search caste / community',
          options: casteOptions,
          onChanged: _onCasteSelected,
        ),
        if (_casteSelection == kOtherOption) ...[
          const SizedBox(height: 8),
          TextFormField(
            controller: _casteOtherController,
            style: TextStyle(
              fontFamily: 'Plus Jakarta Sans',
              fontSize: 13,
              color: AppColors.text,
            ),
            decoration: _fieldDecoration(hintText: 'Enter your caste'),
          ),
        ],
      ],
    );
  }

  Widget _buildOtherChoiceField({
    required Map<String, String> field,
    required String? value,
    required List<String> options,
    required TextEditingController otherController,
    required ValueChanged<String?> onChanged,
  }) {
    final fieldKey = field['key']!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildLabel(field['label']!),
        const SizedBox(height: 4),
        _buildDropdown(
          value: value,
          hint: 'Select ${field['label']!.toLowerCase()}',
          items: options,
          keyName: 'personal_${field['key']}',
          onChanged: onChanged,
        ),
        if (value == kProfessionalOtherOption) ...[
          const SizedBox(height: 8),
          TextFormField(
            key: ValueKey('personal_${fieldKey}_other'),
            controller: otherController,
            style: TextStyle(
              fontFamily: 'Plus Jakarta Sans',
              fontSize: 13,
              color: AppColors.text,
            ),
            decoration: _fieldDecoration(
              hintText:
                  'Enter ${fieldKey == 'job' ? 'your occupation' : 'your education'}',
            ),
            onChanged: (value) {
              // Filter out numbers from text-only fields
              if (isTextOnlyField(fieldKey)) {
                final filtered = removeNumbers(value);
                if (filtered != value) {
                  otherController.text = filtered;
                  otherController.selection = TextSelection.fromPosition(
                    TextPosition(offset: filtered.length),
                  );
                }
              }
            },
          ),
        ],
      ],
    );
  }

  Widget _buildChoiceField({
    required Map<String, String> field,
    required String? value,
    required List<String> options,
    required ValueChanged<String?> onChanged,
    String? keyName,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildLabel(field['label']!),
        const SizedBox(height: 4),
        _buildDropdown(
          value: value,
          hint: field['hint']!,
          items: options,
          onChanged: onChanged,
          keyName: keyName,
        ),
      ],
    );
  }

  Widget _buildCityField(Map<String, String> field) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildLabel(field['label']!),
        const SizedBox(height: 4),
        _buildDropdown(
          value: _stateSelection == null ? null : _citySelection,
          hint: _stateSelection == null
              ? 'Select a state or Union Territory first'
              : field['hint']!,
          items: _stateSelection == null
              ? const []
              : _localitiesForState(_stateSelection),
          onChanged: _stateSelection == null ? null : _onCitySelected,
          keyName: 'personal_city_${_stateSelection ?? 'none'}',
        ),
        if (_citySelection == kLocationOther) ...[
          const SizedBox(height: 8),
          TextFormField(
            controller: _cityOtherController,
            style: TextStyle(
              fontFamily: 'Plus Jakarta Sans',
              fontSize: 13,
              color: AppColors.text,
            ),
            decoration: _fieldDecoration(hintText: 'Enter your city'),
          ),
        ],
      ],
    );
  }

  Widget _buildStayReasonField(Map<String, String> field) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildLabel(field['label']!),
        const SizedBox(height: 4),
        _buildDropdown(
          value: _stayReasonSelection,
          hint: field['hint']!,
          items: kStayReasonOptions,
          onChanged: _onStayReasonSelected,
        ),
        if (_stayReasonSelection == kLocationOther) ...[
          const SizedBox(height: 8),
          TextFormField(
            controller: _stayReasonOtherController,
            style: TextStyle(
              fontFamily: 'Plus Jakarta Sans',
              fontSize: 13,
              color: AppColors.text,
            ),
            decoration: _fieldDecoration(hintText: 'Enter your reason'),
          ),
        ],
      ],
    );
  }

  Widget _buildLockedGenderField(Map<String, String> field) {
    final current = _genderSelection ?? '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildLabel(field['label']!),
        const SizedBox(height: 4),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: const Color(0x0DFFFFFF),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.line10),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  current.isEmpty ? 'Not set' : current,
                  style: TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontSize: 13,
                    color: AppColors.muted,
                  ),
                ),
              ),
              Icon(
                Icons.lock_outline_rounded,
                size: 16,
                color: AppColors.muted,
              ),
            ],
          ),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: () => _requestGenderChange(current),
            child: const Text('Request to change'),
          ),
        ),
      ],
    );
  }

  Future<void> _requestGenderChange(String current) async {
    var selected = current == 'Male' ? 'Female' : 'Male';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Request gender change'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Select your correct gender. The request will be sent for verification.',
              ),
              for (final option in kProfileGenders)
                RadioListTile<String>(
                  value: option,
                  groupValue: selected,
                  title: Text(option),
                  onChanged: (value) =>
                      setDialogState(() => selected = value ?? selected),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Send request'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted) return;
    final sent = await SupabaseService.instance.requestGenderChange(
      currentGender: current,
      requestedGender: selected,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          sent
              ? 'Request sent for verification.'
              : 'Could not send the request. You may already have one pending.',
        ),
      ),
    );
  }

  Widget _buildLabel(String label) {
    return Text(
      label,
      style: TextStyle(
        fontFamily: 'Plus Jakarta Sans',
        fontSize: 11,
        fontWeight: FontWeight.w500,
        color: AppColors.muted,
      ),
    );
  }

  /// First name must be a single word; last name may contain multiple
  /// words/initials (e.g. "D. K." or "Sharma Rao").
  static final RegExp _firstNamePattern = RegExp(r"^[A-Za-z'-]+$");
  static final RegExp _lastNamePattern = RegExp(r"^[A-Za-z][A-Za-z'.\- ]*$");

  String? _validateField(Map<String, String> field, String? value) {
    final trimmed = value?.trim() ?? '';
    if (field['required'] == 'true' && trimmed.isEmpty) {
      return '${field['label']} is required';
    }
    if (trimmed.isEmpty) return null;
    if (field['key'] == 'firstName') {
      if (trimmed.contains(' ') || !_firstNamePattern.hasMatch(trimmed)) {
        return 'First name must be a single word';
      }
    }
    if (field['key'] == 'lastName' && !_lastNamePattern.hasMatch(trimmed)) {
      return 'Enter a valid last name';
    }
    return null;
  }

  Widget _buildDropdown({
    required String? value,
    required String hint,
    required List<String> items,
    required ValueChanged<String?>? onChanged,
    String? keyName,
  }) {
    return DropdownButtonFormField<String>(
      key: keyName == null ? null : ValueKey(keyName),
      initialValue: value,
      isExpanded: true,
      dropdownColor: AppColors.surface,
      style: TextStyle(
        fontFamily: 'Plus Jakarta Sans',
        fontSize: 13,
        color: AppColors.text,
      ),
      icon: Icon(Icons.keyboard_arrow_down_rounded, color: AppColors.muted),
      decoration: _fieldDecoration(hintText: hint),
      items: [
        for (final item in items)
          DropdownMenuItem<String>(value: item, child: Text(item)),
      ],
      onChanged: onChanged,
    );
  }

  InputDecoration _fieldDecoration({String? hintText}) {
    return InputDecoration(
      hintText: hintText,
      hintStyle: const TextStyle(
        fontFamily: 'Plus Jakarta Sans',
        fontSize: 13,
        color: Color(0x559A8A9E),
      ),
      filled: true,
      fillColor: AppColors.bg.withAlpha(128),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: AppColors.line10, width: 1),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: AppColors.line10, width: 1),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFFC8556A), width: 1.5),
      ),
    );
  }
}
