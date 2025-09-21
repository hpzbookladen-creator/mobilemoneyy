// main.dart
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';
import 'package:screen_protector/screen_protector.dart';
import 'package:flutter/services.dart';

final FlutterSecureStorage secureStorage = const FlutterSecureStorage();
final LocalAuthentication localAuth = LocalAuthentication();

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(MobileMoneyApp());
}

class MobileMoneyApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Mobile Money Secure',
      debugShowCheckedModeBanner: false,
      initialRoute: '/login',
      routes: {
        '/login': (_) => SecureLoginPage(),
        '/home': (_) => SecureHomePage(),
      },
    );
  }
}

/* ================= Secure Login Page ================= */
class SecureLoginPage extends StatefulWidget {
  @override
  _SecureLoginPageState createState() => _SecureLoginPageState();
}

class _SecureLoginPageState extends State<SecureLoginPage> {
  final TextEditingController _passController = TextEditingController();
  bool _loading = false;
  int _failedAttempts = 0;
  bool _showNoInternetBanner = false;

  // كلمة مرور صحيحة مشفّرة (الرمز الصحيح هو "1234")
  final String _correctHashedPass = sha256.convert(utf8.encode("1234")).toString();

  // Hash password with SHA256
  String _hashPassword(String password) {
    final bytes = utf8.encode(password);
    final digest = sha256.convert(bytes);
    return digest.toString();
  }

  // Mock "login" function
  Future<String?> _performLoginOnServer(String hashedPass) async {
    await Future.delayed(Duration(milliseconds: 700));
    if (hashedPass.isNotEmpty) {
      return base64UrlEncode(utf8.encode('token:$hashedPass:${DateTime.now().millisecondsSinceEpoch}'));
    }
    return null;
  }

