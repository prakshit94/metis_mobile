import '../../services/api_service.dart';

String profileText(dynamic value) {
  if (value is! String && value is! num) return '';
  final text = '$value'.trim();
  return text.toLowerCase() == 'null' ? '' : text;
}

String profileName(Map user) {
  final parts = [
    'first_name',
    'middle_name',
    'last_name',
  ].map((key) => profileText(user[key])).where((s) => s.isNotEmpty).join(' ');
  return parts.isNotEmpty ? parts : profileText(user['name']);
}

String profileRelation(Map user, String relation, [String? fallback]) {
  final value = user[relation];
  final label = value is Map ? profileText(value['name']) : profileText(value);
  return label.isNotEmpty ? label : profileText(user[fallback]);
}

String profileDate(dynamic value, {bool time = false}) {
  final date = DateTime.tryParse(profileText(value));
  if (date == null) return '';
  final d = time ? date.toLocal() : date;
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
  final label = '${d.day} ${months[d.month - 1]} ${d.year}';
  return time
      ? '$label, ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}'
      : label;
}

String profileAddress(Map user) => [
  if (profileText(user['address_line_1']).isEmpty &&
      profileText(user['address']).isNotEmpty)
    profileText(user['address']),
  for (final key in [
    'address_line_1',
    'address_line_2',
    'village_name',
    'post_office',
    'taluka',
    'district',
    'city',
    'state',
    'pincode',
  ])
    if (profileText(user[key]).isNotEmpty)
      switch (key) {
        'village_name' => 'Village: ${profileText(user[key])}',
        'post_office' => 'Post office: ${profileText(user[key])}',
        'taluka' => 'Taluka: ${profileText(user[key])}',
        'district' => 'District: ${profileText(user[key])}',
        _ => profileText(user[key]),
      },
].join('\n');

bool? profileFlag(dynamic value) => switch (value) {
  true || 1 || '1' => true,
  false || 0 || '0' => false,
  _ => null,
};

String profilePhoto(Map user) {
  final raw = profileText(user['photo']);
  if (raw.isEmpty) return '';
  final uri = Uri.tryParse(raw);
  if (uri == null) return '';
  final base = Uri.parse(ApiService.effectiveBaseUrl);
  final origin = Uri(
    scheme: base.scheme,
    host: base.host,
    port: base.hasPort ? base.port : null,
  );
  if (uri.hasScheme) {
    if (!['http', 'https'].contains(uri.scheme)) return '';
    return ['localhost', '127.0.0.1'].contains(uri.host)
        ? origin
              .resolve('${uri.path}${uri.hasQuery ? '?${uri.query}' : ''}')
              .toString()
        : raw;
  }
  return origin
      .resolve(
        raw.startsWith('/') || raw.startsWith('storage/')
            ? raw
            : '/storage/$raw',
      )
      .toString();
}

/// Explicit display fields keep tokens, secrets and unrelated serialized data out of the UI.
Map<String, Map<String, String>> profileSections(Map user, List<String> roles) {
  final manager = user['manager'];
  final office = user['office'];
  final officeAddress = office is Map ? profileAddress(office) : '';
  final active = profileFlag(user['is_active']);
  final required = profileFlag(user['two_factor_required']);
  return {
    'Contact details': {
      'Full name': profileName(user),
      'Email address': profileText(user['email']),
      'Phone number': profileText(user['phone']),
    },
    'Employment details': {
      'Employee ID': profileText(user['employee_id']),
      'Designation': profileRelation(user, 'designation_rel', 'designation'),
      'Department': profileRelation(user, 'department'),
      'Employment type': profileRelation(
        user,
        'employment_type_rel',
        'employment_type',
      ),
      'Joining date': profileDate(user['joining_date']),
      'Reporting manager': manager is Map
          ? profileName(manager)
          : profileText(manager),
      if (manager is Map && profileText(manager['employee_id']).isNotEmpty)
        'Manager employee ID': profileText(manager['employee_id']),
      'Office': profileRelation(user, 'office'),
      if (office is Map && profileText(office['code']).isNotEmpty)
        'Office code': profileText(office['code']),
      if (officeAddress.isNotEmpty ||
          office is Map && profileText(office['address']).isNotEmpty)
        'Office address': officeAddress.isNotEmpty
            ? officeAddress
            : profileText(office['address']),
    },
    'Personal details': {
      'Date of birth': profileDate(user['date_of_birth']),
      'Gender': profileText(user['gender']),
      'Blood group': profileText(user['blood_group']),
    },
    'Residential address': {'Full address': profileAddress(user)},
    'Emergency contact': {
      'Contact name': profileText(user['emergency_contact_name']),
      'Contact phone': profileText(user['emergency_contact_phone']),
    },
    'Account & security': {
      'User ID': profileText(user['id']),
      'Account status': active == null
          ? ''
          : active
          ? 'Active'
          : 'Inactive',
      'Roles': roles.join(', '),
      'Email verification': user.containsKey('email_verified_at')
          ? profileDate(user['email_verified_at'], time: true).isEmpty
                ? 'Not verified'
                : 'Verified · ${profileDate(user['email_verified_at'], time: true)}'
          : '',
      'Two-factor requirement': required == null
          ? ''
          : required
          ? 'Required'
          : 'Not required',
      'Password last changed': profileDate(
        user['password_changed_at'],
        time: true,
      ),
      if (profileText(user['suspended_until']).isNotEmpty)
        'Suspended until': profileDate(user['suspended_until'], time: true),
      'Account created': profileDate(user['created_at'], time: true),
      'Profile last updated': profileDate(user['updated_at'], time: true),
    },
  };
}
