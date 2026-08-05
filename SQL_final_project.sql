create database Customers_transactions;
update	customers set Gender = null where Gender = '';
update	customers set Age = null where Age = '';
alter table customers modify Age int null;
create table transactions
(date_new date,
Id_check int,
ID_client int,
Count_products decimal (10,3),
Sum_payment decimal (10,2)
);
load data infile "C:\\ProgramData\\MySQL\\MySQL Server 8.0\\Uploads\\transactions_info.xlsx - TRANSACTIONS (1).csv"
into table transactions
fields terminated by  ','
lines terminated by  '\n'
ignore 1 rows;
show variables like 'secure_file_priv';

# №1 --------------------------------------------------------------------------------------------------
WITH monthly_activity AS (
SELECT ID_client, DATE_FORMAT(date_new, '%Y-%m') AS month
FROM transactions
WHERE date_new BETWEEN '2015-06-01' AND '2016-06-01'
GROUP BY ID_client, DATE_FORMAT(date_new, '%Y-%m')
),
continuous_clients AS (
    SELECT ID_client
    FROM monthly_activity
    GROUP BY ID_client
    HAVING COUNT(DISTINCT month) = 13
)

SELECT 
t.ID_client,
ROUND(AVG(t.Sum_payment), 2) AS avg_check,
ROUND(SUM(t.Sum_payment)/13,2) AS avg_monthly_sum,
COUNT(t.Id_check) AS total_operations
FROM transactions t
WHERE t.ID_client IN (SELECT ID_client FROM continuous_clients)
AND t.date_new BETWEEN '2015-06-01' AND '2016-06-01'
GROUP BY t.ID_client
ORDER BY t.ID_client;

# №2 --------------------------------------------------------------------------------------------------
WITH monthly_activity AS (
SELECT ID_client, DATE_FORMAT(date_new, '%Y-%m') AS month
FROM transactions
WHERE date_new BETWEEN '2015-06-01' AND '2016-06-01'
GROUP BY ID_client, DATE_FORMAT(date_new, '%Y-%m')
),
continuous_clients AS (
SELECT ID_client
FROM monthly_activity
GROUP BY ID_client
HAVING COUNT(DISTINCT month) = 13
),
-- Общие итоги за год для расчёта долей
yearly_totals AS (
SELECT 
COUNT(Id_check) AS total_operations_year,
SUM(Sum_payment) AS total_sum_year
FROM transactions
WHERE ID_client IN (SELECT ID_client FROM continuous_clients)
AND date_new BETWEEN '2015-06-01' AND '2016-06-01'
),
-- Статистика по месяцам
monthly_stats AS (
SELECT 
DATE_FORMAT(t.date_new, '%Y-%m') AS month,
ROUND(AVG(t.Sum_payment), 2) AS avg_check,
COUNT(t.Id_check) AS monthly_operations,
COUNT(DISTINCT t.ID_client) AS unique_clients,
SUM(t.Sum_payment) AS monthly_sum
FROM transactions t
WHERE t.ID_client IN (SELECT ID_client FROM continuous_clients)
AND t.date_new BETWEEN '2015-06-01' AND '2016-06-01'
GROUP BY DATE_FORMAT(t.date_new, '%Y-%m')
),
-- Статистика по полу в каждом месяце
gender_stats AS (
SELECT
DATE_FORMAT(t.date_new, '%Y-%m') AS month,
COALESCE(c.Gender, 'NA') AS gender,
COUNT(t.Id_check) AS gender_operations,
SUM(t.Sum_payment) AS gender_sum
FROM transactions t
JOIN customers c ON t.ID_client = c.Id_client
WHERE t.ID_client IN (SELECT ID_client FROM continuous_clients)
AND t.date_new BETWEEN '2015-06-01' AND '2016-06-01'
GROUP BY DATE_FORMAT(t.date_new, '%Y-%m'), COALESCE(c.Gender, 'NA')
)
-- Основной результат по месяцам
SELECT 
ms.month,
ms.avg_check AS avg_check_per_month,
ROUND(ms.monthly_operations / 13, 2) AS avg_operations_per_month,
ms.unique_clients AS avg_clients_per_month,
ROUND(ms.monthly_operations * 100.0 / yt.total_operations_year, 2) AS pct_operations_of_year,
ROUND(ms.monthly_sum * 100.0 / yt.total_sum_year, 2) AS pct_sum_of_year,

