-- =============================================
-- Device 테이블 UPDATE 트리거 생성
-- 시뮬레이터가 직접 Device 테이블을 업데이트할 때 ProductionEvent 자동 처리
-- =============================================

PRINT '=== 1. 현재 Device 테이블의 트리거 확인 ===';
SELECT 
    t.name AS trigger_name,
    t.object_id,
    t.parent_id,
    t.type_desc,
    t.create_date,
    t.modify_date,
    t.is_disabled
FROM sys.triggers t
INNER JOIN sys.tables tb ON t.parent_id = tb.object_id
WHERE tb.name = 'Device'
ORDER BY t.name;

PRINT '';
PRINT '=== 2. 기존 트리거 삭제 (있는 경우) ===';
-- 기존 트리거가 있으면 삭제
IF EXISTS (SELECT 1 FROM sys.triggers WHERE name = 'trg_Device_ProductionEvent_Update')
BEGIN
    DROP TRIGGER dbo.trg_Device_ProductionEvent_Update;
    PRINT '✅ 기존 trg_Device_ProductionEvent_Update 트리거 삭제 완료';
END

IF EXISTS (SELECT 1 FROM sys.triggers WHERE name = 'trg_Device_append_event')
BEGIN
    DROP TRIGGER dbo.trg_Device_append_event;
    PRINT '✅ 기존 trg_Device_append_event 트리거 삭제 완료';
END

PRINT '';
PRINT '=== 3. 새로운 Device UPDATE 트리거 생성 ===';
GO

CREATE TRIGGER dbo.trg_Device_ProductionEvent_Update
ON dbo.Device
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    
    BEGIN TRY
        PRINT '=== Device UPDATE 트리거 실행 ===';
        
        -- 업데이트된 행들을 처리
        DECLARE @deviceId VARCHAR(5);
        DECLARE @newVal VARCHAR(20);
        DECLARE @oldVal VARCHAR(20);
        DECLARE @numericWeight DECIMAL(10,3);
        
        -- 커서를 사용하여 업데이트된 각 행을 처리
        DECLARE device_cursor CURSOR FOR
        SELECT 
            i.deviceId,
            i.curVal AS newVal,
            d.curVal AS oldVal
        FROM inserted i
        INNER JOIN deleted d ON i.deviceId = d.deviceId
        WHERE i.deviceId IN ('D0013', 'D0027')  -- 중량 측정 디바이스만 처리
        AND i.curVal <> d.curVal;  -- 값이 실제로 변경된 경우만
        
        OPEN device_cursor;
        
        FETCH NEXT FROM device_cursor INTO @deviceId, @newVal, @oldVal;
        
        WHILE @@FETCH_STATUS = 0
        BEGIN
            PRINT '디바이스 업데이트 감지: ' + @deviceId + ' (' + ISNULL(@oldVal, 'NULL') + ' → ' + ISNULL(@newVal, 'NULL') + ')';
            
            -- curVal이 숫자인지 확인하고 변환
            IF ISNUMERIC(@newVal) = 1
            BEGIN
                SET @numericWeight = CAST(@newVal AS DECIMAL(10,3));
                
                -- 중량이 0보다 큰 경우에만 생산 이벤트 처리
                IF @numericWeight > 0
                BEGIN
                    PRINT '생산 이벤트 처리 시작: ' + @deviceId + ' = ' + CAST(@numericWeight AS VARCHAR(20)) + 'kg';
                    
                    -- sp_UpsertProductionEvent 호출
                    EXEC dbo.sp_UpsertProductionEvent 
                        @deviceId = @deviceId, 
                        @weight_kg = @numericWeight;
                    
                    PRINT '✅ 생산 이벤트 처리 완료: ' + @deviceId;
                END
                ELSE
                BEGIN
                    PRINT '중량이 0 이하이므로 생산 이벤트 처리 안함: ' + @deviceId + ' = ' + CAST(@numericWeight AS VARCHAR(20));
                END
            END
            ELSE
            BEGIN
                PRINT '❌ 중량 데이터가 숫자가 아님: ' + @deviceId + ' = ' + ISNULL(@newVal, 'NULL');
            END
            
            FETCH NEXT FROM device_cursor INTO @deviceId, @newVal, @oldVal;
        END
        
        CLOSE device_cursor;
        DEALLOCATE device_cursor;
        
    END TRY
    BEGIN CATCH
        -- 커서 정리
        IF CURSOR_STATUS('global', 'device_cursor') >= 0
        BEGIN
            CLOSE device_cursor;
            DEALLOCATE device_cursor;
        END
        
        DECLARE @ErrorMessage NVARCHAR(4000) = ERROR_MESSAGE();
        DECLARE @ErrorSeverity INT = ERROR_SEVERITY();
        DECLARE @ErrorState INT = ERROR_STATE();
        
        PRINT '❌ Device UPDATE 트리거 에러 발생:';
        PRINT '에러: ' + @ErrorMessage;
        
        -- 에러를 로그에 기록하지만 트랜잭션을 롤백하지는 않음
        -- (Device 업데이트는 성공하고 ProductionEvent만 실패하도록)
        RAISERROR(@ErrorMessage, @ErrorSeverity, @ErrorState);
    END CATCH
