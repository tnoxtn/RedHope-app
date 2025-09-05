import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:redhope/core/size.dart';
import 'package:redhope/core/theme.dart';
import 'package:redhope/services/auth_service.dart';

class SignUpAndIn extends StatefulWidget {
  const SignUpAndIn({super.key});

  @override
  State<SignUpAndIn> createState() => _SignUpAndInState();
}

class _SignUpAndInState extends State<SignUpAndIn> {
  bool _isSignInView = true;
  bool _isGoogleLoading = false; // State for Google button loading indicator

  final _fullNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _authService = AuthService();

  void _toggleView() {
    setState(() {
      _isSignInView = !_isSignInView;
      _fullNameController.clear();
      _emailController.clear();
      _phoneController.clear();
      _passwordController.clear();
    });
  }

  void _signUp() async {
    if (_fullNameController.text.isEmpty ||
        _emailController.text.isEmpty ||
        _passwordController.text.isEmpty ||
        _phoneController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please fill in all fields')),
      );
      return;
    }

    try {
      await _authService.signUpWithEmailPassword(
        _emailController.text,
        _passwordController.text,
        _phoneController.text,
        _fullNameController.text,
      );
    } on Exception catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst("Exception: ", ""))),
      );
    }
  }

  void _signIn() async {
    if (_emailController.text.isEmpty || _passwordController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please fill in email and password')),
      );
      return;
    }
    try {
      await _authService.signInWithEmailPassword(
        _emailController.text,
        _passwordController.text,
      );
    } on Exception catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst("Exception: ", ""))),
      );
    }
  }

  void _signInWithGoogle() async {
    // --- START LOADING ---
    setState(() {
      _isGoogleLoading = true;
    });

    try {
      // The await here is crucial. The code will pause on this line
      // until the entire signInWithGoogle logic (including the new user check) is complete.
      await _authService.signInWithGoogle();
      // If sign-in is successful, AuthGate will navigate. We don't need to do anything here.
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst("Exception: ", ""))),
      );
    } finally {
      // --- STOP LOADING ---
      // This 'finally' block ensures that the loading indicator is turned off,
      // whether the sign-in succeeds or fails.
      if (mounted) {
        setState(() {
          _isGoogleLoading = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final colors = context.appColors;

    return Scaffold(
      backgroundColor: colors.bg,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.symmetric(vertical: s.hp(0.05)),
              child: Text(
                'RedHope',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: colors.primary,
                  fontSize: s.sp(0.06),
                  fontWeight: FontWeight.bold,
                  letterSpacing: 4,
                  fontFamily: "DOTO",
                ),
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.symmetric(horizontal: s.wp(0.08)),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(height: s.hp(0.03)),
                    if (_isSignInView) ..._buildSignInForm(s, colors) else ..._buildSignUpForm(s, colors),
                    SizedBox(height: s.hp(0.03)),
                    OutlinedButton(
                      onPressed: _isSignInView ? _signIn : _signUp,
                      style: OutlinedButton.styleFrom(
                        padding: EdgeInsets.symmetric(vertical: s.hp(0.02)),
                        side: BorderSide(color: colors.stroke, width: 2),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(s.rad(0.1)),
                        ),
                      ),
                      child: Text(
                        _isSignInView ? 'Sign In' : 'Sign Up',
                        style: TextStyle(
                          color: colors.primary,
                          fontSize: s.sp(0.025),
                          fontWeight: FontWeight.bold,
                          fontFamily: "POP",
                        ),
                      ),
                    ),
                    SizedBox(height: s.hp(0.02)),
                    if (_isSignInView)
                      ElevatedButton.icon(
                        // Disable button while loading
                        onPressed: _isGoogleLoading ? null : _signInWithGoogle,
                        icon: _isGoogleLoading
                            ? Container() // Hide icon when loading
                            : FaIcon(
                                FontAwesomeIcons.google,
                                size: s.sp(0.03),
                                color: colors.text,
                              ),
                        label: _isGoogleLoading
                            ? SizedBox(
                                height: s.sp(0.03),
                                width: s.sp(0.03),
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.0,
                                  valueColor: AlwaysStoppedAnimation<Color>(colors.primary),
                                ),
                              )
                            : Text(
                                'Sign In with Google',
                                style: TextStyle(
                                  color: Colors.black87,
                                  fontSize: s.sp(0.022),
                                  fontWeight: FontWeight.bold,
                                  fontFamily: "POP",
                                ),
                              ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: colors.bg,
                          elevation: 4,
                          shadowColor: colors.primary.withOpacity(0.5),
                          padding: EdgeInsets.symmetric(vertical: s.hp(0.018)),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(s.rad(0.1)),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.only(bottom: s.hp(0.04), top: s.hp(0.02)),
              child: _buildToggleText(colors, s),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildSignUpForm(S s, AppPalette colors) {
    return [
      _buildTextField(
        controller: _fullNameController,
        hint: 'Full Name',
        icon: Icons.person_outline,
        s: s,
        colors: colors,
      ),
      SizedBox(height: s.hp(0.02)),
      _buildTextField(
        controller: _emailController,
        hint: 'Email',
        icon: Icons.email_outlined,
        s: s,
        colors: colors,
      ),
      SizedBox(height: s.hp(0.02)),
      _buildTextField(
        controller: _phoneController,
        hint: 'Phone',
        icon: Icons.phone_outlined,
        s: s,
        colors: colors,
        keyboardType: TextInputType.phone,
      ),
      SizedBox(height: s.hp(0.02)),
      _buildTextField(
        controller: _passwordController,
        hint: 'Password',
        icon: Icons.lock_outline,
        obscureText: true,
        s: s,
        colors: colors,
      ),
    ];
  }

  List<Widget> _buildSignInForm(S s, AppPalette colors) {
    return [
      _buildTextField(
        controller: _emailController,
        hint: 'Email',
        icon: Icons.email_outlined,
        s: s,
        colors: colors,
      ),
      SizedBox(height: s.hp(0.02)),
      _buildTextField(
        controller: _passwordController,
        hint: 'Password',
        icon: Icons.lock_outline,
        obscureText: true,
        s: s,
        colors: colors,
      ),
    ];
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    required S s,
    required AppPalette colors,
    bool obscureText = false,
    TextInputType? keyboardType,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: colors.textFieldBG,
        borderRadius: BorderRadius.circular(s.rad(0.02)),
      ),
      child: TextField(
        controller: controller,
        obscureText: obscureText,
        keyboardType: keyboardType,
        style: TextStyle(color: colors.text, fontSize: s.sp(0.022), fontFamily: "POP"),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(color: colors.textMuted),
          prefixIcon: Icon(icon, color: colors.primary.withOpacity(0.7)),
          border: InputBorder.none,
          contentPadding: EdgeInsets.symmetric(
            vertical: s.hp(0.022),
            horizontal: s.wp(0.04),
          ),
        ),
      ),
    );
  }

  Widget _buildToggleText(AppPalette colors, S s) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          _isSignInView ? "Don't have account? " : 'Already have an account? ',
          style: TextStyle(color: colors.textMuted, fontSize: s.sp(0.02), fontFamily: "POP"),
        ),
        GestureDetector(
          onTap: _toggleView,
          child: Text(
            _isSignInView ? 'Sign Up' : 'Sign In',
            style: TextStyle(
              color: colors.primary,
              fontWeight: FontWeight.bold,
              fontSize: s.sp(0.02),
              fontFamily: "POP",
            ),
          ),
        ),
      ],
    );
  }
}

