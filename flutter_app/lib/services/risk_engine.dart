import '../models.dart';

class RiskEngine {
  static RiskAssessment assess(Product product, HealthProfile profile) {
    // Extract key nutrients (assume per 100 g/ml or serving as provided)
    final calories = _val(product, "Calories");
    final sugar = _val(product, "Sugar");
    final sodium = _val(product, "Sodium");
    final protein = _val(product, "Protein");
    final fiber = _val(product, "Fiber");
    final satFat = _val(product, "Saturated Fat");
    final transFat = _val(product, "Trans Fat"); // may be 0 or absent

    double score = 0;

    // Base contributions (Adjusted for extreme accuracy)
    // Sugar > 10g is highly concerning for liquids and solids
    score += (sugar > 22.5 ? 60 : (sugar > 10 ? 45 : (sugar > 5 ? 20 : 5))); 
    score += (satFat > 10 ? 40 : (satFat > 3 ? 15 : 0));
    score += (sodium > 1500 ? 30 : (sodium > 400 ? 15 : 0));
    score += (calories > 400 ? 15 : (calories > 150 ? 5 : 0));

    // Protective factors
    score -= _scale(fiber, 0, 20) * 15;
    score -= _scale(protein, 0, 50) * 10;

    // Personalisation — conditions
    if (profile.hasDiabetes) {
      score += _scale(sugar, 0, 50) * 18;
    }
    if (profile.hasHypertension) {
      score += _scale(sodium, 0, 2000) * 18;
    }
    if (profile.hasHeartDisease) {
      score += _scale(satFat, 0, 30) * 16;
      score += _scale(transFat, 0, 3) * 20; // trans fat heavily penalised
    }

    // Personalisation — dietary goals
    if (profile.dietaryGoals.contains(DietaryGoal.weight_loss)) {
      score += _scale(calories, 0, 800) * 8; // caloric density matters
      score -= _scale(fiber, 0, 20) * 4; // fiber helps satiety
      score -= _scale(protein, 0, 50) * 2; // protein helps satiety
    }
    if (profile.dietaryGoals.contains(DietaryGoal.muscle_gain)) {
      // Reward higher protein; slightly penalise sugar spikes
      score -= _scale(protein, 0, 50) * 6;
      score += _scale(sugar, 0, 50) * 6;
    }
    if (profile.dietaryGoals.contains(DietaryGoal.heart_health)) {
      score += _scale(satFat, 0, 30) * 8;
      score += _scale(transFat, 0, 3) * 10;
      score -= _scale(fiber, 0, 20) * 3;
    }
    if (profile.dietaryGoals.contains(DietaryGoal.blood_sugar_control)) {
      score += _scale(sugar, 0, 50) * 10;
      score -= _scale(fiber, 0, 20) * 4; // fiber blunts glucose spikes
    }

    score = score.clamp(0, 100);

    final level = score < 33
        ? RiskLevel.low
        : (score < 66 ? RiskLevel.medium : RiskLevel.high);

    // SHAP-style contributions: concise, explainable
    final shap = <ShapContribution>[
      ShapContribution(
        ingredient: "Calories",
        contribution: _scale(calories, 0, 800) * 0.8,
        explanation: profile.dietaryGoals.contains(DietaryGoal.weight_loss)
            ? "Higher calories increase energy density, which can hinder weight loss."
            : "High calorie content may contribute to weight gain.",
      ),
      ShapContribution(
        ingredient: "Sugar",
        contribution: _scale(sugar, 0, 50) * 0.9,
        explanation: profile.hasDiabetes || profile.dietaryGoals.contains(DietaryGoal.blood_sugar_control)
            ? "Elevated sugar may spike blood glucose — prioritise lower-sugar options."
            : "High sugar can drive rapid glucose spikes.",
      ),
      ShapContribution(
        ingredient: "Sodium",
        contribution: _scale(sodium, 0, 2000) * 0.8,
        explanation: profile.hasHypertension
            ? "High sodium elevates blood pressure — choose low-sodium products."
            : "Excess sodium can increase blood pressure risk.",
      ),
      ShapContribution(
        ingredient: "Saturated Fat",
        contribution: _scale(satFat, 0, 30) * 0.7,
        explanation: profile.hasHeartDisease || profile.dietaryGoals.contains(DietaryGoal.heart_health)
            ? "Saturated fat impacts heart health — prefer lower-sat-fat items."
            : "Higher saturated fat can negatively affect cardiovascular health.",
      ),
      ShapContribution(
        ingredient: "Trans Fat",
        contribution: _scale(transFat, 0, 3) * 1.0,
        explanation: "Trans fat is strongly linked to heart disease; avoid when present.",
      ),
      ShapContribution(
        ingredient: "Fiber",
        contribution: -_scale(fiber, 0, 20),
        explanation: "Fiber supports satiety, gut health, and better glucose control.",
      ),
      ShapContribution(
        ingredient: "Protein",
        contribution: -_scale(protein, 0, 50) * 0.6,
        explanation: profile.dietaryGoals.contains(DietaryGoal.muscle_gain)
            ? "Higher protein supports muscle maintenance and recovery."
            : "Protein improves satiety and supports metabolic health.",
      ),
    ];

    // Warnings (Product Specific)
    final warnings = <String>[];
    if (calories > 400) warnings.add("🚨 Energy Density: ${product.name} contains highly concentrated calories ($calories kcal/100g).");
    if (sodium > 500) warnings.add("⚠️ High Sodium: The salt in ${product.name} may spike your blood pressure.");
    if (sugar > 20) warnings.add("⚠️ Glucose Spike: Eating ${product.name} will rapidly increase your blood sugar due to $sugar g of sugar.");
    if (satFat > 10) warnings.add("⚠️ Artery Risk: Limit ${product.name} due to high saturated fats.");
    if (transFat > 0) warnings.add("🛑 Trans Fat Found: It is chemically advised to completely avoid ${product.name}.");
    // Allergies
    for (final allergen in profile.allergies) {
      if (product.allergens.map((a) => a.toLowerCase()).contains(allergen.toLowerCase())) {
        warnings.add("⛔ SEVERE ALLERGY: ${product.name} contains $allergen.");
      }
    }

    // Recommendations (Tailored to Product Name)
    final recommendations = <String>[];
    recommendations.add("💡 Recommendation: Watch your portion size of ${product.name} to carefully limit your macro intake.");
    
    if (fiber < 5 && product.category != "Desserts" && product.category != "Sugary Snacks") {
      recommendations.add("🥗 Note: ${product.name} lacks dietary fiber. Ensure you balance your daily intake with fruits or vegetables later.");
    }
    
    if (protein < 10 && product.category != "Desserts" && sugar < 15) {
      recommendations.add("🥚 ${product.name} is relatively low in protein. Don't rely on it as a primary energy source.");
    }

    // Diabetes / blood sugar control
    if (profile.hasDiabetes || profile.dietaryGoals.contains(DietaryGoal.blood_sugar_control)) {
      recommendations.add("🩺 Diabetic Alert: ${product.name} will impact your insulin. Prioritize whole-grain options instead.");
    }

    // Hypertension
    if (profile.hasHypertension) {
      recommendations.add("🩺 Blood Pressure: Look for low-sodium alternatives to ${product.name} (<140mg) to protect your heart.");
    }

    // Heart disease / heart health
    if (profile.hasHeartDisease || profile.dietaryGoals.contains(DietaryGoal.heart_health)) {
      recommendations.add("❤️ Cardiac Advice: Swap ${product.name} for foods rich in unsaturated fats (like olive oil or nuts).");
    }

    // Weight loss
    if (profile.dietaryGoals.contains(DietaryGoal.weight_loss)) {
      recommendations.add("📉 Weight Loss: Replace ${product.name} with less calorie-dense vegetables to stay full longer.");
    }

    // Muscle gain
    if (profile.dietaryGoals.contains(DietaryGoal.muscle_gain)) {
      recommendations.add("💪 Hypertrophy: ${product.name} is not optimal for muscle gain. Distribute high-protein foods instead.");
    }

    final summary = level == RiskLevel.low
        ? "Low risk for your profile. Suitable in most scenarios."
        : level == RiskLevel.medium
            ? "Moderate risk for your profile. Consume in moderation."
            : "High risk for your profile. Consider healthier alternatives.";

    return RiskAssessment(
      level: level,
      score: score,
      shapContributions: shap,
      summary: summary,
      warnings: warnings,
      recommendations: recommendations,
    );
  }

  static double _val(Product p, String name) {
    final nutrient = p.nutrients.firstWhere(
      (n) => n.name.toLowerCase() == name.toLowerCase(),
      orElse: () => NutrientInfo(name: name, value: 0, unit: ""),
    );
    return nutrient.value;
  }

  static double _scale(double x, double min, double max) {
    if (max <= min) return 0;
    final v = (x - min) / (max - min);
    return v.clamp(0, 1);
  }
}
