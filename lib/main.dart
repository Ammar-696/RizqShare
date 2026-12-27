import 'package:firebase_core/firebase_core.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'widgets/ui.dart';
import 'screens/login.dart';
import 'screens/home.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (cloud) await Firebase.initializeApp();
  final prefs = await SharedPreferences.getInstance();
  runApp(
    ChangeNotifierProvider(
      create: (_) => Store(prefs),
      child: const RizqShare(),
    ),
  );
}

class RizqShare extends StatelessWidget {
  const RizqShare({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    scaffoldMessengerKey: messenger,
    title: 'RizqShare',
    debugShowCheckedModeBanner: false,
    theme: appTheme(false),
    darkTheme: appTheme(true),
    themeMode: context.select<Store, bool>((s) => s.dark)
        ? ThemeMode.dark
        : ThemeMode.light,
    home: const Splash(),
  );
}

ThemeData appTheme(bool dark) {
  final bg = dark ? const Color(0xff0e1c19) : paper;
  final surface = dark ? const Color(0xff192d27) : Colors.white;
  final edge = dark ? const Color(0xff344940) : const Color(0xffdce6e1);
  final primary = dark ? mint : green;
  final border = OutlineInputBorder(
    borderRadius: BorderRadius.circular(15),
    borderSide: BorderSide(color: edge),
  );
  return ThemeData(
    useMaterial3: true,
    scaffoldBackgroundColor: bg,
    colorScheme: ColorScheme.fromSeed(
      seedColor: green,
      brightness: dark ? Brightness.dark : Brightness.light,
      primary: primary,
      surface: surface,
      onSurface: dark ? paper : ink,
      secondaryContainer: dark ? green : const Color(0xffcef5e4),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: bg,
      foregroundColor: primary,
      centerTitle: false,
      scrolledUnderElevation: 0,
      titleTextStyle: TextStyle(
        fontSize: 21,
        fontWeight: FontWeight.w700,
        color: primary,
        letterSpacing: -.6,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: surface,
      indicatorColor: mint,
      height: 68,
      elevation: 0,
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          color: states.contains(WidgetState.selected)
              ? ink
              : dark
              ? paper
              : ink,
        ),
      ),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: surface,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: edge),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: surface,
      border: border,
      enabledBorder: border,
      focusedBorder: border.copyWith(
        borderSide: BorderSide(color: primary, width: 1.5),
      ),
    ),
    chipTheme: ChipThemeData(
      side: BorderSide(color: edge),
      shape: const StadiumBorder(),
      showCheckmark: false,
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: green,
        foregroundColor: Colors.white,
        minimumSize: const Size(0, 52),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      ),
    ),
  );
}

class Splash extends StatefulWidget {
  const Splash({super.key});
  @override
  State<Splash> createState() => _SplashState();
}

class _SplashState extends State<Splash> {
  bool ready = false;
  @override
  void initState() {
    super.initState();
    store(context).restoreSession().then((_) {
      if (mounted) setState(() => ready = true);
    });
  }

  @override
  Widget build(BuildContext c) {
    if (!ready)
      return const Scaffold(
        backgroundColor: green,
        body: Center(
          child: Icon(Icons.volunteer_activism, color: mint, size: 92),
        ),
      );
    return c.select<Store, String?>((s) => s.mode) == null
        ? const Login()
        : const Home();
  }
}
