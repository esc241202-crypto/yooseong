-- =============================================
-- P_Device_M 프로시저 - 완전한 버전
-- PLC 디바이스 데이터 처리 및 생산 이벤트 자동 생성
-- =============================================

-- =============================================
-- 트리거 및 종속성 확인
-- =============================================
PRINT '=== Device 테이블 트리거 확인 ===';
SELECT 
    t.name AS trigger_name,
    t.object_id,
    t.parent_id,
    OBJECT_NAME(t.parent_id) AS table_name,
    t.is_disabled,
    t.create_date,
    t.modify_date
FROM sys.triggers t
WHERE t.parent_id = OBJECT_ID('dbo.Device')
   OR t.name LIKE '%Device%'
   OR t.name LIKE '%P_Device_M%';

PRINT '트리거 정의 내용 확인:';
SELECT 
    t.name AS trigger_name,
    m.definition
FROM sys.triggers t
INNER JOIN sys.sql_modules m ON t.object_id = m.object_id
WHERE t.parent_id = OBJECT_ID('dbo.Device')
   OR m.definition LIKE '%P_Device_M%'
   OR m.definition LIKE '%sp_AppendProductionEvent_Random%';

PRINT '=== 모든 데이터베이스 객체에서 P_Device_M 참조 확인 ===';
SELECT 
    o.name AS object_name,
    o.type_desc AS object_type,
    m.definition
FROM sys.objects o
INNER JOIN sys.sql_modules m ON o.object_id = m.object_id
WHERE m.definition LIKE '%P_Device_M%'
   OR m.definition LIKE '%sp_AppendProductionEvent_Random%';
GO

-- =============================================
-- 먼저 sp_UpsertProductionEvent 프로시저 정의
-- =============================================
IF OBJECT_ID('dbo.GetCurrentLotNo', 'FN') IS NOT NULL
    DROP FUNCTION dbo.GetCurrentLotNo;
GO

CREATE FUNCTION dbo.GetCurrentLotNo(@deviceId VARCHAR(5))
RETURNS NVARCHAR(20)
AS
BEGIN
    DECLARE @currentTime VARCHAR(6) = FORMAT(GETDATE(), 'HHmmss');
    DECLARE @wrkDiv CHAR(1);
    DECLARE @lotNo NVARCHAR(20);
    
    -- deviceId에 따라 wrkDiv 결정
    SET @wrkDiv = CASE 
        WHEN @deviceId = 'D0013' THEN '1'  -- 작업대 1
        WHEN @deviceId = 'D0027' THEN '2'  -- 작업대 2
        ELSE '1'  -- 기본값
    END;
    
    SELECT @lotNo = LotNo
    FROM dbo.VI_LOTNO
    WHERE wrkDiv = @wrkDiv
      AND @currentTime BETWEEN stTim AND edTim;
    
    RETURN @lotNo;
END
GO

IF OBJECT_ID('dbo.sp_UpsertProductionEvent', 'P') IS NOT NULL
    DROP PROCEDURE dbo.sp_UpsertProductionEvent;
GO

CREATE PROCEDURE dbo.sp_UpsertProductionEvent
    @deviceId       VARCHAR(5),
    @weight_kg      DECIMAL(10,3)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    
    DECLARE @lotNo NVARCHAR(20);
    DECLARE @rework_rate FLOAT = 0.05; -- 5% 재작업 확률
    DECLARE @rework_yn CHAR(1) = CASE WHEN RAND() < @rework_rate THEN 'Y' ELSE 'N' END;
    
    -- 현재 시간에 맞는 로트번호 조회 (deviceId 기반)
    SET @lotNo = dbo.GetCurrentLotNo(@deviceId);
    
    IF @lotNo IS NULL
    BEGIN
        PRINT '현재 시간에 해당하는 로트번호가 없습니다. 작업시간을 확인해주세요.';
        RETURN;
    END
    
    -- 기존 레코드 확인 후 업서트 (lot_no만으로 구분)
    IF EXISTS (
        SELECT 1 FROM dbo.ProductionEvent 
        WHERE lot_no = @lotNo
    )
    BEGIN
        -- 업데이트: 중량과 시간 갱신
        UPDATE dbo.ProductionEvent 
        SET weight_kg = @weight_kg,
            event_date = GETDATE(),
            rework_yn = @rework_yn
        WHERE lot_no = @lotNo;
        
        PRINT '로트번호 ' + @lotNo + ' (' + @deviceId + ') 업데이트 완료';
    END
    ELSE
    BEGIN
        -- 삽입: 새 레코드 생성
        INSERT INTO dbo.ProductionEvent (
            event_date, lot_no, weight_kg, work_time_min, 
            rework_yn, created_at
        )
        VALUES (
            GETDATE(), @lotNo, @weight_kg, 0.0, 
            @rework_yn, GETDATE()
        );
        
        PRINT '로트번호 ' + @lotNo + ' (' + @deviceId + ') 신규 생성 완료';
    END
