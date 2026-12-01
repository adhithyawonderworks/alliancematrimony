import 'dart:convert';

import 'package:adithyamatrimony/presentation/my_profile_screen/widgets/edit_family_section_widget.dart';
import 'package:adithyamatrimony/presentation/my_profile_screen/widgets/edit_personal_section_widget.dart';
import 'package:adithyamatrimony/presentation/my_profile_screen/my_profile_screen.dart';
import 'package:adithyamatrimony/widgets/searchable_option_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Finder _fieldByKey(String key) => find.byKey(ValueKey(key));
Finder _dropdownByKey(String key) => find.byKey(ValueKey(key));

void main() {
  test('structured family details round-trip through profile maps', () {
    final profile = MyProfileData.fromMap({
      'father_name': 'Ravi',
      'father_horoscope_star': 'Rohini',
      'father_is_deceased': true,
      'father_job': 'Teacher',
      'mother_name': 'Meena',
      'mother_horoscope_star': 'Ashwini',
      'mother_is_deceased': false,
      'mother_job': 'Doctor',
      'siblings': [
        {
          'name': 'Arun',
          'relationship': 'Brother',
          'birthStar': '',
          'isMarried': true,
          'job': 'Engineer',
          'hasChildren': true,
        },
      ],
    });

    final saved = profile.toSupabaseMap();
    expect(saved['father_name'], 'Ravi');
    expect(saved['father_horoscope_star'], 'Rohini');
    expect(saved['father_horoscope_star'], 'Rohini');
    expect(saved['father_is_deceased'], isTrue);
    expect(saved['mother_name'], 'Meena');
    expect(saved['mother_horoscope_star'], 'Ashwini');
    expect(saved['mother_horoscope_star'], 'Ashwini');
    expect(saved['siblings'], profile.siblings);
  });

  test('extended profile preferences round-trip through Supabase fields', () {
    final profile = MyProfileData.fromMap({
      'school_name': 'North School',
      'college_name': 'City College',
      'university_name': 'State University',
      'primary_address_stay_period': 'Since birth',
      'current_city_same_as_primary_address': true,
      'partner_age_min': '25',
      'partner_age_max': '32',
      'partner_height_cm': '165',
      'partner_height_feet': '5',
      'partner_height_inches': '5',
      'partner_religion_mode': 'religion_caste',
      'partner_caste': 'Other',
      'partner_location_mode': 'India',
      'partner_state': 'Tamil Nadu',
      'partner_district': 'No district preference',
      'partner_language': 'Tamil',
      'partner_languages': 'Tamil, English',
    });

    final saved = profile.toSupabaseMap();
    expect(saved['school_name'], 'North School');
    expect(saved['college_name'], 'City College');
    expect(saved['university_name'], 'State University');
    expect(saved['primary_address_stay_period'], 'Since birth');
    expect(saved['current_city_same_as_primary_address'], isTrue);
    expect(saved['partner_age_min'], '25');
    expect(saved['partner_height_feet'], '5');
    expect(saved['partner_religion_mode'], 'religion_caste');
    expect(saved['partner_state'], 'Tamil Nadu');
    expect(saved['partner_languages'], 'Tamil, English');
  });

  testWidgets('sibling details can be added and emitted', (tester) async {
    Map<String, String> changedValues = {};

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: EditFamilySectionWidget(
              initialValues: const {},
              onChanged: (values) => changedValues = values,
            ),
          ),
        ),
      ),
    );

    expect(find.text("Father's Details"), findsOneWidget);
    expect(find.text("Mother's Details"), findsOneWidget);
    expect(find.text("Father's occupation"), findsOneWidget);
    expect(find.text("Mother's occupation"), findsOneWidget);
    expect(find.text('Passed away'), findsNWidgets(2));

    final addSiblingButton = find.byTooltip('Add sibling');
    await tester.ensureVisible(addSiblingButton);
    await tester.tap(addSiblingButton);
    await tester.pumpAndSettle();
    expect(find.text('Sibling 1'), findsOneWidget);
    expect(find.text("Sibling's occupation"), findsOneWidget);

    await tester.enterText(_fieldByKey('family_sibling_0_name'), 'Arun');

    final siblings = jsonDecode(changedValues['siblings']!) as List;
    expect(siblings, hasLength(1));
    expect(siblings.single['name'], 'Arun');
    expect(siblings.single['relationship'], 'Brother');
    expect(siblings.single['isMarried'], isFalse);
    expect(siblings.single['hasChildren'], isFalse);
  });

  testWidgets('previously saved parent details stay visible while editing', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: EditFamilySectionWidget(
              initialValues: const {
                'parentsName': 'Ravi and Meena',
                'parentsJob': 'Teacher and Doctor',
              },
              onChanged: (_) {},
            ),
          ),
        ),
      ),
    );

    expect(
      tester
          .widget<TextFormField>(_fieldByKey('family_parents_name'))
          .controller
          ?.text,
      'Ravi and Meena',
    );
    expect(
      tester
          .widget<TextFormField>(_fieldByKey('family_parents_job'))
          .controller
          ?.text,
      'Teacher and Doctor',
    );
  });

  testWidgets('parent stars and cousin stars are optional and emitted', (
    tester,
  ) async {
    Map<String, String> changedValues = {};
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: EditFamilySectionWidget(
              initialValues: const {},
              onChanged: (values) => changedValues = values,
            ),
          ),
        ),
      ),
    );

    final fatherBirthStarField = _fieldByKey('family_father_birth_star');
    expect(fatherBirthStarField, findsOneWidget);
    await tester.enterText(fatherBirthStarField, 'Rohini');
    expect(changedValues['fatherBirthStar'], 'Rohini');

    final addSiblingButton = find.byTooltip('Add sibling');
    await tester.ensureVisible(addSiblingButton);
    await tester.tap(addSiblingButton);
    await tester.pumpAndSettle();
    final relationshipField = _dropdownByKey('family_sibling_0_relationship');
    await tester.ensureVisible(relationshipField);
    await tester.tap(relationshipField);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cousin').last);
    await tester.pumpAndSettle();

    final cousinBirthStarField = _fieldByKey('family_sibling_0_birth_star');
    expect(cousinBirthStarField, findsOneWidget);
    await tester.enterText(cousinBirthStarField, 'Ashwini');
    final relatives = jsonDecode(changedValues['siblings']!) as List;
    expect(relatives.single['relationship'], 'Cousin');
    expect(relatives.single['birthStar'], 'Ashwini');
  });

  testWidgets('custom occupation and education values remain editable', (
    tester,
  ) async {
    Map<String, String> changedValues = {};

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: EditPersonalSectionWidget(
              initialValues: const {
                'job': 'Custom occupation',
                'education': 'Custom qualification',
              },
              onChanged: (values) => changedValues = values,
            ),
          ),
        ),
      ),
    );

    final occupationField = _fieldByKey('personal_job_other');
    final educationField = _fieldByKey('personal_education_other');

    expect(occupationField, findsOneWidget);
    expect(educationField, findsOneWidget);

    await tester.enterText(occupationField, 'Independent consultant');
    await tester.enterText(educationField, 'Diploma in textile design');

    expect(changedValues['job'], 'Independent consultant');
    expect(changedValues['education'], 'Diploma in textile design');
  });

  testWidgets('religion and caste fields support searching options', (
    tester,
  ) async {
    Map<String, String> changedValues = {};

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: EditPersonalSectionWidget(
              initialValues: const {'religion': 'Hindu'},
              onChanged: (values) => changedValues = values,
            ),
          ),
        ),
      ),
    );

    expect(find.byType(SearchableOptionField), findsNWidgets(2));
    final religionSearch = find.descendant(
      of: find.byKey(const ValueKey('personal-religion')),
      matching: find.byType(TextFormField),
    );
    await tester.enterText(religionSearch, 'christ');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Christian').last);
    await tester.pumpAndSettle();

    expect(changedValues['religion'], 'Christian');
    expect(
      find.byKey(const ValueKey('personal-caste-Christian')),
      findsOneWidget,
    );
  });

  testWidgets('education institutions and same-address choice are collected', (
    tester,
  ) async {
    Map<String, String> changedValues = {};

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: EditPersonalSectionWidget(
              initialValues: const {'currentCitySameAsPrimaryAddress': 'true'},
              onChanged: (values) => changedValues = values,
            ),
          ),
        ),
      ),
    );

    expect(find.text('Current City'), findsNothing);
    expect(find.text('Duration of Stay'), findsNothing);
    expect(find.text('Primary Address Stay Period'), findsOneWidget);

    await tester.enterText(_fieldByKey('personal_school_name'), 'North School');
    await tester.enterText(
      _fieldByKey('personal_college_name'),
      'City College',
    );
    await tester.enterText(
      _fieldByKey('personal_university_name'),
      'State University',
    );

    expect(changedValues['currentCitySameAsPrimaryAddress'], 'true');
    expect(changedValues['schoolName'], 'North School');
    expect(changedValues['collegeName'], 'City College');
    expect(changedValues['universityName'], 'State University');
  });

  testWidgets('location defaults to India and changing state clears city', (
    tester,
  ) async {
    Map<String, String> values = {};
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: EditPersonalSectionWidget(
              section: 'location',
              initialValues: const {'stateName': 'Kerala', 'city': 'Kochi'},
              onChanged: (changed) => values = changed,
            ),
          ),
        ),
      ),
    );
    expect(find.text('India'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Country')).dy,
      lessThan(tester.getTopLeft(find.text('State / Union Territory')).dy),
    );
    await tester.tap(find.byKey(const ValueKey('personal_city_Kerala')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Kottayam').last);
    await tester.tap(find.text('Kottayam').last);
    await tester.pumpAndSettle();
    expect(values['city'], 'Kottayam');
    await tester.tap(find.byKey(const ValueKey('personal_state')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Maharashtra').last);
    await tester.pumpAndSettle();
    expect(values['countryName'], 'India');
    expect(values['stateName'], 'Maharashtra');
    expect(values['city'], '');
  });

  testWidgets('foreign country allows manual state and city', (tester) async {
    Map<String, String> values = {};
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: EditPersonalSectionWidget(
              section: 'location',
              initialValues: const {'stateName': 'Kerala', 'city': 'Kochi'},
              onChanged: (changed) => values = changed,
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('personal_country')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Canada').last);
    await tester.pumpAndSettle();
    expect(values['countryName'], 'Canada');
    expect(values['stateName'], '');
    expect(values['city'], '');
    await tester.enterText(
      find.byKey(const ValueKey('personal_foreign_state')),
      'Ontario',
    );
    await tester.enterText(
      find.byKey(const ValueKey('personal_foreign_city')),
      'Toronto',
    );
    expect(values['stateName'], 'Ontario');
    expect(values['city'], 'Toronto');
    expect(values['place'], 'Toronto, Ontario');
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: EditPersonalSectionWidget(
              key: const ValueKey('reopened'),
              section: 'location',
              initialValues: values,
              onChanged: (changed) => values = changed,
            ),
          ),
        ),
      ),
    );
    expect(find.text('Canada'), findsOneWidget);
    expect(
      tester
          .widget<TextFormField>(
            find.byKey(const ValueKey('personal_foreign_state')),
          )
          .controller
          ?.text,
      'Ontario',
    );
    expect(
      tester
          .widget<TextFormField>(
            find.byKey(const ValueKey('personal_foreign_city')),
          )
          .controller
          ?.text,
      'Toronto',
    );
  });

  testWidgets('an unlisted country remains editable', (tester) async {
    Map<String, String> values = {};
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: EditPersonalSectionWidget(
              section: 'location',
              initialValues: const {
                'countryName': 'Norway',
                'stateName': 'Oslo',
                'city': 'Oslo',
              },
              onChanged: (changed) => values = changed,
            ),
          ),
        ),
      ),
    );
    expect(
      tester.widget<TextFormField>(
        find.byKey(const ValueKey('personal_country_other')),
      ).controller?.text,
      'Norway',
    );
    await tester.enterText(
      find.byKey(const ValueKey('personal_foreign_city')),
      'Bergen',
    );
    expect(values['countryName'], 'Norway');
    expect(values['stateName'], 'Oslo');
    expect(values['city'], 'Bergen');
  });
}
