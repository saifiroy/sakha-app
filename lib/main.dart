import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'firebase_options.dart';
import 'package:share_plus/share_plus.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  runApp(const SakhaApp());
}

const sakhaGreen = Color(0xFF145746);
const sakhaDark = Color(0xFF103D33);
const sakhaRed = Color(0xFFD94343);
const sakhaCream = Color(0xFFFFFAF2);
const sakhaMuted = Color(0xFF65736D);
const sakhaLine = Color(0xFFE8E5DC);
const sakhaFounderName = 'Zaid Roy';
const sakhaFounderEmail = 'zaidsaifixyz@gmail.com';

// Android-only direct SMS/call bridge. The app requests permissions after a clear
// user opt-in; the native result means an action was submitted/launched, not delivered.
const MethodChannel _deviceCommunication = MethodChannel('com.zaidroy.sakha/communication');
const String _liveViewerBaseUrl = 'https://sakha-171fe.web.app/live.html?token=';

bool get _isAndroidDevice => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

String _newLiveShareToken() {
  final random = Random.secure();
  return List.generate(64, (_) => random.nextInt(16).toRadixString(16)).join();
}

String _liveShareLinkForToken(String token) => '$_liveViewerBaseUrl$token';

Future<Map<String, bool>> _requestDeviceCommunicationPermissions({
  bool sms = false,
  bool call = false,
}) async {
  if (!_isAndroidDevice) return {'sms': false, 'call': false};
  final result = await _deviceCommunication.invokeMapMethod<String, dynamic>(
        'requestCommunicationPermissions',
        {'sms': sms, 'call': call},
      ) ??
      <String, dynamic>{};
  return {'sms': result['sms'] == true, 'call': result['call'] == true};
}

Future<bool> _sendDeviceSms(String phone, String message) async {
  if (!_isAndroidDevice) return false;
  final cleanPhone = phone.replaceAll(RegExp(r'[^0-9+*#]'), '');
  if (cleanPhone.isEmpty) throw PlatformException(code: 'invalid_number', message: 'Contact phone number is empty.');
  return await _deviceCommunication.invokeMethod<bool>(
        'sendSms',
        {'phone': cleanPhone, 'message': message},
      ) ??
      false;
}

Future<bool> _placeDeviceCall(String phone) async {
  if (!_isAndroidDevice) return false;
  final cleanPhone = phone.replaceAll(RegExp(r'[^0-9+*#]'), '');
  if (cleanPhone.isEmpty) throw PlatformException(code: 'invalid_number', message: 'Contact phone number is empty.');
  return await _deviceCommunication.invokeMethod<bool>(
        'placeCall',
        {'phone': cleanPhone},
      ) ??
      false;
}

class SakhaApp extends StatelessWidget {
  const SakhaApp({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = ColorScheme.fromSeed(
      seedColor: sakhaGreen,
      brightness: Brightness.light,
      surface: Colors.white,
    );
    return MaterialApp(
      title: 'Sakha',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: scheme,
        scaffoldBackgroundColor: sakhaCream,
        fontFamily: 'Roboto',
        appBarTheme: const AppBarTheme(
          backgroundColor: sakhaCream,
          foregroundColor: sakhaDark,
          centerTitle: false,
          elevation: 0,
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: sakhaGreen,
            foregroundColor: Colors.white,
            minimumSize: const Size(48, 52),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            foregroundColor: sakhaGreen,
            side: const BorderSide(color: sakhaLine),
            minimumSize: const Size(48, 48),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
            textStyle: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 0,
          margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: sakhaLine),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFFF8F7F2),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: sakhaLine),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: sakhaLine),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: sakhaGreen, width: 1.5),
          ),
        ),
      ),
      home: const AuthGate(),
    );
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const _LoadingScreen(message: 'Checking your Sakha account…');
        }
        if (snapshot.hasError) {
          return _ProblemScreen(
            title: 'Could not check your account',
            details: 'Please check your internet connection and try again. ${snapshot.error}',
            onRetry: () => Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const AuthGate())),
          );
        }
        final user = snapshot.data;
        return user == null ? const GoogleLoginPage() : ProfileGate(user: user);
      },
    );
  }
}

class GoogleLoginPage extends StatefulWidget {
  const GoogleLoginPage({super.key});

  @override
  State<GoogleLoginPage> createState() => _GoogleLoginPageState();
}

class _GoogleLoginPageState extends State<GoogleLoginPage> {
  bool _busy = false;
  String? _error;
  static Future<void>? _googleInitialization;

  Future<void> _signIn() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (kIsWeb) {
        await FirebaseAuth.instance.signInWithPopup(GoogleAuthProvider());
      } else {
        _googleInitialization ??= GoogleSignIn.instance.initialize();
        await _googleInitialization!;
        final googleUser = await GoogleSignIn.instance.authenticate();
        final googleAuth = googleUser.authentication;
        final credential = GoogleAuthProvider.credential(
          idToken: googleAuth.idToken,
        );
        await FirebaseAuth.instance.signInWithCredential(credential);
      }
    } on FirebaseAuthException catch (e) {
      setState(() => _error = e.message ?? 'Google sign-in did not complete.');
    } catch (e) {
      setState(() => _error = 'Sign-in did not complete. Check Firebase Google sign-in settings and try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: sakhaCream,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 20),
                  Container(
                    width: 80,
                    height: 80,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: sakhaGreen,
                      borderRadius: BorderRadius.circular(26),
                    ),
                    child: const Icon(Icons.spa_rounded, color: Colors.white, size: 44),
                  ),
                  const SizedBox(height: 22),
                  const Text(
                    'Welcome to Sakha',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 30, fontWeight: FontWeight.w900, color: sakhaDark),
                  ),
                  const SizedBox(height: 9),
                  const Text(
                    'Sign in to create your account and set up your safety profile.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: sakhaMuted, height: 1.45),
                  ),
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    onPressed: _busy ? null : _signIn,
                    icon: _busy
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Icon(Icons.login_rounded),
                    label: Text(_busy ? 'Connecting…' : 'Continue with Google'),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(_error!, style: const TextStyle(color: sakhaRed), textAlign: TextAlign.center),
                  ],
                  const SizedBox(height: 18),
                  const InfoNote(
                    text: 'Your Google account verifies your sign-in. Sakha will ask separately for the profile details you choose to provide. Do not use this prototype as your only source of emergency help.',
                  ),
                  const SizedBox(height: 16),
                  Center(
                    child: TextButton(
                      onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TermsPrivacyPage())),
                      child: const Text('Read Terms & Privacy notice'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class ProfileGate extends StatelessWidget {
  const ProfileGate({super.key, required this.user});
  final User user;

  @override
  Widget build(BuildContext context) {
    final profile = FirebaseFirestore.instance.collection('users').doc(user.uid);
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: profile.snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const _LoadingScreen(message: 'Loading your profile…');
        }
        if (snapshot.hasError) {
          return _ProblemScreen(
            title: 'Your profile database is not ready',
            details: 'Open Firebase Console, create a Cloud Firestore database, and apply the included firestore.rules file. Then try again. Details: ${snapshot.error}',
            onRetry: () => Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const AuthGate())),
          );
        }
        final data = snapshot.data?.data();
        final name = (data?['fullName'] ?? '').toString().trim();
        if (name.isEmpty) {
          return ProfileSetupPage(user: user, initialData: data);
        }
        return const SakhaShell();
      },
    );
  }
}

class ProfileSetupPage extends StatefulWidget {
  const ProfileSetupPage({
    super.key,
    required this.user,
    this.initialData,
    this.isEditing = false,
  });

  final User user;
  final Map<String, dynamic>? initialData;
  final bool isEditing;

  @override
  State<ProfileSetupPage> createState() => _ProfileSetupPageState();
}

class _ProfileSetupPageState extends State<ProfileSetupPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _phone;
  late final TextEditingController _address;
  bool _acceptedTerms = false;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final data = widget.initialData ?? <String, dynamic>{};
    _name = TextEditingController(text: (data['fullName'] ?? widget.user.displayName ?? '').toString());
    _phone = TextEditingController(text: (data['phoneNumber'] ?? '').toString());
    _address = TextEditingController(text: (data['homeAddress'] ?? '').toString());
    _acceptedTerms = widget.isEditing || data['termsAccepted'] == true;
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _address.dispose();
    super.dispose();
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;
    if (!_acceptedTerms) {
      setState(() => _error = 'Please review and accept the Terms & Privacy notice to continue.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final doc = FirebaseFirestore.instance.collection('users').doc(widget.user.uid);
      final previous = await doc.get();
      final payload = <String, dynamic>{
        'uid': widget.user.uid,
        'fullName': _name.text.trim(),
        'email': widget.user.email,
        'phoneNumber': _phone.text.trim(),
        'homeAddress': _address.text.trim(),
        'photoUrl': widget.user.photoURL,
        'termsAccepted': true,
        'termsVersion': 'draft-2026-10-24',
        'termsAcceptedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      };
      if (!previous.exists) payload['createdAt'] = FieldValue.serverTimestamp();
      await doc.set(payload, SetOptions(merge: true));
      await widget.user.updateDisplayName(_name.text.trim());
      if (!mounted) return;
      if (widget.isEditing) {
        Navigator.of(context).pop();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profile saved. Opening Sakha…')),
        );
      }
    } on FirebaseException catch (e) {
      setState(() => _error = 'Could not save profile. Check Firestore setup and rules. ${e.message ?? e.code}');
    } catch (_) {
      setState(() => _error = 'Could not save the profile. Please try again.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.isEditing ? 'Your account' : 'Set up your profile')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const PageHeading(
              eyebrow: 'SAKHA ACCOUNT',
              title: 'Your safety profile',
              subtitle: 'Add only the details you are comfortable storing. Your home address is optional.',
            ),
            const SizedBox(height: 20),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 26,
                      backgroundImage: widget.user.photoURL == null ? null : NetworkImage(widget.user.photoURL!),
                      child: widget.user.photoURL == null ? const Icon(Icons.person_outline) : null,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(widget.user.email ?? 'Google account', style: const TextStyle(fontWeight: FontWeight.w800)),
                        const SizedBox(height: 4),
                        Text('Sakha ID: ${widget.user.uid}', style: const TextStyle(fontSize: 11, color: sakhaMuted)),
                      ]),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Form(
              key: _formKey,
              child: Column(
                children: [
                  TextFormField(
                    controller: _name,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(labelText: 'Full name *', prefixIcon: Icon(Icons.person_outline)),
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter your name.' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _phone,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(labelText: 'Phone number (optional)', prefixIcon: Icon(Icons.phone_outlined)),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _address,
                    minLines: 1,
                    maxLines: 3,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(labelText: 'Home address (optional)', prefixIcon: Icon(Icons.home_outlined)),
                  ),
                  const SizedBox(height: 14),
                  CheckboxListTile(
                    value: _acceptedTerms,
                    onChanged: (value) => setState(() => _acceptedTerms = value ?? false),
                    controlAffinity: ListTileControlAffinity.leading,
                    contentPadding: EdgeInsets.zero,
                    title: const Text('I have read and accept the Terms & Privacy notice.', style: TextStyle(fontSize: 13)),
                    subtitle: TextButton(
                      style: TextButton.styleFrom(alignment: Alignment.centerLeft, padding: EdgeInsets.zero),
                      onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TermsPrivacyPage())),
                      child: const Text('Read notice'),
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 8),
                    Text(_error!, style: const TextStyle(color: sakhaRed)),
                  ],
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _saving ? null : _saveProfile,
                      icon: _saving ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.save_outlined),
                      label: Text(_saving ? 'Saving…' : 'Save profile'),
                    ),
                  ),
                  if (!widget.isEditing) ...[
                    const SizedBox(height: 8),
                    TextButton.icon(
                      onPressed: _saving ? null : () async {
                        await FirebaseAuth.instance.signOut();
                      },
                      icon: const Icon(Icons.logout),
                      label: const Text('Sign out'),
                    ),
                  ],
                  const SizedBox(height: 12),
                  const InfoNote(text: 'This is a prototype. Profile registration does not activate real emergency calls, automatic SMS, background escalation, or direct police dispatch.'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class AccountPage extends StatelessWidget {
  const AccountPage({super.key});

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return const GoogleLoginPage();
    final ref = FirebaseFirestore.instance.collection('users').doc(user.uid);
    return Scaffold(
      appBar: AppBar(title: const Text('Your account')),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: ref.snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: sakhaGreen));
          }
          final data = snapshot.data?.data() ?? <String, dynamic>{};
          return ListView(padding: const EdgeInsets.all(20), children: [
            ListTile(leading: const Icon(Icons.person_outline, color: sakhaGreen), title: Text((data['fullName'] ?? user.displayName ?? 'Sakha user').toString()), subtitle: Text(user.email ?? 'No email')),
            ListTile(leading: const Icon(Icons.phone_outlined, color: sakhaGreen), title: const Text('Phone number'), subtitle: Text((data['phoneNumber'] ?? 'Not added').toString())),
            ListTile(leading: const Icon(Icons.home_outlined, color: sakhaGreen), title: const Text('Home address'), subtitle: Text((data['homeAddress'] ?? 'Not added').toString())),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ProfileSetupPage(user: user, initialData: data, isEditing: true))),
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Edit profile'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () async {
                await FirebaseAuth.instance.signOut();
                if (!kIsWeb) {
                  try {
                    await GoogleSignIn.instance.signOut();
                  } catch (_) {}
                }
              },
              icon: const Icon(Icons.logout),
              label: const Text('Sign out'),
            ),
            const SizedBox(height: 12),
            const InfoNote(text: 'You can leave your home address blank. Only add details that are useful for your needs.'),
          ]);
        },
      ),
    );
  }
}

