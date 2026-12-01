import 'package:material_ui/material_ui.dart';
import 'package:firebase_core/firebase_core.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  runApp(const HapiTashApp());
}

const Color blueDark = Color(0xFF064A96);
const Color blueMid = Color(0xFF0868B8);
const Color blueLight = Color(0xFF087ACB);

class HapiTashApp extends StatelessWidget {
  const HapiTashApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Hapi Tash',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          scaffoldBackgroundColor: blueDark,
          colorScheme: ColorScheme.fromSeed(
            seedColor: blueMid,
            brightness: Brightness.dark,
          ),
        ),
        home: const HapiTashMainScreen(),
      );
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
