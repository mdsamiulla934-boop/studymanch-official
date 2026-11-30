import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:intl/intl.dart';

// Default Admin Credentials (Can also be changed inside Admin Panel)
const String DEFAULT_ADMIN_MOBILE = "7050964146";
const String DEFAULT_ADMIN_PASS = "Mdsamiulla@932";
const String DEFAULT_ADMIN_PIN = "MD964146";

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  bool firebaseReady = false;
  try {
    await Firebase.initializeApp();
    firebaseReady = true;
    await FirebaseMessaging.instance.requestPermission();
    await FirebaseMessaging.instance.subscribeToTopic("all_students");
  } catch (e) {
    debugPrint("Firebase offline/demo mode: $e");
  }
  runApp(StudyManchApp(firebaseReady: firebaseReady));
}

class StudyManchApp extends StatelessWidget {
  final bool firebaseReady;
  const StudyManchApp({super.key, required this.firebaseReady});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Studyमंच',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primaryColor: const Color(0xFFD32F2F),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFD32F2F),
          primary: const Color(0xFFD32F2F),
        ),
        scaffoldBackgroundColor: const Color(0xFFF5F6FA),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFFD32F2F),
          foregroundColor: Colors.white,
          elevation: 1,
        ),
        useMaterial3: true,
      ),
      home: SplashGate(firebaseReady: firebaseReady),
    );
  }
}

// ==================== SPLASH & AUTH GATE ====================
class SplashGate extends StatefulWidget {
  final bool firebaseReady;
  const SplashGate({super.key, required this.firebaseReady});

  @override
  State<SplashGate> createState() => _SplashGateState();
}

class _SplashGateState extends State<SplashGate> {
  @override
  void initState() {
    super.initState();
    _checkSession();
  }

  Future<void> _checkSession() async {
    await Future.delayed(const Duration(milliseconds: 900));
    final prefs = await SharedPreferences.getInstance();
    final userJson = prefs.getString('logged_user');
    if (!mounted) return;
    if (userJson != null) {
      final user = jsonDecode(userJson) as Map<String, dynamic>;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => MainDashboard(
            user: user,
            firebaseReady: widget.firebaseReady,
          ),
        ),
      );
    } else {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => AuthScreen(firebaseReady: widget.firebaseReady),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0E131F),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            ClipOval(
              child: Image.asset('assets/logo.png', width: 140, height: 140),
            ),
            const SizedBox(height: 18),
            const Text(
              "Studyमंच",
              style: TextStyle(
                color: Color(0xFFEAB308),
                fontSize: 28,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              "Test Series • Practice Sets • PYQ • Notes",
              style: TextStyle(color: Colors.white70, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}

// ==================== LOGIN & REGISTER SCREEN ====================
class AuthScreen extends StatefulWidget {
  final bool firebaseReady;
  const AuthScreen({super.key, required this.firebaseReady});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool isLogin = true;
  bool loading = false;
  final nameCtrl = TextEditingController();
  final mobileCtrl = TextEditingController();
  final passCtrl = TextEditingController();
  final examCtrl = TextEditingController(text: "BPSC TRE 4.0");

  Future<String> _getDeviceId() async {
    if (kIsWeb) return "WEB_BROWSER";
    final info = DeviceInfoPlugin();
    if (Platform.isAndroid) {
      final android = await info.androidInfo;
      return android.id;
    }
    return "DEVICE_DEFAULT";
  }

  Future<void> _submitAuth() async {
    final mobile = mobileCtrl.text.trim();
    final pass = passCtrl.text.trim();
    final name = nameCtrl.text.trim();

    if (mobile.length != 10 || !RegExp(r"^[0-9]{10}$").hasMatch(mobile) || pass.length < 6) {
      _msg("कृपया सही 10 अंकों का मोबाइल नंबर और कम से कम 6 अंकों का पासवर्ड डालें।");
      return;
    }

    setState(() => loading = true);
    final deviceId = await _getDeviceId();
    final prefs = await SharedPreferences.getInstance();

    // Direct Admin Login Check
    final savedAdminMob = prefs.getString('admin_mobile') ?? DEFAULT_ADMIN_MOBILE;
    final savedAdminPass = prefs.getString('admin_pass') ?? DEFAULT_ADMIN_PASS;

    if (mobile == savedAdminMob && pass == savedAdminPass) {
      final adminUser = {
        'mobile': mobile,
        'name': 'Admin (Studyमंच)',
        'role': 'ADMIN',
        'exam': 'All Exams',
        'photoBase64': '',
        'blocked': false,
        'enrolled': <String, dynamic>{},
      };
      await prefs.setString('logged_user', jsonEncode(adminUser));
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => MainDashboard(user: adminUser, firebaseReady: widget.firebaseReady),
        ),
      );
      return;
    }

    try {
      if (widget.firebaseReady) {
        final docRef = FirebaseFirestore.instance.collection('users').doc(mobile);
        final doc = await docRef.get();

        if (isLogin) {
          if (!doc.exists) {
            _msg("यह नंबर रजिस्टर नहीं है। पहले Register करें।");
            setState(() => loading = false);
            return;
          }
          final data = doc.data()!;
          if (data['blocked'] == true) {
            _msg("आपका अकाउंट Admin द्वारा ब्लॉक कर दिया गया है।");
            setState(() => loading = false);
            return;
          }
          if (data['password'] != pass) {
            _msg("गलत पासवर्ड! पुनः प्रयास करें।");
            setState(() => loading = false);
            return;
          }
          // Single Device Lock Enforcement
          final regDevice = data['deviceId'] ?? '';
          if (regDevice.isNotEmpty && regDevice != deviceId) {
            _msg("यह अकाउंट दूसरे फोन में लॉगिन है! डिवाइस रीसेट के लिए Admin से संपर्क करें।");
            setState(() => loading = false);
            return;
          }
          if (regDevice.isEmpty) {
            await docRef.update({'deviceId': deviceId});
          }
          await prefs.setString('logged_user', jsonEncode(data));
          if (!mounted) return;
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (_) => MainDashboard(user: data, firebaseReady: widget.firebaseReady),
            ),
          );
        } else {
          if (name.isEmpty) {
            _msg("कृपया अपना पूरा नाम लिखें।");
            setState(() => loading = false);
            return;
          }
          if (doc.exists) {
            _msg("यह मोबाइल नंबर पहले से रजिस्टर है। Sign In करें।");
            setState(() => loading = false);
            return;
          }
          final newUser = {
            'mobile': mobile,
            'name': name,
            'password': pass,
            'exam': examCtrl.text.trim(),
            'role': 'STUDENT',
            'blocked': false,
            'deviceId': deviceId,
            'photoBase64': '',
            'enrolled': <String, dynamic>{},
            'createdAt': DateTime.now().toIso8601String(),
          };
          await docRef.set(newUser);
          await prefs.setString('logged_user', jsonEncode(newUser));
          if (!mounted) return;
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (_) => MainDashboard(user: newUser, firebaseReady: widget.firebaseReady),
            ),
          );
        }
      } else {
        // Local Offline Fallback Mode (When Firebase is not linked yet)
        final localUsers = jsonDecode(prefs.getString('local_users') ?? '{}') as Map<String, dynamic>;
        if (isLogin) {
          if (!localUsers.containsKey(mobile) || localUsers[mobile]['password'] != pass) {
            _msg("गलत मोबाइल नंबर या पासवर्ड (या पहले Register करें)");
            setState(() => loading = false);
            return;
          }
          final u = localUsers[mobile] as Map<String, dynamic>;
          if (u['blocked'] == true) {
            _msg("आपका अकाउंट ब्लॉक है।");
            setState(() => loading = false);
            return;
          }
          await prefs.setString('logged_user', jsonEncode(u));
          if (!mounted) return;
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (_) => MainDashboard(user: u, firebaseReady: false),
            ),
          );
        } else {
          if (name.isEmpty) {
            _msg("कृपया अपना नाम लिखें।");
            setState(() => loading = false);
            return;
          }
          final newUser = {
            'mobile': mobile,
            'name': name,
            'password': pass,
            'exam': examCtrl.text.trim(),
            'role': 'STUDENT',
            'blocked': false,
            'deviceId': deviceId,
            'photoBase64': '',
            'enrolled': <String, dynamic>{},
            'createdAt': DateTime.now().toIso8601String(),
          };
          localUsers[mobile] = newUser;
          await prefs.setString('local_users', jsonEncode(localUsers));
          await prefs.setString('logged_user', jsonEncode(newUser));
          if (!mounted) return;
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (_) => MainDashboard(user: newUser, firebaseReady: false),
            ),
          );
        }
      }
    } catch (e) {
      _msg("Error: $e");
    }
    if (mounted) setState(() => loading = false);
  }

  void _msg(String t) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              const SizedBox(height: 16),
              ClipOval(child: Image.asset('assets/logo.png', width: 110, height: 110)),
              const SizedBox(height: 12),
              const Text(
                "Studyमंच में स्वागत है",
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Color(0xFF0E131F)),
              ),
              const Text(
                "मोबाइल नंबर और पासवर्ड से लॉगिन या रजिस्टर करें",
                style: TextStyle(fontSize: 13, color: Colors.black54),
              ),
              const SizedBox(height: 22),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isLogin ? const Color(0xFFD32F2F) : Colors.grey.shade200,
                        foregroundColor: isLogin ? Colors.white : Colors.black87,
                      ),
                      onPressed: () => setState(() => isLogin = true),
                      child: const Text("Sign In (लॉगिन)"),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: !isLogin ? const Color(0xFFD32F2F) : Colors.grey.shade200,
                        foregroundColor: !isLogin ? Colors.white : Colors.black87,
                      ),
                      onPressed: () => setState(() => isLogin = false),
                      child: const Text("Register (नया खाता)"),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              if (!isLogin) ...[
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: "पूरा नाम (Full Name)",
                    prefixIcon: Icon(Icons.person),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              TextField(
                controller: mobileCtrl,
                keyboardType: TextInputType.phone,
                maxLength: 10,
                decoration: const InputDecoration(
                  labelText: "मोबाइल नंबर (10 अंक)",
                  prefixIcon: Icon(Icons.phone_android),
                  border: OutlineInputBorder(),
                  counterText: "",
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: passCtrl,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: "पासवर्ड (Password)",
                  prefixIcon: Icon(Icons.lock),
                  border: OutlineInputBorder(),
                ),
              ),
              if (!isLogin) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: examCtrl,
                  decoration: const InputDecoration(
                    labelText: "लक्ष्य परीक्षा (जैसे BPSC TRE 4.0, SSC, TET)",
                    prefixIcon: Icon(Icons.school),
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFD32F2F),
                    foregroundColor: Colors.white,
                  ),
                  onPressed: loading ? null : _submitAuth,
                  child: loading
                      ? const CircularProgressIndicator(color: Colors.white)
                      : Text(
                          isLogin ? "Sign In करें" : "Register & आगे बढ़ें",
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                "🔒 सुरक्षा: इस ऐप के अंदर स्क्रीनशॉट और स्क्रीन रिकॉर्डिंग पूरी तरह प्रतिबंधित है।",
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11, color: Colors.redAccent),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ==================== MAIN DASHBOARD (EXACT REFERENCE UI) ====================
class MainDashboard extends StatefulWidget {
  final Map<String, dynamic> user;
  final bool firebaseReady;
  const MainDashboard({super.key, required this.user, required this.firebaseReady});

