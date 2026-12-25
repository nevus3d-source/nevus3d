import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import 'package:model_viewer_plus/model_viewer_plus.dart';

void main() {
  runApp(const Nevus3D());
}

// ======================================================
// CONFIGURACIÓN GENERAL
// ======================================================

const String whatsappNumber = '593983476533';
const String productsApiUrl =
    'https://script.google.com/macros/s/AKfycbwhFmXZMAsQvtknLGqHDhqbXsniOGaluc0D-acIv0aops4XqFjTNXO_gAFsFJ5pQRqv/exec';
const String contactPhoneDisplay = '098 347 6533';
const String contactPhoneDial = '0983476533';

const Color backgroundColor = Color(0xFFFAF7F3);
const Color primaryColor = Color(0xFFBD817C);
const Color darkColor = Color(0xFF302B2A);
const Color softPink = Color(0xFFF0DFDA);

// ======================================================
// MODELO DE PRODUCTOS
// ======================================================

class Product {
  final String id;
  final String name;
  final String category;
  final String description;
  final double height;
  final double length;
  final double width;
  final double unitPrice;
  final double dozenPrice;
  final String imageUrl;
  final IconData icon;
  final Color color;
  final bool featured;
  final bool active;

  const Product({
    required this.id,
    required this.name,
    required this.category,
    required this.description,
    this.height = 0,
    this.length = 0,
    this.width = 0,
    required this.unitPrice,
    required this.dozenPrice,
    required this.imageUrl,
    required this.icon,
    required this.color,
    this.featured = false,
    this.active = true,
  });

  factory Product.fromJson(Map<String, dynamic> json) {
    final category = (json['categoria'] ?? '').toString();
    final visual = _categoryVisual(category);

    return Product(
      id: (json['id'] ?? '').toString(),
      name: (json['nombre'] ?? '').toString(),
      category: category,
      description: (json['descripcion'] ?? '').toString(),
      imageUrl: _normalizeDriveImageUrl((json['imagen'] ?? '').toString()),
      unitPrice: _toDouble(json['precio_unidad']),
      dozenPrice: _toDouble(json['precio_docena']),
      featured: _toBool(json['destacado']),
      active: _toBool(json['activo']),
      icon: visual.$1,
      color: visual.$2,
    );
  }
}

double _toDouble(dynamic value) =>
    value is num ? value.toDouble() : double.tryParse('$value') ?? 0;

bool _toBool(dynamic value) {
  if (value is bool) return value;
  final normalized = value.toString().trim().toLowerCase();

  return normalized == 'true' ||
      normalized == 'si' ||
      normalized == 'sí' ||
      normalized == '1';
}

String _normalizeDriveImageUrl(String rawUrl) {
  final raw = rawUrl.trim();
  if (raw.isEmpty) return '';

  final uri = Uri.tryParse(raw);

  if (uri == null || !uri.host.toLowerCase().contains('drive.google.com')) {
    return raw;
  }

  String? fileId = uri.queryParameters['id'];
  final segments = uri.pathSegments;

  if ((fileId == null || fileId.isEmpty) && segments.contains('d')) {
    final index = segments.indexOf('d');

    if (index + 1 < segments.length) {
      fileId = segments[index + 1];
    }
  }

  if (fileId == null || fileId.isEmpty) return raw;

  return 'https://drive.google.com/thumbnail?id=${Uri.encodeComponent(fileId)}&sz=w1200';
}

(IconData, Color) _categoryVisual(String category) {
  switch (category.toLowerCase()) {
    case 'figuras':
      return (Icons.toys_rounded, const Color(0xFFE8D6D0));
    case 'llaveros':
      return (Icons.key_rounded, const Color(0xFFE6DCEB));
    case 'decoración':
    case 'decoracion':
      return (Icons.local_florist_rounded, const Color(0xFFDCE6D9));
    case 'accesorios':
      return (Icons.inventory_2_rounded, const Color(0xFFD9E3EC));
    default:
      return (Icons.view_in_ar_rounded, const Color(0xFFE8DCE0));
  }
}

// ======================================================
// APLICACIÓN
// ======================================================

class Nevus3D extends StatelessWidget {
  const Nevus3D({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'NEVUS3D | Impresión 3D',
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: 'Arial',
        scaffoldBackgroundColor: backgroundColor,
        colorScheme: ColorScheme.fromSeed(
          seedColor: primaryColor,
          surface: backgroundColor,
        ),
      ),
      home: const HomePage(),
    );
  }
}

