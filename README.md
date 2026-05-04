# NutriVisionX — Hybrid AI Dietary Risk Prediction System

A complete full-stack AI system combining **OCR**, **BERT Transformer NLP**, and **XGBoost/Random Forest ML** to detect dietary risks from food product labels.

---

## 🏗️ System Architecture

```
consume_clone/
├── backend/                    # FastAPI Python Backend
│   ├── main.py                 # All API Endpoints (predict, hybrid, OCR, search)
│   ├── db.py                   # MongoDB Connection & CRUD (pymongo)
│   ├── nlp_engine.py           # BERT Transformer Semantic NLP Analysis
│   ├── ocr.py                  # Smart OCR (Tesseract + OpenCV, 8 orientations)
│   ├── shap_explain.py         # SHAP Explainability (chart + importance dict)
│   ├── risk.py                 # Rule-based fallback risk scoring
│   ├── schemas.py              # Pydantic data models
│   ├── validate_metrics.py     # ML metrics validation
│   ├── image_quality.py        # Image quality checker
│   ├── qr.py                   # QR code handling
│   └── model.pkl               # Trained ML Model (auto-generated)
│
├── dataset/
│   └── openfoodfacts_synthetic.csv   # Training dataset (5000 samples)
│
├── notebooks/                  # ML Training Pipeline
│   ├── train_model.py          # Model training (RF vs XGBoost auto-selects best)
│   ├── preprocess_real_data.py # Data preprocessing
│   ├── generate_curves.py      # Performance curve generation
│   └── plots/                  # ROC, Confusion Matrix, SHAP, Feature Importance charts
│
├── flutter_app/                # Flutter Mobile Frontend
│   └── lib/
│       ├── main.dart           # App entry point & routing
│       ├── models.dart         # Data models
│       ├── providers.dart      # State management (Provider)
│       ├── screens/
│       │   ├── login.dart      # Login page
│       │   ├── register.dart   # Registration page
│       │   ├── home.dart       # Home dashboard
│       │   ├── scan.dart       # Scan hub (camera/search/manual)
│       │   ├── camera_screen.dart       # Live camera input
│       │   ├── barcode_scanner.dart     # Barcode scanning
│       │   ├── nutrition_scanner.dart   # Nutrition label scan
│       │   ├── manual_input.dart        # Manual nutrient entry
│       │   ├── upload_label.dart        # Upload label image (OCR)
│       │   ├── product_details.dart     # Product + risk result
│       │   ├── result.dart     # Risk result with pie chart & SHAP explanation
│       │   ├── history.dart    # Scan history tracking
│       │   └── profile.dart    # Health profile management
│       ├── services/
│       │   ├── api_service.dart    # FastAPI backend calls
│       │   ├── off_service.dart    # Open Food Facts API integration
│       │   └── risk_engine.dart    # Client-side risk logic
│       └── widgets/
│           ├── result_card.dart    # Risk result card widget
│           └── shap_chart.dart     # SHAP chart display widget
│
├── .env                        # Environment config (MONGO_URI, TESSERACT_PATH)
└── requirements.txt            # Python dependencies
```

---

## 🚀 Setup & Run Guide

### 1. Prerequisites
- Python 3.10+
- Flutter SDK (≥3.0)
- MongoDB (local or Atlas)
- Tesseract OCR installed at `C:\Program Files\Tesseract-OCR\tesseract.exe`

### 2. Backend Setup
```bash
# Create virtual environment
python -m venv .venv
.venv\Scripts\activate      # Windows
# source .venv/bin/activate  # Linux/Mac

# Install dependencies
pip install -r requirements.txt
```

### 3. Configure Environment
Edit `.env`:
```env
MONGO_URI=mongodb://localhost:27017
DB_NAME=nutrivisionx_phase2
TESSERACT_PATH=C:\Program Files\Tesseract-OCR\tesseract.exe
```

### 4. Train the ML Model
```bash
python notebooks/train_model.py
```
- Auto-selects best model between XGBoost and Random Forest
- Saves `backend/model.pkl`
- Generates ROC curve, Confusion Matrix, SHAP plots in `notebooks/plots/`

### 5. Start the Backend
```bash
python backend/main.py
```
- API available at: `http://127.0.0.1:8000`
- Swagger docs at: `http://127.0.0.1:8000/docs`

### 6. Run the Flutter App
```bash
cd flutter_app
flutter pub get
flutter run -d chrome   # or use your Android/iOS emulator
```

---

## 🔌 Key API Endpoints

| Endpoint | Method | Description |
|---|---|---|
| `/register` | POST | User registration |
| `/login` | POST | User login |
| `/predict` | POST | ML-only numerical risk prediction |
| `/predict_hybrid` | POST | **Hybrid AI** (XGBoost + BERT Transformer) |
| `/ocr/analyze` | POST | Upload label image → extract nutrients |
| `/scan/{user_id}/{barcode}` | GET | Barcode scan via Open Food Facts |
| `/proxy/search` | GET | Product name search proxy |
| `/scans/{user_id}` | GET | User scan history |
| `/users/{user_id}` | GET | User health profile |

---

## 🧪 Test with Postman

### Hybrid Risk Prediction
**POST** `/predict_hybrid`
```json
{
  "user_id": "abc123",
  "sugar_100g": 35.0,
  "fat_100g": 20.0,
  "salt_100g": 2.1,
  "energy_100g": 550.0,
  "ingredient_text": "High Fructose Corn Syrup, Sodium Benzoate, Tartrazine"
}
```

### Barcode Scan (Nutella)
**GET** `/scan/abc123/3017620422003`

---

## 🧠 AI Architecture

| Layer | Technology | Purpose |
|---|---|---|
| OCR | Tesseract + OpenCV | Extract text from food label images |
| Transformer NLP | facebook/bart-large-mnli | Semantic risk detection in ingredients |
| ML Model | XGBoost / Random Forest | Numerical nutrient risk classification |
| Explainability | SHAP TreeExplainer | Feature importance & human-readable reasoning |
| Hybrid Engine | Weighted Score Fusion | Combines NLP + ML into final Low/Medium/High risk |
| Database | MongoDB (pymongo) | Users, scan history, product data |

---

Developed as a complete working implementation of the **NutriVisionX** Phase 2 Hybrid AI Dietary Risk Prediction System.
