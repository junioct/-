CREATE TABLE raw_requests (
    req_id VARCHAR(10),
    emp_name VARCHAR(150),
    reg_date_str VARCHAR(50),
    resolution_hours VARCHAR(50),
    status VARCHAR(50),
    category VARCHAR(100)
);

LOAD DATA LOCAL INFILE 'C:/xampp/htdocs/data.csv' 
INTO TABLE raw_requests 
FIELDS TERMINATED BY ',' 
LINES TERMINATED BY '\n' 
IGNORE 1 ROWS;

-- проверка на пропуски 
SELECT req_id, emp_name, resolution_hours 
FROM raw_requests 
WHERE resolution_hours IS NULL OR resolution_hours = '';

-- замена
SELECT req_id, emp_name, COALESCE(resolution_hours, '0') AS hours_fixed
FROM raw_requests;

-- дубликаты
SELECT req_id, emp_name, reg_date_str, COUNT(*) as count
FROM raw_requests
GROUP BY req_id, emp_name, reg_date_str
HAVING COUNT(*) > 1;

-- сделать данные уникальными
UPDATE raw_requests 
SET status = CONCAT(UPPER(LEFT(status, 1)), LOWER(SUBSTRING(status, 2)));


CREATE TABLE clean_requests (
    req_id VARCHAR(10),
    emp_name VARCHAR(150),
    reg_date DATE,
    resolution_hours INT,
    status VARCHAR(50),
    category VARCHAR(100)
);


INSERT INTO clean_requests (req_id, emp_name, reg_date, resolution_hours, status, category)
SELECT 
    req_id, 
    emp_name, 
    STR_TO_DATE(reg_date_str, '%Y-%m-%d') AS reg_date,
    CAST(COALESCE(NULLIF(resolution_hours, ''), '0') AS UNSIGNED) AS resolution_hours,
    status, 
    category
FROM raw_requests
WHERE resolution_hours <> '';

-- выбросы
SELECT * FROM clean_requests WHERE resolution_hours > 100;

-- описательная статистика
SELECT 
    AVG(resolution_hours) AS mean_avg,
    STDDEV(resolution_hours) AS std_deviation,
    MIN(resolution_hours) AS min_val,
    MAX(resolution_hours) AS max_val,

    (SELECT resolution_hours FROM clean_requests ORDER BY resolution_hours LIMIT 1 OFFSET (SELECT COUNT(*)/2 FROM clean_requests)) AS median_val,

    (SELECT resolution_hours FROM clean_requests GROUP BY resolution_hours ORDER BY COUNT(*) DESC LIMIT 1) AS mode_val
FROM clean_requests
WHERE resolution_hours < 100; 

-- ранжировыание
SELECT 
    req_id, 
    emp_name, 
    resolution_hours,
    DENSE_RANK() OVER (ORDER BY resolution_hours DESC) AS rank_slow
FROM clean_requests;

-- группы 
SELECT 
    req_id, 
    resolution_hours,
    NTILE(4) OVER (ORDER BY resolution_hours) AS quartile
FROM clean_requests;

-- на сколько чавсов текущая заявка быстрее предыдущей
SELECT 
    req_id, 
    reg_date,
    resolution_hours,
    LAG(resolution_hours, 1) OVER (ORDER BY reg_date) AS prev_hours,
    resolution_hours - LAG(resolution_hours, 1) OVER (ORDER BY reg_date) AS difference
FROM clean_requests;

-- среднее время выполнения за текущую и две предыдущую заявки
SELECT 
    req_id, 
    reg_date,
    resolution_hours,
    AVG(resolution_hours) OVER (
        ORDER BY reg_date 
        ROWS BETWEEN 2 PRECEDING AND CURRENT ROW
    ) AS moving_avg_3
FROM clean_requests;