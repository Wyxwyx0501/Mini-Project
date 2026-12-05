import 'package:flutter/material.dart';

import 'config/api_config.dart';
import 'data/mock_data.dart';
import 'models/user_role.dart';
import 'screens/home_shell.dart';
import 'screens/login_screen.dart';
import 'services/auth_service.dart';
import 'services/campus_service.dart';
import 'theme/app_theme.dart';

class CampusActivitiesApp extends StatefulWidget {
  const CampusActivitiesApp({
    super.key,
    this.authService,
    this.campusService,
    this.initialActivityId,
  });

  final AuthService? authService;
  final CampusService? campusService;
  final String? initialActivityId;

  @override
  State<CampusActivitiesApp> createState() => _CampusActivitiesAppState();
}

class _CampusActivitiesAppState extends State<CampusActivitiesApp> {
  late final AuthService _authService;
  late final bool _ownsAuthService;
  AuthSession? _session;

  @override
  void initState() {
    super.initState();
    _ownsAuthService = widget.authService == null;
    _authService =
        widget.authService ??
        (ApiConfig.useMockApi ? MockAuthService() : ApiAuthService());
  }

  @override
  void dispose() {
    if (_ownsAuthService) _authService.close();
    super.dispose();
  }

  Future<void> _signOut() async {
    final session = _session;
    if (session == null) return;
    try {
      await _authService.signOut(session);
    } finally {
      if (mounted) setState(() => _session = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Campus Activities',
      theme: buildCampusTheme(),
      home: AnimatedSwitcher(
        duration: const Duration(milliseconds: 320),
        child: _session == null
            ? LoginScreen(
                key: const ValueKey('login'),
                authService: _authService,
                onSignedIn: (session) => setState(() => _session = session),
              )
            : HomeShell(
                key: ValueKey(_session!.userId),
                session: _session!,
                onSignOut: _signOut,
                useRealAdminApi:
                    widget.campusService == null && !ApiConfig.useMockApi,
                campusService: widget.campusService,
                initialActivityId:
                    widget.initialActivityId ??
                    Uri.base.queryParameters['activityId'],
              ),
      ),
    );
  }
}
