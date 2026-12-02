
import 'package:material_ui/material_ui.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:flutter_facebook_auth/flutter_facebook_auth.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  runApp(const HapiTashApp());
}

const Color blueDark = Color(0xFF064A96);
const Color blueMid = Color(0xFF0868B8);
const Color blueLight = Color(0xFF087ACB);
const Color aqua = Color(0xFF35C9E8);
const Color gold = Color(0xFFFFD166);

class HapiTashApp extends StatelessWidget {
  const HapiTashApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Hapi Tash',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: blueMid,
          brightness: Brightness.light,
        ),
        scaffoldBackgroundColor: Colors.white,
        fontFamily: 'Roboto',
      ),
      home: const SplashScreen(),
    );
  }
}

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();

    Future<void>.delayed(const Duration(seconds: 5), () {
      if (!mounted) return;

      final user = FirebaseAuth.instance.currentUser;

      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => user == null
              ? const WelcomeAuthScreen()
              : const HapiTashMainScreen(),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: HapiGradientBackground(
        child: SafeArea(
          child: Center(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 28),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Spacer(),
                  HapiLogo(size: 112),
                  SizedBox(height: 22),
                  Text(
                    'HAPI TASH',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 34,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 3.2,
                    ),
                  ),
                  SizedBox(height: 12),
                  Text(
                    'Get Chat Friend Party Game',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Color(0xFFE4F7FF),
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.4,
                    ),
                  ),
                  Spacer(),
                  SizedBox(
                    width: 28,
                    height: 28,
                    child: CircularProgressIndicator(
                      strokeWidth: 3,
                      valueColor: AlwaysStoppedAnimation<Color>(aqua),
                    ),
                  ),
                  SizedBox(height: 18),
                  Text(
                    'Loading your experience...',
                    style: TextStyle(
                      color: Color(0xFFD5ECFF),
                      fontSize: 12,
                    ),
                  ),
                  SizedBox(height: 34),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class WelcomeAuthScreen extends StatefulWidget {
  const WelcomeAuthScreen({super.key});

  @override
  State<WelcomeAuthScreen> createState() => _WelcomeAuthScreenState();
}

class _WelcomeAuthScreenState extends State<WelcomeAuthScreen> {
  bool showSignUp = true;
  bool obscurePassword = true;
  bool obscureConfirmPassword = true;
  bool isLoading = false;

  final _formKey = GlobalKey<FormState>();
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  final confirmPasswordController = TextEditingController();
  final phoneController = TextEditingController();

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    confirmPasswordController.dispose();
    phoneController.dispose();
    super.dispose();
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  String _friendlyAuthError(FirebaseAuthException error) {
    switch (error.code) {
      case 'email-already-in-use':
        return 'An account already exists with this email. Please log in.';
      case 'invalid-email':
        return 'The email address is invalid.';
      case 'weak-password':
        return 'The password must be at least 6 characters long.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'The email or password is incorrect.';
      case 'user-disabled':
        return 'This account has been disabled. Please contact support.';
      case 'too-many-requests':
        return 'Too many attempts. Please try again later.';
      case 'network-request-failed':
        return 'Please check your internet connection and try again.';
      case 'operation-not-allowed':
        return 'Please enable the required sign-in provider in Firebase Console.';
      case 'account-exists-with-different-credential':
        return 'An account already exists with this email using another login method.';
      default:
        return error.message ?? 'Authentication failed. Please try again.';
    }
  }

  Future<void> _submitEmailAuth() async {
    FocusScope.of(context).unfocus();

    if (!_formKey.currentState!.validate()) return;

    if (showSignUp &&
        passwordController.text != confirmPasswordController.text) {
      _showMessage('The passwords do not match.');
      return;
    }

    setState(() => isLoading = true);

    try {
      final auth = FirebaseAuth.instance;

      if (showSignUp) {
        await auth.createUserWithEmailAndPassword(
          email: emailController.text.trim(),
          password: passwordController.text,
        );
      } else {
        await auth.signInWithEmailAndPassword(
          email: emailController.text.trim(),
          password: passwordController.text,
        );
      }

      if (!mounted) return;

      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(
          builder: (_) => const HapiTashMainScreen(),
        ),
        (route) => false,
      );
    } on FirebaseAuthException catch (error) {
      _showMessage(_friendlyAuthError(error));
    } catch (_) {
      _showMessage(
        'Something went wrong. Please check your internet connection and try again.',
      );
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  // Google Sign-In with Firebase.
  Future<void> _googleSignIn() async {
    if (isLoading) return;

    setState(() => isLoading = true);

    try {
      final GoogleSignInAccount? googleUser =
          await GoogleSignIn().signIn();

      if (googleUser == null) return;

      final GoogleSignInAuthentication googleAuth =
          await googleUser.authentication;

      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      await FirebaseAuth.instance.signInWithCredential(credential);

      if (!mounted) return;

      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(
          builder: (_) => const HapiTashMainScreen(),
        ),
        (route) => false,
      );
    } on FirebaseAuthException catch (error) {
      _showMessage(_friendlyAuthError(error));
    } catch (_) {
      _showMessage('Google Sign-In failed. Please try again.');
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  // Facebook Login with Firebase Authentication.
  Future<void> _facebookSignIn() async {
    if (isLoading) return;

    setState(() => isLoading = true);

    try {
      final LoginResult result = await FacebookAuth.instance.login(
        permissions: ['email', 'public_profile'],
      );

      if (result.status != LoginStatus.success) {
        if (result.status == LoginStatus.cancelled) {
          _showMessage('Facebook login was cancelled.');
        } else {
          _showMessage(
            result.message ?? 'Facebook Login failed. Please try again.',
          );
        }
        return;
      }

      final accessToken = result.accessToken;

      if (accessToken == null) {
        _showMessage('Facebook access token was not received.');
        return;
      }

      final OAuthCredential credential =
          FacebookAuthProvider.credential(
        accessToken.tokenString,
      );

      await FirebaseAuth.instance.signInWithCredential(credential);

      if (!mounted) return;

      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(
          builder: (_) => const HapiTashMainScreen(),
        ),
        (route) => false,
      );
    } on FirebaseAuthException catch (error) {
      _showMessage(_friendlyAuthError(error));
    } catch (_) {
      _showMessage(
        'Facebook Sign-In failed. Please check your connection and try again.',
      );
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  void showComingSoon(String method) {
    _showMessage('$method will be connected in a future update.');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: HapiGradientBackground(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(22, 20, 22, 28),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  children: [
                    const HapiLogo(size: 76),
                    const SizedBox(height: 12),
                    const Text(
                      'HAPI TASH',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 29,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 2.5,
                      ),
                    ),
                    const SizedBox(height: 7),
                    const Text(
                      'Get Chat Friend Party Game',
                      style: TextStyle(
                        color: Color(0xFFE4F7FF),
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 26),
                    Container(
                      padding: const EdgeInsets.all(22),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(26),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.16),
                            blurRadius: 26,
                            offset: const Offset(0, 12),
                          ),
                        ],
                      ),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Text(
                              'Welcome to Hapi Tash',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: blueDark,
                                fontSize: 22,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              showSignUp
                                  ? 'Create your account and join the fun'
                                  : 'Login to continue your journey',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Color(0xFF68778A),
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 20),
                            Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                color: const Color(0xFFEAF3FC),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Row(
                                children: [
                                  _modeTab('Sign Up', showSignUp, () {
                                    setState(() => showSignUp = true);
                                  }),
                                  _modeTab('Login', !showSignUp, () {
                                    setState(() => showSignUp = false);
                                  }),
                                ],
                              ),
                            ),
                            const SizedBox(height: 18),
                            _field(
                              controller: emailController,
                              label: 'Email address',
                              hint: 'Enter your email',
                              icon: Icons.email_outlined,
                              keyboardType: TextInputType.emailAddress,
                              validator: (value) {
                                final email = (value ?? '').trim();

                                if (email.isEmpty) {
                                  return 'Please enter your email address.';
                                }

                                if (!RegExp(
                                  r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                                ).hasMatch(email)) {
                                  return 'Please enter a valid email address.';
                                }

                                return null;
                              },
                            ),
                            const SizedBox(height: 12),
                            _field(
                              controller: passwordController,
                              label: 'Password',
                              hint: showSignUp
                                  ? 'Create a password'
                                  : 'Enter your password',
                              icon: Icons.lock_outline_rounded,
                              obscure: obscurePassword,
                              suffix: IconButton(
                                onPressed: () => setState(
                                  () => obscurePassword = !obscurePassword,
                                ),
                                icon: Icon(
                                  obscurePassword
                                      ? Icons.visibility_off_outlined
                                      : Icons.visibility_outlined,
                                  color: const Color(0xFF718096),
                                ),
                              ),
                              validator: (value) {
                                if ((value ?? '').isEmpty) {
                                  return 'Please enter your password.';
                                }

                                if (showSignUp && value!.length < 6) {
                                  return 'Password must be at least 6 characters long.';
                                }

                                return null;
                              },
                            ),
                            if (showSignUp) ...[
                              const SizedBox(height: 12),
                              _field(
                                controller: confirmPasswordController,
                                label: 'Confirm password',
                                hint: 'Enter password again',
                                icon: Icons.verified_user_outlined,
                                obscure: obscureConfirmPassword,
                                suffix: IconButton(
                                  onPressed: () => setState(
                                    () => obscureConfirmPassword =
                                        !obscureConfirmPassword,
                                  ),
                                  icon: Icon(
                                    obscureConfirmPassword
                                        ? Icons.visibility_off_outlined
                                        : Icons.visibility_outlined,
                                    color: const Color(0xFF718096),
                                  ),
                                ),
                                validator: (value) {
                                  if ((value ?? '').isEmpty) {
                                    return 'Please enter your password again.';
                                  }

                                  if (value != passwordController.text) {
                                    return 'The passwords do not match.';
                                  }

                                  return null;
                                },
                              ),
                            ],
                            if (!showSignUp)
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton(
                                  onPressed: isLoading ? null : _resetPassword,
                                  child: const Text('Forgot password?'),
                                ),
                              ),
                            const SizedBox(height: 12),
                            SizedBox(
                              height: 52,
                              child: FilledButton(
                                onPressed:
                                    isLoading ? null : _submitEmailAuth,
                                style: FilledButton.styleFrom(
                                  backgroundColor: blueMid,
                                  foregroundColor: Colors.white,
                                  disabledBackgroundColor:
                                      blueMid.withValues(alpha: 0.6),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                child: isLoading
                                    ? const SizedBox(
                                        width: 23,
                                        height: 23,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.5,
                                          valueColor:
                                              AlwaysStoppedAnimation<Color>(
                                            Colors.white,
                                          ),
                                        ),
                                      )
                                    : Text(
                                        showSignUp
                                            ? 'CREATE ACCOUNT'
                                            : 'LOGIN',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w900,
                                          letterSpacing: 1,
                                        ),
                                      ),
                              ),
                            ),
                            const SizedBox(height: 18),
                            const Row(
                              children: [
                                Expanded(
                                  child: Divider(
                                    color: Color(0xFFDCE5EF),
                                  ),
                                ),
                                Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 12),
                                  child: Text(
                                    'OR CONTINUE WITH',
                                    style: TextStyle(
                                      color: Color(0xFF8290A1),
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 1,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: Divider(
                                    color: Color(0xFFDCE5EF),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 15),
                            _socialButton(
                              label: 'Continue with Google',
                              icon: Icons.g_mobiledata_rounded,
                              iconColor: const Color(0xFF4285F4),
                              onTap: _googleSignIn,
                            ),
                            const SizedBox(height: 10),
                            _socialButton(
                              label: 'Continue with Facebook',
                              icon: Icons.facebook_rounded,
                              iconColor: const Color(0xFF1877F2),
                              onTap: _facebookSignIn,
                            ),
                            const SizedBox(height: 10),
                            _socialButton(
                              label: 'Continue with Mobile OTP',
                              icon: Icons.phone_android_rounded,
                              iconColor: blueMid,
                              onTap: _showPhoneDialog,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    const Text(
                      'By continuing, you agree to our Terms & Privacy Policy.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Color(0xFFD5ECFF),
                        fontSize: 10,
                      ),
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

  Future<void> _resetPassword() async {
    final email = emailController.text.trim();

    if (email.isEmpty ||
        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      _showMessage(
        'Enter a valid email address first to reset your password.',
      );
      return;
    }

    setState(() => isLoading = true);

    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);

      _showMessage(
        'A password reset email has been sent. Please check your inbox.',
      );
    } on FirebaseAuthException catch (error) {
      _showMessage(_friendlyAuthError(error));
    } catch (_) {
      _showMessage(
        'The password reset email could not be sent. Please try again.',
      );
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  Widget _modeTab(String title, bool selected, VoidCallback onTap) {
    return Expanded(
      child: GestureDetector(
        onTap: isLoading ? null : onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(
            color: selected ? blueMid : Colors.transparent,
            borderRadius: BorderRadius.circular(11),
          ),
          child: Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: selected ? Colors.white : blueDark,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }

  Widget _field({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    TextInputType? keyboardType,
    bool obscure = false,
    Widget? suffix,
    String? Function(String?)? validator,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: blueDark,
            fontSize: 12,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 7),
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          obscureText: obscure,
          validator: validator,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          style: const TextStyle(color: blueDark, fontSize: 14),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(
              color: Color(0xFF9AA8B8),
              fontSize: 13,
            ),
            prefixIcon: Icon(icon, color: blueMid, size: 20),
            suffixIcon: suffix,
            filled: true,
            fillColor: const Color(0xFFF5F8FC),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 15,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(13),
              borderSide: const BorderSide(color: Color(0xFFE0E8F1)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(13),
              borderSide: const BorderSide(color: Color(0xFFE0E8F1)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(13),
              borderSide: const BorderSide(color: aqua, width: 1.6),
            ),
            errorMaxLines: 2,
          ),
        ),
      ],
    );
  }

  Widget _socialButton({
    required String label,
    required IconData icon,
    required Color iconColor,
    required VoidCallback onTap,
  }) {
    return SizedBox(
      height: 49,
      child: OutlinedButton(
        onPressed: isLoading ? null : onTap,
        style: OutlinedButton.styleFrom(
          foregroundColor: blueDark,
          side: const BorderSide(color: Color(0xFFDCE5EF)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(13),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: iconColor, size: 25),
            const SizedBox(width: 10),
            Text(
              label,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showPhoneDialog() async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Mobile OTP Login'),
          content: TextField(
            controller: phoneController,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              hintText: 'e.g. +971 5X XXX XXXX',
              prefixIcon: Icon(Icons.phone_android),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('CANCEL'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(dialogContext);
                showComingSoon('Mobile OTP');
              },
              child: const Text('CONTINUE'),
            ),
          ],
        );
      },
    );
  }
}

class HapiLogo extends StatelessWidget {
  const HapiLogo({super.key, this.size = 90});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [aqua, Color(0xFF1685D0), blueDark],
        ),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.85),
          width: 3,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.20),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Icon(
        Icons.forum_rounded,
        color: Colors.white,
        size: size * 0.48,
      ),
    );
  }
}

