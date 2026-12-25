\# E-commerce Sales and Delivery Analytics



\*\*Business question:\*\* why are some Olist orders delivered late, and how does that affect sales and customer reviews?



Dataset: \[Brazilian E-Commerce Public Dataset by Olist](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce) (about 99,000 orders, 2016-2018).



\## Key findings



\- \*\*8.1% of delivered orders arrive late.\*\* Late deliveries peaked in Nov 2017 (about 14%) and Mar 2018 (about 21%).

\- \*\*Late delivery hurts reviews.\*\* Late orders average 2.57 stars against 4.29 for on-time orders. 54% of late orders get 1-2 stars, against 9% of on-time orders (Mann-Whitney and chi-square tests, p < 0.001). This shows an association, not proof of cause.

\- \*\*Delivery time varies by region.\*\* São Paulo averages about 8 days, while northern states such as RR, AP and AM average 26-29 days. The highest late rates are in AL (24%), MA (20%) and PI (16%).

\- \*\*Complaints change with lateness.\*\* In 1-2 star reviews of late orders, 42% mention the order not arriving. For on-time orders, complaints are mostly about the wrong product or damage.



\## Dashboard (Power BI)



!\[Overview](images/dashboard\_overview.png)

!\[Delivery](images/dashboard\_delivery.png)



\## Delivery time model



| Model | MAE (days) | R² |

|---|---|---|

| Baseline (median) | 6.20 | -0.07 |

| Linear regression | 5.23 | 0.24 |

| Random forest (tuned) | 4.79 | 0.33 |



The tuned random forest cuts the error by about 23% against the baseline. Top predictors: same state, distance, and the company's estimated delivery time. Removing the estimate raised MAE only to 4.89 days.



!\[Feature importance](images/feature\_importance.png)



A FastAPI endpoint serves predictions (`app/main.py`).



!\[API](images/api\_prediction.png)



\## Review search



A TF-IDF search over customer review comments, plus a complaint-theme comparison for late vs on-time orders (`rag/retrieval.py`).



!\[Review search](images/review\_search.png)



\## Project structure



```

sql/          SQL queries (basic and advanced)

notebooks/    cleaning, EDA, statistics, features, model

app/          FastAPI prediction API

rag/          review search

powerbi/      Power BI dashboard

images/       charts and screenshots

```



\## How to run



```bash

pip install -r requirements.txt

\# put the Kaggle CSV files in data/, create a PostgreSQL database named olist

\# and add DATABASE\_URL to a .env file

python load\_data.py

python -m uvicorn app.main:app --reload

python rag/retrieval.py

```



\## Limitations



\- The model underpredicts very long deliveries and cannot see carrier delays, strikes or seller handling time (R² 0.33).

\- Late-delivery percentages for small states rest on few orders.

\- The review analysis uses keyword matching on Portuguese text, and the percentages are approximate.

\- Only delivered orders are analysed, so orders that never arrived are not counted as late.



\## Tools



Python, Pandas, NumPy, Scikit-learn, SciPy, SQL, PostgreSQL, SQLAlchemy, Power BI (DAX), FastAPI