// ======================================================
// PÁGINA PRINCIPAL
// ======================================================

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  String selectedCategory = 'Todos';
  String searchText = '';
  List<Product> products = [];
  bool isLoadingProducts = true;
  String? productsError;

  final TextEditingController searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  final GlobalKey _productsKey = GlobalKey();
  final GlobalKey _aboutKey = GlobalKey();
  final GlobalKey _contactKey = GlobalKey();

  List<String> get categories {
    final values = products.map((product) => product.category).toSet().toList()
      ..sort();

    return ['Todos', ...values];
  }

  @override
  void initState() {
    super.initState();
    _loadProducts();
  }

  Future<void> _loadProducts() async {
    try {
      final response = await http
          .get(Uri.parse(productsApiUrl))
          .timeout(const Duration(seconds: 20));

      if (response.statusCode != 200) {
        throw Exception('La API respondió con código ${response.statusCode}.');
      }

      final decoded = jsonDecode(response.body) as Map<String, dynamic>;

      if (decoded['success'] != true) {
        throw Exception(
          decoded['error'] ?? 'No se pudieron cargar los productos.',
        );
      }

      final rows = decoded['productos'] as List<dynamic>? ?? [];

      final loaded = rows
          .whereType<Map<String, dynamic>>()
          .map(Product.fromJson)
          .where(
            (product) =>
                product.active &&
                product.id.isNotEmpty &&
                product.name.isNotEmpty,
          )
          .toList();

      if (!mounted) return;

      setState(() {
        products = loaded;
        isLoadingProducts = false;
        productsError = null;

        if (!categories.contains(selectedCategory)) {
          selectedCategory = 'Todos';
        }
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        isLoadingProducts = false;
        productsError = error.toString();
      });
    }
  }

  List<Product> get filteredProducts {
    return products.where((product) {
      final matchesCategory =
          selectedCategory == 'Todos' || product.category == selectedCategory;

      final matchesSearch = product.name.toLowerCase().contains(
        searchText.toLowerCase(),
      );

      return matchesCategory && matchesSearch;
    }).toList();
  }

  @override
  void dispose() {
    searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void openProduct(Product product) {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) => ProductDetailsDialog(product: product),
    );
  }

  Future<void> _scrollToSection(GlobalKey key) async {
    final targetContext = key.currentContext;
    if (targetContext == null) return;

    await Scrollable.ensureVisible(
      targetContext,
      duration: const Duration(milliseconds: 650),
      curve: Curves.easeInOutCubic,
      alignment: 0,
    );
  }

  void scrollToProducts() {
    setState(() {
      selectedCategory = 'Todos';
      searchText = '';
      searchController.clear();
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollToSection(_productsKey);
    });
  }

  void _handleNavigation(String section) {
    switch (section) {
      case 'Inicio':
        if (_scrollController.hasClients) {
          _scrollController.animateTo(
            0,
            duration: const Duration(milliseconds: 650),
            curve: Curves.easeInOutCubic,
          );
        }
        break;

      case 'Productos':
        scrollToProducts();
        break;

      case 'Nosotros':
        _scrollToSection(_aboutKey);
        break;

      case 'Contacto':
        _scrollToSection(_contactKey);
        break;
    }
  }

  Future<void> _callPhone() async {
    final uri = Uri(scheme: 'tel', path: contactPhoneDial);
    await launchUrl(uri);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: CustomScrollView(
        controller: _scrollController,
        slivers: [
          SliverPersistentHeader(
            pinned: true,
            delegate: _PinnedHeaderDelegate(child: _buildHeader(), height: 88),
          ),
          SliverToBoxAdapter(child: _buildHero()),
          SliverToBoxAdapter(child: _buildBenefits()),
          SliverToBoxAdapter(
            child: KeyedSubtree(
              key: _productsKey,
              child: _buildCatalogHeader(),
            ),
          ),
          SliverToBoxAdapter(child: _buildFilters()),
          _buildProductGrid(),
          SliverToBoxAdapter(
            child: KeyedSubtree(key: _aboutKey, child: _buildAboutSection()),
          ),
          SliverToBoxAdapter(child: _buildCustomSection()),
          SliverToBoxAdapter(
            child: KeyedSubtree(
              key: _contactKey,
              child: _buildContactSection(),
            ),
          ),
          SliverToBoxAdapter(child: _buildFooter()),
        ],
      ),
    );
  }

  // ----------------------------------------------------
  // NAVEGACIÓN
  // ----------------------------------------------------

  Widget _buildHeader() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final mobile = constraints.maxWidth < 650;

        return Container(
          padding: EdgeInsets.symmetric(
            horizontal: mobile ? 20 : 65,
            vertical: 20,
          ),
          decoration: const BoxDecoration(
            color: backgroundColor,
            border: Border(bottom: BorderSide(color: Color(0xFFECE4DE))),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.change_history_rounded,
                color: primaryColor,
                size: 32,
              ),
              const SizedBox(width: 8),
              const Text(
                'NEVUS',
                style: TextStyle(
                  fontSize: 23,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 2,
                  color: darkColor,
                ),
              ),
              const Text(
                '3D',
                style: TextStyle(
                  fontSize: 23,
                  fontWeight: FontWeight.w900,
                  color: primaryColor,
                ),
              ),
              const Spacer(),
              if (!mobile) ...[
                _navItem('Inicio', () => _handleNavigation('Inicio')),
                _navItem('Productos', () => _handleNavigation('Productos')),
                _navItem('Nosotros', () => _handleNavigation('Nosotros')),
                _navItem('Contacto', () => _handleNavigation('Contacto')),
              ] else
                PopupMenuButton<String>(
                  icon: const Icon(Icons.menu_rounded, color: darkColor),
                  onSelected: _handleNavigation,
                  itemBuilder: (context) => [
                    const PopupMenuItem(value: 'Inicio', child: Text('Inicio')),
                    const PopupMenuItem(
                      value: 'Productos',
                      child: Text('Productos'),
                    ),
                    const PopupMenuItem(
                      value: 'Nosotros',
                      child: Text('Nosotros'),
                    ),
                    const PopupMenuItem(
                      value: 'Contacto',
                      child: Text('Contacto'),
                    ),
                  ],
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _navItem(String text, VoidCallback action) {
    return TextButton(
      onPressed: action,
      child: Text(
        text,
        style: const TextStyle(color: darkColor, fontWeight: FontWeight.w600),
      ),
    );
  }

  // ----------------------------------------------------
  // HERO - PORTADA CON MODELO 3D INTERACTIVO
  // ----------------------------------------------------

  Widget _buildHero() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final mobile = constraints.maxWidth < 750;

        final textContent = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.8),
                borderRadius: BorderRadius.circular(30),
              ),
              child: const Text(
                'CREATIVIDAD EN TRES DIMENSIONES',
                style: TextStyle(
                  color: primaryColor,
                  fontWeight: FontWeight.bold,
                  fontSize: 11,
                  letterSpacing: 1,
                ),
              ),
            ),
            const SizedBox(height: 25),
            Text(
              'Ideas que toman\nforma en 3D.',
              style: TextStyle(
                color: darkColor,
                fontSize: mobile ? 40 : 59,
                height: 1.08,
                fontWeight: FontWeight.w900,
                letterSpacing: -1.5,
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Descubre productos únicos fabricados con '
              'impresión 3D. Diseños creativos, accesorios '
              'y piezas especiales creadas para ti.',
              style: TextStyle(
                color: Color(0xFF665957),
                fontSize: 16,
                height: 1.7,
              ),
            ),
            const SizedBox(height: 28),
            ElevatedButton(
              onPressed: scrollToProducts,
              style: ElevatedButton.styleFrom(
                backgroundColor: darkColor,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 27,
                  vertical: 19,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                elevation: 0,
              ),
              child: const Text(
                'EXPLORAR PRODUCTOS  →',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.7,
                ),
              ),
            ),
            const SizedBox(height: 22),
            const Row(
              children: [
                Icon(Icons.touch_app_rounded, color: primaryColor, size: 19),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Gira y explora nuestro modelo 3D',
                    style: TextStyle(
                      color: Color(0xFF806B67),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ],
        );

        final modelContent = Container(
          width: double.infinity,
          height: mobile ? 360 : 490,
          decoration: BoxDecoration(
            color: const Color(0xFFE9D2CB),
            borderRadius: BorderRadius.circular(25),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF8F625B).withOpacity(0.13),
                blurRadius: 35,
                offset: const Offset(0, 18),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              Positioned.fill(
                child: ModelViewer(
                  src: 'assets/models/nevus3d.glb',
                  alt: 'Modelo 3D de NEVUS3D',
                  backgroundColor: const Color(0xFFE9D2CB),
                  autoRotate: true,
                  autoRotateDelay: 0,
                  rotationPerSecond: '25deg',
                  cameraControls: true,
                  disableZoom: false,
                  ar: false,
                  shadowIntensity: 1.2,
                  shadowSoftness: 0.9,
                  exposure: 1.1,
                  cameraOrbit: '0deg 75deg 105%',
                  fieldOfView: '30deg',
                ),
              ),
              Positioned(
                top: 18,
                left: 18,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 13,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.85),
                    borderRadius: BorderRadius.circular(25),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.view_in_ar_rounded,
                        size: 15,
                        color: primaryColor,
                      ),
                      SizedBox(width: 6),
                      Text(
                        'EXPERIENCIA 3D',
                        style: TextStyle(
                          color: darkColor,
                          fontWeight: FontWeight.bold,
                          fontSize: 10,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                bottom: 17,
                right: 17,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.8),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.threed_rotation_rounded,
                        size: 15,
                        color: primaryColor,
                      ),
                      SizedBox(width: 6),
                      Text(
                        '360°',
                        style: TextStyle(
                          color: darkColor,
                          fontWeight: FontWeight.bold,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );

        return Container(
          margin: EdgeInsets.all(mobile ? 15 : 35),
          padding: EdgeInsets.all(mobile ? 20 : 45),
          decoration: BoxDecoration(
            color: softPink,
            borderRadius: BorderRadius.circular(28),
          ),
          child: mobile
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    textContent,
                    const SizedBox(height: 28),
                    modelContent,
                  ],
                )
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(flex: 5, child: textContent),
                    const SizedBox(width: 25),
                    Expanded(flex: 6, child: modelContent),
                  ],
                ),
        );
      },
    );
  }

  // ----------------------------------------------------
  // BENEFICIOS
  // ----------------------------------------------------

  Widget _buildBenefits() {
    final benefits = [
      [Icons.precision_manufacturing_rounded, 'Impresión 3D'],
      [Icons.palette_outlined, 'Diseños creativos'],
      [Icons.card_giftcard_rounded, 'Productos únicos'],
    ];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 25, vertical: 25),
      child: Wrap(
        alignment: WrapAlignment.spaceEvenly,
        spacing: 30,
        runSpacing: 25,
        children: benefits.map((benefit) {
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(benefit[0] as IconData, color: primaryColor, size: 27),
              const SizedBox(width: 10),
              Text(
                benefit[1] as String,
                style: const TextStyle(
                  color: darkColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          );
        }).toList(),
      ),
    );
  }

  // ----------------------------------------------------
  // TÍTULO DEL CATÁLOGO
  // ----------------------------------------------------

  Widget _buildCatalogHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(25, 55, 25, 20),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final mobile = constraints.maxWidth < 600;

          const heading = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'NUESTRO CATÁLOGO',
                style: TextStyle(
                  color: primaryColor,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 2,
                  fontSize: 12,
                ),
              ),
              SizedBox(height: 8),
              Text(
                'Explora nuestros productos',
                style: TextStyle(
                  color: darkColor,
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          );

          final searchField = SizedBox(
            width: mobile ? double.infinity : 260,
            child: TextField(
              controller: searchController,
              onChanged: (value) {
                setState(() => searchText = value);
              },
              decoration: InputDecoration(
                hintText: 'Buscar producto...',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.all(15),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          );

          if (mobile) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [heading, const SizedBox(height: 20), searchField],
            );
          }

          return Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              const Expanded(child: heading),
              searchField,
            ],
          );
        },
      ),
    );
  }

  // ----------------------------------------------------
  // FILTROS
  // ----------------------------------------------------

  Widget _buildFilters() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 25, vertical: 15),
      child: Wrap(
        spacing: 10,
        runSpacing: 10,
        children: categories.map((category) {
          final selected = selectedCategory == category;

          return ChoiceChip(
            label: Text(category),
            selected: selected,
            onSelected: (_) {
              setState(() => selectedCategory = category);
            },
            selectedColor: primaryColor,
            backgroundColor: Colors.white,
            labelStyle: TextStyle(
              color: selected ? Colors.white : darkColor,
              fontWeight: FontWeight.w600,
            ),
            side: BorderSide.none,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(25),
            ),
          );
        }).toList(),
      ),
    );
  }

  // ----------------------------------------------------
  // PRODUCTOS
  // ----------------------------------------------------

  Widget _buildProductGrid() {
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 25, vertical: 15),
      sliver: isLoadingProducts
          ? const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.all(45),
                child: Center(
                  child: CircularProgressIndicator(color: primaryColor),
                ),
              ),
            )
          : productsError != null
          ? SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(35),
                child: Column(
                  children: [
                    const Icon(
                      Icons.cloud_off_rounded,
                      size: 38,
                      color: primaryColor,
                    ),
                    const SizedBox(height: 10),
                    const Text('No pudimos cargar el catálogo.'),
                    const SizedBox(height: 8),
                    Text(
                      productsError!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.black54,
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _loadProducts,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Reintentar'),
                    ),
                  ],
                ),
              ),
            )
          : filteredProducts.isEmpty
          ? const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.all(40),
                child: Center(child: Text('No encontramos productos.')),
              ),
            )
          : SliverLayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.crossAxisExtent;

                int columns = 4;

                if (width < 550) {
                  columns = 2;
                } else if (width < 1100) {
                  columns = 3;
                }

                return SliverGrid(
                  delegate: SliverChildBuilderDelegate((context, index) {
                    final product = filteredProducts[index];

                    return ProductCard(
                      product: product,
                      onTap: () => openProduct(product),
                    );
                  }, childCount: filteredProducts.length),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    crossAxisSpacing: 20,
                    mainAxisSpacing: 20,
                    childAspectRatio: width < 550 ? 0.72 : 0.78,
                  ),
                );
              },
            ),
    );
  }

  // ----------------------------------------------------
  // NOSOTROS
  // ----------------------------------------------------

  Widget _buildAboutSection() {
    return Container(
      margin: const EdgeInsets.fromLTRB(25, 45, 25, 25),
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(25),
        border: Border.all(color: const Color(0xFFECE4DE)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final mobile = constraints.maxWidth < 700;

          const story = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'SOMOS NEVUS3D',
                style: TextStyle(
                  color: primaryColor,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 2,
                  fontSize: 12,
                ),
              ),
              SizedBox(height: 12),
              Text(
                'Creatividad local que convierte ideas en realidad.',
                style: TextStyle(
                  color: darkColor,
                  fontSize: 27,
                  height: 1.2,
                  fontWeight: FontWeight.w900,
                ),
              ),
              SizedBox(height: 16),
              Text(
                'Somos un emprendimiento riobambeño apasionado por la '
                'innovación, el diseño y las posibilidades de la impresión 3D. '
                'Creamos productos originales y desarrollamos diseños '
                'personalizados para que cada idea tenga su propia forma.',
                style: TextStyle(
                  color: Color(0xFF665957),
                  height: 1.7,
                  fontSize: 15,
                ),
              ),
              SizedBox(height: 12),
              Text(
                'Ayudamos a empresas y emprendimientos a destacar su marca '
                'con artículos promocionales, identificadores, exhibidores y '
                'detalles que dan visibilidad a sus negocios. También '
                'elaboramos regalos, recuerdos y piezas personalizadas para '
                'celebrar momentos especiales o simplemente sorprender a '
                'alguien.',
                style: TextStyle(
                  color: Color(0xFF665957),
                  height: 1.7,
                  fontSize: 15,
                ),
              ),
              SizedBox(height: 12),
              Text(
                'Nos encanta escuchar tus ideas, trabajar contigo y cuidar '
                'cada detalle del proceso. Tú imaginas; en NEVUS3D buscamos '
                'la manera de hacerlo realidad, pieza a pieza.',
                style: TextStyle(
                  color: Color(0xFF665957),
                  height: 1.7,
                  fontSize: 15,
                ),
              ),
            ],
          );

          final visual = Container(
            width: double.infinity,
            height: mobile ? 180 : 260,
            decoration: BoxDecoration(
              color: softPink,
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Center(
              child: Icon(
                Icons.precision_manufacturing_rounded,
                color: Color(0xFFAD7771),
                size: 105,
              ),
            ),
          );

          if (mobile) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [story, const SizedBox(height: 25), visual],
            );
          }

          return Row(
            children: [
              const Expanded(flex: 6, child: story),
              const SizedBox(width: 30),
              Expanded(flex: 4, child: visual),
            ],
          );
        },
      ),
    );
  }

  // ----------------------------------------------------
  // CONTACTO
  // ----------------------------------------------------

  Widget _buildContactSection() {
    return Container(
      margin: const EdgeInsets.fromLTRB(25, 25, 25, 35),
      padding: const EdgeInsets.all(30),
      decoration: BoxDecoration(
        color: softPink,
        borderRadius: BorderRadius.circular(25),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final mobile = constraints.maxWidth < 650;

          const details = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'HABLEMOS DE TU IDEA',
                style: TextStyle(
                  color: primaryColor,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 2,
                  fontSize: 12,
                ),
              ),
              SizedBox(height: 10),
              Text(
                '¡Estamos listos para crear contigo!',
                style: TextStyle(
                  color: darkColor,
                  fontWeight: FontWeight.w900,
                  fontSize: 26,
                ),
              ),
              SizedBox(height: 12),
              Text(
                'Cuéntanos qué tienes en mente. Escríbenos para cotizar '
                'productos, solicitar un diseño personalizado o resolver '
                'cualquier duda. Será un gusto atenderte desde Riobamba.',
                style: TextStyle(color: Color(0xFF665957), height: 1.6),
              ),
              SizedBox(height: 18),
              Row(
                children: [
                  Icon(Icons.phone_rounded, color: primaryColor),
                  SizedBox(width: 10),
                  Text(
                    contactPhoneDisplay,
                    style: TextStyle(
                      color: darkColor,
                      fontWeight: FontWeight.bold,
                      fontSize: 17,
                    ),
                  ),
                ],
              ),
              SizedBox(height: 8),
              Row(
                children: [
                  Icon(Icons.location_on_outlined, color: primaryColor),
                  SizedBox(width: 10),
                  Text('Riobamba, Ecuador', style: TextStyle(color: darkColor)),
                ],
              ),
            ],
          );

          final actions = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ElevatedButton.icon(
                onPressed: sendCustomWhatsApp,
                icon: const Icon(Icons.chat_rounded),
                label: const Text('ESCRÍBENOS POR WHATSAPP'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF20B96A),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 18,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _callPhone,
                icon: const Icon(Icons.call_rounded),
                label: const Text('LLAMAR POR TELÉFONO'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: darkColor,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 18,
                  ),
                  side: const BorderSide(color: primaryColor),
                ),
              ),
            ],
          );

          if (mobile) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [details, const SizedBox(height: 25), actions],
            );
          }

          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const Expanded(child: details),
              const SizedBox(width: 30),
              SizedBox(width: 260, child: actions),
            ],
          );
        },
      ),
    );
  }

  // ----------------------------------------------------
  // PERSONALIZACIÓN
  // ----------------------------------------------------

  Widget _buildCustomSection() {
    return Container(
      margin: const EdgeInsets.all(25),
      padding: const EdgeInsets.all(30),
      decoration: BoxDecoration(
        color: const Color(0xFFECE3DD),
        borderRadius: BorderRadius.circular(25),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final mobile = constraints.maxWidth < 650;

          const information = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '¿TIENES UNA IDEA?',
                style: TextStyle(
                  color: primaryColor,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 2,
                ),
              ),
              SizedBox(height: 12),
              Text(
                '¡Podemos darle forma!',
                style: TextStyle(
                  color: darkColor,
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                ),
              ),
              SizedBox(height: 12),
              Text(
                'Consulta por productos personalizados y '
                'diseños especiales impresos en 3D.',
                style: TextStyle(color: Color(0xFF665957), height: 1.6),
              ),
            ],
          );

          final contactButton = ElevatedButton.icon(
            onPressed: sendCustomWhatsApp,
            icon: const Icon(Icons.message_rounded),
            label: const Text('CONSULTAR POR WHATSAPP'),
            style: ElevatedButton.styleFrom(
              backgroundColor: darkColor,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.all(20),
            ),
          );

          if (mobile) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                information,
                const SizedBox(height: 20),
                SizedBox(width: double.infinity, child: contactButton),
              ],
            );
          }

          return Row(
            children: [
              const Expanded(child: information),
              const SizedBox(width: 24),
              contactButton,
            ],
          );
        },
      ),
    );
  }

  // ----------------------------------------------------
  // PIE DE PÁGINA
  // ----------------------------------------------------

  Widget _buildFooter() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(35),
      color: darkColor,
      child: const Column(
        children: [
          Text(
            'NEVUS3D',
            style: TextStyle(
              color: Colors.white,
              fontSize: 27,
              fontWeight: FontWeight.w900,
              letterSpacing: 3,
            ),
          ),
          SizedBox(height: 10),
          Text(
            'Diseñando ideas, creando posibilidades.',
            style: TextStyle(color: Colors.white70),
            textAlign: TextAlign.center,
          ),
          SizedBox(height: 20),
          Text(
            '© 2026 NEVUS3D. Todos los derechos reservados.',
            style: TextStyle(color: Colors.white54, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

// ======================================================
// ENCABEZADO FIJO DURANTE EL SCROLL
// ======================================================

class _PinnedHeaderDelegate extends SliverPersistentHeaderDelegate {
  final Widget child;
  final double height;

  const _PinnedHeaderDelegate({required this.child, required this.height});

  @override
  double get minExtent => height;

  @override
  double get maxExtent => height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return SizedBox.expand(child: child);
  }

  @override
  bool shouldRebuild(covariant _PinnedHeaderDelegate oldDelegate) {
    return oldDelegate.child != child || oldDelegate.height != height;
  }
}

// ======================================================
// TARJETA DE PRODUCTO
// ======================================================

class ProductCard extends StatelessWidget {
  final Product product;
  final VoidCallback onTap;

  const ProductCard({super.key, required this.product, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: ProductImage(product: product, iconSize: 85),
                  ),
                  Positioned(
                    top: 12,
                    left: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        product.category,
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: darkColor,
                        ),
                      ),
                    ),
                  ),
                  if (product.featured)
                    Positioned(
                      top: 12,
                      right: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: primaryColor,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Text(
                          'DESTACADO',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: darkColor,
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    'Desde \$${product.unitPrice.toStringAsFixed(2)} / unidad',
                    style: const TextStyle(
                      color: primaryColor,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 9),
                  Row(
                    children: [
                      const Text(
                        'Ver detalles',
                        style: TextStyle(
                          color: darkColor,
                          fontWeight: FontWeight.w600,
                          fontSize: 11,
                        ),
                      ),
                      const Spacer(),
                      const Icon(
                        Icons.arrow_forward_rounded,
                        color: primaryColor,
                        size: 17,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ======================================================
// IMAGEN DEL PRODUCTO
// ======================================================

class ProductImage extends StatelessWidget {
  final Product product;
  final double iconSize;

  const ProductImage({super.key, required this.product, this.iconSize = 100});

  @override
  Widget build(BuildContext context) {
    if (product.imageUrl.isNotEmpty) {
      return Image.network(
        product.imageUrl,
        fit: BoxFit.contain,
        webHtmlElementStrategy: WebHtmlElementStrategy.prefer,
        errorBuilder: (context, error, stackTrace) {
          return _placeholder();
        },
      );
    }

    return _placeholder();
  }

  Widget _placeholder() {
    return Container(
      color: product.color,
      child: Center(
        child: Icon(
          product.icon,
          size: iconSize,
          color: const Color(0xFF92706D),
        ),
      ),
    );
  }
}

// ======================================================
// VENTANA DE DETALLES DEL PRODUCTO
// ======================================================

class ProductDetailsDialog extends StatefulWidget {
  final Product product;

  const ProductDetailsDialog({super.key, required this.product});

  @override
  State<ProductDetailsDialog> createState() => _ProductDetailsDialogState();
}

class _ProductDetailsDialogState extends State<ProductDetailsDialog> {
  int quantity = 1;

  Product get product => widget.product;

  double get total {
    final dozens = quantity ~/ 12;
    final remaining = quantity % 12;

    return (dozens * product.dozenPrice) + (remaining * product.unitPrice);
  }

  String get priceDescription {
    final dozens = quantity ~/ 12;
    final remaining = quantity % 12;

    if (dozens == 0) {
      return '$quantity × \$${product.unitPrice.toStringAsFixed(2)}';
    }

    if (remaining == 0) {
      return '$dozens docena(s) × '
          '\$${product.dozenPrice.toStringAsFixed(2)}';
    }

    return '$dozens docena(s) + $remaining unidad(es)';
  }

  Future<void> orderProduct() async {
    final message =
        '''
¡Hola, NEVUS3D! Quisiera realizar el siguiente pedido:

PRODUCTO: ${product.name}

DESCRIPCIÓN: ${product.description}

${product.height > 0 || product.length > 0 || product.width > 0 ? 'DIMENSIONES:\nAlto: ${product.height} cm\nLargo: ${product.length} cm\nAncho: ${product.width} cm\n\n' : ''}CANTIDAD: $quantity unidades

PRECIO POR UNIDAD: \$${product.unitPrice.toStringAsFixed(2)}
PRECIO POR DOCENA: \$${product.dozenPrice.toStringAsFixed(2)}

CÁLCULO: $priceDescription

TOTAL DEL PEDIDO: \$${total.toStringAsFixed(2)}

Quisiera confirmar la disponibilidad y proceder con mi pedido. ¡Gracias!
''';

    final uri = Uri.parse(
      'https://wa.me/$whatsappNumber?text=${Uri.encodeComponent(message)}',
    );

    try {
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);

      if (!opened && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo abrir WhatsApp.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Ocurrió un error al abrir WhatsApp.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: backgroundColor,
      insetPadding: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final mobile = MediaQuery.of(context).size.width < 700;

          return ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 850,
              maxHeight: MediaQuery.of(context).size.height * 0.9,
            ),
            child: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Align(
                      alignment: Alignment.topRight,
                      child: IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ),
                    if (mobile) ...[
                      ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: SizedBox(
                          width: double.infinity,
                          height: 230,
                          child: ProductImage(product: product, iconSize: 145),
                        ),
                      ),
                      const SizedBox(height: 22),
                      _buildInformation(),
                    ] else
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            flex: 5,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(20),
                              child: SizedBox(
                                width: double.infinity,
                                height: 340,
                                child: ProductImage(
                                  product: product,
                                  iconSize: 145,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 28),
                          Expanded(flex: 6, child: _buildInformation()),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildInformation() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          product.category.toUpperCase(),
          style: const TextStyle(
            color: primaryColor,
            fontWeight: FontWeight.bold,
            letterSpacing: 2,
            fontSize: 11,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          product.name,
          style: const TextStyle(
            fontSize: 27,
            fontWeight: FontWeight.w900,
            color: darkColor,
          ),
        ),
        const SizedBox(height: 15),
        Text(
          product.description,
          style: const TextStyle(
            color: Color(0xFF6C625F),
            height: 1.6,
            fontSize: 14,
          ),
        ),
        if (product.height > 0 || product.length > 0 || product.width > 0) ...[
          const SizedBox(height: 22),
          const Text(
            'DIMENSIONES DE LA PIEZA',
            style: TextStyle(
              color: darkColor,
              fontWeight: FontWeight.bold,
              letterSpacing: 1,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _dimension('ALTO', product.height),
              const SizedBox(width: 8),
              _dimension('LARGO', product.length),
              const SizedBox(width: 8),
              _dimension('ANCHO', product.width),
            ],
          ),
        ],
        const SizedBox(height: 24),
        const Text(
          'PRECIOS',
          style: TextStyle(
            color: darkColor,
            fontWeight: FontWeight.bold,
            letterSpacing: 1,
            fontSize: 12,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(child: _priceBox('Por unidad', product.unitPrice)),
            const SizedBox(width: 10),
            Expanded(child: _priceBox('Por docena', product.dozenPrice)),
          ],
        ),
        const SizedBox(height: 24),
        const Text(
          'CANTIDAD DE PIEZAS',
          style: TextStyle(
            color: darkColor,
            fontWeight: FontWeight.bold,
            fontSize: 12,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            _quantityButton(Icons.remove, () {
              if (quantity > 1) {
                setState(() => quantity--);
              }
            }),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22),
              child: Text(
                '$quantity',
                style: const TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.bold,
                  color: darkColor,
                ),
              ),
            ),
            _quantityButton(Icons.add, () => setState(() => quantity++)),
          ],
        ),
        const SizedBox(height: 18),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(17),
          decoration: BoxDecoration(
            color: softPink,
            borderRadius: BorderRadius.circular(15),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'TOTAL DEL PEDIDO',
                style: TextStyle(
                  color: darkColor,
                  fontWeight: FontWeight.bold,
                  fontSize: 11,
                  letterSpacing: 1,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                '\$${total.toStringAsFixed(2)}',
                style: const TextStyle(
                  color: primaryColor,
                  fontWeight: FontWeight.w900,
                  fontSize: 30,
                ),
              ),
              Text(
                priceDescription,
                style: const TextStyle(color: darkColor, fontSize: 11),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: orderProduct,
            icon: const Icon(Icons.chat_rounded),
            label: const Text('PEDIR POR WHATSAPP'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF20B96A),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 19),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(13),
              ),
              textStyle: const TextStyle(
                fontWeight: FontWeight.bold,
                letterSpacing: 0.5,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _dimension(String label, double value) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 5),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Text(
              '${value.toStringAsFixed(1)} cm',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: darkColor,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              label,
              style: const TextStyle(
                color: primaryColor,
                fontWeight: FontWeight.bold,
                fontSize: 9,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _priceBox(String label, double price) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(13),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(color: Colors.black54, fontSize: 11),
          ),
          const SizedBox(height: 5),
          Text(
            '\$${price.toStringAsFixed(2)}',
            style: const TextStyle(
              color: darkColor,
              fontWeight: FontWeight.bold,
              fontSize: 19,
            ),
          ),
        ],
      ),
    );
  }

  Widget _quantityButton(IconData icon, VoidCallback action) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: action,
        borderRadius: BorderRadius.circular(10),
        child: SizedBox(
          width: 42,
          height: 42,
          child: Icon(icon, color: primaryColor),
        ),
      ),
    );
  }
}

// ======================================================
// CONSULTAS DE PRODUCTOS PERSONALIZADOS
// ======================================================

Future<void> sendCustomWhatsApp() async {
  const message =
      '¡Hola, NEVUS3D! Me gustaría consultar sobre un producto personalizado impreso en 3D.';

  final uri = Uri.parse(
    'https://wa.me/$whatsappNumber?text=${Uri.encodeComponent(message)}',
  );

  await launchUrl(uri, mode: LaunchMode.externalApplication);
}