  @override
  State<MainDashboard> createState() => _MainDashboardState();
}

class _MainDashboardState extends State<MainDashboard> {
  int bottomIdx = 0;
  late Map<String, dynamic> currentUser;
  List<Map<String, dynamic>> packages = [];
  List<String> banners = [
    "🔥 BPSC TRE 4.0 (1-5, 6-8, 9-10, 11-12) फुल मॉक टेस्ट व प्रैक्टिस सेट लाइव!",
    "🎯 सभी विषयों के PYQ (Previous Year Papers) व PDF Notes उपलब्ध!"
  ];
  String rojpayLink = "https://rojpay.in/";
  String whatsappHelp = "919999999999";
  String youtubeLink = "https://youtube.com";

  @override
  void initState() {
    super.initState();
    currentUser = Map<String, dynamic>.from(widget.user);
    _loadInitialData();
  }

  Future<void> _loadInitialData() async {
    final prefs = await SharedPreferences.getInstance();
    rojpayLink = prefs.getString('rojpay_link') ?? rojpayLink;
    whatsappHelp = prefs.getString('whatsapp_help') ?? whatsappHelp;
    youtubeLink = prefs.getString('youtube_link') ?? youtubeLink;

    // Default sample packages so app looks rich immediately
    final defaultPkgs = [
      {
        'id': 'PKG_TRE4_PRT',
        'title': 'BPSC TRE 4.0 Primary (1–5) Full Test Series (25 Mocks)',
        'category': 'Test Series',
        'exam': 'BPSC TRE 4.0',
        'mrp': 999,
        'price': 149,
        'validityDays': 180,
        'isFree': false,
        'pdfUrl': '',
        'questions': [
          {
            'q': '1917 के चंपारण सत्याग्रह में महात्मा गांधी को किसने आमंत्रित किया था?',
            'a': 'डॉ. राजेंद्र प्रसाद',
            'b': 'राजकुमार शुक्ल',
            'c': 'अनुग्रह नारायण सिन्हा',
            'd': 'ब्रजकिशोर प्रसाद',
            'ans': 'B',
            'exp': '1916 के लखनऊ अधिवेशन में राजकुमार शुक्ल ने गांधीजी को चंपारण आने के लिए आमंत्रित किया था।'
          },
          {
            'q': 'बिहार का कौन-सा जिला नेपाल के साथ सीमा साझा नहीं करता है?',
            'a': 'पश्चिमी चंपारण',
            'b': 'सीतामढ़ी',
            'c': 'मधुबनी',
            'd': 'पूर्णिया',
            'ans': 'D',
            'exp': 'पूर्णिया की सीमा नेपाल से नहीं लगती।'
          }
        ]
      },
      {
        'id': 'PKG_TRE4_PYQ',
        'title': 'BPSC TRE 1.0, 2.0 & 3.0 All Shift PYQ Practice Set',
        'category': 'PYQ',
        'exam': 'BPSC TRE 4.0',
        'mrp': 499,
        'price': 0,
        'validityDays': 365,
        'isFree': true,
        'pdfUrl': '',
        'questions': [
          {
            'q': 'वायुमंडल की किस परत में ओजोन परत मुख्य रूप से पाई जाती है?',
            'a': 'क्षोभमंडल',
            'b': 'समतापमंडल',
            'c': 'मध्यमंडल',
            'd': 'आयनमंडल',
            'ans': 'B',
            'exp': 'ओजोन परत समतापमंडल (Stratosphere) में पाई जाती है।'
          }
        ]
      }
    ];

    if (widget.firebaseReady) {
      try {
        final snap = await FirebaseFirestore.instance.collection('packages').get();
        if (snap.docs.isNotEmpty) {
          packages = snap.docs.map((d) => d.data()).toList();
        } else {
          packages = defaultPkgs;
        }
        final cfg = await FirebaseFirestore.instance.collection('settings').doc('app').get();
        if (cfg.exists) {
          final d = cfg.data()!;
          rojpayLink = d['rojpayLink'] ?? rojpayLink;
          whatsappHelp = d['whatsappHelp'] ?? whatsappHelp;
          youtubeLink = d['youtubeLink'] ?? youtubeLink;
          if (d['banners'] != null) banners = List<String>.from(d['banners']);
        }
        // Refresh user enrolled/blocked status live
        final uDoc = await FirebaseFirestore.instance.collection('users').doc(currentUser['mobile']).get();
        if (uDoc.exists) {
          currentUser = uDoc.data()!;
          if (currentUser['blocked'] == true && mounted) {
            _logout();
            return;
          }
        }
      } catch (_) {
        packages = defaultPkgs;
      }
    } else {
      final saved = prefs.getString('local_packages');
      if (saved != null) {
        packages = List<Map<String, dynamic>>.from(jsonDecode(saved));
      } else {
        packages = defaultPkgs;
        await prefs.setString('local_packages', jsonEncode(defaultPkgs));
      }
    }
    if (mounted) setState(() {});
  }