END
GO

-- =============================================
-- P_Device_M 프로시저 정의
-- =============================================

-- 데이터베이스의 모든 P_Device_M 관련 프로시저 확인
PRINT '=== 데이터베이스 프로시저 상태 확인 ===';
SELECT 
    name, 
    object_id, 
    schema_name(schema_id) as schema_name,
    create_date,
    modify_date
FROM sys.procedures 
WHERE name LIKE '%P_Device_M%' OR name LIKE '%Device%';
GO

-- 모든 스키마에서 P_Device_M 프로시저 강제 삭제
DECLARE @sql NVARCHAR(MAX) = '';
SELECT @sql = @sql + 'DROP PROCEDURE ' + QUOTENAME(SCHEMA_NAME(schema_id)) + '.' + QUOTENAME(name) + ';' + CHAR(13)
FROM sys.procedures 
WHERE name = 'P_Device_M';

IF LEN(@sql) > 0
BEGIN
    PRINT '기존 P_Device_M 프로시저들을 모두 삭제합니다:';
    PRINT @sql;
    EXEC sp_executesql @sql;
END
ELSE
BEGIN
    PRINT '삭제할 P_Device_M 프로시저가 없습니다.';
END
GO

-- 새 프로시저 생성
PRINT 'P_Device_M 프로시저를 새로 생성합니다...';
GO

CREATE PROCEDURE dbo.P_Device_M
    @deviceId VARCHAR(5),
    @curVal DECIMAL(10,3)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    
    DECLARE @deviceExists INT = 0;
    DECLARE @prevVal DECIMAL(10,2) = 0;
    
    BEGIN TRY
        -- Device 테이블에서 현재 장치 정보 확인 및 업데이트
        SELECT @deviceExists = COUNT(*), @prevVal = ISNULL(MAX(curVal), 0)
        FROM dbo.Device 
        WHERE deviceId = @deviceId;
        
        -- 장치가 존재하지 않으면 새로 추가
        IF @deviceExists = 0
        BEGIN
            INSERT INTO dbo.Device (deviceId, deviceNm, unitNm, plcAddr, curVal, remark, useYN, editdate)
            VALUES (@deviceId, '', '', @deviceId, @curVal, '', 'Y', GETDATE());
            
            PRINT '새 장치가 추가되었습니다: ' + @deviceId;
        END
        ELSE
        BEGIN
            -- 기존 장치의 curVal과 editdate 업데이트
            UPDATE dbo.Device 
            SET curVal = @curVal, 
                editdate = GETDATE()
            WHERE deviceId = @deviceId;
            
            PRINT '장치 정보가 업데이트되었습니다: ' + @deviceId + ' (이전값: ' + CAST(@prevVal AS VARCHAR(20)) + ' -> 현재값: ' + CAST(@curVal AS VARCHAR(20)) + ')';
        END
        
        -- =============================================
        -- 생산 이벤트 자동 처리 로직 추가
        -- =============================================
        
        -- D0013 (1번 작업대) 중량 데이터 처리
        IF @deviceId = 'D0013' AND @curVal > 0
        BEGIN
            EXEC dbo.sp_UpsertProductionEvent @deviceId = 'D0013', @weight_kg = @curVal;
            PRINT 'D0013 생산 이벤트 처리 완료: ' + CAST(@curVal AS VARCHAR(20)) + 'kg';
        END
        
        -- D0027 (2번 작업대) 중량 데이터 처리
        IF @deviceId = 'D0027' AND @curVal > 0
        BEGIN
            EXEC dbo.sp_UpsertProductionEvent @deviceId = 'D0027', @weight_kg = @curVal;
            PRINT 'D0027 생산 이벤트 처리 완료: ' + CAST(@curVal AS VARCHAR(20)) + 'kg';
        END
        
        -- 기타 디바이스별 특별 처리 로직 (필요시 추가)
        /*
        -- 예시: 온도 센서 처리
        IF @deviceId LIKE 'T%' AND (@curVal > 80 OR @curVal < 10)
        BEGIN
            -- 온도 알람 처리
            PRINT '온도 경고: ' + @deviceId + ' = ' + CAST(@curVal AS VARCHAR(20)) + '°C';
        END
        
        -- 예시: 압력 센서 처리  
        IF @deviceId LIKE 'P%' AND @curVal > 100
        BEGIN
            -- 압력 알람 처리
            PRINT '압력 경고: ' + @deviceId + ' = ' + CAST(@curVal AS VARCHAR(20)) + 'bar';
        END
        */
        
    END TRY
    BEGIN CATCH
        DECLARE @ErrorMessage NVARCHAR(4000) = ERROR_MESSAGE();
        DECLARE @ErrorSeverity INT = ERROR_SEVERITY();
        DECLARE @ErrorState INT = ERROR_STATE();
        
        PRINT 'P_Device_M 에러 발생:';
        PRINT '디바이스: ' + @deviceId;
        PRINT '값: ' + CAST(@curVal AS VARCHAR(20));
        PRINT '에러: ' + @ErrorMessage;
        
        -- 에러를 다시 발생시켜 호출자에게 전달
        RAISERROR(@ErrorMessage, @ErrorSeverity, @ErrorState);
    END CATCH
