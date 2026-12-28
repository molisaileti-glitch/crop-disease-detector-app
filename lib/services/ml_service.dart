// lib/services/ml_service.dart
// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
// Runs crop disease prediction directly on device.
// No server needed — fast and works offline.
// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

import 'dart:io';
import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:tflite_flutter/tflite_flutter.dart';
import 'package:image/image.dart' as img;

class MLService {
  static Interpreter? _interpreter;
  static Map<String, dynamic>? _classLabels;
  static bool _isLoaded = false;

  // Disease friendly names
  static const Map<String, String> _friendlyNames = {
    'Pepper__bell___Bacterial_spot':    'Pepper — Bacterial Spot',
    'Pepper__bell___healthy':           'Pepper — Healthy',
    'Potato___Early_blight':            'Potato — Early Blight',
    'Potato___Late_blight':             'Potato — Late Blight',
    'Potato___healthy':                 'Potato — Healthy',
    'Tomato_Bacterial_spot':            'Tomato — Bacterial Spot',
    'Tomato_Early_blight':              'Tomato — Early Blight',
    'Tomato_Late_blight':               'Tomato — Late Blight',
    'Tomato_Leaf_Mold':                 'Tomato — Leaf Mold',
    'Tomato_Septoria_leaf_spot':        'Tomato — Septoria Leaf Spot',
    'Tomato_Spider_mites_Two_spotted_spider_mite': 'Tomato — Spider Mites',
    'Tomato__Target_Spot':              'Tomato — Target Spot',
    'Tomato__Tomato_YellowLeaf__Curl_Virus': 'Tomato — Yellow Leaf Curl Virus',
    'Tomato__Tomato_mosaic_virus':      'Tomato — Mosaic Virus',
    'Tomato_healthy':                   'Tomato — Healthy',
  };

  // Treatment recommendations
  static const Map<String, String> _treatments = {
    'Pepper__bell___Bacterial_spot':
        'Remove infected leaves immediately. Apply copper-based bactericide. Avoid overhead watering.',
    'Pepper__bell___healthy':
        'Your pepper plant looks healthy! Continue regular watering and monitoring.',
    'Potato___Early_blight':
        'Apply fungicide with chlorothalonil or mancozeb. Remove infected leaves.',
    'Potato___Late_blight':
        'URGENT: Remove and destroy infected plants immediately. Apply metalaxyl fungicide.',
    'Potato___healthy':
        'Your potato plant looks healthy! Monitor regularly.',
    'Tomato_Bacterial_spot':
        'Apply copper-based bactericide. Remove infected leaves.',
    'Tomato_Early_blight':
        'Apply mancozeb fungicide. Remove lower infected leaves.',
    'Tomato_Late_blight':
        'URGENT: Apply metalaxyl fungicide immediately. Can destroy crop within days.',
    'Tomato_Leaf_Mold':
        'Improve air circulation. Apply fungicide with chlorothalonil.',
    'Tomato_Septoria_leaf_spot':
        'Remove infected leaves. Apply mancozeb fungicide.',
    'Tomato_Spider_mites_Two_spotted_spider_mite':
        'Apply miticide or insecticidal soap. Spray undersides of leaves.',
    'Tomato__Target_Spot':
        'Apply fungicide with azoxystrobin. Remove infected leaves.',
    'Tomato__Tomato_YellowLeaf__Curl_Virus':
        'No cure. Remove infected plants. Control whitefly population.',
    'Tomato__Tomato_mosaic_virus':
        'No cure. Remove infected plants. Wash hands and tools.',
    'Tomato_healthy':
        'Your tomato plant looks healthy! Continue regular care.',
  };

