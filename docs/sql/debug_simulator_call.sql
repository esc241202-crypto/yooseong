-- =============================================
-- 시뮬레이터 호출 디버깅 스크립트
-- =============================================

PRINT '=== 1. 현재 P_Device_M 프로시저 상태 확인 ===';
SELECT 
    name, 
    object_id, 
    schema_name(schema_id) as schema_name,
    create_date,
    modify_date
FROM sys.procedures 
WHERE name = 'P_Device_M';

PRINT '';
PRINT '=== 2. P_Device_M 프로시저 매개변수 확인 ===';
SELECT 
    p.name AS parameter_name,
    t.name AS data_type,
    p.max_length,
    p.is_output,
    p.has_default_value,
    p.default_value
FROM sys.parameters p
INNER JOIN sys.types t ON p.user_type_id = t.user_type_id
WHERE p.object_id = OBJECT_ID('dbo.P_Device_M')
ORDER BY p.parameter_id;

PRINT '';
PRINT '=== 3. 시뮬레이터 호출 방식 테스트 ===';
PRINT '시뮬레이터가 호출하는 방식으로 테스트해보겠습니다...';

-- 시뮬레이터가 보통 사용하는 방식 (MODE 없이 호출하는 경우)
PRINT '';
PRINT '테스트 1: MODE 없이 호출 (시뮬레이터 방식)';
BEGIN TRY
    EXEC dbo.P_Device_M @deviceId = 'D0013', @curVal = '123.45';
    PRINT '✅ MODE 없이 호출 성공';
END TRY
BEGIN CATCH
    PRINT '❌ MODE 없이 호출 실패: ' + ERROR_MESSAGE();
END CATCH

-- 정상적인 방식 (MODE 포함)
PRINT '';
PRINT '테스트 2: MODE 포함 호출 (정상 방식)';
BEGIN TRY
    EXEC dbo.P_Device_M @MODE = 'U', @deviceId = 'D0013', @curVal = '123.45';
    PRINT '✅ MODE 포함 호출 성공';
END TRY
BEGIN CATCH
    PRINT '❌ MODE 포함 호출 실패: ' + ERROR_MESSAGE();
END CATCH

PRINT '';
PRINT '=== 4. Device 테이블 현재 상태 ===';
SELECT deviceId, deviceNm, curVal, editdate 
FROM Device 
WHERE deviceId = 'D0013'
ORDER BY editdate DESC;

PRINT '';
PRINT '=== 5. ProductionEvent 테이블 현재 상태 ===';
SELECT TOP 5 event_id, lot_no, weight_kg, event_date, rework_yn
FROM ProductionEvent 
ORDER BY event_date DESC;

PRINT '';
PRINT '=== 6. sp_UpsertProductionEvent 프로시저 직접 테스트 ===';
PRINT '수동으로 sp_UpsertProductionEvent 호출해보겠습니다...';
BEGIN TRY
    EXEC dbo.sp_UpsertProductionEvent @deviceId = 'D0013', @weight_kg = 999.99;
    PRINT '✅ sp_UpsertProductionEvent 직접 호출 성공';
END TRY
BEGIN CATCH
    PRINT '❌ sp_UpsertProductionEvent 직접 호출 실패: ' + ERROR_MESSAGE();
END CATCH

PRINT '';
PRINT '=== 7. 호출 후 ProductionEvent 테이블 상태 ===';
SELECT TOP 5 event_id, lot_no, weight_kg, event_date, rework_yn
FROM ProductionEvent 
ORDER BY event_date DESC;

PRINT '';
PRINT '=== 8. 시뮬레이터 호출 방식 분석 ===';
PRINT '시뮬레이터가 어떤 방식으로 P_Device_M을 호출하는지 확인이 필요합니다.';
PRINT '가능한 호출 방식들:';
PRINT '1. EXEC P_Device_M @deviceId = ''D0013'', @curVal = ''123.45''';
PRINT '2. EXEC P_Device_M ''U'', ''D0013'', '''', '''', '''', ''123.45'', '''', ''Y''';
PRINT '3. EXEC P_Device_M @MODE = ''U'', @deviceId = ''D0013'', @curVal = ''123.45''';

-- 각 방식별 테스트
PRINT '';
PRINT '테스트 3: 위치 매개변수 방식';
BEGIN TRY
    EXEC dbo.P_Device_M 'U', 'D0013', '', '', '', '456.78', '', 'Y';
    PRINT '✅ 위치 매개변수 방식 성공';
END TRY
BEGIN CATCH
    PRINT '❌ 위치 매개변수 방식 실패: ' + ERROR_MESSAGE();
END CATCH

PRINT '';
PRINT '=== 최종 결과 확인 ===';
PRINT 'Device 테이블:';
SELECT deviceId, deviceNm, curVal, editdate 
FROM Device 
WHERE deviceId = 'D0013';

PRINT '';
PRINT 'ProductionEvent 테이블 (최근 5건):';
SELECT TOP 5 event_id, lot_no, weight_kg, event_date, rework_yn
FROM ProductionEvent 
ORDER BY event_date DESC;