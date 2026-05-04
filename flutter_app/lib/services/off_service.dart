import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../models.dart';

class OpenFoodFactsService {
  static const _baseHost = 'world.openfoodfacts.org';
  static String get _backend => kIsWeb ? 'http://127.0.0.1:8000' : 'http://10.0.2.2:8000';

  /// Search products by name/keyword (Proxy via Backend to fix CORS)
  static Future<List<Product>> searchProducts(String query, {int pageSize = 15}) async {
    try {
      final url = Uri.parse('$_backend/proxy/search?query=$query');
      
      final res = await http.get(url);
      if (res.statusCode != 200) {
        debugPrint("OFF Search Error: ${res.statusCode}");
        return [];
      }
      
      final data = jsonDecode(res.body);
      final products = (data["products"] as List? ?? []);
      
      return products
          .map<Product>((p) => _mapProduct(p))
          .toList();
    } catch (e) {
      debugPrint("OFF Search Exception: $e");
      return [];
    }
  }

  /// Fetch product by barcode (Proxy via Backend to fix CORS)
  static Future<Product?> fetchByBarcode(String barcode) async {
    try {
      final url = Uri.parse('$_backend/proxy/barcode/$barcode');
      
      final res = await http.get(url);
      if (res.statusCode != 200) {
        debugPrint("OFF Barcode Error: ${res.statusCode}");
        return null;
      }
      
      final body = jsonDecode(res.body);
      final p = body["product"];
      if (p == null) {
        debugPrint("OFF Barcode: Product not found");
        return null;
      }
      return _mapProduct(p);
    } catch (e) {
      debugPrint("OFF Barcode Exception: $e");
      return null;
    }
  }

  /// Map raw JSON to Product model
  static Product _mapProduct(dynamic p) {
    final nutrients = <NutrientInfo>[];

    void addN(String name, dynamic val, String unit) {
      if (val != null) {
        final parsed = double.tryParse(val.toString());
        if (parsed != null) {
          nutrients.add(NutrientInfo(name: name, value: parsed, unit: unit));
        }
      }
    }

    addN("Calories", p["nutriments"]?["energy-kcal_100g"], "kcal");
    addN("Sugar", p["nutriments"]?["sugars_100g"], "g");
    addN("Fat", p["nutriments"]?["fat_100g"], "g");
    addN("Saturated Fat", p["nutriments"]?["saturated-fat_100g"], "g");
    addN("Sodium", p["nutriments"]?["sodium_100g"], "mg");
    addN("Protein", p["nutriments"]?["proteins_100g"], "g");
    addN("Fiber", p["nutriments"]?["fiber_100g"], "g");
    addN("Carbohydrate", p["nutriments"]?["carbohydrates_100g"], "g");
    addN("Salt", p["nutriments"]?["salt_100g"], "g");

    final categoriesRaw = (p["categories"] ?? "").toString();
    final category = categoriesRaw.isNotEmpty
        ? categoriesRaw.split(',').first.trim()
        : "General Food";

    List<String> allergens = [];
    if (p["allergens_tags"] is List) {
      allergens = (p["allergens_tags"] as List)
          .map((e) => e.toString().replaceAll('en:', ''))
          .toList();
    }

    return Product(
      id: (p["_id"] ?? p["id"] ?? "").toString(),
      barcode: (p["code"] ?? "").toString(),
      name: (p["product_name"] ?? p["product_name_en"] ?? "Unknown Product").toString(),
      brand: (p["brands"] ?? "Unknown Brand").toString(),
      imageUrl: p["image_url"] ?? p["image_front_url"] ?? p["image_small_url"],
      ingredients: (p["ingredients_text"] as String?)
              ?.split(RegExp(r',\s*'))
              .where((e) => e.trim().isNotEmpty)
              .toList() ??
          [],
      nutrients: nutrients,
      servingSize: (p["serving_size"] ?? "100 g").toString(),
      allergens: allergens,
      category: category,
    );
  }

  /// Suggest AI-Optimized alternatives by category
  static Future<List<Product>> alternativesByCategory(String category, String originalProductName) async {
    if (category.isEmpty || category == "General Food") {
       // If no category, search broadly using the item's own name as a baseline
       category = originalProductName.split(' ').first; 
    }
    
    // Fetch a larger pool to find better alternatives based on the category/name
    final results = await searchProducts(category, pageSize: 40);
    List<Product> sorted = List.of(results);

    double score(Product p) {
      double sodium = _val(p, "Sodium");
      double sugar = _val(p, "Sugar");
      double fiber = _val(p, "Fiber");
      double protein = _val(p, "Protein");
      double fat = _val(p, "Saturated Fat");
      
      // Algorithm dynamically prioritizes Fiber and Protein, while violently penalizing sugar and sodium
      return (fiber * 2.5 + protein * 1.5) - (sodium * 0.05 + sugar * 1.8 + fat * 1.5);
    }

    sorted.sort((a, b) => score(b).compareTo(score(a)));
    
    // Filter out the exact same product from being a "healthier alternative" to itself
    sorted.removeWhere((p) => p.name.toLowerCase() == originalProductName.toLowerCase());

    return sorted.take(8).toList(); // Show top 8 AI-Ranked alternatives
  }

  static double _val(Product p, String name) {
    return p.nutrients
        .firstWhere(
          (n) => n.name.toLowerCase() == name.toLowerCase(),
          orElse: () => NutrientInfo(name: name, value: 0, unit: ""),
        )
        .value;
  }

  // -------------------------------
  // ✅ NEW FEATURES FOR WEB SUPPORT
  // -------------------------------

  /// OCR prediction (web) — send image bytes to backend
  static Future<Map<String, dynamic>> ocrPredict(List<int> bytes) async {
    try {
      final request = http.MultipartRequest('POST', Uri.parse('$_backend/ocr-predict'));
      request.files.add(http.MultipartFile.fromBytes('file', bytes, filename: 'upload.png'));
      final response = await request.send();
      final resBody = await response.stream.bytesToString();
      return json.decode(resBody) as Map<String, dynamic>;
    } catch (e) {
      return {"error": e.toString()};
    }
  }

  /// Barcode decode (web) — send image bytes to backend
  static Future<Map<String, dynamic>> decodeBarcodeFromImage(List<int> bytes) async {
    try {
      final request = http.MultipartRequest('POST', Uri.parse('$_backend/barcode-decode'));
      request.files.add(http.MultipartFile.fromBytes('file', bytes, filename: 'frame.png'));
      final response = await request.send();
      final resBody = await response.stream.bytesToString();
      return json.decode(resBody) as Map<String, dynamic>;
    } catch (e) {
      return {"error": e.toString()};
    }
  }
}
