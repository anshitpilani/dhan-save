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
  final String subtitle;
  final String baseUrl;
  final IconData icon;

  const OfferItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.baseUrl,
    required this.icon,
  });
}

const List<OfferItem> kOffers = [
  OfferItem(
    id: 'shopping',
    title: 'Shopping Deals',
    subtitle: 'Automated CueLinks Sub-ID tracking',
    baseUrl: 'https://www.cuelinks.com/',
    icon: Icons.shopping_bag_rounded,
  ),
  OfferItem(
    id: 'electronics',
    title: 'Electronics & Gadgets',
    subtitle: 'External link with your Sub-ID',
    baseUrl: 'https://www.cuelinks.com/',
    icon: Icons.devices_rounded,
  ),
  OfferItem(
    id: 'fashion',
    title: 'Fashion & Lifestyle',
    subtitle: 'Track click & open external link',
    baseUrl: 'https://www.cuelinks.com/',
    icon: Icons.checkroom_rounded,
  ),
  OfferItem(
    id: 'travel',
    title: 'Travel & Bookings',
    subtitle: 'Automated Sub-ID attribution',
    baseUrl: 'https://www.cuelinks.com/',
    icon: Icons.flight_takeoff_rounded,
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
        return HomeScreen(user: user);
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

  String _generateCueLinksSubId(String uid) {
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
        if (!doc.exists || (doc.data()?['subId'] == null)) {
          final subId = _generateCueLinksSubId(user.uid);
          await userRef.set({
            'uid': user.uid,
            'email': user.email ?? email,
            'subId': subId,
            'provider': 'cuelinks',
            'createdAt': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
        }
      }
    } on FirebaseAuthException catch (e) {
      setState(() {
        _errorText = e.message ?? 'Authentication failed.';
      });
    } catch (e) {
      setState(() {
        _errorText = 'Something went wrong: $e';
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
                'Automated CueLinks Sub-ID and click tracking enabled.',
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

class HomeScreen extends StatefulWidget {
  final User user;

  const HomeScreen({super.key, required this.user});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String? _subId;
  bool _loadingSubId = true;
  bool _openingLink = false;

  String _generateCueLinksSubId(String uid) {
    final random = Random.secure();
    final suffix = List.generate(6, (_) => random.nextInt(10)).join();
    final cleanUid = uid.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '');
    final prefix = cleanUid.length >= 4
        ? cleanUid.substring(0, 4).toUpperCase()
        : 'USER';
    return 'DS_${prefix}_$suffix';
  }

  @override
  void initState() {
    super.initState();
    _ensureUserSubId();
  }

  Future<void> _ensureUserSubId() async {
    try {
      final userRef = FirebaseFirestore.instance
          .collection('users')
          .doc(widget.user.uid);
      final snap = await userRef.get();
      String? existingSubId = snap.data()?['subId'] as String?;

      if (existingSubId == null || existingSubId.isEmpty) {
        existingSubId = _generateCueLinksSubId(widget.user.uid);
        await userRef.set({
          'uid': widget.user.uid,
          'email': widget.user.email ?? '',
          'subId': existingSubId,
          'provider': 'cuelinks',
          'createdAt': snap.exists
              ? (snap.data()?['createdAt'] ?? FieldValue.serverTimestamp())
              : FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }

      if (mounted) {
        setState(() {
          _subId = existingSubId;
          _loadingSubId = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _subId ??= _generateCueLinksSubId(widget.user.uid);
          _loadingSubId = false;
        });
      }
    }
  }

  Uri _buildExternalUri(String baseUrl, String subId) {
    final parsed = Uri.parse(baseUrl);
    final updatedParams = Map<String, String>.from(parsed.queryParameters);
    updatedParams['subId'] = subId;
    return parsed.replace(queryParameters: updatedParams);
  }

  Future<void> _onOfferTap(OfferItem offer) async {
    if (_openingLink) return;
    final subId = _subId ?? _generateCueLinksSubId(widget.user.uid);
    final targetUri = _buildExternalUri(offer.baseUrl, subId);

    setState(() {
      _openingLink = true;
    });

    try {
      await FirebaseFirestore.instance.collection('clicks').add({
        'uid': widget.user.uid,
        'email': widget.user.email ?? '',
        'subId': subId,
        'offerId': offer.id,
        'offerTitle': offer.title,
        'targetUrl': targetUri.toString(),
        'clickedAt': FieldValue.serverTimestamp(),
      });

      final launched = await launchUrl(
        targetUri,
        mode: LaunchMode.externalApplication,
      );

      if (!launched && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open external link.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error tracking click: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _openingLink = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final clicksStream = FirebaseFirestore.instance
        .collection('clicks')
        .where('uid', isEqualTo: widget.user.uid)
        .snapshots();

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
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.user.email ?? 'Logged-in User',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                    const SizedBox(height: 8),
                    if (_loadingSubId)
                      const Text('Generating CueLinks Sub-ID...')
                    else
                      SelectableText('CueLinks Sub-ID: ${_subId ?? ''}'),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Tap an Icon to Track & Open External Link',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 10),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: kOffers.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 1.05,
              ),
              itemBuilder: (context, index) {
                final offer = kOffers[index];
                return InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: _openingLink ? null : () => _onOfferTap(offer),
                  child: Card(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(offer.icon, size: 36),
                          const SizedBox(height: 10),
                          Text(
                            offer.title,
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            offer.subtitle,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 20),
            Text(
              'Tracked Clicks',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 8),
            StreamBuilder<QuerySnapshot>(
              stream: clicksStream,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Padding(
                    padding: EdgeInsets.all(12),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                final docs = snapshot.data?.docs ?? [];
                if (docs.isEmpty) {
                  return const Card(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('No clicks recorded yet.'),
                    ),
                  );
                }
                return Column(
                  children: docs.map((doc) {
                    final data = doc.data() as Map<String, dynamic>;
                    return Card(
                      child: ListTile(
                        leading: const Icon(Icons.open_in_new_rounded),
                        title: Text(data['offerTitle']?.toString() ?? 'Offer'),
                        subtitle: Text(
                          'Sub-ID: ${data['subId'] ?? ''} • ${data['targetUrl'] ?? ''}',
                        ),
                      ),
                    );
                  }).toList(),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
