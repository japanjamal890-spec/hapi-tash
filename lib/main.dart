import 'dart:async';

import 'dart:io';
import 'dart:ui' as ui;
import 'friend_api.dart';
import 'chat_pages.dart';

import 'package:flutter/rendering.dart';

import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:flutter_facebook_auth/flutter_facebook_auth.dart';
import 'profile_api.dart';
import 'package:url_launcher/url_launcher.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  runApp(const HapiTashApp());
}

// HAPI TASH COLORS
const Color blueDark = Color(0xFF064A96);
const Color blueMid = Color(0xFF0868B8);
const Color blueLight = Color(0xFF087ACB);
const Color aqua = Color(0xFF35C9E8);
const Color gold = Color(0xFFFFD166);
const Color darkBackground = Color(0xFF05070D);
const Color panelBlack = Color(0xFF10131D);

class HapiTashApp extends StatelessWidget {
  const HapiTashApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Hapi Tash',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        scaffoldBackgroundColor: const Color(0xFFF4F8FC),
        colorScheme: ColorScheme.fromSeed(
          seedColor: blueMid,
          brightness: Brightness.light,
          primary: blueDark,
          secondary: aqua,
          surface: Colors.white,
        ),
        appBarTheme: const AppBarTheme(backgroundColor: blueDark, foregroundColor: Colors.white, elevation: 0, titleTextStyle: TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w900)),
        dialogTheme: DialogThemeData(backgroundColor: Colors.white, surfaceTintColor: Colors.white, titleTextStyle: TextStyle(color: Color(0xFF173653), fontSize: 20, fontWeight: FontWeight.w900), contentTextStyle: TextStyle(color: Color(0xFF334B60), fontSize: 15)),
        inputDecorationTheme: InputDecorationTheme(filled: true, fillColor: Colors.white, labelStyle: const TextStyle(color: Color(0xFF35536D), fontWeight: FontWeight.w700), hintStyle: const TextStyle(color: Color(0xFF71869A)), border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(13)), borderSide: BorderSide(color: Color(0xFFDCE8F4))), enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(13)), borderSide: BorderSide(color: Color(0xFFDCE8F4))), focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(13)), borderSide: BorderSide(color: blueMid, width: 1.8))),
        snackBarTheme: const SnackBarThemeData(backgroundColor: Color(0xFF173653), contentTextStyle: TextStyle(color: Colors.white, fontWeight: FontWeight.w700), behavior: SnackBarBehavior.floating),
        fontFamily: 'Roboto',
      ),
      home: const SplashScreen(),
    );
  }
}

// SPLASH SCREEN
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
    return Scaffold(
      body: HapiGradientBackground(
        child: SafeArea(
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Spacer(),
                const HapiLogo(size: 112),
                const SizedBox(height: 20),
                const Text(
                  'HAPI TASH',
                  style: TextStyle(
                    color: gold,
                    fontSize: 35,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 3,
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Get Chat Friend Party Game',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Spacer(),
                const CircularProgressIndicator(
                  color: gold,
                  strokeWidth: 3,
                ),
                const SizedBox(height: 18),
                const Text(
                  'Loading your experience...',
                  style: TextStyle(color: Colors.white70, fontSize: 12),
                ),
                const SizedBox(height: 40),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// AUTH SCREEN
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
          backgroundColor: panelBlack,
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
        return 'This account has been disabled.';
      case 'too-many-requests':
        return 'Too many attempts. Please try again later.';
      case 'network-request-failed':
        return 'Please check your internet connection.';
      case 'operation-not-allowed':
        return 'Please enable this sign-in provider in Firebase Console.';
      case 'account-exists-with-different-credential':
        return 'This email is already registered with another login method.';
      default:
        return error.message ?? 'Authentication failed. Please try again.';
    }
  }

  void _goToHome() {
    if (!mounted) return;

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(
        builder: (_) => const HapiTashMainScreen(),
      ),
      (route) => false,
    );
  }

  



  // Create the cloud profile once, or load the existing one for this Firebase UID.
  // The backend keeps the same public ID on every later login.
  Future<void> _createCloudProfileAndContinue() async {
    try {
      await ProfileApi.createOrGetMyProfile();
      _goToHome();
    } catch (error) {
      _showMessage(
        'Login successful, but profile setup failed. Please check your connection and try again.',
      );
    }
  }

  // EMAIL SIGN UP AND LOGIN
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

      await _createCloudProfileAndContinue();
    } on FirebaseAuthException catch (error) {
      _showMessage(_friendlyAuthError(error));
    } catch (_) {
      _showMessage('Something went wrong. Please try again.');
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  // GOOGLE LOGIN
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
      await _createCloudProfileAndContinue();
    } on FirebaseAuthException catch (error) {
      _showMessage(_friendlyAuthError(error));
    } catch (_) {
      _showMessage('Google Sign-In failed. Please try again.');
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  // FACEBOOK LOGIN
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
      await _createCloudProfileAndContinue();
    } on FirebaseAuthException catch (error) {
      _showMessage(_friendlyAuthError(error));
    } catch (_) {
      _showMessage('Facebook Sign-In failed. Please try again.');
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  // PASSWORD RESET
  Future<void> _resetPassword() async {
    final email = emailController.text.trim();

    if (email.isEmpty ||
        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      _showMessage('Enter a valid email address first.');
      return;
    }

    setState(() => isLoading = true);

    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      _showMessage('Password reset email sent. Check your inbox.');
    } on FirebaseAuthException catch (error) {
      _showMessage(_friendlyAuthError(error));
    } catch (_) {
      _showMessage('Could not send reset email. Please try again.');
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  // MOBILE OTP PLACEHOLDER
  Future<void> _showPhoneDialog() async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: panelBlack,
          title: const Text(
            'Mobile Number Login',
            style: TextStyle(color: gold),
          ),
          content: TextField(
            controller: phoneController,
            keyboardType: TextInputType.phone,
            style: const TextStyle(color: Colors.white),
            decoration: const InputDecoration(
              hintText: '+971 5X XXX XXXX',
              prefixIcon: Icon(Icons.phone_android, color: gold),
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
                _showMessage('Mobile OTP will be connected next.');
              },
              child: const Text('CONTINUE'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: darkBackground,
      body: HapiGradientBackground(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 26),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  children: [
                    const HapiLogo(size: 68),
                    const SizedBox(height: 10),
                    const Text(
                      'HAPI TASH',
                      style: TextStyle(
                        color: gold,
                        fontSize: 30,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 3,
                        shadows: [
                          Shadow(
                            color: gold,
                            blurRadius: 14,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 5),
                    const Text(
                      'GET CHAT FRIEND PARTY GAME',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.5,
                      ),
                    ),
                    const SizedBox(height: 22),

                    // MAIN GAMING LOGIN PANEL
                    Container(
                      padding: const EdgeInsets.all(19),
                      decoration: BoxDecoration(
                        color: const Color(0xF20A0D16),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: gold.withValues(alpha: 0.85),
                          width: 1.5,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: gold.withValues(alpha: 0.12),
                            blurRadius: 25,
                            spreadRadius: 2,
                          ),
                          BoxShadow(
                            color: aqua.withValues(alpha: 0.10),
                            blurRadius: 30,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Text(
                              'WELCOME TO HAPI TASH',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: gold,
                                fontSize: 20,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.7,
                              ),
                            ),
                            const SizedBox(height: 7),
                            Text(
                              showSignUp
                                  ? 'Create your account and join the game'
                                  : 'Welcome back! Login to continue',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 19),

                            // SIGN UP / LOGIN TABS
                            Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                color: const Color(0xFF05070D),
                                borderRadius: BorderRadius.circular(13),
                                border: Border.all(
                                  color: gold.withValues(alpha: 0.45),
                                ),
                              ),
                              child: Row(
                                children: [
                                  _modeTab('SIGN UP', showSignUp, () {
                                    setState(() => showSignUp = true);
                                  }),
                                  _modeTab('LOGIN', !showSignUp, () {
                                    setState(() => showSignUp = false);
                                  }),
                                ],
                              ),
                            ),
                            const SizedBox(height: 19),

                            _field(
                              controller: emailController,
                              label: 'EMAIL ADDRESS',
                              hint: 'Enter your email',
                              icon: Icons.email_outlined,
                              keyboardType: TextInputType.emailAddress,
                              validator: (value) {
                                final email = (value ?? '').trim();

                                if (email.isEmpty) {
                                  return 'Please enter your email.';
                                }

                                if (!RegExp(
                                  r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                                ).hasMatch(email)) {
                                  return 'Enter a valid email address.';
                                }

                                return null;
                              },
                            ),
                            const SizedBox(height: 13),

                            _field(
                              controller: passwordController,
                              label: 'PASSWORD',
                              hint: 'Enter your password',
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
                                  color: gold,
                                ),
                              ),
                              validator: (value) {
                                if ((value ?? '').isEmpty) {
                                  return 'Please enter your password.';
                                }

                                if (showSignUp && value!.length < 6) {
                                  return 'Minimum 6 characters required.';
                                }

                                return null;
                              },
                            ),

                            if (showSignUp) ...[
                              const SizedBox(height: 13),
                              _field(
                                controller: confirmPasswordController,
                                label: 'CONFIRM PASSWORD',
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
                                    color: gold,
                                  ),
                                ),
                                validator: (value) {
                                  if ((value ?? '').isEmpty) {
                                    return 'Confirm your password.';
                                  }

                                  if (value != passwordController.text) {
                                    return 'Passwords do not match.';
                                  }

                                  return null;
                                },
                              ),
                            ],

                            if (!showSignUp)
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton(
                                  onPressed:
                                      isLoading ? null : _resetPassword,
                                  child: const Text(
                                    'Forgot password?',
                                    style: TextStyle(color: aqua),
                                  ),
                                ),
                              ),

                            const SizedBox(height: 17),

                            // CREATE ACCOUNT / LOGIN
                            SizedBox(
                              height: 52,
                              child: FilledButton(
                                onPressed:
                                    isLoading ? null : _submitEmailAuth,
                                style: FilledButton.styleFrom(
                                  backgroundColor: gold,
                                  foregroundColor: Colors.black,
                                  disabledBackgroundColor:
                                      gold.withValues(alpha: 0.5),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(13),
                                  ),
                                  elevation: 5,
                                ),
                                child: isLoading
                                    ? const SizedBox(
                                        height: 23,
                                        width: 23,
                                        child: CircularProgressIndicator(
                                          color: Colors.black,
                                          strokeWidth: 2.5,
                                        ),
                                      )
                                    : Text(
                                        showSignUp
                                            ? 'CREATE ACCOUNT'
                                            : 'LOGIN',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w900,
                                          letterSpacing: 1.2,
                                          fontSize: 14,
                                        ),
                                      ),
                              ),
                            ),

                            const SizedBox(height: 20),

                            const Row(
                              children: [
                                Expanded(
                                  child: Divider(color: Colors.white24),
                                ),
                                Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 9),
                                  child: Text(
                                    'OR CONTINUE WITH',
                                    style: TextStyle(
                                      color: gold,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 1,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: Divider(color: Colors.white24),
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
                            const SizedBox(height: 11),

                            _socialButton(
                              label: 'Continue with Facebook',
                              icon: Icons.facebook_rounded,
                              iconColor: const Color(0xFF1877F2),
                              onTap: _facebookSignIn,
                            ),
                            const SizedBox(height: 11),

                            _socialButton(
                              label: 'Continue with Mobile Number',
                              icon: Icons.phone_android_rounded,
                              iconColor: aqua,
                              onTap: _showPhoneDialog,
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 19),
                    const Text(
                      'By continuing, you agree to our',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white60,
                        fontSize: 10,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Terms & Privacy Policy',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: gold,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        decoration: TextDecoration.underline,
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

  // SIGN UP / LOGIN TAB
  Widget _modeTab(
    String title,
    bool selected,
    VoidCallback onTap,
  ) {
    return Expanded(
      child: GestureDetector(
        onTap: isLoading ? null : onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: selected ? gold : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: selected ? Colors.black : Colors.white70,
              fontWeight: FontWeight.w900,
              fontSize: 12,
            ),
          ),
        ),
      ),
    );
  }

  // GAMING STYLE INPUT FIELD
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
            color: gold,
            fontSize: 11,
            fontWeight: FontWeight.w900,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: 7),
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          obscureText: obscure,
          validator: validator,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 14,
          ),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(
              color: Colors.white38,
              fontSize: 13,
            ),
            prefixIcon: Icon(icon, color: gold, size: 20),
            suffixIcon: suffix,
            filled: true,
            fillColor: const Color(0xFF080B13),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 15,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Colors.white24),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Color(0xFF66552F)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(
                color: gold,
                width: 1.6,
              ),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Colors.redAccent),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Colors.redAccent),
            ),
            errorStyle: const TextStyle(fontSize: 10),
          ),
        ),
      ],
    );
  }

  // SOCIAL LOGIN BUTTONS
  Widget _socialButton({
    required String label,
    required IconData icon,
    required Color iconColor,
    required VoidCallback onTap,
  }) {
    return SizedBox(
      height: 51,
      child: OutlinedButton(
        onPressed: isLoading ? null : onTap,
        style: OutlinedButton.styleFrom(
          foregroundColor: Colors.white,
          backgroundColor: const Color(0xFF090D18),
          side: const BorderSide(
            color: Color(0xFFB89545),
            width: 1.1,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(13),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: iconColor, size: 27),
            const SizedBox(width: 11),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// HAPI TASH LOGO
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
          color: gold,
          width: 2.5,
        ),
        boxShadow: [
          BoxShadow(
            color: aqua.withValues(alpha: 0.25),
            blurRadius: 20,
            offset: const Offset(0, 7),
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

// BLACK GAMING BACKGROUND WITH CARDS AND CROWN
class HapiGradientBackground extends StatelessWidget {
  const HapiGradientBackground({
    super.key,
    required this.child,
  });

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFF02030A),
                Color(0xFF07152B),
                Color(0xFF000000),
              ],
            ),
          ),
        ),

        const Positioned(
          top: 25,
          left: 0,
          right: 0,
          child: IgnorePointer(
            child: Center(
              child: Text(
                '👑',
                style: TextStyle(fontSize: 52),
              ),
            ),
          ),
        ),

        const Positioned(
          top: 145,
          left: 8,
          child: _GameDecoration(
            symbol: 'A ♠',
            angle: -0.23,
          ),
        ),
        const Positioned(
          top: 205,
          right: 8,
          child: _GameDecoration(
            symbol: 'A ♥',
            angle: 0.22,
          ),
        ),
        const Positioned(
          bottom: 110,
          left: 7,
          child: _GameDecoration(
            symbol: 'A ♦',
            angle: 0.20,
          ),
        ),
        const Positioned(
          bottom: 80,
          right: 7,
          child: _GameDecoration(
            symbol: 'A ♣',
            angle: -0.20,
          ),
        ),

        const Positioned(
          top: 280,
          left: 18,
          child: IgnorePointer(
            child: Text(
              '♠',
              style: TextStyle(
                color: gold,
                fontSize: 45,
              ),
            ),
          ),
        ),
        const Positioned(
          bottom: 250,
          right: 20,
          child: IgnorePointer(
            child: Text(
              '♦',
              style: TextStyle(
                color: Colors.redAccent,
                fontSize: 45,
              ),
            ),
          ),
        ),

        child,
      ],
    );
  }
}

