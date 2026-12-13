import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

const String _apiKey = 'YOUR_API_KEY';
const String _appId = 'YOUR_APP_ID';
const String _messagingSenderId = 'YOUR_SENDER_ID';
const String _projectId = 'YOUR_PROJECT_ID';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  bool firebaseReady = false;

  if (_projectId != 'YOUR_PROJECT_ID') {
    try {
      await Firebase.initializeApp(
        options: const FirebaseOptions(
          apiKey: _apiKey,
          appId: _appId,
          messagingSenderId: _messagingSenderId,
          projectId: _projectId,
        ),
      );
      firebaseReady = true;
    } catch (e) {
      debugPrint('Firebase init error: $e');
    }
  }

  runApp(WainAlgahaApp(firebaseReady: firebaseReady));
}

class WainAlgahaApp extends StatelessWidget {
  final bool firebaseReady;
  const WainAlgahaApp({super.key, required this.firebaseReady});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'وين ألقاها',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal),
        useMaterial3: true,
      ),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: MainShell(firebaseReady: firebaseReady),
      ),
    );
  }
}

class MainShell extends StatefulWidget {
  final bool firebaseReady;
  const MainShell({super.key, required this.firebaseReady});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _currentIndex = 0;
  SharedPreferencesWithCache? _prefsCache;
  Set<String> _favorites = {};
  List> _localProducts = [];
  Position? _userPosition;

  String _searchQuery = '';
  String _selectedCity = 'الكل';
  String _selectedCategory = 'الكل';
  bool _onlyFavorites = false;

  final List<String> _cities = [
    'الكل',
    'بورتسودان',
    'عطبرة',
    'دنقلا',
    'دلقو',
    'القضارف',
    'كسلا',
  ];

  final List<String> _categories = [
    'الكل',
    'طاقة شمسية',
    'إلكترونيات',
    'أدوية',
    'متنوع',
  ];

  final List> _defaultProducts = [
    {
      'id': 'p1',
      'name': 'بطارية طاقة شمسية 150 أمبير',
      'price': 350000,
      'category': 'طاقة شمسية',
      'shopName': 'معرض النيل للطاقة',
      'city': 'بورتسودان',
      'area': 'السوق الكبير',
      'phone': '249912345678',
      'latitude': 19.6158,
      'longitude': 37.2164,
    },
    {
      'id': 'p2',
      'name': 'شاحن أصلي سريع USB-C',
      'price': 28000,
      'category': 'إلكترونيات',
      'shopName': 'مركز النخبة للجوالات',
      'city': 'عطبرة',
      'area': 'شارع الجمهورية',
      'phone': '249912345679',
      'latitude': 17.7022,
      'longitude': 33.9864,
    },
    {
      'id': 'p3',
      'name': 'جهاز قياس ضغط رقمي',
      'price': 65000,
      'category': 'أدوية',
      'shopName': 'صيدلية الشفاء',
      'city': 'دنقلا',
      'area': 'السوق',
      'phone': '249912345680',
      'latitude': 19.1698,
      'longitude': 30.4749,
    },
    {
      'id': 'p4',
      'name': 'لمبة طاقة شمسية LED عالية الإضاءة',
      'price': 18000,
      'category': 'طاقة شمسية',
      'shopName': 'متجر الشمال للكهرباء',
      'city': 'دلقو',
      'area': 'وسط المدينة',
      'phone': '249912345681',
      'latitude': 20.1230,
      'longitude': 30.5560,
    },
  ];

  @override
  void initState() {
    super.initState();
    _initLocalStorage();
  }

  Future<void> _initLocalStorage() async {
    final cache = await SharedPreferencesWithCache.create(
      cacheOptions: const SharedPreferencesWithCacheOptions(
        allowList: {'favorites_ids', 'local_products_json'},
      ),
    );
    final savedFavs = cache.getStringList('favorites_ids') ?? [];
    final savedJson = cache.getString('local_products_json');
    List> parsedLocal = [];
    if (savedJson != null && savedJson.isNotEmpty) {
      try {
        final decoded = jsonDecode(savedJson) as List<dynamic>;
        parsedLocal = decoded
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
      } catch (_) {}
    }

    if (mounted) {
      setState(() {
        _prefsCache = cache;
        _favorites = savedFavs.toSet();
        _localProducts = parsedLocal;
      });
    }
  }