-- % соотношение по полу
ROUND(MAX(CASE WHEN gs.gender = 'M'  THEN gs.gender_operations END) * 100.0 / ms.monthly_operations, 2) AS pct_M_operations,
ROUND(MAX(CASE WHEN gs.gender = 'F'  THEN gs.gender_operations END) * 100.0 / ms.monthly_operations, 2) AS pct_F_operations,
ROUND(MAX(CASE WHEN gs.gender = 'NA' THEN gs.gender_operations END) * 100.0 / ms.monthly_operations, 2) AS pct_NA_operations,

-- Доля затрат по полу
ROUND(MAX(CASE WHEN gs.gender = 'M'  THEN gs.gender_sum END) * 100.0 / ms.monthly_sum, 2) AS pct_M_sum,
ROUND(MAX(CASE WHEN gs.gender = 'F'  THEN gs.gender_sum END) * 100.0 / ms.monthly_sum, 2) AS pct_F_sum,
ROUND(MAX(CASE WHEN gs.gender = 'NA' THEN gs.gender_sum END) * 100.0 / ms.monthly_sum, 2) AS pct_NA_sum

FROM monthly_stats ms
JOIN gender_stats gs ON ms.month = gs.month
CROSS JOIN yearly_totals yt
GROUP BY ms.month, ms.avg_check, ms.monthly_operations, 
         ms.unique_clients, ms.monthly_sum,
         yt.total_operations_year, yt.total_sum_year
ORDER BY ms.month;

# №3 --------------------------------------------------------------------------------------------------
WITH monthly_activity AS (
SELECT ID_client, DATE_FORMAT(date_new, '%Y-%m') AS month
FROM transactions
WHERE date_new BETWEEN '2015-06-01' AND '2016-06-01'
GROUP BY ID_client, DATE_FORMAT(date_new, '%Y-%m')
),
continuous_clients AS (
SELECT ID_client
FROM monthly_activity
GROUP BY ID_client
HAVING COUNT(DISTINCT month) = 13
),
-- Определение возр. групп
age_groups AS (
SELECT 
t.ID_client,
t.Id_check,
t.Sum_payment,
t.date_new,
CASE 
	WHEN c.Age IS NULL             THEN 'Нет данных'
	WHEN c.Age BETWEEN 0  AND 9    THEN '0-9'
	WHEN c.Age BETWEEN 10 AND 19   THEN '10-19'
	WHEN c.Age BETWEEN 20 AND 29   THEN '20-29'
	WHEN c.Age BETWEEN 30 AND 39   THEN '30-39'
	WHEN c.Age BETWEEN 40 AND 49   THEN '40-49'
	WHEN c.Age BETWEEN 50 AND 59   THEN '50-59'
	WHEN c.Age BETWEEN 60 AND 69   THEN '60-69'
	WHEN c.Age >= 70               THEN '70+'
        END AS age_group,
CASE
	WHEN MONTH(t.date_new) IN (6, 7, 8)    THEN 'Q1 (Июн-Авг 2015)'
	WHEN MONTH(t.date_new) IN (9, 10, 11)  THEN 'Q2 (Сен-Ноя 2015)'
	WHEN MONTH(t.date_new) IN (12, 1, 2)   THEN 'Q3 (Дек 2015-Фев 2016)'
	WHEN MONTH(t.date_new) IN (3, 4, 5)    THEN 'Q4 (Мар-Май 2016)'
	WHEN MONTH(t.date_new) = 6 
			AND YEAR(t.date_new) = 2016    THEN 'Q5 (Июн 2016)'
        END AS quarter
FROM transactions t
JOIN customers c ON t.ID_client = c.Id_client
WHERE t.ID_client IN (SELECT ID_client FROM continuous_clients)
AND t.date_new BETWEEN '2015-06-01' AND '2016-06-01'
),
-- Итоги за весь период по возр. группам
yearly_by_age AS (
SELECT age_group,
COUNT(Id_check) AS total_operations,
ROUND(SUM(Sum_payment), 2) AS total_sum
FROM age_groups
GROUP BY age_group
),
-- Общие итоги за год
yearly_totals AS (
SELECT
COUNT(Id_check) AS total_operations_year,
SUM(Sum_payment) AS total_sum_year
FROM age_groups
)

