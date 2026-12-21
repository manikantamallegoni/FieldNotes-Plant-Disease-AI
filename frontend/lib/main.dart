import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:image_picker/image_picker.dart';

const String apiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'https://fieldnotes-plant-disease-ai.onrender.com',
);

// Midnight Botanical Luxury palette.
const Color appGreen = Color(0xFF39C99A);       // emerald accent
const Color lightGreen = Color(0xFF173B35);     // deep green surface
const Color darkGreen = Color(0xFFF1EBDD);      // ivory text
const Color pageBackground = Color(0xFF071316); // midnight navy
const Color paperWhite = Color(0xFF10252A);     // translucent-glass fallback
const Color oliveAccent = Color(0xFFB8C5BC);    // muted sage text
const Color terracotta = Color(0xFFD7B56D);    // champagne gold


void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const PlantDiseaseApp());
}

class PlantDiseaseApp extends StatelessWidget {
  const PlantDiseaseApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Fieldnotes | Plant Health',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: Colors.transparent,
        fontFamily: 'Arial',
        colorScheme: ColorScheme.fromSeed(
          seedColor: appGreen,
          brightness: Brightness.dark,
          primary: appGreen,
          surface: const Color(0xFF10252A),
        ),
        textTheme: ThemeData.dark().textTheme.apply(
          bodyColor: const Color(0xFFF1EBDD),
          displayColor: const Color(0xFFF1EBDD),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.transparent,
          foregroundColor: darkGreen,
          elevation: 0,
          centerTitle: false,
        ),
        cardTheme: CardThemeData(
          color: const Color(0xE817292F),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
            side: const BorderSide(color: Color(0xFFD9D6C8)),
          ),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: appGreen,
            foregroundColor: Colors.white,
            minimumSize: const Size(0, 50),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(6),
            ),
            textStyle: const TextStyle(
              fontFamily: 'Arial',
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
      builder: (context, child) => Stack(
        fit: StackFit.expand,
        children: [
          // Actual supplied marble texture, shared by every app screen.
          Positioned.fill(
            child: Image.asset(
              'assets/midnight_marble.png',
              fit: BoxFit.cover,
              alignment: Alignment.center,
              errorBuilder: (context, error, stackTrace) => const ColoredBox(
                color: Color(0xFF071316),
              ),
            ),
          ),
          const Positioned.fill(
            child: ColoredBox(color: Color(0x26071316)),
          ),
          if (child != null) child,
        ],
      ),
      home: const HomePage(),
    );
  }
}

