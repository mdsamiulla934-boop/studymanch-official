import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:http/http.dart' as http;

// ================= PERMANENT ADMIN & BRAND CONFIG =================
const String ADMIN_MOBILE = "7050964146";
const String ADMIN_PASS = "Mdsamiulla@932";
const String ADMIN_PIN = "MD3613";
const String YOUTUBE_CHANNEL_URL =
    "https://youtube.com/channel/UCH5h8ark4Ue6FTEf6Ou-iRw?si=HeyLTPcj8X757t5z";
const String TELEGRAM_CHANNEL_URL = "https://t.me/studyManchofficial";

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  runApp(const StudyManchApp());
}

class StudyManchApp extends StatelessWidget {
  const StudyManchApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Studyमंच',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF0A2540),
        scaffoldBackgroundColor: const Color(0xFFF4F6FA),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF0A2540),
          foregroundColor: Colors.white,
          elevation: 2,
        ),
      ),
      home: const SplashGate(),
    );
  }
}

// ================= DEVICE ID HELPER =================
Future<String> getUniqueDeviceId() async {
  final deviceInfo = DeviceInfoPlugin();
  try {
    if (Platform.isAndroid) {
      final info = await deviceInfo.androidInfo;
      return "${info.brand}_${info.model}_${info.id}";
    }
  } catch (_) {}
  return "ANDROID_DEVICE_DEFAULT";
}

// ================= SPLASH & SESSION CHECK =================
class SplashGate extends StatefulWidget {
  const SplashGate({super.key});

  @override
  State<SplashGate> createState() => _SplashGateState();
}

class _SplashGateState extends State<SplashGate> {
  @override
  void initState() {
    super.initState();
    _checkLogin();
  }

  Future<void> _checkLogin() async {
    await Future.delayed(const Duration(milliseconds: 900));
    final prefs = await SharedPreferences.getInstance();
    final mobile = prefs.getString('logged_mobile');
    final name = prefs.getString('logged_name');
    final isAdmin = prefs.getBool('is_admin') ?? false;

    if (!mounted) return;
    if (mobile != null && mobile.isNotEmpty) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => HomeDashboard(
            userMobile: mobile,
            userName: name ?? "छात्र",
            isAdmin: isAdmin,
          ),
        ),
      );
    } else {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const LoginScreen()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A2540),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: Image.asset('assets/logo.png', width: 120, height: 120),
            ),
            const SizedBox(height: 18),
            const Text(
              "Studyमंच",
              style: TextStyle(
                color: Colors.amber,
                fontSize: 30,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              "BPSC TRE • Bihar SCERT • Premium Test & E-Book Portal",
              style: TextStyle(color: Colors.white70, fontSize: 12),
            ),
            const SizedBox(height: 24),
            const CircularProgressIndicator(color: Colors.amber),
          ],
        ),
      ),
    );
  }
}

// ================= LOGIN SCREEN =================
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _mobileCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _loading = false;
  bool _obscure = true;

  Future<void> _login() async {
    final mobile = _mobileCtrl.text.trim();
    final pass = _passCtrl.text.trim();

    if (mobile.length != 10 || pass.isEmpty) {
      _msg("कृपया 10 अंकों का मोबाइल नंबर और पासवर्ड डालें");
      return;
    }

    setState(() => _loading = true);
    try {
      if (mobile == ADMIN_MOBILE && pass == ADMIN_PASS) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('logged_mobile', mobile);
        await prefs.setString('logged_name', "Md Sami (Admin)");
        await prefs.setBool('is_admin', true);
        if (!mounted) return;
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => HomeDashboard(
              userMobile: mobile,
              userName: "Md Sami (Admin)",
              isAdmin: true,
            ),
          ),
        );
        return;
      }

      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(mobile)
          .get();

      if (!doc.exists) {
        _msg("यह नंबर रजिस्टर नहीं है। नीचे 'नया खाता बनाएं' पर टैप करें।");
        return;
      }

      final data = doc.data()!;
      if (data['password'] != pass) {
        _msg("गलत पासवर्ड! कृपया सही पासवर्ड डालें।");
        return;
      }

      final currentDevice = await getUniqueDeviceId();
      final savedDevice = (data['deviceId'] ?? '').toString();
      if (savedDevice.isNotEmpty && savedDevice != currentDevice) {
        _msg(
            "सुरक्षा लॉक: यह अकाउंट दूसरे फोन में लॉगिन है। फोन बदलने पर Admin से संपर्क करें।");
        return;
      }

      if (savedDevice.isEmpty) {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(mobile)
            .update({'deviceId': currentDevice});
      }

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('logged_mobile', mobile);
      await prefs.setString('logged_name', data['name'] ?? 'छात्र');
      await prefs.setBool('is_admin', false);

      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => HomeDashboard(
            userMobile: mobile,
            userName: data['name'] ?? 'छात्र',
            isAdmin: false,
          ),
        ),
      );
    } catch (e) {
      _msg("लॉगिन त्रुटि: इंटरनेट जांचें ($e)");
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _msg(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A2540),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(22),
            child: Card(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20)),
              elevation: 8,
              child: Padding(
                padding: const EdgeInsets.all(22),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: Image.asset('assets/logo.png',
                          width: 85, height: 85),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      "Studyमंच में स्वागत है",
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0A2540),
                      ),
                    ),
                    const Text(
                      "लॉगिन करें और अपनी तैयारी शुरू करें",
                      style: TextStyle(color: Colors.grey, fontSize: 13),
                    ),
                    const SizedBox(height: 20),
                    TextField(
                      controller: _mobileCtrl,
                      keyboardType: TextInputType.phone,
                      maxLength: 10,
                      decoration: const InputDecoration(
                        labelText: "10 अंकों का मोबाइल नंबर",
                        prefixIcon: Icon(Icons.phone_android),
                        border: OutlineInputBorder(),
                        counterText: "",
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _passCtrl,
                      obscureText: _obscure,
                      decoration: InputDecoration(
                        labelText: "पासवर्ड",
                        prefixIcon: const Icon(Icons.lock),
                        border: const OutlineInputBorder(),
                        suffixIcon: IconButton(
                          icon: Icon(_obscure
                              ? Icons.visibility_off
                              : Icons.visibility),
                          onPressed: () =>
                              setState(() => _obscure = !_obscure),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0A2540),
                          foregroundColor: Colors.amber,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: _loading ? null : _login,
                        child: _loading
                            ? const CircularProgressIndicator(
                                color: Colors.amber)
                            : const Text("लॉगिन करें",
                                style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold)),
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextButton.icon(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const RegisterScreen()),
                        );
                      },
                      icon: const Icon(Icons.person_add,
                          color: Color(0xFF0A2540)),
                      label: const Text(
                        "नया छात्र? यहाँ नया खाता बनाएं (Register)",
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0A2540),
                        ),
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
}

