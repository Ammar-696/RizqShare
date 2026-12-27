import 'package:firebase_auth/firebase_auth.dart';
import '../widgets/ui.dart';

class Login extends StatefulWidget {
  const Login({super.key});
  @override
  State<Login> createState() => _LoginState();
}

class _LoginState extends State<Login> {
  final key = GlobalKey<FormState>(),
      email = TextEditingController(),
      name = TextEditingController(),
      pass = TextEditingController();
  bool register = false, hide = true;
  String? choice;

  void choose(String role) {
    final s = store(context);
    if (!cloud) {
      s.login('', '', role, '', false);
    } else if (s.uid != null) {
      s.selectMode(role);
    } else {
      setState(() => choice = role);
    }
  }

  Widget option(
    String role,
    String description,
    IconData icon,
    Color color,
    Color accent,
  ) {
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => choose(role),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 22),
          child: Row(
            children: [
              CircleAvatar(
                radius: 26,
                backgroundColor: Colors.white,
                child: Icon(icon, color: accent, size: 28),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      role,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 21,
                        color: ink,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(description, style: const TextStyle(color: ink)),
                  ],
                ),
              ),
              Icon(Icons.arrow_forward_rounded, color: accent),
            ],
          ),
        ),
      ),
    );
  }

  Widget picker(BuildContext c) {
    final s = c.watch<Store>();
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                children: [
                  const CustomPaint(size: Size(124, 104), painter: MealMark()),
                  gap,
                  Text(
                    'RizqShare',
                    style: TextStyle(
                      fontSize: 36,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -1.6,
                      color: Theme.of(c).colorScheme.primary,
                    ),
                  ),
                  if (cloud && s.uid != null)
                    Text('Signed in as ${s.profile['name']}')
                  else
                    const Text('Share food. Spread kindness.'),
                  const SizedBox(height: 36),
                  const Text(
                    'What would you like to do?',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  gap,
                  option(
                    'Donor',
                    'Share extra food',
                    Icons.volunteer_activism_rounded,
                    const Color(0xffd6f7e8),
                    green,
                  ),
                  gap,
                  option(
                    'Recipient',
                    'Find food nearby',
                    Icons.shopping_bag_outlined,
                    const Color(0xffffedcf),
                    const Color(0xff99500d),
                  ),
                  gap,
                  const Text(
                    'You can switch anytime from the home screen.',
                    textAlign: TextAlign.center,
                  ),
                  if (cloud && s.uid != null)
                    TextButton(
                      onPressed: s.logout,
                      child: const Text('Sign out'),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    email.dispose();
    name.dispose();
    pass.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) {
    final role = choice;
    if (role == null) return picker(c);
    void back() => setState(() => choice = null);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) back();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: BackButton(onPressed: back),
          title: Text('$role mode'),
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(26),
                child: Form(
                  key: key,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Center(
                        child: CustomPaint(
                          size: Size(124, 104),
                          painter: MealMark(),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'RizqShare',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 36,
                          letterSpacing: -1.6,
                          color: Theme.of(c).colorScheme.primary,
                        ),
                      ),
                      const Text(
                        'Share food. Spread kindness.',
                        textAlign: TextAlign.center,
                      ),
                      gap,
                      gap,
                      section(
                        register ? 'Create your account' : 'Welcome back',
                      ),
                      const Text(
                        'Use the same account to donate and receive food.',
                      ),
                      gap,
                      if (register) field('Name', name),
                      TextFormField(
                        controller: email,
                        autofillHints: const [AutofillHints.email],
                        textInputAction: TextInputAction.next,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(
                          prefixIcon: Icon(Icons.mail_outline_rounded),
                          labelText: 'Email address',
                        ),
                        validator: (v) =>
                            RegExp(
                              r'^[^@ ]+@[^@ ]+\.[^@ ]+$',
                            ).hasMatch(v!.trim())
                            ? null
                            : 'Enter a valid email',
                      ),
                      gap,
                      TextFormField(
                        controller: pass,
                        obscureText: hide,
                        autofillHints: [
                          register
                              ? AutofillHints.newPassword
                              : AutofillHints.password,
                        ],
                        onChanged: register ? (_) => setState(() {}) : null,
                        decoration: InputDecoration(
                          prefixIcon: const Icon(Icons.lock_outline_rounded),
                          labelText: 'Password',
                          helperText: register
                              ? (pass.text.length < 6
                                    ? 'Use at least 6 characters'
                                    : pass.text.length < 12
                                    ? 'Longer passwords are stronger'
                                    : '12+ characters')
                              : null,
                          suffixIcon: IconButton(
                            tooltip: hide ? 'Show password' : 'Hide password',
                            onPressed: () => setState(() => hide = !hide),
                            icon: Icon(
                              hide ? Icons.visibility_off : Icons.visibility,
                            ),
                          ),
                        ),
                        validator: (v) => v!.length < 6
                            ? 'Use at least six characters'
                            : null,
                      ),
                      gap,
                      if (register) ...[
                        TextFormField(
                          obscureText: hide,
                          decoration: const InputDecoration(
                            labelText: 'Confirm password',
                            prefixIcon: Icon(Icons.lock_outline),
                          ),
                          validator: (v) =>
                              v == pass.text ? null : 'Passwords do not match',
                        ),
                        gap,
                      ],
                      ActionButton(
                        register ? 'Create account' : 'Sign in',
                        () async {
                          if (key.currentState!.validate())
                            await store(c).login(
                              email.text.trim(),
                              pass.text,
                              role,
                              name.text.trim(),
                              register,
                            );
                        },
                      ),
                      ...[
                        gap,
                        TextButton(
                          onPressed: () => setState(() {
                            register = !register;
                            hide = true;
                            pass.clear();
                          }),
                          child: Text(
                            register
                                ? 'Already registered? Sign in'
                                : 'Create an account',
                          ),
                        ),
                        if (!register)
                          TextButton(
                            onPressed: () async {
                              try {
                                await FirebaseAuth.instance
                                    .sendPasswordResetEmail(
                                      email: email.text.trim(),
                                    );
                                message('Check your email');
                              } catch (e) {
                                message(friendlyError(e));
                              }
                            },
                            child: const Text('Forgot password?'),
                          ),
                      ],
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

// A small bowl and sprout drawn with the app palette.
class MealMark extends CustomPainter {
  const MealMark();
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = const Color(0xffd6f7e8);
    canvas.drawCircle(const Offset(62, 52), 51, paint);
    paint.color = green;
    canvas.drawPath(
      Path()
        ..moveTo(24, 51)
        ..lineTo(100, 51)
        ..cubicTo(96, 95, 28, 95, 24, 51),
      paint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(44, 81, 36, 5),
        const Radius.circular(3),
      ),
      paint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(61, 46)
        ..quadraticBezierTo(37, 46, 35, 25)
        ..quadraticBezierTo(60, 24, 61, 46),
      paint,
    );
    paint.color = const Color(0xff22ad78);
    canvas.drawPath(
      Path()
        ..moveTo(64, 46)
        ..quadraticBezierTo(63, 17, 92, 16)
        ..quadraticBezierTo(91, 41, 64, 46),
      paint,
    );
    paint.color = const Color(0xffffb847);
    canvas.drawCircle(const Offset(16, 32), 4, paint);
    canvas.drawCircle(const Offset(110, 66), 3, paint);
  }

  @override
  bool shouldRepaint(MealMark oldDelegate) => false;
}