class TermsPrivacyPage extends StatelessWidget {
  const TermsPrivacyPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Terms & Privacy notice')),
        body: ListView(padding: const EdgeInsets.all(20), children: const [
          Text('SAKHA — TEST VERSION TERMS', style: TextStyle(fontSize: 21, fontWeight: FontWeight.w900, color: sakhaDark)),
          SizedBox(height: 8),
          Text('Draft for testing only — this notice is not legal advice and must be reviewed for the intended jurisdictions before public release.'),
          SizedBox(height: 18),
          Text('What this app is', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
          SizedBox(height: 6),
          Text('Sakha is an early-stage safety-support prototype. It is not an emergency-response provider and does not guarantee that an alert, call, location update, video session, or message will be delivered. Do not delay contacting local emergency services when you need urgent help.'),
          SizedBox(height: 16),
          Text('Account information', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
          SizedBox(height: 6),
          Text('Signing in uses Google and Firebase Authentication. If you complete the profile, the app stores your name, account email, optional phone number, optional home address, and the time you updated the profile in Firebase Cloud Firestore. Trusted contacts are stored locally on this device. If you explicitly start a live-sharing journey or automatic SOS, Sakha stores location updates in Firestore and creates a random live-link; anyone who receives or is forwarded that link may view the location while active. Links expire within 12 hours and are closed when tracking ends. SMS/call costs may apply.'),
          SizedBox(height: 16),
          Text('Location and permissions', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
          SizedBox(height: 6),
          Text('Location, camera, microphone, phone, and notification permissions must be requested clearly when needed. Denying permission may disable the related feature. Do not enter information you do not wish to store.'),
          SizedBox(height: 16),
          Text('Prototype limits', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
          SizedBox(height: 6),
          Text('Wake-word voice activation, confirmed SMS delivery, guaranteed call connection, escalation after force-stop, incident recording, and police dispatch are not implemented. Direct SMS/call attempts run only when you explicitly choose automatic mode; Android, SIM service, carrier, permissions, or background restrictions can block them. This app must not be the only safety plan.'),
          SizedBox(height: 16),
          Text('Data access and deletion', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
          SizedBox(height: 6),
          Text('Only signed-in users should be allowed to read or change their own profile under the supplied Firestore rules. You can sign out from the account screen. Before public release, publish a verified contact for privacy requests and define retention and deletion procedures.'),
          SizedBox(height: 16),
          Text('Before public release', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
          SizedBox(height: 6),
          Text('This draft must be reviewed and completed with the developer’s legal entity/contact information, jurisdictions, data processors, retention periods, and user rights before publication. Acceptance of this draft does not make the app legally compliant by itself.'),
        ]),
      );
}

class _LoadingScreen extends StatelessWidget {
  const _LoadingScreen({required this.message});
  final String message;
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: sakhaCream,
    body: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
      const CircularProgressIndicator(color: sakhaGreen),
      const SizedBox(height: 16),
      Text(message, style: const TextStyle(color: sakhaMuted)),
    ])),
  );
}

class _ProblemScreen extends StatelessWidget {
  const _ProblemScreen({required this.title, required this.details, required this.onRetry});
  final String title;
  final String details;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: sakhaCream,
    body: Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [
      const Icon(Icons.cloud_off_outlined, size: 44, color: sakhaGreen),
      const SizedBox(height: 14),
      Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: sakhaDark), textAlign: TextAlign.center),
      const SizedBox(height: 8),
      Text(details, style: const TextStyle(color: sakhaMuted), textAlign: TextAlign.center),
      const SizedBox(height: 18),
      FilledButton(onPressed: onRetry, child: const Text('Try again')),
    ]))),
  );
}

class SafetyContact {
  SafetyContact({required this.name, required this.phone});
  final String name;
  final String phone;

  Map<String, String> toJson() => {'name': name, 'phone': phone};

  factory SafetyContact.fromJson(Map<String, dynamic> json) => SafetyContact(
        name: (json['name'] ?? '').toString(),
        phone: (json['phone'] ?? '').toString(),
      );
}

class SakhaShell extends StatefulWidget {
  const SakhaShell({super.key});

  @override
  State<SakhaShell> createState() => _SakhaShellState();
}

class _SakhaShellState extends State<SakhaShell> {
  int _tab = 0;
  bool _travelProtection = false;
  List<SafetyContact> _contacts = [];
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _loadSavedData();
  }

  Future<void> _loadSavedData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('sakha_contacts_v1');
      final savedProtection = prefs.getBool('sakha_protection_v1') ?? false;
      final parsed = <SafetyContact>[];
      if (raw != null) {
        final list = jsonDecode(raw) as List<dynamic>;
        for (final item in list) {
          if (item is Map) {
            parsed.add(SafetyContact.fromJson(Map<String, dynamic>.from(item)));
          }
        }
      }
      if (!mounted) return;
      setState(() {
        _contacts = parsed;
        _travelProtection = savedProtection;
        _loaded = true;
      });
    } catch (_) {
      if (mounted) setState(() => _loaded = true);
    }
  }

  Future<void> _saveContacts() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'sakha_contacts_v1',
      jsonEncode(_contacts.map((contact) => contact.toJson()).toList()),
    );
  }

  Future<void> _setProtection(bool value) async {
    setState(() => _travelProtection = value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('sakha_protection_v1', value);
  }

  Future<void> _addContact() async {
    final result = await showDialog<SafetyContact>(
      context: context,
      builder: (_) => const AddContactDialog(),
    );
    if (result == null) return;
    setState(() => _contacts.add(result));
    await _saveContacts();
  }

  Future<void> _deleteContact(int index) async {
    final contact = _contacts[index];
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove trusted contact?'),
        content: Text('Remove ${contact.name} from your trusted contacts?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Keep')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Remove')),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _contacts.removeAt(index));
    await _saveContacts();
  }

  Future<void> _startSos() async {
    // Explicitly separate harmless demo mode from actions that can send real SMS
    // and place a real call. Never test automatic mode with an unsuspecting contact.
    final mode = await showDialog<int>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.sos_rounded, size: 34, color: sakhaRed),
        title: const Text('Start Sakha SOS?'),
        content: const Text(
          'Choose a mode. Manual demo does not send alerts. Automatic mode attempts to SMS every trusted contact and place a call to the first contact if the countdown reaches zero. Carrier charges may apply, and delivery/call connection cannot be guaranteed. Use only with contacts who agreed to test.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, 0), child: const Text('Cancel')),
          OutlinedButton(onPressed: () => Navigator.pop(dialogContext, 1), child: const Text('Manual demo')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, 2), child: const Text('Enable auto SMS + call')),
        ],
      ),
    );
    if (!mounted || mode == null || mode == 0) return;

    var smsPermissionGranted = false;
    var callPermissionGranted = false;
    if (mode == 2) {
      if (_contacts.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Add at least one trusted contact before enabling automatic SOS actions.')),
        );
        return;
      }
      try {
        final permissions = await _requestDeviceCommunicationPermissions(sms: true, call: true);
        smsPermissionGranted = permissions['sms'] == true;
        callPermissionGranted = permissions['call'] == true;
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Android could not request SMS/call permission. SOS will open, but automatic actions may not be available.')),
        );
      }
      if (!mounted) return;
      if (!smsPermissionGranted || !callPermissionGranted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Permissions: SMS ${smsPermissionGranted ? 'allowed' : 'not granted'}; call ${callPermissionGranted ? 'allowed' : 'not granted'}. Only granted actions can run at timeout.')),
        );
      }
    }

    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => SosFlowPage(
        contacts: List<SafetyContact>.from(_contacts),
        automaticActions: mode == 2,
        smsPermissionGranted: smsPermissionGranted,
        callPermissionGranted: callPermissionGranted,
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      HomePage(
        protection: _travelProtection,
        contacts: _contacts,
        onProtectionChanged: _setProtection,
        onStartSos: _startSos,
        onOpenJourney: () => setState(() => _tab = 1),
        onOpenContacts: () => setState(() => _tab = 2),
      ),
      JourneyPage(contacts: _contacts),
      ContactsPage(
        contacts: _contacts,
        onAdd: _addContact,
        onDelete: _deleteContact,
      ),
      SettingsPage(
        protection: _travelProtection,
        onProtectionChanged: _setProtection,
        onAccount: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AccountPage())),
      ),
    ];

    return Scaffold(
      body: SafeArea(
        child: _loaded
            ? IndexedStack(index: _tab, children: pages)
            : const Center(child: CircularProgressIndicator(color: sakhaGreen)),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        backgroundColor: Colors.white,
        indicatorColor: const Color(0xFFDCEFE3),
        onDestinationSelected: (index) => setState(() => _tab = index),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.route_outlined), selectedIcon: Icon(Icons.route), label: 'Journey'),
          NavigationDestination(icon: Icon(Icons.groups_outlined), selectedIcon: Icon(Icons.groups), label: 'Contacts'),
          NavigationDestination(icon: Icon(Icons.settings_outlined), selectedIcon: Icon(Icons.settings), label: 'Settings'),
        ],
      ),
    );
  }
}