-- Итог 1: Общая статистика по возр. группам за весь период
SELECT 
ya.age_group,
ya.total_operations,
ya.total_sum,
ROUND(ya.total_operations * 100.0 / yt.total_operations_year, 2) AS pct_operations,
ROUND(ya.total_sum * 100.0 / yt.total_sum_year, 2) AS pct_sum
FROM yearly_by_age ya
CROSS JOIN yearly_totals yt
ORDER BY ya.age_group;

-- Итог 2: Поквартальная статистика по возр. группам
WITH monthly_activity AS (
SELECT ID_client, DATE_FORMAT(date_new, '%Y-%m') AS month
FROM transactions
WHERE date_new BETWEEN '2015-06-01' AND '2016-06-01'
GROUP BY ID_client, DATE_FORMAT(date_new, '%Y-%m')
),
continuous_clients AS (
SELECT ID_client
FROM monthly_activity
GROUP BY ID_client
HAVING COUNT(DISTINCT month) = 13
),
age_groups AS (
SELECT 
t.ID_client,
t.Id_check,
t.Sum_payment,
t.date_new,
	CASE 
		WHEN c.Age IS NULL            THEN 'Нет данных'
		WHEN c.Age BETWEEN 0  AND 9   THEN '0-9'
		WHEN c.Age BETWEEN 10 AND 19  THEN '10-19'
		WHEN c.Age BETWEEN 20 AND 29  THEN '20-29'
		WHEN c.Age BETWEEN 30 AND 39  THEN '30-39'
		WHEN c.Age BETWEEN 40 AND 49  THEN '40-49'
		WHEN c.Age BETWEEN 50 AND 59  THEN '50-59'
		WHEN c.Age BETWEEN 60 AND 69  THEN '60-69'
		WHEN c.Age >= 70              THEN '70+'
	END AS age_group,
	CASE
		WHEN MONTH(t.date_new) IN (6, 7, 8)   THEN 'Q1 (Июн-Авг 2015)'
		WHEN MONTH(t.date_new) IN (9, 10, 11) THEN 'Q2 (Сен-Ноя 2015)'
		WHEN MONTH(t.date_new) IN (12, 1, 2)  THEN 'Q3 (Дек 2015-Фев 2016)'
		WHEN MONTH(t.date_new) IN (3, 4, 5)   THEN 'Q4 (Мар-Май 2016)'
		WHEN MONTH(t.date_new) = 6
			AND YEAR(t.date_new) = 2016       THEN 'Q5 (Июн 2016)'
	END AS quarter
FROM transactions t
JOIN customers c ON t.ID_client = c.Id_client
WHERE t.ID_client IN (SELECT ID_client FROM continuous_clients)
AND t.date_new BETWEEN '2015-06-01' AND '2016-06-01'
),
quarterly_totals AS (
SELECT quarter,
	COUNT(Id_check) AS total_operations_quarter,
	SUM(Sum_payment) AS total_sum_quarter
FROM age_groups
GROUP BY quarter
)

SELECT 
    ag.quarter,
    ag.age_group,
    COUNT(ag.Id_check) AS operations,
    ROUND(SUM(ag.Sum_payment), 2) AS total_sum,
    ROUND(AVG(ag.Sum_payment), 2) AS avg_check,
    ROUND(COUNT(ag.Id_check) * 100.0 / qt.total_operations_quarter, 2) AS pct_operations,
    ROUND(SUM(ag.Sum_payment) * 100.0 / qt.total_sum_quarter, 2) AS pct_sum
FROM age_groups ag
JOIN quarterly_totals qt ON ag.quarter = qt.quarter
GROUP BY ag.quarter, ag.age_group, qt.total_operations_quarter, qt.total_sum_quarter
ORDER BY ag.quarter, ag.age_group;