END
GO

PRINT '✅ P_Device_M 프로시저 생성 완료!';

-- 생성된 프로시저 검증
PRINT '=== 생성된 프로시저 검증 ===';
SELECT 
    name, 
    object_id, 
    schema_name(schema_id) as schema_name,
    create_date,
    modify_date
FROM sys.procedures 
WHERE name = 'P_Device_M';

-- 프로시저 정의 내용 확인 (sp_AppendProductionEvent_Random 호출 여부 체크)
PRINT '프로시저 정의에서 잘못된 호출 확인:';
SELECT 
    OBJECT_NAME(object_id) as procedure_name,
    definition
FROM sys.sql_modules 
WHERE object_id = OBJECT_ID('dbo.P_Device_M')
  AND definition LIKE '%sp_AppendProductionEvent_Random%';

IF @@ROWCOUNT = 0
    PRINT '✅ 올바른 프로시저가 생성되었습니다 (sp_AppendProductionEvent_Random 호출 없음)';
ELSE
    PRINT '❌ 경고: 프로시저에 여전히 sp_AppendProductionEvent_Random 호출이 있습니다!';
GO

-- =============================================
-- 프로시저 테스트
-- =============================================
PRINT '=== P_Device_M 프로시저 테스트 ===';

-- 테스트를 위해 Device 테이블의 트리거 임시 비활성화
PRINT '테스트를 위해 Device 테이블 트리거 임시 비활성화...';
DECLARE @disable_sql NVARCHAR(MAX) = '';
SELECT @disable_sql = @disable_sql + 'DISABLE TRIGGER ' + QUOTENAME(name) + ' ON dbo.Device;' + CHAR(13)
FROM sys.triggers 
WHERE parent_id = OBJECT_ID('dbo.Device');

IF LEN(@disable_sql) > 0
BEGIN
    PRINT '비활성화할 트리거들:';
    PRINT @disable_sql;
    EXEC sp_executesql @disable_sql;
    PRINT '✅ 트리거 비활성화 완료';
END
ELSE
BEGIN
    PRINT 'Device 테이블에 비활성화할 트리거가 없습니다.';
END

-- 테스트 전 Device 테이블 상태 확인
PRINT '테스트 전 Device 테이블 상태:';
SELECT deviceId, deviceNm, curVal, editdate 
FROM dbo.Device 
WHERE deviceId IN ('D0013', 'D0027', 'D0001')
ORDER BY deviceId;

PRINT '';

-- 테스트 1: D0013 중량 데이터
PRINT '테스트 1: D0013 중량 데이터 처리';
EXEC dbo.P_Device_M @deviceId = 'D0013', @curVal = 15.5;

PRINT '';

-- 테스트 2: D0027 중량 데이터  
PRINT '테스트 2: D0027 중량 데이터 처리';
EXEC dbo.P_Device_M @deviceId = 'D0027', @curVal = 12.3;

PRINT '';

