CREATE DATABASE DynamicPaymentsD_B;
GO

USE DynamicPaymentsD_B;
GO

--- יצירת טבלאות ---

-- טבלת הנתונים  
CREATE TABLE data_t (
    data_id INT IDENTITY(1,1) PRIMARY KEY,
    a FLOAT NOT NULL,
    b FLOAT NOT NULL,
    c FLOAT NOT NULL,
    d FLOAT NOT NULL
);

-- טבלת הנוסחאות  
CREATE TABLE targil_t (
    targil_id INT IDENTITY(1,1) PRIMARY KEY,
    targil VARCHAR(500) NOT NULL,
    tnai VARCHAR(500),
    false_targil VARCHAR(500)
);

-- טבלת התוצאות לכל חישוב
CREATE TABLE results_t (
    results_id INT IDENTITY(1,1) PRIMARY KEY,
    data_id INT NOT NULL,
    targil_id INT NOT NULL,
    method VARCHAR(50) NOT NULL,
    result FLOAT,
    FOREIGN KEY (data_id) REFERENCES data_t(data_id),
    FOREIGN KEY (targil_id) REFERENCES targil_t(targil_id)
);

-- טבלת הלוג לתיעוד זמני ריצה של כל נוסחה
CREATE TABLE log_t (
    log_id INT IDENTITY(1,1) PRIMARY KEY,
    targil_id INT NOT NULL,
    method VARCHAR(50) NOT NULL,
    time_run FLOAT,
    FOREIGN KEY (targil_id) REFERENCES targil_t(targil_id)
);
GO
------מילוי מליון נתונים----
SET NOCOUNT ON;

DBCC CHECKIDENT (data_t, RESEED, 0); 

DECLARE @RowsToInsert INT = 1000000;
DECLARE @i INT = 1;

PRINT 'Starting to insert 1,000,000 rows into data_t...';

BEGIN TRANSACTION
----לולאה המכניסה מיליון שורות במהירות
WHILE @i <= @RowsToInsert
BEGIN
    INSERT INTO data_t (a, b, c, d)
    VALUES (
        CAST(RAND(CHECKSUM(NEWID())) * 1000 AS FLOAT), 
        CAST(RAND(CHECKSUM(NEWID())) * 999 + 1 AS FLOAT), -- נמנע מערך 0 עבור LOG
        CAST(RAND(CHECKSUM(NEWID())) * 1000 AS FLOAT), 
        CAST(RAND(CHECKSUM(NEWID())) * 999 + 1 AS FLOAT) -- נמנע מערך 0 עבור LOG
    );
    SET @i = @i + 1;
END

COMMIT TRANSACTION;
SET NOCOUNT OFF;
GO
PRINT '1,000,000 records inserted into data_t successfully.';

-- מילוי טבלת הנוסחאות 
INSERT INTO targil_t (targil, tnai, false_targil) VALUES
('a + b', NULL, NULL),
('c * 2', NULL, NULL),
('b - a', NULL, NULL),
('d / 4', NULL, NULL),

('(a + b) * 8', NULL, NULL),
('SQRT(POWER(c, 2) + POWER(d, 2))', NULL, NULL), -- שורש ריבועי
('LOG(b) + c', NULL, NULL), 
('ABS(d - b)', NULL, NULL), 

('(b * 2)', 'a > 500', '(b / 2)'), 
('(a + 1)', 'b < 10', '(d - 1)'), 
('1', 'a = c', '0');
GO

UPDATE targil_t 
SET targil = 'IIF(b > 0, LOG(b) + c, NULL)' 
WHERE targil_id = 7 AND targil = 'LOG(b) + c';
GO

CREATE PROCEDURE CalculateDynamicFormulaDB_Refined
    @targil_id INT,
    @method_name VARCHAR(50)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Formula NVARCHAR(MAX);
    DECLARE @Tnai NVARCHAR(MAX);
    DECLARE @FormulaFalse NVARCHAR(MAX);
    DECLARE @SQLCommand NVARCHAR(MAX);
    DECLARE @StartTime DATETIME2 = GETDATE();
	---שליפת הנוסחה והתנאים מהטבלה
    SELECT
        @Formula = targil,
        @Tnai = tnai,
        @FormulaFalse = false_targil
    FROM targil_t
    WHERE targil_id = @targil_id;

    IF @Formula IS NULL RETURN;
	---לוגיקה לבנית הביטוי
    DECLARE @CalculationExpression NVARCHAR(MAX);
    
    SET @Formula = REPLACE(@Formula, '==', '='); 
    
    IF @Tnai IS NULL OR LTRIM(RTRIM(@Tnai)) = '' 
    BEGIN
        SET @CalculationExpression = @Formula;
    END
    ELSE 
    BEGIN
        SET @Tnai = REPLACE(@Tnai, '==', '='); 
        
        IF @FormulaFalse IS NULL OR LTRIM(RTRIM(@FormulaFalse)) = ''
        BEGIN
            SET @FormulaFalse = @Formula;
        END

        SET @CalculationExpression = N'
            CASE 
                WHEN ' + @Tnai + N' THEN (' + @Formula + N') 
                ELSE (' + @FormulaFalse + N') 
            END';
    END

    SET @SQLCommand = N'
        INSERT INTO results_t (data_id, targil_id, method, result)
        SELECT
            data_id,
            ' + CAST(@targil_id AS NVARCHAR(10)) + N',
            ''' + @method_name + N''',
            ' + @CalculationExpression + N'
        FROM data_t;';

    EXEC sp_executesql @SQLCommand;

    DECLARE @EndTime DATETIME2 = GETDATE();
    
    DECLARE @RunTime FLOAT = DATEDIFF(MICROSECOND, @StartTime, @EndTime) / 1000000.0;
	---רישום שמן הריצה לטבלת הלוג
    INSERT INTO log_t (targil_id, method, time_run)
    VALUES (@targil_id, @method_name, @RunTime);