class _GameDecoration extends StatelessWidget {
  const _GameDecoration({
    required this.symbol,
    required this.angle,
  });

  final String symbol;
  final double angle;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Transform.rotate(
        angle: angle,
        child: Container(
          width: 64,
          height: 91,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: const Color(0xFF101827),
            borderRadius: BorderRadius.circular(9),
            border: Border.all(
              color: gold,
              width: 1.4,
            ),
            boxShadow: [
              BoxShadow(
                color: aqua.withValues(alpha: 0.18),
                blurRadius: 14,
              ),
            ],
          ),
          child: Text(
            symbol,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 21,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
      ),
    );
  }
}

// MAIN APP - SIX TABS
class HapiTashMainScreen extends StatefulWidget {
  const HapiTashMainScreen({super.key});

  @override
  State<HapiTashMainScreen> createState() => _HapiTashMainScreenState();
}

class _HapiTashMainScreenState extends State<HapiTashMainScreen> {
  int selectedIndex = 0;
  int friendRequestCount = 0;


Timer? _friendCountRefreshTimer;

@override
void initState() {
  super.initState();
  _loadFriendRequestCount();
  // Keep the bottom navigation badge fresh while the user is on other tabs.
  _friendCountRefreshTimer = Timer.periodic(
    const Duration(seconds: 30),
    (_) => _loadFriendRequestCount(),
  );
}

@override
void dispose() {
  _friendCountRefreshTimer?.cancel();
  super.dispose();
}

Future<void> _loadFriendRequestCount() async {
  try {
    final result = await FriendApi.getFriendRequestCount();
    final messages = await FriendApi.getMessageCount();

    if (!mounted) return;

    setState(() {
      friendRequestCount = (int.tryParse('${result['count'] ?? 0}') ?? 0) +
          (int.tryParse('${messages['count'] ?? 0}') ?? 0);
    });
  } catch (_) {}
}

  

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
      body: selectedIndex == 0
          ? const HapiHomePage()
          : selectedIndex == 5
              ? const HapiProfilePage()
              : selectedIndex == 4
                  ? FriendPage(
                      onUnreadCountChanged: (count) {
                        if (!mounted) return;
                        setState(() => friendRequestCount = count);
                      },
                    )
                  : selectedIndex == 1
    ? const RoomPage()
    : const EmptyBluePage(),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [blueDark, blueMid, blueLight],
          ),
          border: Border(
            top: BorderSide(
              color: Color(0x5589D9FF),
              width: 1,
            ),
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
                    onTap: () {
                      setState(() => selectedIndex = index);
                      // Refresh unread count, but do not mark requests as read.
                      if (index == 4) _loadFriendRequestCount();
                    },
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
  Stack(
  clipBehavior: Clip.none,
  children: [
    Icon(
      icons[index],
      size: 22,
      color: selected
          ? Colors.white
          : const Color(0xFFB9DDF7),
    ),
    if (index == 4 && friendRequestCount > 0)
      Positioned(
        right: -12,
        top: -9,
        child: Container(
          constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
          decoration: BoxDecoration(
            color: const Color(0xFFE53935),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white, width: 1.2),
          ),
          child: Text(
            friendRequestCount > 99 ? '99+' : '$friendRequestCount',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w900, height: 1.1),
          ),
        ),
      ),
  ],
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
                            color: aqua,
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



// HOME PAGE WITH SETTINGS
class HapiHomePage extends StatelessWidget {
  const HapiHomePage({super.key});

  Future<void> _openSettings(BuildContext context) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const HapiSettingsPage()),
    );
  }

  Widget _homeTile(BuildContext context, IconData icon, String title, String subtitle, List<Color> colors) {
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () => showDialog<void>(context: context, builder: (ctx) => AlertDialog(
        icon: Icon(icon, color: blueMid, size: 38),
        title: Text(title),
        content: Text('$subtitle is being prepared for Hapi Tash.'),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK'))],
      )),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: colors, begin: Alignment.topLeft, end: Alignment.bottomRight),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.white.withValues(alpha: .55), width: 1.1),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .16), blurRadius: 12, offset: const Offset(0, 5))],
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
          Container(width: 47, height: 47, decoration: BoxDecoration(color: Colors.white.withValues(alpha: .19), borderRadius: BorderRadius.circular(14), border: Border.all(color: Colors.white38)), child: Icon(icon, color: Colors.white, size: 28)),
          const Spacer(),
          Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w900, letterSpacing: .5)),
          const SizedBox(height: 3),
          Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.white.withValues(alpha: .88), fontSize: 10, fontWeight: FontWeight.w600)),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    return Scaffold(
      backgroundColor: const Color(0xFFF4F8FC),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [blueDark, blueMid, blueLight],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 10, 12, 18),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text('HAPI TASH', style: TextStyle(
                        color: gold, fontSize: 23, fontWeight: FontWeight.w900,
                        letterSpacing: 2,
                      )),
                    ),
                    Material(
                      color: Colors.white.withValues(alpha: .14),
                      shape: const CircleBorder(),
                      child: IconButton(
                        tooltip: 'Settings',
                        onPressed: () => _openSettings(context),
                        icon: const Icon(Icons.settings_rounded, color: Colors.white, size: 25),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 2, 16, 24),
                  children: [
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(colors: [Color(0xFF0A3978), Color(0xFF087ACB), Color(0xFF20B6D5)], begin: Alignment.topLeft, end: Alignment.bottomRight),
                        borderRadius: BorderRadius.circular(23),
                        border: Border.all(color: const Color(0xFFFFD166), width: 1.4),
                        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .20), blurRadius: 18, offset: const Offset(0, 8))],
                      ),
                      child: Row(children: [
                        Container(width: 66, height: 66, decoration: BoxDecoration(shape: BoxShape.circle, gradient: const LinearGradient(colors: [Color(0xFFFFF0A8), Color(0xFFFFC12E), Color(0xFFDA8B00)]), boxShadow: [BoxShadow(color: gold.withValues(alpha: .35), blurRadius: 14)]), child: const Icon(Icons.casino_rounded, color: Color(0xFF704000), size: 39)),
                        const SizedBox(width: 15),
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          const Text('WELCOME TO HAPI TASH', style: TextStyle(color: Color(0xFFFFE49A), fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 1.2)),
                          const SizedBox(height: 5),
                          Text(user?.displayName?.trim().isNotEmpty == true ? user!.displayName! : 'Player', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900)),
                          const SizedBox(height: 3),
                          const Text('Chat • Friends • Party Games', style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600)),
                        ])),
                      ]),
                    ),
                    const SizedBox(height: 22),
                    const Row(children: [Icon(Icons.stars_rounded, color: gold, size: 23), SizedBox(width: 8), Text('PLAY & EXPLORE', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w900, letterSpacing: 1))]),
                    const SizedBox(height: 12),
                    GridView.count(
                      crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: 1.22,
                      children: [
                        _homeTile(context, Icons.casino_rounded, 'LUDO', 'Classic board fun', const [Color(0xFF1B75D0), Color(0xFF20B7D7)]),
                        _homeTile(context, Icons.style_rounded, 'CARD GAMES', 'Play with friends', const [Color(0xFF6B43B8), Color(0xFFAA64D8)]),
                        _homeTile(context, Icons.mic_rounded, 'VOICE ROOMS', 'Talk & make friends', const [Color(0xFF087C83), Color(0xFF35C9B0)]),
                        _homeTile(context, Icons.people_alt_rounded, 'FRIENDS', 'Connect with players', const [Color(0xFFB66A16), Color(0xFFE5A52B)]),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(color: Colors.white.withValues(alpha: .10), borderRadius: BorderRadius.circular(18), border: Border.all(color: Colors.white24)),
                      child: const Row(children: [Icon(Icons.workspace_premium_rounded, color: gold, size: 31), SizedBox(width: 12), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('YOUR HAPI TASH WORLD', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 13)), SizedBox(height: 4), Text('Your rooms, friends and games in one place.', style: TextStyle(color: Colors.white70, fontSize: 12))]))]),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class HapiSettingsPage extends StatelessWidget {
  const HapiSettingsPage({super.key});

  static const _items = <(IconData, String)>[
    (Icons.account_circle_outlined, 'Account Information'),
    (Icons.link_rounded, 'Account Link'),
    (Icons.help_outline_rounded, 'Help Center'),
    (Icons.logout_rounded, 'Logout Account'),
    (Icons.delete_outline_rounded, 'Delete Account'),
    (Icons.info_outline_rounded, 'About the App'),
  ];

  Future<void> _message(BuildContext context, String title, String message) async {
    await showDialog<void>(context: context, builder: (ctx) => AlertDialog(
      title: Text(title), content: Text(message),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK'))],
    ));
  }

  Future<void> _logout(BuildContext context) async {
  final confirm = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Logout Account?'),
      content: const Text(
        'Are you sure you want to log out of Hapi Tash?',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('CANCEL'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('LOGOUT'),
        ),
      ],
    ),
  );

  if (confirm != true || !context.mounted) return;

  // Google account se bhi sign out karo.
  try {
    await GoogleSignIn().signOut();
  } catch (_) {}

  // Firebase se logout karo.
  await FirebaseAuth.instance.signOut();

  if (!context.mounted) return;

  Navigator.of(context).pushAndRemoveUntil(
    MaterialPageRoute(
      builder: (_) => const WelcomeAuthScreen(),
    ),
    (route) => false,
  );
}

  Future<void> _deleteInfo(BuildContext context) async {
    final confirm = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('Delete Account'),
      content: const Text('Account deletion needs secure re-authentication and server-side profile deletion. This action is not enabled yet, so your account will not be deleted from this screen.'),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('CLOSE'))],
    ));
    if (confirm == true && context.mounted) return;
  }

  
