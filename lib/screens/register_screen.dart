// lib/screens/register_screen.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/user_service.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _username = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  
  bool _isLoading = false;
  bool _obscurePassword = true;

  @override
  void dispose() {
    _username.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  bool _isLocalEmailValid(String email) {
    return RegExp(r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,4}$').hasMatch(email);
  }

  @override
  Widget build(BuildContext context) {
    const primaryBlue = Color(0xFF2196F3);
    const deepBlue = Color(0xFF1A237E);
    const iceBlue = Color(0xFFF0F7FF);

    return Scaffold(
      backgroundColor: iceBlue,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 30),
          child: Column(
            children: [
              const SizedBox(height: 40),
              Align(
                alignment: Alignment.centerLeft,
                child: IconButton(
                  icon: const Icon(Icons.arrow_back_ios, color: deepBlue),
                  onPressed: () => Navigator.pop(context),
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                "Create Account",
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: deepBlue,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                "Join MindCheck and start your journey.",
                style: TextStyle(
                  color: deepBlue.withValues(alpha: 0.6),
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 30),

              _buildStyledField(
                controller: _username,
                label: "Username",
                icon: Icons.person_outline,
                primaryColor: primaryBlue,
                textColor: deepBlue,
              ),
              const SizedBox(height: 15),
              _buildStyledField(
                controller: _email,
                label: "Email",
                icon: Icons.email_outlined,
                primaryColor: primaryBlue,
                textColor: deepBlue,
              ),
              const SizedBox(height: 15),
              _buildStyledField(
                controller: _password,
                label: "Password",
                icon: Icons.lock_outline,
                primaryColor: primaryBlue,
                textColor: deepBlue,
                isPassword: true,
              ),
              const SizedBox(height: 15),
              _buildStyledField(
                controller: _confirm,
                label: "Confirm Password",
                icon: Icons.lock_reset_outlined,
                primaryColor: primaryBlue,
                textColor: deepBlue,
                isPassword: true,
              ),

              const SizedBox(height: 40),

              _isLoading
                  ? const CircularProgressIndicator(valueColor: AlwaysStoppedAnimation<Color>(primaryBlue))
                  : SizedBox(
                      width: double.infinity,
                      height: 55,
                      child: ElevatedButton(
                        onPressed: () async {
                          if (_password.text != _confirm.text) {
                            _showError("Passwords do not match");
                            return;
                          }
                          if (!_isLocalEmailValid(_email.text.trim())) {
                            _showError("Please enter a valid email address");
                            return;
                          }
                          if (_password.text.length < 8) {
                            _showError("Password must be at least 8 characters");
                            return;
                          }

                          // FIX: PRE-CAPTURE context values to avoid async gap lint
                          final userService = Provider.of<UserService>(context, listen: false);
                          final messenger = ScaffoldMessenger.of(context);
                          final navigator = Navigator.of(context);

                          setState(() => _isLoading = true);

                          final errorMessage = await userService.register(
                            _username.text.trim(),
                            _email.text.trim(),
                            _password.text,
                          );

                          if (!mounted) return;
                          setState(() => _isLoading = false);

                          if (errorMessage == null) {
                            // SAFE: Using pre-captured navigator
                            navigator.pushReplacementNamed('/home');
                          } else {
                            // SAFE: Using pre-captured messenger
                            messenger.showSnackBar(
                              SnackBar(
                                content: Text(errorMessage),
                                backgroundColor: Colors.redAccent,
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primaryBlue,
                          foregroundColor: Colors.white,
                          elevation: 4,
                          shadowColor: primaryBlue.withValues(alpha: 0.4),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(15),
                          ),
                        ),
                        child: const Text(
                          "Register",
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.redAccent,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(20),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  Widget _buildStyledField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    required Color primaryColor,
    required Color textColor,
    bool isPassword = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            label,
            style: TextStyle(color: textColor, fontWeight: FontWeight.w600),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(15),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.03),
                blurRadius: 10,
                offset: const Offset(0, 4),
              )
            ],
          ),
          child: TextField(
            controller: controller,
            obscureText: isPassword ? _obscurePassword : false,
            style: TextStyle(color: textColor),
            decoration: InputDecoration(
              prefixIcon: Icon(icon, color: primaryColor),
              suffixIcon: isPassword
                  ? IconButton(
                      icon: Icon(
                        _obscurePassword ? Icons.visibility_off : Icons.visibility,
                        color: primaryColor.withValues(alpha: 0.5),
                      ),
                      onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                    )
                  : null,
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(vertical: 18, horizontal: 20),
              hintText: "Enter your ${label.toLowerCase()}",
              hintStyle: TextStyle(color: textColor.withValues(alpha: 0.3), fontSize: 14),
            ),
          ),
        ),
      ],
    );
  }
}