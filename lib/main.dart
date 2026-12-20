import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

const String kAppTitle = 'Dhan Save';

class OfferItem {
  final String id;
  final String title;
  final String network;
  final String baseUrl;
  final double cashbackPercent;
  final IconData icon;

  const OfferItem({
    required this.id,
    required this.title,
    required this.network,
    required this.baseUrl,
    required this.cashbackPercent,
    required this.icon,
  });
}

const List<OfferItem> kDefaultOffers = [
  OfferItem(
    id: 'flipkart',
    title: 'Flipkart Deals',
    network: 'CueLinks',
    baseUrl: 'https://www.flipkart.com/',
    cashbackPercent: 5.0,
    icon: Icons.shopping_bag_rounded,
  ),
  OfferItem(
    id: 'amazon',
    title: 'Amazon India',
    network: 'EarnKaro',
    baseUrl: 'https://www.amazon.in/',
    cashbackPercent: 4.0,
    icon: Icons.storefront_rounded,
  ),
  OfferItem(
    id: 'electronics',
    title: 'Electronics & Gadgets',
    network: 'ExtraPe',
    baseUrl: 'https://www.cuelinks.com/',
    cashbackPercent: 3.5,
    icon: Icons.devices_rounded,
  ),
  OfferItem(
    id: 'fashion',
    title: 'Fashion & Lifestyle',
    network: 'CueLinks',
    baseUrl: 'https://www.cuelinks.com/',
    cashbackPercent: 6.0,
    icon: Icons.checkroom_rounded,
  ),
];

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  runApp(const DhanSaveApp());
}

