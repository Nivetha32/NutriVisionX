import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;

class ApiService {
  static String get baseUrl =>
      kIsWeb ? "http://127.0.0.1:8000" : "http://10.0.2.2:8000";

  // ─── 1. Standard ML Prediction ─────────────────────────────────────────────
  static Future<Map<String, dynamic>?> predictRisk(
      String userId, double sugar, double fat, double salt, double energy) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/predict'),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({
          "user_id": userId,
          "sugar_100g": sugar,
          "fat_100g": fat,
          "salt_100g": salt,
          "energy_100g": energy,
        }),
      );
      if (response.statusCode == 200) return jsonDecode(response.body);
      return null;
    } catch (e) {
      print("API Error [predictRisk]: $e");
      return null;
    }
  }

  // ─── 2. Hybrid ML + Transformer Prediction ─────────────────────────────────
  static Future<Map<String, dynamic>?> predictHybrid(
      String userId, double sugar, double fat, double salt, double energy,
      String ingredientText) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/predict_hybrid'),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({
          "user_id": userId,
          "sugar_100g": sugar,
          "fat_100g": fat,
          "salt_100g": salt,
          "energy_100g": energy,
          "ingredient_text": ingredientText,
        }),
      );
      if (response.statusCode == 200) return jsonDecode(response.body);
      return null;
    } catch (e) {
      print("API Error [predictHybrid]: $e");
      return null;
    }
  }

  // ─── 3. Barcode Scan ────────────────────────────────────────────────────────
  static Future<Map<String, dynamic>?> scanBarcode(
      String userId, String barcode) async {
    try {
      final response =
          await http.get(Uri.parse('$baseUrl/scan/$userId/$barcode'));
      if (response.statusCode == 200) return jsonDecode(response.body);
      return null;
    } catch (e) {
      print("API Error [scanBarcode]: $e");
      return null;
    }
  }

  // ─── 4. OCR Image Upload ────────────────────────────────────────────────────
  static Future<Map<String, dynamic>?> ocrAnalyze(
      Uint8List imageBytes, String filename) async {
    try {
      var request = http.MultipartRequest(
          'POST', Uri.parse('$baseUrl/ocr/analyze'));
      request.files.add(http.MultipartFile.fromBytes('file', imageBytes,
          filename: filename));
      final streamed = await request.send();
      final response = await http.Response.fromStream(streamed);
      if (response.statusCode == 200) return jsonDecode(response.body);
      return null;
    } catch (e) {
      print("API Error [ocrAnalyze]: $e");
      return null;
    }
  }

  // ─── 5. Explicit Save History ───────────────────────────────────────────────
  static Future<bool> saveHistory(Map<String, dynamic> scanData) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/save-history'),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode(scanData),
      );
      return response.statusCode == 200;
    } catch (e) {
      print("API Error [saveHistory]: $e");
      return false;
    }
  }
}