class HomePage extends StatelessWidget {
  const HomePage({
    super.key,
    required this.protection,
    required this.contacts,
    required this.onProtectionChanged,
    required this.onStartSos,
    required this.onOpenJourney,
    required this.onOpenContacts,
  });

  final bool protection;
  final List<SafetyContact> contacts;
  final ValueChanged<bool> onProtectionChanged;
  final VoidCallback onStartSos;
  final VoidCallback onOpenJourney;
  final VoidCallback onOpenContacts;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      children: [
        Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(color: sakhaGreen, borderRadius: BorderRadius.circular(16)),
              child: const Icon(Icons.spa_rounded, color: Colors.white, size: 28),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('SAKHA', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, letterSpacing: 1.3, color: sakhaDark)),
                Text('Your trusted companion', style: TextStyle(color: sakhaMuted, fontSize: 12)),
              ]),
            ),
            IconButton(
              tooltip: 'Settings',
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AboutSakhaPage())),
              icon: const Icon(Icons.info_outline_rounded, color: sakhaGreen),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Container(
          decoration: BoxDecoration(
            color: protection ? const Color(0xFFE7F5E9) : const Color(0xFFF1F1E9),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: protection ? const Color(0xFFB6DDBF) : sakhaLine),
          ),
          child: SwitchListTile.adaptive(
            value: protection,
            activeColor: sakhaGreen,
            secondary: Icon(protection ? Icons.shield_rounded : Icons.shield_outlined, color: sakhaGreen, size: 28),
            title: Text(protection ? 'Travel Protection is ON' : 'Travel Protection is OFF', style: const TextStyle(fontWeight: FontWeight.w800)),
            subtitle: const Text('UI demo only · wake-word listening is not connected', style: TextStyle(fontSize: 11)),
            onChanged: onProtectionChanged,
          ),
        ),
        const SizedBox(height: 26),
        Center(
          child: GestureDetector(
            onTap: onStartSos,
            child: Container(
              width: 216,
              height: 216,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: sakhaRed,
                border: Border.all(color: Colors.white, width: 5),
                boxShadow: [
                  BoxShadow(color: sakhaRed.withValues(alpha: 0.18), blurRadius: 0, spreadRadius: 13),
                  BoxShadow(color: sakhaRed.withValues(alpha: 0.10), blurRadius: 0, spreadRadius: 25),
                ],
              ),
              child: const Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(Icons.sos_rounded, color: Colors.white, size: 54),
                SizedBox(height: 1),
                Text('SOS', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 38, color: Colors.white, letterSpacing: 2)),
                SizedBox(height: 5),
                Text('Start SOS response', style: TextStyle(fontWeight: FontWeight.w600, color: Colors.white, fontSize: 13)),
              ]),
            ),
          ),
        ),
        const SizedBox(height: 34),
        Row(children: [
          Expanded(child: Text('Your safety tools', style: Theme.of(context).textTheme.titleLarge?.copyWith(color: sakhaDark, fontWeight: FontWeight.w800))),
          Text('${contacts.length} trusted', style: const TextStyle(color: sakhaMuted, fontSize: 12)),
        ]),
        const SizedBox(height: 12),
        ActionTile(
          icon: Icons.directions_car_filled_outlined,
          title: 'Start a safe journey',
          subtitle: 'Share your destination and check-in plan',
          onTap: onOpenJourney,
        ),
        const SizedBox(height: 10),
        ActionTile(
          icon: Icons.groups_rounded,
          title: 'Trusted contacts',
          subtitle: contacts.isEmpty ? 'Add someone you trust' : 'Manage your safety circle',
          onTap: onOpenContacts,
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: const Color(0xFFFFF0E8), borderRadius: BorderRadius.circular(16)),
          child: const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.info_outline, color: Color(0xFF9C4A2A)),
            SizedBox(width: 10),
            Expanded(child: Text('Automatic SMS/call attempts require SOS opt-in and permissions. Delivery, call connection, and background execution are not guaranteed. Wake-word voice activation and private video calling are not implemented.', style: TextStyle(color: Color(0xFF7E412B), height: 1.35, fontSize: 12))),
          ]),
        ),
      ],
    );
  }
}

class ActionTile extends StatelessWidget {
  const ActionTile({super.key, required this.icon, required this.title, required this.subtitle, required this.onTap});
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 15),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), border: Border.all(color: sakhaLine)),
          child: Row(children: [
            Container(width: 44, height: 44, decoration: BoxDecoration(color: const Color(0xFFEAF3EC), borderRadius: BorderRadius.circular(13)), child: Icon(icon, color: sakhaGreen, size: 24)),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: const TextStyle(color: sakhaDark, fontWeight: FontWeight.w800)), const SizedBox(height: 3), Text(subtitle, style: const TextStyle(color: sakhaMuted, fontSize: 12))])),
            const Icon(Icons.chevron_right_rounded, color: sakhaMuted),
          ]),
        ),
      ),
    );
  }
}

class ContactsPage extends StatelessWidget {
  const ContactsPage({super.key, required this.contacts, required this.onAdd, required this.onDelete});
  final List<SafetyContact> contacts;
  final VoidCallback onAdd;
  final ValueChanged<int> onDelete;

  @override
  Widget build(BuildContext context) {
    return ListView(padding: const EdgeInsets.fromLTRB(20, 20, 20, 24), children: [
      const PageHeading(eyebrow: 'YOUR SAFETY CIRCLE', title: 'Trusted contacts', subtitle: 'Choose people you can rely on. Keep their details current.'),
      const SizedBox(height: 18),
      FilledButton.icon(onPressed: onAdd, icon: const Icon(Icons.person_add_alt_1), label: const Text('Add trusted contact')),
      const SizedBox(height: 14),
      if (contacts.isEmpty)
        const EmptyCard(icon: Icons.groups_outlined, title: 'No contacts added yet', subtitle: 'Add at least one trusted person. This prototype saves contacts on this device only.'),
      ...List.generate(contacts.length, (index) {
        final contact = contacts[index];
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Card(child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            leading: CircleAvatar(backgroundColor: const Color(0xFFE1F0E6), foregroundColor: sakhaGreen, child: Text(contact.name.isNotEmpty ? contact.name[0].toUpperCase() : '?', style: const TextStyle(fontWeight: FontWeight.w800))),
            title: Text(contact.name, style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(contact.phone),
            trailing: IconButton(tooltip: 'Remove contact', onPressed: () => onDelete(index), icon: const Icon(Icons.delete_outline_rounded, color: sakhaRed)),
          )),
        );
      }),
      const SizedBox(height: 10),
      const InfoNote(text: 'Contact data is stored locally on this device in this starter project. It is not synced to another phone, and it does not automatically notify contacts.'),
    ]);
  }
}

class AddContactDialog extends StatefulWidget {
  const AddContactDialog({super.key});

  @override
  State<AddContactDialog> createState() => _AddContactDialogState();
}

class _AddContactDialogState extends State<AddContactDialog> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Add trusted contact'),
        content: Form(
          key: _formKey,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextFormField(controller: _name, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Name'), validator: (value) => (value == null || value.trim().isEmpty) ? 'Enter a name' : null),
            const SizedBox(height: 12),
            TextFormField(controller: _phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Phone number', hintText: '+91…'), validator: (value) {
              final digits = (value ?? '').replaceAll(RegExp(r'\D'), '');
              return digits.length < 7 ? 'Enter a valid phone number' : null;
            }),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(onPressed: () {
            if (!_formKey.currentState!.validate()) return;
            Navigator.pop(context, SafetyContact(name: _name.text.trim(), phone: _phone.text.trim()));
          }, child: const Text('Save contact')),
        ],
      );
}

class _SakhaPlace {
  const _SakhaPlace({required this.name, required this.displayName, required this.point});
  final String name;
  final String displayName;
  final LatLng point;
}

class JourneyPage extends StatefulWidget {
  const JourneyPage({super.key, required this.contacts});
  final List<SafetyContact> contacts;

  @override
  State<JourneyPage> createState() => _JourneyPageState();
}

class _JourneyPageState extends State<JourneyPage> with WidgetsBindingObserver {
  final TextEditingController _destination = TextEditingController();
  final MapController _mapController = MapController();
  final Distance _distance = const Distance();
  List<_SakhaPlace> _places = [];
  _SakhaPlace? _selectedDestination;
  Position? _position;
  List<LatLng> _routePoints = [];
  double? _routeDistanceMeters;
  double? _routeDurationSeconds;
  double? _remainingMeters;
  bool _searching = false;
  bool _starting = false;
  bool _journeyActive = false;
  bool _sharing = true;
  bool _privacyAccepted = false;
  bool _mapReady = false;
  bool _routeLoading = false;
  String _status = 'No active journey';
  String? _error;
  DocumentReference<Map<String, dynamic>>? _journeyRef;
  DocumentReference<Map<String, dynamic>>? _liveShareRef;
  String? _liveShareUrl;
  bool _journeySmsPermissionGranted = false;
  StreamSubscription<Position>? _positionSub;
  DateTime? _lastGeocodeRequest;
  DateTime? _lastRouteRequest;
  DateTime? _lastFirestoreWrite;
  int _arrivalSamples = 0;

