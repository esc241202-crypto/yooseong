-- Device 테이블 구조 확인
-- 실제 컬럼명을 파악하기 위한 쿼리

-- 1. Device 테이블의 컬럼 정보 확인
SELECT 
    COLUMN_NAME,
    DATA_TYPE,
    IS_NULLABLE,
    COLUMN_DEFAULT
FROM INFORMATION_SCHEMA.COLUMNS 
WHERE TABLE_NAME = 'Device'
ORDER BY ORDINAL_POSITION;

-- 2. Device 테이블의 데이터 샘플 확인 (상위 5개)
SELECT TOP 5 * FROM Device;

-- 3. Device 테이블의 인덱스 정보 확인
SELECT 
    i.name AS IndexName,
    c.name AS ColumnName,
    ic.key_ordinal AS KeyOrder
FROM sys.indexes i
INNER JOIN sys.index_columns ic ON i.object_id = ic.object_id AND i.index_id = ic.index_id
INNER JOIN sys.columns c ON ic.object_id = c.object_id AND ic.column_id = c.column_id
WHERE i.object_id = OBJECT_ID('Device')
ORDER BY i.name, ic.key_ordinal;