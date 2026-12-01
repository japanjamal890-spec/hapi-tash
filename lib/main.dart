// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

void main() {
  runApp(const HapiTashApp());
}

const Color _blueDark = Color(0xFF064A96);
const Color _blueMid = Color(0xFF0868B8);
const Color _blueLight = Color(0xFF087ACB);

class HapiTashApp extends StatelessWidget {
  const HapiTashApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Hapi Tash',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: _blueDark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: _blueMid,
          brightness: Brightness.dark,
        ),
      ),
      home: const HapiTashMainScreen(),
    );
  }
}

class HapiTashMainScreen extends StatefulWidget {
  const HapiTashMainScreen({super.key});

  @override
  State<HapiTashMainScreen> createState() => _HapiTashMainScreenState();
}

class _HapiTashMainScreenState extends State<HapiTashMainScreen> {
  int _selectedIndex = 0;

  static const List<IconData> _icons = [
    Icons.home_rounded,
    Icons.mic_rounded,
    Icons.style_rounded,
    Icons.account_balance_wallet_rounded,
    Icons.people_alt_rounded,
    Icons.person_rounded,
  ];

  static const List<String> _labels = [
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
      body: const _EmptyBluePage(),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [_blueDark, _blueMid, _blueLight],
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
              children: List.generate(_labels.length, (index) {
                final selected = _selectedIndex == index;
                return Expanded(
                  child: InkWell(
                    onTap: () => setState(() => _selectedIndex = index),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          _icons[index],
                          size: 22,
                          color: selected
                              ? Colors.white
                              : const Color(0xFFB9DDF7),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _labels[index],
                          style: TextStyle(
                            color: selected
                                ? Colors.white
                                : const Color(0xFFB9DDF7),
                            fontSize: 10,
                            fontWeight:
                                selected ? FontWeight.w800 : FontWeight.w500,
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

class _EmptyBluePage extends StatelessWidget {
  const _EmptyBluePage();

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_blueDark, _blueMid, _blueLight],
          stops: [0.0, 0.52, 1.0],
        ),
      ),
      child: SizedBox.expand(),
    );
  }
}