-- 테스트 3: 기타 디바이스
PRINT '테스트 3: 기타 디바이스 처리';
EXEC dbo.P_Device_M @deviceId = 'D0001', @curVal = 100.0;

PRINT '';

-- 테스트 후 Device 테이블 상태 확인
PRINT '테스트 후 Device 테이블 상태:';
SELECT deviceId, deviceNm, curVal, editdate 
FROM dbo.Device 
WHERE deviceId IN ('D0013', 'D0027', 'D0001')
ORDER BY deviceId;

-- ProductionEvent 테이블에 생성된 데이터 확인
PRINT '';
PRINT '생성된 ProductionEvent 데이터:';
SELECT TOP 10 event_id, lot_no, weight_kg, event_date, rework_yn
FROM dbo.ProductionEvent 
ORDER BY event_date DESC;

-- 결과 확인
PRINT '=== 처리 결과 확인 ===';
SELECT 'Device 테이블:' AS TableName;
SELECT * FROM Device WHERE deviceId IN ('D0013', 'D0027', 'D0001');

PRINT '';
SELECT 'ProductionEvent 테이블 (최근 5건):' AS TableName;
SELECT TOP 5 * FROM dbo.ProductionEvent ORDER BY event_id DESC;

-- 테스트 완료 후 Device 테이블 트리거 다시 활성화
PRINT '테스트 완료 - Device 테이블 트리거 다시 활성화...';
DECLARE @enable_sql NVARCHAR(MAX) = '';
SELECT @enable_sql = @enable_sql + 'ENABLE TRIGGER ' + QUOTENAME(name) + ' ON dbo.Device;' + CHAR(13)
FROM sys.triggers 
WHERE parent_id = OBJECT_ID('dbo.Device');

IF LEN(@enable_sql) > 0
BEGIN
    PRINT '활성화할 트리거들:';
    PRINT @enable_sql;
    EXEC sp_executesql @enable_sql;
    PRINT '✅ 트리거 활성화 완료';
END

PRINT '';
PRINT '=== 트리거 수정 ===';
PRINT '문제의 원인인 trg_Device_append_event 트리거를 수정합니다...';

-- 기존 트리거 삭제
IF OBJECT_ID('dbo.trg_Device_append_event', 'TR') IS NOT NULL
BEGIN
    DROP TRIGGER dbo.trg_Device_append_event;
    PRINT '✅ 기존 trg_Device_append_event 트리거 삭제 완료';
END
GO

-- 새로운 트리거 생성 (올바른 프로시저 호출)
CREATE TRIGGER dbo.trg_Device_append_event
ON dbo.Device
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    
    -- 변경된 각 행에 대해 sp_UpsertProductionEvent 호출
    DECLARE @deviceId VARCHAR(5);
    DECLARE @curVal DECIMAL(10,3);
    
    -- 커서를 사용하여 변경된 모든 행 처리
    DECLARE device_cursor CURSOR FOR
    SELECT deviceId, curVal 
    FROM inserted 
    WHERE deviceId IN ('D0013', 'D0027'); -- 중량 관련 디바이스만 처리
    
    OPEN device_cursor;
    FETCH NEXT FROM device_cursor INTO @deviceId, @curVal;
    
    WHILE @@FETCH_STATUS = 0
    BEGIN
        -- 올바른 매개변수와 함께 프로시저 호출
        EXEC dbo.sp_UpsertProductionEvent @deviceId = @deviceId, @weight_kg = @curVal;
        FETCH NEXT FROM device_cursor INTO @deviceId, @curVal;
    END
    
    CLOSE device_cursor;
    DEALLOCATE device_cursor;
END;
GO

PRINT '✅ trg_Device_append_event 트리거 수정 완료 (sp_UpsertProductionEvent 호출로 변경)';

-- 수정된 트리거 검증
PRINT '=== 수정된 트리거 검증 ===';
SELECT 
    name as trigger_name,
    OBJECT_NAME(parent_id) as table_name,
    is_disabled,
    create_date,
    modify_date
FROM sys.triggers 
WHERE name = 'trg_Device_append_event';

-- 트리거 정의 내용 확인
PRINT '수정된 트리거 정의:';
SELECT 
    t.name as trigger_name,
    m.definition
FROM sys.triggers t
INNER JOIN sys.sql_modules m ON t.object_id = m.object_id
WHERE t.name = 'trg_Device_append_event';

PRINT '';
PRINT '✅ P_Device_M 프로시저 구축 및 트리거 수정 완료!';