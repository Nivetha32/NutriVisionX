import os
import requests
import joblib
import numpy as np
import pandas as pd
from fastapi import FastAPI, HTTPException, Body, UploadFile, File
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel
import uvicorn

from fastapi.concurrency import run_in_threadpool
import asyncio

# Import SQLite helpers
from db import init_db, save_user, get_users, get_user_by_id, save_search, get_searches, save_scan, get_scans, authenticate_user
# Import our new SHAP explain utility
from shap_explain import generate_shap_explanation
# Import OCR module
from ocr import smart_ocr, extract_nutrients_from_text
from nlp_engine import analyze_ingredients_with_transformer

app = FastAPI(
    title="NutriVisionX - Hybrid AI Health Monitoring System",
    description="""
    Advanced Full-Stack System for Nutri-Biometric Monitoring and Food Risk Prediction.
    Implementation Architecture:
    * Phase 1: XGBoost Macro-Nutrient Risk Analysis
    * Phase 2: BERT Transformer Semantic Ingredient Analysis
    * Hybrid Engine: Weighted Fusion for Final Health Scoring
    """,
    version="2.0.0"
)
app.add_middleware(CORSMiddleware, allow_origins=["*"], allow_methods=["*"], allow_headers=["*"])

# Initialize SQLite database
init_db()

# Load Model
MODEL_PATH = os.getenv("MODEL_PATH", os.path.join(os.path.dirname(__file__), "model.pkl"))
if os.path.exists(MODEL_PATH):
    ml_model = joblib.load(MODEL_PATH)
else:
    ml_model = None
    print("Warning: ML Model not found. Please run training script.")

def apply_health_profile(base_risk: int, user_profile: dict):
    """
    IMPLEMENTATION LOGIC: Personalized Risk Adjustment Engine.
    Adjusts the ML-predicted base risk according to medically identified user constraints.
    - Diabetic Profile: Heavily weights sugar-impact features.
    - Hypertension Profile: Increases penalty for Na+ (Sodium) features.
    """
    risk_names = {0: "Low", 1: "Medium", 2: "High"}
    explanation = []
    
    if user_profile:
        # Weighted Risk Promotion Logic
        if user_profile.get("diabetic"):
            base_risk += 1 # Auto-promotion to next severity band
            explanation.append("💡 Medical Override: Severe Glucose Risk detected for Diabetic profile.")
            
        if user_profile.get("hypertension"):
            base_risk += 1 
            explanation.append("💡 Medical Override: Cardiovascular Risk elevated for Hypertension profile.")
            
    # Cap at severity index 2 (High)
    base_risk = min(base_risk, 2)
    return risk_names[base_risk], explanation

from typing import Union

class NutritionInput(BaseModel):
    user_id: Union[str, int] = "default_user"
    sugar_100g: float
    fat_100g: float
    salt_100g: float
    energy_100g: float

class HybridInput(BaseModel):
    user_id: Union[str, int] = "default_user"
    sugar_100g: float
    fat_100g: float
    salt_100g: float
    energy_100g: float
    ingredient_text: str

@app.post("/register")
async def register(user: dict = Body(...)):
    try:
        # Simple register: username, email, password, etc.
        uid = save_user(user)
        return {"id": uid, "status": "success"}
    except Exception as e:
        print(f"!!! REGISTRATION ERROR !!! -> {str(e)}")
        raise HTTPException(status_code=400, detail=str(e))

@app.post("/login")
async def login(credentials: dict = Body(...)):
    user = authenticate_user(credentials.get("username"), credentials.get("password"))
    if user:
        return {"id": user["id"], "username": user["username"], "status": "success"}
    raise HTTPException(status_code=401, detail="Invalid credentials")

