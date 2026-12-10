import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:metis_mobile/features/profile/profile_details.dart';
import 'package:metis_mobile/providers/auth_provider.dart';
import 'package:metis_mobile/screens/profile_screen.dart';
import 'package:metis_mobile/services/api_service.dart';
import 'package:metis_mobile/services/backend_configuration.dart';

final employee = <String, dynamic>{
  'id': 42,
  'first_name': 'Anita',
  'middle_name': 'Kumar',
  'last_name': 'Sharma',
  'email': 'anita.sharma@example.com',
  'phone': 9876543210,
  'employee_id': 1234,
  'designation': 'Old label',
  'designation_rel': {'name': 'Regional field operations manager'},
  'department': {'name': 'Field operations'},
  'employment_type_rel': {'name': 'Full time'},
  'joining_date': '2024-04-02T00:00:00.000000Z',
  'manager': {
    'first_name': 'Ravi',
    'last_name': 'Singh',
    'employee_id': 'EMP-001',
  },
  'office': {
    'name': 'Regional office',
    'code': 'RO-01',
    'address_line_1': 'Office building',
    'city': 'Pune',
  },
  'date_of_birth': '1990-05-12',
  'gender': 'Female',
  'blood_group': 'O+',
  'address_line_1': 'House 20',
  'address_line_2': 'Near the main village road',
  'village_name': 'Village name',
  'post_office': 'Central PO',
  'taluka': 'Haveli',
  'district': 'Pune',
  'city': 'Pune city',
  'state': 'Maharashtra',
  'pincode': 411001,
  'emergency_contact_name': 'Family contact',
  'emergency_contact_phone': 9988776655,
  'is_active': true,
  'two_factor_required': true,
  'email_verified_at': null,
  'password_changed_at': '2026-12-01T10:30:00Z',
  'created_at': '2024-04-01T10:30:00Z',
  'updated_at': '2026-12-10T10:30:00Z',
  'password': 'NEVER DISPLAY',
  'remember_token': 'SECRET',
};

class ProfileApi extends ApiService {
  bool fail = false;
  Completer<Map<String, dynamic>>? waiting;
  Map<String, dynamic> profile = Map.of(employee);
  @override
  Future<Map<String, dynamic>> getProfile() async {
    if (fail) throw StateError('offline');
    if (waiting != null) return waiting!.future;
    return {
      'user': profile,
      'roles': ['Employee', 'Team lead'],
      'permissions': ['trips-use'],
    };
  }

  @override
  Future<void> logout() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(
    () => SharedPreferences.setMockInitialValues({'auth_token': 'fixture'}),
  );
  test(
    'all profile sections preserve full geography, names and typed fields',
    () {
      final sections = profileSections(employee, ['Employee', 'Team lead']);
      expect(sections['Contact details']!['Full name'], 'Anita Kumar Sharma');
      expect(sections['Contact details']!['Phone number'], '9876543210');
      expect(sections['Employment details']!['Employee ID'], '1234');
      expect(
        sections['Employment details']!['Designation'],
        'Regional field operations manager',
      );
      expect(
        sections['Employment details']!['Reporting manager'],
        'Ravi Singh',
      );
      expect(sections['Employment details']!['Joining date'], '2 Apr 2024');
      expect(
        sections['Employment details']!['Office address'],
        contains('Office building'),
      );
      for (final part in [
        'House 20',
        'Near the main village road',
        'Village name',
        'Central PO',
        'Haveli',
        'Pune',
        'Pune city',
        'Maharashtra',
        '411001',
      ]) {
        expect(
          sections['Residential address']!['Full address'],
          contains(part),
        );
      }
      expect(sections['Account & security']!['Roles'], 'Employee, Team lead');
      expect(
        sections['Account & security']!['Email verification'],
        'Not verified',
      );
      expect(
        sections['Account & security']!['Two-factor requirement'],
        'Required',
      );
      expect(sections.toString(), isNot(contains('NEVER DISPLAY')));
      expect(sections.toString(), isNot(contains('SECRET')));
    },
  );
  test(
    'partial and legacy profiles avoid fabricated values or raw object labels',
    () {
      final fields = profileSections({
        'name': 'Legacy',
        'designation': 'Agent',
        'employment_type': 'Contract',
        'department': {},
        'is_active': 0,
      }, []);
      expect(fields['Contact details']!['Full name'], 'Legacy');
      expect(fields['Employment details']!['Designation'], 'Agent');
      expect(fields['Employment details']!['Employment type'], 'Contract');
      expect(fields['Employment details']!['Department'], '');
      expect(fields['Account & security']!['Account status'], 'Inactive');
      expect(profileDate('invalid'), '');
      expect(
        profileAddress({'address': 'Legacy office address', 'city': 'Pune'}),
        'Legacy office address\nPune',
      );
    },
  );
  test('profile photos resolve against the selected client backend', () async {
    await BackendConfiguration.select('client.example.com');
    expect(
      profilePhoto({'photo': 'users/photos/employee.jpg'}),
      'https://client.example.com/storage/users/photos/employee.jpg',
    );
    expect(
      profilePhoto({'photo': 'http://localhost/storage/a.jpg'}),
      'https://client.example.com/storage/a.jpg',
    );
    expect(
      profilePhoto({'photo': 'https://cdn.example.com/a.jpg'}),
      'https://cdn.example.com/a.jpg',
    );
    expect(profilePhoto({'photo': 'javascript:bad'}), '');
  });
  test('refresh updates details and roles; late responses cannot restore a logged-out profile', () async {
    final api = ProfileApi();
    final auth = AuthProvider(apiService: api);
    addTearDown(auth.dispose);
    await auth.restoreSession();
    api.profile = {...employee, 'phone': 'new number'};
    await auth.refreshProfile();
    expect(auth.user!['phone'], 'new number');
    expect(auth.roles, ['Employee', 'Team lead']);
    expect(auth.can('trips-use'), isTrue);
    api.waiting = Completer<Map<String, dynamic>>();
    final refresh = auth.refreshProfile();
    await auth.logout();
    api.waiting!.complete({
      'user': employee,
      'roles': ['Employee'],
    });
    await refresh;
    expect(auth.user, isNull);
    expect(auth.roles, isEmpty);
  });
  testWidgets(
    'mobile profile wraps long details and retains cached details when refresh fails',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final api = ProfileApi();
      final auth = AuthProvider(apiService: api);
      addTearDown(auth.dispose);
      await auth.restoreSession();
      api.fail = true;
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: auth,
          child: MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(1.3)),
              child: child!,
            ),
            home: const ProfileScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Showing the last loaded details'),
        findsOneWidget,
      );
      expect(find.text('Anita Kumar Sharma'), findsWidgets);
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(
        find.text('Full address'),
        400,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.textContaining('Post office: Central PO'), findsOneWidget);
      expect(tester.takeException(), isNull);
      api.fail = false;
      await tester.scrollUntilVisible(
        find.byTooltip('Refresh profile'),
        -400,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byTooltip('Refresh profile'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Showing the last loaded details'),
        findsNothing,
      );
    },
  );
}