  Future<void> _toggleFavorite(String id) async {
    setState(() {
      if (_favorites.contains(id)) {
        _favorites.remove(id);
      } else {
        _favorites.add(id);
      }
    });
    await _prefsCache?.setStringList('favorites_ids', _favorites.toList());
  }

  Future<void> _saveLocalProduct(Map<String, dynamic> newProduct) async {
    setState(() {
      _localProducts.insert(0, newProduct);
    });
    await _prefsCache?.setString(
      'local_products_json',
      jsonEncode(_localProducts),
    );
  }

  Future<Position?> _acquireCurrentPosition({bool showMessage = true}) async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (showMessage && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('يرجى تفعيل خدمة الموقع (GPS) في الهاتف')),
          );
        }
        return null;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        if (showMessage && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('لم يتم منح إذن الوصول للموقع الجغرافي')),
          );
        }
        return null;
      }

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );
      if (mounted) {
        setState(() => _userPosition = pos);
      }
      return pos;
    } catch (e) {
      if (showMessage && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر تحديد الموقع: $e')),
        );
      }
      return null;
    }
  }

  String? _formatDistanceKm(Map<String, dynamic> data) {
    if (_userPosition == null) return null;
    final lat = (data['latitude'] as num?)?.toDouble();
    final lng = (data['longitude'] as num?)?.toDouble();
    if (lat == null || lng == null) return null;
    final meters = Geolocator.distanceBetween(
      _userPosition!.latitude,
      _userPosition!.longitude,
      lat,
      lng,
    );
    final km = meters / 1000.0;
    return km < 1 ? '${meters.round()} م' : '${km.toStringAsFixed(1)} كم';
  }

  Future<void> _openMap(double lat, double lng) async {
    final uri =
        Uri.parse('https://www.google.com/maps/search/?api=1&query=$lat,$lng');
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذر فتح تطبيق الخرائط')),
        );
      }
    }
  }

  Future<void> _openWhatsApp(String phone, String text) async {
    final cleanPhone = phone.replaceAll(RegExp(r'[^0-9]'), '');
    final uri =
        Uri.parse('https://wa.me/$cleanPhone?text=${Uri.encodeComponent(text)}');
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذر فتح واتساب على هذا الجهاز')),
        );
      }
    }
  }

  void _showPaymentDialog(BuildContext context, Map<String, dynamic> product) {
    String selectedMethod = 'بنكك (Bankak)';
    final txCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (ctx, setStateDialog) {
            return Directionality(
              textDirection: TextDirection.rtl,
              child: AlertDialog(
                title: Text('طلب: ${product['name']}'),
                content: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'السعر: ${product['price']} جنيه سوداني',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.teal,
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: phoneCtrl,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                          labelText: 'رقم هاتفك / واتساب',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 10),
                      const Text('وسيلة الدفع:'),
                      DropdownButton<String>(
                        value: selectedMethod,
                        isExpanded: true,
                        items: const [
                          'بنكك (Bankak)',
                          'فوري (Fawry)',
                          'الدفع عند الاستلام',
                        ]
                            .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                            .toList(),
                        onChanged: (val) {
                          if (val != null) setStateDialog(() => selectedMethod = val);
                        },
                      ),
                      if (selectedMethod != 'الدفع عند الاستلام') ...[
                        const SizedBox(height: 6),
                        const Text(
                          'حول المبلغ للحساب رقم: 1234567 ثم أدخل رقم الإشعار:',
                          style: TextStyle(fontSize: 12, color: Colors.black54),
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          controller: txCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'رقم العملية / الإشعار',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(dialogContext),
                    child: const Text('إلغاء'),
                  ),
                  ElevatedButton.icon(
                    icon: const Icon(Icons.chat),
                    label: const Text('تأكيد وإرسال واتساب'),
                    onPressed: () async {
                      if (widget.firebaseReady) {
                        await FirebaseFirestore.instance.collection('orders').add({
                          'productName': product['name'],
                          'shopName': product['shopName'],
                          'price': product['price'],
                          'customerPhone': phoneCtrl.text.trim(),
                          'paymentMethod': selectedMethod,
                          'transactionId': txCtrl.text.trim(),
                          'status': 'قيد المراجعة',
                          'timestamp': FieldValue.serverTimestamp(),
                        });
                      }
                      final msg =
                          'مرحباً ${product['shopName']}، أرغب في طلب: ${product['name']} (${product['price']} ج.س)\n'
                          'طريقة الدفع: $selectedMethod\n'
                          'رقم الإشعار: ${txCtrl.text.trim().isEmpty ? "-" : txCtrl.text.trim()}\n'
                          'هاتفي: ${phoneCtrl.text.trim().isEmpty ? "-" : phoneCtrl.text.trim()}';
                      final shopPhone =
                          (product['phone'] ?? '249912345678').toString();
                      if (dialogContext.mounted) Navigator.pop(dialogContext);
                      await _openWhatsApp(shopPhone, msg);
                    },
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  List> _applyFilters(List> source) {
    final filtered = source.where((item) {
      final id = (item['id'] ?? item['name']).toString();
      if (_onlyFavorites && !_favorites.contains(id)) return false;

      final name = (item['name'] ?? '').toString().toLowerCase();
      final shop = (item['shopName'] ?? '').toString().toLowerCase();
      final q = _searchQuery.toLowerCase();
      if (q.isNotEmpty && !name.contains(q) && !shop.contains(q)) return false;

      if (_selectedCity != 'الكل' && (item['city'] ?? '') != _selectedCity) {
        return false;
      }
      if (_selectedCategory != 'الكل' &&
          (item['category'] ?? 'متنوع') != _selectedCategory) {
        return false;
      }
      return true;
    }).toList();

    if (_userPosition != null) {
      filtered.sort((a, b) {
        final latA = (a['latitude'] as num?)?.toDouble() ?? 999;
        final lngA = (a['longitude'] as num?)?.toDouble() ?? 999;
        final latB = (b['latitude'] as num?)?.toDouble() ?? 999;
        final lngB = (b['longitude'] as num?)?.toDouble() ?? 999;
        final dA = Geolocator.distanceBetween(
          _userPosition!.latitude,
          _userPosition!.longitude,
          latA,
          lngA,
        );
        final dB = Geolocator.distanceBetween(
          _userPosition!.latitude,
          _userPosition!.longitude,
          latB,
          lngB,
        );
        return dA.compareTo(dB);
      });
    }

    return filtered;
  }

  Widget _buildProductCard(Map<String, dynamic> data) {
    final id = (data['id'] ?? data['name']).toString();
    final isFav = _favorites.contains(id);
    final lat = (data['latitude'] as num?)?.toDouble() ?? 15.5007;
    final lng = (data['longitude'] as num?)?.toDouble() ?? 32.5599;
    final distText = _formatDistanceKm(data);
    final areaText = (data['area'] ?? '').toString();
    final locationLabel = areaText.isEmpty
        ? '${data['shopName']} -${data['city']}'
        : '${data['shopName']} - ${data['city']} ($areaText)';

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    data['name']?.toString() ?? '',
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                IconButton(
                  icon: Icon(
                    isFav ? Icons.favorite : Icons.favorite_border,
                    color: isFav ? Colors.red : Colors.grey,
                  ),
                  onPressed: () => _toggleFavorite(id),
                ),
                Text(
                  '${data['price']} ج.س',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: Colors.teal,
                  ),
                ),
              ],
            ),
            Row(
              children: [
                const Icon(Icons.store, size: 18, color: Colors.grey),
                const SizedBox(width: 5),
                Expanded(child: Text(locationLabel)),
                if (distText != null)
                  Chip(
                    label: Text(distText, style: const TextStyle(fontSize: 12)),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
            const Divider(height: 18),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              alignment: WrapAlignment.spaceBetween,
              children: [
                OutlinedButton.icon(
                  onPressed: () => _openMap(lat, lng),
                  icon: const Icon(Icons.location_on, color: Colors.red),
                  label: const Text('الخريطة'),
                ),
                OutlinedButton.icon(
                  onPressed: () {
                    final shopPhone =
                        (data['phone'] ?? '249912345678').toString();
                    _openWhatsApp(
                      shopPhone,
                      'مرحباً ${data['shopName']}، هل يتوفر منتج (${data['name']}) وبكم السعر الآن؟',
                    );
                  },
                  icon: const Icon(Icons.chat, color: Colors.green),
                  label: const Text('واتساب'),
                ),
                                ElevatedButton.icon(
                  onPressed: () => _showPaymentDialog(context, data),
                  icon: const Icon(Icons.payment),
                  label: const Text('اطلب وادفع'),
                ),