  static const LatLng _neutralMapCenter = LatLng(20.5937, 78.9629);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _positionSub?.cancel();
    _destination.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!mounted || !_journeyActive) return;
    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      setState(() => _status = 'Journey active · Android shows a location notification; background updates still depend on device settings.');
    } else if (state == AppLifecycleState.resumed) {
      setState(() => _status = 'Journey active · receiving location updates');
    }
  }

  Future<void> _searchDestinations() async {
    final query = _destination.text.trim();
    if (!_privacyAccepted) {
      _showInfo('Please read and accept the routing-service disclosure before searching.');
      return;
    }
    if (query.length < 3) {
      _showInfo('Enter at least three characters for the destination.');
      return;
    }
    if (_searching) return;
    setState(() { _searching = true; _error = null; _places = []; _selectedDestination = null; });
    try {
      // Nominatim public endpoint: explicit, user-initiated searches only.
      final now = DateTime.now();
      if (_lastGeocodeRequest != null) {
        final elapsed = now.difference(_lastGeocodeRequest!);
        if (elapsed < const Duration(seconds: 1)) {
          await Future<void>.delayed(const Duration(seconds: 1) - elapsed);
        }
      }
      _lastGeocodeRequest = DateTime.now();
      final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
        'q': query,
        'format': 'jsonv2',
        'limit': '6',
        'addressdetails': '0',
      });
      final response = await http.get(uri, headers: const {
        'User-Agent': 'SakhaSafety/1.0 (zaidsaifixyz@gmail.com)',
        'Accept-Language': 'en',
      }).timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) throw Exception('Destination search service returned ${response.statusCode}.');
      final decoded = jsonDecode(response.body);
      if (decoded is! List) throw Exception('Unexpected destination-search response.');
      final results = <_SakhaPlace>[];
      for (final item in decoded) {
        if (item is! Map) continue;
        final lat = double.tryParse('${item['lat'] ?? ''}');
        final lon = double.tryParse('${item['lon'] ?? ''}');
        final display = '${item['display_name'] ?? ''}'.trim();
        if (lat == null || lon == null || display.isEmpty) continue;
        results.add(_SakhaPlace(
          name: display.split(',').first,
          displayName: display,
          point: LatLng(lat, lon),
        ));
      }
      if (!mounted) return;
      setState(() {
        _places = results;
        _searching = false;
        if (results.isEmpty) _error = 'No destinations found. Try a fuller place name or nearby landmark.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() { _searching = false; _error = 'Could not search destinations. Check internet and try again. $e'; });
    }
  }

  void _selectDestination(_SakhaPlace place) {
    setState(() {
      _selectedDestination = place;
      _destination.text = place.name;
      _places = [];
      _error = null;
    });
    final current = _position;
    if (current != null) _loadRoute(LatLng(current.latitude, current.longitude), place.point);
    if (_mapReady) _mapController.move(place.point, 13.5);
  }

  Future<Position?> _getCurrentPosition() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      _showInfo('Turn on Location services on your phone to start journey tracking.');
      return null;
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
    if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
      _showInfo('Location permission is required for a journey. You can enable it in Android Settings.');
      return null;
    }
    if (permission == LocationPermission.unableToDetermine) {
      _showInfo('Location permission could not be determined. Please check Android Settings.');
      return null;
    }
    // SAKHA_ROUTE_SHARING_PATCH_V1
    // Do not repeatedly force users into Settings only because location is "While using".
    // Start the journey while the app is visible; Android may still restrict background updates
    // depending on OS version, battery settings, and location permissions.
    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 20)),
      );
    } catch (e) {
      _showInfo('Could not get a GPS fix. Check location permission and try again. $e');
      return null;
    }
  }

  LocationSettings _trackingSettings() {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return AndroidSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 10,
        intervalDuration: Duration(seconds: 10),
        foregroundNotificationConfig: ForegroundNotificationConfig(
          notificationTitle: 'Sakha journey tracking is active',
          notificationText: 'Your location is being updated for your active journey. Open Sakha to stop tracking.',
          enableWakeLock: true,
          setOngoing: true,
        ),
      );
    }
    return const LocationSettings(accuracy: LocationAccuracy.high, distanceFilter: 10);
  }

  Future<bool> _loadRoute(LatLng origin, LatLng destination, {bool refresh = false}) async {
    if (!_privacyAccepted) return false;
    if (_routeLoading && !refresh) return false;
    if (mounted) setState(() => _routeLoading = true);
    try {
      // Public OSRM demo endpoint is for prototypes, not a production SLA.
      final path = '/route/v1/driving/${origin.longitude},${origin.latitude};${destination.longitude},${destination.latitude}';
      final uri = Uri.https('router.project-osrm.org', path, {
        'overview': 'full',
        'geometries': 'geojson',
        'steps': 'false',
      });
      final response = await http.get(uri, headers: const {'User-Agent': 'SakhaSafety/1.0 (zaidsaifixyz@gmail.com)'}).timeout(const Duration(seconds: 20));
      if (response.statusCode != 200) throw Exception('Route service returned ${response.statusCode}.');
      final decoded = jsonDecode(response.body);
      if (decoded is! Map || decoded['code'] != 'Ok' || decoded['routes'] is! List || (decoded['routes'] as List).isEmpty) {
        throw Exception('No driving route was returned.');
      }
      final route = (decoded['routes'] as List).first as Map;
      final geometry = route['geometry'] as Map?;
      final rawCoordinates = geometry?['coordinates'];
      if (rawCoordinates is! List) throw Exception('Route geometry is missing.');
      final points = <LatLng>[];
      for (final coordinate in rawCoordinates) {
        if (coordinate is List && coordinate.length >= 2) {
          final lon = (coordinate[0] as num).toDouble();
          final lat = (coordinate[1] as num).toDouble();
          points.add(LatLng(lat, lon));
        }
      }
      if (points.length < 2) throw Exception('The route contained too few points.');
      if (!mounted) return false;
      setState(() {
        _routePoints = points;
        _routeDistanceMeters = (route['distance'] as num?)?.toDouble();
        _routeDurationSeconds = (route['duration'] as num?)?.toDouble();
        _remainingMeters = _routeDistanceMeters;
        _routeLoading = false;
        _error = null;
      });
      if (_mapReady) {
        try { _mapController.move(origin, 14); } catch (_) {}
      }
      final ref = _journeyRef;
      if (ref != null) {
        await ref.update({
          'routeDistanceMeters': _routeDistanceMeters,
          'routeDurationSeconds': _routeDurationSeconds,
          'routeUpdatedAt': FieldValue.serverTimestamp(),
        });
      }
      return true;
    } catch (e) {
      if (mounted) setState(() { _routeLoading = false; _error = 'Route estimate unavailable. Location tracking can still continue, but navigation estimates are not available. $e'; });
      return false;
    }
  }

  double _remainingDistanceFromRoute(LatLng current) {
    if (_routePoints.length < 2) {
      final destination = _selectedDestination;
      if (destination == null) return 0;
      return Geolocator.distanceBetween(current.latitude, current.longitude, destination.point.latitude, destination.point.longitude);
    }
    var nearestIndex = 0;
    var nearestDistance = double.infinity;
    for (var i = 0; i < _routePoints.length; i++) {
      final point = _routePoints[i];
      final metres = Geolocator.distanceBetween(current.latitude, current.longitude, point.latitude, point.longitude);
      if (metres < nearestDistance) { nearestDistance = metres; nearestIndex = i; }
    }
    var remaining = nearestDistance;
    for (var i = nearestIndex; i < _routePoints.length - 1; i++) {
      remaining += _distance.as(LengthUnit.Meter, _routePoints[i], _routePoints[i + 1]);
    }
    return remaining;
  }

  List<Map<String, double>> _shareableRoutePoints() {
    const maxPoints = 80;
    if (_routePoints.isEmpty) return <Map<String, double>>[];
    final stride = (_routePoints.length / maxPoints).ceil();
    final result = <Map<String, double>>[];
    for (var i = 0; i < _routePoints.length; i += stride) {
      final point = _routePoints[i];
      result.add({'lat': point.latitude, 'lng': point.longitude});
    }
    final last = _routePoints.last;
    if (result.isEmpty || result.last['lat'] != last.latitude || result.last['lng'] != last.longitude) {
      result.add({'lat': last.latitude, 'lng': last.longitude});
    }
    return result;
  }
  Future<void> _startJourney() async {
    final destination = _selectedDestination;
    if (destination == null) {
      _showInfo('Search for a destination and select one of the matching places first.');
      return;
    }
    if (!_privacyAccepted) {
      _showInfo('Please accept the location and routing disclosure before starting.');
      return;
    }
    if (_starting || _journeyActive) return;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      _showInfo('Sign in to Sakha before saving a journey.');
      return;
    }

    var shareWithFirstContact = _sharing && widget.contacts.isNotEmpty;
    var smsPermissionGranted = false;
    if (shareWithFirstContact) {
      final consent = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Share live journey with trusted contact?'),
          content: const Text(
            'Sakha will text your first trusted contact a link to your live location. Anyone the link is forwarded to may view it until it expires (12 hours) or the journey ends. SMS charges may apply. Only share with someone you trust.',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Start privately')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Share and start')),
          ],
        ),
      );
      shareWithFirstContact = consent == true;
    }
    if (shareWithFirstContact) {
      try {
        final permissions = await _requestDeviceCommunicationPermissions(sms: true, call: false);
        smsPermissionGranted = permissions['sms'] == true;
      } catch (_) {
        smsPermissionGranted = false;
      }
      if (!smsPermissionGranted) {
        _showInfo('SMS permission was not granted. The journey can still run privately, but the contact will not be messaged automatically.');
        shareWithFirstContact = false;
      }
    }
    if (!mounted) return;
    setState(() { _starting = true; _error = null; });
    final position = await _getCurrentPosition();
    if (position == null || !mounted) {
      if (mounted) setState(() => _starting = false);
      return;
    }
    final origin = LatLng(position.latitude, position.longitude);
    await _loadRoute(origin, destination.point, refresh: true);
    if (!mounted) return;
    try {
      final ref = FirebaseFirestore.instance.collection('users').doc(user.uid).collection('journeys').doc();
      await ref.set({
        'journeyId': ref.id,
        'ownerUid': user.uid,
        'destinationName': destination.name,
        'destinationDisplayName': destination.displayName,
        'destinationLatitude': destination.point.latitude,
        'destinationLongitude': destination.point.longitude,
        'originLatitude': position.latitude,
        'originLongitude': position.longitude,
        'currentLocation': GeoPoint(position.latitude, position.longitude),
        'locationAccuracyMeters': position.accuracy,
        'routeDistanceMeters': _routeDistanceMeters,
        'routeDurationSeconds': _routeDurationSeconds,
        'status': 'active',
        'trackingMode': 'foreground_service_requested',
        'startedAt': FieldValue.serverTimestamp(),
        'lastLocationAt': FieldValue.serverTimestamp(),
        'lastLocationCapturedAt': DateTime.now().toUtc().toIso8601String(),
        'active': true,
      });

      DocumentReference<Map<String, dynamic>>? liveRef;
      String? liveUrl;
      if (shareWithFirstContact) {
        try {
          final token = _newLiveShareToken();
          final expiry = DateTime.now().toUtc().add(const Duration(hours: 12));
          liveRef = FirebaseFirestore.instance.collection('liveShares').doc(token);
          await liveRef.set({
            'ownerUid': user.uid,
            'active': true,
            'lat': position.latitude,
            'lng': position.longitude,
            'accuracyMeters': position.accuracy,
            'destinationName': destination.displayName,
            'destinationLatitude': destination.point.latitude,
            'destinationLongitude': destination.point.longitude,
            'routePoints': _shareableRoutePoints(),
            'routeDistanceMeters': _routeDistanceMeters,
            'routeDurationSeconds': _routeDurationSeconds,
            'remainingDistanceMeters': _remainingMeters ?? _routeDistanceMeters,
            'remainingDurationSeconds': _estimatedRemainingDurationSeconds,
            'updatedAt': FieldValue.serverTimestamp(),
            'startedAt': FieldValue.serverTimestamp(),
            'expiresAt': Timestamp.fromDate(expiry),
          });
          liveUrl = _liveShareLinkForToken(token);
        } catch (e) {
          _showInfo('Journey can run, but a live share link could not be created. Check Firestore rules and Hosting setup.');
          liveRef = null;
          liveUrl = null;
          shareWithFirstContact = false;
        }
      }

      _journeyRef = ref;
      _liveShareRef = liveRef;
      _liveShareUrl = liveUrl;
      _journeySmsPermissionGranted = smsPermissionGranted && shareWithFirstContact && liveUrl != null;
      setState(() {
        _position = position;
        _journeyActive = true;
        _starting = false;
        _status = liveUrl != null
            ? 'Journey active · live location is updating for the shared link.'
            : 'Journey active · GPS updates are being saved to your Sakha account.';
        _lastFirestoreWrite = DateTime.now();
        _lastRouteRequest = DateTime.now();
        _arrivalSamples = 0;
      });
      _positionSub?.cancel();
      _positionSub = Geolocator.getPositionStream(locationSettings: _trackingSettings()).listen(
        (newPosition) { _onPositionUpdate(newPosition); },
        onError: (Object error) {
          if (mounted) setState(() => _status = 'Location stream error. Check location permission and battery settings.');
        },
      );
      if (_mapReady) {
        try { _mapController.move(origin, 15); } catch (_) {}
      }
      if (_journeySmsPermissionGranted && liveUrl != null) {
        await _shareStartMessage(position, destination, liveUrl);
      }
      if (mounted) {
        _showInfo(liveUrl != null
            ? 'Journey started. An SMS request was submitted for the first contact; carrier delivery is not confirmed. Live link expires in 12 hours or when tracking ends.'
            : 'Journey started with private GPS tracking. No trusted contact was automatically notified.');
      }
    } catch (e) {
      if (mounted) setState(() { _starting = false; _error = 'Could not save the journey. Check Firestore rules and internet access. $e'; });
    }
  }

  Future<void> _shareStartMessage(Position position, _SakhaPlace destination, String liveUrl) async {
    final first = widget.contacts.first;
    final message = 'SAKHA: Journey started to ${destination.name}. Live location (expires in up to 12 hours): $liveUrl';
    try {
      final submitted = await _sendDeviceSms(first.phone, message);
      if (mounted) {
        _showInfo(submitted
            ? 'SMS submitted to Android for ${first.name}. Network delivery is not confirmed.'
            : 'Android did not accept the SMS request. No delivery is confirmed.');
      }
    } catch (e) {
      // Safe fallback: let user send the message in the messaging app if direct
      // SMS isn't available on the device or its permission was revoked.
      try {
        final uri = Uri(scheme: 'sms', path: first.phone, queryParameters: {'body': message});
        final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
        if (mounted) _showInfo(opened
            ? 'Messaging app opened for ${first.name}. You still need to press Send.'
            : 'Could not send or open the SMS app. Error: $e');
      } catch (_) {
        if (mounted) _showInfo('SMS could not be started. Check permissions and SIM service.');
      }
    }
  }

  Future<void> _onPositionUpdate(Position position) async {
    if (!mounted || !_journeyActive) return;
    final point = LatLng(position.latitude, position.longitude);
    final destination = _selectedDestination;
    if (destination == null) return;
    final directDistance = Geolocator.distanceBetween(point.latitude, point.longitude, destination.point.latitude, destination.point.longitude);
    final remaining = _remainingDistanceFromRoute(point);
    setState(() {
      _position = position;
      _remainingMeters = _routePoints.length >= 2 ? remaining : directDistance;
      _status = 'Journey active · GPS accuracy about ${position.accuracy.round()} m';
      if (directDistance <= 100 && position.accuracy <= 40) {
        _arrivalSamples++;
      } else {
        _arrivalSamples = 0;
      }
    });
    final ref = _journeyRef;
    final now = DateTime.now();
    if (ref != null && (_lastFirestoreWrite == null || now.difference(_lastFirestoreWrite!) >= const Duration(seconds: 15))) {
      _lastFirestoreWrite = now;
      try {
        await ref.update({
          'currentLocation': GeoPoint(position.latitude, position.longitude),
          'locationAccuracyMeters': position.accuracy,
          'remainingDistanceMeters': _remainingMeters,
          'lastLocationAt': FieldValue.serverTimestamp(),
          'lastLocationCapturedAt': now.toUtc().toIso8601String(),
        });
      } catch (_) {
        if (mounted) setState(() => _status = 'Location is available on this phone, but the latest Firestore update failed.');
      }
      final liveRef = _liveShareRef;
      if (liveRef != null) {
        try {
          await liveRef.update({
            'lat': position.latitude,
            'lng': position.longitude,
            'accuracyMeters': position.accuracy,
            'remainingDistanceMeters': _remainingMeters,
            'remainingDurationSeconds': _estimatedRemainingDurationSeconds,
            'routePoints': _shareableRoutePoints(),
            'routeDistanceMeters': _routeDistanceMeters,
            'routeDurationSeconds': _routeDurationSeconds,
            'destinationName': destination.displayName,
            'destinationLatitude': destination.point.latitude,
            'destinationLongitude': destination.point.longitude,
            'updatedAt': FieldValue.serverTimestamp(),
            'active': true,
          });
        } catch (_) {
          if (mounted) setState(() => _status = 'Location is updating on this phone, but the shared live link could not be updated.');
        }
      }
    }
    if (now.difference(_lastRouteRequest ?? DateTime.fromMillisecondsSinceEpoch(0)) >= const Duration(seconds: 60)) {
      _lastRouteRequest = now;
      await _loadRoute(point, destination.point, refresh: true);
    }
    if (_arrivalSamples >= 3 && _journeyActive) {
      await _finishJourney(arrived: true);
    }
  }

  Future<void> _copyLiveShareLink() async {
    final link = _liveShareUrl;
    if (link == null || link.isEmpty) return;
    try {
      await Clipboard.setData(ClipboardData(text: link));
      if (!mounted) return;
      _showInfo('Live-location link copied. Anyone with this link can view the location while sharing is active.');
    } catch (_) {
      if (mounted) _showInfo('Could not copy the live-location link.');
    }
  }

  Future<void> _shareLiveShareLink() async {
    final link = _liveShareUrl;
    if (link == null || link.isEmpty) return;
    try {
      final result = await SharePlus.instance.share(
        ShareParams(
          title: 'Sakha live location',
          text: 'My Sakha live location is available while the journey is active: $link',
        ),
      );
      if (!mounted) return;
      if (result.status == ShareResultStatus.dismissed) {
        _showInfo('Sharing was cancelled. The link was not sent.');
      } else {
        _showInfo('The sharing menu was used. This does not confirm that the contact received or opened the link.');
      }
    } catch (_) {
      if (mounted) _showInfo('Could not open the sharing menu. You can copy the link and send it manually.');
    }
  }
  Future<void> _finishJourney({bool arrived = false}) async {
    if (!_journeyActive && _journeyRef == null) return;
    await _positionSub?.cancel();
    _positionSub = null;
    final ref = _journeyRef;
    if (ref != null) {
      try {
        await ref.update({
          'status': arrived ? 'arrived' : 'stopped_by_user',
          'active': false,
          'endedAt': FieldValue.serverTimestamp(),
          'endReason': arrived ? 'gps_arrival_radius' : 'user_stopped',
        });
      } catch (_) {}
    }
    final liveRef = _liveShareRef;
    if (liveRef != null) {
      try {
        await liveRef.update({
          'active': false,
          'lat': FieldValue.delete(),
          'lng': FieldValue.delete(),
          'accuracyMeters': FieldValue.delete(),
          'remainingDistanceMeters': FieldValue.delete(),
          'endedAt': FieldValue.serverTimestamp(),
        });
      } catch (_) {}
    }
    if (_journeySmsPermissionGranted && widget.contacts.isNotEmpty) {
      final first = widget.contacts.first;
      final destination = _selectedDestination?.name ?? 'the destination';
      final message = arrived
          ? 'SAKHA: Arrival detected at $destination. Live tracking has stopped and the live link is closed.'
          : 'SAKHA: Journey tracking was stopped before arrival. Live location sharing has ended.';
      try {
        await _sendDeviceSms(first.phone, message);
      } catch (_) {
        // Don't block stopping GPS if arrival/status SMS is unavailable.
      }
    }
    if (!mounted) return;
    setState(() {
      _journeyActive = false;
      _status = arrived ? 'Destination reached · tracking stopped' : 'Journey stopped by you';
      _arrivalSamples = 0;
      _liveShareRef = null;
      _journeySmsPermissionGranted = false;
    });
    _showInfo(arrived
        ? 'You appear to have reached the destination (within about 100 metres on three accurate GPS fixes). Journey tracking stopped. An arrival SMS was attempted if live sharing was enabled; delivery is not confirmed.'
        : 'Journey tracking stopped and the live link was closed.');
  }

  double? get _estimatedRemainingDurationSeconds {
    final totalDistance = _routeDistanceMeters;
    final totalDuration = _routeDurationSeconds;
    final remainingDistance = _remainingMeters;
    if (totalDistance != null && totalDistance > 0 && totalDuration != null && remainingDistance != null) {
      final ratio = (remainingDistance / totalDistance).clamp(0.0, 1.5).toDouble();
      return totalDuration * ratio;
    }
    return totalDuration;
  }
  String _formatDistance(double? meters) {
    if (meters == null) return 'Calculating…';
    if (meters >= 1000) return '${(meters / 1000).toStringAsFixed(1)} km';
    return '${meters.round()} m';
  }

  String _formatDuration(double? seconds) {
    if (seconds == null) return 'Calculating…';
    final minutes = (seconds / 60).round();
    if (minutes < 60) return 'about $minutes min';
    return 'about ${minutes ~/ 60} h ${minutes % 60} min';
  }

  void _showInfo(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message), duration: const Duration(seconds: 5)));
  }

  @override
  Widget build(BuildContext context) {
    final current = _position == null ? null : LatLng(_position!.latitude, _position!.longitude);
    final etaSeconds = (_routeDistanceMeters != null && _routeDistanceMeters! > 0 && _routeDurationSeconds != null && _remainingMeters != null)
        ? _routeDurationSeconds! * (_remainingMeters! / _routeDistanceMeters!)
        : _routeDurationSeconds;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
      children: [
        const PageHeading(eyebrow: 'ANDROID JOURNEY', title: 'Safe Journey', subtitle: 'Choose a destination, preview the driving route, and track your location while a journey is active.'),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: const Color(0xFFE8F1EB), borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFFD5E4D8))),
          child: const Text('Location privacy: when you start a journey, Sakha records your current GPS point in your signed-in account and refreshes it while tracking is active. Destination searches go to OpenStreetMap Nominatim; route requests send the current and destination coordinates to the public OSRM demo service. This is a development route provider with no guaranteed availability or live-traffic accuracy.', style: TextStyle(fontSize: 12, height: 1.4, color: sakhaDark)),
        ),
        const SizedBox(height: 10),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          value: _privacyAccepted,
          onChanged: _journeyActive ? null : (value) => setState(() => _privacyAccepted = value ?? false),
          title: const Text('I understand and consent to these routing-service requests', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
          subtitle: const Text('You can stop location tracking at any time.', style: TextStyle(fontSize: 12)),
          controlAffinity: ListTileControlAffinity.leading,
          activeColor: sakhaGreen,
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _destination,
          enabled: !_journeyActive,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: 'Search destination',
            hintText: 'e.g. college, office, or a full address',
            prefixIcon: const Icon(Icons.place_outlined),
            suffixIcon: IconButton(tooltip: 'Search places', onPressed: _journeyActive || _searching ? null : _searchDestinations, icon: _searching ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.search)),
          ),
          onSubmitted: (_) => _searchDestinations(),
        ),
        const SizedBox(height: 8),
        if (_places.isNotEmpty) ...[
          Card(
            child: Column(children: [
              for (var i = 0; i < _places.length; i++)
                ListTile(
                  leading: const Icon(Icons.location_on_outlined, color: sakhaGreen),
                  title: Text(_places[i].name, maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text(_places[i].displayName, maxLines: 2, overflow: TextOverflow.ellipsis),
                  onTap: () => _selectDestination(_places[i]),
                ),
            ]),
          ),
          const SizedBox(height: 8),
        ],
        if (_error != null) ...[
          InfoNote(text: _error!),
          const SizedBox(height: 8),
        ],
        SizedBox(
          height: 300,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                initialCenter: current ?? _selectedDestination?.point ?? _neutralMapCenter,
                initialZoom: current != null || _selectedDestination != null ? 13 : 4,
                onMapReady: () => _mapReady = true,
              ),
              children: [
                TileLayer(urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png', userAgentPackageName: 'com.zaidroy.sakha'),
                if (_routePoints.length > 1)
                  PolylineLayer(polylines: [Polyline(points: _routePoints, strokeWidth: 5, color: sakhaGreen)]),
                MarkerLayer(markers: [
                  if (current != null) Marker(point: current, width: 44, height: 44, child: const Icon(Icons.my_location, color: Colors.blue, size: 30)),
                  if (_selectedDestination != null) Marker(point: _selectedDestination!.point, width: 44, height: 44, child: const Icon(Icons.location_pin, color: sakhaRed, size: 38)),
                ]),
                RichAttributionWidget(attributions: [
                  TextSourceAttribution('© OpenStreetMap contributors', onTap: () { launchUrl(Uri.parse('https://www.openstreetmap.org/copyright')); }),
                ]),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (_selectedDestination != null)
          Card(child: Padding(padding: const EdgeInsets.all(15), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Selected destination', style: TextStyle(fontWeight: FontWeight.w800, color: sakhaDark)),
            const SizedBox(height: 4),
            Text(_selectedDestination!.displayName, style: const TextStyle(color: sakhaMuted)),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: _RouteMetric(label: 'Distance left', value: _journeyActive ? _formatDistance(_remainingMeters) : _formatDistance(_routeDistanceMeters))),
              Expanded(child: _RouteMetric(label: 'Estimated time', value: _formatDuration(etaSeconds))),
            ]),
            const SizedBox(height: 6),
            const Text('Driving-route estimate, not turn-by-turn navigation or live traffic. Route results come from a public demo service.', style: TextStyle(fontSize: 11, height: 1.35, color: sakhaMuted)),
          ]))),
        if (current != null)
          OutlinedButton.icon(onPressed: () { if (_mapReady) _mapController.move(current, 15); }, icon: const Icon(Icons.my_location), label: const Text('Center map on my location')),
        const SizedBox(height: 8),
        if (_journeyActive) ...[
          Card(child: Padding(padding: const EdgeInsets.all(14), child: Row(children: [
            const Icon(Icons.gps_fixed, color: sakhaGreen),
            const SizedBox(width: 10),
            Expanded(child: Text(_status, style: const TextStyle(color: sakhaDark, fontWeight: FontWeight.w600))),
          ]))),
          if (_liveShareUrl != null) ...[
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Live location link', style: TextStyle(color: sakhaDark, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 5),
                  const Text('Anyone with this link may view the shared location while it is active. Share privately with your trusted contact.', style: TextStyle(color: sakhaMuted, fontSize: 12, height: 1.35)),
                  const SizedBox(height: 8),
                  SelectableText(_liveShareUrl!, style: const TextStyle(color: sakhaGreen, fontSize: 12)),
                  const SizedBox(height: 8),
                  Wrap(spacing: 8, runSpacing: 4, children: [
                    OutlinedButton.icon(onPressed: _copyLiveShareLink, icon: const Icon(Icons.copy), label: const Text('Copy link')),
                    OutlinedButton.icon(onPressed: _shareLiveShareLink, icon: const Icon(Icons.share_outlined), label: const Text('Share link')),
                  ]),
                ]),
              ),
            ),
          ],
          const SizedBox(height: 10),
          FilledButton.icon(onPressed: () => _finishJourney(), icon: const Icon(Icons.stop_circle_outlined), label: const Text('Stop journey and location tracking')),
        ] else ...[
          FilledButton.icon(
            onPressed: _starting || _selectedDestination == null ? null : _startJourney,
            icon: _starting ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.play_arrow_rounded),
            label: Text(_starting ? 'Starting journey…' : 'Start journey and live tracking'),
          ),
        ],
        const SizedBox(height: 10),
        SwitchListTile.adaptive(
          contentPadding: const EdgeInsets.symmetric(horizontal: 4),
          value: _sharing,
          onChanged: _journeyActive ? null : (value) => setState(() => _sharing = value),
          activeColor: sakhaGreen,
          title: const Text('Prepare a journey-start message', style: TextStyle(fontWeight: FontWeight.w700)),
          subtitle: const Text('With your permission, automatically SMS the first trusted contact a live location link at journey start and an arrival/stop update. Carrier charges may apply; link expires within 12 hours or when tracking ends.', style: TextStyle(fontSize: 12)),
        ),
        const SizedBox(height: 8),
        if (_routeLoading) const LinearProgressIndicator(),
        const SizedBox(height: 8),
        const InfoNote(text: 'Live link sharing needs Firebase Hosting deployed and the included Firestore rules published. Anyone with the link can view current location until the journey ends or the link expires. Android battery restrictions, force-stop, loss of signal, or revoked permission can stop updates.'),
      ],
    );
  }
}