  bool _hasValidAccess(Map<String, dynamic> pkg) {
    if (currentUser['role'] == 'ADMIN') return true;
    if (pkg['isFree'] == true || (pkg['price'] ?? 0) == 0) return true;
    final enrolled = (currentUser['enrolled'] ?? {}) as Map<String, dynamic>;
    final id = pkg['id'];
    if (!enrolled.containsKey(id)) return false;
    final expiryStr = enrolled[id]['expiryDate'] ?? '';
    if (expiryStr.isEmpty) return true;
    final exp = DateTime.tryParse(expiryStr);
    if (exp == null) return true;
    return DateTime.now().isBefore(exp);
  }

  String _remainingValidityText(String pkgId) {
    final enrolled = (currentUser['enrolled'] ?? {}) as Map<String, dynamic>;
    if (!enrolled.containsKey(pkgId)) return "Free Access";
    final exp = DateTime.tryParse(enrolled[pkgId]['expiryDate'] ?? '');
    if (exp == null) return "Active";
    final days = exp.difference(DateTime.now()).inDays;
    return days >= 0
        ? "वैधता शेष: $days दिन (${DateFormat('dd MMM yyyy').format(exp)})"
        : "Expired (वैधता समाप्त)";
  }

  Future<void> _logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('logged_user');
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => AuthScreen(firebaseReady: widget.firebaseReady)),
      (_) => false,
    );
  }

  void _openAdminPinDialog() {
    if (currentUser['role'] == 'ADMIN') {
      _goAdminPanel();
      return;
    }
    final pinCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("🔐 Admin Control PIN"),
        content: TextField(
          controller: pinCtrl,
          obscureText: true,
          decoration: const InputDecoration(hintText: "Admin PIN दर्ज करें (Default: MD3613)"),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Cancel")),
          ElevatedButton(
            onPressed: () async {
              final prefs = await SharedPreferences.getInstance();
              final realPin = prefs.getString('admin_pin') ?? DEFAULT_ADMIN_PIN;
              if (pinCtrl.text.trim() == realPin) {
                Navigator.pop(ctx);
                _goAdminPanel();
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text("गलत Admin PIN!")),
                );
              }
            },
            child: const Text("Unlock"),
          ),
        ],
      ),
    );
  }

  void _goAdminPanel() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AdminPanelScreen(
          firebaseReady: widget.firebaseReady,
          packages: packages,
        ),
      ),
    );
    _loadInitialData();
  }

  @override
  Widget build(BuildContext context) {
    final isAdmin = currentUser['role'] == 'ADMIN';
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        if (bottomIdx != 0) {
          setState(() => bottomIdx = 0);
          return;
        }
        final exit = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text("Studyमंच"),
            content: const Text("क्या आप ऐप बंद करना चाहते हैं?"),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text("नहीं")),
              ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text("हाँ, बंद करें")),
            ],
          ),
        );
        if (exit == true && context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
      appBar: AppBar(
        title: GestureDetector(
          onLongPress: _openAdminPinDialog,
          child: const Text("Studyमंच", style: TextStyle(fontWeight: FontWeight.bold)),
        ),
        actions: [
          if (isAdmin)
            TextButton.icon(
              onPressed: _goAdminPanel,
              icon: const Icon(Icons.admin_panel_settings, color: Colors.yellow),
              label: const Text("Admin", style: TextStyle(color: Colors.yellow, fontWeight: FontWeight.bold)),
            ),
          IconButton(
            icon: const Icon(Icons.notifications_active),
            onPressed: () => _showNotificationsSheet(),
          ),
        ],
      ),
      drawer: _buildLeftDrawer(),
      body: IndexedStack(
        index: bottomIdx,
        children: [
          _buildHomeTab(),
          _buildStoreTab(),
          _buildMyCoursesTab(),
          _buildChatsDoubtsTab(),
          _buildProfileTab(),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: bottomIdx,
        onTap: (i) => setState(() => bottomIdx = i),
        type: BottomNavigationBarType.fixed,
        selectedItemColor: const Color(0xFFD32F2F),
        unselectedItemColor: Colors.grey.shade600,
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home), label: "Home"),
          BottomNavigationBarItem(icon: Icon(Icons.storefront), label: "Store"),
          BottomNavigationBarItem(icon: Icon(Icons.book), label: "My Courses"),
          BottomNavigationBarItem(icon: Icon(Icons.chat_bubble_outline), label: "Chats"),
          BottomNavigationBarItem(icon: Icon(Icons.person_outline), label: "Profile"),
        ],
      ),
      ),
    );
  }

  // ---- LEFT SIDE DRAWER (MATCHING REFERENCE SCREENSHOT 2) ----
  Widget _buildLeftDrawer() {
    final photoB64 = currentUser['photoBase64'] ?? '';
    return Drawer(
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(20, 48, 20, 20),
            color: Colors.white,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 36,
                  backgroundColor: Colors.grey.shade200,
                  backgroundImage: photoB64.isNotEmpty ? MemoryImage(base64Decode(photoB64)) : null,
                  child: photoB64.isEmpty ? const Icon(Icons.person, size: 40, color: Colors.grey) : null,
                ),
                const SizedBox(height: 12),
                Text(
                  currentUser['name'] ?? 'Student',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                Text(
                  "Mobile: ${currentUser['mobile']} | Studyमंच",
                  style: const TextStyle(fontSize: 12, color: Colors.black54),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          _drawerTile(Icons.folder_open, "Free Material & PYQ", "NEW", () {
            Navigator.pop(context);
            setState(() => bottomIdx = 1);
          }),
          _drawerTile(Icons.person_outline, "Edit Profile & Photo", null, () {
            Navigator.pop(context);
            setState(() => bottomIdx = 4);
          }),
          _drawerTile(Icons.payment, "Payments & Orders", null, () {
            Navigator.pop(context);
            setState(() => bottomIdx = 2);
          }),
          _drawerTile(Icons.play_circle_fill, "YouTube Channel", null, () async {
            final uri = Uri.parse(youtubeLink);
            if (await canLaunchUrl(uri)) await launchUrl(uri, mode: LaunchMode.externalApplication);
          }),
          _drawerTile(Icons.admin_panel_settings, "Admin Control Panel", "OWNER", () {
            Navigator.pop(context);
            _openAdminPinDialog();
          }),
          _drawerTile(Icons.logout, "Logout (लॉगआउट)", null, _logout),
        ],
      ),
    );
  }

  Widget _drawerTile(IconData icon, String title, String? badge, VoidCallback onTap) {
    return ListTile(
      leading: Icon(icon, color: Colors.black87),
      title: Text(title, style: const TextStyle(fontSize: 14)),
      trailing: badge != null
          ? Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(color: const Color(0xFFD32F2F), borderRadius: BorderRadius.circular(10)),
              child: Text(badge, style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
            )
          : null,
      onTap: onTap,
    );
  }

  // ---- HOME TAB (MATCHING REFERENCE SCREENSHOT 1) ----
  Widget _buildHomeTab() {
    return RefreshIndicator(
      onRefresh: _loadInitialData,
      child: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          // Top Sliding Promo Banner
          SizedBox(
            height: 145,
            child: PageView.builder(
              itemCount: banners.length,
              itemBuilder: (_, i) => Container(
                margin: const EdgeInsets.only(right: 8),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [Color(0xFF0E131F), Color(0xFF8B0000)]),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFEAB308), width: 1.5),
                ),
                child: Row(
                  children: [
                    ClipOval(child: Image.asset('assets/logo.png', width: 68, height: 68)),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(color: const Color(0xFFEAB308), borderRadius: BorderRadius.circular(6)),
                            child: const Text("STUDYमंच LIVE", style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            banners[i],
                            style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold),
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),
          const Text("Filter Categories", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          // 4 Colorful Cards matching Screenshot 1
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.45,
            children: [
              _categoryTile("Test Series", const Color(0xFF2563EB), Icons.quiz, () => setState(() => bottomIdx = 1)),
              _categoryTile("Practice Sets", const Color(0xFFDC2626), Icons.edit_document, () => setState(() => bottomIdx = 1)),
              _categoryTile("PYQ Papers", const Color(0xFF6D4C41), Icons.history_edu, () => setState(() => bottomIdx = 1)),
              _categoryTile("PDF Notes", const Color(0xFF16A34A), Icons.picture_as_pdf, () => setState(() => bottomIdx = 1)),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text("Featured Test Series & Sets", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              TextButton(onPressed: () => setState(() => bottomIdx = 1), child: const Text("See All")),
            ],
          ),
          ...packages.map((p) => _packageCard(p)),
        ],
      ),
    );
  }

  Widget _categoryTile(String title, Color color, IconData icon, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(title, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                const Icon(Icons.arrow_forward, color: Colors.white),
              ],
            ),
            Positioned(
              right: 0,
              bottom: 0,
              child: Icon(icon, size: 44, color: Colors.white.withOpacity(0.25)),
            ),
          ],
        ),
      ),
    );
  }

  // ---- STORE TAB ----
  Widget _buildStoreTab() {
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        const Text("सभी Test Series, Practice Sets, PYQ व Notes", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        const SizedBox(height: 10),
        ...packages.map((p) => _packageCard(p)),
      ],
    );
  }

  // ---- MY COURSES TAB ----
  Widget _buildMyCoursesTab() {
    final myList = packages.where((p) => _hasValidAccess(p)).toList();
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        const Text("मेरे खरीदे हुए व अनलॉक टेस्ट बैच (My Courses)", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        const SizedBox(height: 10),
        if (myList.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text("अभी आपने कोई पेड टेस्ट सीरीज़ नहीं खरीदी है। Store से अपना बैच चुनें।"),
            ),
          ),
        ...myList.map((p) => _packageCard(p, showExpiry: true)),
      ],
    );
  }

  Widget _packageCard(Map<String, dynamic> pkg, {bool showExpiry = false}) {
    final unlocked = _hasValidAccess(pkg);
    final isFree = pkg['isFree'] == true || (pkg['price'] ?? 0) == 0;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: isFree ? Colors.green.shade100 : Colors.amber.shade100,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    isFree ? "FREE" : "${pkg['category']} • ${pkg['validityDays']} Days",
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: isFree ? Colors.green.shade800 : Colors.brown.shade800,
                    ),
                  ),
                ),
                const Spacer(),
                Text(pkg['exam'] ?? '', style: const TextStyle(fontSize: 11, color: Colors.black54)),
              ],
            ),
            const SizedBox(height: 8),
            Text(pkg['title'] ?? '', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
            if (showExpiry) ...[
              const SizedBox(height: 4),
              Text(_remainingValidityText(pkg['id']), style: const TextStyle(fontSize: 12, color: Colors.green, fontWeight: FontWeight.w600)),
            ],
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                if (!isFree)
                  Row(
                    children: [
                      Text(
                        "₹${pkg['mrp']}",
                        style: const TextStyle(decoration: TextDecoration.lineThrough, color: Colors.grey, fontSize: 13),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        "₹${pkg['price']}",
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFFD32F2F)),
                      ),
                    ],
                  )
                else
                  const Text("₹0 (Free)", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.green)),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: unlocked ? Colors.green : const Color(0xFFD32F2F),
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () {
                    if (unlocked) {
                      _openPackageContent(pkg);
                    } else {
                      _openBuyDialog(pkg);
                    }
                  },
                  child: Text(unlocked ? "Open & Start" : "Buy Now"),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _openBuyDialog(Map<String, dynamic> pkg) {
    final utrCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text("Buy: ${pkg['title']}"),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text("देय राशि: ₹${pkg['price']} (वैधता: ${pkg['validityDays']} दिन)", style: const TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              const Text("1. नीचे दिए बटन से RojPay पर पेमेंट करें।\n2. पेमेंट के बाद 12 अंकों का UTR / Transaction ID डालकर सबमिट करें।", style: TextStyle(fontSize: 12)),
              const SizedBox(height: 10),
              ElevatedButton.icon(
                onPressed: () async {
                  final uri = Uri.parse(rojpayLink);
                  if (await canLaunchUrl(uri)) await launchUrl(uri, mode: LaunchMode.externalApplication);
                },
                icon: const Icon(Icons.payment),
                label: const Text("Pay via RojPay Link"),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: utrCtrl,
                decoration: const InputDecoration(
                  labelText: "UTR / Transaction ID दर्ज करें",
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Cancel")),
          ElevatedButton(
            onPressed: () async {
              if (utrCtrl.text.trim().isEmpty) return;
              if (widget.firebaseReady) {
                await FirebaseFirestore.instance.collection('orders').add({
                  'mobile': currentUser['mobile'],
                  'studentName': currentUser['name'],
                  'pkgId': pkg['id'],
                  'pkgTitle': pkg['title'],
                  'amount': pkg['price'],
                  'validityDays': pkg['validityDays'],
                  'utr': utrCtrl.text.trim(),
                  'status': 'PENDING',
                  'createdAt': DateTime.now().toIso8601String(),
                });
              }
              if (!mounted) return;
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text("पेमेंट रिक्वेस्ट भेज दी गई है! Admin अप्रूव करते ही My Courses में खुल जाएगा।")),
              );
            },
            child: const Text("Submit Order"),
          ),
        ],
      ),
    );
  }

  void _openPackageContent(Map<String, dynamic> pkg) {
    final pdfUrl = (pkg['pdfUrl'] ?? '').toString();
    final qs = List<Map<String, dynamic>>.from(pkg['questions'] ?? []);
    if (pdfUrl.isNotEmpty && qs.isEmpty) {
      launchUrl(Uri.parse(pdfUrl), mode: LaunchMode.externalApplication);
      return;
    }
    if (qs.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("इस सेट में प्रश्न जल्द अपडेट होंगे।")));
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => TestPlayerScreen(title: pkg['title'], questions: qs)),
    );
  }

  // ---- CHATS / DOUBTS TAB ----
  Widget _buildChatsDoubtsTab() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.support_agent, size: 64, color: Color(0xFFD32F2F)),
            const SizedBox(height: 12),
            const Text("Studyमंच Help & Doubt Support", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            const Text("किसी भी प्रश्न या पेमेंट सहायता के लिए सीधे Admin से जुड़ें।", textAlign: TextAlign.center),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white),
              onPressed: () async {
                final uri = Uri.parse("https://wa.me/$whatsappHelp");
                if (await canLaunchUrl(uri)) await launchUrl(uri, mode: LaunchMode.externalApplication);
              },
              icon: const Icon(Icons.chat),
              label: const Text("WhatsApp Support पर बात करें"),
            ),
          ],
        ),
      ),
    );
  }

  // ---- PROFILE & PHOTO EDIT TAB ----
  Widget _buildProfileTab() {
    final photoB64 = currentUser['photoBase64'] ?? '';
    final nameCtrl = TextEditingController(text: currentUser['name']);
    final examCtrl = TextEditingController(text: currentUser['exam']);

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Center(
          child: Stack(
            children: [
              CircleAvatar(
                radius: 52,
                backgroundColor: Colors.grey.shade300,
                backgroundImage: photoB64.isNotEmpty ? MemoryImage(base64Decode(photoB64)) : null,
                child: photoB64.isEmpty ? const Icon(Icons.person, size: 54) : null,
              ),
              Positioned(
                bottom: 0,
                right: 0,
                child: CircleAvatar(
                  backgroundColor: const Color(0xFFD32F2F),
                  radius: 18,
                  child: IconButton(
                    icon: const Icon(Icons.camera_alt, size: 16, color: Colors.white),
                    onPressed: () async {
                      final picker = ImagePicker();
                      final file = await picker.pickImage(source: ImageSource.gallery, maxWidth: 256, imageQuality: 70);
                      if (file != null) {
                        final bytes = await file.readAsBytes();
                        final b64 = base64Encode(bytes);
                        setState(() => currentUser['photoBase64'] = b64);
                        final prefs = await SharedPreferences.getInstance();
                        await prefs.setString('logged_user', jsonEncode(currentUser));
                        if (widget.firebaseReady) {
                          await FirebaseFirestore.instance.collection('users').doc(currentUser['mobile']).update({'photoBase64': b64});
                        }
                      }
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        TextField(
          controller: nameCtrl,
          decoration: const InputDecoration(labelText: "आपका नाम", border: OutlineInputBorder()),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: examCtrl,
          decoration: const InputDecoration(labelText: "लक्ष्य परीक्षा", border: OutlineInputBorder()),
        ),
        const SizedBox(height: 14),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFD32F2F), foregroundColor: Colors.white),
          onPressed: () async {
            currentUser['name'] = nameCtrl.text.trim();
            currentUser['exam'] = examCtrl.text.trim();
            final prefs = await SharedPreferences.getInstance();
            await prefs.setString('logged_user', jsonEncode(currentUser));
            if (widget.firebaseReady) {
              await FirebaseFirestore.instance.collection('users').doc(currentUser['mobile']).update({
                'name': currentUser['name'],
                'exam': currentUser['exam'],
              });
            }
            setState(() {});
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("प्रोफाइल अपडेट हो गई!")));
          },
          child: const Text("Save Profile"),
        ),
      ],
    );
  }

  void _showNotificationsSheet() {
    showModalBottomSheet(
      context: context,
      builder: (_) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text("🔔 ताज़ा सूचनाएं (Notifications)", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const Divider(),
            ...banners.map((b) => ListTile(leading: const Icon(Icons.campaign, color: Colors.red), title: Text(b))),
          ],
        ),
      ),
    );
  }
}

