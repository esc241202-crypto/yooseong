-- =============================================
-- PLC 작업대별 생산 이벤트 자동화 시스템
-- D0013(1번 작업대), D0027(2번 작업대) 기반
-- =============================================

USE smartgreen_yooseong;
GO

-- =============================================
-- 1. dbo.ToDay() 함수 생성 (YYMMDD 형식)
-- =============================================
IF OBJECT_ID('dbo.ToDay', 'FN') IS NOT NULL
    DROP FUNCTION dbo.ToDay;
GO

CREATE FUNCTION dbo.ToDay()
RETURNS VARCHAR(6)
AS
BEGIN
    RETURN FORMAT(GETDATE(), 'yyMMdd');
END
GO

-- =============================================
-- 2. ProductionEvent 테이블 생성
-- =============================================
IF OBJECT_ID('dbo.ProductionEvent', 'U') IS NOT NULL
    DROP TABLE dbo.ProductionEvent;
GO

CREATE TABLE dbo.ProductionEvent (
    event_id        BIGINT IDENTITY(1,1) PRIMARY KEY,
    event_date      DATETIME2(3) NOT NULL DEFAULT GETDATE(),
    lot_no          NVARCHAR(20) NOT NULL,
    weight_kg       DECIMAL(10,3) NOT NULL,
    work_time_min   DECIMAL(8,2) NOT NULL DEFAULT 0.0,
    rework_yn       CHAR(1) NOT NULL DEFAULT 'N' CHECK (rework_yn IN ('Y', 'N')),
    created_at      DATETIME2(3) NOT NULL DEFAULT GETDATE()
);
GO

-- 인덱스 생성
CREATE INDEX IX_ProductionEvent_EventDate ON dbo.ProductionEvent(event_date);
CREATE INDEX IX_ProductionEvent_LotNo ON dbo.ProductionEvent(lot_no);
GO

-- =============================================
-- 3. VI_LOTNO 뷰 확인 (기존 뷰 사용)
-- =============================================
-- 기존 VI_LOTNO 뷰가 이미 존재하므로 별도 생성하지 않음
-- 뷰 구조: LotNo, stTim, edTim, wrkDiv
PRINT '기존 VI_LOTNO 뷰를 사용합니다.';
GO

-- =============================================
-- 4. 현재 시간에 맞는 로트번호 조회 함수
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

-- =============================================
-- 5. ProductionEvent 업서트 프로시저
-- =============================================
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
-- 6. P_Device_M 프로시저 수정 (기존 프로시저에 추가할 로직)
-- =============================================
PRINT '=== P_Device_M 프로시저에 추가할 로직 ===';
PRINT '';
PRINT '-- P_Device_M 프로시저 내부에 다음 로직을 추가하세요:';
PRINT '';
PRINT '-- D0013 (1번 작업대) 중량 데이터 처리';
PRINT 'IF @deviceId = ''D0013'' AND @curVal > 0';
PRINT 'BEGIN';
PRINT '    EXEC dbo.sp_UpsertProductionEvent @deviceId = ''D0013'', @weight_kg = @curVal;';
PRINT 'END';
PRINT '';
PRINT '-- D0027 (2번 작업대) 중량 데이터 처리';
PRINT 'IF @deviceId = ''D0027'' AND @curVal > 0';
PRINT 'BEGIN';
PRINT '    EXEC dbo.sp_UpsertProductionEvent @deviceId = ''D0027'', @weight_kg = @curVal;';
PRINT 'END';
PRINT '';

-- =============================================
-- 7. 테스트 및 확인 쿼리
-- =============================================
PRINT '=== 생성된 객체 확인 ===';

-- 함수 확인
SELECT 'dbo.ToDay() 결과: ' + dbo.ToDay() AS ToDay_Function;

-- 뷰 확인
SELECT '현재 시간대별 로트번호:' AS Description;
SELECT * FROM dbo.VI_LOTNO;

-- 현재 시간에 맞는 로트번호 확인
SELECT 
    'D0013 현재 로트: ' + ISNULL(dbo.GetCurrentLotNo('D0013'), 'NULL') AS D0013_Lot,
    'D0027 현재 로트: ' + ISNULL(dbo.GetCurrentLotNo('D0027'), 'NULL') AS D0027_Lot;

-- 테이블 구조 확인
SELECT 
    COLUMN_NAME,
    DATA_TYPE,
    IS_NULLABLE,
    COLUMN_DEFAULT
FROM INFORMATION_SCHEMA.COLUMNS 
WHERE TABLE_NAME = 'ProductionEvent'
ORDER BY ORDINAL_POSITION;

-- 샘플 데이터 확인
SELECT TOP 5 * FROM dbo.ProductionEvent ORDER BY event_id DESC;

PRINT '';
PRINT '=== 테스트 실행 예시 ===';
PRINT 'EXEC dbo.sp_UpsertProductionEvent @deviceId = ''D0013'', @weight_kg = 15.5;';
PRINT 'EXEC dbo.sp_UpsertProductionEvent @deviceId = ''D0027'', @weight_kg = 12.3;';

PRINT '';
PRINT '✅ PLC 작업대별 생산 이벤트 시스템 구축 완료!';