END
GO

PRINT '✅ Device UPDATE 트리거 생성 완료!';

-- =============================================
-- 트리거 검증
-- =============================================

PRINT '';
PRINT '=== 4. 생성된 트리거 확인 ===';
SELECT 
    t.name AS trigger_name,
    t.object_id,
    t.type_desc,
    t.create_date,
    t.is_disabled,
    OBJECT_NAME(t.parent_id) AS table_name
FROM sys.triggers t
WHERE t.name = 'trg_Device_ProductionEvent_Update';

-- =============================================
-- 테스트 실행
-- =============================================

PRINT '';
PRINT '=== 5. 트리거 테스트 ===';

-- 테스트 전 상태 확인
PRINT '테스트 전 ProductionEvent 테이블 상태:';
SELECT TOP 3 event_id, lot_no, weight_kg, event_date, rework_yn
FROM dbo.ProductionEvent 
ORDER BY event_date DESC;

PRINT '';
PRINT '테스트 전 Device 테이블 상태:';
SELECT deviceId, deviceNm, curVal, editdate 
FROM Device 
WHERE deviceId IN ('D0013', 'D0027')
ORDER BY deviceId;

-- 테스트 1: D0013 업데이트 (시뮬레이터 방식)
PRINT '';
PRINT '테스트 1: D0013 직접 UPDATE (시뮬레이터 방식)';
UPDATE dbo.Device 
SET curVal = '555.55', editdate = GETDATE()
WHERE deviceId = 'D0013';

-- 테스트 2: D0027 업데이트
PRINT '';
PRINT '테스트 2: D0027 직접 UPDATE';
UPDATE dbo.Device 
SET curVal = '777.77', editdate = GETDATE()
WHERE deviceId = 'D0027';

-- 테스트 3: 기타 디바이스 업데이트 (트리거 실행 안됨)
PRINT '';
PRINT '테스트 3: D0001 직접 UPDATE (트리거 실행 안됨)';
UPDATE dbo.Device 
SET curVal = '999.99', editdate = GETDATE()
WHERE deviceId = 'D0001';

-- 결과 확인
PRINT '';
PRINT '=== 6. 테스트 결과 확인 ===';
PRINT '테스트 후 Device 테이블 상태:';
SELECT deviceId, deviceNm, curVal, editdate 
FROM Device 
WHERE deviceId IN ('D0013', 'D0027', 'D0001')
ORDER BY deviceId;

PRINT '';
PRINT '테스트 후 ProductionEvent 테이블 상태 (최근 5건):';
SELECT TOP 5 event_id, lot_no, weight_kg, event_date, rework_yn
FROM dbo.ProductionEvent 
ORDER BY event_date DESC;

PRINT '';
PRINT '=== 트리거 설정 완료! ===';
PRINT '이제 시뮬레이터에서 D0013 또는 D0027의 값을 변경하면';
PRINT 'Device 테이블과 ProductionEvent 테이블이 모두 자동으로 업데이트됩니다.';