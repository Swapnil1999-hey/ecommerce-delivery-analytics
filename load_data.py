import os
from pathlib import Path

import pandas as pd
from dotenv import load_dotenv
from sqlalchemy import create_engine

load_dotenv()
engine = create_engine(os.environ["DATABASE_URL"])

files = list(Path("data").glob("*.csv"))
if not files:
    raise SystemExit("No CSV files found in the data folder")

for file in files:
    table = file.stem.replace("olist_", "").replace("_dataset", "")
    df = pd.read_csv(file)

    # Convert date columns from text to datetime
    for col in df.columns:
        if col.endswith(("_timestamp", "_date", "_at")):
            df[col] = pd.to_datetime(df[col])

    df.to_sql(table, engine, if_exists="replace", index=False, chunksize=10000)
    print(f"{table}: {len(df)} rows loaded")