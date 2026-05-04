from pymongo import MongoClient
import os
from bson.objectid import ObjectId

# MongoDB Connection String (reads from .env)
MONGO_URI = os.getenv("MONGO_URI", "mongodb://localhost:27017")
DB_NAME = os.getenv("DB_NAME", "nutrivisionx_phase2")
client = MongoClient(MONGO_URI)
db = client[DB_NAME]

users = db["users"]
scans = db["scans"]
searches = db["searches"]

def init_db():
    pass # No need for table creation in MongoDB

# --- USERS ---
def save_user(user: dict):
    # Passwords should be hashed in production!
    result = users.insert_one({
        "username": user["username"],
        "email": user["email"],
        "password": user["password"],  
        "diabetic": bool(user.get("diabetic", False)),
        "hypertension": bool(user.get("hypertension", False)),
        "calorie_conscious": bool(user.get("calorie_conscious", False))
    })
    return str(result.inserted_id)

def get_users(limit: int = 50):
    rows = users.find().limit(limit)
    return [{"id": str(r["_id"]), "username": r.get("username"), "email": r.get("email"), 
             "diabetic": r.get("diabetic"), "hypertension": r.get("hypertension")} for r in rows]

def get_user_by_id(user_id: str):
    if not ObjectId.is_valid(user_id): return None
    user = users.find_one({"_id": ObjectId(user_id)})
    if user:
        return {"id": str(user["_id"]), "username": user.get("username"), "email": user.get("email"),
                "diabetic": user.get("diabetic"), "hypertension": user.get("hypertension")}
    return None

def authenticate_user(username: str, password_attempt: str):
    user = users.find_one({"username": username, "password": password_attempt})
    if user:
        return {"id": str(user["_id"]), "username": user["username"]}
    return None

# --- SEARCHES ---
def save_search(search: dict):
    result = searches.insert_one(search)
    return str(result.inserted_id)

def get_searches(user_id: str, limit: int = 50):
    rows = searches.find({"user_id": user_id}).sort("_id", -1).limit(limit)
    return [{"query": r.get("query"), "product_barcode": r.get("product_barcode")} for r in rows]

# --- SCANS ---
def save_scan(scan: dict):
    result = scans.insert_one(scan)
    return str(result.inserted_id)

def get_scans(user_id: str = None, limit: int = 50):
    query = {"user_id": user_id} if user_id else {}
    rows = scans.find(query).sort("_id", -1).limit(limit)
    return [{"product_barcode": r.get("product_barcode"), "risk_level": r.get("risk_level")} for r in rows]