  Future<void> _login() async {
    if (_loading) return;
    final entered = _passController.text.trim();
    if (entered.isEmpty) {
      _showSnack("ادخل رمز الدخول");
      return;
    }

    setState(() => _loading = true);

    final hashed = _hashPassword(entered);

    try {
      if (hashed == _correctHashedPass) {
        final token = await _performLoginOnServer(hashed);
        if (token != null) {
          await secureStorage.write(key: 'auth_token', value: token);
          Navigator.pushReplacementNamed(context, '/home');
        }
      } else {
        _failedAttempts++;
        if (_failedAttempts >= 5) {
          _showSnack("تم حظر المحاولات مؤقتًا");
        } else {
          _showSnack("❌ الرمز غير صحيح");
        }
      }
    } catch (e) {
      _showSnack("خطأ في الاتصال أو المعالجة");
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _authenticateBiometric() async {
    try {
      final canCheck = await localAuth.canCheckBiometrics;
      if (!canCheck) {
        _showSnack("الجهاز لا يدعم المصادقة البيومترية");
        return;
      }

      final didAuthenticate = await localAuth.authenticate(
        localizedReason: 'استخدم بصمة/الوجه لتسجيل الدخول',
        options: AuthenticationOptions(biometricOnly: true),
      );

      if (didAuthenticate) {
        final token = await secureStorage.read(key: 'auth_token');
        if (token != null) {
          Navigator.pushReplacementNamed(context, '/home');
        } else {
          _showSnack("يجب تسجيل الدخول بالرمز أولاً قبل تفعيل البصمة");
        }
      }
    } on PlatformException catch (e) {
      _showSnack("خطأ في المصادقة البيومترية: ${e.message}");
    } catch (e) {
      _showSnack("حدث خطأ في المصادقة");
    }
  }

  void _showSnack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  void dispose() {
    _passController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            if (_showNoInternetBanner)
              Container(
                width: double.infinity,
                color: Colors.red.shade400,
                padding: EdgeInsets.all(8),
                child: Text(
                  "الرجاء التحقق من الاتصال بالإنترنت!",
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white),
                ),
              ),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: EdgeInsets.symmetric(horizontal: 24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(height: 10),
                      Image.asset('assets/logo.png', height: 100, fit: BoxFit.contain),
                      SizedBox(height: 16),
                      Text('مرحباً بك', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                      SizedBox(height: 20),
                      TextField(
                        controller: _passController,
                        obscureText: true,
                        enableSuggestions: false,
                        autocorrect: false,
                        decoration: InputDecoration(
                          labelText: 'رمز الدخول',
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          prefixIcon: Icon(Icons.lock),
                        ),
                        enableInteractiveSelection: false,
                        toolbarOptions: const ToolbarOptions(copy: false, cut: false, paste: false, selectAll: false),
                        inputFormatters: [
                          FilteringTextInputFormatter.deny(RegExp(r'\s')),
                        ],
                      ),
                      SizedBox(height: 20),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: _loading ? null : _login,
                          child: _loading
                              ? SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                              : Text('دخول'),
                          style: ElevatedButton.styleFrom(minimumSize: Size(0, 48)),
                        ),
                      ),
                      SizedBox(height: 12),
                      IconButton(
                        icon: Icon(Icons.fingerprint, size: 40, color: Colors.grey[700]),
                        onPressed: _authenticateBiometric,
                      ),
                      SizedBox(height: 20),
                      Text('النسخة 1.0', style: TextStyle(color: Colors.grey)),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/* ================= Secure Home Page (رصيد وهمي) ================= */
class SecureHomePage extends StatefulWidget {
  @override
  _SecureHomePageState createState() => _SecureHomePageState();
}

class _SecureHomePageState extends State<SecureHomePage> with WidgetsBindingObserver {
  bool _hideBalance = true;
  String _balance = '######';
  Timer? _sessionTimer;
  int _timeoutMinutes = 5;
  bool _loadingBalance = false;
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _secureScreen();
    _startSessionTimeout();
    _loadBalance();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _sessionTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _startSessionTimeout();
      _loadBalance();
    }
  }

  Future<void> _secureScreen() async {
    try {
      await ScreenProtector.preventScreenshotOn();
      await ScreenProtector.protectDataLeakageOn();
    } catch (e) {
      debugPrint('Screen protector error: $e');
    }
  }

  void _startSessionTimeout() {
    _sessionTimer?.cancel();
    _sessionTimer = Timer(Duration(minutes: _timeoutMinutes), () {
      _showSessionExpiredAndLogout();
    });
  }

  Future<void> _showSessionExpiredAndLogout() async {
    _showSnack('انتهت الجلسة لأسباب أمان. سيتم تسجيل الخروج.');
    await Future.delayed(Duration(seconds: 1));
    _logout();
  }

  void _showSnack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _logout() async {
    await secureStorage.delete(key: 'auth_token');
    if (mounted) Navigator.pushReplacementNamed(context, '/login');
  }

  Future<void> _loadBalance() async {
    setState(() => _loadingBalance = true);

    final token = await secureStorage.read(key: 'auth_token');
    if (token == null) {
      _logout();
      return;
    }

    await Future.delayed(Duration(milliseconds: 800));

    setState(() {
      _balance = '150,000 YR';
      _loadingBalance = false;
    });
  }

  void _onUserInteraction() => _startSessionTimeout();

  Widget _quickAction(IconData icon, String label) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CircleAvatar(radius: 26, backgroundColor: Colors.blue.shade50, child: Icon(icon, color: Colors.blue)),
        SizedBox(height: 6),
        Text(label, style: TextStyle(fontSize: 12), textAlign: TextAlign.center),
      ],
    );
  }

  final List<Widget> _pages = [
    SizedBox.shrink(),
    Center(child: Text('خدمات')),
    Center(child: Text('عمليات')),
    Center(child: Text('حسابي')),
  ];

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _onUserInteraction,
      behavior: HitTestBehavior.translucent,
      child: Scaffold(
        appBar: AppBar(
          title: Text('Mobile Money'),
          actions: [
            IconButton(icon: Icon(Icons.refresh), onPressed: _loadBalance),
            IconButton(icon: Icon(Icons.logout), onPressed: _logout),
          ],
        ),
        body: _selectedIndex == 0 ? _buildHomeBody() : _pages[_selectedIndex],
        bottomNavigationBar: BottomNavigationBar(
          currentIndex: _selectedIndex,
          onTap: (i) {
            setState(() => _selectedIndex = i);
            _startSessionTimeout();
          },
          items: [
            BottomNavigationBarItem(icon: Icon(Icons.home), label: 'الرئيسية'),
            BottomNavigationBarItem(icon: Icon(Icons.grid_view), label: 'خدمات'),
            BottomNavigationBarItem(icon: Icon(Icons.history), label: 'عمليات'),
            BottomNavigationBarItem(icon: Icon(Icons.person), label: 'حسابي'),
          ],
        ),
      ),
    );
  }

  Widget _buildHomeBody() {
    return RefreshIndicator(
      onRefresh: _loadBalance,
      child: SingleChildScrollView(
        physics: AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.all(16),
        child: Column(
          children: [
            Container(
              padding: EdgeInsets.all(16),
              decoration: BoxDecoration(color: Colors.blue.shade50, borderRadius: BorderRadius.circular(12)),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('الرصيد المتاح', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  Row(
                    children: [
                      _loadingBalance
                          ? SizedBox(width: 90, child: LinearProgressIndicator())
                          : Text(_hideBalance ? '######' : _balance, style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                      IconButton(
                        icon: Icon(_hideBalance ? Icons.visibility_off : Icons.visibility),
                        onPressed: () {
                          setState(() => _hideBalance = !_hideBalance);
                          _startSessionTimeout();
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
            SizedBox(height: 18),
            Align(alignment: Alignment.centerRight, child: Text('خدمات سريعة', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold))),
            SizedBox(height: 12),
            Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
              _quickAction(Icons.credit_card, 'البطاقات'),
              _quickAction(Icons.shopping_cart, 'مشتريات'),
              _quickAction(Icons.account_balance_wallet, 'تحويل'),
              _quickAction(Icons.atm, 'سحب نقدي'),
            ]),
            SizedBox(height: 18),
            GridView.count(
              physics: NeverScrollableScrollPhysics(),
              shrinkWrap: true,
              crossAxisCount: 3,
              childAspectRatio: 0.95,
              children: [
                _gridAction(Icons.send, 'إرسال واستلام'),
                _gridAction(Icons.account_balance, 'مدفوعات حكومية'),
                _gridAction(Icons.receipt, 'دفع فواتير'),
                _gridAction(Icons.money, 'سحب وإيداع'),
                _gridAction(Icons.language, 'الحوالات النقدية'),
                _gridAction(Icons.credit_card, 'البطاقات الافتراضية'),
                _gridAction(Icons.school, 'مدفوعات التعليم'),
                _gridAction(Icons.favorite, 'فريضة الزكاة'),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _gridAction(IconData icon, String label) {
    return InkWell(
      onTap: () {
        _startSessionTimeout();
        _showSnack('فتح: $label');
      },
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        CircleAvatar(radius: 26, backgroundColor: Colors.grey[50], child: Icon(icon, color: Colors.blue)),
        SizedBox(height: 6),
        Text(label, textAlign: TextAlign.center, style: TextStyle(fontSize: 12)),
      ]),
    );
  }
}