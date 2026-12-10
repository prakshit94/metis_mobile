import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../components/workspace/workspace_body.dart';
import '../features/profile/profile_details.dart';
import '../providers/auth_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/app_drawer.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, this.isRoot = false});
  final bool isRoot;
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _loading = false;
  bool _loggingOut = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _refresh();
    });
  }

  Future<void> _refresh() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await context.read<AuthProvider>().refreshProfile();
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Could not refresh your profile. Showing the last loaded details.',
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  IconData _sectionIcon(String title) => switch (title) {
    'Contact details' => Icons.contact_mail_outlined,
    'Employment details' => Icons.work_outline_rounded,
    'Personal details' => Icons.person_outline_rounded,
    'Residential address' => Icons.home_outlined,
    'Emergency contact' => Icons.emergency_outlined,
    _ => Icons.shield_outlined,
  };

  Widget _section(String title, Map<String, String> fields) => Card(
    elevation: 0,
    margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: const BorderSide(color: AppTheme.border),
    ),
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: AppTheme.primary.withAlpha(18),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  _sectionIcon(title),
                  color: AppTheme.primary,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const Divider(height: 28),
          LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth >= 600
                  ? (constraints.maxWidth - 24) / 2
                  : constraints.maxWidth;
              return Wrap(
                spacing: 24,
                runSpacing: 20,
                children: [
                  for (final field in fields.entries)
                    SizedBox(
                      width: field.key.contains('address')
                          ? constraints.maxWidth
                          : width,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            field.key,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: AppTheme.secondary),
                          ),
                          const SizedBox(height: 5),
                          SelectableText(
                            field.value.isEmpty ? 'Not provided' : field.value,
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(
                                  fontWeight: FontWeight.w600,
                                  color: field.value == 'Active'
                                      ? AppTheme.success
                                      : field.value == 'Inactive'
                                      ? AppTheme.danger
                                      : field.value.isEmpty
                                      ? AppTheme.secondary
                                      : AppTheme.dark,
                                ),
                          ),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final user = auth.user ?? <String, dynamic>{};
    final name = profileName(user);
    final designation = profileRelation(user, 'designation_rel', 'designation');
    final employee = profileText(user['employee_id']);
    final initials = name
        .split(RegExp(r'\s+'))
        .where((s) => s.isNotEmpty)
        .take(2)
        .map((s) => String.fromCharCode(s.runes.first).toUpperCase())
        .join();
    final photo = profilePhoto(user);
    final status = profileFlag(user['is_active']);
    Widget avatarFallback() => ColoredBox(
      color: Colors.white.withAlpha(35),
      child: Center(
        child: Text(
          initials.isEmpty ? 'M' : initials,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 22,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
    return Scaffold(
      drawer: widget.isRoot ? const AppDrawer() : null,
      appBar: AppBar(
        leading: widget.isRoot
            ? Builder(
                builder: (context) => IconButton(
                  tooltip: 'Open navigation menu',
                  icon: const Icon(Icons.menu_rounded),
                  onPressed: () => Scaffold.of(context).openDrawer(),
                ),
              )
            : IconButton(
                tooltip: 'Back to dashboard',
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: () =>
                    Navigator.of(context).popUntil((route) => route.isFirst),
              ),
        title: const Text('My Profile'),
        actions: [
          IconButton(
            tooltip: 'Refresh profile',
            onPressed: _loading ? null : _refresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: WorkspaceBody(
        maxWidth: 900,
        child: RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(top: 12, bottom: 32),
            children: [
              if (_loading) const LinearProgressIndicator(minHeight: 2),
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppTheme.primaryDark, AppTheme.primary],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x225148B9),
                      blurRadius: 20,
                      offset: Offset(0, 8),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ClipOval(
                          child: SizedBox(
                            width: 64,
                            height: 64,
                            child: photo.isEmpty
                                ? avatarFallback()
                                : Image.network(
                                    photo,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, error, stack) =>
                                        avatarFallback(),
                                  ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                name.isEmpty ? 'My profile' : name,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 21,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              if (designation.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Text(
                                  designation,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 14,
                                  ),
                                ),
                              ],
                              if (employee.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Text(
                                  'Employee ID: $employee',
                                  style: TextStyle(
                                    color: Colors.white.withAlpha(220),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (status != null || auth.roles.isNotEmpty) ...[
                      const SizedBox(height: 18),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final label in [
                            if (status != null) status ? 'Active' : 'Inactive',
                            ...auth.roles,
                          ])
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withAlpha(28),
                                borderRadius: BorderRadius.circular(9),
                              ),
                              child: Text(
                                label,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _error!,
                        style: const TextStyle(color: AppTheme.danger),
                      ),
                      TextButton(
                        onPressed: _refresh,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              for (final section in profileSections(user, auth.roles).entries)
                _section(section.key, section.value),
              const SizedBox(height: 18),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: OutlinedButton.icon(
                  onPressed: _loggingOut
                      ? null
                      : () async {
                          setState(() => _loggingOut = true);
                          final navigator = Navigator.of(context);
                          try {
                            await auth.logout();
                            if (mounted) {
                              navigator.popUntil((route) => route.isFirst);
                            }
                          } finally {
                            if (mounted) setState(() => _loggingOut = false);
                          }
                        },
                  icon: const Icon(Icons.logout_rounded),
                  label: Text(_loggingOut ? 'Signing out…' : 'Logout'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.danger,
                    side: const BorderSide(color: AppTheme.border),
                    minimumSize: const Size.fromHeight(50),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
