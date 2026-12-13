import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

typedef ProductMap = Map<String, dynamic>;

// =========================================================
// ضع مفاتيح مشروع Firebase الحقيقية هنا لتفعيل الاتصال المباشر:
// =========================================================
const String _apiKey = 'YOUR_API_KEY';
const String _appId = 'YOUR_APP_ID';
const String _messagingSenderId = 'YOUR_SENDER_ID';
const String _projectId = 'YOUR_PROJECT_ID';

bool get _hasFirebaseKeys =>
    _apiKey != 'YOUR_API_KEY' &&
    _appId != 'YOUR_APP_ID' &&
    _messagingSenderId != 'YOUR_SENDER_ID' &&
    _projectId != 'YOUR_PROJECT_ID' &&
    _projectId.trim().isNotEmpty;

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  bool firebaseReady = false;

  if (_hasFirebaseKeys) {
    try {
      await Firebase.initializeApp(
        options: FirebaseOptions(
          apiKey: _apiKey.trim(),
          appId: _appId.trim(),
          messagingSenderId: _messagingSenderId.trim(),
          projectId: _projectId.trim(),
        ),
      );
      firebaseReady = true;
    } catch (e) {
      debugPrint('Firebase init error: $e');
    }
  }

  runApp(WainAlgahaApp(firebaseReady: firebaseReady));
}