END
GO
---ניקוי תוצאות קודמות
TRUNCATE TABLE results_t;
DELETE FROM log_t WHERE method = 'DB_SP';

DECLARE @targil_id_to_run INT;
DECLARE @method_name VARCHAR(50) = 'DB_SP'; 

DECLARE formula_loop CURSOR LOCAL FAST_FORWARD FOR
    SELECT targil_id
    FROM targil_t
    ORDER BY targil_id;

OPEN formula_loop;
FETCH NEXT FROM formula_loop INTO @targil_id_to_run;

WHILE @@FETCH_STATUS = 0
BEGIN
    PRINT 'Executing Targil ID: ' + CAST(@targil_id_to_run AS VARCHAR(10)) + ' with method ' + @method_name;
    
    -- ביצוע הפרוצדורה המאוחסנת
    EXEC CalculateDynamicFormulaDB_Refined 
        @targil_id = @targil_id_to_run,
        @method_name = @method_name;

    FETCH NEXT FROM formula_loop INTO @targil_id_to_run;
END

CLOSE formula_loop;
DEALLOCATE formula_loop;

PRINT 'All formulas calculated. Results stored in results_t and log_t.';
GO

-------השוואת תוצאות-----
------טבלה ריקה=תוצאות זהות-----
SELECT
    T1.Targil_id,
    T1.Data_id,
    T1.Result AS Result_CSharp,
    T2.Result AS Result_SQL,
    ABS(T1.Result - T2.Result) AS Difference
FROM
    results_t T1
INNER JOIN
    results_t T2 ON T1.Data_id = T2.Data_id AND T1.Targil_id = T2.Targil_id
WHERE
    T1.Method = 'C# .NET Optimized'  -- שיטה ראשונה להשוואה
    AND T2.Method = 'SQL SP'         -- שיטה שנייה להשוואה
    -- חשוב: בדוק רק רשומות שהיו אמורות לחשב בהצלחה בשתי השיטות
    AND T1.Targil_id NOT IN (6, 7)
    AND ABS(T1.Result - T2.Result) > 0.000001  -- חפש הפרשים משמעותיים בלבד (רמת דיוק)
ORDER BY
    Difference DESC;

	


SELECT * FROM results_t ORDER BY method DESC;


	--------ממוצע זמני ריצה
	----מחשב זמן ממוצע של כל נוסחה בכל שיטה
	WITH PerformanceData AS (
    SELECT
        Targil_id,
        Method,
        AVG(Time_run) AS Avg_Time
    FROM
        log_t
    WHERE
        Method IN ('C# .NET Optimized', 'DB_SP')
        AND Targil_id NOT IN (6, 7) 
    GROUP BY
        Targil_id, Method
),----חישוב יחס
SpeedupRatio AS (
    SELECT
        C.Targil_id,
        C.Avg_Time AS CSharp_Time,
        S.Avg_Time AS SQL_Time,
        (S.Avg_Time / C.Avg_Time) AS Speedup_Ratio 
    FROM
        PerformanceData C
    INNER JOIN
        PerformanceData S ON C.Targil_id = S.Targil_id
    WHERE
        C.Method = 'C# .NET Optimized'
        AND S.Method = 'DB_SP'
)
SELECT
    CAST(AVG(Speedup_Ratio) AS DECIMAL(10, 2)) AS Average_Speedup_Ratio,
    CAST(AVG(SQL_Time) AS DECIMAL(10, 2)) AS Avg_SQL_Time,
    CAST(AVG(CSharp_Time) AS DECIMAL(10, 2)) AS Avg_CSharp_Time
FROM
    SpeedupRatio;




	select*from log_t;
		select*from targil_t;
			select*from results_t;
				select*from data_t;