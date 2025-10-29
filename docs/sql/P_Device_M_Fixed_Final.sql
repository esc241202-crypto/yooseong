-- =============================================
-- P_Device_M 프로시저 최종 수정 버전
-- 원래 프로시저 구조 + sp_UpsertProductionEvent 호출 로직 추가
-- =============================================

-- 기존 P_Device_M 프로시저 삭제
IF OBJECT_ID('dbo.P_Device_M', 'P') IS NOT NULL
BEGIN
    DROP PROCEDURE dbo.P_Device_M;
    PRINT '✅ 기존 P_Device_M 프로시저 삭제 완료';
END
GO

-- 원래 구조의 P_Device_M 프로시저 생성 (sp_UpsertProductionEvent 호출 로직 포함)
CREATE PROCEDURE dbo.P_Device_M
    @MODE VARCHAR(1),
    @deviceId VARCHAR(5),
    @deviceNm VARCHAR(50) = '',
    @unitNm VARCHAR(10) = '',
    @plcAddr VARCHAR(50) = '',
    @curVal VARCHAR(20) = '',
    @remark VARCHAR(100) = '',
    @useYN VARCHAR(1) = 'Y'
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    
    BEGIN TRY
        -- SelectData 모드
        IF @MODE = 'S'
        BEGIN
            SELECT deviceId, deviceNm, unitNm, plcAddr, curVal, remark, useYN, editdate
            FROM dbo.Device
            WHERE deviceId = @deviceId;
        END
        
        -- UpdateData 모드
        ELSE IF @MODE = 'U'
        BEGIN
            DECLARE @deviceExists INT = 0;
            DECLARE @prevVal DECIMAL(10,2) = 0;
            DECLARE @numericCurVal DECIMAL(10,3) = 0;
            
            -- Device 테이블에서 현재 장치 정보 확인
            SELECT @deviceExists = COUNT(*), @prevVal = ISNULL(MAX(CAST(curVal AS DECIMAL(10,2))), 0)
            FROM dbo.Device 
            WHERE deviceId = @deviceId;
            
            -- 장치가 존재하지 않으면 새로 추가
            IF @deviceExists = 0
            BEGIN
                INSERT INTO dbo.Device (deviceId, deviceNm, unitNm, plcAddr, curVal, remark, useYN, editdate)
                VALUES (@deviceId, @deviceNm, @unitNm, @plcAddr, @curVal, @remark, @useYN, GETDATE());
                
                PRINT '새 장치가 추가되었습니다: ' + @deviceId;
            END
            ELSE
            BEGIN
                -- 기존 장치의 정보 업데이트
                UPDATE dbo.Device 
                SET deviceNm = ISNULL(NULLIF(@deviceNm, ''), deviceNm),
                    unitNm = ISNULL(NULLIF(@unitNm, ''), unitNm),
                    plcAddr = ISNULL(NULLIF(@plcAddr, ''), plcAddr),
                    curVal = @curVal,
                    remark = ISNULL(NULLIF(@remark, ''), remark),
                    useYN = @useYN,
                    editdate = GETDATE()
                WHERE deviceId = @deviceId;
                
                PRINT '장치 정보가 업데이트되었습니다: ' + @deviceId + ' (값: ' + @curVal + ')';
            END
            
            -- =============================================
            -- 생산 이벤트 자동 처리 로직 추가
            -- =============================================
            
            -- curVal이 숫자인지 확인하고 변환
            IF ISNUMERIC(@curVal) = 1
            BEGIN
                SET @numericCurVal = CAST(@curVal AS DECIMAL(10,3));
                
                -- D0013 (1번 작업대) 중량 데이터 처리
                IF @deviceId = 'D0013' AND @numericCurVal > 0
                BEGIN
                    EXEC dbo.sp_UpsertProductionEvent @deviceId = 'D0013', @weight_kg = @numericCurVal;
                    PRINT 'D0013 생산 이벤트 처리 완료: ' + CAST(@numericCurVal AS VARCHAR(20)) + 'kg';
                END
                
                -- D0027 (2번 작업대) 중량 데이터 처리
                ELSE IF @deviceId = 'D0027' AND @numericCurVal > 0
                BEGIN
                    EXEC dbo.sp_UpsertProductionEvent @deviceId = 'D0027', @weight_kg = @numericCurVal;
                    PRINT 'D0027 생산 이벤트 처리 완료: ' + CAST(@numericCurVal AS VARCHAR(20)) + 'kg';
                END
            END
            ELSE
            BEGIN
                PRINT '중량 데이터가 숫자가 아닙니다: ' + @deviceId + ' = ' + @curVal;
            END
        END
        
        -- InsertData 모드
        ELSE IF @MODE = 'I'
        BEGIN
            INSERT INTO dbo.Device (deviceId, deviceNm, unitNm, plcAddr, curVal, remark, useYN, editdate)
            VALUES (@deviceId, @deviceNm, @unitNm, @plcAddr, @curVal, @remark, @useYN, GETDATE());
            
            PRINT '새 장치가 추가되었습니다: ' + @deviceId;
        END
        
        -- DeleteData 모드
        ELSE IF @MODE = 'D'
        BEGIN
            DELETE FROM dbo.Device WHERE deviceId = @deviceId;
            PRINT '장치가 삭제되었습니다: ' + @deviceId;
        END
        
        ELSE
        BEGIN
            RAISERROR('지원하지 않는 MODE입니다: %s', 16, 1, @MODE);
        END
        
    END TRY
    BEGIN CATCH
        DECLARE @ErrorMessage NVARCHAR(4000) = ERROR_MESSAGE();
        DECLARE @ErrorSeverity INT = ERROR_SEVERITY();
        DECLARE @ErrorState INT = ERROR_STATE();
        
        PRINT 'P_Device_M 에러 발생:';
        PRINT 'MODE: ' + @MODE;
        PRINT '디바이스: ' + @deviceId;
        PRINT '값: ' + @curVal;
        PRINT '에러: ' + @ErrorMessage;
        
        -- 에러를 다시 발생시켜 호출자에게 전달
        RAISERROR(@ErrorMessage, @ErrorSeverity, @ErrorState);
    END CATCH