// ================= STUDENT REGISTRATION SCREEN =================
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _nameCtrl = TextEditingController();
  final _mobileCtrl = TextEditingController();
  final _districtCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  String _examGoal = "BPSC TRE-4.0";
  bool _saving = false;

  Future<void> _register() async {
    final name = _nameCtrl.text.trim();
    final mobile = _mobileCtrl.text.trim();
    final district = _districtCtrl.text.trim();
    final pass = _passCtrl.text.trim();

    if (name.isEmpty || mobile.length != 10 || pass.length < 4) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content:
                Text("कृपया नाम, 10 अंकों का मोबाइल नंबर और पासवर्ड भरें")),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final docRef =
          FirebaseFirestore.instance.collection('users').doc(mobile);
      final existing = await docRef.get();
      if (existing.exists) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text("यह नंबर पहले से रजिस्टर है। कृपया लॉगिन करें।")),
        );
        return;
      }

      final deviceId = await getUniqueDeviceId();
      await docRef.set({
        'name': name,
        'mobile': mobile,
        'district': district.isEmpty ? 'बिहार' : district,
        'examGoal': _examGoal,
        'password': pass,
        'deviceId': deviceId,
        'isPaid': false,
        'createdAt': FieldValue.serverTimestamp(),
      });

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('logged_mobile', mobile);
      await prefs.setString('logged_name', name);
      await prefs.setBool('is_admin', false);

      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (_) => HomeDashboard(
            userMobile: mobile,
            userName: name,
            isAdmin: false,
          ),
        ),
        (_) => false,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text("रजिस्ट्रेशन त्रुटि: $e")));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("नया छात्र रजिस्ट्रेशन")),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Card(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              children: [
                TextField(
                  controller: _nameCtrl,
                  decoration: const InputDecoration(
                    labelText: "छात्र का पूरा नाम *",
                    prefixIcon: Icon(Icons.person),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _mobileCtrl,
                  keyboardType: TextInputType.phone,
                  maxLength: 10,
                  decoration: const InputDecoration(
                    labelText: "10 अंकों का मोबाइल नंबर *",
                    prefixIcon: Icon(Icons.phone),
                    border: OutlineInputBorder(),
                    counterText: "",
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _districtCtrl,
                  decoration: const InputDecoration(
                    labelText: "ज़िला / शहर",
                    prefixIcon: Icon(Icons.location_on),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  value: _examGoal,
                  decoration: const InputDecoration(
                    labelText: "तैयारी का लक्ष्य",
                    prefixIcon: Icon(Icons.school),
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(
                        value: "BPSC TRE-4.0", child: Text("BPSC TRE-4.0")),
                    DropdownMenuItem(
                        value: "Bihar SCERT / BTBC",
                        child: Text("Bihar SCERT / BTBC")),
                    DropdownMenuItem(
                        value: "Bihar Police / SSC",
                        child: Text("Bihar Police / SSC")),
                    DropdownMenuItem(
                        value: "Other Competitive Exam",
                        child: Text("Other Competitive Exam")),
                  ],
                  onChanged: (v) => setState(() => _examGoal = v!),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _passCtrl,
                  decoration: const InputDecoration(
                    labelText: "नया पासवर्ड बनाएं *",
                    prefixIcon: Icon(Icons.lock_outline),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0A2540),
                      foregroundColor: Colors.amber,
                    ),
                    onPressed: _saving ? null : _register,
                    child: _saving
                        ? const CircularProgressIndicator(color: Colors.amber)
                        : const Text("रजिस्टर करें और आगे बढ़ें",
                            style: TextStyle(
                                fontSize: 16, fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ================= MAIN DASHBOARD =================
class HomeDashboard extends StatefulWidget {
  final String userMobile;
  final String userName;
  final bool isAdmin;

  const HomeDashboard({
    super.key,
    required this.userMobile,
    required this.userName,
    required this.isAdmin,
  });

  @override
  State<HomeDashboard> createState() => _HomeDashboardState();
}

class _HomeDashboardState extends State<HomeDashboard> {
  int _tabIndex = 0;

  void _openSecretAdminGate() {
    if (widget.isAdmin) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const AdminControlPanel()),
      );
      return;
    }
    final pinCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text("Admin Security PIN"),
        content: TextField(
          controller: pinCtrl,
          obscureText: true,
          decoration: const InputDecoration(
            labelText: "गुप्त PIN दर्ज करें",
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("रद्द करें")),
          ElevatedButton(
            onPressed: () {
              if (pinCtrl.text.trim() == ADMIN_PIN) {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => const AdminControlPanel()),
                );
              } else {
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text("गलत PIN!")),
                );
              }
            },
            child: const Text("खोलें"),
          ),
        ],
      ),
    );
  }

  Future<void> _logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final tabs = [
      HomeTab(
        userName: widget.userName,
        userMobile: widget.userMobile,
        isAdmin: widget.isAdmin,
        onNavigateTab: (i) => setState(() => _tabIndex = i),
      ),
      TestFoldersTab(userMobile: widget.userMobile, isAdmin: widget.isAdmin),
      EBooksTab(userMobile: widget.userMobile, isAdmin: widget.isAdmin),
      const VideosTab(),
      const OfflineVaultTab(),
    ];

    return Scaffold(
      appBar: AppBar(
        title: GestureDetector(
          onLongPress: _openSecretAdminGate,
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.asset('assets/logo.png', width: 32, height: 32),
              ),
              const SizedBox(width: 10),
              const Text(
                "Studyमंच",
                style: TextStyle(
                  color: Colors.amber,
                  fontWeight: FontWeight.bold,
                  fontSize: 20,
                ),
              ),
            ],
          ),
        ),
        actions: [
          if (widget.isAdmin)
            IconButton(
              tooltip: "Admin Control Panel",
              icon: const Icon(Icons.admin_panel_settings, color: Colors.amber),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => const AdminControlPanel()),
                );
              },
            ),
          IconButton(
            tooltip: "Logout",
            icon: const Icon(Icons.logout),
            onPressed: _logout,
          ),
        ],
      ),
      body: tabs[_tabIndex],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (i) => setState(() => _tabIndex = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home), label: "Home"),
          NavigationDestination(icon: Icon(Icons.quiz), label: "Tests"),
          NavigationDestination(icon: Icon(Icons.menu_book), label: "E-Books"),
          NavigationDestination(
              icon: Icon(Icons.play_circle_fill), label: "Videos"),
          NavigationDestination(
              icon: Icon(Icons.offline_pin), label: "Offline"),
        ],
      ),
    );
  }
}

// ================= TAB 1: HOME =================
class HomeTab extends StatelessWidget {
  final String userName;
  final String userMobile;
  final bool isAdmin;
  final Function(int) onNavigateTab;

  const HomeTab({
    super.key,
    required this.userName,
    required this.userMobile,
    required this.isAdmin,
    required this.onNavigateTab,
  });

