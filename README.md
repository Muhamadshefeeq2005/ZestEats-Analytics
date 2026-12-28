# ZestEats Food Delivery Analytics (SQL + Power BI)

An end-to-end analysis of a food delivery platform, ZestEats. I answered 12 business questions from the leadership team in **MySQL**, then built a 5-page interactive **Power BI** dashboard on the same data.

## Dashboard preview

![Overview](images/01_overview.png)
![Restaurants & Cities](images/02_restaurants_cities.png)
![Operations](images/03_operations.png)
![Promotions](images/04_promotions.png)
![Customers](images/05_customers.png)

## Project files

- [SQL queries](sql/zesteats_queries.sql)
- [Power BI dashboard (.pbix)](powerbi/zesteats_dashboard.pbix)
- [PDF export of the dashboard](reports/ZestEats_Dashboard.pdf)

## Business context

| Stakeholder | Question |
|---|---|
| CEO | What share of orders actually become revenue? Who is our single best customer? |
| CRO | Which restaurants beat the platform average order value? Which cuisine and city earn the most? |
| VP Operations | When should delivery partners be online? Which cities are slow? |
| Marketing | How much discount do we give out, and is usage growing? |

## Data

Tables used: `orders`, `deliveries`, `customers`, `restaurants` (plus `order_items`, `menu_items` and `delivery_partners`, which were not needed for these questions).

- 8,500 orders from January 2023 to December 2024
- Order statuses: Delivered, Cancelled, Refunded, Pending

## Tools and techniques

- **SQL (MySQL):** joins (inner, left, anti-join), `GROUP BY` / `HAVING`, conditional aggregation with `CASE`, window functions (`RANK`, `LAG`, `SUM() OVER`), subqueries, CTEs, `COALESCE`, date and time functions
- **Power BI:** data modelling (star schema, date table), DAX measures (`CALCULATE`, `DIVIDE`, `SUMX`, `RELATED`, `ALL`), slicers synced across pages, top-N filters, custom theme

## Key findings

1. **Only 60% of orders become revenue.** 60.08% were delivered, 20.35% cancelled, 9.89% refunded and 9.67% still pending. Delivered revenue is ₹3.81M, with an average order value of ₹745.24.
2. **Revenue stepped up in June 2023.** Orders roughly doubled from May to June 2023 (218 to 423) and stayed high, so monthly delivered revenue rose from about ₹100K to about ₹190K.
3. **Discount cost rose because volume rose.** Total discounts doubled in June 2023, but about 35% of orders used a promo before and after, and the average discount per discounted order stayed around ₹70 to ₹80.
4. **Delivery times are flat.** Average delivery time held at about 35 minutes for two years, and no city is more than 1 minute from the platform average. The claim of an 8-minute increase is not supported by this data.
5. **Dinner is the peak.** Orders peak at 18:00 to 21:00 (497 at hour 19), with a smaller lunch peak at 12:00 to 14:00. Overnight volume is minimal.
6. **Top markets and cuisines.** Delhi earns the most commission (₹163K), followed by Mumbai and Bangalore. Burgers is the top cuisine at ₹0.62M delivered revenue.
7. **Loyal customers drive spend.** The Loyal segment accounts for about 46% of delivered spend, and 67.84% of customers have placed at least 3 orders. The best customer by delivered spend is customer 433 (₹11,779 across 12 orders).

## Decisions and data traps

- **Delivered-only filter** for every revenue metric, because cancelled and refunded orders never produced lasting revenue.
- **Counting all statuses** for activity questions (orders placed, discount usage), because those measure behaviour, not revenue.
- **Grouping by customer ID, not name.** Several customers share names, so grouping by name merged different people and gave the wrong "best customer".
- **Measures built on the right table.** A measure that counted orders from `order_items` silently dropped 822 pending orders, which was caught by reconciling against SQL.
- **Dashboard totals reconciled against SQL** for every key figure.

## Repository structure

```
├── README.md
├── sql/            SQL queries for the 12 questions
├── powerbi/        Power BI file (.pbix)
├── reports/        PDF export of the dashboard
├── images/         Dashboard screenshots
└── data/           Source CSV files (or a note on where to get them)
```

## How to use

1. Open `powerbi/zesteats_dashboard.pbix` in Power BI Desktop (free).
2. Or read `reports/ZestEats_Dashboard.pdf` for a static view.
3. SQL queries are in `sql/` and run in MySQL 8.0.

## Author

Muhamad Shefeeq  |  [LinkedIn](https://www.linkedin.com/in/muhamad-shefeeq)
