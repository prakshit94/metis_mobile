import '../components/workspace/workspace_body.dart';
import '../features/auth/two_factor_screen.dart';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:provider/provider.dart';
import 'package:bootstrap_icons/bootstrap_icons.dart';

import '../providers/auth_provider.dart';
import '../services/backend_configuration.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _serverController = TextEditingController(
    text: BackendConfiguration.current,
  );
  String? _serverError;
  bool _editingServer = true;
  bool _serverSaved = false;
  bool _submitting = false;
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _showPassword = false;
  bool _rememberMe = false;

  @override
  void initState() {
    super.initState();
    _loadSavedEmail();
  }

  Future<void> _loadSavedEmail() async {
    final prefs = await SharedPreferences.getInstance();
    await BackendConfiguration.load();
    if (!mounted) return;
    _serverController.text = BackendConfiguration.current;
    setState(() {
      _serverSaved = prefs.containsKey(BackendConfiguration.preferenceKey);
      _editingServer = !_serverSaved;
    });
    final savedEmail = prefs.getString('remembered_email');
    if (savedEmail != null && savedEmail.isNotEmpty) {
      setState(() {
        _emailController.text = savedEmail;
        _rememberMe = true;
      });
    }
  }

  @override
  void dispose() {
    _serverController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _saveServerAddress() async {
    if (_submitting || context.read<AuthProvider>().isLoading) return;
    final provider = context.read<AuthProvider>();
    setState(() {
      _submitting = true;
      _serverError = null;
    });
    try {
      await provider.selectServer(_serverController.text);
      if (!mounted) return;
      setState(() {
        _serverController.text = BackendConfiguration.current;
        _serverSaved = true;
        _editingServer = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(
        () => _serverError = error is FormatException
            ? error.message
            : error is StateError
            ? error.message.toString()
            : 'Could not save the server address. Please retry.',
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _submit() async {
    if (_submitting || context.read<AuthProvider>().isLoading) return;
    try {
      BackendConfiguration.normalize(_serverController.text);
      setState(() => _serverError = null);
    } on FormatException catch (error) {
      setState(() => _serverError = error.message);
      return;
    }
    if (_emailController.text.trim().isEmpty ||
        _passwordController.text.trim().isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Please fill all fields')));
      return;
    }

    final email = _emailController.text.trim();
    final password = _passwordController.text;
    final remember = _rememberMe;

    setState(() => _submitting = true);
    final provider = context.read<AuthProvider>();
    try {
      await provider.selectServer(_serverController.text);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _serverError = error is StateError
            ? error.message.toString()
            : 'Could not save the server address. Please retry.';
      });
      return;
    }
    if (!mounted) return;
    setState(() {
      _serverController.text = BackendConfiguration.current;
      _serverSaved = true;
      _editingServer = false;
    });
    final success = await Provider.of<AuthProvider>(
      context,
      listen: false,
    ).login(email, password);

    if (!mounted) return;
    setState(() => _submitting = false);
    final auth = context.read<AuthProvider>();
    if (!success && auth.requiresTwoFactor) {
      final verified = await Navigator.push<bool>(
        context,
        MaterialPageRoute(builder: (_) => const TwoFactorScreen()),
      );
      if (verified == true) {
        final prefs = await SharedPreferences.getInstance();
        if (remember) {
          await prefs.setString('remembered_email', email);
        } else {
          await prefs.remove('remembered_email');
        }
      }
      return;
    }
    if (success) {
      final prefs = await SharedPreferences.getInstance();
      if (remember) {
        await prefs.setString('remembered_email', email);
      } else {
        await prefs.remove('remembered_email');
      }
      // Note: We do not call Navigator.push here because the Consumer in main.dart
      // automatically switches the root view to MainScreen when isAuthenticated becomes true.
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(
                BootstrapIcons.exclamation_octagon_fill,
                color: Colors.white,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  auth.loginError ?? 'Sign-in failed. Please try again.',
                ),
              ),
            ],
          ),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLoading =
        Provider.of<AuthProvider>(context).isLoading || _submitting;
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      body: WorkspaceBody(
        maxWidth: 560,
        child: SafeArea(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header Section
                Container(
                  padding: const EdgeInsets.only(
                    top: 42,
                    bottom: 34,
                    left: 24,
                    right: 24,
                  ),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary.withAlpha(15),
                    borderRadius: const BorderRadius.only(
                      bottomLeft: Radius.circular(40),
                      bottomRight: Radius.circular(40),
                    ),
                  ),
                  child: Column(
                    children: [
                      Container(
                        width: 80,
                        height: 80,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: theme.colorScheme.primary.withAlpha(40),
                              blurRadius: 16,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: Icon(
                          BootstrapIcons.hexagon_fill,
                          size: 38,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                      const SizedBox(height: 24),
                      Text(
                        'Welcome Back',
                        style: theme.textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Sign in to your Metis workspace',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                ),

                // Form Section
                Padding(
                  padding: const EdgeInsets.all(24.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 16),
                      if (!_editingServer)
                        Row(
                          children: [
                            Icon(
                              Icons.dns_outlined,
                              color: theme.colorScheme.primary,
                            ),
                            const SizedBox(width: 10),
                            const Expanded(child: Text('Server configured')),
                            TextButton.icon(
                              onPressed: isLoading
                                  ? null
                                  : () => setState(() => _editingServer = true),
                              icon: const Icon(Icons.edit_outlined, size: 18),
                              label: const Text('Edit'),
                            ),
                          ],
                        )
                      else ...[
                        TextField(
                          controller: _serverController,
                          enabled: !isLoading,
                          keyboardType: TextInputType.url,
                          autocorrect: false,
                          textInputAction: TextInputAction.next,
                          decoration: InputDecoration(
                            labelText: 'Server address',
                            hintText: 'example.com or 192.168.1.10:8000',
                            helperText: 'Saved on this device. Use a reachable domain or LAN IP on a phone.',
                            helperMaxLines: 2,
                            errorText: _serverError,
                            errorMaxLines: 3,
                            prefixIcon: Icon(
                              Icons.dns_outlined,
                              color: theme.colorScheme.primary,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            filled: true,
                            fillColor: Colors.grey.shade50,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          alignment: WrapAlignment.end,
                          spacing: 8,
                          children: [
                            if (_serverSaved)
                              TextButton(
                                onPressed: isLoading
                                    ? null
                                    : () => setState(() {
                                        _serverController.text =
                                            BackendConfiguration.current;
                                        _serverError = null;
                                        _editingServer = false;
                                      }),
                                child: const Text('Cancel'),
                              ),
                            TextButton.icon(
                              onPressed: isLoading ? null : _saveServerAddress,
                              icon: const Icon(Icons.check, size: 18),
                              label: const Text('Save server'),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 24),
                      // Email Field
                      TextField(
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          labelText: 'Email Address',
                          prefixIcon: Icon(
                            BootstrapIcons.envelope,
                            color: theme.colorScheme.primary,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide(color: Colors.grey.shade300),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide(color: Colors.grey.shade300),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide(
                              color: theme.colorScheme.primary,
                              width: 2,
                            ),
                          ),
                          filled: true,
                          fillColor: Colors.grey.shade50,
                        ),
                      ),
                      const SizedBox(height: 24),

                      // Password Field
                      TextField(
                        controller: _passwordController,
                        obscureText: !_showPassword,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => _submit(),
                        decoration: InputDecoration(
                          labelText: 'Password',
                          prefixIcon: Icon(
                            BootstrapIcons.lock,
                            color: theme.colorScheme.primary,
                          ),
                          suffixIcon: IconButton(
                            icon: Icon(
                              _showPassword
                                  ? BootstrapIcons.eye_slash
                                  : BootstrapIcons.eye,
                              color: Colors.grey.shade600,
                            ),
                            onPressed: () {
                              setState(() {
                                _showPassword = !_showPassword;
                              });
                            },
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide(color: Colors.grey.shade300),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide(color: Colors.grey.shade300),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide(
                              color: theme.colorScheme.primary,
                              width: 2,
                            ),
                          ),
                          filled: true,
                          fillColor: Colors.grey.shade50,
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Wrap options on narrow screens and with large text.
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 12,
                        runSpacing: 8,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox(
                                width: 24,
                                height: 24,
                                child: Checkbox(
                                  value: _rememberMe,
                                  onChanged: (value) {
                                    setState(() {
                                      _rememberMe = value ?? false;
                                    });
                                  },
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'Remember me',
                                style: TextStyle(
                                  color: Colors.grey.shade700,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                          TextButton(
                            onPressed: () {},
                            style: TextButton.styleFrom(
                              padding: EdgeInsets.zero,
                              minimumSize: const Size(50, 30),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: Text(
                              'Forgot Password?',
                              style: TextStyle(
                                color: theme.colorScheme.primary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 40),

                      // Submit Button
                      isLoading
                          ? const Center(child: CircularProgressIndicator())
                          : ElevatedButton(
                              onPressed: _submit,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: theme.colorScheme.primary,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 16,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                elevation: 4,
                                shadowColor: theme.colorScheme.primary
                                    .withAlpha(100),
                              ),
                              child: const Text(
                                'Sign In',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