Future<void> _select(BuildContext context, String item) async {
  switch (item) {
    case 'Account Information':
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => const AccountInformationPage(),
        ),
      );
      break;

    case 'Account Link':
      await _message(
        context,
        item,
        'Account linking will be available in a future update.',
      );
      break;

    case 'Help Center':
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => const HelpCenterPage(),
    ),
  );
  break;

      
    case 'Logout Account':
      await _logout(context);
      break;

    case 'Delete Account':
      await _deleteInfo(context);
      break;

    case 'About the App':
      await _message(
        context,
        item,
        'Hapi Tash\nGet Chat Friend Party Game\nVersion 1.0.0',
      );
      break;
  }
}


  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF4F8FC),
    appBar: AppBar(
      backgroundColor: blueDark, foregroundColor: Colors.white,
      title: const Text('Settings', style: TextStyle(fontWeight: FontWeight.w900)),
    ),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        for (final item in _items)
          Container(
            margin: const EdgeInsets.only(bottom: 11),
            decoration: BoxDecoration(
              color: Colors.white, borderRadius: BorderRadius.circular(15),
              border: Border.all(color: const Color(0xFFDCE8F4)),
              boxShadow: [BoxShadow(color: blueDark.withValues(alpha: .06), blurRadius: 9, offset: const Offset(0, 3))],
            ),
            child: ListTile(
              onTap: () => _select(context, item.$2),
              leading: Container(
                width: 42, height: 42,
                decoration: BoxDecoration(gradient: const LinearGradient(colors: [blueDark, blueMid]), borderRadius: BorderRadius.circular(12)),
                child: Icon(item.$1, color: Colors.white),
              ),
              title: Text(item.$2, style: const TextStyle(color: Color(0xFF173653), fontWeight: FontWeight.w800)),
              trailing: const Icon(Icons.chevron_right_rounded, color: blueMid),
            ),
          ),
      ],
    ),
  );
}

// ============================================================
// HAPI TASH PROFILE + EDIT PROFILE
// Profile details and public ID are loaded from the Cloudflare API.
// ============================================================

class HapiProfilePage extends StatefulWidget {
  const HapiProfilePage({super.key});

  @override
  State<HapiProfilePage> createState() => _HapiProfilePageState();
}

class _HapiProfilePageState extends State<HapiProfilePage> {
  String displayName = FirebaseAuth.instance.currentUser?.displayName ?? 'Hapi Tash User';
  String bio = 'Hey! I am on Hapi Tash.';
  String gender = 'Non';
  String country = '🇦🇪 United Arab Emirates';
  String birthDate = 'Not set';
  String publicId = 'ID PENDING';
  String? photoUrl;
  File? localDpFile;
  bool isProfileLoading = true;
  final ImagePicker _imagePicker = ImagePicker();

@override
void initState() {
  super.initState();
  _loadCachedThenCloudProfile();
  _loadSavedLocalDp();
}

  String _stringValue(Map<String, dynamic> profile, List<String> keys, String fallback) {
    for (final key in keys) {
      final value = profile[key];
      if (value != null && value.toString().trim().isNotEmpty) {
        return value.toString();
      }
    }
    return fallback;
  }

