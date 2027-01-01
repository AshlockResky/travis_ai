import 'dart:async';
import 'dart:math' as math;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:url_launcher/url_launcher.dart';

import 'app_config.dart';
import 'legal_documents.dart';
import 'services/rewarded_ads.dart';
import 'services/store_billing.dart';
import 'services/travis_api.dart';

const _background = Color(0xFF0B0F19);
const _surface = Color(0xFF151B2B);
const _accent = Color(0xFF00D5E8);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  var firebaseReady = false;
  var adsReady = false;
  if (AppConfig.firebaseConfigured) {
    try {
      await Firebase.initializeApp(options: AppConfig.firebaseOptions);
      firebaseReady = true;
    } on FirebaseException {
      firebaseReady = false;
    }
  }
  if (AppConfig.adsConfiguredFor(defaultTargetPlatform)) {
    try {
      await MobileAds.instance.initialize();
      adsReady = true;
    } on Object catch (error) {
      debugPrint('AdMob initialization failed: $error');
      adsReady = false;
    }
  }
  runApp(TravisApp(firebaseReady: firebaseReady, adsReady: adsReady));
}

class TravisApp extends StatelessWidget {
  const TravisApp({
    required this.firebaseReady,
    required this.adsReady,
    super.key,
  });

  final bool firebaseReady;
  final bool adsReady;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'TRAVIS AI',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: _background,
        colorScheme: ColorScheme.fromSeed(
          seedColor: _accent,
          brightness: Brightness.dark,
          surface: _surface,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: _background,
          elevation: 0,
          centerTitle: false,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: _surface,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
        ),
      ),
      home: !AppConfig.firebaseConfigured
          ? const SetupScreen(
              message:
                  'Firebase client settings are missing. Add the Firebase app values to the build configuration to enable secure sign-in.',
            )
          : !firebaseReady
              ? const SetupScreen(
                  message:
                      'Firebase could not initialize. Check the Firebase app settings for this platform.',
                )
              : AuthGate(adsReady: adsReady),
    );
  }
}

class SetupScreen extends StatelessWidget {
  const SetupScreen({required this.message, super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const TravisMark(size: 76),
                const SizedBox(height: 22),
                const Text(
                  'TRAVIS AI',
                  style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 12),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white70, height: 1.5),
                ),
                const SizedBox(height: 22),
                const Text(
                  'No demo messages or fake usage are shown. Configure the service to start.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white54, fontSize: 12),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({required this.adsReady, super.key});

  final bool adsReady;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        final user = snapshot.data;
        if (user == null) return const SignInScreen();
        return LegalGate(user: user, adsReady: adsReady);
      },
    );
  }
}

class LegalGate extends StatefulWidget {
  const LegalGate({required this.user, required this.adsReady, super.key});

  final User user;
  final bool adsReady;

  @override
  State<LegalGate> createState() => _LegalGateState();
}

class _LegalGateState extends State<LegalGate> {
  Map<String, dynamic>? _status;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final api = TravisApi(widget.user);
    try {
      final status = await api.getLegalStatus();
      if (mounted) setState(() => _status = status);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      api.close();
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_error != null) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const TravisMark(size: 64),
                const SizedBox(height: 18),
                const Text('Could not load your consent status',
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
                const SizedBox(height: 10),
                Text(_error!, textAlign: TextAlign.center),
                const SizedBox(height: 14),
                FilledButton(onPressed: _refresh, child: const Text('Retry')),
              ],
            ),
          ),
        ),
      );
    }
    final status = _status ?? const <String, dynamic>{};
    return switch (status['status']) {
      'active' => ChatScreen(user: widget.user, adsReady: widget.adsReady),
      'guardian_pending' => GuardianPendingScreen(
          user: widget.user,
          status: status,
          onRefresh: _refresh,
        ),
      _ => LegalConsentScreen(user: widget.user, onComplete: _refresh),
    };
  }
}

class LegalConsentScreen extends StatefulWidget {
  const LegalConsentScreen({
    required this.user,
    required this.onComplete,
    super.key,
  });

  final User user;
  final VoidCallback onComplete;

  @override
  State<LegalConsentScreen> createState() => _LegalConsentScreenState();
}

class _LegalConsentScreenState extends State<LegalConsentScreen> {
  final _guardianEmail = TextEditingController();
  DateTime? _birthDate;
  bool _termsAccepted = false;
  bool _privacyAcknowledged = false;
  bool _trainingOptIn = false;
  bool _busy = false;
  String? _error;

  bool get _isMinor =>
      _birthDate != null && _ageOn(_birthDate!, DateTime.now()) < 18;

  @override
  void dispose() {
    _guardianEmail.dispose();
    super.dispose();
  }

  int _ageOn(DateTime birthDate, DateTime today) {
    final birthdayNotReached =
        today.month < birthDate.month ||
            (today.month == birthDate.month && today.day < birthDate.day);
    return today.year - birthDate.year - (birthdayNotReached ? 1 : 0);
  }

