from transformers import pipeline

# NUTRI-VISION X: Phase 2 Transformer Pipeline
# Using a zero-shot classification transformer to detect semantic dietary risks
semantic_analyzer = pipeline("zero-shot-classification", model="facebook/bart-large-mnli")

# Advanced Semantic Risk Categories for Transformer Analysis
SEMANIC_TARGETS = [
    "carcinogenic additive", 
    "hidden glycemic sweetener", 
    "ultra-processed preservative", 
    "synthetic food dye", 
    "organic natural compound"
]

def analyze_ingredients_with_transformer(ingredient_text: str):
    """
    PHASE 2 CORE: Semantic Feature Extraction via Transformer.
    This goes beyond numbers to understand the 'Risk Profile' of ingredients.
    """
    if not ingredient_text or len(ingredient_text.strip()) < 5:
        return {"semantic_risk_score": 0, "findings": [], "summary": "Insufficient ingredient data for Phase 2."}

    # Tokenize and segment ingredients
    tokens = [t.strip() for t in ingredient_text.split(',') if t.strip()]
    
    semantic_findings = []
    semantic_risk_weight = 0.0
    
    for token in tokens:
        # Run Transformer Inference
        try:
            inference = semantic_analyzer(token, candidate_labels=SEMANIC_TARGETS)
            top_label = inference['labels'][0]
            confidence = inference['scores'][0]
            
            # High Confidence Semantic Risk Detection (> 0.75)
            if top_label != "organic natural compound" and confidence > 0.75:
                semantic_findings.append({
                    "ingredient": token, 
                    "semantic_class": top_label, 
                    "confidence_score": round(confidence, 4)
                })
                # Increment the weight for the Hybrid Fusion Engine
                semantic_risk_weight += 0.5
        except:
            continue

    # Normalize Semantic Weight for Phase 2 Fusion
    semantic_risk_weight = min(semantic_risk_weight, 2.0) 

    return {
        "semantic_risk_score": semantic_risk_weight,
        "findings": semantic_findings,
        "summary": f"NutriVisionX Transformer detected {len(semantic_findings)} high-confidence semantic risks."
    }