class _RouteMetric extends StatelessWidget {
  const _RouteMetric({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: const TextStyle(color: sakhaMuted, fontSize: 12)),
        const SizedBox(height: 3),
        Text(value, style: const TextStyle(color: sakhaDark, fontWeight: FontWeight.w800, fontSize: 15)),
      ]);
}

class SosFlowPage extends StatefulWidget {
  const SosFlowPage({super.key, required this.contacts, required this.automaticActions, required this.smsPermissionGranted, required this.callPermissionGranted});
  final List<SafetyContact> contacts;
  final bool automaticActions;
  final bool smsPermissionGranted;
  final bool callPermissionGranted;

  @override
  State<SosFlowPage> createState() => _SosFlowPageState();
}

class _SosFlowPageState extends State<SosFlowPage> with WidgetsBindingObserver {
  Timer? _timer;
  int _remaining = 60;
  bool _escalated = false;
  bool _cancelled = false;
  bool _loadingLocation = true;
  String? _locationUrl;
  String _locationLabel = 'Trying to get current location…';
  DocumentReference<Map<String, dynamic>>? _liveShareRef;
  String? _liveShareUrl;
  StreamSubscription<Position>? _sosLocationSub;
  DateTime? _lastSosShareWrite;
  bool _escalationStarted = false;
  String _escalationOutcome = 'Waiting for the 60-second countdown.';
  final DateTime _startedAt = DateTime.now();
  late final DateTime _deadline = DateTime.now().add(const Duration(seconds: 60));

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted || _cancelled || _escalated) return;
      final remaining = _deadline.difference(DateTime.now()).inSeconds;
      if (remaining <= 0) {
        setState(() {
          _remaining = 0;
          _escalated = true;
          _escalationOutcome = 'Countdown ended; attempting selected SOS actions.';
        });
        timer.cancel();
        unawaited(_runAutomaticEscalation());
      } else {
        setState(() => _remaining = remaining);
      }
    });
    _loadLocation();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _sosLocationSub?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // This demo timer is only reliable while the app remains active. A production
    // escalation timer must be backed by a server/push-notification workflow.
    if (state == AppLifecycleState.paused && mounted && !_cancelled && !_escalated) {
      setState(() => _locationLabel = 'App moved to background. Android may limit GPS or call launch; keep the active-location notification visible.');
    }
  }

  Future<void> _loadLocation() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (mounted) setState(() { _loadingLocation = false; _locationLabel = 'Location services are turned off.'; });
        return;
      }
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
        if (mounted) setState(() { _loadingLocation = false; _locationLabel = 'Location permission not granted.'; });
        return;
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 12)),
      );
      if (!mounted) return;
      setState(() {
        _loadingLocation = false;
        _locationUrl = 'https://maps.google.com/?q=${position.latitude},${position.longitude}';
        _locationLabel = 'Location obtained · accuracy about ${position.accuracy.round()} m';
      });
      if (widget.automaticActions) {
        await _activateSosLiveShare(position);
      }
    } catch (_) {
      if (mounted) setState(() { _loadingLocation = false; _locationLabel = 'Could not obtain location. You can still prepare an SOS message.'; });
    }
  }

  String get _alertMessage {
    final location = _liveShareUrl != null
        ? 'Live location: $_liveShareUrl'
        : (_locationUrl == null ? 'Location unavailable; call me.' : 'Map: $_locationUrl');
    return 'SAKHA SOS: I may need urgent help. $location. Call me if safe.';
  }

  Future<void> _activateSosLiveShare(Position position) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || _liveShareRef != null) return;
    try {
      final token = _newLiveShareToken();
      final expiry = DateTime.now().toUtc().add(const Duration(hours: 12));
      final ref = FirebaseFirestore.instance.collection('liveShares').doc(token);
      await ref.set({
        'ownerUid': user.uid,
        'active': true,
        'lat': position.latitude,
        'lng': position.longitude,
        'accuracyMeters': position.accuracy,
        'destinationName': 'SOS incident',
        'updatedAt': FieldValue.serverTimestamp(),
        'startedAt': FieldValue.serverTimestamp(),
        'expiresAt': Timestamp.fromDate(expiry),
      });
      _liveShareRef = ref;
      _liveShareUrl = _liveShareLinkForToken(token);
      _lastSosShareWrite = DateTime.now();
      if (mounted) setState(() => _locationLabel = 'Location available · live share link prepared');
      _sosLocationSub?.cancel();
      _sosLocationSub = Geolocator.getPositionStream(
        locationSettings: AndroidSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 10,
          intervalDuration: Duration(seconds: 10),
          foregroundNotificationConfig: ForegroundNotificationConfig(
            notificationTitle: 'Sakha SOS location sharing is active',
            notificationText: 'Sakha is updating your emergency live-location link. Open the app to stop it.',
            enableWakeLock: true,
            setOngoing: true,
          ),
        ),
      ).listen((latest) => unawaited(_updateSosLiveShare(latest)), onError: (_) {
        if (mounted) setState(() => _locationLabel = 'Last location was saved, but background location updates failed.');
      });
    } catch (e) {
      if (mounted) setState(() => _locationLabel = 'Could not create live link. SOS can still send the last known map location.');
    }
  }

  Future<void> _updateSosLiveShare(Position position) async {
    final ref = _liveShareRef;
    final now = DateTime.now();
    if (ref == null || ( _lastSosShareWrite != null && now.difference(_lastSosShareWrite!) < const Duration(seconds: 10))) return;
    _lastSosShareWrite = now;
    _locationUrl = 'https://maps.google.com/?q=${position.latitude},${position.longitude}';
    if (mounted) setState(() => _locationLabel = 'Live location updating · accuracy about ${position.accuracy.round()} m');
    try {
      await ref.update({
        'lat': position.latitude,
        'lng': position.longitude,
        'accuracyMeters': position.accuracy,
        'updatedAt': FieldValue.serverTimestamp(),
        'active': true,
      });
    } catch (_) {
      if (mounted) setState(() => _locationLabel = 'GPS is available, but the live link did not update.');
    }
  }

  Future<void> _closeSosLiveShare() async {
    await _sosLocationSub?.cancel();
    _sosLocationSub = null;
    final ref = _liveShareRef;
    if (ref != null) {
      try {
        await ref.update({
          'active': false,
          'lat': FieldValue.delete(),
          'lng': FieldValue.delete(),
          'accuracyMeters': FieldValue.delete(),
          'endedAt': FieldValue.serverTimestamp(),
        });
      } catch (_) {}
    }
  }

  Future<void> _runAutomaticEscalation() async {
    if (_escalationStarted) return;
    _escalationStarted = true;
    if (!widget.automaticActions) {
      if (mounted) setState(() => _escalationOutcome = 'Manual demo complete. No automatic SMS or call was attempted.');
      return;
    }
    if (widget.contacts.isEmpty) {
      if (mounted) setState(() => _escalationOutcome = 'No trusted contacts are saved. No SMS or call was attempted.');
      return;
    }

    // Refresh one more fix if possible, and ensure a share link exists before alerts.
    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 8)),
      );
      _locationUrl = 'https://maps.google.com/?q=${position.latitude},${position.longitude}';
      if (_liveShareRef == null) await _activateSosLiveShare(position);
      if (_liveShareRef != null) await _updateSosLiveShare(position);
    } catch (_) {}

    var smsSubmitted = 0;
    var smsFailed = 0;
    if (widget.smsPermissionGranted) {
      for (final contact in widget.contacts) {
        try {
          final accepted = await _sendDeviceSms(contact.phone, _alertMessage);
          if (accepted) {
            smsSubmitted++;
          } else {
            smsFailed++;
          }
        } catch (_) {
          smsFailed++;
        }
      }
    } else {
      smsFailed = widget.contacts.length;
    }

    var callLaunched = false;
    var callFailed = false;
    if (widget.callPermissionGranted && widget.contacts.isNotEmpty) {
      try {
        callLaunched = await _placeDeviceCall(widget.contacts.first.phone);
        callFailed = !callLaunched;
      } catch (_) {
        callFailed = true;
      }
    }

    final summary = <String>[];
    if (smsSubmitted > 0) summary.add('SMS request accepted for $smsSubmitted/${widget.contacts.length} contacts (delivery not verified)');
    if (smsFailed > 0) summary.add('$smsFailed SMS request(s) failed or permission was unavailable');
    if (callLaunched) summary.add('call started for ${widget.contacts.first.name} (connection not verified)');
    if (callFailed) summary.add('automatic call could not be started');
    if (!widget.callPermissionGranted) summary.add('call permission unavailable; no automatic call');
    if (mounted) {
      setState(() => _escalationOutcome = summary.isEmpty ? 'No automatic action succeeded. Check SIM service, permissions and Hosting setup.' : summary.join('. '));
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_escalationOutcome), duration: const Duration(seconds: 8)));
    }
  }

  Future<void> _prepareSms() async {
    if (widget.contacts.isEmpty) {
      _showMessage('Add a trusted contact first. No one has been notified by this prototype.');
      return;
    }
    final contact = widget.contacts.first;
    final uri = Uri(scheme: 'sms', path: contact.phone, queryParameters: {'body': _alertMessage});
    try {
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (mounted) _showMessage(opened
          ? 'SMS composer opened for ${contact.name}. The message is not sent until you send it in your SMS app.'
          : 'Could not open SMS. No contact has been notified.');
    } catch (_) {
      if (mounted) _showMessage('Could not open SMS. No contact has been notified.');
    }
  }

  Future<void> _shareSosMessage() async {
    try {
      final result = await SharePlus.instance.share(
        ShareParams(
          title: 'Sakha SOS alert',
          subject: 'Sakha SOS alert',
          text: _alertMessage,
        ),
      );
      if (!mounted) return;
      if (result.status == ShareResultStatus.dismissed) {
        _showMessage('Sharing was cancelled. No delivery is confirmed.');
      } else if (result.status == ShareResultStatus.success) {
        _showMessage('A share action was reported. This does not confirm that a contact received or read the alert.');
      } else {
        _showMessage('The sharing result could not be confirmed. No delivery is confirmed. Try the SMS option or copy the message manually.');
      }
    } catch (_) {
      try {
        await Clipboard.setData(ClipboardData(text: _alertMessage));
        if (mounted) _showMessage('SOS text copied where supported. Paste it into a message and send it yourself. No alert was sent automatically.');
      } catch (_) {
        if (mounted) _showMessage('Could not share or copy the SOS message. No contact has been notified.');
      }
    }
  }

  Future<void> _callPrimaryContact() async {
    if (widget.contacts.isEmpty) {
      _showMessage('Add a trusted contact first.');
      return;
    }
    final contact = widget.contacts.first;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Call ${contact.name}?'),
        content: const Text('This opens your device phone app. It does not silently place a call, and opening the dialer does not mean the call connected.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Open phone app')),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      final number = contact.phone.replaceAll(RegExp(r'[^0-9+*#]'), '');
      final opened = await launchUrl(Uri(scheme: 'tel', path: number), mode: LaunchMode.externalApplication);
      if (mounted) _showMessage(opened
          ? 'Phone app opened for ${contact.name}. Check that the call actually connects.'
          : 'Could not open the phone app.');
    } catch (_) {
      if (mounted) _showMessage('Could not open the phone app.');
    }
  }

  Future<void> _createVideoCheckIn() async {
    final random = Random.secure();
    final suffix = List.generate(32, (_) => random.nextInt(16).toRadixString(16)).join();
    final roomLink = Uri.https('meet.jit.si', 'sakha-$suffix');
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Create a video check-in?'),
        content: const Text(
          'This prototype uses a third-party public meeting service. Anyone who obtains the invitation link may attempt to join. The call does not alert contacts automatically and is not a private, authenticated emergency channel. Use only for controlled testing; do not share sensitive incident details.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Continue')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final invite = 'Join my Sakha video check-in: $roomLink';
    var copied = false;
    try {
      await Clipboard.setData(ClipboardData(text: invite));
      copied = true;
    } catch (_) {
      // Clipboard is optional; the user can still use the system share menu.
    }
    try {
      await SharePlus.instance.share(
        ShareParams(
          title: 'Sakha video check-in',
          subject: 'Sakha video check-in',
          text: invite,
        ),
      );
    } catch (_) {
      // Sharing can be unavailable in some browsers or device configurations.
    }
    if (!mounted) return;
    final openRoom = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Open video room?'),
        content: Text(
          '${copied ? 'The invitation link was copied where clipboard access is supported. ' : ''}Share the link with the intended trusted person using your chosen messaging app. This does not confirm that the person received the link or will join.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Not now')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Open video room')),
        ],
      ),
    );
    if (openRoom != true) return;
    try {
      final opened = await launchUrl(roomLink, mode: LaunchMode.externalApplication);
      if (mounted) _showMessage(opened
          ? 'Video room opened. Confirm the other participant joined; this is not an emergency dispatch service.'
          : 'Could not open the video room. Invitation link: $roomLink');
    } catch (_) {
      if (mounted) _showMessage('Could not open the video room. Invitation link: $roomLink');
    }
  }

  Future<void> _callEmergencyNumber() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Call emergency services?'),
        content: const Text('This opens the phone app to call 112 in India. Use this only for a genuine emergency. Do not test-call emergency services.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Continue to call')),
        ],
      ),
    );
    if (confirm != true) return;
    try {
      await launchUrl(Uri(scheme: 'tel', path: '112'), mode: LaunchMode.externalApplication);
    } catch (_) {
      if (mounted) _showMessage('Could not open the phone app. Please use your device’s emergency calling option.');
    }
  }

  Future<void> _markSafe() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Mark this demo as safe?'),
        content: const Text('In a production system, recipients should receive a status update instead of the original alert being silently deleted.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Keep SOS active')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Mark safe')),
        ],
      ),
    );
    if (confirm == true && mounted) {
      setState(() { _cancelled = true; _timer?.cancel(); _escalationOutcome = 'Marked safe before timeout; automatic SOS escalation cancelled.'; });
      await _closeSosLiveShare();
      _showMessage('Marked safe. Countdown stopped and live link closed; no automatic SOS escalation was run.');
    }
  }

  void _showMessage(String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text), duration: const Duration(seconds: 5)));

  @override
  Widget build(BuildContext context) {
    final statusTitle = _cancelled ? 'Marked safe' : (_escalated ? 'SOS timeout processed' : (widget.automaticActions ? 'SOS is active · automatic mode' : 'SOS manual demo is active'));
    final statusColor = _cancelled ? sakhaGreen : (_escalated ? const Color(0xFF9C4A2A) : sakhaRed);
    return PopScope(
      canPop: _cancelled,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && mounted) _showMessage('Use “Mark this demo safe” to stop the SOS session and close the live link.');
      },
      child: Scaffold(
      appBar: AppBar(title: const Text('SOS Response'), leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () { if (!_cancelled) { _showMessage('Use “Mark this demo safe” to stop the SOS session and close the live link.'); } else { Navigator.pop(context); } })),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 28), children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(color: _cancelled ? const Color(0xFFE7F5E9) : const Color(0xFFFFE8E5), borderRadius: BorderRadius.circular(22)),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(_cancelled ? Icons.check_circle_rounded : Icons.sos_rounded, color: statusColor, size: 34),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(statusTitle, style: TextStyle(color: statusColor, fontWeight: FontWeight.w900, fontSize: 19)),
              const SizedBox(height: 5),
              Text(_cancelled ? 'This SOS flow was stopped by the user.' : (widget.automaticActions ? 'Automatic actions are enabled for this countdown. They may fail if permissions, network, SIM service or Android background rules block them.' : 'Manual demo mode is active; it will not automatically contact anyone.'), style: const TextStyle(height: 1.35, color: Color(0xFF5F4E49))),
            ])),
          ]),
        ),
        const SizedBox(height: 18),
        Card(child: Padding(padding: const EdgeInsets.all(18), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('60-second safety check', style: TextStyle(fontSize: 17, color: sakhaDark, fontWeight: FontWeight.w800)),
          const SizedBox(height: 14),
          Center(child: Container(width: 116, height: 116, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: _escalated ? const Color(0xFFDA9A5B) : sakhaRed, width: 7)), child: Center(child: Text(_cancelled ? 'STOP' : (_escalated ? '0' : '$_remaining'), style: TextStyle(color: statusColor, fontSize: 34, fontWeight: FontWeight.w900))))),
          const SizedBox(height: 12),
          Center(child: Text(_cancelled ? 'SOS session closed' : (_escalated ? 'Countdown complete · $_escalationOutcome' : 'Countdown running while this screen is active'), textAlign: TextAlign.center, style: const TextStyle(color: sakhaMuted))),
          const SizedBox(height: 12),
          InfoNote(text: widget.automaticActions ? 'At zero, Sakha attempts direct SMS to every trusted contact and an automatic call to the first contact if permission is granted. SMS charges may apply. Android may block actions after force-stop or when the app is restricted; no SMS delivery or call connection is guaranteed.' : 'Manual demo mode only: at zero, no automatic SMS or call is made. Use the automatic mode only with consenting test contacts.'),
        ]))),
        const SizedBox(height: 12),
        Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Location status', style: TextStyle(fontWeight: FontWeight.w800, color: sakhaDark)),
          const SizedBox(height: 8),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(_loadingLocation ? Icons.location_searching : (_locationUrl != null ? Icons.location_on : Icons.location_off), color: sakhaGreen),
            const SizedBox(width: 10),
            Expanded(child: Text(_locationLabel, style: const TextStyle(color: sakhaMuted, height: 1.35))),
          ]),
          if (_locationUrl != null) ...[
            const SizedBox(height: 8),
            SelectableText(_locationUrl!, style: const TextStyle(color: sakhaGreen, fontSize: 12)),
          ],
          Align(alignment: Alignment.centerLeft, child: TextButton.icon(onPressed: _loadLocation, icon: const Icon(Icons.refresh), label: const Text('Refresh location'))),
        ]))),
        const SizedBox(height: 12),
        Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Safety Chain · demo timeline', style: TextStyle(fontWeight: FontWeight.w800, color: sakhaDark)),
          const SizedBox(height: 14),
          _TimelineRow(icon: Icons.check_circle, color: sakhaGreen, title: 'SOS flow started', subtitle: 'Started at ${TimeOfDay.fromDateTime(_startedAt).format(context)} (device time).'),
          _TimelineRow(icon: Icons.person_outline, color: sakhaGreen, title: widget.contacts.isEmpty ? 'No trusted contacts' : 'Primary contact: ${widget.contacts.first.name}', subtitle: widget.automaticActions ? 'At timeout, Sakha attempts SMS to all saved contacts and calls the first if permissions are granted.' : 'Manual demo mode does not notify contacts automatically.'),
          _TimelineRow(icon: Icons.location_on_outlined, color: _locationUrl == null ? sakhaMuted : sakhaGreen, title: 'Location', subtitle: _locationUrl == null ? 'Unavailable or still loading.' : 'A location link was obtained on this device.'),
          _TimelineRow(icon: _escalated ? Icons.groups_2_outlined : Icons.hourglass_top_rounded, color: _escalated ? const Color(0xFF9C4A2A) : sakhaMuted, title: _escalated ? 'SOS timeout processed' : 'Waiting for SOS timeout', subtitle: _escalationOutcome),
        ]))),
        const SizedBox(height: 14),
        FilledButton.icon(onPressed: _shareSosMessage, icon: const Icon(Icons.share_outlined), label: const Text('Share SOS message and location')),
        const SizedBox(height: 9),
        OutlinedButton.icon(onPressed: _prepareSms, icon: const Icon(Icons.sms_outlined), label: const Text('Prepare SOS SMS for first contact')),
        const SizedBox(height: 9),
        OutlinedButton.icon(onPressed: _callPrimaryContact, icon: const Icon(Icons.phone_outlined), label: const Text('Call primary trusted contact')),
        const SizedBox(height: 9),
        OutlinedButton.icon(onPressed: _createVideoCheckIn, icon: const Icon(Icons.video_call_outlined), label: const Text('Create video check-in link · test only')),
        const SizedBox(height: 9),
        OutlinedButton.icon(onPressed: _callEmergencyNumber, icon: const Icon(Icons.call_outlined), label: const Text('Call 112 · real emergencies only')),
        const SizedBox(height: 9),
        OutlinedButton.icon(onPressed: _cancelled ? null : _markSafe, icon: const Icon(Icons.check_circle_outline), label: const Text('Mark this demo safe')),
      ]),
      ),
    );
  }
}