  Future<void> _loadCachedThenCloudProfile() async {
  // Pehle saved profile load karo.
  try {
    final cachedProfile = await ProfileApi.getCachedMyProfile();

    if (!mounted) return;

    if (cachedProfile != null) {
      setState(() {
        displayName =
            _stringValue(cachedProfile, ['name'], displayName);
        bio = _stringValue(cachedProfile, ['bio'], bio);
        gender = _stringValue(cachedProfile, ['gender'], gender);
        country = _stringValue(cachedProfile, ['country'], country);
        birthDate = _stringValue(
            cachedProfile, ['birth_date', 'birthDate'], birthDate);
        publicId = _stringValue(
            cachedProfile, ['public_id', 'publicId'], 'ID PENDING');
        photoUrl = _stringValue(
            cachedProfile, ['photo_url', 'photoUrl'], photoUrl ?? '');

        if (photoUrl != null && photoUrl!.isEmpty) {
          photoUrl = null;
        }

        isProfileLoading = false;
      });
    }
  } catch (_) {}

  // Phir server se latest profile load karo.
  try {
    final profile = await ProfileApi.createOrGetMyProfile();

    if (!mounted) return;

    setState(() {
      displayName = _stringValue(profile, ['name'], displayName);
      bio = _stringValue(profile, ['bio'], bio);
      gender = _stringValue(profile, ['gender'], gender);
      country = _stringValue(profile, ['country'], country);
      birthDate = _stringValue(
          profile, ['birth_date', 'birthDate'], birthDate);
      publicId = _stringValue(
          profile, ['public_id', 'publicId'], publicId);
      photoUrl = _stringValue(
          profile, ['photo_url', 'photoUrl'], photoUrl ?? '');

      if (photoUrl != null && photoUrl!.isEmpty) {
        photoUrl = null;
      }

      isProfileLoading = false;
    });
  } catch (_) {
    if (!mounted) return;

    setState(() {
      isProfileLoading = false;
    });

    if (publicId == 'ID PENDING') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Could not load your profile. Please check your internet connection and try again.',
          ),
        ),
      );
    }
  }
}

  Future<void> _loadSavedLocalDp() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;
      final prefs = await SharedPreferences.getInstance();
      final savedPath = prefs.getString('hapi_tash_local_dp_path_${user.uid}');
      if (savedPath == null || savedPath.isEmpty) return;
      final savedFile = File(savedPath);
      if (await savedFile.exists() && mounted) {
        setState(() => localDpFile = savedFile);
      }
    } catch (_) {}
  }

  Future<File?> _pickAndCropPhoto() async {
    try {
      final XFile? selected = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 95,
      );
      if (selected == null || !mounted) return null;

      final File? cropped = await Navigator.of(context).push<File>(
        MaterialPageRoute(
          builder: (_) => DpCropEditorPage(imageFile: File(selected.path)),
        ),
      );
      if (cropped == null || !mounted) return null;

      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return null;
      final appDirectory = await getApplicationDocumentsDirectory();
      // A unique filename prevents Flutter's image cache from showing an old DP.
      final permanentLocalCopy = File(
        '${appDirectory.path}/hapi_profile_dp_${user.uid}_${DateTime.now().microsecondsSinceEpoch}.png',
      );
      await cropped.copy(permanentLocalCopy.path);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'hapi_tash_local_dp_path_${user.uid}',
        permanentLocalCopy.path,
      );
      if (!mounted) return null;
      setState(() => localDpFile = permanentLocalCopy);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('DP set on this device. Online sync will be available after R2 setup.'),
        ),
      );
      return permanentLocalCopy;
    } catch (_) {
      if (!mounted) return null;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open the gallery. Please try again.')),
      );
      return null;
    }
  }

  void _openEdit() async {
    final result = await Navigator.of(context).push<ProfileEditResult>(
      MaterialPageRoute(
        builder: (_) => EditHapiProfilePage(
          name: displayName,
          bio: bio,
          gender: gender,
          country: country,
          birthDate: birthDate,
          initialPhotoFile: localDpFile,
          initialPhotoUrl: photoUrl,
          onChangePhoto: _pickAndCropPhoto,
        ),
      ),
    );
    if (result == null || !mounted) return;
    setState(() {
      displayName = result.name;
      bio = result.bio;
      gender = result.gender;
      country = result.country;
      birthDate = result.birthDate;
    });
    try {
      await FirebaseAuth.instance.currentUser?.updateDisplayName(displayName);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final emailName = user?.email?.split('@').first;
    final name = displayName == 'Hapi Tash User' && emailName != null
        ? emailName
        : displayName;
    return Scaffold(
      backgroundColor: const Color(0xFFF4F8FC),
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverAppBar(
              pinned: true,
              backgroundColor: blueDark,
              foregroundColor: Colors.white,
              title: const Text('My Profile', style: TextStyle(fontWeight: FontWeight.w900)),
              actions: [
                Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: TextButton.icon(
                    onPressed: _openEdit,
                    icon: const Icon(Icons.edit_outlined, color: Colors.white, size: 18),
                    label: const Text('Edit Profile', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                  ),
                ),
              ],
            ),
            SliverToBoxAdapter(
              child: Column(
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(18, 26, 18, 22),
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [blueDark, blueMid, blueLight],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.vertical(bottom: Radius.circular(26)),
                    ),
                    child: Column(
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Container(
                              width: 86, height: 86,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: Colors.white,
                                border: Border.all(color: gold, width: 3),
                                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .2), blurRadius: 12)],
                              ),
                              child: ClipOval(
                                child: localDpFile != null
                                    ? Image.file(localDpFile!, fit: BoxFit.contain, width: 86, height: 86)
                                    : photoUrl != null
                                        ? Image.network(photoUrl!, fit: BoxFit.contain, width: 86, height: 86)
                                        : const Icon(Icons.person, color: blueDark, size: 48),
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(name, maxLines: 1, overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w900)),
                                  const SizedBox(height: 9),
                                  _PublicIdBadge(value: publicId, premium: publicId == '111123' || publicId == '111124'),
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      Icon(gender.toLowerCase() == 'female' ? Icons.female_rounded : gender.toLowerCase() == 'male' ? Icons.male_rounded : Icons.person_outline_rounded, color: aqua, size: 17),
                                      const SizedBox(width: 4),
                                      Text(gender, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
                                      const SizedBox(width: 12),
                                      Text(country.split(' ').first, style: const TextStyle(fontSize: 17)),
                                      const SizedBox(width: 5),
                                      Expanded(child: Text(country.replaceFirst(RegExp(r'^\S+\s*'), ''), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700))),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Text(bio, style: const TextStyle(color: Colors.white, fontSize: 13, height: 1.4)),
                        ),
                        const SizedBox(height: 18),
                        Container(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          decoration: BoxDecoration(color: Colors.white.withValues(alpha: .13), borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.white24)),
                          child: const Row(
                            children: [
                              _ProfileStat(value: '0', label: 'Followers'),
                              _ProfileStat(value: '0', label: 'Following'),
                              _ProfileStat(value: '0', label: 'Visitors'),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 20, 16, 28),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _sectionHeading('PROFILE COLLECTION'),
                        const SizedBox(height: 10),
                        _ProfileMenuTile(icon: Icons.style_rounded, title: 'Card', subtitle: 'Choose your card style', onTap: () => _comingSoon(context, 'Card')),
                        _ProfileMenuTile(icon: Icons.crop_portrait_rounded, title: 'Frame', subtitle: 'Profile picture frames', onTap: () => _comingSoon(context, 'Frame')),
                        _ProfileMenuTile(icon: Icons.palette_rounded, title: 'Themes', subtitle: 'Personalise your profile', onTap: () => _comingSoon(context, 'Themes')),
                        _ProfileMenuTile(icon: Icons.auto_awesome_rounded, title: 'Ornament', subtitle: 'Decorative profile effects', onTap: () => _comingSoon(context, 'Ornament')),
                        _ProfileMenuTile(icon: Icons.login_rounded, title: 'Entry', subtitle: 'Room entry effects', onTap: () => _comingSoon(context, 'Entry')),
                        _ProfileMenuTile(icon: Icons.account_balance_wallet_rounded, title: 'My Wallet', subtitle: 'Wallet overview', onTap: () => _comingSoon(context, 'My Wallet')),
                        const SizedBox(height: 12),
                        _sectionHeading('BADGES'),
                        const SizedBox(height: 10),
                        _ProfileMenuTile(icon: Icons.card_giftcard_rounded, title: 'Gifting Badge', onTap: () => _comingSoon(context, 'Gifting Badge')),
                        _ProfileMenuTile(icon: Icons.workspace_premium_rounded, title: 'Royal Badge', onTap: () => _comingSoon(context, 'Royal Badge')),
                        _ProfileMenuTile(icon: Icons.diamond_rounded, title: 'HVIP', onTap: () => _comingSoon(context, 'HVIP')),
                        _ProfileMenuTile(icon: Icons.monetization_on_rounded, title: 'Money Badge', onTap: () => _comingSoon(context, 'Money Badge')),
                        _ProfileMenuTile(icon: Icons.sports_esports_rounded, title: 'Game Badge', onTap: () => _comingSoon(context, 'Game Badge')),
                        _ProfileMenuTile(icon: Icons.meeting_room_rounded, title: 'Room Badge', onTap: () => _comingSoon(context, 'Room Badge')),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}



class AccountInformationPage extends StatefulWidget {
  const AccountInformationPage({super.key});

  @override
  State<AccountInformationPage> createState() =>
      _AccountInformationPageState();
}

class _AccountInformationPageState
    extends State<AccountInformationPage> {
  String name = 'Loading...';
  String publicId = 'Loading...';
  String birthDate = 'Not set';
  bool isLoading = true;
  bool showPasswordInfo = false;

  final user = FirebaseAuth.instance.currentUser;

  bool get hasEmailPassword {
    return user?.providerData.any(
          (provider) => provider.providerId == 'password',
        ) ??
        false;
  }

  @override
  void initState() {
    super.initState();
    _loadInformation();
  }

  Future<void> _loadInformation() async {
    try {
      final profile = await ProfileApi.getCachedMyProfile();

      if (!mounted) return;

      setState(() {
        name = profile?['name']?.toString() ??
            user?.displayName ??
            'Hapi Tash User';

        publicId = (profile?['public_id'] ??
                profile?['publicId'] ??
                'ID PENDING')
            .toString();

        birthDate = (profile?['birth_date'] ??
                profile?['birthDate'] ??
                'Not set')
            .toString();

        isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        name = user?.displayName ?? 'Hapi Tash User';
        isLoading = false;
      });
    }
  }

  Future<void> _changePassword() async {
    if (!hasEmailPassword) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Your password is managed by Google. '
            'You cannot change it here.',
          ),
        ),
      );
      return;
    }

    


    final newController = TextEditingController();
    final confirmController = TextEditingController();

    final confirmed = await showDialog<bool>(
  context: context,
  builder: (ctx) {
    bool obscureNew = true;
    bool obscureConfirm = true;

    return StatefulBuilder(
      builder: (ctx, setDialogState) {
        return Dialog(
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 24,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(22),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Change Password',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 24),

                    TextField(
                      controller: newController,
                      obscureText: obscureNew,
                      decoration: InputDecoration(
                        labelText: 'New Password',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        suffixIcon: IconButton(
                          icon: Icon(
                            obscureNew
                                ? Icons.visibility_off
                                : Icons.visibility,
                          ),
                          onPressed: () => setDialogState(
                            () => obscureNew = !obscureNew,
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 16),

                    TextField(
                      controller: confirmController,
                      obscureText: obscureConfirm,
                      decoration: InputDecoration(
                        labelText: 'Confirm Password',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        suffixIcon: IconButton(
                          icon: Icon(
                            obscureConfirm
                                ? Icons.visibility_off
                                : Icons.visibility,
                          ),
                          onPressed: () => setDialogState(
                            () => obscureConfirm = !obscureConfirm,
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 28),

                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.pop(ctx, false),
                            child: const Text('CANCEL'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: Colors.black,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                vertical: 14,
                              ),
                            ),
                            onPressed: () => Navigator.pop(ctx, true),
                            child: const Text('CHANGE'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  },
);

    if (confirmed != true) {
      newController.dispose();
      confirmController.dispose();
      return;
    }

    final newPassword = newController.text.trim();
    final confirmPassword = confirmController.text.trim();

    newController.dispose();
    confirmController.dispose();

    if (newPassword.length < 6) {
      _showMessage('Password must be at least 6 characters.');
      return;
    }

    if (newPassword != confirmPassword) {
      _showMessage('Passwords do not match.');
      return;
    }

    try {
      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser == null) return;

      await currentUser.updatePassword(newPassword);

      if (!mounted) return;
      _showMessage('Password changed successfully.');
    } on FirebaseAuthException catch (e) {
      if (e.code == 'requires-recent-login') {
        await _reauthenticateAndChange(newPassword);
      } else {
        _showMessage(e.message ?? 'Could not change password.');
      }
    } catch (_) {
      _showMessage('Something went wrong. Please try again.');
    }
  }

  Future<void> _reauthenticateAndChange(String newPassword) async {
    final currentController = TextEditingController();

    final currentPassword = await showDialog<String>(
  context: context,
  builder: (ctx) => Dialog(
    insetPadding: const EdgeInsets.symmetric(
      horizontal: 20,
      vertical: 24,
    ),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 420),
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Verify Your Account',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 24),
            TextField(
              controller: currentController,
              obscureText: true,
              decoration: InputDecoration(
                labelText: 'Current Password',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 28),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('CANCEL'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.black,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        vertical: 14,
                      ),
                    ),
                    onPressed: () => Navigator.pop(
                      ctx,
                      currentController.text,
                    ),
                    child: const Text('VERIFY'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  ),
);

    currentController.dispose();

    if (currentPassword == null || currentPassword.isEmpty) return;

    try {
      final currentUser = FirebaseAuth.instance.currentUser;
      final email = currentUser?.email;

      if (currentUser == null || email == null) return;

      final credential = EmailAuthProvider.credential(
        email: email,
        password: currentPassword,
      );

      await currentUser.reauthenticateWithCredential(credential);
      await currentUser.updatePassword(newPassword);

      if (!mounted) return;
      _showMessage('Password changed successfully.');
    } on FirebaseAuthException catch (e) {
      _showMessage(e.message ?? 'Verification failed.');
    } catch (_) {
      _showMessage('Could not change password.');
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Widget _infoRow(String label, String value, IconData icon) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2EAF3)),
      ),
      child: Row(
        children: [
          Icon(icon, color: blueDark),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    color: Colors.grey,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  value,
                  style: const TextStyle(
                    color: Colors.black87,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

Future<void> _openGooglePasswordSettings() async {
  final uri = Uri.parse(
    'https://myaccount.google.com/signinoptions/password',
  );

  try {
    final opened = await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    );

    if (!opened && mounted) {
      _showMessage('Could not open Google Password Settings.');
    }
  } catch (_) {
    if (mounted) {
      _showMessage('Could not open Google Password Settings.');
    }
  }
}




  

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F8FC),
      appBar: AppBar(
        title: const Text(
          'Account Information',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        backgroundColor: blueDark,
        foregroundColor: Colors.white,
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(18),
              children: [
                _infoRow(
                  'Name',
                  name,
                  Icons.person_outline,
                ),
                _infoRow(
                  'Public ID',
                  publicId,
                  Icons.badge_outlined,
                ),
                _infoRow(
                  'Date of Birth',
                  birthDate,
                  Icons.calendar_today_outlined,
                ),
                _infoRow(
                  'Email',
                  user?.email ?? 'Not available',
                  Icons.email_outlined,
                ),
                Container(
                  margin: const EdgeInsets.only(bottom: 16),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: const Color(0xFFE2EAF3),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.lock_outline,
                        color: blueDark,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Password',
                              style: TextStyle(
                                color: Colors.grey,
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              showPasswordInfo
                                  ? 'Password is protected'
                                  : '••••••••',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => setState(
                          () => showPasswordInfo = !showPasswordInfo,
                        ),
                        icon: Icon(
                          showPasswordInfo
                              ? Icons.visibility_off
                              : Icons.visibility,
                          color: blueDark,
                        ),
                      ),
                    ],
                  ),
                ),
                
SizedBox(
  height: 52,
  child: FilledButton.icon(
    onPressed: hasEmailPassword
        ? _changePassword
        : _openGooglePasswordSettings,
    icon: const Icon(Icons.lock_reset),
    label: Text(
      hasEmailPassword
          ? 'Change Password'
          : 'Change Google Password',
      style: const TextStyle(fontWeight: FontWeight.w800),
    ),
    style: FilledButton.styleFrom(
      backgroundColor: aqua,
      foregroundColor: blueDark,
    ),
  ),
),
                
                    
                if (!hasEmailPassword)
                  const Padding(
                    padding: EdgeInsets.only(top: 12),
                    child: Text(
                      'Google account password is managed by Google.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey),
                    ),
                  ),
              ],
            ),
    );
  }
}



class _ProfileStat extends StatelessWidget {
  const _ProfileStat({required this.value, required this.label});
  final String value;
  final String label;
  @override
  Widget build(BuildContext context) => Expanded(
    child: Column(children: [
      Text(value, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900)),
      const SizedBox(height: 3),
      Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w600)),
    ]),
  );
}

class _PublicIdBadge extends StatefulWidget {
  const _PublicIdBadge({required this.value, required this.premium});
  final String value;
  final bool premium;
  @override
  State<_PublicIdBadge> createState() => _PublicIdBadgeState();
}

class _PublicIdBadgeState extends State<_PublicIdBadge> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 2200))..repeat();
  @override
  void dispose() { _controller.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    if (!widget.premium) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: .14), borderRadius: BorderRadius.circular(7), border: Border.all(color: Colors.white54)),
        child: Text(widget.value, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w900, letterSpacing: 1.2)),
      );
    }
    return AnimatedBuilder(
      animation: _controller,
      builder: (_, child) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Color(0xFFFFF2A6), Color(0xFFFFC928), Color(0xFFFFE98A), Color(0xFFD58A00)]),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFFFFECA0), width: 2),
          boxShadow: [BoxShadow(color: gold.withValues(alpha: .35 + (_controller.value * .35)), blurRadius: 9 + _controller.value * 12)],
        ),
        child: ShaderMask(
          shaderCallback: (bounds) => LinearGradient(
            begin: Alignment(-1.5 + 3 * _controller.value, 0),
            end: Alignment(-.5 + 3 * _controller.value, 0),
            colors: const [Color(0xFF9B4D00), Color(0xFFFFFDE0), Color(0xFF9B4D00)],
          ).createShader(bounds),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('GOLDEN CARD ID', style: TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w900, letterSpacing: 1.25, shadows: [Shadow(color: Colors.brown, blurRadius: 2)])),
              const SizedBox(height: 7),
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(widget.value, style: const TextStyle(color: Colors.white, fontSize: 23, fontWeight: FontWeight.w900, letterSpacing: 2, shadows: [Shadow(color: Colors.brown, blurRadius: 3, offset: Offset(1, 2))])),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProfileMenuTile extends StatelessWidget {
  const _ProfileMenuTile({required this.icon, required this.title, this.subtitle, required this.onTap});
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 10),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(15), border: Border.all(color: const Color(0xFFDCE8F4)), boxShadow: [BoxShadow(color: blueDark.withValues(alpha: .07), blurRadius: 10, offset: const Offset(0, 3))]),
    child: ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 5),
      leading: Container(width: 42, height: 42, decoration: BoxDecoration(gradient: const LinearGradient(colors: [blueDark, blueMid]), borderRadius: BorderRadius.circular(12)), child: Icon(icon, color: Colors.white, size: 22)),
      title: Text(title, style: const TextStyle(color: Color(0xFF173653), fontWeight: FontWeight.w900, fontSize: 14)),
      subtitle: subtitle == null ? null : Text(subtitle!, style: const TextStyle(color: Colors.black54, fontSize: 11)),
      trailing: const Icon(Icons.chevron_right_rounded, color: blueMid),
    ),
  );
}

