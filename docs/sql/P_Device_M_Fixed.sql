-- =============================================
-- P_Device_M 프로시저 - 수정된 버전 (Device 테이블 컬럼 에러 해결)
-- PLC 디바이스 데이터 처리 및 생산 이벤트 자동 생성
-- =============================================

USE smartgreen_yooseong;
GO

IF OBJECT_ID('dbo.P_Device_M', 'P') IS NOT NULL
    DROP PROCEDURE dbo.P_Device_M;
GO

CREATE PROCEDURE dbo.P_Device_M
    @deviceId VARCHAR(5),
    @curVal DECIMAL(10,3)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    
    DECLARE @deviceExists INT = 0;
    
    BEGIN TRY
        -- 기존 Device 테이블 확인 (기본 구조 가정)
        SELECT @deviceExists = COUNT(*)
        FROM Device 
        WHERE plcAddr = @deviceId;
        
        IF @deviceExists = 0
        BEGIN
            -- 새 디바이스 등록 (기본 컬럼만 사용)
            INSERT INTO Device (plcAddr)
            VALUES (@deviceId);
            
            PRINT '새 디바이스 등록: ' + @deviceId + ' = ' + CAST(@curVal AS VARCHAR(20));
        END
        ELSE
        BEGIN
            -- 기존 디바이스 처리
            PRINT '디바이스 처리: ' + @deviceId + ' = ' + CAST(@curVal AS VARCHAR(20));
        END
        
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

-- =============================================
-- 프로시저 테스트
-- =============================================
PRINT '=== P_Device_M 프로시저 테스트 (수정된 버전) ===';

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

-- 결과 확인
PRINT '=== 처리 결과 확인 ===';
SELECT 'Device 테이블:' AS TableName;
SELECT * FROM Device WHERE plcAddr IN ('D0013', 'D0027', 'D0001');

PRINT '';
SELECT 'ProductionEvent 테이블 (최근 5건):' AS TableName;
SELECT TOP 5 * FROM dbo.ProductionEvent ORDER BY event_id DESC;

PRINT '';
PRINT '✅ P_Device_M 프로시저 수정 및 테스트 완료!';