String _normalizeArabic(String input) {
  return input
      .toLowerCase()
      .replaceAll('أ', 'ا')
      .replaceAll('إ', 'ا')
      .replaceAll('آ', 'ا')
      .replaceAll('ى', 'ي')
      .replaceAll('ة', 'ه')
      .replaceAll('ؤ', 'و')
      .replaceAll('ئ', 'ي')
      .trim();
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
  List<ProductMap> _localProducts = [];
  List<ProductMap> _localOrders = [];
  Position? _userPosition;

  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';
  String _selectedCity = 'الكل';
  String _selectedCategory = 'الكل';
  String _sortMode = 'price_asc'; // price_asc | price_desc | nearest | default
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

  final List<ProductMap> _defaultProducts = [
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
      'id': 'p1_alt',
      'name': 'بطارية طاقة شمسية 150 أمبير',
      'price': 335000,
      'category': 'طاقة شمسية',
      'shopName': 'مركز البحر الأحمر للطاقة',
      'city': 'بورتسودان',
      'area': 'حي المطار',
      'phone': '249912345685',
      'latitude': 19.5850,
      'longitude': 37.2100,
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
      'id': 'p2_alt',
      'name': 'شاحن أصلي سريع USB-C',
      'price': 31000,
      'category': 'إلكترونيات',
      'shopName': 'متجر الشمال للاتصالات',
      'city': 'دنقلا',
      'area': 'السوق',
      'phone': '249912345686',
      'latitude': 19.1698,
      'longitude': 30.4749,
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

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _initLocalStorage() async {
    final cache = await SharedPreferencesWithCache.create(
      cacheOptions: const SharedPreferencesWithCacheOptions(
        allowList: {'favorites_ids', 'local_products_json', 'local_orders_json'},
      ),
    );
    final savedFavs = cache.getStringList('favorites_ids') ?? [];
    final parsedLocal = _decodeList(cache.getString('local_products_json'));
    final parsedOrders = _decodeList(cache.getString('local_orders_json'));

    if (mounted) {
      setState(() {
        _prefsCache = cache;
        _favorites = savedFavs.toSet();
        _localProducts = parsedLocal;
        _localOrders = parsedOrders;
      });
    }
  }

  List<ProductMap> _decodeList(String? rawJson) {
    if (rawJson == null || rawJson.isEmpty) return [];
    try {
      final decoded = jsonDecode(rawJson) as List<dynamic>;
      return decoded.map((e) => ProductMap.from(e as Map)).toList();
    } catch (_) {
      return [];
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

  Future<void> _saveLocalProduct(ProductMap newProduct) async {
    setState(() {
      _localProducts.insert(0, newProduct);
    });
    await _prefsCache?.setString(
      'local_products_json',
      jsonEncode(_localProducts),
    );
  }

  Future<void> _saveLocalOrder(ProductMap order) async {
    setState(() {
      _localOrders.insert(0, order);
    });
    await _prefsCache?.setString(
      'local_orders_json',
      jsonEncode(_localOrders),
    );
  }

  Future<Position?> _acquireCurrentPosition({bool showMessage = true}) async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (showMessage && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('يرجى تفعيل خدمة الموقع (GPS) في الهاتف'),
            ),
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
            const SnackBar(
              content: Text('لم يتم منح إذن الوصول للموقع الجغرافي'),
            ),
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
        setState(() {
          _userPosition = pos;
          _sortMode = 'nearest';
        });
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

  double? _distanceMeters(ProductMap data) {
    if (_userPosition == null) return null;
    final lat = (data['latitude'] as num?)?.toDouble();
    final lng = (data['longitude'] as num?)?.toDouble();
    if (lat == null || lng == null) return null;
    return Geolocator.distanceBetween(
      _userPosition!.latitude,
      _userPosition!.longitude,
      lat,
      lng,
    );
  }

  String? _formatDistanceKm(ProductMap data) {
    final meters = _distanceMeters(data);
    if (meters == null) return null;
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

  void _showPriceComparisonSheet(
    BuildContext context,
    ProductMap target,
    List<ProductMap> allProducts,
  ) {
    final targetName = _normalizeArabic((target['name'] ?? '').toString());
    final targetCategory = (target['category'] ?? '').toString();

    final exactMatches = allProducts
        .where((p) => _normalizeArabic((p['name'] ?? '').toString()) == targetName)
        .toList();

    final listToCompare = exactMatches.length > 1
        ? exactMatches
        : allProducts
            .where((p) => (p['category'] ?? '') == targetCategory)
            .toList();

    listToCompare.sort((a, b) {
      final pa = (a['price'] as num?)?.toInt() ?? 0;
      final pb = (b['price'] as num?)?.toInt() ?? 0;
      return pa.compareTo(pb);
    });

    final lowestPrice = listToCompare.isEmpty
        ? ((target['price'] as num?)?.toInt() ?? 0)
        : ((listToCompare.first['price'] as num?)?.toInt() ?? 0);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (sheetCtx) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  exactMatches.length > 1
                      ? 'مقارنة أسعار: ${target['name']}'
                      : 'مقارنة أسعار فئة: $targetCategory',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'أقل سعر متوفر: $lowestPrice ج.س',
                  style: const TextStyle(
                    color: Colors.teal,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Divider(height: 18),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: listToCompare.length,
                    separatorBuilder: (_, __) => const Divider(height: 10),
                    itemBuilder: (_, idx) {
                      final item = listToCompare[idx];
                      final price = (item['price'] as num?)?.toInt() ?? 0;
                      final diff = price - lowestPrice;
                      final isCheapest = idx == 0;
                      final dist = _formatDistanceKm(item);

                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${item['shopName']} (${item['city']})',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            Text(
                              '$price ج.س',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: isCheapest
                                    ? Colors.green[700]
                                    : Colors.teal,
                              ),
                            ),
                          ],
                        ),
                        subtitle: Text(
                          isCheapest
                              ? 'الأقل سعراً${dist != null ? ' • $dist' : ''}'
                              : 'أعلى بـ +$diff ج.س عن الأقل${dist != null ? ' • $dist' : ''}',
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.chat, color: Colors.green),
                          onPressed: () {
                            final phone =
                                (item['phone'] ?? '249912345678').toString();
                            Navigator.pop(sheetCtx);
                            _openWhatsApp(
                              phone,
                              'مرحباً ${item['shopName']}، أستفسر عن سعر (${item['name']}) المعروض بـ $price ج.س.',
                            );
                          },
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showPaymentDialog(BuildContext context, ProductMap product) {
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
                            .map(
                              (m) => DropdownMenuItem(value: m, child: Text(m)),
                            )
                            .toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setStateDialog(() => selectedMethod = val);
                          }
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
                      final orderRecord = {
                        'productName': product['name'],
                        'shopName': product['shopName'],
                        'price': product['price'],
                        'customerPhone': phoneCtrl.text.trim(),
                        'paymentMethod': selectedMethod,
                        'transactionId': txCtrl.text.trim(),
                        'status': 'قيد المراجعة',
                        'date': DateTime.now().toString().substring(0, 16),
                      };

                      await _saveLocalOrder(orderRecord);

                      if (widget.firebaseReady) {
                        await FirebaseFirestore.instance.collection('orders').add({
                          ...orderRecord,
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

  List<ProductMap> _applyFilters(List<ProductMap> source) {
    final normQuery = _normalizeArabic(_searchQuery);

    final filtered = source.where((item) {
      final id = (item['id'] ?? item['name']).toString();
      if (_onlyFavorites && !_favorites.contains(id)) return false;

      if (_selectedCity != 'الكل' && (item['city'] ?? '') != _selectedCity) {
        return false;
      }
      if (_selectedCategory != 'الكل' &&
          (item['category'] ?? 'متنوع') != _selectedCategory) {
        return false;
      }

      if (normQuery.isNotEmpty) {
        final name = _normalizeArabic((item['name'] ?? '').toString());
        final shop = _normalizeArabic((item['shopName'] ?? '').toString());
        final area = _normalizeArabic((item['area'] ?? '').toString());
        final city = _normalizeArabic((item['city'] ?? '').toString());
        if (!name.contains(normQuery) &&
            !shop.contains(normQuery) &&
            !area.contains(normQuery) &&
            !city.contains(normQuery)) {
          return false;
        }
      }
      return true;
    }).toList();

    if (_sortMode == 'price_asc') {
      filtered.sort((a, b) {
        final pa = (a['price'] as num?)?.toInt() ?? 0;
        final pb = (b['price'] as num?)?.toInt() ?? 0;
        return pa.compareTo(pb);
      });
    } else if (_sortMode == 'price_desc') {
      filtered.sort((a, b) {
        final pa = (a['price'] as num?)?.toInt() ?? 0;
        final pb = (b['price'] as num?)?.toInt() ?? 0;
        return pb.compareTo(pa);
      });
    } else if (_sortMode == 'nearest' && _userPosition != null) {
      filtered.sort((a, b) {
        final dA = _distanceMeters(a) ?? 999999999;
        final dB = _distanceMeters(b) ?? 999999999;
        return dA.compareTo(dB);
      });
    }

    return filtered;
  }

  Widget _buildProductCard(ProductMap data, List<ProductMap> allProducts) {
    final id = (data['id'] ?? data['name']).toString();
    final isFav = _favorites.contains(id);
    final lat = (data['latitude'] as num?)?.toDouble() ?? 15.5007;
    final lng = (data['longitude'] as num?)?.toDouble() ?? 32.5599;
    final distText = _formatDistanceKm(data);
    final areaText = (data['area'] ?? '').toString();
    final locationLabel = areaText.isEmpty
        ? '${data['shopName']} - ${data['city']}'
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
                  onPressed: () =>
                      _showPriceComparisonSheet(context, data, allProducts),
                  icon: const Icon(Icons.compare_arrows, color: Colors.blue),
                  label: const Text('قارن الأسعار'),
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
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCatalogTab() {
    final combinedDemo = [..._localProducts, ..._defaultProducts];

    return Column(
      children: [
        if (!widget.firebaseReady)
          Container(
            width: double.infinity,
            color: Colors.amber.shade100,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: const Text(
              'وضع المعاينة: أضف مفاتيح Firebase في أعلى main.dart لتفعيل قاعدة البيانات السحابية.',
              style: TextStyle(fontSize: 12),
              textAlign: TextAlign.center,
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchCtrl,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: 'بحث سريع: منتج، متجر، حي، مدينة...',
                    prefixIcon: const Icon(Icons.bolt, color: Colors.teal),
                    suffixIcon: _searchQuery.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() => _searchQuery = '');
                            },
                          ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    filled: true,
                    fillColor: Colors.grey[100],
                    contentPadding: const EdgeInsets.symmetric(vertical: 0),
                  ),
                  onChanged: (v) => setState(() => _searchQuery = v),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filledTonal(
                tooltip: 'ترتيب حسب الأقرب إليك',
                onPressed: () => _acquireCurrentPosition(),
                icon: const Icon(Icons.my_location),
              ),
              IconButton.filledTonal(
                tooltip: 'المفضلة',
                onPressed: () => setState(() => _onlyFavorites = !_onlyFavorites),
                icon: Icon(
                  _onlyFavorites ? Icons.favorite : Icons.favorite_border,
                  color: _onlyFavorites ? Colors.red : null,
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 38,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              ChoiceChip(
                label: const Text('الأقل سعراً'),
                selected: _sortMode == 'price_asc',
                onSelected: (_) => setState(
                  () =>
                      _sortMode = _sortMode == 'price_asc' ? 'default' : 'price_asc',
                ),
              ),
              const SizedBox(width: 6),
              ChoiceChip(
                label: const Text('الأعلى سعراً'),
                selected: _sortMode == 'price_desc',
                onSelected: (_) => setState(
                  () => _sortMode =
                      _sortMode == 'price_desc' ? 'default' : 'price_desc',
                ),
              ),
              const SizedBox(width: 6),
              ChoiceChip(
                label: const Text('الأقرب موقعاً'),
                selected: _sortMode == 'nearest',
                onSelected: (_) => _acquireCurrentPosition(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        SizedBox(
          height: 38,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            itemCount: _cities.length,
            separatorBuilder: (_, __) => const SizedBox(width: 6),
            itemBuilder: (context, idx) {
              final city = _cities[idx];
              return ChoiceChip(
                label: Text(city),
                selected: _selectedCity == city,
                onSelected: (_) => setState(() => _selectedCity = city),
              );
            },
          ),
        ),
        const SizedBox(height: 4),
        SizedBox(
          height: 38,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            itemCount: _categories.length,
            separatorBuilder: (_, __) => const SizedBox(width: 6),
            itemBuilder: (context, idx) {
              final cat = _categories[idx];
              return FilterChip(
                label: Text(cat),
                selected: _selectedCategory == cat,
                onSelected: (_) => setState(() => _selectedCategory = cat),
              );
            },
          ),
        ),
        const SizedBox(height: 4),
        Expanded(
          child: widget.firebaseReady
              ? StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('products')
                      .snapshots(),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final docs = snapshot.data?.docs ?? [];
                    final items = docs.map((d) {
                      final map = ProductMap.from(d.data() as Map);
                      map['id'] = d.id;
                      return map;
                    }).toList();
                    final list = _applyFilters(items);
                    if (list.isEmpty) {
                      return const Center(child: Text('لا توجد نتائج مطابقة'));
                    }
                    return ListView.builder(
                      itemCount: list.length,
                      itemBuilder: (context, i) =>
                          _buildProductCard(list[i], items),
                    );
                  },
                )
              : Builder(
                  builder: (context) {
                    final list = _applyFilters(combinedDemo);
                    if (list.isEmpty) {
                      return const Center(child: Text('لا توجد نتائج مطابقة'));
                    }
                    return ListView.builder(
                      itemCount: list.length,
                      itemBuilder: (context, i) =>
                          _buildProductCard(list[i], combinedDemo),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildMerchantTab() {
    final nameCtrl = TextEditingController();
    final priceCtrl = TextEditingController();
    final shopCtrl = TextEditingController();
    final areaCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    String city = 'بورتسودان';
    String category = 'طاقة شمسية';
    double? lat;
    double? lng;
    bool saving = false;

    return StatefulBuilder(
      builder: (ctx, setMerchantState) {
        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'إضافة منتج جديد وتحديد موقع المتجر',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'اسم المنتج',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: priceCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'السعر بالجنيه السوداني',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: shopCtrl,
                decoration: const InputDecoration(
                  labelText: 'اسم المتجر',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: city,
                decoration: const InputDecoration(
                  labelText: 'المدينة / الولاية',
                  border: OutlineInputBorder(),
                ),
                items: _cities
                    .where((c) => c != 'الكل')
                    .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setMerchantState(() => city = v);
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: areaCtrl,
                decoration: const InputDecoration(
                  labelText: 'الحي أو السوق (مثال: السوق الكبير)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: category,
                decoration: const InputDecoration(
                  labelText: 'الفئة',
                  border: OutlineInputBorder(),
                ),
                items: _categories
                    .where((c) => c != 'الكل')
                    .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setMerchantState(() => category = v);
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'رقم واتساب المتجر (مثال: 2499xxxxxxxx)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () async {
                  final pos = await _acquireCurrentPosition();
                  if (pos != null) {
                    setMerchantState(() {
                      lat = pos.latitude;
                      lng = pos.longitude;
                    });
                  }
                },
                icon: const Icon(Icons.gps_fixed),
                label: Text(
                  lat == null
                      ? 'التقاط إحداثيات موقع المحل تلقائياً (GPS)'
                      : 'تم تحديد الموقع (${lat!.toStringAsFixed(4)}, ${lng!.toStringAsFixed(4)})',
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: saving
                    ? null
                    : () async {
                        if (nameCtrl.text.trim().isEmpty ||
                            priceCtrl.text.trim().isEmpty ||
                            shopCtrl.text.trim().isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'يرجى إدخال اسم المنتج والسعر واسم المتجر',
                              ),
                            ),
                          );
                          return;
                        }
                        setMerchantState(() => saving = true);
                        final productData = {
                          'id': 'local_${DateTime.now().millisecondsSinceEpoch}',
                          'name': nameCtrl.text.trim(),
                          'price': int.tryParse(priceCtrl.text.trim()) ?? 0,
                          'shopName': shopCtrl.text.trim(),
                          'city': city,
                          'area': areaCtrl.text.trim(),
                          'category': category,
                          'phone': phoneCtrl.text.trim().isEmpty
                              ? '249912345678'
                              : phoneCtrl.text.trim(),
                          'latitude': lat ?? 15.5007,
                          'longitude': lng ?? 32.5599,
                        };

                        if (widget.firebaseReady) {
                          await FirebaseFirestore.instance
                              .collection('products')
                              .add(productData);
                        } else {
                          await _saveLocalProduct(productData);
                        }

                        if (mounted) {
                          setMerchantState(() => saving = false);
                          nameCtrl.clear();
                          priceCtrl.clear();
                          areaCtrl.clear();
                          setState(() => _currentIndex = 0);
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('تمت إضافة المنتج بنجاح')),
                          );
                        }
                      },
                icon: const Icon(Icons.add_business),
                label: Text(saving ? 'جاري الحفظ...' : 'نشر المنتج'),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildOrdersTab() {
    if (_localOrders.isEmpty) {
      return const Center(
        child: Text('لا توجد طلبات مسجلة بعد على هذا الجهاز'),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: _localOrders.length,
      itemBuilder: (context, index) {
        final order = _localOrders[index];
        final tx = (order['transactionId'] ?? '').toString();
        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: ListTile(
            leading: const Icon(Icons.receipt_long, color: Colors.teal),
            title: Text(
              '${order['productName']} (${order['price']} ج.س)',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: Text(
              'المتجر: ${order['shopName']}\n'
              'الدفع: ${order['paymentMethod']}${tx.isNotEmpty ? ' • إشعار: $tx' : ''}\n'
              'الحالة: ${order['status']} • ${order['date'] ?? ''}',
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final tabs = [
      _buildCatalogTab(),
      _buildMerchantTab(),
      _buildOrdersTab(),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'وين ألقاها - السودان',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
      ),
      body: tabs[_currentIndex],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (idx) => setState(() => _currentIndex = idx),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.search),
            label: 'البحث والمنتجات',
          ),
          NavigationDestination(
            icon: Icon(Icons.storefront),
            label: 'إضافة منتج',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long),
            label: 'طلباتي',
          ),
        ],
      ),
    );
  }
}