END
GO

PRINT '✅ P_Device_M 프로시저 최종 수정 완료!';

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

-- 프로시저 매개변수 확인
PRINT '=== 프로시저 매개변수 확인 ===';
SELECT 
    p.name AS parameter_name,
    t.name AS data_type,
    p.max_length,
    p.is_output
FROM sys.parameters p
INNER JOIN sys.types t ON p.user_type_id = t.user_type_id
WHERE p.object_id = OBJECT_ID('dbo.P_Device_M')
ORDER BY p.parameter_id;

-- 테스트 실행
PRINT '';
PRINT '=== 테스트 실행 ===';
PRINT '테스트 1: D0013 중량 데이터 처리';
EXEC dbo.P_Device_M 
    @MODE = 'U',
    @deviceId = 'D0013',
    @deviceNm = 'Weight Scale 1',
    @unitNm = 'kg',
    @plcAddr = 'D0013',
    @curVal = '123.45',
    @remark = 'Test Update',
    @useYN = 'Y';

PRINT '';
PRINT '테스트 2: D0027 중량 데이터 처리';
EXEC dbo.P_Device_M 
    @MODE = 'U',
    @deviceId = 'D0027',
    @deviceNm = 'Weight Scale 2',
    @unitNm = 'kg',
    @plcAddr = 'D0027',
    @curVal = '67.89',
    @remark = 'Test Update',
    @useYN = 'Y';

PRINT '';
PRINT '테스트 3: 기타 디바이스 (생산 이벤트 처리 안됨)';
EXEC dbo.P_Device_M 
    @MODE = 'U',
    @deviceId = 'D0001',
    @deviceNm = 'Other Device',
    @unitNm = 'unit',
    @plcAddr = 'D0001',
    @curVal = '100.0',
    @remark = 'Test Update',
    @useYN = 'Y';

-- 결과 확인
PRINT '';
PRINT '=== 처리 결과 확인 ===';
PRINT 'Device 테이블:';
SELECT deviceId, deviceNm, curVal, editdate 
FROM Device 
WHERE deviceId IN ('D0013', 'D0027', 'D0001')
ORDER BY deviceId;

PRINT '';
PRINT 'ProductionEvent 테이블 (최근 5건):';
SELECT TOP 5 event_id, lot_no, weight_kg, event_date, rework_yn
FROM dbo.ProductionEvent 
ORDER BY event_date DESC;