  // Severity levels
  static const Map<String, String> _severity = {
    'Pepper__bell___Bacterial_spot': 'medium',
    'Pepper__bell___healthy':        'none',
    'Potato___Early_blight':         'medium',
    'Potato___Late_blight':          'high',
    'Potato___healthy':              'none',
    'Tomato_Bacterial_spot':         'medium',
    'Tomato_Early_blight':           'medium',
    'Tomato_Late_blight':            'high',
    'Tomato_Leaf_Mold':              'low',
    'Tomato_Septoria_leaf_spot':     'medium',
    'Tomato_Spider_mites_Two_spotted_spider_mite': 'medium',
    'Tomato__Target_Spot':           'medium',
    'Tomato__Tomato_YellowLeaf__Curl_Virus': 'high',
    'Tomato__Tomato_mosaic_virus':   'high',
    'Tomato_healthy':                'none',
  };

  // ── LOAD MODEL ────────────────────────────────────
  static Future<void> loadModel() async {
    if (_isLoaded) return;

    try {
      // Assets have a package prefix when Crop runs inside the hub.
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      const packagePrefix = 'packages/crop_disease_detector_app/';
      final prefix = manifest.listAssets().contains(
        '${packagePrefix}assets/crop_disease_model.tflite',
      ) ? packagePrefix : '';

      // Load TFLite model from assets
      _interpreter = await Interpreter.fromAsset(
        '${prefix}assets/crop_disease_model.tflite'
      );

      // Load class labels from assets
      final labelsData = await rootBundle.loadString(
        '${prefix}assets/class_labels.json'
      );
      _classLabels = jsonDecode(labelsData);
      _isLoaded = true;

      print('ML model loaded successfully on device');
    } catch (e) {
      print('Failed to load ML model: $e');
      rethrow;
    }
  }

  // ── PREDICT ───────────────────────────────────────
  static Future<Map<String, dynamic>> predict(File imageFile) async {
    // Load model if not already loaded
    await loadModel();

    if (_interpreter == null || _classLabels == null) {
      throw Exception('Model not loaded');
    }

    // ── PREPROCESS IMAGE ────────────────────────────
    // Read image file
    final imageBytes = await imageFile.readAsBytes();
    img.Image? image = img.decodeImage(imageBytes);

    if (image == null) throw Exception('Could not decode image');

    // Resize to 224x224
    image = img.copyResize(image, width: 224, height: 224);

    // Convert to float array and normalize 0-1
    final inputArray = List.generate(
      1,
      (_) => List.generate(
        224,
        (y) => List.generate(
          224,
          (x) {
            final pixel = image!.getPixel(x, y);
            return [
              pixel.r / 255.0,
              pixel.g / 255.0,
              pixel.b / 255.0,
            ];
          },
        ),
      ),
    );

    // ── RUN PREDICTION ──────────────────────────────
    // Output array — 15 disease probabilities
    final outputArray = List.generate(
      1,
      (_) => List.filled(15, 0.0)
    );

    _interpreter!.run(inputArray, outputArray);

    // Get class with highest probability
    final probabilities  = outputArray[0];
    double maxProb       = 0;
    int predictedIndex   = 0;

    for (int i = 0; i < probabilities.length; i++) {
      if (probabilities[i] > maxProb) {
        maxProb        = probabilities[i];
        predictedIndex = i;
      }
    }

    final confidence  = maxProb * 100;
    final diseaseName = _classLabels![predictedIndex.toString()] as String;

    // Extract crop type
    String cropType = 'Unknown';
    if (diseaseName.contains('Tomato')) cropType = 'Tomato';
    else if (diseaseName.contains('Potato')) cropType = 'Potato';
    else if (diseaseName.contains('Pepper')) cropType = 'Pepper';

    return {
      'disease_name':  diseaseName,
      'friendly_name': _friendlyNames[diseaseName] ?? diseaseName,
      'confidence':    double.parse(confidence.toStringAsFixed(2)),
      'treatment':     _treatments[diseaseName] ?? 'Consult an agricultural officer.',
      'severity':      _severity[diseaseName] ?? 'unknown',
      'crop_type':     cropType,
      'low_confidence_warning': confidence < 70,
    };
  }

  // Dispose model when done
  static void dispose() {
    _interpreter?.close();
    _interpreter = null;
    _isLoaded    = false;
  }
}