  Future<void> _openUrl(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection('settings')
          .doc('app_config')
          .snapshots(),
      builder: (context, snap) {
        final cfg = snap.data?.data() as Map<String, dynamic>? ?? {};
        final notice = cfg['notice'] ??
            "Studyमंच में आपका स्वागत है! BPSC TRE-4.0 लाइव टेस्ट और E-Books उपलब्ध हैं।";
        final helpline = cfg['helpline'] ?? ADMIN_MOBILE;
        final upiId = cfg['upiId'] ?? "7050964146@ybl";

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.amber.shade100,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.amber.shade700),
              ),
              child: Row(
                children: [
                  const Icon(Icons.campaign, color: Color(0xFF0A2540)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      notice,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF0A2540),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF0A2540), Color(0xFF163E6C)],
                ),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "नमस्ते, $userName 👋",
                    style: const TextStyle(
                      color: Colors.amber,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    "सभी टेस्ट, ई-बुक्स और क्लास नोट्स पूरी सुरक्षा के साथ सीधे ऐप के अंदर उपलब्ध हैं।",
                    style: TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                  if (isAdmin) ...[
                    const SizedBox(height: 12),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.amber,
                        foregroundColor: const Color(0xFF0A2540),
                      ),
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const AdminControlPanel()),
                        );
                      },
                      icon: const Icon(Icons.settings),
                      label: const Text("Admin Control Panel खोलें",
                          style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ]
                ],
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              "त्वरित अध्ययन केंद्र",
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.35,
              children: [
                _FeatureTile(
                  icon: Icons.folder_special,
                  title: "Live & Chapter Tests",
                  subtitle: "HTML व 5-Option सेट",
                  color: Colors.indigo,
                  onTap: () => onNavigateTab(1),
                ),
                _FeatureTile(
                  icon: Icons.menu_book,
                  title: "Premium E-Books",
                  subtitle: "इन-ऐप PDF रीडर",
                  color: Colors.teal,
                  onTap: () => onNavigateTab(2),
                ),
                _FeatureTile(
                  icon: Icons.ondemand_video,
                  title: "Video Classes",
                  subtitle: "YouTube लाइव व रिकॉर्डेड",
                  color: Colors.red.shade700,
                  onTap: () => onNavigateTab(3),
                ),
                _FeatureTile(
                  icon: Icons.download_for_offline,
                  title: "Offline Downloads",
                  subtitle: "बिना इंटरनेट पढ़ें",
                  color: Colors.deepOrange,
                  onTap: () => onNavigateTab(4),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Card(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      "💎 प्रीमियम बैच व सहायता केंद्र",
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                    ),
                    const SizedBox(height: 6),
                    Text("भुगतान UPI ID: $upiId"),
                    Text("सहायता / WhatsApp: $helpline"),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _openUrl(TELEGRAM_CHANNEL_URL),
                            icon: const Icon(Icons.telegram,
                                color: Colors.blue),
                            label: const Text("Telegram"),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _openUrl(YOUTUBE_CHANNEL_URL),
                            icon: const Icon(Icons.play_arrow,
                                color: Colors.red),
                            label: const Text("YouTube"),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _FeatureTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  const _FeatureTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 6,
                offset: const Offset(0, 3))
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 30),
            const SizedBox(height: 8),
            Text(title,
                style:
                    const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
            Text(subtitle,
                style: const TextStyle(color: Colors.grey, fontSize: 11)),
          ],
        ),
      ),
    );
  }
}

// ================= TAB 2: 3-LEVEL TEST FOLDERS + PIN BANNER + HTML & NATIVE TESTS =================
class TestFoldersTab extends StatelessWidget {
  final String userMobile;
  final bool isAdmin;

  const TestFoldersTab({
    super.key,
    required this.userMobile,
    required this.isAdmin,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('main_folders')
          .orderBy('createdAt', descending: false)
          .snapshots(),
      builder: (context, snap) {
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final docs = snap.data!.docs;
        if (docs.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                "अभी कोई टेस्ट फोल्डर नहीं बना है।\nAdmin Panel से 'Live Test' आदि मुख्य फोल्डर बनाएं।",
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.all(14),
          itemCount: docs.length,
          itemBuilder: (context, i) {
            final data = docs[i].data() as Map<String, dynamic>;
            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
              child: ListTile(
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFF0A2540),
                  child: Icon(Icons.folder, color: Colors.amber),
                ),
                title: Text(
                  data['name'] ?? 'Test Folder',
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 16),
                ),
                subtitle: Text(data['subtitle'] ?? 'विषय-वार टेस्ट फोल्डर खोलें'),
                trailing: const Icon(Icons.arrow_forward_ios, size: 18),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => SubjectFoldersScreen(
                        mainFolderId: docs[i].id,
                        mainFolderName: data['name'] ?? 'Folder',
                        isAdmin: isAdmin,
                      ),
                    ),
                  );
                },
              ),
            );
          },
        );
      },
    );
  }
}

class SubjectFoldersScreen extends StatelessWidget {
  final String mainFolderId;
  final String mainFolderName;
  final bool isAdmin;