Widget _sectionHeading(String text) => Container(
  width: double.infinity,
  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
  decoration: BoxDecoration(gradient: const LinearGradient(colors: [blueDark, blueMid]), borderRadius: BorderRadius.circular(10)),
  child: Text(text, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, letterSpacing: 1.2, fontSize: 12)),
);

void _comingSoon(BuildContext context, String item) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$item will be available in a future update.')));
}

class ProfileEditResult {
  ProfileEditResult({required this.name, required this.bio, required this.gender, required this.country, required this.birthDate});
  final String name, bio, gender, country, birthDate;
}

class EditHapiProfilePage extends StatefulWidget {
  const EditHapiProfilePage({super.key, required this.name, required this.bio, required this.gender, required this.country, required this.birthDate, this.initialPhotoFile, this.initialPhotoUrl, required this.onChangePhoto});
  final String name, bio, gender, country, birthDate;
  final File? initialPhotoFile;
  final String? initialPhotoUrl;
  final Future<File?> Function() onChangePhoto;
  @override
  State<EditHapiProfilePage> createState() => _EditHapiProfilePageState();
}

class _EditHapiProfilePageState extends State<EditHapiProfilePage> {
  File? _previewDpFile;
  late final nameController = TextEditingController(text: widget.name);
  late final bioController = TextEditingController(text: widget.bio);
  late String gender = widget.gender;
  late String country = widget.country;
  List<String> get _initialBirthDateParts {
    final raw = widget.birthDate.trim();
    if (raw.isEmpty || raw == 'Not set') return ['Day', 'Month', 'Year'];
    final parts = raw.contains('-') ? raw.split('-').reversed.toList() : raw.split('/');
    if (parts.length != 3) return ['Day', 'Month', 'Year'];
    final parsedDay = int.tryParse(parts[0]);
    final parsedMonth = int.tryParse(parts[1]);
    final parsedYear = int.tryParse(parts[2]);
    if (parsedDay == null || parsedMonth == null || parsedYear == null || parsedDay < 1 || parsedDay > 31 || parsedMonth < 1 || parsedMonth > 12) {
      return ['Day', 'Month', 'Year'];
    }
    return [parsedDay.toString(), parsedMonth.toString(), parsedYear.toString()];
  }

  late String day = _initialBirthDateParts[0];
  late String month = _initialBirthDateParts[1];
  late String year = _initialBirthDateParts[2];

  @override
  void initState() {
    super.initState();
    _previewDpFile = widget.initialPhotoFile;
  }

  static const countries = <String>[
    '🇦🇫 Afghanistan','🇦🇱 Albania','🇩🇿 Algeria','🇦🇷 Argentina','🇦🇺 Australia','🇦🇹 Austria','🇧🇭 Bahrain','🇧🇩 Bangladesh','🇧🇪 Belgium','🇧🇷 Brazil',
    '🇨🇦 Canada','🇨🇱 Chile','🇨🇳 China','🇨🇴 Colombia','🇩🇰 Denmark','🇪🇬 Egypt','🇫🇮 Finland','🇫🇷 France','🇩🇪 Germany','🇬🇷 Greece',
    '🇭🇰 Hong Kong','🇮🇳 India','🇮🇩 Indonesia','🇮🇷 Iran','🇮🇶 Iraq','🇮🇪 Ireland','🇮🇹 Italy','🇯🇵 Japan','🇯🇴 Jordan','🇰🇪 Kenya',
    '🇰🇼 Kuwait','🇱🇧 Lebanon','🇱🇾 Libya','🇲🇾 Malaysia','🇲🇻 Maldives','🇲🇽 Mexico','🇲🇦 Morocco','🇳🇵 Nepal','🇳🇱 Netherlands','🇳🇿 New Zealand',
    '🇳🇬 Nigeria','🇳🇴 Norway','🇴🇲 Oman','🇵🇰 Pakistan','🇵🇸 Palestine','🇵🇭 Philippines','🇵🇱 Poland','🇵🇹 Portugal','🇶🇦 Qatar','🇷🇴 Romania',
    '🇷🇺 Russia','🇸🇦 Saudi Arabia','🇷🇸 Serbia','🇸🇬 Singapore','🇿🇦 South Africa','🇰🇷 South Korea','🇪🇸 Spain','🇱🇰 Sri Lanka','🇸🇪 Sweden','🇨🇭 Switzerland',
    '🇸🇾 Syria','🇹🇼 Taiwan','🇹🇭 Thailand','🇹🇳 Tunisia','🇹🇷 Turkey','🇺🇦 Ukraine','🇦🇪 United Arab Emirates','🇬🇧 United Kingdom','🇺🇸 United States','🇺🇿 Uzbekistan',
    '🇻🇳 Vietnam','🇾🇪 Yemen','🇦🇲 Armenia','🇦🇿 Azerbaijan','🇧🇹 Bhutan','🇧🇴 Bolivia','🇧🇬 Bulgaria','🇰🇭 Cambodia','🇨🇷 Costa Rica','🇭🇷 Croatia',
    '🇨🇾 Cyprus','🇨🇿 Czechia','🇪🇹 Ethiopia','🇬🇪 Georgia','🇬🇭 Ghana','🇭🇺 Hungary','🇮🇸 Iceland','🇯🇲 Jamaica','🇱🇦 Laos','🇱🇺 Luxembourg',
  ];

  @override
  void dispose() { nameController.dispose(); bioController.dispose(); super.dispose(); }

  Widget _input(String label, TextEditingController controller, {int maxLines = 1}) => Padding(
    padding: const EdgeInsets.only(bottom: 15),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: const TextStyle(color: Color(0xFF173653), fontWeight: FontWeight.w900, fontSize: 12)),
      const SizedBox(height: 7),
      TextField(controller: controller, maxLines: maxLines, style: const TextStyle(color: Color(0xFF173653)), decoration: InputDecoration(filled: true, fillColor: Colors.white, contentPadding: const EdgeInsets.all(14), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFDCE8F4))), enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFDCE8F4))))),
    ]),
  );

  @override
  Widget build(BuildContext context) {
    final days = List.generate(31, (i) => '${i + 1}');
    final months = List.generate(12, (i) => '${i + 1}');
    final years = List.generate(100, (i) => '${DateTime.now().year - i}');
    return Scaffold(
      backgroundColor: const Color(0xFFF4F8FC),
      appBar: AppBar(backgroundColor: blueDark, foregroundColor: Colors.white, title: const Text('Edit Profile', style: TextStyle(fontWeight: FontWeight.w900))),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 30),
          children: [
            Center(
              child: Column(children: [
                Container(
                  width: 94, height: 94,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white, border: Border.all(color: blueMid, width: 2)),
                  child: ClipOval(
                    child: _previewDpFile != null
                        ? Image.file(_previewDpFile!, fit: BoxFit.contain)
                        : (widget.initialPhotoUrl != null && widget.initialPhotoUrl!.isNotEmpty)
                            ? Image.network(widget.initialPhotoUrl!, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const Icon(Icons.person, size: 54, color: blueMid))
                            : const Icon(Icons.person, size: 54, color: blueMid),
                  ),
                ),
                TextButton.icon(
                  onPressed: () async {
                    final picked = await widget.onChangePhoto();
                    if (picked != null && mounted) setState(() => _previewDpFile = picked);
                  },
                  icon: const Icon(Icons.camera_alt_rounded),
                  label: const Text('Change DP'),
                ),
              ]),
            ),
            _input('NAME', nameController),
            _input('BIO', bioController, maxLines: 3),
            const Text('GENDER', style: TextStyle(color: Color(0xFF173653), fontWeight: FontWeight.w900, fontSize: 12)),
            const SizedBox(height: 8),
            Row(children: [
              _genderChoice('Male', Icons.male, const Color(0xFF2584E8), const Color(0xFFE7F1FF)),
              const SizedBox(width: 8),
              _genderChoice('Female', Icons.female, const Color(0xFFE66CA8), const Color(0xFFFCE8F1)),
              const SizedBox(width: 8),
              _genderChoice('Non', null, const Color(0xFF496174), const Color(0xFFEAF0F5)),
            ]),
            const SizedBox(height: 17),
            const Text('DATE OF BIRTH', style: TextStyle(color: Color(0xFF173653), fontWeight: FontWeight.w900, fontSize: 12)),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: _dateDropdown('Date', day, days, (v) => setState(() => day = v!))),
              const SizedBox(width: 8),
              Expanded(child: _dateDropdown('Month', month, months, (v) => setState(() => month = v!))),
              const SizedBox(width: 8),
              Expanded(child: _dateDropdown('Year', year, years, (v) => setState(() => year = v!))),
            ]),
            const SizedBox(height: 17),
            const Text('COUNTRY', style: TextStyle(color: Color(0xFF173653), fontWeight: FontWeight.w900, fontSize: 12)),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue: countries.contains(country)
                  ? country
                  : countries.firstWhere((c) => c.endsWith(country), orElse: () => countries.first),
              isExpanded: true,
              decoration: InputDecoration(filled: true, fillColor: Colors.white, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
              style: const TextStyle(color: Colors.black, fontWeight: FontWeight.w700, fontSize: 14),
              dropdownColor: Colors.white,
              items: countries.map((c) => DropdownMenuItem(value: c, child: Text(c, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.black, fontWeight: FontWeight.w700)))).toList(),
              onChanged: (v) => setState(() => country = v!),
            ),
            const SizedBox(height: 22),
            SizedBox(height: 52, child: FilledButton(
              style: FilledButton.styleFrom(backgroundColor: blueMid, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13))),
              onPressed: () async {
                if (nameController.text.trim().isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please enter your name.')));
                  return;
                }
                final hasCompleteDob = day != 'Day' && month != 'Month' && year != 'Year';
                final dob = hasCompleteDob ? '$day/${month.padLeft(2, '0')}/$year' : 'Not set';
                final apiDob = hasCompleteDob ? '$year-${month.padLeft(2, '0')}-${day.padLeft(2, '0')}' : null;
                try {
                  await ProfileApi.updateMyProfile(fields: {
                    'name': nameController.text.trim(),
                    'bio': bioController.text.trim(),
                    'gender': gender,
                    'country': country,
                    'birthDate': apiDob,
                  });
                  if (!context.mounted) return;
                  Navigator.pop(context, ProfileEditResult(name: nameController.text.trim(), bio: bioController.text.trim(), gender: gender, country: country, birthDate: dob));
                } catch (_) {
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not save your profile. Please check your internet connection and try again.')));
                }
              },
              child: const Text('SAVE', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.2)),
            )),
          ],
        ),
      ),
    );
  }

  Widget _genderChoice(String label, IconData? icon, Color color, Color bg) {
    final selected = gender == label;
    return Expanded(child: InkWell(
      onTap: () => setState(() => gender = label),
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 13),
        decoration: BoxDecoration(color: selected ? bg : Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: selected ? color : const Color(0xFFDCE8F4), width: selected ? 1.8 : 1)),
        child: Column(children: [
          if (icon != null) Icon(icon, color: color, size: 25),
          if (icon == null) const SizedBox(height: 25),
          const SizedBox(height: 4),
          Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w900, fontSize: 12)),
        ]),
      ),
    ));
  }

  Widget _dateDropdown(String label, String value, List<String> values, ValueChanged<String?> onChanged) => DropdownButtonFormField<String>(
    initialValue: values.contains(value) ? value : null,
    isExpanded: true,
    decoration: InputDecoration(hintText: label, filled: true, fillColor: Colors.white, contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12), border: OutlineInputBorder(borderRadius: BorderRadius.circular(11))),
    style: const TextStyle(color: Colors.black, fontWeight: FontWeight.w800, fontSize: 14),
    dropdownColor: Colors.white,
    items: values.map((v) => DropdownMenuItem(value: v, child: Text(v, style: const TextStyle(color: Colors.black, fontWeight: FontWeight.w700)))).toList(),
    onChanged: onChanged,
  );
}