class HapiGradientBackground extends StatelessWidget {
  const HapiGradientBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [blueDark, blueMid, blueLight],
          stops: [0.0, 0.55, 1.0],
        ),
      ),
      child: child,
    );
  }
}

class HapiTashMainScreen extends StatefulWidget {
  const HapiTashMainScreen({super.key});

  @override
  State<HapiTashMainScreen> createState() => _HapiTashMainScreenState();
}

class _HapiTashMainScreenState extends State<HapiTashMainScreen> {
  int selectedIndex = 0;

  static const icons = [
    Icons.home_rounded,
    Icons.mic_rounded,
    Icons.style_rounded,
    Icons.account_balance_wallet_rounded,
    Icons.people_alt_rounded,
    Icons.person_rounded,
  ];

  static const labels = [
    'Home',
    'Room',
    'Game',
    'Wallet',
    'Friend',
    'Profile',
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: selectedIndex == 4 || selectedIndex == 5
          ? const EmptyWhitePage()
          : const EmptyBluePage(),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [blueDark, blueMid, blueLight],
          ),
          border: Border(
            top: BorderSide(color: Color(0x5589D9FF), width: 1),
          ),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 68,
            child: Row(
              children: List.generate(labels.length, (index) {
                final selected = selectedIndex == index;

                return Expanded(
                  child: InkWell(
                    onTap: () => setState(() => selectedIndex = index),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          icons[index],
                          size: 22,
                          color: selected
                              ? Colors.white
                              : const Color(0xFFB9DDF7),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          labels[index],
                          style: TextStyle(
                            color: selected
                                ? Colors.white
                                : const Color(0xFFB9DDF7),
                            fontSize: 10,
                            fontWeight: selected
                                ? FontWeight.w800
                                : FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Container(
                          width: selected ? 18 : 0,
                          height: 3,
                          decoration: BoxDecoration(
                            color: const Color(0xFF32D5E5),
                            borderRadius: BorderRadius.circular(5),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
      ),
    );
  }
}

class EmptyBluePage extends StatelessWidget {
  const EmptyBluePage({super.key});

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [blueDark, blueMid, blueLight],
          stops: [0.0, 0.52, 1.0],
        ),
      ),
      child: SizedBox.expand(),
    );
  }
}

class EmptyWhitePage extends StatelessWidget {
  const EmptyWhitePage({super.key});

  @override
  Widget build(BuildContext context) {
    return const ColoredBox(
      color: Colors.white,
      child: SizedBox.expand(),
    );
  }
}