// -----------------------------------------------------------------------------
// HOME PAGE
// -----------------------------------------------------------------------------

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  static const String apiUrl = '$apiBaseUrl/predict';

  final ImagePicker _picker = ImagePicker();
  String _selectedCrop = 'auto';

  static const Map<String, String> cropOptions = {
    'auto': 'Automatic / General model',
    'apple': 'Apple',
    'cherry': 'Cherry',
    'corn': 'Corn / Maize',
    'cotton': 'Cotton',
    'grape': 'Grape',
    'orange': 'Orange',
    'peach': 'Peach',
    'bell pepper': 'Bell Pepper / Capsicum',
    'potato': 'Potato',
    'squash': 'Squash',
    'strawberry': 'Strawberry',
    'tomato': 'Tomato',
    'wheat': 'Wheat',
    'paddy': 'Paddy / Rice',
    'chilli': 'Chilli / Mirchi',
  };

  Uint8List? _imageBytes;
  String? _imageName;

  bool _loading = false;
  String? _error;
  Map<String, dynamic>? _result;
  int _selectedTab = 0;
  bool _showWelcome = true;

  Future<void> _pickImage(ImageSource source) async {
    try {
      final XFile? file = await _picker.pickImage(
        source: source,
        imageQuality: 90,
        maxWidth: 1600,
      );

      if (file == null) return;

      final bytes = await file.readAsBytes();

      if (!mounted) return;

      setState(() {
        _imageBytes = bytes;
        _imageName = file.name;
        _result = null;
        _error = null;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _error = 'Could not select the image. Please try again.';
      });
    }
  }

  Future<void> _analyzeImage() async {
    if (_imageBytes == null) {
      setState(() {
        _error = 'Choose a plant image first.';
      });
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
      _result = null;
    });

    try {
      final request = http.MultipartRequest('POST', Uri.parse(apiUrl));
      request.fields['crop'] = _selectedCrop == 'auto' ? '' : _selectedCrop;

      request.files.add(
        http.MultipartFile.fromBytes(
          'file',
          _imageBytes!,
          filename: _imageName ?? 'plant.jpg',
          contentType: MediaType('image', 'jpeg'),
        ),
      );

      final streamedResponse = await request.send().timeout(
        const Duration(seconds: 90),
      );

      final response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception(
          'Server returned ${response.statusCode}: ${response.body}',
        );
      }

      final decoded = jsonDecode(response.body);

      if (decoded is! Map<String, dynamic>) {
        throw Exception('Unexpected response from the server.');
      }

      if (!mounted) return;

      setState(() {
        _result = decoded;
        _loading = false;
      });
    } on TimeoutException {
      if (!mounted) return;

      setState(() {
        _loading = false;
        _error = 'The server took too long to respond. Try again.';
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _loading = false;
        _error =
            'Could not analyze the image. Check that FastAPI is running '
            'on port 8001.\n\nDetails: $e';
      });
    }
  }

  void _clearImage() {
    setState(() {
      _imageBytes = null;
      _imageName = null;
      _result = null;
      _error = null;
    });
  }

  String _readString(
    Map<String, dynamic> data,
    List<String> possibleKeys, {
    String fallback = '',
  }) {
    for (final key in possibleKeys) {
      final value = data[key];

      if (value != null && value.toString().trim().isNotEmpty) {
        return value.toString();
      }
    }

    return fallback;
  }

  double? _readConfidence(dynamic value) {
    if (value is num) {
      final number = value.toDouble();
      return number <= 1 ? number * 100 : number;
    }

    if (value is String) {
      final number = double.tryParse(value.replaceAll('%', '').trim());

      if (number != null) {
        return number <= 1 ? number * 100 : number;
      }
    }

    return null;
  }

  List<Map<String, dynamic>> _getPredictions(Map<String, dynamic> data) {
    final dynamic raw =
        data['top_3_predictions'] ??
        data['top3'] ??
        data['top_3'] ??
        data['top3_predictions'] ??
        data['top_predictions'] ??
        data['predictions'] ??
        data['top_k'];

    if (raw is! List) return [];

    return raw
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  Widget _buildPredictionResults() {
    final data = _result;

    if (data == null) return const SizedBox.shrink();

    final disease = _readString(data, [
      'disease',
      'predicted_class',
      'prediction',
      'class_name',
      'label',
    ], fallback: 'Unknown');

    final crop = _readString(data, ['crop', 'crop_name', 'selected_crop']);

    final status = _readString(data, ['status', 'message']);

    final confidence = _readConfidence(
      data['confidence'] ?? data['confidence_score'],
    );

    final predictions = _getPredictions(data);

    final uncertain =
        status.toLowerCase().contains('uncertain') ||
        disease.toLowerCase().contains('uncertain') ||
        disease.toLowerCase() == 'unknown';

    final canShowTreatment =
        crop.trim().isNotEmpty &&
        disease.trim().isNotEmpty &&
        disease.toLowerCase() != 'unknown' &&
        !uncertain;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 20),
        const SectionHeading(
          title: 'Analysis results',
          subtitle: 'Results returned by your classification model',
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      height: 44,
                      width: 44,
                      decoration: BoxDecoration(
                        color: uncertain ? Colors.orange.shade50 : lightGreen,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Icon(
                        uncertain ? Icons.info_outline : Icons.eco_outlined,
                        color: uncertain ? Colors.orange.shade800 : appGreen,
                        size: 25,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            uncertain ? 'Uncertain result' : 'Top prediction',
                            style: TextStyle(
                              fontSize: 13,
                              color: const Color(0xFFB8C5BC),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            disease.replaceAll('_', ' '),
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: darkGreen,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (crop.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  _InfoRow(label: 'Crop', value: crop),
                ],
                if (confidence != null) ...[
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Model confidence',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      Text(
                        '${confidence.toStringAsFixed(1)}%',
                        style: const TextStyle(
                          color: appGreen,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: (confidence / 100).clamp(0.0, 1.0),
                      minHeight: 8,
                      backgroundColor: lightGreen,
                      color: appGreen,
                    ),
                  ),
                ],
                if (status.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Text(
                    status.replaceAll('_', ' '),
                    style: TextStyle(
                      color: uncertain
                          ? Colors.orange.shade900
                          : const Color(0xFFB8C5BC),
                      height: 1.4,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),

        // Treatment button connects the prediction to the FastAPI endpoint.
        if (canShowTreatment) ...[
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => TreatmentPage(crop: crop, disease: disease),
                  ),
                );
              },
              icon: const Icon(Icons.medical_services_outlined),
              label: const Text('View Treatment Guidance'),
            ),
          ),
        ],

        if (predictions.isNotEmpty) ...[
          const SizedBox(height: 16),
          const Text(
            'Top 3 predictions',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: darkGreen,
            ),
          ),
          const SizedBox(height: 8),
          ...predictions.take(3).toList().asMap().entries.map((entry) {
            final index = entry.key;
            final prediction = entry.value;

            final label = _readString(prediction, [
              'disease',
              'class_name',
              'class',
              'label',
              'name',
              'prediction',
            ], fallback: 'Prediction ${index + 1}');

            final conf = _readConfidence(
              prediction['confidence'] ??
                  prediction['confidence_score'] ??
                  prediction['score'] ??
                  prediction['probability'],
            );

            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 28,
                          height: 28,
                          alignment: Alignment.center,
                          decoration: const BoxDecoration(
                            color: lightGreen,
                            shape: BoxShape.circle,
                          ),
                          child: Text(
                            '${index + 1}',
                            style: const TextStyle(
                              color: darkGreen,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            label.replaceAll('_', ' '),
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                        if (conf != null)
                          Text(
                            '${conf.toStringAsFixed(1)}%',
                            style: const TextStyle(
                              color: appGreen,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                      ],
                    ),
                    if (conf != null) ...[
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: (conf / 100).clamp(0.0, 1.0),
                          minHeight: 6,
                          backgroundColor: lightGreen,
                          color: appGreen,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            );
          }),
        ],
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: const Color(0xFFFFF7E7),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: const Color(0xFFF3E3BC)),
          ),
          child: const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.lightbulb_outline, color: Color(0xFF8A6515)),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'AI predictions are estimates, not guaranteed diagnoses. '
                  'Check the result against visible symptoms and seek local '
                  'agricultural advice before applying treatments.',
                  style: TextStyle(
                    color: Color(0xFF725718),
                    height: 1.4,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_showWelcome) return _buildWelcomeScreen();

    final pages = <Widget>[
      _buildHomeScreen(),
      _buildObserveScreen(),
      _buildDiagnosisScreen(),
      _buildCareScreen(),
      _buildJournalScreen(),
    ];

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: IndexedStack(index: _selectedTab, children: pages),
          ),
        ),
      ),
      bottomNavigationBar: _buildBottomNavigation(),
    );
  }

  Widget _buildWelcomeScreen() {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(22, 18, 22, 22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.spa_outlined,
                            color: appGreen,
                            size: 28,
                          ),
                          const SizedBox(width: 9),
                          const Text(
                            'FIELDNOTES',
                            style: TextStyle(
                              fontSize: 15,
                              letterSpacing: 2.1,
                              fontWeight: FontWeight.w800,
                              color: darkGreen,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            'FIELD EDITION  /  01',
                            style: TextStyle(
                              fontSize: 9,
                              letterSpacing: 1.2,
                              color: const Color(0xFFB8C5BC),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.zero,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              Image.network(
                                'https://images.unsplash.com/photo-1501004318641-b39e6451bec6?auto=format&fit=crop&w=1400&q=85',
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => Container(
                                  color: const Color(0xFFDDE2D0),
                                  child: const Icon(
                                    Icons.spa_outlined,
                                    size: 90,
                                    color: appGreen,
                                  ),
                                ),
                              ),
                              const DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Color(0x08000000),
                                      Color(0x990D2116),
                                    ],
                                  ),
                                ),
                              ),
                              Positioned(
                                left: 22,
                                right: 22,
                                bottom: 25,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'A FIELD GUIDE TO PLANT HEALTH',
                                      style: TextStyle(
                                        fontSize: 10,
                                        letterSpacing: 2,
                                        color: Color(0xFFF5F1E7),
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    const Text(
                                      'A little closer\nto your plants.',
                                      style: TextStyle(
                                        fontFamily: 'Georgia',
                                        fontSize: 39,
                                        height: 1.05,
                                        color: Color(0xFFFCFAF4),
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    const Text(
                                      'Observe the leaf. Understand the signs. Care for what grows.',
                                      style: TextStyle(
                                        fontSize: 13,
                                        height: 1.5,
                                        color: Color(0xFFF5F1E7),
                                      ),
                                    ),
                                    const SizedBox(height: 22),
                                    SizedBox(
                                      width: double.infinity,
                                      child: ElevatedButton(
                                        onPressed: () => setState(
                                          () => _showWelcome = false,
                                        ),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: appGreen,
                                          foregroundColor: paperWhite,
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 16,
                                          ),
                                          shape: const RoundedRectangleBorder(
                                            borderRadius: BorderRadius.zero,
                                          ),
                                        ),
                                        child: const Text(
                                          'Begin your fieldnotes  →',
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Center(
                        child: Text(
                          'OBSERVE  ·  IDENTIFY  ·  CARE',
                          style: TextStyle(
                            fontSize: 9,
                            letterSpacing: 2,
                            color: const Color(0xFFB8C5BC),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _masthead({required String section, String? trailing}) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 14),
      child: Row(
        children: [
          const Icon(Icons.spa_outlined, size: 25, color: appGreen),
          const SizedBox(width: 9),
          const Text(
            'FIELDNOTES',
            style: TextStyle(
              fontSize: 14,
              letterSpacing: 1.8,
              fontWeight: FontWeight.w800,
              color: darkGreen,
            ),
          ),
          const Spacer(),
          Text(
            trailing ?? section.toUpperCase(),
            style: const TextStyle(
              fontSize: 9,
              letterSpacing: 1.1,
              color: oliveAccent,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHomeScreen() {
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        _masthead(section: 'Home', trailing: 'FIELD EDITION  /  01'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: ClipRRect(
            child: SizedBox(
              height: 360,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.network(
                    'https://images.unsplash.com/photo-1501004318641-b39e6451bec6?auto=format&fit=crop&w=1400&q=85',
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      color: lightGreen,
                      child: const Icon(
                        Icons.spa_outlined,
                        size: 80,
                        color: appGreen,
                      ),
                    ),
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0x08000000), Color(0xAA14291D)],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 18,
                    top: 18,
                    child: Container(
                      color: pageBackground,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 7,
                      ),
                      child: const Text(
                        'A FIELD GUIDE  /  001',
                        style: TextStyle(
                          fontSize: 9,
                          letterSpacing: 1.3,
                          color: darkGreen,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 20,
                    right: 18,
                    bottom: 22,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'A moment to observe',
                          style: TextStyle(
                            fontSize: 10,
                            letterSpacing: 1.6,
                            color: const Color(0xFFF1EBDD),
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Know your\nleaves.',
                          style: TextStyle(
                            fontFamily: 'Georgia',
                            fontSize: 42,
                            height: 1.0,
                            color: const Color(0xFFF1EBDD),
                          ),
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'A field companion for observing plant health, one leaf at a time.',
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.5,
                            color: const Color(0xFFF1EBDD),
                          ),
                        ),
                        const SizedBox(height: 17),
                        Wrap(
                          spacing: 9,
                          runSpacing: 9,
                          children: [
                            _EditorialAction(
                              label: 'SCAN A LEAF',
                              icon: Icons.center_focus_weak,
                              onTap: () => setState(() => _selectedTab = 1),
                            ),
                            _EditorialAction(
                              label: 'IDENTIFY FROM PHOTO',
                              icon: Icons.add_a_photo_outlined,
                              outlined: true,
                              onTap: () {
                                setState(() => _selectedTab = 1);
                                _pickImage(ImageSource.gallery);
                              },
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 25, 20, 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'THE FIELD DESK',
                      style: TextStyle(
                        fontSize: 9,
                        letterSpacing: 2,
                        color: terracotta,
                      ),
                    ),
                    SizedBox(height: 6),
                    Text(
                      'Observe. Identify. Care.',
                      style: TextStyle(
                        fontFamily: 'Georgia',
                        fontSize: 27,
                        color: darkGreen,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                'VOL. 01',
                style: TextStyle(
                  fontSize: 9,
                  letterSpacing: 1.2,
                  color: const Color(0xFFB8C5BC),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _homeFeature(
                  image: 'https://images.unsplash.com/photo-1441974231531-c6227db76b6e?auto=format&fit=crop&w=700&q=80',
                  number: '01',
                  title: 'Observe',
                  description: 'Photograph a leaf',
                  onTap: () => setState(() => _selectedTab = 1),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _homeFeature(
                  image: 'https://images.unsplash.com/photo-1518977676601-b53f82aba655?auto=format&fit=crop&w=700&q=80',
                  number: '02',
                  title: 'Plant journal',
                  description: 'Keep a field note',
                  onTap: () => setState(() => _selectedTab = 4),
                ),
              ),
            ],
          ),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.all(20),
            child: _MessageCard(
              message: _error!,
              icon: Icons.info_outline,
              color: terracotta,
              background: const Color(0xFFF3E5D9),
            ),
          ),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _homeFeature({
    required String image,
    required String number,
    required String title,
    required String description,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Container(
        color: const Color(0xE817292F),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 1.1,
              child: Image.network(
                image,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  color: lightGreen,
                  child: const Icon(
                    Icons.eco_outlined,
                    size: 38,
                    color: appGreen,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'FIELD NOTE  /  $number',
                    style: const TextStyle(
                      fontSize: 8,
                      letterSpacing: 1.1,
                      color: terracotta,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    title,
                    style: const TextStyle(
                      fontFamily: 'Georgia',
                      fontSize: 19,
                      color: darkGreen,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    description,
                    style: const TextStyle(fontSize: 11, color: oliveAccent),
                  ),
                  const SizedBox(height: 9),
                  const Icon(Icons.arrow_forward, size: 16, color: appGreen),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildObserveScreen() {
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        _masthead(section: 'Observe', trailing: 'PHOTO STUDY  /  02'),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'OBSERVE  /  PHOTOGRAPH A LEAF',
                style: TextStyle(
                  fontSize: 9,
                  letterSpacing: 1.7,
                  color: terracotta,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Let the leaf\nfill the frame.',
                style: TextStyle(
                  fontFamily: 'Georgia',
                  fontSize: 34,
                  height: 1.08,
                  color: darkGreen,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Choose a clear, well-lit image. Keep one leaf in focus for a more useful prediction.',
                style: TextStyle(
                  fontSize: 13,
                  height: 1.55,
                  color: oliveAccent,
                ),
              ),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xE817292F),
                  border: Border.all(color: const Color(0x6655A58C)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'SPECIMEN TYPE',
                      style: TextStyle(
                        color: terracotta, fontSize: 10,
                        letterSpacing: 1.5, fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      initialValue: _selectedCrop,
                      isExpanded: true,
                      dropdownColor: const Color(0xFF123B34),
                      decoration: const InputDecoration(
                        filled: true, fillColor: Color(0xFF10252A),
                        enabledBorder: OutlineInputBorder(
                          borderSide: BorderSide(color: Color(0x6655A58C)),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderSide: BorderSide(color: appGreen, width: 1.5),
                        ),
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10,
                        ),
                      ),
                      style: const TextStyle(color: Color(0xFFF1EBDD)),
                      iconEnabledColor: appGreen,
                      items: cropOptions.entries.map((entry) {
                        return DropdownMenuItem<String>(
                          value: entry.key,
                          child: Text(entry.value,
                            style: const TextStyle(color: Color(0xFFF1EBDD))),
                        );
                      }).toList(),
                      onChanged: _loading ? null : (value) {
                        if (value == null) return;
                        setState(() {
                          _selectedCrop = value;
                          _result = null;
                          _error = null;
                        });
                      },
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Choose the crop to route the image to its trained classifier. Automatic uses the general classifier.',
                      style: TextStyle(color: Color(0xFFB8C5BC), fontSize: 11, height: 1.4),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              if (_imageBytes == null)
                Container(
                  width: double.infinity,
                  height: 300,
                  color: const Color(0xFFE6E7D9),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.network(
                        'https://images.unsplash.com/photo-1501004318641-b39e6451bec6?auto=format&fit=crop&w=1000&q=85',
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                      ),
                      const Center(
                        child: Icon(
                          Icons.center_focus_weak,
                          size: 70,
                          color: paperWhite,
                        ),
                      ),
                      Positioned(
                        left: 15,
                        top: 15,
                        child: Container(
                          color: pageBackground,
                          padding: const EdgeInsets.all(8),
                          child: const Text(
                            'SPECIMEN  /  AWAITING PHOTO',
                            style: TextStyle(
                              fontSize: 8,
                              letterSpacing: 1,
                              color: darkGreen,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              else
                Stack(
                  children: [
                    Container(
                      width: double.infinity,
                      constraints: const BoxConstraints(maxHeight: 360),
                      color: lightGreen,
                      child: Image.memory(
                        _imageBytes!,
                        width: double.infinity,
                        fit: BoxFit.contain,
                      ),
                    ),
                    Positioned(
                      right: 8,
                      top: 8,
                      child: IconButton.filled(
                        onPressed: _clearImage,
                        icon: const Icon(Icons.close),
                        style: IconButton.styleFrom(
                          backgroundColor: const Color(0xFFF1EBDD),
                          foregroundColor: const Color(0xFF10252A),
                        ),
                      ),
                    ),
                  ],
                ),
              if (_imageName != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    'FILE  /  $_imageName',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 9,
                      letterSpacing: .7,
                      color: oliveAccent,
                    ),
                  ),
                ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _loading
                          ? null
                          : () => _pickImage(ImageSource.gallery),
                      icon: const Icon(Icons.photo_library_outlined),
                      label: const Text('Choose photo'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: appGreen,
                        side: const BorderSide(color: oliveAccent),
                        shape: const RoundedRectangleBorder(
                          borderRadius: BorderRadius.zero,
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _loading
                          ? null
                          : () => _pickImage(ImageSource.camera),
                      icon: const Icon(Icons.camera_alt_outlined),
                      label: const Text('Take photo'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: appGreen,
                        side: const BorderSide(color: oliveAccent),
                        shape: const RoundedRectangleBorder(
                          borderRadius: BorderRadius.zero,
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _loading || _imageBytes == null
                      ? null
                      : () async {
                          await _analyzeImage();
                          if (mounted && _result != null)
                            setState(() => _selectedTab = 2);
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: appGreen,
                    foregroundColor: paperWhite,
                    shape: const RoundedRectangleBorder(
                      borderRadius: BorderRadius.zero,
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                  child: _loading
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: const Color(0xFFF1EBDD),
                          ),
                        )
                      : const Text('Analyse specimen  →'),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: TextButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const LiveScannerPage(),
                    ),
                  ),
                  icon: const Icon(Icons.center_focus_weak),
                  label: const Text('Open live leaf scanner'),
                  style: TextButton.styleFrom(foregroundColor: appGreen),
                ),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: _MessageCard(
                    message: _error!,
                    icon: Icons.info_outline,
                    color: terracotta,
                    background: const Color(0xFFF3E5D9),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDiagnosisScreen() {
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        _masthead(section: 'Diagnosis', trailing: 'SPECIMEN RECORD  /  03'),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 5, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'DIAGNOSIS  /  A CLOSER LOOK',
                style: TextStyle(
                  fontSize: 9,
                  letterSpacing: 1.7,
                  color: terracotta,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Read the signs.',
                style: TextStyle(
                  fontFamily: 'Georgia',
                  fontSize: 34,
                  color: darkGreen,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'A model prediction is a useful clue, not a confirmed diagnosis. Review the result alongside the visible leaf symptoms.',
                style: TextStyle(
                  fontSize: 13,
                  height: 1.55,
                  color: oliveAccent,
                ),
              ),
              if (_imageBytes != null) ...[
                const SizedBox(height: 16),
                AspectRatio(
                  aspectRatio: 1.25,
                  child: Image.memory(_imageBytes!, fit: BoxFit.cover),
                ),
              ],
              if (_result == null) ...[
                const SizedBox(height: 22),
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: const BoxDecoration(
                    color: const Color(0xE817292F),
                    border: Border.fromBorderSide(
                      BorderSide(color: Color(0x6655A58C)),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'NO SPECIMEN ANALYSED',
                        style: TextStyle(
                          fontSize: 9,
                          letterSpacing: 1.3,
                          color: terracotta,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Your diagnosis record will appear here.',
                        style: TextStyle(
                          fontFamily: 'Georgia',
                          fontSize: 22,
                          color: darkGreen,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Photograph a leaf to receive the model’s closest predictions.',
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.5,
                          color: oliveAccent,
                        ),
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton(
                        onPressed: () => setState(() => _selectedTab = 1),
                        child: const Text('Photograph a leaf'),
                      ),
                    ],
                  ),
                ),
              ] else
                _buildPredictionResults(),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCareScreen() {
    final data = _result;
    String valueFor(List<String> keys) {
      if (data == null) return '';
      for (final key in keys) {
        final value = data[key];
        if (value != null && value.toString().trim().isNotEmpty)
          return value.toString();
      }
      return '';
    }

    final crop = valueFor(['crop', 'crop_name', 'selected_crop']);
    final disease = valueFor([
      'disease',
      'predicted_class',
      'prediction',
      'class_name',
      'label',
    ]);
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        _masthead(section: 'Care', trailing: 'CARE PLAN  /  04'),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 5, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'CARE PLAN  /  FIELD ROUTINE',
                style: TextStyle(
                  fontSize: 9,
                  letterSpacing: 1.7,
                  color: terracotta,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'A gentler routine.',
                style: TextStyle(
                  fontFamily: 'Georgia',
                  fontSize: 34,
                  color: darkGreen,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Care guidance depends on the plant and the signs observed. Use the information returned by your treatment service.',
                style: TextStyle(
                  fontSize: 13,
                  height: 1.55,
                  color: oliveAccent,
                ),
              ),
              const SizedBox(height: 18),
              if (data == null || crop.isEmpty || disease.isEmpty)
                Container(
                  padding: const EdgeInsets.all(18),
                  color: const Color(0xE817292F),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'CARE FOLLOWS IDENTIFICATION',
                        style: TextStyle(
                          fontSize: 9,
                          letterSpacing: 1.2,
                          color: terracotta,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Identify a leaf first.',
                        style: TextStyle(
                          fontFamily: 'Georgia',
                          fontSize: 22,
                          color: darkGreen,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Once a prediction is available, you can request treatment guidance and source notes.',
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.5,
                          color: oliveAccent,
                        ),
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton(
                        onPressed: () => setState(() => _selectedTab = 1),
                        child: const Text('Start with a leaf'),
                      ),
                    ],
                  ),
                )
              else
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: const BoxDecoration(
                    color: const Color(0xE817292F),
                    border: Border.fromBorderSide(
                      BorderSide(color: Color(0x6655A58C)),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'CURRENT SPECIMEN',
                        style: TextStyle(
                          fontSize: 9,
                          letterSpacing: 1.2,
                          color: terracotta,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        crop.replaceAll('_', ' '),
                        style: const TextStyle(
                          fontSize: 12,
                          color: oliveAccent,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        disease.replaceAll('_', ' '),
                        style: const TextStyle(
                          fontFamily: 'Georgia',
                          fontSize: 25,
                          color: darkGreen,
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Divider(color: Color(0xFFD8D2C3)),
                      const Text(
                        'NEXT STEP',
                        style: TextStyle(
                          fontSize: 9,
                          letterSpacing: 1.2,
                          color: terracotta,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Review treatment guidance and its sources before taking action.',
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.5,
                          color: oliveAccent,
                        ),
                      ),
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  TreatmentPage(crop: crop, disease: disease),
                            ),
                          ),
                          child: const Text('Open care guidance  →'),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildJournalScreen() {
    final hasEntry = _imageBytes != null || _result != null;
    final disease = _result == null
        ? ''
        : (_result!['disease'] ??
                  _result!['predicted_class'] ??
                  _result!['prediction'] ??
                  'Plant observation')
              .toString();
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        _masthead(section: 'Journal', trailing: 'YOUR LIVING ARCHIVE  /  05'),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 5, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'FIELD JOURNAL  /  OBSERVATIONS',
                style: TextStyle(
                  fontSize: 9,
                  letterSpacing: 1.7,
                  color: terracotta,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'The plant journal.',
                style: TextStyle(
                  fontFamily: 'Georgia',
                  fontSize: 34,
                  color: darkGreen,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'A record of care, observation and time.',
                style: TextStyle(fontSize: 13, color: oliveAccent),
              ),
              const SizedBox(height: 18),
              if (hasEntry)
                Container(
                  color: const Color(0xE817292F),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_imageBytes != null)
                        Image.memory(
                          _imageBytes!,
                          width: double.infinity,
                          height: 240,
                          fit: BoxFit.cover,
                        ),
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'LATEST OBSERVATION  /  ${DateTime.now().day.toString().padLeft(2, '0')} ${DateTime.now().month.toString().padLeft(2, '0')}',
                              style: const TextStyle(
                                fontSize: 9,
                                letterSpacing: 1.1,
                                color: terracotta,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              disease.isEmpty
                                  ? 'Photographed specimen'
                                  : disease.replaceAll('_', ' '),
                              style: const TextStyle(
                                fontFamily: 'Georgia',
                                fontSize: 24,
                                color: darkGreen,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              _result == null
                                  ? 'Photograph saved for this session. Analyse the image to add a prediction.'
                                  : 'A model prediction is available for review. It is not a confirmed diagnosis.',
                              style: const TextStyle(
                                fontSize: 12,
                                height: 1.5,
                                color: oliveAccent,
                              ),
                            ),
                            const SizedBox(height: 12),
                            InkWell(
                              onTap: () => setState(() => _selectedTab = 2),
                              child: const Row(
                                children: [
                                  Text(
                                    'VIEW SPECIMEN RECORD',
                                    style: TextStyle(
                                      fontSize: 9,
                                      letterSpacing: 1.1,
                                      fontWeight: FontWeight.w700,
                                      color: appGreen,
                                    ),
                                  ),
                                  SizedBox(width: 8),
                                  Icon(
                                    Icons.arrow_forward,
                                    size: 16,
                                    color: terracotta,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                )
              else
                Container(
                  padding: const EdgeInsets.all(18),
                  color: const Color(0xE817292F),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'YOUR ARCHIVE STARTS HERE',
                        style: TextStyle(
                          fontSize: 9,
                          letterSpacing: 1.2,
                          color: terracotta,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Every observation begins with a photograph.',
                        style: TextStyle(
                          fontFamily: 'Georgia',
                          fontSize: 22,
                          color: darkGreen,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Your latest photographed specimen will appear here during this session.',
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.5,
                          color: oliveAccent,
                        ),
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton(
                        onPressed: () => setState(() => _selectedTab = 1),
                        child: const Text('Add a fieldnote'),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildBottomNavigation() {
    const labels = ['Home', 'Observe', 'Diagnosis', 'Care', 'Journal'];
    const icons = [
      Icons.home_outlined,
      Icons.center_focus_weak,
      Icons.search,
      Icons.spa_outlined,
      Icons.menu_book_outlined,
    ];
    return Container(
      decoration: const BoxDecoration(
        color: const Color(0xF010252A),
        border: Border(top: BorderSide(color: Color(0x6655A58C))),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 62,
          child: Row(
            children: List.generate(labels.length, (index) {
              final selected = _selectedTab == index;
              return Expanded(
                child: InkWell(
                  onTap: () => setState(() => _selectedTab = index),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        icons[index],
                        size: 20,
                        color: selected ? appGreen : oliveAccent,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        labels[index],
                        style: TextStyle(
                          fontSize: 9,
                          letterSpacing: .2,
                          color: selected ? appGreen : oliveAccent,
                          fontWeight: selected
                              ? FontWeight.w700
                              : FontWeight.w400,
                        ),
                      ),
                      if (selected)
                        Container(
                          margin: const EdgeInsets.only(top: 3),
                          height: 2,
                          width: 18,
                          color: terracotta,
                        ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }

  Widget _fieldToolCard(BuildContext context, {required bool scanner}) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFFBF8F0),
        border: Border.all(color: const Color(0xFFD8D2C3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 118,
            width: double.infinity,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.network(
                  scanner
                      ? 'https://images.unsplash.com/photo-1441974231531-c6227db76b6e?auto=format&fit=crop&w=1000&q=80'
                      : 'https://images.unsplash.com/photo-1518977676601-b53f82aba655?auto=format&fit=crop&w=1000&q=80',
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    color: const Color(0xFFE0E3D4),
                    child: const Icon(
                      Icons.eco_outlined,
                      size: 42,
                      color: Color(0xFF284633),
                    ),
                  ),
                ),
                Positioned(
                  left: 10,
                  top: 10,
                  child: Container(
                    color: const Color(0xFFF5F0E5),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 5,
                    ),
                    child: Text(
                      scanner ? 'FIELD TOOL  /  01' : 'FIELD TOOL  /  02',
                      style: const TextStyle(
                        fontFamily: 'Arial',
                        fontSize: 9,
                        letterSpacing: 1,
                        color: Color(0xFF284633),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  scanner ? 'Live leaf scanner' : 'Photo identification',
                  style: const TextStyle(
                    fontFamily: 'Georgia',
                    fontSize: 22,
                    color: Color(0xFF284633),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  scanner
                      ? 'Find leaf shapes in the live camera view.'
                      : 'Send a clear leaf image for disease predictions.',
                  style: const TextStyle(
                    fontFamily: 'Arial',
                    fontSize: 12,
                    height: 1.5,
                    color: Color(0xFF777663),
                  ),
                ),
                const SizedBox(height: 13),
                InkWell(
                  onTap: scanner
                      ? () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const LiveScannerPage(),
                          ),
                        )
                      : () => _pickImage(ImageSource.gallery),
                  child: Row(
                    children: [
                      Text(
                        scanner ? 'START SCANNING' : 'CHOOSE AN IMAGE',
                        style: const TextStyle(
                          fontFamily: 'Arial',
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1,
                          color: Color(0xFF284633),
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Icon(
                        Icons.arrow_forward,
                        size: 16,
                        color: Color(0xFFB66B4D),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EditorialAction extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool outlined;

  const _EditorialAction({
    required this.label,
    required this.icon,
    required this.onTap,
    this.outlined = false,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: outlined ? Colors.transparent : const Color(0xFFF5F0E5),
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
          decoration: BoxDecoration(
            border: Border.all(color: const Color(0xFFF5F0E5), width: 1),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 15,
                color: outlined
                    ? const Color(0xFFF5F0E5)
                    : const Color(0xFF284633),
              ),
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  fontFamily: 'Arial',
                  fontSize: 9,
                  letterSpacing: 1,
                  fontWeight: FontWeight.w700,
                  color: outlined
                      ? const Color(0xFFF5F0E5)
                      : const Color(0xFF284633),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// LIVE SCANNER
// -----------------------------------------------------------------------------

class LiveScannerPage extends StatefulWidget {
  const LiveScannerPage({super.key});

  @override
  State<LiveScannerPage> createState() => _LiveScannerPageState();
}

class _LiveScannerPageState extends State<LiveScannerPage>
    with WidgetsBindingObserver {
  static const String detectUrl = '$apiBaseUrl/detect';

  CameraController? _controller;
  List<CameraDescription> _cameras = [];

  Timer? _timer;

  bool _initializing = true;
  bool _scanning = true;
  bool _busy = false;

  String? _error;
  String? _lastScanTime;

  double _threshold = 0.25;
  List<LeafDetection> _detections = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initializeCamera();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _controller?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final controller = _controller;

    if (controller == null || !controller.value.isInitialized) return;

    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      _timer?.cancel();
      _controller = null;
      controller.dispose();
    } else if (state == AppLifecycleState.resumed) {
      _initializeCamera();
    }
  }

  Future<void> _initializeCamera() async {
    if (!mounted) return;

    setState(() {
      _initializing = true;
      _error = null;
    });

    try {
      _cameras = await availableCameras();

      if (_cameras.isEmpty) {
        throw Exception('No camera was found on this device.');
      }

      CameraDescription selected = _cameras.first;

      for (final camera in _cameras) {
        if (camera.lensDirection == CameraLensDirection.back) {
          selected = camera;
          break;
        }
      }

      final oldController = _controller;
      _controller = null;

      if (oldController != null) {
        await oldController.dispose();
      }

      final controller = CameraController(
        selected,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );

      await controller.initialize();

      if (!mounted) {
        await controller.dispose();
        return;
      }

      setState(() {
        _controller = controller;
        _initializing = false;
        _error = null;
      });

      if (_scanning) {
        _startTimer();
      }
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _initializing = false;
        _error =
            'Could not open the camera. Allow camera permission in your '
            'browser/device settings.\n\nDetails: $e';
      });
    }
  }

  void _startTimer() {
    _timer?.cancel();

    _timer = Timer.periodic(const Duration(milliseconds: 1800), (_) {
      if (_scanning && !_busy) {
        _scanFrame();
      }
    });
  }

  Future<void> _scanFrame({bool force = false}) async {
    final controller = _controller;

    if (_busy || controller == null || !controller.value.isInitialized) {
      return;
    }

    if (!_scanning && !force) return;

    setState(() {
      _busy = true;
    });

    try {
      final photo = await controller.takePicture();
      final bytes = await photo.readAsBytes();

      final request = http.MultipartRequest('POST', Uri.parse(detectUrl));

      request.fields['confidence_threshold'] = _threshold.toString();

      request.files.add(
        http.MultipartFile.fromBytes(
          'file',
          bytes,
          filename: 'live_frame.jpg',
          contentType: MediaType('image', 'jpeg'),
        ),
      );

      final streamed = await request.send().timeout(
        const Duration(seconds: 35),
      );

      final response = await http.Response.fromStream(streamed);

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception(
          'Detector returned ${response.statusCode}: ${response.body}',
        );
      }

      final decoded = jsonDecode(response.body);

      if (decoded is! Map) {
        throw Exception('Unexpected detector response.');
      }

      final rawDetections = decoded['detections'];
      final parsed = <LeafDetection>[];

      if (rawDetections is List) {
        for (final item in rawDetections) {
          if (item is! Map) continue;

          final rawBox = item['box'];
          if (rawBox is! Map) continue;

          double readNumber(dynamic value) {
            if (value is num) return value.toDouble();
            return double.tryParse(value.toString()) ?? 0.0;
          }

          final x1 = readNumber(rawBox['x1']);
          final y1 = readNumber(rawBox['y1']);
          final x2 = readNumber(rawBox['x2']);
          final y2 = readNumber(rawBox['y2']);

          final confidence = readNumber(item['confidence']);

          parsed.add(
            LeafDetection(
              label: (item['label'] ?? 'Leaf').toString(),
              confidence: confidence <= 1 ? confidence * 100 : confidence,
              x1: x1,
              y1: y1,
              x2: x2,
              y2: y2,
            ),
          );
        }
      }

      if (!mounted) return;

      setState(() {
        _detections = parsed;
        _lastScanTime = TimeOfDay.now().format(context);
        _error = null;
      });
    } on TimeoutException {
      if (!mounted) return;

      setState(() {
        _error = 'The detector took too long to respond.';
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _error =
            'Could not scan this frame. Confirm that the API is running '
            'and /detect is available.\n\n$e';
      });
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  void _toggleScanning() {
    setState(() {
      _scanning = !_scanning;
    });

    if (_scanning) {
      _startTimer();
    } else {
      _timer?.cancel();
    }
  }

  String get _detectionSummary {
    if (_detections.isEmpty) {
      return 'No detections in the latest frame';
    }

    return '${_detections.length} detection'
        '${_detections.length == 1 ? '' : 's'} in the latest frame';
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Live Leaf Scanner',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: _scanning ? lightGreen : Colors.grey.shade200,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  _scanning ? 'SCANNING' : 'PAUSED',
                  style: TextStyle(
                    color: _scanning ? darkGreen : Colors.black54,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: lightGreen,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.info_outline, color: darkGreen),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'The camera sends frames to your detector. Green '
                          'boxes show its predictions; they are not guaranteed '
                          'disease diagnoses.',
                          style: TextStyle(color: darkGreen, height: 1.4),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Card(
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      Container(
                        width: double.infinity,
                        color: Colors.black,
                        child: _buildCameraPreview(controller),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: _initializing
                                    ? null
                                    : _toggleScanning,
                                icon: Icon(
                                  _scanning ? Icons.pause : Icons.play_arrow,
                                ),
                                label: Text(_scanning ? 'Pause' : 'Resume'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: _initializing || _busy
                                    ? null
                                    : () => _scanFrame(force: true),
                                icon: const Icon(Icons.center_focus_strong),
                                label: const Text('Scan now'),
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(0, 50),
                                  foregroundColor: appGreen,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  _MessageCard(
                    message: _error!,
                    icon: Icons.error_outline,
                    color: Colors.red.shade700,
                    background: const Color(0xFFFFF0F0),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _initializing ? null : _initializeCamera,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Retry camera'),
                  ),
                ],
                const SizedBox(height: 20),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Detection settings',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: darkGreen,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Confidence threshold',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        Row(
                          children: [
                            Expanded(
                              child: Slider(
                                value: _threshold,
                                min: 0.10,
                                max: 0.80,
                                divisions: 14,
                                activeColor: appGreen,
                                label: '${(_threshold * 100).round()}%',
                                onChanged: (value) {
                                  setState(() {
                                    _threshold = value;
                                  });
                                },
                              ),
                            ),
                            SizedBox(
                              width: 48,
                              child: Text(
                                '${(_threshold * 100).round()}%',
                                textAlign: TextAlign.end,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        Text(
                          'Lower values may show more boxes, including false '
                          'detections. Higher values show fewer, more '
                          'confident predictions.',
                          style: TextStyle(
                            color: const Color(0xFFB8C5BC),
                            fontSize: 12,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Latest detections',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          color: darkGreen,
                        ),
                      ),
                    ),
                    if (_busy)
                      const SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: appGreen,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  _detectionSummary,
                  style: TextStyle(color: const Color(0xFFB8C5BC)),
                ),
                if (_lastScanTime != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Last scan: $_lastScanTime',
                    style: TextStyle(color: const Color(0xFFB8C5BC), fontSize: 12),
                  ),
                ],
                const SizedBox(height: 12),
                if (_detections.isEmpty)
                  const _MessageCard(
                    message:
                        'No objects detected in the latest frame. Try moving '
                        'the camera closer to a leaf or improving the lighting.',
                    icon: Icons.search,
                    color: appGreen,
                    background: Colors.white,
                  )
                else
                  ..._detections.asMap().entries.map((entry) {
                    final index = entry.key;
                    final detection = entry.value;

                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        leading: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: lightGreen,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: const Icon(
                            Icons.eco_outlined,
                            color: appGreen,
                          ),
                        ),
                        title: Text(
                          detection.label.replaceAll('_', ' '),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text('Box ${index + 1}'),
                        trailing: Text(
                          '${detection.confidence.toStringAsFixed(1)}%',
                          style: const TextStyle(
                            color: appGreen,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    );
                  }),
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: () {
                    setState(() {
                      _detections = [];
                      _error = null;
                      _lastScanTime = null;
                    });
                  },
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Clear detection results'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: appGreen,
                    minimumSize: const Size(0, 48),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCameraPreview(CameraController? controller) {
    if (_initializing) {
      return const SizedBox(
        height: 320,
        child: Center(child: CircularProgressIndicator(color: Colors.white)),
      );
    }

    if (controller == null ||
        !controller.value.isInitialized ||
        _error != null) {
      return const SizedBox(
        height: 320,
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(20),
            child: Text(
              'Camera preview unavailable',
              style: TextStyle(color: Colors.white),
            ),
          ),
        ),
      );
    }

    return AspectRatio(
      aspectRatio: controller.value.aspectRatio,
      child: Stack(
        fit: StackFit.expand,
        children: [
          CameraPreview(controller),
          CustomPaint(
            painter: DetectionPainter(
              detections: _detections,
              sourceWidth: controller.value.previewSize?.width ?? 640,
              sourceHeight: controller.value.previewSize?.height ?? 480,
            ),
          ),
          Positioned(
            left: 12,
            top: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.65),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: _scanning ? Colors.greenAccent : Colors.orange,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 7),
                  Text(
                    _scanning ? 'LIVE' : 'PAUSED',
                    style: const TextStyle(
                      color: const Color(0xFFF1EBDD),
                      fontWeight: FontWeight.w800,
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
  }
}

// -----------------------------------------------------------------------------
// DETECTION MODEL AND BOUNDING-BOX PAINTER
// -----------------------------------------------------------------------------

class LeafDetection {
  const LeafDetection({
    required this.label,
    required this.confidence,
    required this.x1,
    required this.y1,
    required this.x2,
    required this.y2,
  });

  final String label;
  final double confidence;
  final double x1;
  final double y1;
  final double x2;
  final double y2;
}

class DetectionPainter extends CustomPainter {
  DetectionPainter({
    required this.detections,
    required this.sourceWidth,
    required this.sourceHeight,
  });

  final List<LeafDetection> detections;
  final double sourceWidth;
  final double sourceHeight;

  @override
  void paint(Canvas canvas, Size size) {
    if (sourceWidth <= 0 || sourceHeight <= 0) return;

    final scaleX = size.width / sourceWidth;
    final scaleY = size.height / sourceHeight;

    final boxPaint = Paint()
      ..color = Colors.greenAccent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;

    final backgroundPaint = Paint()
      ..color = Colors.green.shade800
      ..style = PaintingStyle.fill;

    for (final detection in detections) {
      final left = (detection.x1 * scaleX).clamp(0.0, size.width).toDouble();
      final top = (detection.y1 * scaleY).clamp(0.0, size.height).toDouble();
      final right = (detection.x2 * scaleX).clamp(0.0, size.width).toDouble();
      final bottom = (detection.y2 * scaleY).clamp(0.0, size.height).toDouble();

      if (right <= left || bottom <= top) continue;

      canvas.drawRect(Rect.fromLTRB(left, top, right, bottom), boxPaint);

      final label =
          '${detection.label} ${detection.confidence.toStringAsFixed(0)}%';

      final textPainter = TextPainter(
        text: TextSpan(
          text: label,
          style: const TextStyle(
            color: const Color(0xFFF1EBDD),
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout(maxWidth: size.width * 0.85);

      final labelHeight = textPainter.height + 8;
      final labelWidth = textPainter.width + 12;

      final labelTop = (top - labelHeight).clamp(
        0.0,
        size.height - labelHeight,
      );

      final labelRect = Rect.fromLTWH(
        left,
        labelTop.toDouble(),
        labelWidth.clamp(0.0, size.width - left).toDouble(),
        labelHeight,
      );

      canvas.drawRRect(
        RRect.fromRectAndRadius(labelRect, const Radius.circular(4)),
        backgroundPaint,
      );

      textPainter.paint(canvas, Offset(left + 6, labelTop.toDouble() + 4));
    }
  }

  @override
  bool shouldRepaint(covariant DetectionPainter oldDelegate) {
    return oldDelegate.detections != detections ||
        oldDelegate.sourceWidth != sourceWidth ||
        oldDelegate.sourceHeight != sourceHeight;
  }
}

// -----------------------------------------------------------------------------
// TREATMENT PAGE
// -----------------------------------------------------------------------------

class TreatmentPage extends StatefulWidget {
  const TreatmentPage({super.key, required this.crop, required this.disease});

  final String crop;
  final String disease;

  @override
  State<TreatmentPage> createState() => _TreatmentPageState();
}

class _TreatmentPageState extends State<TreatmentPage> {
  // For a computer browser or desktop app using the same computer as FastAPI.
  // For a physical Android phone, use the computer's LAN IP instead.
  static const String treatmentUrl = '$apiBaseUrl/treatment';

  bool _loading = true;
  String? _error;
  String _treatment = '';
  List<Map<String, dynamic>> _sources = [];

  @override
  void initState() {
    super.initState();
    _loadTreatment();
  }

  Future<void> _loadTreatment() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final response = await http
          .post(
            Uri.parse(treatmentUrl),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'crop': widget.crop, 'disease': widget.disease}),
          )
          .timeout(const Duration(seconds: 60));

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception('Server returned ${response.statusCode}');
      }

      final decoded = jsonDecode(response.body);

      if (decoded is! Map<String, dynamic>) {
        throw Exception('Unexpected response from the treatment API.');
      }

      final rawSources = decoded['sources'];
      final treatment = (decoded['treatment'] ?? '').toString();

      final sources = rawSources is List
          ? rawSources
                .whereType<Map>()
                .map((item) => Map<String, dynamic>.from(item))
                .toList()
          : <Map<String, dynamic>>[];

      if (!mounted) return;

      setState(() {
        _treatment = treatment;
        _sources = sources;
        _loading = false;

        if (_treatment.trim().isEmpty) {
          _error = 'No treatment guidance was returned.';
        }
      });
    } on TimeoutException {
      if (!mounted) return;

      setState(() {
        _loading = false;
        _error = 'The treatment request timed out. Please try again.';
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _loading = false;
        _error =
            'Could not load treatment guidance. Check your API connection '
            'and try again.\n\nDetails: $e';
      });
    }
  }

  String _cleanTreatment(String raw) {
    return raw
        .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
        .replaceAll('**', '')
        .replaceAll('\r', '')
        .replaceAll(RegExp(r'^\s*\|.*\|\s*$', multiLine: true), '')
        .replaceAll(RegExp(r'^\s*[-|:]{3,}\s*$', multiLine: true), '')
        .replaceAll(RegExp(r'\n{3,}'), '\n\n')
        .trim();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: const Text(
          'Treatment guidance',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: SafeArea(
        child: _loading
            ? const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(color: appGreen),
                    SizedBox(height: 16),
                    Text('Finding agricultural guidance...'),
                  ],
                ),
              )
            : ListView(
                padding: const EdgeInsets.all(18),
                children: [
                  Text(
                    widget.crop.replaceAll('_', ' ').toUpperCase(),
                    style: const TextStyle(
                      color: appGreen,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    widget.disease.replaceAll('_', ' '),
                    style: const TextStyle(
                      fontSize: 23,
                      fontWeight: FontWeight.w800,
                      color: darkGreen,
                    ),
                  ),
                  const SizedBox(height: 18),
                  if (_error != null)
                    _MessageCard(
                      message: _error!,
                      icon: Icons.error_outline,
                      color: Colors.red.shade700,
                      background: const Color(0xFFFFF0F0),
                    )
                  else
                    Card(
                      color: const Color(0xE817292F),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: const BorderSide(color: Color(0x6655A58C)),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: SelectableText(
                          _cleanTreatment(_treatment),
                          style: const TextStyle(
                            color: Color(0xFFF1EBDD), height: 1.65, fontSize: 14,
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(height: 22),
                  const Text(
                    'Agricultural sources',
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: darkGreen,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (_sources.isEmpty)
                    Text(
                      'No source links were returned.',
                      style: TextStyle(color: const Color(0xFFB8C5BC)),
                    )
                  else
                    ..._sources.map((source) {
                      final title = (source['title'] ?? 'Agricultural source')
                          .toString();
                      final url = (source['url'] ?? '').toString();

                      return Card(
                        color: const Color(0xE817292F),
                        child: ListTile(
                          leading: const Icon(
                            Icons.menu_book_outlined,
                            color: appGreen,
                          ),
                          title: Text(title),
                          subtitle: url.isEmpty
                              ? const Text('No URL provided')
                              : SelectableText(url),
                          trailing: const Icon(Icons.open_in_new),
                          onTap: () {
                            if (url.isEmpty) return;

                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Copy the source link and open it in '
                                  'your browser.',
                                ),
                              ),
                            );
                          },
                        ),
                      );
                    }),
                  const SizedBox(height: 18),
                  const _MessageCard(
                    message:
                        'This guidance is AI-generated from retrieved '
                        'sources. Verify that the advice applies to your crop '
                        'and symptoms. Confirm pesticide choices and '
                        'application instructions with a local agricultural '
                        'expert before use.',
                    icon: Icons.info_outline,
                    color: Color(0xFF8A6515),
                    background: Color(0xFFFFF7E7),
                  ),
                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    onPressed: _loading ? null : _loadTreatment,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Retry'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: appGreen,
                      minimumSize: const Size(0, 48),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// SHARED UI COMPONENTS
// -----------------------------------------------------------------------------

class SectionHeading extends StatelessWidget {
  const SectionHeading({
    super.key,
    required this.title,
    required this.subtitle,
  });

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: darkGreen,
            fontFamily: 'Georgia',
            fontSize: 22,
            fontWeight: FontWeight.w400,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          subtitle,
          style: TextStyle(
            color: const Color(0xFFB8C5BC),
            fontSize: 13,
            height: 1.4,
          ),
        ),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 90,
          child: Text(label, style: TextStyle(color: const Color(0xFFB8C5BC))),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              color: darkGreen,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({
    required this.message,
    required this.icon,
    required this.color,
    required this.background,
  });

  final String message;
  final IconData icon;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(color: color, height: 1.45, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

class _StepCard extends StatelessWidget {
  const _StepCard({
    required this.number,
    required this.title,
    required this.description,
  });

  final String number;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 38,
              width: 42,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: lightGreen,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                number,
                style: const TextStyle(
                  color: darkGreen,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    description,
                    style: TextStyle(
                      color: const Color(0xFFB8C5BC),
                      height: 1.4,
                      fontSize: 13,
                    ),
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

