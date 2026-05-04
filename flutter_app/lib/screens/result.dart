import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:google_fonts/google_fonts.dart';

class ResultScreen extends StatelessWidget {
  final Map<String, dynamic> predictionData;

  const ResultScreen({super.key, required this.predictionData});

  @override
  Widget build(BuildContext context) {
    if (predictionData['prediction'] == null) {
      return Scaffold(
        appBar: AppBar(title: const Text("Error")),
        body: const Center(child: Text("Could not retrieve prediction data.")),
      );
    }

    final data = predictionData['prediction'];
    final riskLevel = data['risk_level'] ?? data['final_hybrid_risk'] ?? "Unknown";
    final shapImageB64 = data['shap_image_base64'] ?? "";
    final shapImportance = data['shap_importance'] ?? {};
    final nutrition = predictionData['nutrition_parsed'] ?? {};
    final healthAdjustments = data['health_profile_adjustments'] ?? [];
    final aiRecommendations = data['recommendations'] ?? [];
    final semanticNlp = data['semantic_nlp_logic'] ?? {};

    Color riskColor = Colors.green;
    if (riskLevel == 'Medium') riskColor = Colors.orange;
    if (riskLevel == 'High') riskColor = Colors.red;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: Text(predictionData['product_name'] ?? 'Scan Result', 
          style: GoogleFonts.outfit(fontWeight: FontWeight.w600)),
        backgroundColor: riskColor,
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Risk Header Card
            Container(
              padding: const EdgeInsets.symmetric(vertical: 30),
              decoration: BoxDecoration(
                color: riskColor,
                borderRadius: const BorderRadius.only(
                  bottomLeft: Radius.circular(30),
                  bottomRight: Radius.circular(30),
                ),
              ),
              child: Column(
                children: [
                   const Text(
                    "PREDICTED RISK",
                    style: TextStyle(color: Colors.white70, fontSize: 14, letterSpacing: 2),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    riskLevel.toUpperCase(),
                    style: GoogleFonts.outfit(
                        fontSize: 48, fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                ],
              ),
            ),
            
            // Health Warning
            if (healthAdjustments.isNotEmpty)
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.red.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.red.withOpacity(0.5)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.warning_amber_rounded, color: Colors.red),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          healthAdjustments.join(" "),
                          style: TextStyle(color: Colors.red.shade800, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

            // Nutrition Breakdown Pie Chart
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Card(
                color: Colors.white,
                child: Padding(
                  padding: const EdgeInsets.all(20.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text("Nutrition Breakdown", 
                        style: GoogleFonts.outfit(fontSize: 20, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 20),
                      SizedBox(
                        height: 200,
                        child: PieChart(
                          PieChartData(
                            sectionsSpace: 2,
                            centerSpaceRadius: 40,
                            sections: [
                              PieChartSectionData(
                                color: Colors.blue,
                                value: (nutrition['sugar'] ?? 0).toDouble(),
                                title: 'Sugar',
                                radius: 50,
                                titleStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white)
                              ),
                              PieChartSectionData(
                                color: Colors.orange,
                                value: (nutrition['fat'] ?? 0).toDouble(),
                                title: 'Fat',
                                radius: 50,
                                titleStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white)
                              ),
                              PieChartSectionData(
                                color: Colors.green,
                                value: (nutrition['salt'] ?? 0).toDouble() * 10, // scaled for visibility
                                title: 'Salt',
                                radius: 50,
                                titleStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white)
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // AI Recommendations
            if (aiRecommendations.isNotEmpty)
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: Card(
                  color: Colors.green.shade50,
                  child: Padding(
                    padding: const EdgeInsets.all(20.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.tips_and_updates, color: Colors.green),
                            const SizedBox(width: 8),
                            Text("Healthier Alternatives & Advice", 
                              style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.green.shade900)),
                          ],
                        ),
                        const SizedBox(height: 12),
                        ...aiRecommendations.map((rec) => Padding(
                          padding: const EdgeInsets.only(bottom: 8.0),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text("• ", style: TextStyle(fontWeight: FontWeight.bold)),
                              Expanded(child: Text(rec, style: TextStyle(color: Colors.green.shade800))),
                            ],
                          ),
                        )),
                      ],
                    ),
                  ),
                ),
              ),

            // Hybrid NLP Output
            if (semanticNlp.isNotEmpty && semanticNlp['detected_risks'] != null && (semanticNlp['detected_risks'] as List).isNotEmpty)
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: Card(
                  color: Colors.orange.shade50,
                  child: Padding(
                    padding: const EdgeInsets.all(20.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.psychology, color: Colors.orange),
                            const SizedBox(width: 8),
                            Text("NLP Semantic Analysis (BERT)", 
                              style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.orange.shade900)),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(semanticNlp['summary'] ?? "", style: TextStyle(color: Colors.orange.shade800, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 12),
                        ...(semanticNlp['detected_risks'] as List).map((risk) => Padding(
                          padding: const EdgeInsets.only(bottom: 8.0),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(Icons.warning, color: Colors.amber, size: 20),
                              const SizedBox(width: 8),
                              Expanded(child: Text("${risk['ingredient']} - Classified as: ${risk['risk_type']} (${(risk['confidence'] * 100).toStringAsFixed(1)}%)", style: TextStyle(color: Colors.orange.shade900))),
                            ],
                          ),
                        )),
                      ],
                    ),
                  ),
                ),
              ),

            // AI Explanation (SHAP) - Make it readable for normal users
            if (shapImportance is Map && shapImportance.isNotEmpty)
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: Card(
                  color: Colors.white,
                  child: Padding(
                    padding: const EdgeInsets.all(20.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text("Risk Breakdown Factor", 
                          style: GoogleFonts.outfit(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.blue.shade900)),
                        const SizedBox(height: 8),
                        Text(
                          "This table shows which specific ingredients pushed the AI to trigger a $riskLevel risk.",
                          style: TextStyle(color: Colors.grey.shade700, fontSize: 13),
                        ),
                        const SizedBox(height: 16),
                        
                        ...shapImportance.entries.map((e) {
                          String nutrient = e.key;
                          double impact = (e.value as num).toDouble();
                          if (impact < 0.01) return const SizedBox.shrink(); 
                          
                          int flexWidth = (impact * 100).ceil().clamp(1, 100);
                          
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 12.0),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 80,
                                  child: Text(nutrient, style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 13)),
                                ),
                                Expanded(
                                  flex: flexWidth,
                                  child: Container(
                                    height: 12,
                                    decoration: BoxDecoration(
                                      color: Colors.redAccent,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                  ),
                                ),
                                Expanded(flex: 100 - flexWidth, child: Container()),
                                const SizedBox(width: 8),
                                Text("${(impact * 100).toStringAsFixed(1)}%", style: GoogleFonts.outfit(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey.shade700)),
                              ],
                            ),
                          );
                        }).toList(),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }
}
