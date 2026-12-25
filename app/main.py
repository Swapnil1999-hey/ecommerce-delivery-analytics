from pathlib import Path

import joblib
import pandas as pd
from fastapi import FastAPI
from pydantic import BaseModel, Field

BASE = Path(__file__).resolve().parent.parent
model = joblib.load(BASE / "models" / "delivery_model.joblib")
feature_columns = joblib.load(BASE / "models" / "feature_columns.joblib")

app = FastAPI(title="Olist delivery time predictor")


class Order(BaseModel):
    estimated_days: float = Field(gt=0, description="Days between purchase and the estimated delivery date")
    purchase_month: int = Field(ge=1, le=12)
    purchase_dow: int = Field(ge=0, le=6, description="0 = Monday")
    purchase_hour: int = Field(ge=0, le=23)
    n_items: int = Field(ge=1)
    total_price: float = Field(gt=0)
    total_freight: float = Field(ge=0)
    total_weight_g: float = Field(ge=0)
    distance_km: float = Field(ge=0, le=5000, description="Seller to customer distance")
    customer_state: str = Field(min_length=2, max_length=2)
    seller_state: str = Field(min_length=2, max_length=2)


@app.get("/")
def health():
    return {"status": "ok"}


@app.post("/predict")
def predict(order: Order):
    row = order.model_dump()
    row["customer_state"] = row["customer_state"].upper()
    row["seller_state"] = row["seller_state"].upper()
    row["freight_ratio"] = row["total_freight"] / row["total_price"]
    row["same_state"] = int(row["customer_state"] == row["seller_state"])

    df = pd.DataFrame([row])
    df = pd.get_dummies(df, columns=["customer_state", "seller_state"])
    df = df.reindex(columns=feature_columns, fill_value=0)

    days = float(model.predict(df)[0])
    return {"predicted_delivery_days": round(days, 1)}