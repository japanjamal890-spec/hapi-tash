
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
        brightness: Brightness.dark,
        scaffoldBackgroundColor: darkBackground,
        colorScheme: ColorScheme.fromSeed(
          seedColor: blueMid,
          brightness: Brightness.dark,
        ),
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

      _goToHome();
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

      _goToHome();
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

      _goToHome();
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
                    },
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

// EMPTY BLUE PAGES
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