// FULL-SCREEN DP EDITOR - square crop frame with edge/corner guides.
class DpCropEditorPage extends StatefulWidget {
  const DpCropEditorPage({super.key, required this.imageFile});
  final File imageFile;

  @override
  State<DpCropEditorPage> createState() => _DpCropEditorPageState();
}

class _DpCropEditorPageState extends State<DpCropEditorPage> {
  final GlobalKey _cropKey = GlobalKey();
  final TransformationController _transformController =
      TransformationController();
  double _scale = 1;
  bool _saving = false;

  @override
  void dispose() {
    _transformController.dispose();
    super.dispose();
  }

  void _resetZoom() {
    _transformController.value = Matrix4.identity();
    setState(() => _scale = 1);
  }

  Future<void> _saveCrop() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final boundary =
          _cropKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) throw Exception('Crop area is not ready');

      final ui.Image image = await boundary.toImage(pixelRatio: 3);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (byteData == null) throw Exception('Could not create cropped image');

      final output = File(
        '${Directory.systemTemp.path}/hapi_dp_${DateTime.now().millisecondsSinceEpoch}.png',
      );
      await output.writeAsBytes(byteData.buffer.asUint8List(), flush: true);
      if (!mounted) return;
      Navigator.of(context).pop(output);
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not save this photo. Please try again.'),
        ),
      );
    }
  }



  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFF05070D),
        appBar: AppBar(
          backgroundColor: blueDark,
          foregroundColor: Colors.white,
          title: const Text(
            'Adjust Profile Picture',
            style: TextStyle(fontWeight: FontWeight.w900),
          ),
          actions: [
            IconButton(
              tooltip: 'Reset zoom',
              onPressed: _saving ? null : _resetZoom,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(18, 14, 18, 12),
                child: Text(
                  'The full gallery photo appears first. Pinch to zoom in or out, then move it if needed.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final availableSide = constraints.maxWidth < constraints.maxHeight
                        ? constraints.maxWidth
                        : constraints.maxHeight;
                    final side = (availableSide - 36)
                        .clamp(1.0, 10000.0)
                        .toDouble();
                    return Center(
                      child: SizedBox.square(
                        dimension: side,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            RepaintBoundary(
                              key: _cropKey,
                              child: ClipRect(
                                child: ColoredBox(
                                  color: Colors.white,
                                  child: InteractiveViewer(
                                    transformationController:
                                        _transformController,
                                    minScale: 0.5,
                                    maxScale: 5,
                                    panEnabled: true,
                                    scaleEnabled: true,
                                    boundaryMargin: const EdgeInsets.all(400),
                                    onInteractionUpdate: (details) {
                                      setState(() {
                                        _scale = _transformController.value
                                            .getMaxScaleOnAxis();
                                      });
                                    },
                                    child: SizedBox.square(
                                      dimension: side,
                                      child: Image.file(
                                        widget.imageFile,
                                        fit: BoxFit.contain,
                                        errorBuilder: (context, error, stack) =>
                                            const Center(
                                          child: Icon(
                                            Icons.broken_image_rounded,
                                            color: Colors.white,
                                            size: 48,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            IgnorePointer(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 2.5,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 4),
                child: Text(
                  'Zoom: ${_scale.toStringAsFixed(1)}x',
                  style: const TextStyle(
                    color: aqua,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _saving
                            ? null
                            : () => Navigator.of(context).pop(),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: const BorderSide(color: aqua),
                          padding: const EdgeInsets.symmetric(vertical: 15),
                        ),
                        child: const Text(
                          'CANCEL',
                          style: TextStyle(fontWeight: FontWeight.w900),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _saving ? null : _saveCrop,
                        style: FilledButton.styleFrom(
                          backgroundColor: blueMid,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 15),
                        ),
                        icon: _saving
                            ? const SizedBox(
                                width: 17,
                                height: 17,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.check_circle_rounded),
                        label: Text(
                          _saving ? 'SAVING' : 'SAVE DP',
                          style: const TextStyle(fontWeight: FontWeight.w900),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
}



class FriendPage extends StatefulWidget {
  const FriendPage({
    super.key,
    this.onUnreadCountChanged,
  });

  final ValueChanged<int>? onUnreadCountChanged;

  @override
  State<FriendPage> createState() => _FriendPageState();
}

class _FriendPageState extends State<FriendPage> {
  List<Map<String, dynamic>> friends = [];
  List<Map<String, dynamic>> friendRequests = [];

  int selectedTab = 0;
  bool showSearch = false;
  int friendRequestCount = 0;
  int unreadMessageCount = 0;
  Timer? _friendSyncTimer;
  bool _loadingFriends = false;

  final List<String> tabs = [
    'Friend',
    'Message',
    'Online\nFriend',
    'Friend\nRequest',
    'Recently\nPlayed',
  ];

  final List<IconData> tabIcons = [
    Icons.people_outline,
    Icons.message_outlined,
    Icons.circle,
    Icons.person_add_alt_1,
    Icons.history,
  ];

  final List<String> descriptions = [
    'Your friends will appear here.',
    'Your conversations will appear here.',
    'Your online friends will appear here.',
    'Your friend requests will appear here.',
    'Your recently played friends will appear here.',
  ];

  @override
  void initState() {
    super.initState();
    _loadFriends();
    _refreshUnreadCount();
    // Keep the list in sync when the other user removes this friendship.
    _friendSyncTimer = Timer.periodic(
      const Duration(seconds: 12),
      (_) {
        if (mounted && selectedTab == 0) _loadFriends();
        if (mounted) _refreshUnreadCount();
      },
    );
  }

  @override
  void dispose() {
    _friendSyncTimer?.cancel();
    super.dispose();
  }

  // Friends background mein load honge, spinner nahi dikhega.
  Future<void> _loadFriends() async {
    if (_loadingFriends) return;
    _loadingFriends = true;
    try {
      final result = await FriendApi.getFriends();

      if (!mounted) return;

      setState(() {
        friends = (result['friends'] as List? ?? [])
            .map((item) => Map<String, dynamic>.from(item))
            .toList();
      });
    } catch (_) {
      // Network issue par current list ko disturb nahi karna.
    } finally {
      _loadingFriends = false;
    }
  }

  Future<void> _refreshUnreadCount() async {
    try {
      final result = await FriendApi.getFriendRequestCount();

      if (!mounted) return;

      final count = int.tryParse('${result['count'] ?? 0}') ?? 0;

      final messageResult = await FriendApi.getMessageCount();
      final messageCount =
          int.tryParse('${messageResult['count'] ?? 0}') ?? 0;

      if (!mounted) return;

      setState(() {
        friendRequestCount = count;
        unreadMessageCount = messageCount;
      });

      widget.onUnreadCountChanged?.call(count + messageCount);
    } catch (_) {
      // Keep last known count.
    }
  }

  Future<void> _loadFriendRequests() async {
    try {
      final result = await FriendApi.getFriendRequests();

      if (!mounted) return;

      setState(() {
        friendRequests = (result['requests'] as List? ?? [])
            .map((item) => Map<String, dynamic>.from(item))
            .toList();
      });
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not load requests: $error'),
        ),
      );
    }
  }

  Future<void> _openFriendRequests() async {
    setState(() => selectedTab = 3);

    try {
      await FriendApi.markFriendRequestsRead();
      await _refreshUnreadCount();
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Could not update request notifications: $error',
          ),
        ),
      );
    }

    await _loadFriendRequests();
  }

  Future<void> _showFriendActions(
    Map<String, dynamic> friend,
  ) async {
    final displayName = (friend['nickname'] ?? friend['name'] ?? 'Friend').toString();
    final choice = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        title: Text(
          displayName,
          style: const TextStyle(
            color: blueDark,
            fontWeight: FontWeight.w900,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _friendActionTile(dialogContext, Icons.person_outline, 'Profile', 'profile'),
            _friendActionTile(dialogContext, Icons.message_outlined, 'Message', 'message'),
            _friendActionTile(dialogContext, Icons.delete_outline, 'Delete', 'delete'),
            _friendActionTile(dialogContext, Icons.close, 'Cancel', 'cancel'),
          ],
        ),
      ),
    );

    if (!mounted || choice == null || choice == 'cancel') return;

    if (choice == 'message') {
      await Navigator.push<int>(
        context,
        MaterialPageRoute(builder: (_) => ChatPage(friend: friend)),
      );
      if (mounted) await _refreshUnreadCount();
    } else if (choice == 'profile') {
      await Navigator.push<void>(
        context,
        MaterialPageRoute(
          builder: (_) => FriendProfilePage(
            friend: friend,
            onNicknameChanged: (nickname) {
              if (!mounted) return;
              setState(() {
                final index = friends.indexWhere(
                  (item) => '${item['public_id']}' == '${friend['public_id']}',
                );
                if (index != -1) friends[index]['nickname'] = nickname;
              });
            },
          ),
        ),
      );
      if (mounted) await _loadFriends();
    } else if (choice == 'delete') {
      await _confirmDeleteFriend(friend);
    }
  }

  Future<void> _confirmDeleteFriend(Map<String, dynamic> friend) async {
    final publicId = (friend['public_id'] ?? '').toString();
    if (publicId.isEmpty) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: const Text(
          'Remove Friend?',
          style: TextStyle(color: blueDark, fontWeight: FontWeight.w900),
        ),
        content: Text(
          'Remove ${(friend['nickname'] ?? friend['name'] ?? 'this friend')} from your Friend list? Your conversation and all messages between you will also be deleted for both users. Both accounts and all other user data will remain safe.',
          style: const TextStyle(color: Color(0xFF40566B), height: 1.45),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
        actions: [
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(dialogContext, false),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: blueDark,
                    side: const BorderSide(color: Color(0xFFD5E2EF)),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text('Cancel', style: TextStyle(fontWeight: FontWeight.w800)),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: () => Navigator.pop(dialogContext, true),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFD9434D),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text('Delete', style: TextStyle(fontWeight: FontWeight.w900)),
                ),
              ),
            ],
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      await FriendApi.deleteFriend(publicId);
      if (!mounted) return;
      setState(() {
        friends.removeWhere((item) => '${item['public_id']}' == publicId);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Friend and chat history deleted. Both accounts remain safe.')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not remove friend: $error')),
      );
    }
  }

  Widget _friendActionTile(
    BuildContext dialogContext,
    IconData icon,
    String title,
    String value,
  ) {
    return ListTile(
      dense: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      leading: Icon(icon, color: blueDark),
      title: Text(
        title,
        style: const TextStyle(
          color: Color(0xFF173653),
          fontWeight: FontWeight.w700,
        ),
      ),
      onTap: () => Navigator.pop(dialogContext, value),
    );
  }

  Future<void> _respondToRequest(
    int requestId,
    String action,
  ) async {
    try {
      await FriendApi.respondToFriendRequest(
        requestId: requestId,
        action: action,
      );

      await _loadFriendRequests();
      await _loadFriends();
      await _refreshUnreadCount();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            action == 'accept'
                ? 'Friend request accepted!'
                : 'Friend request rejected.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Action failed: $error'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Container(
        color: Colors.white,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 14,
              ),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Friends',
                      style: TextStyle(
                        fontSize: 23,
                        fontWeight: FontWeight.bold,
                        color: blueDark,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () {
                      setState(() {
                        showSearch = !showSearch;
                      });
                    },
                    icon: const Icon(
                      Icons.search,
                      color: blueDark,
                      size: 27,
                    ),
                  ),
                ],
              ),
            ),

            if (showSearch)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: TextField(
                  decoration: InputDecoration(
                    hintText: 'Search Name or Public ID',
                    prefixIcon: const Icon(Icons.search),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    contentPadding:
                        const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),

            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 4,
                vertical: 8,
              ),
              child: Row(
                children: List.generate(tabs.length, (index) {
                  final selected = selectedTab == index;

                  return Expanded(
                    child: InkWell(
                      onTap: () {
                        if (index == 3) {
                          _openFriendRequests();
                        } else {
                          setState(() => selectedTab = index);

                          if (index == 0) {
                            _loadFriends();
                          }

                          if (index == 1) {
                            _refreshUnreadCount();
                          }
                        }
                      },
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Icon(
                                tabIcons[index],
                                size: 21,
                                color: selected
                                    ? blueDark
                                    : Colors.grey,
                              ),
                              if ((index == 3 &&
                                      friendRequestCount > 0) ||
                                  (index == 1 &&
                                      unreadMessageCount > 0))
                                Positioned(
                                  right: -12,
                                  top: -9,
                                  child: Container(
                                    constraints: const BoxConstraints(
                                      minWidth: 18,
                                      minHeight: 18,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 5,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFE53935),
                                      borderRadius:
                                          BorderRadius.circular(20),
                                    ),
                                    child: Text(
                                      (index == 3
                                                  ? friendRequestCount
                                                  : unreadMessageCount) >
                                              99
                                          ? '99+'
                                          : '${index == 3 ? friendRequestCount : unreadMessageCount}',
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w900,
                                        height: 1.1,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 5),
                          Text(
                            tabs[index],
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 10,
                              height: 1.2,
                              fontWeight: selected
                                  ? FontWeight.w800
                                  : FontWeight.w500,
                              color: selected
                                  ? blueDark
                                  : Colors.grey,
                            ),
                          ),
                          const SizedBox(height: 7),
                          Container(
                            height: 3,
                            width: selected ? 25 : 0,
                            decoration: BoxDecoration(
                              color: aqua,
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

            const Divider(height: 1),

            Expanded(
              child: selectedTab == 0
                  ? friends.isEmpty
                      ? const Center(
                          child: Text(
                            'Your friends will appear here.',
                          ),
                        )
                      : ListView.builder(
                          itemCount: friends.length,
                          itemBuilder: (context, index) {
                            final friend = friends[index];
                            final photoUrl =
                                (friend['photo_url'] ?? '').toString();

                            return Container(
                              margin: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 6,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: const Color(0xFFDCE8F4),
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: blueDark.withValues(alpha: .07),
                                    blurRadius: 10,
                                    offset: const Offset(0, 3),
                                  ),
                                ],
                              ),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: () =>
                                    _showFriendActions(friend),
                                child: Row(
                                  children: [
                                    CircleAvatar(
                                      radius: 27,
                                      backgroundColor:
                                          const Color(0xFFE8F3FF),
                                      backgroundImage: photoUrl.isNotEmpty
                                          ? NetworkImage(photoUrl)
                                          : null,
                                      child: photoUrl.isEmpty
                                          ? const Icon(
                                              Icons.person_rounded,
                                              color: blueMid,
                                              size: 30,
                                            )
                                          : null,
                                    ),
                                    const SizedBox(width: 13),
                                    Expanded(
                                      child: Text(
                                        (friend['nickname'] ?? friend['name'] ?? 'Friend')
                                            .toString(),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Color(0xFF173653),
                                          fontSize: 16,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                    const Icon(
                                      Icons.more_horiz_rounded,
                                      color: blueDark,
                                      size: 24,
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        )
                  : selectedTab == 1
                      ? MessageInboxPage(
                          onUnreadChanged: (_) =>
                              _refreshUnreadCount(),
                        )
                      : selectedTab == 3
                          ? friendRequests.isEmpty
                              ? const Center(
                                  child: Text(
                                    'Your friend requests will appear here.',
                                  ),
                                )
                              : ListView.builder(
                                  itemCount: friendRequests.length,
                                  itemBuilder: (context, index) {
                                    final request =
                                        friendRequests[index];

                                    final requestId = int.tryParse(
                                      '${request['id'] ?? request['request_id'] ?? request['requestId']}',
                                    );

                                    final photoUrl =
                                        (request['photo_url'] ?? '')
                                            .toString();

                                    return Container(
                                      margin: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 7,
                                      ),
                                      padding: const EdgeInsets.all(13),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius:
                                            BorderRadius.circular(17),
                                        border: Border.all(
                                          color: const Color(0xFFDCE8F4),
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: blueDark.withValues(
                                              alpha: .08,
                                            ),
                                            blurRadius: 12,
                                            offset: const Offset(0, 4),
                                          ),
                                        ],
                                      ),
                                      child: Column(
                                        children: [
                                          Row(
                                            children: [
                                              CircleAvatar(
                                                radius: 28,
                                                backgroundColor:
                                                    const Color(0xFFE8F3FF),
                                                backgroundImage:
                                                    photoUrl.isNotEmpty
                                                        ? NetworkImage(
                                                            photoUrl,
                                                          )
                                                        : null,
                                                child: photoUrl.isEmpty
                                                    ? const Icon(
                                                        Icons.person_rounded,
                                                        color: blueMid,
                                                        size: 31,
                                                      )
                                                    : null,
                                              ),
                                              const SizedBox(width: 13),
                                              Expanded(
                                                child: Text(
                                                  (request['name'] ??
                                                          'New Friend')
                                                      .toString(),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    color:
                                                        Color(0xFF173653),
                                                    fontSize: 16,
                                                    fontWeight:
                                                        FontWeight.w900,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 13),
                                          Row(
                                            children: [
                                              Expanded(
                                                child: OutlinedButton.icon(
                                                  onPressed: requestId ==
                                                          null
                                                      ? null
                                                      : () =>
                                                          _respondToRequest(
                                                            requestId,
                                                            'reject',
                                                          ),
                                                  icon: const Icon(
                                                    Icons.close_rounded,
                                                    size: 18,
                                                  ),
                                                  label:
                                                      const Text('Reject'),
                                                  style: OutlinedButton
                                                      .styleFrom(
                                                    foregroundColor:
                                                        const Color(
                                                      0xFFD43B45,
                                                    ),
                                                    side: const BorderSide(
                                                      color: Color(
                                                        0xFFE7A6AA,
                                                      ),
                                                    ),
                                                    padding:
                                                        const EdgeInsets
                                                            .symmetric(
                                                      vertical: 12,
                                                    ),
                                                    shape:
                                                        RoundedRectangleBorder(
                                                      borderRadius:
                                                          BorderRadius
                                                              .circular(12),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 10),
                                              Expanded(
                                                child: FilledButton.icon(
                                                  onPressed: requestId ==
                                                          null
                                                      ? null
                                                      : () =>
                                                          _respondToRequest(
                                                            requestId,
                                                            'accept',
                                                          ),
                                                  icon: const Icon(
                                                    Icons.check_rounded,
                                                    size: 18,
                                                  ),
                                                  label:
                                                      const Text('Accept'),
                                                  style: FilledButton
                                                      .styleFrom(
                                                    backgroundColor:
                                                        const Color(
                                                      0xFF159B68,
                                                    ),
                                                    foregroundColor:
                                                        Colors.white,
                                                    padding:
                                                        const EdgeInsets
                                                            .symmetric(
                                                      vertical: 12,
                                                    ),
                                                    shape:
                                                        RoundedRectangleBorder(
                                                      borderRadius:
                                                          BorderRadius
                                                              .circular(12),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                )
                          : Center(
                              child: Text(descriptions[selectedTab]),
                            ),
            ),
          ],
        ),
      ),
    );
  }
}




// -------------------------------------
// FRIEND PROFILE
// -------------------------------------

String _countryFlag(String country) {
  final value = country.trim();
  if (value.length == 2 && RegExp(r'^[A-Za-z]{2}$').hasMatch(value)) {
    final code = value.toUpperCase().codeUnits;
    return String.fromCharCodes(code.map((c) => 0x1F1E6 + c - 65));
  }
  const flags = <String, String>{
    'united arab emirates': '🇦🇪',
    'uae': '🇦🇪',
    'pakistan': '🇵🇰',
    'india': '🇮🇳',
    'saudi arabia': '🇸🇦',
    'united kingdom': '🇬🇧',
    'uk': '🇬🇧',
    'united states': '🇺🇸',
    'usa': '🇺🇸',
    'canada': '🇨🇦',
    'australia': '🇦🇺',
    'bangladesh': '🇧🇩',
    'nepal': '🇳🇵',
    'sri lanka': '🇱🇰',
    'kuwait': '🇰🇼',
    'qatar': '🇶🇦',
    'oman': '🇴🇲',
  };
  return flags[value.toLowerCase()] ?? '🌍';
}

class FriendProfilePage extends StatefulWidget {
  const FriendProfilePage({
    super.key,
    required this.friend,
    this.onNicknameChanged,
  });

  final Map<String, dynamic> friend;
  final ValueChanged<String?>? onNicknameChanged;

  @override
  State<FriendProfilePage> createState() => _FriendProfilePageState();
}

class _FriendProfilePageState extends State<FriendProfilePage> {
  late Map<String, dynamic> profile;
  bool isLoading = true;
  bool isSavingNickname = false;

  @override
  void initState() {
    super.initState();
    profile = Map<String, dynamic>.from(widget.friend);
    _loadProfile();
  }

  String _value(List<String> keys, [String fallback = '']) {
    for (final key in keys) {
      final value = profile[key];
      if (value != null && value.toString().trim().isNotEmpty) {
        return value.toString().trim();
      }
    }
    return fallback;
  }

  Future<void> _loadProfile() async {
    final publicId = (widget.friend['public_id'] ?? '').toString();
    if (publicId.isEmpty) {
      if (mounted) setState(() => isLoading = false);
      return;
    }
    try {
      final result = await FriendApi.getUserProfile(publicId);
      final data = result['profile'];
      if (!mounted) return;
      if (data is Map) {
        setState(() {
          profile = Map<String, dynamic>.from(data);
          profile['nickname'] = widget.friend['nickname'];
        });
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not refresh profile: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  Future<void> _renameFriend() async {
    final controller = TextEditingController(
      text: (profile['nickname'] ?? '').toString(),
    );
    final publicId = _value(['public_id'], '${widget.friend['public_id'] ?? ''}');
    final nickname = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Private Nickname', style: TextStyle(color: blueDark, fontWeight: FontWeight.w900)),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 40,
          decoration: const InputDecoration(
            labelText: 'Nickname',
            hintText: 'Enter a name only you can see',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, controller.text.trim()),
            style: FilledButton.styleFrom(backgroundColor: blueDark),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (nickname == null || !mounted || publicId.isEmpty) return;

    setState(() => isSavingNickname = true);
    try {
      await FriendApi.saveFriendNickname(publicId: publicId, nickname: nickname);
      if (!mounted) return;
      final savedNickname = nickname.isEmpty ? null : nickname;
      setState(() => profile['nickname'] = savedNickname);
      widget.onNicknameChanged?.call(savedNickname);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(savedNickname == null ? 'Private nickname removed.' : 'Private nickname saved.')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save nickname: $error')),
      );
    } finally {
      if (mounted) setState(() => isSavingNickname = false);
    }
  }


  Widget _friendStat(String label, dynamic rawCount) {
    final count = int.tryParse('${rawCount ?? 0}') ?? 0;
    return Expanded(
      child: Column(
        children: [
          Text('$count', style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900)),
          const SizedBox(height: 3),
          Text(label, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final name = _value(['name'], 'Friend');
    final photoUrl = _value(['photo_url', 'photoUrl', 'avatar_url', 'dp']);
    final publicId = _value(['public_id'], '${widget.friend['public_id'] ?? ''}');
    final bio = _value(['bio']);
    final country = _value(['country']);
    final gender = _value(['gender'], '');

    return Scaffold(
      backgroundColor: const Color(0xFFF4F8FC),
      appBar: AppBar(title: const Text('Friend Profile'), backgroundColor: blueDark),
      body: isLoading
          ? const Center(child: CircularProgressIndicator(color: blueMid))
          : SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(14, 16, 14, 28),
              child: Column(
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(18, 22, 18, 20),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [blueDark, blueMid, blueLight],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [BoxShadow(color: blueDark.withValues(alpha: .18), blurRadius: 15, offset: const Offset(0, 6))],
                    ),
                    child: Column(
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 88,
                              height: 88,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: Colors.white,
                                border: Border.all(color: gold, width: 3),
                                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .2), blurRadius: 12)],
                              ),
                              child: ClipOval(
                                child: photoUrl.isNotEmpty
                                    ? Image.network(
                                        photoUrl,
                                        width: 88,
                                        height: 88,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, __, ___) => const Icon(Icons.person, color: blueDark, size: 48),
                                      )
                                    : const Icon(Icons.person, color: blueDark, size: 48),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w900)),
                                  const SizedBox(height: 8),
                                  Text('Public ID: $publicId', style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800)),
                                  if (gender.isNotEmpty) ...[
                                    const SizedBox(height: 7),
                                    Text(gender, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
                                  ],
                                  if (country.isNotEmpty) ...[
                                    const SizedBox(height: 6),
                                    Text('${_countryFlag(country)}  $country', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
                                  ],
                                ],
                              ),
                            ),
                            PopupMenuButton<String>(
                              tooltip: 'More options',
                              icon: const Icon(Icons.more_vert_rounded, color: Colors.white, size: 27),
                              onSelected: (value) async {
                                if (value == 'rename') {
                                  await _renameFriend();
                                } else {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text('$value feature is coming soon.')),
                                  );
                                }
                              },
                              itemBuilder: (_) => const [
                                PopupMenuItem(value: 'block', child: Text('Block')),
                                PopupMenuItem(value: 'report', child: Text('Report')),
                                PopupMenuItem(value: 'rename', child: Text('Rename')),
                              ],
                            ),
                          ],
                        ),
                        if (bio.isNotEmpty) ...[
                          const SizedBox(height: 18),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Text(bio, style: const TextStyle(color: Colors.white, fontSize: 13, height: 1.4)),
                          ),
                        ],
                        if ((profile['nickname'] ?? '').toString().isNotEmpty) ...[
                          const SizedBox(height: 9),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Text('Your private nickname: ${profile['nickname']}', style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
                          ),
                        ],
                        const SizedBox(height: 18),
                        Container(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: .13),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: Colors.white24),
                          ),
                          child: Row(
                            children: [
                              _friendStat('Followers', profile['followers_count']),
                              _friendStat('Following', profile['following_count']),
                              _friendStat('Visitors', profile['visitors_count']),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (isSavingNickname) const LinearProgressIndicator(minHeight: 2, color: aqua),
                ],
              ),
            ),
    );
  }
}

// EMPTY WHITE PAGES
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


class HelpCenterPage extends StatelessWidget {
  const HelpCenterPage({super.key});

  static const Color blueDark = Color(0xFF123B70);
  static const Color aqua = Color(0xFF4DD0E1);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F8FC),
      appBar: AppBar(
        title: const Text(
          'Help Center',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        backgroundColor: blueDark,
        foregroundColor: Colors.white,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: blueDark,
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.support_agent,
                  color: aqua,
                  size: 42,
                ),
                SizedBox(height: 12),
                Text(
                  'How can we help you?',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 21,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 6),
                Text(
                  'Welcome to Hapi Tash Support.',
                  style: TextStyle(color: Colors.white70),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          _helpItem(
            Icons.help_outline,
            'FAQs',
            'Find answers to common questions.',
          ),
          _helpItem(
            Icons.person_outline,
            'Account & Login Help',
            'Get help with your account and login.',
          ),
          _helpItem(
            Icons.account_balance_wallet_outlined,
            'Wallet & Payments Help',
            'Help with coins and payments.',
          ),
          _helpItem(
            Icons.sports_esports,
            'Game & Room Help',
            'Get help with games and rooms.',
          ),
          _helpItem(
            Icons.report_problem_outlined,
            'Report a Problem',
            'Report an issue with the app.',
          ),
          _helpItem(
            Icons.privacy_tip_outlined,
            'Privacy & Security',
            'Learn about account safety and privacy.',
          ),
          _helpItem(
            Icons.support_agent,
            'Contact Support',
            'Contact the Hapi Tash support team.',
          ),
        ],
      ),
    );
  }

  static Widget _helpItem(
    IconData icon,
    String title,
    String subtitle,
  ) {
    return Card(
      color: Colors.white,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
      ),
      child: ListTile(
        leading: Icon(icon, color: blueDark, size: 28),
        title: Text(
          title,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            color: blueDark,
          ),
        ),
        subtitle: Text(subtitle),
        trailing: const Icon(
          Icons.arrow_forward_ios,
          size: 16,
          color: aqua,
        ),
      ),
    );
  }
}

class EmptyBluePage extends StatelessWidget {
  const EmptyBluePage({super.key});

  @override
  Widget build(BuildContext context) {
    return const ColoredBox(
      color: Color(0xFF123B70),
      child: SizedBox.expand(),
    );
  }
}




class RoomPage extends StatefulWidget {
  const RoomPage({super.key});

  @override
  State<RoomPage> createState() => _RoomPageState();
}

class _RoomPageState extends State<RoomPage> {
  bool showSearch = false;
  bool isChecking = false;
  bool isSendingRequest = false;

  final TextEditingController publicIdController =
      TextEditingController();

  String? friendStatus;
  String? errorMessage;
  String? searchedPublicId;
  Map<String, dynamic>? searchedProfile;

  @override
  void dispose() {
    publicIdController.dispose();
    super.dispose();
  }

  Future<void> _checkFriendStatus() async {
    final publicId = publicIdController.text.trim();

    if (!RegExp(r'^(\d{6}|\d{10})$').hasMatch(publicId)) {
      setState(() {
        friendStatus = null;
        errorMessage = 'Enter a valid 6 or 10 digit Public ID.';
      });
      return;
    }

    setState(() {
      isChecking = true;
      friendStatus = null;
      errorMessage = null;
      searchedPublicId = null;
      searchedProfile = null;
    });

    try {
      final result =
          await FriendApi.getFriendStatus(publicId);

      // The status endpoint may not include profile details, so fetch the
      // public profile separately to show the real player's DP and name.
      Map<String, dynamic>? profile;
      final statusProfile = result['profile'];
      if (statusProfile is Map) {
        profile = Map<String, dynamic>.from(statusProfile);
      }

      try {
        final profileResult = await FriendApi.getUserProfile(publicId);
        final fetchedProfile = profileResult['profile'];
        if (fetchedProfile is Map) {
          profile = Map<String, dynamic>.from(fetchedProfile);
        }
      } catch (_) {
        // Keep status usable even if the profile endpoint is temporarily
        // unavailable; the status message will still be shown.
      }

      if (!mounted) return;

      setState(() {
        friendStatus = result['status']?.toString();
        searchedPublicId = publicId;
        searchedProfile = profile;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        errorMessage =
            'Could not check Public ID: $error';
      });
    } finally {
      if (mounted) {
        setState(() => isChecking = false);
      }
    }
  }

  Future<void> _sendFriendRequest() async {
    final publicId = searchedPublicId;

    if (publicId == null || friendStatus != 'not_added') {
      return;
    }

    setState(() {
      isSendingRequest = true;
      errorMessage = null;
    });

    try {
      final result =
          await FriendApi.sendFriendRequest(publicId);

      if (!mounted) return;

      setState(() {
        friendStatus = 'request_sent';
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result['message'] ??
                'Friend request sent successfully!',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;

      // Check latest status if request was already sent.
      try {
        final result =
            await FriendApi.getFriendStatus(publicId);

        if (!mounted) return;

        setState(() {
          friendStatus = result['status']?.toString();
        });
      } catch (_) {
        if (!mounted) return;

        setState(() {
          errorMessage = 'Could not send request: $error';
        });
      }
    } finally {
      if (mounted) {
        setState(() => isSendingRequest = false);
      }
    }
  }

  Widget _buildFriendStatus() {
    switch (friendStatus) {
      case 'friend':
        return const Row(
          children: [
            Icon(Icons.check_circle, color: Colors.green),
            SizedBox(width: 10),
            Text(
              'Already Added',
              style: TextStyle(
                color: Colors.green,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        );

      case 'request_sent':
        return const Row(
          children: [
            Icon(Icons.check_circle, color: Colors.green),
            SizedBox(width: 10),
            Text(
              'Request Sent',
              style: TextStyle(
                color: Colors.green,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        );

      case 'request_received':
        return const Row(
          children: [
            Icon(Icons.mail, color: Colors.orange),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'This user sent you a request. Check Friend Requests.',
                style: TextStyle(color: Colors.orange),
              ),
            ),
          ],
        );

      case 'self':
        return const Row(
          children: [
            Icon(Icons.person, color: Colors.orange),
            SizedBox(width: 10),
            Text(
              'This is your own Public ID',
              style: TextStyle(color: Colors.orange),
            ),
          ],
        );

      case 'not_added':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Not Added Yet',
              style: TextStyle(
                color: Colors.grey,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: isSendingRequest
                    ? null
                    : _sendFriendRequest,
                icon: isSendingRequest
                    ? const SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.person_add),
                label: Text(
                  isSendingRequest
                      ? 'Sending...'
                      : 'Send Friend Request',
                ),
              ),
            ),
          ],
        );

      default:
        return const SizedBox.shrink();
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Container(
        color: const Color(0xFF123B70),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 12,
              ),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Rooms',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () {
                      setState(() {
                        showSearch = !showSearch;
                        friendStatus = null;
                        errorMessage = null;
                        searchedPublicId = null;
                        publicIdController.clear();
                      });
                    },
                    icon: const Icon(
                      Icons.search,
                      color: Colors.white,
                      size: 28,
                    ),
                  ),
                ],
              ),
            ),

            if (showSearch)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    TextField(
                      controller: publicIdController,
                      keyboardType: TextInputType.number,
                      maxLength: 10,
                      style: const TextStyle(
                        color: Colors.white,
                      ),
                      onChanged: (_) {
                        setState(() {
                          friendStatus = null;
                          errorMessage = null;
                          searchedPublicId = null;
                        });
                      },
                      decoration: InputDecoration(
                        counterText: '',
                        hintText: 'Enter Friend Public ID',
                        hintStyle: const TextStyle(
                          color: Colors.white70,
                        ),
                        prefixIcon: const Icon(
                          Icons.person_search,
                          color: Colors.white,
                        ),
                        filled: true,
                        fillColor: Colors.white24,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),

                    const SizedBox(height: 12),

                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed:
                            isChecking ? null : _checkFriendStatus,
                        icon: isChecking
                            ? const SizedBox(
                                height: 18,
                                width: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.search),
                        label: Text(
                          isChecking
                              ? 'Checking...'
                              : 'Search Public ID',
                        ),
                      ),
                    ),

                    if (errorMessage != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        errorMessage!,
                        style: const TextStyle(
                          color: Colors.redAccent,
                        ),
                      ),
                    ],

                    if (friendStatus != null) ...[
                      const SizedBox(height: 16),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (searchedProfile != null) ...[
                              Row(children: [
                                CircleAvatar(
                                  radius: 30,
                                  backgroundColor: const Color(0xFFE8F3FF),
                                  backgroundImage: (searchedProfile!['photo_url'] ?? '').toString().isNotEmpty
                                      ? NetworkImage(searchedProfile!['photo_url'].toString()) : null,
                                  child: (searchedProfile!['photo_url'] ?? '').toString().isEmpty
                                      ? const Icon(Icons.person_rounded, color: blueMid, size: 32) : null,
                                ),
                                const SizedBox(width: 13),
                                Expanded(child: Text((searchedProfile!['name'] ?? 'Player').toString(), style: const TextStyle(color: Color(0xFF173653), fontSize: 17, fontWeight: FontWeight.w900))),
                              ]),
                              const Divider(height: 24),
                            ],
                            _buildFriendStatus(),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),

            const Expanded(
              child: Center(
                child: Text(
                  'Rooms will appear here',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}



                      