// ==================== CBT MOCK TEST PLAYER ====================
class TestPlayerScreen extends StatefulWidget {
  final String title;
  final List<Map<String, dynamic>> questions;
  const TestPlayerScreen({super.key, required this.title, required this.questions});

  @override
  State<TestPlayerScreen> createState() => _TestPlayerScreenState();
}

class _TestPlayerScreenState extends State<TestPlayerScreen> {
  int idx = 0;
  Map<int, String> selected = {};
  bool submitted = false;
  int secondsLeft = 150 * 60;
  Timer? timer;

  @override
  void initState() {
    super.initState();
    timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (secondsLeft > 0 && !submitted) {
        setState(() => secondsLeft--);
      } else {
        t.cancel();
      }
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (submitted) {
      int correct = 0, wrong = 0;
      for (int i = 0; i < widget.questions.length; i++) {
        if (!selected.containsKey(i)) continue;
        if (selected[i] == widget.questions[i]['ans']) {
          correct++;
        } else {
          wrong++;
        }
      }
      return Scaffold(
        appBar: AppBar(title: const Text("Result & Solutions")),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              color: const Color(0xFF0E131F),
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  children: [
                    Text("Score: $correct / ${widget.questions.length}", style: const TextStyle(color: Color(0xFFEAB308), fontSize: 24, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 6),
                    Text("Correct: $correct  |  Wrong: $wrong  |  Skipped: ${widget.questions.length - correct - wrong}", style: const TextStyle(color: Colors.white)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            ...List.generate(widget.questions.length, (i) {
              final q = widget.questions[i];
              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text("Q${i + 1}. ${q['q']}", style: const TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 4),
                      Text("Your Ans: ${selected[i] ?? 'None'} | Correct: ${q['ans']}", style: const TextStyle(color: Colors.green, fontWeight: FontWeight.bold)),
                      if ((q['exp'] ?? '').toString().isNotEmpty)
                        Text("व्याख्या: ${q['exp']}", style: const TextStyle(fontSize: 12, color: Colors.black87)),
                    ],
                  ),
                ),
              );
            }),
          ],
        ),
      );
    }

    final q = widget.questions[idx];
    final mins = (secondsLeft ~/ 60).toString().padLeft(2, '0');
    final secs = (secondsLeft % 60).toString().padLeft(2, '0');

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title, style: const TextStyle(fontSize: 14)),
        actions: [
          Center(child: Text("⏱ $mins:$secs  ", style: const TextStyle(fontWeight: FontWeight.bold))),
          TextButton(
            onPressed: () => setState(() => submitted = true),
            child: const Text("SUBMIT", style: TextStyle(color: Colors.yellow, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("Question ${idx + 1} of ${widget.questions.length}", style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
            const SizedBox(height: 10),
            Text(q['q'] ?? '', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            const SizedBox(height: 16),
            for (final opt in ['A', 'B', 'C', 'D'])
              Card(
                color: selected[idx] == opt ? Colors.red.shade50 : Colors.white,
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: selected[idx] == opt ? const Color(0xFFD32F2F) : Colors.grey.shade200,
                    foregroundColor: selected[idx] == opt ? Colors.white : Colors.black,
                    child: Text(opt),
                  ),
                  title: Text(q[opt.toLowerCase()] ?? ''),
                  onTap: () => setState(() => selected[idx] = opt),
                ),
              ),
            const Spacer(),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                ElevatedButton(
                  onPressed: idx > 0 ? () => setState(() => idx--) : null,
                  child: const Text("Previous"),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFD32F2F), foregroundColor: Colors.white),
                  onPressed: () {
                    if (idx < widget.questions.length - 1) {
                      setState(() => idx++);
                    } else {
                      setState(() => submitted = true);
                    }
                  },
                  child: Text(idx < widget.questions.length - 1 ? "Save & Next" : "Finish Test"),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ==================== A-TO-Z ADMIN CONTROL PANEL ====================
class AdminPanelScreen extends StatefulWidget {
  final bool firebaseReady;
  final List<Map<String, dynamic>> packages;
  const AdminPanelScreen({super.key, required this.firebaseReady, required this.packages});

  @override
  State<AdminPanelScreen> createState() => _AdminPanelScreenState();
}

class _AdminPanelScreenState extends State<AdminPanelScreen> with SingleTickerProviderStateMixin {
  late TabController tabCtrl;
  late List<Map<String, dynamic>> pkgs;
  List<Map<String, dynamic>> students = [];
  List<Map<String, dynamic>> orders = [];

  @override
  void initState() {
    super.initState();
    tabCtrl = TabController(length: 4, vsync: this);
    pkgs = List<Map<String, dynamic>>.from(widget.packages);
    _loadAdminLists();
  }

  Future<void> _loadAdminLists() async {
    if (widget.firebaseReady) {
      final uSnap = await FirebaseFirestore.instance.collection('users').get();
      students = uSnap.docs.map((d) => d.data()).toList();
      final oSnap = await FirebaseFirestore.instance.collection('orders').get();
      orders = oSnap.docs.map((d) => {'docId': d.id, ...d.data()}).toList();
    } else {
      final prefs = await SharedPreferences.getInstance();
      final lu = jsonDecode(prefs.getString('local_users') ?? '{}') as Map<String, dynamic>;
      students = lu.values.map((e) => Map<String, dynamic>.from(e)).toList();
    }
    if (mounted) setState(() {});
  }

  Future<void> _savePackages() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('local_packages', jsonEncode(pkgs));
    if (widget.firebaseReady) {
      for (final p in pkgs) {
        await FirebaseFirestore.instance.collection('packages').doc(p['id']).set(p);
      }
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("⚙️ Studyमंच Admin Control"),
        bottom: TabBar(
          controller: tabCtrl,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          indicatorColor: Colors.yellow,
          isScrollable: true,
          tabs: const [
            Tab(text: "📦 Packages & Price"),
            Tab(text: "👥 Students & Access"),
            Tab(text: "💳 Orders & RojPay"),
            Tab(text: "🔔 Notify & Settings"),
          ],
        ),
      ),
      body: TabBarView(
        controller: tabCtrl,
        children: [
          _buildPackagesAdmin(),
          _buildStudentsAdmin(),
          _buildOrdersAdmin(),
          _buildNotifySettingsAdmin(),
        ],
      ),
    );
  }

  // TAB 1: CREATE / EDIT TEST SERIES, PRACTICE SETS, PYQ, NOTES & PRICE/VALIDITY
  Widget _buildPackagesAdmin() {
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        ElevatedButton.icon(
          style: ElevatedButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white),
          onPressed: () => _openCreateOrEditPackage(null),
          icon: const Icon(Icons.add),
          label: const Text("नया Test Series / Practice Set / PYQ / Notes जोड़ें"),
        ),
        const SizedBox(height: 12),
        ...pkgs.asMap().entries.map((entry) {
          final i = entry.key;
          final p = entry.value;
          return Card(
            child: ListTile(
              title: Text(p['title'] ?? '', style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text("${p['category']} | Price: ₹${p['price']} (MRP ₹${p['mrp']}) | Validity: ${p['validityDays']} Days"),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(icon: const Icon(Icons.edit, color: Colors.blue), onPressed: () => _openCreateOrEditPackage(i)),
                  IconButton(
                    icon: const Icon(Icons.delete, color: Colors.red),
                    onPressed: () async {
                      final id = p['id'];
                      pkgs.removeAt(i);
                      if (widget.firebaseReady) {
                        await FirebaseFirestore.instance.collection('packages').doc(id).delete();
                      }
                      await _savePackages();
                    },
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  void _openCreateOrEditPackage(int? editIndex) {
    final existing = editIndex != null ? pkgs[editIndex] : null;
    final titleCtrl = TextEditingController(text: existing?['title'] ?? '');
    final examCtrl = TextEditingController(text: existing?['exam'] ?? 'BPSC TRE 4.0');
    final mrpCtrl = TextEditingController(text: (existing?['mrp'] ?? 999).toString());
    final priceCtrl = TextEditingController(text: (existing?['price'] ?? 149).toString());
    final valCtrl = TextEditingController(text: (existing?['validityDays'] ?? 180).toString());
    final pdfCtrl = TextEditingController(text: existing?['pdfUrl'] ?? '');
    final bulkQCtrl = TextEditingController();
    String category = existing?['category'] ?? 'Test Series';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text(existing == null ? "नया पैकेज बनाएं" : "पैकेज व प्राइस एडिट करें"),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  value: category,
                  items: ['Test Series', 'Practice Sets', 'PYQ', 'PDF Notes']
                      .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                      .toList(),
                  onChanged: (v) => setS(() => category = v!),
                  decoration: const InputDecoration(labelText: "Category"),
                ),
                TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: "Title (नाम)")),
                TextField(controller: examCtrl, decoration: const InputDecoration(labelText: "Exam (जैसे BPSC TRE 4.0)")),
                Row(
                  children: [
                    Expanded(child: TextField(controller: mrpCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: "MRP ₹"))),
                    const SizedBox(width: 8),
                    Expanded(child: TextField(controller: priceCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: "Offer Price ₹ (0=Free)"))),
                  ],
                ),
                TextField(controller: valCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: "Fixed Validity (दिनों में, जैसे 90, 180, 365)")),
                TextField(controller: pdfCtrl, decoration: const InputDecoration(labelText: "PDF Link (अगर Notes है तो)")),
                const SizedBox(height: 8),
                TextField(
                  controller: bulkQCtrl,
                  maxLines: 5,
                  decoration: const InputDecoration(
                    labelText: "Paste Questions (Q1. ... A) ... B) ... C) ... D) ... Ans: B Ex: ...)",
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Cancel")),
            ElevatedButton(
              onPressed: () async {
                final price = int.tryParse(priceCtrl.text.trim()) ?? 0;
                final parsedQs = _parseTextQuestions(bulkQCtrl.text);
                final finalQs = parsedQs.isNotEmpty ? parsedQs : (existing?['questions'] ?? []);
                final pkgObj = {
                  'id': existing?['id'] ?? 'PKG_${DateTime.now().millisecondsSinceEpoch}',
                  'title': titleCtrl.text.trim(),
                  'category': category,
                  'exam': examCtrl.text.trim(),
                  'mrp': int.tryParse(mrpCtrl.text.trim()) ?? 999,
                  'price': price,
                  'validityDays': int.tryParse(valCtrl.text.trim()) ?? 180,
                  'isFree': price == 0,
                  'pdfUrl': pdfCtrl.text.trim(),
                  'questions': finalQs,
                };
                if (editIndex != null) {
                  pkgs[editIndex] = pkgObj;
                } else {
                  pkgs.insert(0, pkgObj);
                }
                await _savePackages();
                if (!mounted) return;
                Navigator.pop(ctx);
              },
              child: const Text("Save & Publish"),
            ),
          ],
        ),
      ),
    );
  }

  List<Map<String, dynamic>> _parseTextQuestions(String raw) {
    if (raw.trim().isEmpty) return [];
    final blocks = raw.trim().split(RegExp(r'\n(?=Q?\d+[\.\)]\s)', caseSensitive: false));
    final list = <Map<String, dynamic>>[];
    for (final b in blocks) {
      final lines = b.trim().split('\n').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
      if (lines.length < 5) continue;
      final qText = lines[0].replaceFirst(RegExp(r'^Q?\d+[\.\)]\s*', caseSensitive: false), '');
      String a = '', bb = '', c = '', d = '', ans = 'A', exp = '';
      for (final l in lines.skip(1)) {
        if (RegExp(r'^A[\)\.]', caseSensitive: false).hasMatch(l)) a = l.replaceFirst(RegExp(r'^A[\)\.]\s*', caseSensitive: false), '');
        else if (RegExp(r'^B[\)\.]', caseSensitive: false).hasMatch(l)) bb = l.replaceFirst(RegExp(r'^B[\)\.]\s*', caseSensitive: false), '');
        else if (RegExp(r'^C[\)\.]', caseSensitive: false).hasMatch(l)) c = l.replaceFirst(RegExp(r'^C[\)\.]\s*', caseSensitive: false), '');
        else if (RegExp(r'^D[\)\.]', caseSensitive: false).hasMatch(l)) d = l.replaceFirst(RegExp(r'^D[\)\.]\s*', caseSensitive: false), '');
        else if (RegExp(r'^(Ans|Answer|उत्तर)\s*[:\-]', caseSensitive: false).hasMatch(l)) {
          ans = l.replaceFirst(RegExp(r'^(Ans|Answer|उत्तर)\s*[:\-]\s*', caseSensitive: false), '').trim()[0].toUpperCase();
        } else if (RegExp(r'^(Ex|Explanation|व्याख्या)\s*[:\-]', caseSensitive: false).hasMatch(l)) {
          exp = l.replaceFirst(RegExp(r'^(Ex|Explanation|व्याख्या)\s*[:\-]\s*', caseSensitive: false), '').trim();
        }
      }
      list.add({'q': qText, 'a': a, 'b': bb, 'c': c, 'd': d, 'ans': ans, 'exp': exp});
    }
    return list;
  }

  // TAB 2: ALL STUDENTS LIST, BLOCK/UNBLOCK, RESET DEVICE, GRANT FREE BATCH ACCESS
  Widget _buildStudentsAdmin() {
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Text("कुल रजिस्टर्ड छात्र: ${students.length}", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        const SizedBox(height: 10),
        if (students.isEmpty) const Text("अभी कोई छात्र रजिस्टर नहीं हुआ है।"),
        ...students.map((s) {
          final isBlocked = s['blocked'] == true;
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text("${s['name']} (${s['mobile']})", style: const TextStyle(fontWeight: FontWeight.bold)),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: isBlocked ? Colors.red.shade100 : Colors.green.shade100,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(isBlocked ? "BLOCKED" : "ACTIVE", style: TextStyle(fontSize: 11, color: isBlocked ? Colors.red : Colors.green)),
                      ),
                    ],
                  ),
                  Text("Exam: ${s['exam'] ?? ''}", style: const TextStyle(fontSize: 12, color: Colors.black54)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white),
                        onPressed: () => _grantFreeBatchDialog(s),
                        child: const Text("🎁 Give Free Access"),
                      ),
                      OutlinedButton(
                        onPressed: () async {
                          if (widget.firebaseReady) {
                            await FirebaseFirestore.instance.collection('users').doc(s['mobile']).update({'blocked': !isBlocked});
                            _loadAdminLists();
                          }
                        },
                        child: Text(isBlocked ? "Unblock" : "🚫 Block Student"),
                      ),
                      OutlinedButton(
                        onPressed: () async {
                          if (widget.firebaseReady) {
                            await FirebaseFirestore.instance.collection('users').doc(s['mobile']).update({'deviceId': ''});
                            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Device Lock Reset हो गया!")));
                          }
                        },
                        child: const Text("📱 Reset Device"),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  void _grantFreeBatchDialog(Map<String, dynamic> student) {
    if (pkgs.isEmpty) return;
    String selectedPkgId = pkgs.first['id'];
    final daysCtrl = TextEditingController(text: "180");

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text("Free Access दें: ${student['name']}"),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                value: selectedPkgId,
                isExpanded: true,
                items: pkgs.map((p) => DropdownMenuItem<String>(value: p['id'], child: Text(p['title'], overflow: TextOverflow.ellipsis))).toList(),
                onChanged: (v) => setS(() => selectedPkgId = v!),
                decoration: const InputDecoration(labelText: "बैच / टेस्ट सीरीज़ चुनें"),
              ),
              const SizedBox(height: 10),
              TextField(controller: daysCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: "कितने दिन की वैधता देनी है?")),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Cancel")),
            ElevatedButton(
              onPressed: () async {
                final days = int.tryParse(daysCtrl.text.trim()) ?? 180;
                final expiry = DateTime.now().add(Duration(days: days)).toIso8601String();
                if (widget.firebaseReady) {
                  await FirebaseFirestore.instance.collection('users').doc(student['mobile']).set({
                    'enrolled': {
                      selectedPkgId: {'expiryDate': expiry, 'grantedBy': 'ADMIN_FREE'}
                    }
                  }, SetOptions(merge: true));
                  _loadAdminLists();
                }
                if (!mounted) return;
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("$days दिनों का Free Access दे दिया गया!")));
              },
              child: const Text("Grant Access"),
            ),
          ],
        ),
      ),
    );
  }

  // TAB 3: PENDING & APPROVED ORDERS
  Widget _buildOrdersAdmin() {
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        const Text("छात्रों के पेमेंट व ऑर्डर रिक्वेस्ट", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        const SizedBox(height: 10),
        if (orders.isEmpty) const Text("कोई ऑर्डर रिक्वेस्ट नहीं है।"),
        ...orders.map((o) => Card(
              child: ListTile(
                title: Text("${o['studentName']} (${o['mobile']}) - ₹${o['amount']}"),
                subtitle: Text("${o['pkgTitle']}\nUTR: ${o['utr']} | Status: ${o['status']}"),
                isThreeLine: true,
                trailing: o['status'] == 'PENDING'
                    ? ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white),
                        onPressed: () async {
                          final days = o['validityDays'] ?? 180;
                          final expiry = DateTime.now().add(Duration(days: days)).toIso8601String();
                          await FirebaseFirestore.instance.collection('users').doc(o['mobile']).set({
                            'enrolled': {
                              o['pkgId']: {'expiryDate': expiry, 'utr': o['utr']}
                            }
                          }, SetOptions(merge: true));
                          await FirebaseFirestore.instance.collection('orders').doc(o['docId']).update({'status': 'APPROVED'});
                          _loadAdminLists();
                        },
                        child: const Text("Approve"),
                      )
                    : const Icon(Icons.check_circle, color: Colors.green),
              ),
            )),
      ],
    );
  }

  // TAB 4: BANNERS, PUSH NOTIFICATION & ROJPAY SETTINGS
  Widget _buildNotifySettingsAdmin() {
    final banner1Ctrl = TextEditingController();
    final rojpayCtrl = TextEditingController();
    final waCtrl = TextEditingController();

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        const Text("📢 होम स्क्रीन बैनर व नोटिफिकेशन अपडेट करें", style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        TextField(controller: banner1Ctrl, decoration: const InputDecoration(labelText: "नया बैनर / अलर्ट संदेश लिखें", border: OutlineInputBorder())),
        const SizedBox(height: 8),
        ElevatedButton(
          onPressed: () async {
            if (banner1Ctrl.text.trim().isEmpty) return;
            if (widget.firebaseReady) {
              await FirebaseFirestore.instance.collection('settings').doc('app').set({
                'banners': FieldValue.arrayUnion([banner1Ctrl.text.trim()])
              }, SetOptions(merge: true));
            }
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("नया बैनर लाइव हो गया!")));
          },
          child: const Text("Publish Banner & Alert"),
        ),
        const Divider(height: 28),
        const Text("💳 RojPay लिंक व WhatsApp नंबर सेटिंग", style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        TextField(controller: rojpayCtrl, decoration: const InputDecoration(labelText: "आपका RojPay Payment Link", border: OutlineInputBorder())),
        const SizedBox(height: 8),
        TextField(controller: waCtrl, decoration: const InputDecoration(labelText: "WhatsApp Help Number (91xxxxxxxxxx)", border: OutlineInputBorder())),
        const SizedBox(height: 8),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFD32F2F), foregroundColor: Colors.white),
          onPressed: () async {
            final prefs = await SharedPreferences.getInstance();
            if (rojpayCtrl.text.trim().isNotEmpty) {
              await prefs.setString('rojpay_link', rojpayCtrl.text.trim());
            }
            if (waCtrl.text.trim().isNotEmpty) {
              await prefs.setString('whatsapp_help', waCtrl.text.trim());
            }
            if (widget.firebaseReady) {
              await FirebaseFirestore.instance.collection('settings').doc('app').set({
                if (rojpayCtrl.text.trim().isNotEmpty) 'rojpayLink': rojpayCtrl.text.trim(),
                if (waCtrl.text.trim().isNotEmpty) 'whatsappHelp': waCtrl.text.trim(),
              }, SetOptions(merge: true));
            }
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("RojPay व WhatsApp सेटिंग सेव हो गई!")));
          },
          child: const Text("Save RojPay & Contact Settings"),
        ),
      ],
    );
  }
}
