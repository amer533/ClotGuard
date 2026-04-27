// lib/screens/sign_in_screen.dart
import 'dart:ui';
import 'package:flutter/material.dart';

import 'home_screen.dart';
import 'prefs_screen.dart';
import '../services/prefs_service.dart';

class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen>
    with TickerProviderStateMixin {
  late final AnimationController _blobA;
  late final AnimationController _blobB;

  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _obscure = true;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _blobA = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    )..repeat(reverse: true);
    _blobB = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 16),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _blobA.dispose();
    _blobB.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  // بعد نجاح الدخول: افتح الإعدادات (Prefs) أولاً ثم انتقل للهوم مع تنظيف الستاك
  Future<void> _postSignInFlow() async {
    final initial = await PrefsService().load();
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => PrefsScreen(initial: initial)));
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const HomeScreen()),
      (_) => false,
    );
  }

  Future<void> _onSignIn() async {
    setState(() => _loading = true);
    // TODO: ضع مصادقتك الحقيقية هنا
    await Future.delayed(const Duration(milliseconds: 600));
    if (!mounted) return;
    setState(() => _loading = false);
    if (!mounted) return;

    await _postSignInFlow();
  }

  Future<void> _onGoogle() async {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Google Sign-In coming soon')));
  }

  void _guest() async {
    await _postSignInFlow();
  }

  Color get _c1 => const Color(0xFF22D3EE);
  Color get _c2 => const Color(0xFF60A5FA);
  Color get _bg => const Color(0xFF0C1220);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final size = MediaQuery.of(context).size;

    return Scaffold(
      backgroundColor: _bg,
      body: Stack(
        children: [
          // خلفية متحركة (glowing blobs)
          AnimatedBuilder(
            animation: Listenable.merge([_blobA, _blobB]),
            builder: (_, __) {
              final a = _blobA.value;
              final b = _blobB.value;
              return Stack(
                children: [
                  _blob(
                    size: size.width * 0.9,
                    color1: _c1.withOpacity(0.55),
                    color2: _c2.withOpacity(0.35),
                    alignment: Alignment(-0.8 + a * 0.6, -1 + a * 0.6),
                  ),
                  _blob(
                    size: size.width * 0.8,
                    color1: _c2.withOpacity(0.50),
                    color2: _c1.withOpacity(0.30),
                    alignment: Alignment(0.9 - b * 0.7, -0.4 + b * 0.4),
                  ),
                  _blob(
                    size: size.width * 0.7,
                    color1: Colors.purpleAccent.withOpacity(0.20),
                    color2: Colors.blueAccent.withOpacity(0.18),
                    alignment: Alignment(-0.2 + b * 0.3, 0.9 - b * 0.4),
                  ),
                ],
              );
            },
          ),

          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 22,
                  vertical: 16,
                ),
                child: Column(
                  children: [
                    _heroHeader(context),

                    const SizedBox(height: 24),

                    _Glass(
                      // ← كان سبب الخطأ: لم يتم تعريف هذا الويجت
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Welcome back',
                              style: TextStyle(
                                color: cs.onSurface,
                                fontWeight: FontWeight.w800,
                                fontSize: 18,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Move smarter. Guard your heart.',
                              style: TextStyle(
                                color: cs.onSurfaceVariant,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 16),

                            _field(
                              label: 'Email',
                              controller: _emailCtrl,
                              keyboard: TextInputType.emailAddress,
                              icon: Icons.mail_outline,
                            ),
                            const SizedBox(height: 12),
                            _field(
                              label: 'Password',
                              controller: _passCtrl,
                              obscure: _obscure,
                              icon: Icons.lock_outline,
                              trailing: IconButton(
                                icon: Icon(
                                  _obscure
                                      ? Icons.visibility
                                      : Icons.visibility_off,
                                ),
                                onPressed: () =>
                                    setState(() => _obscure = !_obscure),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton(
                                onPressed: () {},
                                child: const Text('Forgot password?'),
                              ),
                            ),
                            const SizedBox(height: 8),
                            SizedBox(
                              width: double.infinity,
                              height: 48,
                              child: FilledButton(
                                onPressed: _loading ? null : _onSignIn,
                                child: _loading
                                    ? const SizedBox(
                                        height: 22,
                                        width: 22,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.4,
                                        ),
                                      )
                                    : const Text('Sign in'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 18),

                    // أو — SSO
                    Row(
                      children: [
                        Expanded(child: Divider(color: cs.outlineVariant)),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: Text(
                            'or continue with',
                            style: TextStyle(color: cs.onSurfaceVariant),
                          ),
                        ),
                        Expanded(child: Divider(color: cs.outlineVariant)),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _onGoogle,
                            icon: const Icon(Icons.g_mobiledata, size: 28),
                            label: const Text('Google'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: cs.onSurface,
                              side: BorderSide(color: cs.outlineVariant),
                              padding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _guest,
                            icon: const Icon(Icons.rocket_launch_outlined),
                            label: const Text('Guest'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: cs.onSurface,
                              side: BorderSide(color: cs.outlineVariant),
                              padding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 20),

                    // نص توعوي صغير يعطي هوية التطبيق
                    Text(
                      'ClotGuard is your proactive companion — anti-sedentary coaching,\n'
                      'microbreaks, and heart-safe insights. Not medical advice.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: cs.onSurfaceVariant,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --- Widgets مساعدة ---

  Widget _heroHeader(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      children: [
        // شعار + هالة متوهجة
        Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: 170,
              height: 170,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    _c1.withOpacity(0.28),
                    _c2.withOpacity(0.06),
                    Colors.transparent,
                  ],
                  stops: const [0.3, 0.7, 1],
                ),
              ),
            ),
            Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(colors: [_c1, _c2]),
                boxShadow: [
                  BoxShadow(
                    color: _c2.withOpacity(0.35),
                    blurRadius: 28,
                    spreadRadius: 4,
                  ),
                ],
              ),
              child: const Icon(
                Icons.health_and_safety,
                color: Colors.white,
                size: 42,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        ShaderMask(
          shaderCallback: (rect) =>
              LinearGradient(colors: [_c1, _c2]).createShader(rect),
          child: const Text(
            'ClotGuard',
            style: TextStyle(
              fontSize: 32,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.5,
              color: Colors.white, // سيُستبدل بالـshader
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Enter a smarter movement experience',
          style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
        ),
      ],
    );
  }

  Widget _field({
    required String label,
    required TextEditingController controller,
    bool obscure = false,
    TextInputType? keyboard,
    IconData? icon,
    Widget? trailing,
  }) {
    final cs = Theme.of(context).colorScheme;
    return TextField(
      controller: controller,
      keyboardType: keyboard,
      obscureText: obscure,
      style: TextStyle(color: cs.onSurface),
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: icon == null ? null : Icon(icon),
        suffixIcon: trailing,
        filled: true,
        fillColor: cs.surface.withOpacity(0.40),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: _c2.withOpacity(0.7), width: 1.4),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: cs.outlineVariant),
        ),
        labelStyle: TextStyle(color: cs.onSurfaceVariant),
        contentPadding: const EdgeInsets.symmetric(
          vertical: 16,
          horizontal: 14,
        ),
      ),
    );
  }

  Widget _blob({
    required double size,
    required Alignment alignment,
    required Color color1,
    required Color color2,
  }) {
    return Align(
      alignment: alignment,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [color1, color2, Colors.transparent],
            stops: const [0.0, 0.6, 1.0],
          ),
        ),
      ),
    );
  }
}

// ===== Glass widget (اللي كان ناقص) =====
class _Glass extends StatelessWidget {
  final Widget child;
  const _Glass({required this.child});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          decoration: BoxDecoration(
            color: cs.surface.withOpacity(0.35),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: cs.outlineVariant.withOpacity(0.6)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.25),
                blurRadius: 24,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: child,
        ),
      ),
    );
  }
}