@app.post("/predict_hybrid")
async def predict_hybrid_risk(data: HybridInput):
    """
    NUTRI-VISION X: PHASE 2 HYBRID ENGINE.
    Fuses Numerical ML Prediction (XGBoost) with Transformer Semantic Factor Extraction.
    """
    if not ml_model:
        raise HTTPException(status_code=500, detail="Model currently unavailable.")

    # 1. Macro-Nutrient Analysis (Phase 1 Logic - Untouched)
    input_df = pd.DataFrame([{
        "sugar_100g": data.sugar_100g, "fat_100g": data.fat_100g,
        "salt_100g": data.salt_100g, "energy_100g": data.energy_100g
    }])
    def do_ml(): return ml_model.predict(input_df)[0]
    ml_base_idx = await run_in_threadpool(do_ml)

    # 2. Semantic Linguistic Analysis (Phase 2 Transformer)
    def do_nlp(): return analyze_ingredients_with_transformer(data.ingredient_text)
    trans_res = await run_in_threadpool(do_nlp)
    
    # 3. PHASE 2 WEIGTHED FUSION (Hybrid AI Logic)
    # Numerical Score + Semantic Risk Penalty
    hybrid_score = float(ml_base_idx) + trans_res["semantic_risk_score"]
    
    final_risk_index = 0
    if hybrid_score >= 2.0: final_risk_index = 2
    elif hybrid_score >= 0.8: final_risk_index = 1
    else: final_risk_index = 0

    # 4. User Health Profile Personalization
    user_profile = get_user_by_id(data.user_id)
    risk_mapped, rule_overrides = apply_health_profile(final_risk_index, user_profile)

    # Persistence
    save_scan({
        "user_id": data.user_id,
        "product_barcode": "HYBRID_SEMANTIC_SCAN",
        "risk_level": risk_mapped,
        "semantic_insights_count": len(trans_res["findings"])
    })

    return {
        "status": "success",
        "final_hybrid_risk": risk_mapped,
        "phase1_ml_risk": int(ml_base_idx),
        "phase2_transformer_analysis": trans_res,
        "personalized_adjustments": rule_overrides
    }

# ---------------- OCR LABEL ANALYSIS ENDPOINT ----------------
@app.post("/ocr/analyze")
async def ocr_analyze(file: UploadFile = File(...)):
    """Upload a nutrition label image. The AI will try all rotations and extract nutrients."""
    try:
        contents = await file.read()
        
        # Run smart OCR in threadpool to prevent blocking the async loop
        raw_text = await run_in_threadpool(smart_ocr, contents)
        
        if not raw_text.strip():
            return {
                "status": "warning",
                "message": "Could not read any text from the image. Try a clearer photo.",
                "raw_text": "",
                "nutrients": [],
                "product_name": "Unreadable Label",
                "brand": "Unknown",
                "serving_size": "100g",
                "allergens": [],
                "ingredients": [],
            }
        
        # Extract structured nutrients from the OCR text
        nutrients = extract_nutrients_from_text(raw_text)
        
        return {
            "status": "success",
            "raw_text": raw_text[:500],  # first 500 chars for debugging
            "nutrients": nutrients,
            "product_name": "Scanned Label",
            "brand": "Detected via OCR",
            "serving_size": "100g",
            "allergens": [],
            "ingredients": [],
        }
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"OCR processing failed: {str(e)}")