  const SubjectFoldersScreen({
    super.key,
    required this.mainFolderId,
    required this.mainFolderName,
    required this.isAdmin,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(mainFolderName)),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('subject_folders')
            .where('mainFolderId', isEqualTo: mainFolderId)
            .snapshots(),
        builder: (context, snap) {
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final docs = snap.data!.docs;
          if (docs.isEmpty) {
            return const Center(
              child: Text("इस फोल्डर में अभी कोई विषय (Subject) नहीं जोड़ा गया है।"),
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.all(14),
            itemCount: docs.length,
            itemBuilder: (context, i) {
              final data = docs[i].data() as Map<String, dynamic>;
              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
                child: ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: Colors.teal,
                    child: Icon(Icons.topic, color: Colors.white),
                  ),
                  title: Text(
                    data['name'] ?? 'Subject',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(
                    (data['pinBanner'] ?? '').toString().isNotEmpty
                        ? "📌 Entry PIN उपलब्ध है"
                        : "चैप्टर टेस्ट देखें",
                  ),
                  trailing: const Icon(Icons.arrow_forward_ios, size: 18),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ChapterTestsScreen(
                          subjectFolderId: docs[i].id,
                          subjectName: data['name'] ?? 'Subject',
                          pinBanner: (data['pinBanner'] ?? '').toString(),
                        ),
                      ),
                    );
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class ChapterTestsScreen extends StatelessWidget {
  final String subjectFolderId;
  final String subjectName;
  final String pinBanner;

  const ChapterTestsScreen({
    super.key,
    required this.subjectFolderId,
    required this.subjectName,
    required this.pinBanner,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(subjectName)),
      body: Column(
        children: [
          if (pinBanner.trim().isNotEmpty)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(14, 14, 14, 4),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF0A2540), Color(0xFF1B4965)],
                ),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.amber, width: 1.5),
              ),
              child: Row(
                children: [
                  const Icon(Icons.vpn_key, color: Colors.amber, size: 26),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SelectableText(
                      pinBanner,
                      style: const TextStyle(
                        color: Colors.amber,
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('chapter_tests')
                  .where('subjectFolderId', isEqualTo: subjectFolderId)
                  .snapshots(),
              builder: (context, snap) {
                if (!snap.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final docs = snap.data!.docs;
                if (docs.isEmpty) {
                  return const Center(
                    child: Text("इस विषय में अभी कोई टेस्ट अपलोड नहीं किया गया है।"),
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.all(14),
                  itemCount: docs.length,
                  itemBuilder: (context, i) {
                    final data = docs[i].data() as Map<String, dynamic>;
                    final type = data['type'] ?? 'html';
                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: type == 'html'
                              ? Colors.deepPurple
                              : Colors.orange.shade800,
                          child: Icon(
                            type == 'html' ? Icons.html : Icons.quiz,
                            color: Colors.white,
                          ),
                        ),
                        title: Text(
                          data['title'] ?? 'Chapter Test',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Text(
                          type == 'html'
                              ? "इन-ऐप इंटरैक्टिव टेस्ट • टैप करें"
                              : "नेगेटिव मार्किंग प्रैक्टिस सेट (${data['durationMinutes'] ?? 30} मिनट)",
                        ),
                        trailing: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF0A2540),
                            foregroundColor: Colors.amber,
                          ),
                          onPressed: () {
                            if (type == 'html') {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => InAppHtmlTestScreen(
                                    testId: docs[i].id,
                                    title: data['title'] ?? 'Test',
                                    inlineHtml: data['htmlContent'],
                                  ),
                                ),
                              );
                            } else {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => NativePracticeTestScreen(
                                    title: data['title'] ?? 'Practice Test',
                                    durationMinutes:
                                        (data['durationMinutes'] ?? 30) as int,
                                    positiveMark:
                                        (data['positiveMark'] ?? 1.0).toDouble(),
                                    negativeMark:
                                        (data['negativeMark'] ?? 0.25)
                                            .toDouble(),
                                    questionsJson:
                                        (data['questionsJson'] ?? '[]')
                                            .toString(),
                                  ),
                                ),
                              );
                            }
                          },
                          child: const Text("Start"),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// ================= IN-APP HTML TEST RUNNER =================
class InAppHtmlTestScreen extends StatefulWidget {
  final String testId;
  final String title;
  final String? inlineHtml;

  const InAppHtmlTestScreen({
    super.key,
    required this.testId,
    required this.title,
    this.inlineHtml,
  });

  @override
  State<InAppHtmlTestScreen> createState() => _InAppHtmlTestScreenState();
}

class _InAppHtmlTestScreenState extends State<InAppHtmlTestScreen> {
  WebViewController? _controller;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadHtmlTest();
  }

  Future<void> _loadHtmlTest() async {
    try {
      String htmlString = widget.inlineHtml ?? '';
      if (htmlString.isEmpty) {
        final chunkSnap = await FirebaseFirestore.instance
            .collection('chapter_tests')
            .doc(widget.testId)
            .collection('chunks')
            .orderBy('index')
            .get();
        final buffer = StringBuffer();
        for (final doc in chunkSnap.docs) {
          buffer.write(doc.data()['data'] ?? '');
        }
        htmlString = buffer.toString();
      }

      if (htmlString.isEmpty) {
        setState(() {
          _error = "टेस्ट फ़ाइल खाली है।";
          _loading = false;
        });
        return;
      }

      final ctrl = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setBackgroundColor(Colors.white)
        ..loadHtmlString(htmlString);

      if (!mounted) return;
      setState(() {
        _controller = ctrl;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = "टेस्ट लोड करने में त्रुटि: $e";
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text(_error!))
              : WebViewWidget(controller: _controller!),
    );
  }
}

// ================= NATIVE BPSC TRE-4 PRACTICE TEST ENGINE =================
class NativePracticeTestScreen extends StatefulWidget {
  final String title;
  final int durationMinutes;
  final double positiveMark;
  final double negativeMark;
  final String questionsJson;

  const NativePracticeTestScreen({
    super.key,
    required this.title,
    required this.durationMinutes,
    required this.positiveMark,
    required this.negativeMark,
    required this.questionsJson,
  });

  @override
  State<NativePracticeTestScreen> createState() =>
      _NativePracticeTestScreenState();
}

class _NativePracticeTestScreenState extends State<NativePracticeTestScreen> {
  late List<dynamic> _questions;
  final Map<int, int> _selectedAnswers = {};
  int _currentIndex = 0;
  late int _remainingSeconds;
  Timer? _timer;
  bool _submitted = false;

  @override
  void initState() {
    super.initState();
    try {
      _questions = jsonDecode(widget.questionsJson) as List<dynamic>;
    } catch (_) {
      _questions = [];
    }
    _remainingSeconds = widget.durationMinutes * 60;
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_remainingSeconds <= 0) {
        t.cancel();
        _submitTest();
      } else {
        setState(() => _remainingSeconds--);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _submitTest() {
    _timer?.cancel();
    setState(() => _submitted = true);
  }

  String _formatTime(int sec) {
    final m = (sec ~/ 60).toString().padLeft(2, '0');
    final s = (sec % 60).toString().padLeft(2, '0');
    return "$m:$s";
  }

  @override
  Widget build(BuildContext context) {
    if (_questions.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.title)),
        body: const Center(child: Text("इस सेट में कोई प्रश्न नहीं मिला।")),
      );
    }

    if (_submitted) {
      int correct = 0;
      int wrong = 0;
      int skipped = 0;
      for (int i = 0; i < _questions.length; i++) {
        final ans = _selectedAnswers[i];
        final right = (_questions[i]['answer'] ?? 0) as int;
        if (ans == null || ans == 4) {
          skipped++;
        } else if (ans == right) {
          correct++;
        } else {
          wrong++;
        }
      }
      final score =
          (correct * widget.positiveMark) - (wrong * widget.negativeMark);

      return Scaffold(
        appBar: AppBar(title: const Text("टेस्ट परिणाम व व्याख्या")),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              color: const Color(0xFF0A2540),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  children: [
                    const Text("आपका कुल स्कोर",
                        style: TextStyle(color: Colors.white70)),
                    Text(
                      "${score.toStringAsFixed(2)} / ${(_questions.length * widget.positiveMark).toStringAsFixed(2)}",
                      style: const TextStyle(
                        color: Colors.amber,
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        Text("✅ सही: $correct",
                            style: const TextStyle(color: Colors.greenAccent)),
                        Text("❌ गलत: $wrong",
                            style: const TextStyle(color: Colors.redAccent)),
                        Text("⏭ छोड़े: $skipped",
                            style: const TextStyle(color: Colors.white70)),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text("सभी प्रश्नों की विस्तृत व्याख्या:",
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            ...List.generate(_questions.length, (i) {
              final q = _questions[i];
              final opts = List<String>.from(q['options'] ?? []);
              final right = (q['answer'] ?? 0) as int;
              final userAns = _selectedAnswers[i];
              final isRight = userAns == right;

              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text("प्र. ${i + 1}: ${q['q']}",
                          style: const TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      ...List.generate(opts.length, (oi) {
                        Color bg = Colors.transparent;
                        if (oi == right) bg = Colors.green.shade100;
                        if (oi == userAns && !isRight) {
                          bg = Colors.red.shade100;
                        }
                        return Container(
                          width: double.infinity,
                          margin: const EdgeInsets.only(bottom: 4),
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: bg,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(opts[oi]),
                        );
                      }),
                      if ((q['explanation'] ?? '').toString().isNotEmpty) ...[
                        const Divider(),
                        Text(
                          "💡 व्याख्या: ${q['explanation']}",
                          style: const TextStyle(
                              color: Color(0xFF0A2540),
                              fontWeight: FontWeight.w500),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            }),
          ],
        ),
      );
    }

    final q = _questions[_currentIndex];
    final options = List<String>.from(q['options'] ?? []);
    if (options.length == 4) {
      options.add("(E) प्रयास नहीं किया");
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          Center(
            child: Container(
              margin: const EdgeInsets.only(right: 14),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.amber,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                "⏱ ${_formatTime(_remainingSeconds)}",
                style: const TextStyle(
                    color: Color(0xFF0A2540), fontWeight: FontWeight.bold),
              ),
            ),
          )
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "प्रश्न ${_currentIndex + 1} / ${_questions.length}  (सही: +${widget.positiveMark}, गलत: -${widget.negativeMark})",
              style: const TextStyle(
                  color: Colors.grey, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  q['q'] ?? '',
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: ListView.builder(
                itemCount: options.length,
                itemBuilder: (context, oi) {
                  final selected = _selectedAnswers[_currentIndex] == oi;
                  return Card(
                    color:
                        selected ? const Color(0xFF0A2540) : Colors.white,
                    child: ListTile(
                      title: Text(
                        options[oi],
                        style: TextStyle(
                          color: selected ? Colors.amber : Colors.black87,
                          fontWeight:
                              selected ? FontWeight.bold : FontWeight.normal,
                        ),
                      ),
                      onTap: () {
                        setState(() {
                          _selectedAnswers[_currentIndex] = oi;
                        });
                      },
                    ),
                  );
                },
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                if (_currentIndex > 0)
                  OutlinedButton(
                    onPressed: () => setState(() => _currentIndex--),
                    child: const Text("पिछला"),
                  )
                else
                  const SizedBox(width: 80),
                if (_currentIndex < _questions.length - 1)
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0A2540),
                      foregroundColor: Colors.amber,
                    ),
                    onPressed: () => setState(() => _currentIndex++),
                    child: const Text("Save & Next"),
                  )
                else
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green.shade700,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: _submitTest,
                    child: const Text("Final Submit करें"),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ================= TAB 3: GS ONLINE STYLE E-BOOKS + OFFLINE SANDBOX DOWNLOAD =================
class EBooksTab extends StatefulWidget {
  final String userMobile;
  final bool isAdmin;

  const EBooksTab({
    super.key,
    required this.userMobile,
    required this.isAdmin,
  });

  @override
  State<EBooksTab> createState() => _EBooksTabState();
}

class _EBooksTabState extends State<EBooksTab> {
  final Set<String> _downloadingIds = {};

  Future<Directory> _getVaultDir() async {
    final appDir = await getApplicationDocumentsDirectory();
    final vault = Directory('${appDir.path}/studymanch_vault');
    if (!await vault.exists()) {
      await vault.create(recursive: true);
    }
    return vault;
  }

  Future<bool> _isDownloaded(String ebookId) async {
    final vault = await _getVaultDir();
    return File('${vault.path}/$ebookId.pdf').exists();
  }

  Future<void> _downloadAndOpen(
      String ebookId, String title, String? pdfUrl) async {
    setState(() => _downloadingIds.add(ebookId));
    try {
      final vault = await _getVaultDir();
      final outFile = File('${vault.path}/$ebookId.pdf');

      if (!await outFile.exists()) {
        if (pdfUrl != null && pdfUrl.trim().isNotEmpty) {
          String fetchUrl = pdfUrl.trim();
          final driveMatch =
              RegExp(r'/d/([a-zA-Z0-9_-]+)').firstMatch(fetchUrl);
          if (driveMatch != null) {
            fetchUrl =
                "https://drive.google.com/uc?export=download&id=${driveMatch.group(1)}";
          }
          final res = await http.get(Uri.parse(fetchUrl));
          await outFile.writeAsBytes(res.bodyBytes);
        } else {
          final chunkSnap = await FirebaseFirestore.instance
              .collection('ebooks')
              .doc(ebookId)
              .collection('chunks')
              .orderBy('index')
              .get();
          final buffer = StringBuffer();
          for (final d in chunkSnap.docs) {
            buffer.write(d.data()['data'] ?? '');
          }
          final bytes = base64Decode(buffer.toString());
          await outFile.writeAsBytes(bytes);
        }

        final prefs = await SharedPreferences.getInstance();
        final list = prefs.getStringList('offline_ebooks') ?? [];
        final entry = jsonEncode({
          'id': ebookId,
          'title': title,
          'path': outFile.path,
        });
        if (!list.any((e) => e.contains(ebookId))) {
          list.add(entry);
          await prefs.setStringList('offline_ebooks', list);
        }
      }

      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => InAppPdfReaderScreen(
            title: title,
            localPdfPath: outFile.path,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text("PDF लोड त्रुटि: $e")));
    } finally {
      if (mounted) setState(() => _downloadingIds.remove(ebookId));
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('ebooks')
          .orderBy('createdAt', descending: true)
          .snapshots(),
      builder: (context, snap) {
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final docs = snap.data!.docs;
        if (docs.isEmpty) {
          return const Center(
            child: Text("अभी कोई E-Book अपलोड नहीं है। Admin Panel से PDF जोड़ें।"),
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.all(14),
          itemCount: docs.length,
          itemBuilder: (context, i) {
            final data = docs[i].data() as Map<String, dynamic>;
            final id = docs[i].id;
            final title = data['title'] ?? 'E-Book';
            final subject = data['subject'] ?? 'General';
            final price = (data['price'] ?? 0) as int;
            final isBusy = _downloadingIds.contains(id);

            return FutureBuilder<bool>(
              future: _isDownloaded(id),
              builder: (context, dlSnap) {
                final downloaded = dlSnap.data ?? false;
                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                  child: ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: Colors.redAccent,
                      child: Icon(Icons.picture_as_pdf, color: Colors.white),
                    ),
                    title: Text(title,
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(
                        "$subject • ${price == 0 ? 'FREE' : '₹$price'} • ${downloaded ? '✅ Offline Saved' : 'In-App Secure PDF'}"),
                    trailing: isBusy
                        ? const SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: downloaded
                                  ? Colors.green.shade700
                                  : const Color(0xFF0A2540),
                              foregroundColor: Colors.white,
                            ),
                            onPressed: () =>
                                _downloadAndOpen(id, title, data['pdfUrl']),
                            icon: Icon(
                                downloaded
                                    ? Icons.chrome_reader_mode
                                    : Icons.download,
                                size: 18),
                            label: Text(downloaded ? "Read" : "Offline"),
                          ),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }
}

// ================= IN-APP SECURE PDF VIEWER =================
class InAppPdfReaderScreen extends StatelessWidget {
  final String title;
  final String localPdfPath;

  const InAppPdfReaderScreen({
    super.key,
    required this.title,
    required this.localPdfPath,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SfPdfViewer.file(
        File(localPdfPath),
        canShowScrollHead: true,
        canShowScrollStatus: true,
      ),
    );
  }
}

// ================= TAB 4: IN-APP YOUTUBE VIDEO CLASSES =================
class VideosTab extends StatelessWidget {
  const VideosTab({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('videos')
          .orderBy('createdAt', descending: true)
          .snapshots(),
      builder: (context, snap) {
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final docs = snap.data!.docs;
        if (docs.isEmpty) {
          return const Center(
            child: Text("अभी कोई वीडियो क्लास नहीं जुड़ी है।"),
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.all(14),
          itemCount: docs.length,
          itemBuilder: (context, i) {
            final data = docs[i].data() as Map<String, dynamic>;
            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
              child: ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Colors.red,
                  child: Icon(Icons.play_arrow, color: Colors.white),
                ),
                title: Text(data['title'] ?? 'Video Class',
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text(data['subject'] ?? 'Live / Recorded Class'),
                trailing: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0A2540),
                    foregroundColor: Colors.amber,
                  ),
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => InAppYoutubePlayerScreen(
                          title: data['title'] ?? 'Class',
                          youtubeUrl: (data['url'] ?? '').toString(),
                        ),
                      ),
                    );
                  },
                  child: const Text("Watch"),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class InAppYoutubePlayerScreen extends StatefulWidget {
  final String title;
  final String youtubeUrl;

  const InAppYoutubePlayerScreen({
    super.key,
    required this.title,
    required this.youtubeUrl,
  });

  @override
  State<InAppYoutubePlayerScreen> createState() =>
      _InAppYoutubePlayerScreenState();
}

class _InAppYoutubePlayerScreenState extends State<InAppYoutubePlayerScreen> {
  late final WebViewController _ctrl;

  String _extractVideoId(String url) {
    final reg = RegExp(
        r'(?:v=|\/|youtu\.be\/|live\/|embed\/)([0-9A-Za-z_-]{11})');
    final match = reg.firstMatch(url);
    return match?.group(1) ?? '';
  }

  @override
  void initState() {
    super.initState();
    final vid = _extractVideoId(widget.youtubeUrl);
    final embedHtml = """
<!DOCTYPE html>
<html>
<head><meta name="viewport" content="width=device-width, initial-scale=1.0"></head>
<body style="margin:0;background:#000;display:flex;align-items:center;justify-content:center;height:100vh;">
<iframe width="100%" height="260" src="https://www.youtube.com/embed/$vid?rel=0&modestbranding=1" frameborder="0" allow="autoplay; encrypted-media" allowfullscreen></iframe>
</body>
</html>
""";
    _ctrl = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.black)
      ..loadHtmlString(embedHtml);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(title: Text(widget.title)),
      body: WebViewWidget(controller: _ctrl),
    );
  }
}

// ================= TAB 5: OFFLINE DOWNLOADS VAULT =================
class OfflineVaultTab extends StatefulWidget {
  const OfflineVaultTab({super.key});

  @override
  State<OfflineVaultTab> createState() => _OfflineVaultTabState();
}

class _OfflineVaultTabState extends State<OfflineVaultTab> {
  List<Map<String, dynamic>> _items = [];

  @override
  void initState() {
    super.initState();
    _loadVault();
  }

  Future<void> _loadVault() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList('offline_ebooks') ?? [];
    final valid = <Map<String, dynamic>>[];
    for (final s in raw) {
      final map = jsonDecode(s) as Map<String, dynamic>;
      if (await File(map['path']).exists()) {
        valid.add(map);
      }
    }
    if (mounted) setState(() => _items = valid);
  }

  Future<void> _deleteOffline(int index) async {
    final item = _items[index];
    final file = File(item['path']);
    if (await file.exists()) await file.delete();
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList('offline_ebooks') ?? [];
    raw.removeWhere((e) => e.contains(item['id']));
    await prefs.setStringList('offline_ebooks', raw);
    _loadVault();
  }

  @override
  Widget build(BuildContext context) {
    if (_items.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            "अभी कोई ऑफ़लाइन PDF डाउनलोड नहीं है।\nE-Books टैब में जाकर 'Offline' बटन दबाएं—फ़ाइल सीधे यहीं सेव होगी।",
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(14),
      itemCount: _items.length,
      itemBuilder: (context, i) {
        final item = _items[i];
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: ListTile(
            leading: const CircleAvatar(
              backgroundColor: Colors.green,
              child: Icon(Icons.offline_pin, color: Colors.white),
            ),
            title: Text(item['title'],
                style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: const Text("ऑफ़लाइन सुरक्षित • बिना इंटरनेट पढ़ें"),
            trailing: IconButton(
              icon: const Icon(Icons.delete_outline, color: Colors.red),
              onPressed: () => _deleteOffline(i),
            ),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => InAppPdfReaderScreen(
                    title: item['title'],
                    localPdfPath: item['path'],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}

// ================= ADMIN CONTROL PANEL =================
class AdminControlPanel extends StatefulWidget {
  const AdminControlPanel({super.key});

  @override
  State<AdminControlPanel> createState() => _AdminControlPanelState();
}

class _AdminControlPanelState extends State<AdminControlPanel>
    with SingleTickerProviderStateMixin {
  late TabController _tabCtrl;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 4, vsync: this);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Admin Control Panel"),
        bottom: TabBar(
          controller: _tabCtrl,
          labelColor: Colors.amber,
          unselectedLabelColor: Colors.white70,
          isScrollable: true,
          tabs: const [
            Tab(text: "1. टेस्ट व फोल्डर"),
            Tab(text: "2. E-Book PDF"),
            Tab(text: "3. Videos & नोटिस"),
            Tab(text: "4. छात्र व डिवाइस"),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabCtrl,
        children: const [
          _AdminTestsManager(),
          _AdminEbookManager(),
          _AdminMediaSettingsManager(),
          _AdminStudentsManager(),
        ],
      ),
    );
  }
}

// ADMIN TAB 1: 3-LEVEL FOLDERS + PIN BANNER + HTML FILE UPLOAD
class _AdminTestsManager extends StatefulWidget {
  const _AdminTestsManager();

  @override
  State<_AdminTestsManager> createState() => _AdminTestsManagerState();
}

class _AdminTestsManagerState extends State<_AdminTestsManager> {
  final _mainFolderCtrl = TextEditingController();
  final _subFolderCtrl = TextEditingController();
  final _pinBannerCtrl = TextEditingController();
  final _testTitleCtrl = TextEditingController();
  String? _selectedMainFolderId;
  String? _selectedSubjectFolderId;
  bool _uploading = false;

  Future<void> _createMainFolder() async {
    if (_mainFolderCtrl.text.trim().isEmpty) return;
    await FirebaseFirestore.instance.collection('main_folders').add({
      'name': _mainFolderCtrl.text.trim(),
      'createdAt': FieldValue.serverTimestamp(),
    });
    _mainFolderCtrl.clear();
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text("मुख्य फोल्डर बन गया!")));
    }
  }

  Future<void> _createSubjectFolder() async {
    if (_selectedMainFolderId == null || _subFolderCtrl.text.trim().isEmpty) {
      return;
    }
    await FirebaseFirestore.instance.collection('subject_folders').add({
      'mainFolderId': _selectedMainFolderId,
      'name': _subFolderCtrl.text.trim(),
      'pinBanner': _pinBannerCtrl.text.trim(),
      'createdAt': FieldValue.serverTimestamp(),
    });
    _subFolderCtrl.clear();
    _pinBannerCtrl.clear();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("विषय फोल्डर व PIN बैनर सेव!")));
    }
  }

  Future<void> _uploadHtmlTestFile() async {
    if (_selectedSubjectFolderId == null ||
        _testTitleCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text("पहले विषय फोल्डर चुनें और टेस्ट का नाम लिखें")),
      );
      return;
    }

    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['html', 'htm'],
    );
    if (result == null || result.files.single.path == null) return;

    setState(() => _uploading = true);
    try {
      final file = File(result.files.single.path!);
      final htmlContent = await file.readAsString();

      final docRef =
          await FirebaseFirestore.instance.collection('chapter_tests').add({
        'subjectFolderId': _selectedSubjectFolderId,
        'title': _testTitleCtrl.text.trim(),
        'type': 'html',
        'htmlContent': htmlContent.length < 700000 ? htmlContent : '',
        'createdAt': FieldValue.serverTimestamp(),
      });

      if (htmlContent.length >= 700000) {
        const chunkSize = 600000;
        int index = 0;
        for (int i = 0; i < htmlContent.length; i += chunkSize) {
          final end = (i + chunkSize < htmlContent.length)
              ? i + chunkSize
              : htmlContent.length;
          await docRef.collection('chunks').add({
            'index': index++,
            'data': htmlContent.substring(i, end),
          });
        }
      }

      _testTitleCtrl.clear();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("✅ HTML टेस्ट सफलतापूर्वक अपलोड हो गया!")),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text("अपलोड त्रुटि: $e")));
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text("चरण 1: मुख्य फोल्डर बनाएं (जैसे: Live Test)",
                    style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                TextField(
                  controller: _mainFolderCtrl,
                  decoration: const InputDecoration(
                    labelText: "मुख्य फोल्डर का नाम",
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                ElevatedButton(
                  onPressed: _createMainFolder,
                  child: const Text("मुख्य फोल्डर सेव करें"),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text("चरण 2: विषय फोल्डर व ऊपर Entry PIN बैनर बनाएं",
                    style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('main_folders')
                      .snapshots(),
                  builder: (context, snap) {
                    final docs = snap.data?.docs ?? [];
                    return DropdownButtonFormField<String>(
                      value: _selectedMainFolderId,
                      hint: const Text("मुख्य फोल्डर चुनें"),
                      items: docs
                          .map((d) => DropdownMenuItem(
                                value: d.id,
                                child: Text(d['name'] ?? ''),
                              ))
                          .toList(),
                      onChanged: (v) =>
                          setState(() => _selectedMainFolderId = v),
                    );
                  },
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _subFolderCtrl,
                  decoration: const InputDecoration(
                    labelText: "विषय का नाम (जैसे: Geography, History)",
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _pinBannerCtrl,
                  decoration: const InputDecoration(
                    labelText: "ऊपर दिखने वाला Entry PIN बैनर (जैसे: Entry PIN: 4589)",
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                ElevatedButton(
                  onPressed: _createSubjectFolder,
                  child: const Text("विषय फोल्डर सेव करें"),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text("चरण 3: विषय के अंदर HTML टेस्ट फ़ाइल अपलोड करें",
                    style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('subject_folders')
                      .snapshots(),
                  builder: (context, snap) {
                    final docs = snap.data?.docs ?? [];
                    return DropdownButtonFormField<String>(
                      value: _selectedSubjectFolderId,
                      hint: const Text("विषय फोल्डर चुनें"),
                      items: docs
                          .map((d) => DropdownMenuItem(
                                value: d.id,
                                child: Text(d['name'] ?? ''),
                              ))
                          .toList(),
                      onChanged: (v) =>
                          setState(() => _selectedSubjectFolderId = v),
                    );
                  },
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _testTitleCtrl,
                  decoration: const InputDecoration(
                    labelText: "चैप्टर / टेस्ट का नाम",
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0A2540),
                      foregroundColor: Colors.amber,
                    ),
                    onPressed: _uploading ? null : _uploadHtmlTestFile,
                    icon: const Icon(Icons.upload_file),
                    label: Text(_uploading
                        ? "अपलोड हो रहा है..."
                        : "फोन से .HTML टेस्ट फ़ाइल चुनें व अपलोड करें"),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// ADMIN TAB 2: DIRECT PDF UPLOAD OR DRIVE URL FOR E-BOOKS
class _AdminEbookManager extends StatefulWidget {
  const _AdminEbookManager();

  @override
  State<_AdminEbookManager> createState() => _AdminEbookManagerState();
}

class _AdminEbookManagerState extends State<_AdminEbookManager> {
  final _titleCtrl = TextEditingController();
  final _subjectCtrl = TextEditingController();
  final _priceCtrl = TextEditingController(text: "0");
  final _driveUrlCtrl = TextEditingController();
  bool _uploading = false;

  Future<void> _uploadPdfFromPhone() async {
    if (_titleCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("पहले E-Book का नाम लिखें")),
      );
      return;
    }

    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    );
    if (result == null || result.files.single.path == null) return;

    setState(() => _uploading = true);
    try {
      final file = File(result.files.single.path!);
      final bytes = await file.readAsBytes();
      if (bytes.length > 8 * 1024 * 1024) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text(
                  "8 MB से बड़ी PDF के लिए नीचे Google Drive लिंक डालें")),
        );
        return;
      }

      final base64Str = base64Encode(bytes);
      final docRef = await FirebaseFirestore.instance.collection('ebooks').add({
        'title': _titleCtrl.text.trim(),
        'subject': _subjectCtrl.text.trim().isEmpty
            ? 'General'
            : _subjectCtrl.text.trim(),
        'price': int.tryParse(_priceCtrl.text.trim()) ?? 0,
        'pdfUrl': '',
        'createdAt': FieldValue.serverTimestamp(),
      });

      const chunkSize = 600000;
      int index = 0;
      for (int i = 0; i < base64Str.length; i += chunkSize) {
        final end = (i + chunkSize < base64Str.length)
            ? i + chunkSize
            : base64Str.length;
        await docRef.collection('chunks').add({
          'index': index++,
          'data': base64Str.substring(i, end),
        });
      }

      _titleCtrl.clear();
      _subjectCtrl.clear();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("✅ E-Book PDF अपलोड हो गई!")),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text("त्रुटि: $e")));
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _saveLargePdfLink() async {
    if (_titleCtrl.text.trim().isEmpty || _driveUrlCtrl.text.trim().isEmpty) {
      return;
    }
    await FirebaseFirestore.instance.collection('ebooks').add({
      'title': _titleCtrl.text.trim(),
      'subject':
          _subjectCtrl.text.trim().isEmpty ? 'General' : _subjectCtrl.text.trim(),
      'price': int.tryParse(_priceCtrl.text.trim()) ?? 0,
      'pdfUrl': _driveUrlCtrl.text.trim(),
      'createdAt': FieldValue.serverTimestamp(),
    });
    _titleCtrl.clear();
    _driveUrlCtrl.clear();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("✅ बड़ी PDF E-Book जुड़ गई!")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        TextField(
          controller: _titleCtrl,
          decoration: const InputDecoration(
            labelText: "E-Book का शीर्षक *",
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _subjectCtrl,
          decoration: const InputDecoration(
            labelText: "विषय (जैसे: Bihar SCERT Science)",
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _priceCtrl,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: "कीमत (₹) — Free के लिए 0 रखें",
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 14),
        ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF0A2540),
            foregroundColor: Colors.amber,
            padding: const EdgeInsets.symmetric(vertical: 14),
          ),
          onPressed: _uploading ? null : _uploadPdfFromPhone,
          icon: const Icon(Icons.picture_as_pdf),
          label: Text(_uploading
              ? "PDF अपलोड हो रहा है..."
              : "सीधे फोन से PDF अपलोड करें (8 MB तक)"),
        ),
        const Divider(height: 30),
        const Text("या बड़ी किताब (8 MB - 50 MB) के लिए Drive लिंक:",
            style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        TextField(
          controller: _driveUrlCtrl,
          decoration: const InputDecoration(
            labelText: "Google Drive PDF Share Link",
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: _saveLargePdfLink,
          child: const Text("बड़ी PDF लिंक सेव करें"),
        ),
      ],
    );
  }
}

// ADMIN TAB 3: YOUTUBE VIDEO & APP NOTICE / UPI SETTINGS
class _AdminMediaSettingsManager extends StatefulWidget {
  const _AdminMediaSettingsManager();

  @override
  State<_AdminMediaSettingsManager> createState() =>
      _AdminMediaSettingsManagerState();
}

class _AdminMediaSettingsManagerState
    extends State<_AdminMediaSettingsManager> {
  final _vidTitleCtrl = TextEditingController();
  final _vidSubCtrl = TextEditingController();
  final _vidUrlCtrl = TextEditingController();
  final _noticeCtrl = TextEditingController();
  final _upiCtrl = TextEditingController();

  Future<void> _addVideo() async {
    if (_vidTitleCtrl.text.trim().isEmpty || _vidUrlCtrl.text.trim().isEmpty) {
      return;
    }
    await FirebaseFirestore.instance.collection('videos').add({
      'title': _vidTitleCtrl.text.trim(),
      'subject': _vidSubCtrl.text.trim().isEmpty
          ? 'BPSC TRE-4 Class'
          : _vidSubCtrl.text.trim(),
      'url': _vidUrlCtrl.text.trim(),
      'createdAt': FieldValue.serverTimestamp(),
    });
    _vidTitleCtrl.clear();
    _vidUrlCtrl.clear();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("✅ YouTube क्लास जुड़ गई!")),
      );
    }
  }

  Future<void> _saveSettings() async {
    final map = <String, dynamic>{};
    if (_noticeCtrl.text.trim().isNotEmpty) {
      map['notice'] = _noticeCtrl.text.trim();
    }
    if (_upiCtrl.text.trim().isNotEmpty) {
      map['upiId'] = _upiCtrl.text.trim();
    }
    if (map.isEmpty) return;
    await FirebaseFirestore.instance
        .collection('settings')
        .doc('app_config')
        .set(map, SetOptions(merge: true));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("✅ होम सूचना व UPI अपडेट हो गए!")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text("नया YouTube वीडियो / लाइव क्लास जोड़ें",
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        const SizedBox(height: 8),
        TextField(
          controller: _vidTitleCtrl,
          decoration: const InputDecoration(
              labelText: "क्लास का नाम", border: OutlineInputBorder()),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _vidSubCtrl,
          decoration: const InputDecoration(
              labelText: "विषय", border: OutlineInputBorder()),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _vidUrlCtrl,
          decoration: const InputDecoration(
              labelText: "YouTube वीडियो लिंक", border: OutlineInputBorder()),
        ),
        const SizedBox(height: 10),
        ElevatedButton(
          onPressed: _addVideo,
          child: const Text("वीडियो क्लास पब्लिश करें"),
        ),
        const Divider(height: 30),
        const Text("होम स्क्रीन सूचना व पेमेंट UPI अपडेट",
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        const SizedBox(height: 8),
        TextField(
          controller: _noticeCtrl,
          decoration: const InputDecoration(
              labelText: "नया सूचना बैनर संदेश", border: OutlineInputBorder()),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _upiCtrl,
          decoration: const InputDecoration(
              labelText: "पेमेंट UPI ID", border: OutlineInputBorder()),
        ),
        const SizedBox(height: 10),
        ElevatedButton(
          onPressed: _saveSettings,
          child: const Text("सेटिंग्स सेव करें"),
        ),
      ],
    );
  }
}

// ADMIN TAB 4: STUDENTS LIST & DEVICE LOCK RESET
class _AdminStudentsManager extends StatelessWidget {
  const _AdminStudentsManager();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('users').snapshots(),
      builder: (context, snap) {
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final docs = snap.data!.docs;
        if (docs.isEmpty) {
          return const Center(child: Text("अभी कोई छात्र रजिस्टर नहीं है।"));
        }
        return ListView.builder(
          padding: const EdgeInsets.all(14),
          itemCount: docs.length,
          itemBuilder: (context, i) {
            final d = docs[i].data() as Map<String, dynamic>;
            return Card(
              child: ListTile(
                title: Text("${d['name']} (${d['mobile']})"),
                subtitle: Text(
                    "${d['district']} • ${d['examGoal']} • Pass: ${d['password']}"),
                trailing: TextButton(
                  onPressed: () async {
                    await FirebaseFirestore.instance
                        .collection('users')
                        .doc(docs[i].id)
                        .update({'deviceId': ''});
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                            content: Text("Device Lock रीसेट हो गया!")),
                      );
                    }
                  },
                  child: const Text("Reset Device"),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