class _TimelineRow extends StatelessWidget {
  const _TimelineRow({required this.icon, required this.color, required this.title, required this.subtitle});
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.only(bottom: 14), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: color, size: 22),
        const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: const TextStyle(fontWeight: FontWeight.w700, color: sakhaDark)), const SizedBox(height: 3), Text(subtitle, style: const TextStyle(color: sakhaMuted, fontSize: 12, height: 1.35))])),
      ]));
}

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, required this.protection, required this.onProtectionChanged, required this.onAccount});
  final bool protection;
  final ValueChanged<bool> onProtectionChanged;
  final VoidCallback onAccount;

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.fromLTRB(20, 20, 20, 24), children: [
        const PageHeading(eyebrow: 'YOUR PREFERENCES', title: 'Settings', subtitle: 'Choose how your prototype looks and behaves.'),
        const SizedBox(height: 18),
        Card(child: SwitchListTile.adaptive(value: protection, activeColor: sakhaGreen, onChanged: onProtectionChanged, secondary: const Icon(Icons.shield_outlined, color: sakhaGreen), title: const Text('Travel Protection', style: TextStyle(fontWeight: FontWeight.w700)), subtitle: const Text('Visual toggle only; it does not start microphone monitoring.', style: TextStyle(fontSize: 12)))),
        const SizedBox(height: 12),
        const Card(child: Column(children: [
          ListTile(leading: Icon(Icons.mic_none_rounded, color: sakhaGreen), title: Text('Voice trigger', style: TextStyle(fontWeight: FontWeight.w700)), subtitle: Text('Not implemented in this prototype.')),
          Divider(height: 1, indent: 56),
          ListTile(leading: Icon(Icons.videocam_outlined, color: sakhaGreen), title: Text('Camera / live video', style: TextStyle(fontWeight: FontWeight.w700)), subtitle: Text('An experimental third-party video-check-in link is available in the SOS demo. Private in-app calling is not implemented.')),
          Divider(height: 1, indent: 56),
          ListTile(leading: Icon(Icons.notifications_active_outlined, color: sakhaGreen), title: Text('Automatic Safety Chain', style: TextStyle(fontWeight: FontWeight.w700)), subtitle: Text('On-device SOS now attempts SMS/call at countdown zero when you opt in and grant permissions. It cannot guarantee execution after force-stop or Android background restrictions.')),
        ])),
        const SizedBox(height: 12),
        const InfoNote(text: 'Only request permissions when the user understands why they are needed. Avoid collecting or storing location history unless a clearly explained safety feature requires it.'),
        const SizedBox(height: 12),
        OutlinedButton.icon(onPressed: onAccount, icon: const Icon(Icons.manage_accounts_outlined), label: const Text('Account and profile')),
        const SizedBox(height: 8),
        OutlinedButton.icon(onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AboutSakhaPage())), icon: const Icon(Icons.info_outline), label: const Text('About Sakha and prototype limits')),
      ]);
}

