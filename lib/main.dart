import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:url_launcher/url_launcher.dart';

// ضع بيانات مشروعك من لوحة تحكم Firebase هنا لاحقاً للاتصال بقاعدة البيانات الحية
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
        child: HomeScreen(firebaseReady: firebaseReady),
      ),
    );
  }
}

class HomeScreen extends StatefulWidget {
  final bool firebaseReady;
  const HomeScreen({super.key, required this.firebaseReady});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String searchQuery = '';

  // بيانات تجريبية تظهر عند عدم ربط Firebase بعد
  final List<Map<String, dynamic>> _demoProducts = [
    {
      'name': 'بطارية طاقة شمسية 150 أمبير',
      'price': 350000,
      'shopName': 'معرض النيل للطاقة',
      'city': 'بورتسودان - السوق الكبير',
      'latitude': 19.6158,
      'longitude': 37.2164,
    },
    {
      'name': 'شاحن أصلي سريع USB-C',
      'price': 28000,
      'shopName': 'مركز النخبة للجوالات',
      'city': 'عطبرة - شارع الجمهورية',
      'latitude': 17.7022,
      'longitude': 33.9864,
    },
    {
      'name': 'جهاز قياس ضغط رقمي',
      'price': 65000,
      'shopName': 'صيدلية الشفاء',
      'city': 'دنقلا - السوق',
      'latitude': 19.1698,
      'longitude': 30.4749,
    },
  ];

  // فتح موقع المحل مباشرة عبر خرائط قوقل
  Future<void> _openMap(double lat, double lng) async {
    final Uri googleMapsUrl =
        Uri.parse('https://www.google.com/maps/search/?api=1&query=$lat,$lng');
    try {
      final launched = await launchUrl(
        googleMapsUrl,
        mode: LaunchMode.externalApplication,
      );
      if (!launched && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذر فتح تطبيق الخرائط')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('لا يوجد تطبيق خرائط متاح على الجهاز')),
        );
      }
    }
  }

  // نافذة الدفع المحلي (بنكك / فوري / كاش)
  void _showPaymentDialog(BuildContext context, Map<String, dynamic> product) {
    String selectedMethod = 'بنكك (Bankak)';
    final TextEditingController transactionController = TextEditingController();
    final TextEditingController phoneController = TextEditingController();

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
                      const SizedBox(height: 12),
                      TextField(
                        controller: phoneController,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                          labelText: 'رقم هاتفك / واتساب للتواصل',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text('اختر وسيلة الدفع:'),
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
                          if (val != null) {
                            setStateDialog(() => selectedMethod = val);
                          }
                        },
                      ),
                      if (selectedMethod != 'الدفع عند الاستلام') ...[
                        const SizedBox(height: 8),
                        const Text(
                          'حول المبلغ لحساب المتجر رقم: 1234567\nثم أدخل رقم الإشعار أدناه:',
                          style: TextStyle(fontSize: 12, color: Colors.black54),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: transactionController,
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
                  ElevatedButton(
                    onPressed: () async {
                      if (widget.firebaseReady) {
                        await FirebaseFirestore.instance.collection('orders').add({
                          'productName': product['name'],
                          'shopName': product['shopName'],
                          'price': product['price'],
                          'customerPhone': phoneController.text.trim(),
                          'paymentMethod': selectedMethod,
                          'transactionId': transactionController.text.trim(),
                          'status': 'قيد المراجعة',
                          'timestamp': FieldValue.serverTimestamp(),
                        });
                      }
                      if (dialogContext.mounted) {
                        Navigator.pop(dialogContext);
                      }
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              widget.firebaseReady
                                  ? 'تم إرسال طلبك بنجاح! سنتواصل معك للتأكيد.'
                                  : 'تمت محاكاة الطلب بنجاح (أضف مفاتيح Firebase للحفظ الفعلي).',
                            ),
                          ),
                        );
                      }
                    },
                    child: const Text('تأكيد الطلب'),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildProductCard(Map<String, dynamic> data) {
    final double lat = (data['latitude'] as num?)?.toDouble() ?? 15.5007;
    final double lng = (data['longitude'] as num?)?.toDouble() ?? 32.5599;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(Icons.store, size: 18, color: Colors.grey),
                const SizedBox(width: 5),
                Expanded(
                  child: Text('${data['shopName']} - ${data['city']}'),
                ),
              ],
            ),
            const Divider(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                OutlinedButton.icon(
                  onPressed: () => _openMap(lat, lng),
                  icon: const Icon(Icons.location_on, color: Colors.red),
                  label: const Text('موقع المحل'),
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

  Widget _buildListBody() {
    if (!widget.firebaseReady) {
      final filtered = _demoProducts.where((item) {
        return item['name']
            .toString()
            .toLowerCase()
            .contains(searchQuery.toLowerCase());
      }).toList();

      if (filtered.isEmpty) {
        return const Center(child: Text('لم يتم العثور على هذا المنتج'));
      }
      return ListView.builder(
        itemCount: filtered.length,
        itemBuilder: (context, i) => _buildProductCard(filtered[i]),
      );
    }

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('products').snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (!snapshot.hasData ||
            snapshot.data!.docs.isEmpty) {
          return const Center(child: Text('لا توجد منتجات مضافة حالياً'));
        }

        final products = snapshot.data!.docs.where((doc) {
          final name = doc['name'].toString().toLowerCase();
          return name.contains(searchQuery.toLowerCase());
        }).toList();

        if (products.isEmpty) {
          return const Center(child: Text('لم يتم العثور على هذا المنتج'));
        }

        return ListView.builder(
          itemCount: products.length,
          itemBuilder: (context, index) {
            final data = products[index].data() as Map<String, dynamic>;
            return _buildProductCard(data);
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'وين ألقاها - السودان',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
      ),
      body: Column(
        children: [
          if (!widget.firebaseReady)
            Container(
              width: double.infinity,
              color: Colors.amber.shade100,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: const Text(
                'وضع المعاينة التجريبي: أضف مفاتيح Firebase في main.dart للاتصال المباشر.',
                style: TextStyle(fontSize: 12),
                textAlign: TextAlign.center,
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(12.0),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'ابحث عن أي منتج (مثال: بطارية، شاحن، دواء)...',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                filled: true,
                fillColor: Colors.grey[100],
              ),
              onChanged: (value) {
                setState(() {
                  searchQuery = value.trim();
                });
              },
            ),
          ),
          Expanded(child: _buildListBody()),
        ],
      ),
    );
  }
}
