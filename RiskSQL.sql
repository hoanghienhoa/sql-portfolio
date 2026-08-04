--Tạo database nếu chưa tồn tại
IF DB_ID('risk_db') IS NULL
BEGIN
    CREATE DATABASE risk_db;
END;
GO

-- Chuyển sang database
USE risk_db;
GO

-- Tạo bảng snapshot dư nợ theo tháng
CREATE TABLE loan_snapshot (
    id INT IDENTITY(1,1) PRIMARY KEY,
    report_date DATE NOT NULL,
    loan_id INT NOT NULL,
    customer_id INT NOT NULL,
    province VARCHAR(50),
    loan_balance BIGINT,
    days_past_due INT,
    loan_group INT,
    disbursement_date DATE
);
GO

INSERT INTO loan_snapshot (report_date, loan_id, customer_id, province, loan_balance, days_past_due, loan_group, disbursement_date) VALUES
('2026-01-31', 101, 1, 'Hà Nội',   500000000,   0, 1, '2025-01-15'),
('2026-01-31', 102, 2, 'HCM',      200000000,  15, 2, '2025-03-20'),
('2026-01-31', 103, 3, 'Đà Nẵng', 350000000,  95, 4, '2024-11-10'),
('2026-01-31', 104, 4, 'Hà Nội',   800000000, 200, 5, '2024-06-01'),
('2026-01-31', 105, 5, 'HCM',      150000000,   5, 2, '2025-06-30'),
('2026-02-28', 101, 1, 'Hà Nội',   480000000,   0, 1, '2025-01-15'),
('2026-02-28', 102, 2, 'HCM',      190000000,  45, 3, '2025-03-20'),
('2026-02-28', 103, 3, 'Đà Nẵng', 340000000, 125, 4, '2024-11-10'),
('2026-02-28', 104, 4, 'Hà Nội',   780000000, 230, 5, '2024-06-01'),
('2026-02-28', 105, 5, 'HCM',      145000000,   0, 1, '2025-06-30'),
('2026-03-31', 101, 1, 'Hà Nội',   460000000,   0, 1, '2025-01-15'),
('2026-03-31', 102, 2, 'HCM',      180000000,  75, 3, '2025-03-20'),
('2026-03-31', 103, 3, 'Đà Nẵng', 330000000, 155, 5, '2024-11-10'),
('2026-03-31', 104, 4, 'Hà Nội',   760000000, 260, 5, '2024-06-01'),
('2026-03-31', 105, 5, 'HCM',      140000000,  10, 2, '2025-06-30');
select *
from loan_snapshot
-- 1. AGING REPORT: phân nhóm khoản vay theo DPD buckets
SELECT
    CASE
        WHEN days_past_due = 0 THEN 'Current'
        WHEN days_past_due BETWEEN 1 AND 30 THEN '1-30 DPD'
        WHEN days_past_due BETWEEN 31 AND 60 THEN '31-60 DPD'
        WHEN days_past_due BETWEEN 61 AND 90 THEN '61-90 DPD'
        ELSE '90+ DPD'
    END AS dpd_bucket,

    COUNT(*) AS so_khoan,

    SUM(loan_balance) AS tong_du_no,

    ROUND(
        SUM(loan_balance) * 100.0 /
        SUM(SUM(loan_balance)) OVER (),
        2
    ) AS ty_le_pct

FROM loan_snapshot

GROUP BY
CASE
    WHEN days_past_due = 0 THEN 'Current'
    WHEN days_past_due BETWEEN 1 AND 30 THEN '1-30 DPD'
    WHEN days_past_due BETWEEN 31 AND 60 THEN '31-60 DPD'
    WHEN days_past_due BETWEEN 61 AND 90 THEN '61-90 DPD'
    ELSE '90+ DPD'
END

ORDER BY
MIN(days_past_due);


-- 2. COHORT ANALYSIS: tỷ lệ trả nợ đúng hạn theo tháng giải ngân
WITH cohort AS
(
    SELECT
        CONVERT(char(7), disbursement_date,120) AS cohort_month,

        COUNT(*) AS total_loans,

        SUM(
            CASE
                WHEN days_past_due=0 THEN 1
                ELSE 0
            END
        ) AS on_time

    FROM loan_snapshot

    GROUP BY CONVERT(char(7), disbursement_date,120)
)

SELECT

    cohort_month,

    total_loans,

    on_time,

    ROUND(on_time*100.0/total_loans,1) AS on_time_rate_pct

FROM cohort

ORDER BY cohort_month;


-- 3. NPL TREND: xu hướng nợ xấu theo tháng
WITH monthly_npl AS
(
    SELECT

        CONVERT(char(7),report_date,120) AS thang,

        SUM(loan_balance) AS total,

        SUM(
            CASE
                WHEN loan_group>=3
                THEN loan_balance
                ELSE 0
            END
        ) AS npl

    FROM loan_snapshot

    GROUP BY CONVERT(char(7),report_date,120)
)
SELECT
    thang,
    total,
    npl,

    ROUND(npl * 100.0 / total, 2) AS npl_ratio,

    LAG(ROUND(npl * 100.0 / total, 2))
        OVER (ORDER BY thang) AS npl_ratio_prev,

    ROUND(npl * 100.0 / total, 2)
    -
    LAG(ROUND(npl * 100.0 / total, 2))
        OVER (ORDER BY thang) AS thay_doi

FROM monthly_npl;