class AboutSakhaPage extends StatelessWidget {
  const AboutSakhaPage({super.key});

  Future<void> _emailFounder(BuildContext context) async {
    final emailUri = Uri(
      scheme: 'mailto',
      path: sakhaFounderEmail,
      queryParameters: const {'subject': 'Sakha app enquiry'},
    );
    try {
      final opened = await launchUrl(emailUri, mode: LaunchMode.externalApplication);
      if (!opened && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No email app was available. You can copy the email address shown here.')),
        );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open an email app. Please copy the email address shown here.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('About Sakha')),
        body: ListView(padding: const EdgeInsets.all(20), children: [
          const Center(child: Icon(Icons.spa_rounded, color: sakhaGreen, size: 70)),
          const SizedBox(height: 12),
          const Center(child: Text('SAKHA', style: TextStyle(color: sakhaDark, fontSize: 28, fontWeight: FontWeight.w900, letterSpacing: 2))),
          const Center(child: Text('Every woman deserves a Sakha.', style: TextStyle(color: sakhaMuted))),
          const SizedBox(height: 22),
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
              child: Column(
                children: [
                  const Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: Color(0xFFE1F0E6),
                        foregroundColor: sakhaGreen,
                        radius: 27,
                        child: Icon(Icons.person_rounded, size: 30),
                      ),
                      SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Founder of Sakha', style: TextStyle(color: sakhaMuted, fontSize: 12)),
                            SizedBox(height: 3),
                            Text(sakhaFounderName, style: TextStyle(color: sakhaDark, fontSize: 19, fontWeight: FontWeight.w900)),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 24),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.email_outlined, color: sakhaGreen),
                    title: const Text('Contact the founder', style: TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: const SelectableText(sakhaFounderEmail),
                    trailing: const Icon(Icons.open_in_new_rounded, size: 18),
                    onTap: () => _emailFounder(context),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          const Text('What this version does', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: sakhaDark)),
          const SizedBox(height: 8),
          const Text('Shows the Sakha interface, stores trusted contact details on the device, obtains a foreground location after permission is granted, opens an SMS composer, and demonstrates a local 60-second timer.'),
          const SizedBox(height: 18),
          const Text('What this version does not do', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: sakhaDark)),
          const SizedBox(height: 8),
          const Text('It does not continuously listen for a wake phrase, automatically send SMS messages, notify multiple phones, run reliable escalation in the background, automatically record video, provide a private authenticated in-app video call, or dispatch police. The video-check-in link is a third-party public meeting room for controlled testing only. Do not rely on this prototype in a real emergency.'),
          const SizedBox(height: 18),
          const Text('Next development stage', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: sakhaDark)),
          const SizedBox(height: 8),
          const Text('A production build needs platform-specific microphone and camera implementation, an authenticated backend, push notifications, secure incident storage, privacy policy, abuse prevention, accessibility testing, and real-device safety testing.'),
        ]),
      );
}