  Future<void> _chooseBirthDate() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final selected = await showDatePicker(
      context: context,
      initialDate: _birthDate ?? DateTime(today.year - 18, today.month, today.day),
      firstDate: DateTime(1900),
      lastDate: today,
      helpText: 'Your date of birth',
    );
    if (selected != null) {
      setState(() {
        _birthDate = selected;
        if (_isMinor) _trainingOptIn = false;
      });
    }
  }

  Future<void> _submit() async {
    if (_birthDate == null) {
      setState(() => _error = 'Choose your date of birth to continue.');
      return;
    }
    if (!_termsAccepted || !_privacyAcknowledged) {
      setState(() => _error = 'Review and accept the Terms and Privacy Policy.');
      return;
    }
    if (_isMinor &&
        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
            .hasMatch(_guardianEmail.text.trim())) {
      setState(() => _error = 'Enter a valid parent or legal guardian email.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final api = TravisApi(widget.user);
    try {
      await api.acceptLegal(
        birthDate: _birthDate!.toIso8601String().substring(0, 10),
        acceptTerms: _termsAccepted,
        acceptPrivacy: _privacyAcknowledged,
        trainingOptIn: !_isMinor && _trainingOptIn,
        guardianEmail: _isMinor ? _guardianEmail.text.trim() : null,
      );
      widget.onComplete();
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      api.close();
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Before you start')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Card(
              color: _surface,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const TravisMark(size: 52),
                    const SizedBox(height: 14),
                    const Text(
                      'TRAVIS AI',
                      textAlign: TextAlign.center,
                      style:
                          TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Powered by Ashlock AI',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white60),
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      'Your account needs current Terms and Privacy consent. '
                      'Users under 18 need a parent or legal guardian to confirm by email.',
                      style: TextStyle(height: 1.45),
                    ),
                    const SizedBox(height: 14),
                    OutlinedButton.icon(
                      onPressed: _busy ? null : _chooseBirthDate,
                      icon: const Icon(Icons.calendar_month_outlined),
                      label: Text(_birthDate == null
                          ? 'Choose date of birth'
                          : 'Date of birth: ${_birthDate!.year.toString().padLeft(4, '0')}-${_birthDate!.month.toString().padLeft(2, '0')}-${_birthDate!.day.toString().padLeft(2, '0')}'),
                    ),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      value: _termsAccepted,
                      onChanged: _busy
                          ? null
                          : (value) =>
                              setState(() => _termsAccepted = value ?? false),
                      title: const Text('I accept the Terms of Service'),
                      secondary: TextButton(
                        onPressed: () => _showLegalDocument(
                          context,
                          'Terms of Service',
                          termsOfService,
                        ),
                        child: const Text('Read'),
                      ),
                    ),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      value: _privacyAcknowledged,
                      onChanged: _busy
                          ? null
                          : (value) => setState(
                              () => _privacyAcknowledged = value ?? false),
                      title: const Text('I have read the Privacy Policy'),
                      secondary: TextButton(
                        onPressed: () => _showLegalDocument(
                          context,
                          'Privacy Policy',
                          privacyPolicy,
                        ),
                        child: const Text('Read'),
                      ),
                    ),
                    if (_birthDate != null && _isMinor) ...[
                      const SizedBox(height: 8),
                      const Text(
                        'Parent or legal guardian email',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _guardianEmail,
                        keyboardType: TextInputType.emailAddress,
                        autofillHints: const [AutofillHints.email],
                        decoration: const InputDecoration(
                          labelText: 'Guardian email',
                          prefixIcon: Icon(Icons.family_restroom),
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'We will send a one-time link. The account stays locked until the guardian presses Confirm.',
                        style: TextStyle(color: Colors.white60, fontSize: 12),
                      ),
                    ],
                    if (_birthDate != null && !_isMinor) ...[
                      const Divider(height: 28),
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        value: _trainingOptIn,
                        onChanged: _busy
                            ? null
                            : (value) =>
                                setState(() => _trainingOptIn = value ?? false),
                        title: const Text(
                          'Allow eligible chats for future model improvement',
                        ),
                        subtitle: const Text(
                          'Optional and off by default. This MVP has no active training pipeline.',
                        ),
                      ),
                    ],
                    if (_error != null) ...[
                      const SizedBox(height: 10),
                      Text(_error!,
                          style: const TextStyle(color: Colors.orangeAccent)),
                    ],
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: _busy ? null : _submit,
                      child: _busy
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(_isMinor
                              ? 'Send guardian confirmation'
                              : 'Accept and continue'),
                    ),
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () => FirebaseAuth.instance.signOut(),
                      child: const Text('Sign out'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class GuardianPendingScreen extends StatefulWidget {
  const GuardianPendingScreen({
    required this.user,
    required this.status,
    required this.onRefresh,
    super.key,
  });

  final User user;
  final Map<String, dynamic> status;
  final Future<void> Function() onRefresh;

  @override
  State<GuardianPendingScreen> createState() => _GuardianPendingScreenState();
}

class _GuardianPendingScreenState extends State<GuardianPendingScreen> {
  bool _busy = false;
  String? _message;

  Future<void> _resend() async {
    final birthDate = widget.status['birth_date'];
    final guardianEmail = widget.status['guardian_email'];
    if (birthDate is! String || guardianEmail is! String) {
      setState(() => _message = 'Could not load guardian confirmation details.');
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    final api = TravisApi(widget.user);
    try {
      await api.acceptLegal(
        birthDate: birthDate,
        acceptTerms: true,
        acceptPrivacy: true,
        guardianEmail: guardianEmail,
      );
      if (mounted) setState(() => _message = 'A new confirmation email was sent.');
    } catch (error) {
      if (mounted) setState(() => _message = error.toString());
    } finally {
      api.close();
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final guardianEmail = widget.status['guardian_email'] as String? ?? 'guardian';
    return Scaffold(
      appBar: AppBar(
        title: const Text('Guardian confirmation'),
        actions: [
          IconButton(
            tooltip: 'Refresh confirmation status',
            onPressed: widget.onRefresh,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const TravisMark(size: 68),
                const SizedBox(height: 18),
                const Text(
                  'Waiting for your guardian',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 10),
                Text(
                  'A confirmation link was sent to $guardianEmail. '
                  'TRAVIS stays locked until the parent or legal guardian confirms.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white70, height: 1.45),
                ),
                const SizedBox(height: 14),
                if (_message != null)
                  Text(_message!, textAlign: TextAlign.center),
                const SizedBox(height: 8),
                FilledButton.tonal(
                  onPressed: _busy ? null : _resend,
                  child: Text(_busy ? 'Sending...' : 'Resend confirmation email'),
                ),
                TextButton(
                  onPressed: widget.onRefresh,
                  child: const Text('I have confirmed — refresh'),
                ),
                TextButton(
                  onPressed: () => FirebaseAuth.instance.signOut(),
                  child: const Text('Sign out'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

void _showLegalDocument(BuildContext context, String title, String content) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: _surface,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.88,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 12),
              child: Text(title,
                  style: const TextStyle(
                      fontSize: 20, fontWeight: FontWeight.w800)),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                child: SelectableText(content,
                    style: const TextStyle(height: 1.5)),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _createAccount = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final auth = FirebaseAuth.instance;
      if (_createAccount) {
        await auth.createUserWithEmailAndPassword(
          email: _email.text.trim(),
          password: _password.text,
        );
      } else {
        await auth.signInWithEmailAndPassword(
          email: _email.text.trim(),
          password: _password.text,
        );
      }
    } on FirebaseAuthException catch (error) {
      setState(() => _error = _authError(error.code));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resetPassword() async {
    final email = _email.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      setState(() => _error = 'Enter your email address first.');
      return;
    }
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Password reset email sent.')),
        );
      }
    } on FirebaseAuthException catch (error) {
      setState(() => _error = _authError(error.code));
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = _createAccount ? 'Create your account' : 'Welcome back';
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Card(
              color: _surface,
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Center(child: TravisMark(size: 68)),
                      const SizedBox(height: 18),
                      const Center(
                        child: Text(
                          'TRAVIS AI',
                          style: TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.5,
                          ),
                        ),
                      ),
                      const SizedBox(height: 5),
                      const Center(
                        child: Text(
                          'Powered by Ashlock AI',
                          style: TextStyle(color: Colors.white60, fontSize: 13),
                        ),
                      ),
                      const SizedBox(height: 26),
                      Text(title,
                          style: const TextStyle(
                              fontSize: 19, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _email,
                        keyboardType: TextInputType.emailAddress,
                        autofillHints: const [AutofillHints.email],
                        decoration: const InputDecoration(
                          labelText: 'Email',
                          prefixIcon: Icon(Icons.email_outlined),
                        ),
                        validator: (value) => value == null ||
                                !RegExp(r'^[^@]+@[^@]+\.[^@]+$')
                                    .hasMatch(value.trim())
                            ? 'Enter a valid email address.'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _password,
                        obscureText: true,
                        autofillHints: [
                          _createAccount
                              ? AutofillHints.newPassword
                              : AutofillHints.password,
                        ],
                        decoration: const InputDecoration(
                          labelText: 'Password',
                          prefixIcon: Icon(Icons.lock_outline),
                        ),
                        validator: (value) => value == null || value.length < 8
                            ? 'Use at least 8 characters.'
                            : null,
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 12),
                        Text(_error!,
                            style: const TextStyle(color: Colors.redAccent)),
                      ],
                      const SizedBox(height: 18),
                      FilledButton(
                        onPressed: _busy ? null : _submit,
                        child: _busy
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : Text(_createAccount ? 'Create account' : 'Sign in'),
                      ),
                      if (!_createAccount)
                        TextButton(
                          onPressed: _resetPassword,
                          child: const Text('Forgot password?'),
                        ),
                      TextButton(
                        onPressed: _busy
                            ? null
                            : () => setState(() {
                                  _createAccount = !_createAccount;
                                  _error = null;
                                }),
                        child: Text(
                          _createAccount
                              ? 'Already registered? Sign in'
                              : 'New to TRAVIS? Create an account',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

String _authError(String code) {
  return switch (code) {
    'email-already-in-use' => 'An account already uses this email.',
    'invalid-email' => 'Enter a valid email address.',
    'invalid-credential' || 'wrong-password' || 'user-not-found' =>
      'Email or password is incorrect.',
    'weak-password' => 'Choose a stronger password.',
    'too-many-requests' => 'Too many attempts. Try again later.',
    _ => 'Sign-in failed. Check your connection and try again.',
  };
}

enum AssistantMode { chat, engineer, cad, image }

class TravisMessage {
  const TravisMessage({
    required this.isUser,
    required this.text,
    this.imageUrl,
    this.artifactUrl,
    this.fileName,
    this.sources = const [],
  });

  final bool isUser;
  final String text;
  final String? imageUrl;
  final String? artifactUrl;
  final String? fileName;
  final List<Map<String, dynamic>> sources;
}

class ChatScreen extends StatefulWidget {
  const ChatScreen({required this.user, required this.adsReady, super.key});

  final User user;
  final bool adsReady;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> with WidgetsBindingObserver {
  static const _maxDailyImages = 4;
  static const _dailyFreeImages = 1;

  final _scaffoldKey = GlobalKey<ScaffoldState>();
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _rewardedAds = RewardedAds();
  late final TravisApi _api = TravisApi(widget.user);
  late final StoreBillingService _storeBilling = StoreBillingService(
    api: _api,
    onMessage: _showMessage,
    onEntitlementChanged: _loadUsage,
  );
  final List<TravisMessage> _messages = [];
  List<Map<String, dynamic>> _sessions = [];
  Map<String, dynamic>? _usage;
  Map<String, dynamic> _github = const {'connected': false};
  AssistantMode _mode = AssistantMode.chat;
  String? _sessionId;
  String? _githubRepository;
  String? _requestError;
  bool _busy = false;
  bool _loadingUsage = false;
  bool _waitingForReward = false;
  bool _webSearchEnabled = false;

  bool get _imageRewardLimitReached {
    final bonusImages = (_usage?['bonus_images'] as num?)?.toInt() ?? 0;
    return bonusImages >= _maxDailyImages - _dailyFreeImages;
  }

  bool get _nativeStoreBilling =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  String get _subscriptionButtonLabel {
    if (!_nativeStoreBilling) return 'Upgrade plan';
    final store = defaultTargetPlatform == TargetPlatform.android
        ? 'Google Play'
        : 'App Store';
    final price = _storeBilling.price;
    return 'Subscribe with $store${price == null ? '' : ' • $price'}';
  }

  String get _manageSubscriptionLabel {
    final provider = _usage?['billing_provider'] as String?;
    if (provider == 'stripe') return 'Manage web subscription';
    if (provider == 'google_play') return 'Manage in Google Play';
    if (provider == 'app_store') return 'Manage in App Store';
    return kIsWeb
        ? 'Manage subscription'
        : 'Manage in ${defaultTargetPlatform == TargetPlatform.android ? 'Google Play' : 'App Store'}';
  }

  Future<void> _initializeStoreBilling() async {
    await _storeBilling.initialize();
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (_nativeStoreBilling) unawaited(_initializeStoreBilling());
    _loadUsage();
    _loadSessions();
    _loadGithubStatus();
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    unawaited(_disposeBilling());
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _disposeBilling() async {
    await _storeBilling.dispose();
    _api.close();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _loadGithubStatus();
  }

  Future<void> _loadGithubStatus() async {
    try {
      final status = await _api.githubStatus();
      if (mounted) setState(() => _github = status);
    } catch (error) {
      if (mounted) setState(() => _requestError = error.toString());
    }
  }

  Future<void> _loadUsage() async {
    if (_loadingUsage) return;
    setState(() => _loadingUsage = true);
    try {
      final usage = await _api.getUsage();
      if (mounted) setState(() => _usage = usage);
    } catch (error) {
      if (mounted) setState(() => _requestError = error.toString());
    } finally {
      if (mounted) setState(() => _loadingUsage = false);
    }
  }

  Future<void> _loadSessions() async {
    try {
      final sessions = await _api.getSessions();
      if (mounted) setState(() => _sessions = sessions);
    } catch (error) {
      if (mounted) setState(() => _requestError = error.toString());
    }
  }

  Future<void> _openSession(String id) async {
    try {
      final records = await _api.getSession(id);
      if (!mounted) return;
      setState(() {
        _sessionId = id;
        _messages
          ..clear()
          ..addAll(records.map((record) => TravisMessage(
                isUser: record['role'] == 'user',
                text: record['content'] as String? ?? '',
              )));
      });
      _scaffoldKey.currentState?.closeDrawer();
      _scrollToBottom();
    } catch (error) {
      _showMessage(error.toString());
    }
  }

  void _newSession() {
    setState(() {
      _sessionId = null;
      _messages.clear();
      _requestError = null;
      _mode = AssistantMode.chat;
    });
    _scaffoldKey.currentState?.closeDrawer();
  }

  Future<void> _send() async {
    final prompt = _input.text.trim();
    if (prompt.isEmpty || _busy) return;
    _input.clear();
    setState(() {
      _busy = true;
      _requestError = null;
      _messages.add(TravisMessage(isUser: true, text: prompt));
    });
    _scrollToBottom();
    try {
      late TravisMessage reply;
      if (_mode == AssistantMode.chat || _mode == AssistantMode.engineer) {
        final result =
            await _api.sendMessage(
          prompt,
          mode: _mode == AssistantMode.engineer ? 'engineer' : 'chat',
          sessionId: _sessionId,
          webSearch: _webSearchEnabled,
          githubRepository: _githubRepository,
        );
        _sessionId = result['session_id'] as String? ?? _sessionId;
        final rawSources = result['sources'];
        reply = TravisMessage(
          isUser: false,
          text: result['reply'] as String? ?? 'The assistant returned no text.',
          sources: rawSources is List
              ? rawSources.whereType<Map<String, dynamic>>().toList()
              : const [],
        );
      } else if (_mode == AssistantMode.image) {
        final result = await _api.generateImage(prompt);
        reply = TravisMessage(
          isUser: false,
          text: 'Image generation complete.',
          imageUrl: result['image_url'] as String?,
        );
      } else {
        final result = await _api.generateCad(prompt);
        reply = TravisMessage(
          isUser: false,
          text: result['warning'] as String? ??
              'Review this generated geometry before use.',
          artifactUrl: result['artifact_url'] as String?,
          fileName: result['file_name'] as String?,
        );
      }
      if (mounted) {
        setState(() {
          _messages.add(reply);
        });
        if (_mode != AssistantMode.chat && _mode != AssistantMode.engineer) {
          _webSearchEnabled = false;
        }
        await _loadUsage();
        await _loadSessions();
      }
    } catch (error) {
      if (mounted) {
        setState(() => _requestError = error.toString());
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        _scrollToBottom();
      }
    }
  }

  Future<void> _watchAd(String kind) async {
    if (kind == 'image' && _imageRewardLimitReached) {
      _showMessage('Daily image limit reached (4 images).');
      return;
    }
    if (!widget.adsReady || _waitingForReward) {
      _showMessage('Rewarded ads are not configured for this build yet.');
      return;
    }
    setState(() {
      _waitingForReward = true;
      _requestError = null;
    });
    final previousCredits = kind == 'chat'
        ? (_usage?['bonus_chats'] as num?)?.toInt() ?? 0
        : (_usage?['bonus_images'] as num?)?.toInt() ?? 0;
    try {
      await _rewardedAds.show(kind: kind, userId: widget.user.uid);
      for (var attempt = 0; attempt < 8; attempt++) {
        await Future<void>.delayed(const Duration(seconds: 2));
        await _loadUsage();
        final credits = kind == 'chat'
            ? (_usage?['bonus_chats'] as num?)?.toInt() ?? 0
            : (_usage?['bonus_images'] as num?)?.toInt() ?? 0;
        if (credits > previousCredits) {
          _showMessage(kind == 'chat'
              ? '4 chat credits added.'
              : '1 image credit added.');
          return;
        }
      }
      _showMessage(
        'The ad closed. Google is verifying the reward; refresh your credits in a moment.',
      );
    } catch (error) {
      _showMessage(error.toString());
    } finally {
      if (mounted) setState(() => _waitingForReward = false);
    }
  }

  Future<void> _openBilling({required bool portal}) async {
    try {
      final result = portal ? await _api.billingPortal() : await _api.checkout();
      final value = portal ? result['portal_url'] : result['checkout_url'];
      if (value is! String || !await launchUrl(Uri.parse(value))) {
        throw const TravisApiException('Could not open the billing page.');
      }
    } catch (error) {
      _showMessage(error.toString());
    }
  }

  Future<void> _startSubscriptionPurchase() async {
    if (_nativeStoreBilling) {
      await _storeBilling.purchase();
    } else if (kIsWeb) {
      await _openBilling(portal: false);
    } else {
      _showMessage('Subscriptions are available in the Android, iOS, and web apps.');
    }
  }

  Future<void> _restoreStorePurchases() async {
    if (_nativeStoreBilling) {
      await _storeBilling.restorePurchases();
    }
  }

  Future<void> _manageSubscription() async {
    final provider = _usage?['billing_provider'] as String?;
    if (provider == 'stripe' || (provider == null && kIsWeb)) {
      await _openBilling(portal: true);
      return;
    }
    final store = provider ??
        (defaultTargetPlatform == TargetPlatform.android
            ? 'google_play'
            : 'app_store');
    final url = store == 'google_play'
        ? 'https://play.google.com/store/account/subscriptions'
            '?sku=${Uri.encodeQueryComponent(AppConfig.storeProductId)}'
            '&package=${Uri.encodeQueryComponent(AppConfig.androidPackageName)}'
        : 'https://apps.apple.com/account/subscriptions';
    if (!await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    )) {
      _showMessage('Could not open subscription settings in the app store.');
    }
  }

  Future<void> _connectGithub() async {
    try {
      final result = await _api.githubConnect();
      final value = result['installation_url'];
      final uri = value is String ? Uri.tryParse(value) : null;
      if (uri == null ||
          uri.scheme != 'https' ||
          uri.host != 'github.com' ||
          !await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        throw const TravisApiException('Could not open GitHub App installation.');
      }
    } catch (error) {
      _showMessage(error.toString());
    }
  }

  Future<void> _chooseGithubRepository() async {
    try {
      final repositories = await _api.githubRepositories();
      if (!mounted) return;
      if (repositories.isEmpty) {
        _showMessage('No repositories are selected for the TRAVIS GitHub App.');
        return;
      }
      final selected = await showModalBottomSheet<String>(
        context: context,
        backgroundColor: _surface,
        showDragHandle: true,
        builder: (context) => SafeArea(
          child: SizedBox(
            height: MediaQuery.sizeOf(context).height * 0.65,
            child: Column(
              children: [
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'Choose a repository',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    itemCount: repositories.length,
                    itemBuilder: (context, index) {
                      final repository =
                          repositories[index]['full_name'] as String?;
                      if (repository == null) return const SizedBox.shrink();
                      return ListTile(
                        leading: const Icon(Icons.code, color: _accent),
                        title: Text(repository),
                        subtitle: Text(
                          repositories[index]['private'] == true
                              ? 'Private • read-only access'
                              : 'Public • read-only access',
                        ),
                        onTap: () => Navigator.pop(context, repository),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      if (selected != null && mounted) {
        setState(() => _githubRepository = selected);
      }
    } catch (error) {
      _showMessage(error.toString());
    }
  }

  Future<void> _disconnectGithub() async {
    try {
      await _api.disconnectGithub();
      if (mounted) {
        setState(() {
          _github = const {'connected': false};
          _githubRepository = null;
        });
      }
    } catch (error) {
      _showMessage(error.toString());
    }
  }

  Future<void> _openUrl(String? value) async {
    if (value == null) return;
    final uri = Uri.tryParse(value);
    if (uri == null || !uri.hasScheme || !await launchUrl(uri)) {
      _showMessage('Could not open this file link.');
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: _scaffoldKey,
      drawer: _historyDrawer(),
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Chat history',
          onPressed: () => _scaffoldKey.currentState?.openDrawer(),
          icon: const Icon(Icons.menu),
        ),
        title: const Row(
          children: [
            TravisMark(size: 34),
            SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('TRAVIS AI',
                    style:
                        TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
                Text('Your technical co-pilot',
                    style: TextStyle(fontSize: 11, color: Colors.white60)),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Account and plan',
            icon: const Icon(Icons.account_circle_outlined),
            onPressed: _showAccountMenu,
          ),
        ],
      ),
      body: Column(
        children: [
          _usagePanel(),
          _modeSelector(),
          if (_mode == AssistantMode.chat || _mode == AssistantMode.engineer)
            _webSearchControl(),
          if (_mode == AssistantMode.chat || _mode == AssistantMode.engineer)
            _githubContextControl(),
          Expanded(child: _messageList()),
          _composer(),
        ],
      ),
    );
  }

  Widget _usagePanel() {
    final usage = _usage;
    final plan = usage?['plan'] as String?;
    final chatRemaining = usage?['chat_remaining'];
    final imageRemaining = usage?['image_remaining'];
    final isPro = plan == 'pro';
    final chatLabel = usage == null
        ? 'Usage unavailable'
        : isPro
            ? 'Pro • unlimited chats'
            : '$chatRemaining chats today';
    final imageLabel = usage == null
        ? 'Image credits unavailable'
        : isPro
            ? 'Pro • image generation'
            : '$imageRemaining image credits today';

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _accent.withOpacity(0.18)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(chatLabel,
                    style: const TextStyle(
                        fontWeight: FontWeight.w600, fontSize: 13)),
                const SizedBox(height: 3),
                Text(imageLabel,
                    style:
                        const TextStyle(color: Colors.white60, fontSize: 11)),
              ],
            ),
          ),
          if (!isPro) ...[
            if (widget.adsReady)
              TextButton.icon(
                onPressed:
                    _waitingForReward ? null : () => _watchAd('chat'),
                icon: _waitingForReward
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.play_circle_outline),
                label: const Text('+4 chats'),
              ),
            IconButton(
              tooltip: 'Refresh usage',
              onPressed: _loadUsage,
              icon: const Icon(Icons.refresh, size: 20),
            ),
          ],
        ],
      ),
    );
  }

  Widget _modeSelector() {
    return SizedBox(
      height: 54,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
        children: [
          _modeChip(AssistantMode.chat, 'Chat', Icons.chat_bubble_outline),
          _modeChip(
            AssistantMode.engineer,
            'Engineer',
            Icons.precision_manufacturing_outlined,
          ),
          _modeChip(AssistantMode.cad, 'CAD / STEP', Icons.view_in_ar_outlined),
          _modeChip(AssistantMode.image, 'Image', Icons.image_outlined),
        ],
      ),
    );
  }

  Widget _webSearchControl() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          Switch(
            value: _webSearchEnabled,
            onChanged: _busy
                ? null
                : (enabled) => setState(() => _webSearchEnabled = enabled),
          ),
          const SizedBox(width: 8),
          const Expanded(
            child: Text(
              'Search the web with DuckDuckGo',
              style: TextStyle(color: Colors.white70, fontSize: 12),
            ),
          ),
          const Tooltip(
            message:
                'Uses DuckDuckGo Instant Answers and related topics. It is not a full-web crawler.',
            child: Icon(Icons.info_outline, size: 17, color: Colors.white54),
          ),
        ],
      ),
    );
  }

  Widget _githubContextControl() {
    final connected = _github['connected'] == true;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          Icon(
            Icons.code,
            size: 18,
            color: connected ? _accent : Colors.white54,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _githubRepository ??
                  (connected ? 'GitHub connected' : 'GitHub not connected'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white70, fontSize: 12),
            ),
          ),
          TextButton(
            onPressed: !connected
                ? _connectGithub
                : _githubRepository == null
                    ? _chooseGithubRepository
                    : () => setState(() => _githubRepository = null),
            child: Text(!connected
                ? 'Connect'
                : _githubRepository == null
                    ? 'Choose repo'
                    : 'Clear'),
          ),
        ],
      ),
    );
  }

  Widget _modeChip(AssistantMode mode, String label, IconData icon) {
    final selected = _mode == mode;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        selected: selected,
        onSelected: _busy ? null : (_) => setState(() => _mode = mode),
        avatar: Icon(icon, size: 17, color: selected ? _background : _accent),
        label: Text(label),
        selectedColor: _accent,
        backgroundColor: _surface,
        labelStyle: TextStyle(
          color: selected ? _background : Colors.white,
          fontWeight: FontWeight.w600,
        ),
        side: BorderSide(
          color: selected ? _accent : Colors.white12,
        ),
      ),
    );
  }

  Widget _messageList() {
    if (_messages.isEmpty && !_busy) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const TravisMark(size: 62),
              const SizedBox(height: 18),
              const Text(
                'What would you like to work on?',
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                _mode == AssistantMode.cad
                    ? 'Describe a part to generate a CAD artifact.'
                    : _mode == AssistantMode.image
                        ? 'Describe an image to create.'
                        : _mode == AssistantMode.engineer
                            ? 'Ask for precise engineering, code, or math help.'
                            : 'Ask a question, plan a project, or explore an idea.',
                style: const TextStyle(color: Colors.white60),
                textAlign: TextAlign.center,
              ),
              if (_requestError != null) ...[
                const SizedBox(height: 12),
                Text(
                  _requestError!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.orangeAccent),
                ),
              ],
            ],
          ),
        ),
      );
    }
    return ListView.builder(
      controller: _scroll,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      itemCount: _messages.length + (_busy ? 1 : 0),
      itemBuilder: (context, index) {
        if (_busy && index == _messages.length) {
          return const Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: EdgeInsets.all(12),
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          );
        }
        return _messageBubble(_messages[index]);
      },
    );
  }

  Widget _messageBubble(TravisMessage message) {
    return Align(
      alignment:
          message.isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 620),
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: message.isUser ? const Color(0xFF12364A) : _surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: message.isUser ? Colors.transparent : Colors.white10,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!message.isUser)
              const Padding(
                padding: EdgeInsets.only(bottom: 7),
                child: Text(
                  'TRAVIS',
                  style: TextStyle(
                      color: _accent,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8),
                ),
              ),
            Text(message.text, style: const TextStyle(height: 1.45)),
            if (message.imageUrl != null) ...[
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.network(
                  message.imageUrl!,
                  loadingBuilder: (context, child, progress) => progress == null
                      ? child
                      : const SizedBox(
                          height: 180,
                          child: Center(child: CircularProgressIndicator()),
                        ),
                  errorBuilder: (_, __, ___) => const Text(
                    'Could not load the generated image.',
                    style: TextStyle(color: Colors.orangeAccent),
                  ),
                ),
              ),
            ],
            if (message.artifactUrl != null) ...[
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () => _openUrl(message.artifactUrl),
                icon: const Icon(Icons.download_outlined),
                label: Text(message.fileName ?? 'Open CAD file'),
              ),
              const Text(
                'Review dimensions and geometry before manufacturing.',
                style: TextStyle(color: Colors.orangeAccent, fontSize: 11),
              ),
            ],
            if (message.sources.isNotEmpty) ...[
              const SizedBox(height: 12),
              const Text(
                'Sources',
                style: TextStyle(
                    color: _accent,
                    fontSize: 11,
                    fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              for (final source in message.sources)
                TextButton(
                  style: TextButton.styleFrom(
                    alignment: Alignment.centerLeft,
                    padding: const EdgeInsets.symmetric(vertical: 4),
                  ),
                  onPressed: () => _openUrl(source['url'] as String?),
                  child: Text(
                    '${source['title'] ?? source['url']}\n${source['snippet'] ?? ''}',
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.left,
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _composer() {
    final hint = switch (_mode) {
      AssistantMode.chat => 'Message TRAVIS...',
      AssistantMode.engineer => 'Describe the engineering task...',
      AssistantMode.cad => 'Describe a part to create as STEP...',
      AssistantMode.image => 'Describe the image to generate...',
    };
    final remaining = _mode == AssistantMode.image
        ? (_usage?['image_remaining'] as num?)?.toInt()
        : (_usage?['chat_remaining'] as num?)?.toInt();
    final rewardAction = remaining == 0;
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
        decoration: const BoxDecoration(
          color: _surface,
          border: Border(top: BorderSide(color: Colors.white10)),
        ),
        child: Column(
          children: [
            if (_requestError != null && _messages.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        _requestError!,
                        style: const TextStyle(
                            color: Colors.orangeAccent, fontSize: 12),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Dismiss',
                      onPressed: () => setState(() => _requestError = null),
                      icon: const Icon(Icons.close, size: 16),
                    ),
                  ],
                ),
              ),
            if (rewardAction &&
                _mode == AssistantMode.image &&
                _imageRewardLimitReached)
              const Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    'Daily image limit reached (4 images).',
                    style: TextStyle(color: Colors.white60, fontSize: 12),
                  ),
                ),
              ),
            if (rewardAction &&
                widget.adsReady &&
                !(_mode == AssistantMode.image && _imageRewardLimitReached))
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: _waitingForReward
                      ? null
                      : () => _watchAd(
                            _mode == AssistantMode.image ? 'image' : 'chat',
                          ),
                  icon: const Icon(Icons.play_circle_outline, size: 18),
                  label: Text(_mode == AssistantMode.image
                      ? 'Watch an ad for 1 image'
                      : 'Watch an ad for 4 chats'),
                ),
              ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: TextField(
                    controller: _input,
                    minLines: 1,
                    maxLines: 5,
                    textCapitalization: TextCapitalization.sentences,
                    onSubmitted: (_) => _send(),
                    decoration: InputDecoration(
                      hintText: hint,
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 12),
                    ),
                  ),
                ),
                const SizedBox(width: 9),
                IconButton.filled(
                  tooltip: 'Send',
                  onPressed: _busy ? null : _send,
                  icon: const Icon(Icons.arrow_upward),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _historyDrawer() {
    return Drawer(
      backgroundColor: _background,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(
              padding: EdgeInsets.all(20),
              child: Row(
                children: [
                  TravisMark(size: 38),
                  SizedBox(width: 12),
                  Text('TRAVIS AI',
                      style:
                          TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: FilledButton.icon(
                onPressed: _newSession,
                icon: const Icon(Icons.add),
                label: const Text('New conversation'),
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 22, 16, 8),
              child: Text('RECENT',
                  style: TextStyle(
                      color: Colors.white54,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1)),
            ),
            Expanded(
              child: _sessions.isEmpty
                  ? const Center(
                      child: Text('Your saved chats appear here.',
                          style: TextStyle(color: Colors.white54)),
                    )
                  : ListView.builder(
                      itemCount: _sessions.length,
                      itemBuilder: (context, index) {
                        final item = _sessions[index];
                        final id = item['session_id'] as String?;
                        if (id == null) return const SizedBox.shrink();
                        final title =
                            item['last_message'] as String? ?? 'Conversation';
                        return ListTile(
                          leading: const Icon(Icons.chat_outlined, size: 19),
                          title: Text(title,
                              maxLines: 1, overflow: TextOverflow.ellipsis),
                          onTap: () => _openSession(id),
                        );
                      },
                    ),
            ),
            const Divider(color: Colors.white12),
            ListTile(
              leading: const Icon(Icons.logout),
              title: const Text('Sign out'),
              onTap: () => FirebaseAuth.instance.signOut(),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showAccountMenu() async {
    final isPro = _usage?['plan'] == 'pro';
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: _surface,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(widget.user.email ?? 'TRAVIS account',
                  style: const TextStyle(
                      fontSize: 17, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(isPro ? 'Pro plan' : 'Free plan',
                  style: const TextStyle(color: Colors.white60)),
              const SizedBox(height: 12),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.person_outline, color: _accent),
                title: const Text('Assistant profile'),
                subtitle: const Text('Name and how TRAVIS addresses you'),
                onTap: () {
                  Navigator.pop(context);
                  _editProfile();
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.code, color: _accent),
                title: const Text('GitHub'),
                subtitle: Text(
                  _github['connected'] == true
                      ? 'Connected as ${_github['account_login']} • read-only'
                      : 'Connect selected repositories • read-only',
                ),
                trailing: _github['connected'] == true
                    ? TextButton(
                        onPressed: () {
                          Navigator.pop(context);
                          _disconnectGithub();
                        },
                        child: const Text('Disconnect'),
                      )
                    : null,
                onTap: _github['connected'] == true
                    ? () {
                        Navigator.pop(context);
                        _chooseGithubRepository();
                      }
                    : () {
                        Navigator.pop(context);
                        _connectGithub();
                      },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.privacy_tip_outlined, color: _accent),
                title: const Text('Privacy settings'),
                subtitle: const Text('Model-improvement consent and account data'),
                onTap: () {
                  Navigator.pop(context);
                  _showPrivacyControls();
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.description_outlined, color: _accent),
                title: const Text('Terms and Privacy Policy'),
                onTap: () => _showLegalDocumentPicker(context),
              ),
              const SizedBox(height: 16),
              if (!isPro)
                FilledButton.icon(
                  onPressed: () {
                    Navigator.pop(context);
                    _startSubscriptionPurchase();
                  },
                  icon: const Icon(Icons.workspace_premium_outlined),
                  label: Text(_subscriptionButtonLabel),
                ),
              if (isPro)
                OutlinedButton.icon(
                  onPressed: () {
                    Navigator.pop(context);
                    _manageSubscription();
                  },
                  icon: const Icon(Icons.manage_accounts_outlined),
                  label: Text(_manageSubscriptionLabel),
                ),
              if (_nativeStoreBilling)
                TextButton.icon(
                  onPressed: () {
                    Navigator.pop(context);
                    _restoreStorePurchases();
                  },
                  icon: const Icon(Icons.restore),
                  label: const Text('Restore store purchases'),
                ),
              TextButton(
                onPressed: () {
                  Navigator.pop(context);
                  FirebaseAuth.instance.signOut();
                },
                child: const Text('Sign out'),
              ),
              TextButton(
                onPressed: () => _confirmDeleteAccount(),
                style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
                child: const Text('Delete account and data'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showPrivacyControls() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: _surface,
      showDragHandle: true,
      builder: (context) => PrivacyControls(api: _api),
    );
  }

  void _showLegalDocumentPicker(BuildContext context) {
    Navigator.pop(context);
    showModalBottomSheet<void>(
      context: this.context,
      backgroundColor: _surface,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: const Text('Terms of Service'),
              onTap: () {
                Navigator.pop(sheetContext);
                _showLegalDocument(
                  this.context,
                  'Terms of Service',
                  termsOfService,
                );
              },
            ),
            ListTile(
              title: const Text('Privacy Policy'),
              onTap: () {
                Navigator.pop(sheetContext);
                _showLegalDocument(
                  this.context,
                  'Privacy Policy',
                  privacyPolicy,
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDeleteAccount() async {
    final provider = _usage?['billing_provider'];
    final storeSubscriptionActive = _usage?['plan'] == 'pro' &&
        (provider == 'google_play' || provider == 'app_store');
    var acknowledgeStoreBilling = false;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Delete your account?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'This permanently deletes your TRAVIS profile, chats, credits, and linked account data. This cannot be undone.',
              ),
              if (storeSubscriptionActive) ...[
                const SizedBox(height: 12),
                const Text(
                  'Deleting your TRAVIS account does not cancel or refund a store subscription. Check or cancel it in store settings.',
                  style: TextStyle(color: Colors.orangeAccent),
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: acknowledgeStoreBilling,
                  onChanged: (value) => setDialogState(
                    () => acknowledgeStoreBilling = value ?? false,
                  ),
                  title: const Text(
                    'I understand my store subscription is separate',
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: storeSubscriptionActive && !acknowledgeStoreBilling
                  ? null
                  : () => Navigator.pop(context, true),
              style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
              child: const Text('Delete account'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true) return;
    try {
      await _api.deleteAccount();
      await FirebaseAuth.instance.signOut();
    } catch (error) {
      _showMessage(error.toString());
    }
  }

  Future<void> _editProfile() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _surface,
      showDragHandle: true,
      builder: (context) => ProfileEditor(api: _api),
    );
  }
}

class PrivacyControls extends StatefulWidget {
  const PrivacyControls({required this.api, super.key});

  final TravisApi api;

  @override
  State<PrivacyControls> createState() => _PrivacyControlsState();
}

class _PrivacyControlsState extends State<PrivacyControls> {
  bool _loading = true;
  bool _saving = false;
  bool _isMinor = false;
  bool _trainingOptIn = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final status = await widget.api.getLegalStatus();
      if (mounted) {
        setState(() {
          _isMinor = status['is_minor'] == true;
          _trainingOptIn = status['training_opt_in'] == true;
        });
      }
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _update(bool enabled) async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.api.setTrainingConsent(enabled);
      if (mounted) setState(() => _trainingOptIn = enabled);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Privacy settings',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            if (_loading)
              const Center(child: CircularProgressIndicator())
            else ...[
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _trainingOptIn,
                onChanged: _saving || _isMinor ? null : _update,
                title: const Text('Optional model improvement'),
                subtitle: Text(
                  _isMinor
                      ? 'Unavailable for accounts under 18.'
                      : 'Off by default. This MVP records your choice but has no active training pipeline.',
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Turning this off withdraws your permission for future eligible use. It does not change chat history or remove data already held by service providers.',
                style: TextStyle(color: Colors.white60, fontSize: 12, height: 1.4),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!, style: const TextStyle(color: Colors.orangeAccent)),
            ],
          ],
        ),
      ),
    );
  }
}

class ProfileEditor extends StatefulWidget {
  const ProfileEditor({required this.api, super.key});

  final TravisApi api;

  @override
  State<ProfileEditor> createState() => _ProfileEditorState();
}

class _ProfileEditorState extends State<ProfileEditor> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _gender = TextEditingController();
  final _customAddress = TextEditingController();
  String _preferredAddress = 'name';
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    _gender.dispose();
    _customAddress.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final profile = await widget.api.getProfile();
      if (!mounted) return;
      _name.text = profile['display_name'] as String? ?? '';
      _gender.text = profile['gender'] as String? ?? '';
      _customAddress.text = profile['custom_address'] as String? ?? '';
      final address = profile['preferred_address'] as String? ?? 'name';
      setState(() {
        _preferredAddress = {
          'sir',
          'maam',
          'chief',
          'name',
          'none',
          'custom',
        }.contains(address)
            ? address
            : 'name';
        _loading = false;
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = error.toString();
        });
      }
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.api.saveProfile({
        'display_name': _name.text.trim(),
        'gender': _gender.text.trim(),
        'preferred_address': _preferredAddress,
        'custom_address': _customAddress.text.trim(),
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Assistant profile saved.')),
        );
        Navigator.pop(context);
      }
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          8,
          20,
          MediaQuery.viewInsetsOf(context).bottom + 24,
        ),
        child: _loading
            ? const SizedBox(
                height: 250,
                child: Center(child: CircularProgressIndicator()),
              )
            : Form(
                key: _formKey,
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'Assistant profile',
                        style: TextStyle(
                            fontSize: 20, fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Choose what TRAVIS knows and how it addresses you. Gender is optional; the title is never guessed.',
                        style: TextStyle(color: Colors.white60, height: 1.4),
                      ),
                      const SizedBox(height: 18),
                      TextFormField(
                        controller: _name,
                        maxLength: 80,
                        decoration: const InputDecoration(
                          labelText: 'Name',
                          hintText: 'What should TRAVIS call you?',
                        ),
                      ),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<String>(
                        value: _preferredAddress,
                        decoration: const InputDecoration(
                          labelText: 'Preferred form of address',
                        ),
                        items: const [
                          DropdownMenuItem(value: 'name', child: Text('Use my name')),
                          DropdownMenuItem(value: 'sir', child: Text('Sir')),
                          DropdownMenuItem(value: 'maam', child: Text('Ma’am')),
                          DropdownMenuItem(value: 'chief', child: Text('Chief')),
                          DropdownMenuItem(value: 'none', child: Text('No title')),
                          DropdownMenuItem(value: 'custom', child: Text('Custom')),
                        ],
                        onChanged: _saving
                            ? null
                            : (value) {
                                if (value != null) {
                                  setState(() => _preferredAddress = value);
                                }
                              },
                      ),
                      if (_preferredAddress == 'custom') ...[
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _customAddress,
                          maxLength: 32,
                          decoration: const InputDecoration(
                            labelText: 'Custom form of address',
                          ),
                          validator: (value) => _preferredAddress == 'custom' &&
                                  (value == null || value.trim().isEmpty)
                              ? 'Enter the form of address you prefer.'
                              : null,
                        ),
                      ],
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _gender,
                        maxLength: 64,
                        decoration: const InputDecoration(
                          labelText: 'Gender (optional)',
                          hintText: 'Self-describe or leave blank',
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'This profile is stored with your account and sent to TRAVIS with your AI requests. Leave gender blank if you do not want to share it.',
                        style: TextStyle(color: Colors.white54, fontSize: 12),
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 12),
                        Text(_error!,
                            style: const TextStyle(color: Colors.orangeAccent)),
                      ],
                      const SizedBox(height: 18),
                      FilledButton(
                        onPressed: _saving ? null : _save,
                        child: _saving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Text('Save profile'),
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}

class TravisMark extends StatelessWidget {
  const TravisMark({required this.size, super.key});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _TravisMarkPainter()),
    );
  }
}

class _TravisMarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.shortestSide * 0.46;
    final points = List.generate(6, (index) {
      final angle = (index * 60 - 30) * 3.141592653589793 / 180;
      return Offset(
        center.dx + radius * math.cos(angle),
        center.dy + radius * math.sin(angle),
      );
    });
    final shape = Path()..moveTo(points.first.dx, points.first.dy);
    for (final point in points.skip(1)) {
      shape.lineTo(point.dx, point.dy);
    }
    shape.close();
    final fill = Paint()
      ..shader = const LinearGradient(
        colors: [_accent, Color(0xFF087CA7)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ).createShader(Offset.zero & size);
    canvas.drawPath(shape, fill);
    final letter = TextPainter(
      text: TextSpan(
        text: 'T',
        style: TextStyle(
          color: _background,
          fontSize: size.shortestSide * 0.53,
          fontWeight: FontWeight.w900,
          height: 1,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    letter.paint(
      canvas,
      Offset(center.dx - letter.width / 2, center.dy - letter.height / 2),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
