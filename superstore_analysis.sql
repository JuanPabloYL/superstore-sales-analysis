-- =============================
-- Superstore Sales Analysis
-- Dataset: Kaggle Superstore Sales
-- =============================

-- =============================
-- SETUP: Date Format Conversion
-- Converting OrderDate and ShipDate from string to DATE type
-- A backup table is created before any modifications
-- =============================

CREATE TABLE superstore_backup LIKE superstore;
INSERT INTO superstore_backup
SELECT * FROM superstore;

SET SQL_SAFE_UPDATES = 0;

UPDATE superstore
SET OrderDate = STR_TO_DATE(OrderDate, '%c/%e/%Y');

UPDATE superstore
SET ShipDate = STR_TO_DATE(ShipDate, '%c/%e/%Y');

-- =============================
-- ANALYSIS
-- =============================

-- 1. TOP 10 PRODUCTS BY REVENUE
-- Question: Which products generate the most revenue, and are they actually profitable?
-- Finding: High revenue does not guarantee profitability. Heavy discounts in Furniture
-- categories can dramatically impact profit margins even on best-selling products.

SELECT 
    ProductID,
    ProductName,
    SUM(Sale) AS revenue,
    SUM(Profit) AS profit,
    ROUND(SUM(Profit) / SUM(Sales) * 100, 2) AS profit_margin_pct
FROM superstore
GROUP BY ProductID, ProductName
ORDER BY revenue DESC
LIMIT 10;

-- =============================

-- 2. TOP 10 PRODUCTS BY PROFIT MARGIN
-- Question: Which products are the most profitable relative to their revenue?
-- Finding: The highest margin products are not necessarily the highest revenue products,
-- highlighting the importance of balancing volume and profitability.

SELECT 
    ProductID,
    ProductName,
    SUM(Sales) AS revenue,
    SUM(Profit) AS profit,
    ROUND(SUM(Profit) / SUM(Sales) * 100, 2) AS profit_margin_pct
FROM superstore
GROUP BY ProductID, ProductName
ORDER BY profit_margin_pct DESC
LIMIT 10;

-- =============================

-- 3. CUSTOMER SEGMENT CHURN ANALYSIS
-- Question: Which customer segments show the highest churn risk?
-- Method: Orders with a gap of 100+ days since the previous order are flagged
-- as churn signals using the LAG() window function.

WITH order_gaps AS (
    SELECT
        OrderDate,
        CustomerID,
        CustomerName,
        Segment,
        LAG(OrderDate) OVER (PARTITION BY CustomerID ORDER BY OrderDate) AS last_order_date,
        DATEDIFF(
            OrderDate,
            LAG(OrderDate) OVER (PARTITION BY CustomerID ORDER BY OrderDate)
        ) AS days_since_last_order
    FROM superstore
)
SELECT 
    Segment,
    COUNT(*) AS churn_signals,
    ROUND(AVG(days_since_last_order), 2) AS avg_gap_days
FROM order_gaps
WHERE days_since_last_order > 100 
GROUP BY Segment
ORDER BY churn_signals DESC;

-- =============================

-- 4. LOSS-MAKING PRODUCTS ANALYSIS
-- Question: Which products generate losses and why?
-- Finding: Loss-making products are concentrated in Furniture sub-categories.
-- The discount analysis below confirms that heavy discounting (40%+) is the
-- primary driver of negative margins, not low demand.

SELECT
    ProductID,
    ProductName,
    Category,
    SubCategory,
    COUNT(*) AS total_orders,
    ROUND(SUM(Sales), 2) AS total_sales,
    ROUND(SUM(Profit), 2) AS total_profit,
    ROUND(AVG(Discount) * 100, 1) AS avg_discount_pct,
    ROUND(SUM(Profit) / SUM(Sales) * 100, 2) AS profit_margin_pct
FROM superstore
GROUP BY ProductID, ProductName, Category, SubCategory
HAVING total_profit < 0
ORDER BY total_profit ASC;

-- Discount bucket analysis: understanding how discount levels drive losses

SELECT
    SubCategory,
    CASE 
        WHEN Discount = 0    THEN '0% - No Discount'
        WHEN Discount <= 0.2 THEN '1-20% Discount'
        WHEN Discount <= 0.4 THEN '21-40% Discount'
        ELSE '40%+ Heavy Discount'
    END AS discount_bucket,
    COUNT(*) AS total_orders,
    ROUND(SUM(Profit), 2) AS total_profit
FROM superstore
GROUP BY SubCategory, discount_bucket
ORDER BY SubCategory, total_profit ASC;

-- =============================

-- 5. MONTH-OVER-MONTH REVENUE GROWTH BY REGION
-- Question: How is revenue growing month-over-month across regions?

SELECT
    Region,
    year,
    month,
    total_sales,
    LAG(total_sales) OVER (PARTITION BY Region ORDER BY year, month) AS prev_month_sales,
    ROUND(
        (total_sales - LAG(total_sales) OVER (PARTITION BY Region ORDER BY year, month))
        / LAG(total_sales) OVER (PARTITION BY Region ORDER BY year, month) * 10, 2)AS mom_growth_pct
FROM (
    SELECT
        Region,
        EXTRACT(YEAR  FROM OrderDate)     AS year,
        EXTRACT(MONTH FROM OrderDate)     AS month,
        ROUND(SUM(Sales), 2)              AS total_sales
    FROM superstore
    GROUP BY Region, year, month
) AS monthly_sales
ORDER BY Region, year, month;