class PageHeading extends StatelessWidget {
  const PageHeading({super.key, required this.eyebrow, required this.title, required this.subtitle});
  final String eyebrow;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(eyebrow, style: const TextStyle(color: sakhaGreen, fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 1.4)),
        const SizedBox(height: 7),
        Text(title, style: const TextStyle(color: sakhaDark, fontSize: 30, fontWeight: FontWeight.w900, height: 1.05)),
        const SizedBox(height: 8),
        Text(subtitle, style: const TextStyle(color: sakhaMuted, fontSize: 14, height: 1.4)),
      ]);
}

class EmptyCard extends StatelessWidget {
  const EmptyCard({super.key, required this.icon, required this.title, required this.subtitle});
  final IconData icon;
  final String title;
  final String subtitle;
  @override
  Widget build(BuildContext context) => Card(child: Padding(padding: const EdgeInsets.all(24), child: Column(children: [Icon(icon, size: 42, color: sakhaGreen), const SizedBox(height: 12), Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)), const SizedBox(height: 6), Text(subtitle, textAlign: TextAlign.center, style: const TextStyle(color: sakhaMuted, height: 1.4))])));
}

class InfoNote extends StatelessWidget {
  const InfoNote({super.key, required this.text});
  final String text;
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(color: const Color(0xFFF1F4EF), borderRadius: BorderRadius.circular(15), border: Border.all(color: const Color(0xFFE0E8DF))),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [const Icon(Icons.info_outline_rounded, color: sakhaGreen, size: 19), const SizedBox(width: 9), Expanded(child: Text(text, style: const TextStyle(color: Color(0xFF4C6257), fontSize: 12, height: 1.4)))]),
      );
}
