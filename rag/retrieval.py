import os

import pandas as pd
from dotenv import load_dotenv
from sklearn.feature_extraction.text import TfidfVectorizer
from sklearn.metrics.pairwise import linear_kernel
from sqlalchemy import create_engine

load_dotenv()
engine = create_engine(os.environ["DATABASE_URL"])

SQL = """
SELECT DISTINCT ON (r.order_id)
       r.order_id, r.review_score, r.review_comment_message AS comment,
       c.customer_state,
       (o.order_delivered_customer_date > o.order_estimated_delivery_date) AS is_late
FROM order_reviews r
JOIN orders o ON o.order_id = r.order_id
JOIN customers c ON c.customer_id = o.customer_id
WHERE r.review_comment_message IS NOT NULL
  AND length(trim(r.review_comment_message)) > 15
  AND o.order_status = 'delivered'
ORDER BY r.order_id, r.review_answer_timestamp DESC
"""

reviews = pd.read_sql(SQL, engine).reset_index(drop=True)
reviews["is_late"] = reviews.is_late.astype("boolean").fillna(False).astype(bool)
reviews["norm"] = (reviews.comment.str.lower().str.strip()
                   .str.replace(r"[^\w\s]", "", regex=True))

vectorizer = TfidfVectorizer(strip_accents="unicode", ngram_range=(1, 2),
                             min_df=2, sublinear_tf=True)
matrix = vectorizer.fit_transform(reviews.comment)


def search(query, k=5, late_only=False, max_score=None, min_words=6):
    scores = linear_kernel(vectorizer.transform([query]), matrix).ravel()
    mask = reviews.comment.str.split().str.len() >= min_words
    if late_only:
        mask &= reviews.is_late
    if max_score:
        mask &= reviews.review_score <= max_score
    scores = scores * mask.values
    out, seen = [], set()
    for i in scores.argsort()[::-1]:
        if scores[i] <= 0 or len(out) == k:
            break
        if reviews.norm.iloc[i] in seen:
            continue
        seen.add(reviews.norm.iloc[i])
        out.append(i)
    result = reviews.iloc[out][["review_score", "customer_state", "is_late", "comment"]].copy()
    result["similarity"] = scores[out].round(3)
    return result


THEMES = {
    "delay": ["atraso", "atrasou", "demora", "demorou", "prazo"],
    "not delivered": ["não chegou", "nao chegou", "não recebi", "nao recebi", "não entregue"],
    "wrong product": ["errado", "diferente", "outro produto"],
    "damaged": ["quebrado", "quebrou", "danificado", "defeito", "avariado"],
}


def theme_counts(max_score=2):
    low = reviews[reviews.review_score <= max_score]
    rows = {}
    for name, words in THEMES.items():
        hit = low.norm.str.contains("|".join(words), regex=True)
        rows[name] = {
            "late orders %": round(hit[low.is_late].mean() * 100, 1),
            "on-time orders %": round(hit[~low.is_late].mean() * 100, 1),
        }
    return pd.DataFrame(rows).T


if __name__ == "__main__":
    print(len(reviews), "reviews with comments")
    pd.set_option("display.max_columns", 80)
    pd.set_option("display.width", 250)
    print(search("atraso na entrega", k=5, late_only=True, max_score=2))
    print(theme_counts())