# ---------------- ML PREDICTION ENDPOINT ----------------
@app.post("/predict")
async def predict_risk(data: NutritionInput):
    if not ml_model:
        raise HTTPException(status_code=500, detail="Model currently unavailable.")

    # 1. Prepare data
    input_df = pd.DataFrame([{
        "sugar_100g": data.sugar_100g,
        "fat_100g": data.fat_100g,
        "salt_100g": data.salt_100g,
        "energy_100g": data.energy_100g
    }])
    
    # 2. Predict Base ML Risk using Threading
    try:
        def do_predict():
            return ml_model.predict(input_df)[0]
        base_pred = await run_in_threadpool(do_predict)
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))
        
    # 3. Post-Prediction Health Profile Rules & Personalized Recommendations
    user_profile = get_user_by_id(data.user_id)
    final_risk, rule_explanations = apply_health_profile(base_pred, user_profile)
    
    # 3b. Generate Dynamic Differentiated Recommendations
    recommendations = []
    if data.sugar_100g > 22.5:
        recommendations.append(f"⚠️ High Sugar Warning ({data.sugar_100g}g): We highly recommend swapping this for zero-sugar alternatives or natural sweeteners.")
    elif data.sugar_100g > 10.0:
        recommendations.append(f"💡 Moderate Sugar ({data.sugar_100g}g): Pair this with fiber-rich foods (like nuts) to blunt the rapid glucose spike.")
    else:
        recommendations.append(f"✅ Sugar content is excellently low ({data.sugar_100g}g). Good alternative to high-sugar junk foods.")
        
    if data.salt_100g > 1.5:
        recommendations.append(f"⚠️ High Sodium ({data.salt_100g}g): To reduce water retention and blood pressure risks, swap for potassium-rich alternatives.")
    else:
        recommendations.append(f"✅ Sodium is well within limits ({data.salt_100g}g). Heart-healthy choice!")
        
    if data.fat_100g > 17.5:
        recommendations.append(f"⚠️ High Fat ({data.fat_100g}g): Minimize portion sizes to protect cardiovascular health. Look for baked equivalents.")
    
    if data.energy_100g > 400:
        recommendations.append(f"⚠️ Calorie Dense ({data.energy_100g} kcal): Swap for high-fiber, low-calorie alternatives if weight loss is your goal.")
        
    if user_profile and user_profile.get("diabetic") and data.sugar_100g > 5.0:
        recommendations.append(f"⛔ DIABETIC ALERT: The {data.sugar_100g}g of sugar exceeds medical safety thresholds for your profile. Please consume zero-sugar alternatives.")
        
    # Ensure at least one generic healthier alternative advice is ALWAYS present
    recommendations.append("💡 AI Healthier Alternative: Consider replacing highly processed foods with whole-foods like unsalted almonds or berries.")

    # 4. Generate SHAP Explanation in Threadpool
    feature_names = ["Sugar", "Fat", "Salt", "Energy (kcal)"]
    def do_shap():
        return generate_shap_explanation(ml_model, input_df, feature_names)
    shap_importance, shap_image = await run_in_threadpool(do_shap)
    
    # 5. Save Scan to History
    save_scan({
        "user_id": data.user_id,
        "product_barcode": "MANUAL_INPUT",
        "risk_level": final_risk
    })
    
    return {
        "status": "success",
        "risk_level": final_risk,
        "health_profile_adjustments": rule_explanations,
        "recommendations": recommendations,
        "shap_importance": shap_importance,
        "shap_image_base64": shap_image
    }

# ---------------- BARCODE SCAN ENDPOINT ----------------
@app.get("/scan/{user_id}/{barcode}")
async def scan_barcode(user_id: str, barcode: str):
    if not ml_model:
        raise HTTPException(status_code=500, detail="Model unavailable.")
        
    url = f"https://world.openfoodfacts.org/api/v0/product/{barcode}.json"
    
    try:
        def fetch_api():
            return requests.get(url, headers={"User-Agent": "NutriVisionX/2.0"}, timeout=10).json()
        res = await run_in_threadpool(fetch_api)

        if res.get("status") != 1:
            raise HTTPException(status_code=404, detail="Product not found in Open Food Facts.")
            
        product = res["product"]
        nutriments = product.get("nutriments", {})
        
        # Extract fields
        sugar = float(nutriments.get("sugars_100g", 0.0))
        fat = float(nutriments.get("fat_100g", 0.0))
        salt = float(nutriments.get("salt_100g", 0.0))
        energy = float(nutriments.get("energy-kcal_100g", 0.0))
        
        input_data = NutritionInput(
            user_id=user_id,
            sugar_100g=sugar,
            fat_100g=fat,
            salt_100g=salt,
            energy_100g=energy
        )
        
        # Run prediction directly
        prediction_result = await predict_risk(input_data)
        
        # Save search interaction
        save_search({"user_id": user_id, "query": "Barcode", "product_barcode": barcode})
        # Override the saved scan's product barcode
        
        return {
            "product_name": product.get("product_name", "Unknown Product"),
            "nutrition_parsed": {
                "sugar": sugar, "fat": fat, "salt": salt, "calories": energy
            },
            "prediction": prediction_result
        }
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))