class DhanSaveApp extends StatelessWidget {
  const DhanSaveApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: kAppTitle,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0F766E)),
        useMaterial3: true,
      ),
      home: const AuthGate(),
    );
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        final user = snapshot.data;
        if (user == null) {
          return const AuthScreen();
        }
        return MainShell(user: user);
      },
    );
  }
}

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isLogin = true;
  bool _isLoading = false;
  String? _errorText;

  String _generateSubId(String uid) {
    final random = Random.secure();
    final suffix = List.generate(6, (_) => random.nextInt(10)).join();
    final cleanUid = uid.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '');
    final prefix = cleanUid.length >= 4
        ? cleanUid.substring(0, 4).toUpperCase()
        : 'USER';
    return 'DS_${prefix}_$suffix';
  }

  Future<void> _submit() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();

    if (email.isEmpty || password.length < 6) {
      setState(() {
        _errorText = 'Please enter a valid email and password (min 6 chars).';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorText = null;
    });

    try {
      UserCredential credential;
      if (_isLogin) {
        credential = await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: email,
          password: password,
        );
      } else {
        credential = await FirebaseAuth.instance.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );
      }

      final user = credential.user;
      if (user != null) {
        final userRef = FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid);
        final doc = await userRef.get();
        final data = doc.data();

        await userRef.set({
          'uid': user.uid,
          'email': user.email ?? email,
          'role': 'customer',
          'subId': data?['subId'] ?? _generateSubId(user.uid),
          'phonepeNumber': data?['phonepeNumber'] ?? '',
          'createdAt': data?['createdAt'] ?? FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }
    } on FirebaseAuthException catch (e) {
      debugPrint('Dhan Save auth error: ${e.code}');
      setState(() {
        _errorText =
            'Unable to complete sign-in right now. Please check your details and try again.';
      });
    } catch (e) {
      debugPrint('Dhan Save unexpected auth error: $e');
      setState(() {
        _errorText = 'Something went wrong. Please try again later.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text(kAppTitle)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 12),
              Text(
                _isLogin ? 'Login to $kAppTitle' : 'Create $kAppTitle Account',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Sign in to earn cashback and rewards on your shopping.',
              ),
              const SizedBox(height: 24),
              TextField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Email',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _passwordController,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Password',
                  border: OutlineInputBorder(),
                ),
              ),
              if (_errorText != null) ...[
                const SizedBox(height: 12),
                Text(
                  _errorText!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
              const SizedBox(height: 20),
              FilledButton(
                onPressed: _isLoading ? null : _submit,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: _isLoading
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(_isLogin ? 'Login' : 'Sign Up'),
                ),
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: _isLoading
                    ? null
                    : () {
                        setState(() {
                          _isLogin = !_isLogin;
                          _errorText = null;
                        });
                      },
                child: Text(
                  _isLogin
                      ? 'New user? Create an account'
                      : 'Already have an account? Login',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class MainShell extends StatefulWidget {
  final User user;

  const MainShell({super.key, required this.user});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _selectedIndex = 0;
  String _subId = '';
  String _phonepeNumber = '';

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  String _generateSubId(String uid) {
    final random = Random.secure();
    final suffix = List.generate(6, (_) => random.nextInt(10)).join();
    final cleanUid = uid.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '');
    final prefix = cleanUid.length >= 4
        ? cleanUid.substring(0, 4).toUpperCase()
        : 'USER';
    return 'DS_${prefix}_$suffix';
  }

  Future<void> _loadProfile() async {
    try {
      final ref = FirebaseFirestore.instance
          .collection('users')
          .doc(widget.user.uid);
      final snap = await ref.get();
      final data = snap.data() ?? {};
      final subId = (data['subId'] as String?)?.isNotEmpty == true
          ? data['subId'] as String
          : _generateSubId(widget.user.uid);
      final phonepe = (data['phonepeNumber'] as String?) ?? '';

      await ref.set({
        'uid': widget.user.uid,
        'email': widget.user.email ?? '',
        'role': 'customer',
        'subId': subId,
        'phonepeNumber': phonepe,
      }, SetOptions(merge: true));

      if (mounted) {
        setState(() {
          _subId = subId;
          _phonepeNumber = phonepe;
        });
      }
    } catch (e) {
      debugPrint('Profile load error: $e');
      if (mounted) {
        setState(() {
          _subId = _generateSubId(widget.user.uid);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      CustomerHomeTab(
        user: widget.user,
        subId: _subId,
        phonepeNumber: _phonepeNumber,
        onPhonepeSaved: (val) => setState(() => _phonepeNumber = val),
      ),
      CustomerRewardsTab(user: widget.user),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text(kAppTitle),
        actions: [
          IconButton(
            tooltip: 'Logout',
            onPressed: () => FirebaseAuth.instance.signOut(),
            icon: const Icon(Icons.logout_rounded),
          ),
        ],
      ),
      body: pages[_selectedIndex],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (i) => setState(() => _selectedIndex = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.storefront_outlined),
            selectedIcon: Icon(Icons.storefront),
            label: 'Deals',
          ),
          NavigationDestination(
            icon: Icon(Icons.account_balance_wallet_outlined),
            selectedIcon: Icon(Icons.account_balance_wallet),
            label: 'Cashback',
          ),
        ],
      ),
    );
  }
}

class CustomerHomeTab extends StatefulWidget {
  final User user;
  final String subId;
  final String phonepeNumber;
  final ValueChanged<String> onPhonepeSaved;

  const CustomerHomeTab({
    super.key,
    required this.user,
    required this.subId,
    required this.phonepeNumber,
    required this.onPhonepeSaved,
  });

  @override
  State<CustomerHomeTab> createState() => _CustomerHomeTabState();
}

class _CustomerHomeTabState extends State<CustomerHomeTab> {
  bool _opening = false;
  late final TextEditingController _phonepeController =
      TextEditingController(text: widget.phonepeNumber);

  @override
  void dispose() {
    _phonepeController.dispose();
    super.dispose();
  }

  Future<void> _savePhonepe() async {
    final number = _phonepeController.text.trim();
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.user.uid)
          .set({'phonepeNumber': number}, SetOptions(merge: true));
      widget.onPhonepeSaved(number);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('PhonePe payout number updated.')),
        );
      }
    } catch (e) {
      debugPrint('PhonePe save error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save PhonePe number.')),
        );
      }
    }
  }

  Uri _buildTrackedUri(String baseUrl, String subId) {
    final parsed = Uri.parse(baseUrl);
    final params = Map<String, String>.from(parsed.queryParameters);
    if (subId.isNotEmpty) {
      params['subId'] = subId;
    }
    return parsed.replace(queryParameters: params);
  }

  Future<void> _openOffer(Map<String, dynamic> raw, OfferItem fallback) async {
    if (_opening) return;
    setState(() => _opening = true);

    final title = (raw['title'] as String?) ?? fallback.title;
    final network = (raw['network'] as String?) ?? fallback.network;
    final baseUrl = (raw['baseUrl'] as String?) ?? fallback.baseUrl;
    final cashbackPercent =
        (raw['cashbackPercent'] as num?)?.toDouble() ?? fallback.cashbackPercent;
    final targetUri = _buildTrackedUri(baseUrl, widget.subId);

    try {
      await FirebaseFirestore.instance.collection('clicks').add({
        'uid': widget.user.uid,
        'email': widget.user.email ?? '',
        'subId': widget.subId,
        'network': network,
        'offerTitle': title,
        'cashbackPercent': cashbackPercent,
        'targetUrl': targetUri.toString(),
        'status': 'clicked',
        'clickedAt': FieldValue.serverTimestamp(),
      });

      final launched = await launchUrl(
        targetUri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open shopping link.')),
        );
      }
    } catch (e) {
      debugPrint('Offer click error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Unable to open deal right now.')),
        );
      }
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final offersStream =
        FirebaseFirestore.instance.collection('offers').snapshots();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.user.email ?? 'Member',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _phonepeController,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                          labelText: 'PhonePe Number for Cashback',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: _savePhonepe,
                      child: const Text('Save'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Shop & Earn Cashback',
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 10),
        StreamBuilder<QuerySnapshot>(
          stream: offersStream,
          builder: (context, snapshot) {
            final docs = snapshot.data?.docs ?? [];
            final items = docs.isEmpty
                ? kDefaultOffers
                    .map((o) => {
                          'title': o.title,
                          'network': o.network,
                          'baseUrl': o.baseUrl,
                          'cashbackPercent': o.cashbackPercent,
                        })
                    .toList()
                : docs
                    .map((d) => d.data() as Map<String, dynamic>)
                    .toList();

            return GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: items.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 1.02,
              ),
              itemBuilder: (context, index) {
                final raw = items[index];
                final fallback = kDefaultOffers[index % kDefaultOffers.length];
                final pct =
                    (raw['cashbackPercent'] as num?)?.toDouble() ??
                        fallback.cashbackPercent;
                return InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: _opening ? null : () => _openOffer(raw, fallback),
                  child: Card(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(fallback.icon, size: 34),
                          const SizedBox(height: 8),
                          Text(
                            (raw['title'] as String?) ?? fallback.title,
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Up to ${pct.toStringAsFixed(1)}% cashback',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            );
          },
        ),
      ],
    );
  }
}

class CustomerRewardsTab extends StatelessWidget {
  final User user;

  const CustomerRewardsTab({super.key, required this.user});

  @override
  Widget build(BuildContext context) {
    final clicksStream = FirebaseFirestore.instance
        .collection('clicks')
        .where('uid', isEqualTo: user.uid)
        .snapshots();

    return StreamBuilder<QuerySnapshot>(
      stream: clicksStream,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final docs = snapshot.data?.docs ?? [];
        if (docs.isEmpty) {
          return const Center(
            child: Text('No shopping activity yet. Tap a deal to start.'),
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: docs.length,
          itemBuilder: (context, index) {
            final data = docs[index].data() as Map<String, dynamic>;
            final status = (data['status'] as String?) ?? 'clicked';
            final payout = (data['customerCashback'] as num?)?.toDouble() ?? 0.0;
            return Card(
              child: ListTile(
                leading: const Icon(Icons.receipt_long_rounded),
                title: Text((data['offerTitle'] as String?) ?? 'Deal'),
                subtitle: Text('Status: $status'),
                trailing: Text(
                  payout > 0 ? '₹${payout.toStringAsFixed(2)}' : 'Pending',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
