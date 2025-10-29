-- =============================================
-- ProductionEvent 테이블 업데이트 문제 진단
-- =============================================

PRINT '=== 1. ProductionEvent 테이블 구조 확인 ===';
SELECT 
    COLUMN_NAME,
    DATA_TYPE,
    IS_NULLABLE,
    COLUMN_DEFAULT
FROM INFORMATION_SCHEMA.COLUMNS 
WHERE TABLE_NAME = 'ProductionEvent'
ORDER BY ORDINAL_POSITION;

PRINT '';
PRINT '=== 2. ProductionEvent 테이블 현재 데이터 확인 ===';
SELECT TOP 10 * FROM ProductionEvent ORDER BY created_at DESC;

PRINT '';
PRINT '=== 3. Device 테이블 중량 디바이스 현재 상태 ===';
SELECT deviceId, deviceNm, curVal, editdate 
FROM Device 
WHERE deviceId IN ('D0013', 'D0027')
ORDER BY editdate DESC;

PRINT '';
PRINT '=== 4. sp_UpsertProductionEvent 프로시저 존재 확인 ===';
SELECT 
    name,
    create_date,
    modify_date
FROM sys.objects 
WHERE name = 'sp_UpsertProductionEvent' AND type = 'P';

PRINT '';
PRINT '=== 5. sp_UpsertProductionEvent 프로시저 정의 확인 ===';
SELECT definition 
FROM sys.sql_modules 
WHERE object_id = OBJECT_ID('dbo.sp_UpsertProductionEvent');

PRINT '';
PRINT '=== 6. 수동으로 sp_UpsertProductionEvent 테스트 ===';
PRINT '테스트 실행: EXEC dbo.sp_UpsertProductionEvent @deviceId = ''D0013'', @weight_kg = 123.45';

-- 테스트 실행
DECLARE @test_deviceId VARCHAR(5) = 'D0013';
DECLARE @test_weight DECIMAL(10,3) = 123.45;

PRINT '실행 전 ProductionEvent 레코드 수:';
SELECT COUNT(*) as record_count FROM ProductionEvent;

EXEC dbo.sp_UpsertProductionEvent @deviceId = @test_deviceId, @weight_kg = @test_weight;

PRINT '실행 후 ProductionEvent 레코드 수:';
SELECT COUNT(*) as record_count FROM ProductionEvent;

PRINT '최근 추가된 레코드:';
SELECT TOP 5 * FROM ProductionEvent ORDER BY created_at DESC;

PRINT '';
PRINT '=== 7. P_Device_M 프로시저에서 호출 테스트 ===';
PRINT '테스트 실행: EXEC P_Device_M @MODE=''U'', @deviceId=''D0013'', @curVal=''456.78'', ...';

-- P_Device_M 테스트 (UpdateData 모드)
EXEC P_Device_M 
    @MODE = 'U',
    @deviceId = 'D0013',
    @deviceNm = 'Test Device',
    @unitNm = 'kg',
    @plcAddr = 'test',
    @curVal = '456.78',
    @remark = 'Test Update',
    @useYN = 'Y';

PRINT 'P_Device_M 실행 후 ProductionEvent 최신 데이터:';
SELECT TOP 5 * FROM ProductionEvent ORDER BY created_at DESC;