@app.get("/proxy/barcode/{barcode}")
async def proxy_barcode(barcode: str):
    url = f"https://world.openfoodfacts.org/api/v0/product/{barcode}.json"
    headers = {"User-Agent": "NutriVisionX/1.0 - Academic Project"}
    try:
        def fetch_api():
            return requests.get(url, headers=headers, timeout=10).json()
        res = await run_in_threadpool(fetch_api)
        return res
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Barcode Error: {str(e)}")

# ---------------- SEARCH PROXY ENDPOINT (To bypass Flutter Web CORS) ----------------
@app.get("/proxy/search")
async def proxy_search(query: str):
    fields = "product_name,brands,code,image_url,nutriments,categories,ingredients_text,serving_size,allergens_tags,_id"
    url_brand = f"https://world.openfoodfacts.org/api/v2/search?brands_tags={query}&fields={fields}&page_size=15"
    url_category = f"https://world.openfoodfacts.org/api/v2/search?categories_tags_en={query}&fields={fields}&page_size=15"
    headers = {"User-Agent": "NutriVisionX/1.0 - Academic Project"}
    
    def fetch_api():
        try:
            r1 = requests.get(url_brand, headers=headers, timeout=10)
            res1 = r1.json().get('products', []) if r1.status_code == 200 else []
        except Exception:
            res1 = []
            
        try:
            r2 = requests.get(url_category, headers=headers, timeout=10)
            res2 = r2.json().get('products', []) if r2.status_code == 200 else []
        except Exception:
            res2 = []
        
        # Merge and deduplicate by barcode
        merged = {}
        for p in res1 + res2:
            if 'code' in p:
                merged[p['code']] = p
                
        if not merged:
            # Fallback: use the classic search.pl endpoint
            try:
                url_fallback = f"https://world.openfoodfacts.org/cgi/search.pl?search_terms={query}&search_simple=1&action=process&json=1&page_size=15"
                rf = requests.get(url_fallback, headers=headers, timeout=10)
                if rf.status_code == 200:
                    return rf.json()
            except Exception:
                pass
            return {"products": []}
            
        return {"products": list(merged.values())}

    try:
        res = await run_in_threadpool(fetch_api)
        return res
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))

# ---------------- PHASE 2: NAMED ALIASES (as required by spec) ----------------
@app.get("/search-product")
async def search_product(query: str):
    """Phase 2 spec alias for /proxy/search — searches products by name."""
    return await proxy_search(query)

@app.post("/predict-risk")
async def predict_risk_alias(data: HybridInput):
    """Phase 2 spec alias for hybrid risk prediction."""
    return await predict_hybrid_risk(data)

@app.post("/scan-image")
async def scan_image_alias(file: UploadFile = File(...)):
    """Phase 2 spec alias for OCR + NLP image scanning."""
    return await ocr_analyze(file)

@app.post("/save-history")
async def save_history(scan: dict = Body(...)):
    """Phase 2 spec endpoint — explicitly save a scan result to history."""
    try:
        sid = save_scan(scan)
        return {"status": "saved", "id": sid}
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))

# ---------------- USER & HISTORY ENDPOINTS ----------------
class User(BaseModel):
    username: str
    email: str
    password: str
    diabetic: bool = False
    hypertension: bool = False
    calorie_conscious: bool = False

@app.post("/users")
async def create_user(user: User):
    uid = save_user(user.dict())
    return {"id": uid, "username": user.username}

@app.get("/users")
async def list_users():
    return get_users()

@app.get("/users/{user_id}")
async def get_user_endpoint(user_id: str):
    return get_user_by_id(user_id)

@app.get("/searches/{user_id}")
async def list_searches(user_id: str):
    return get_searches(user_id)

@app.get("/scans/{user_id}")
async def list_scans(user_id: str):
    return get_scans(user_id)

# ---------------- RUN ----------------
if __name__ == "__main__":
    uvicorn.run(app, host="0.0.0.0", port=8000)
