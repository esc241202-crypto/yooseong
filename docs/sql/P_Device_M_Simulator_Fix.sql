-- =============================================
-- P_Device_M 프로시저 시뮬레이터 호환 수정
-- MODE 매개변수에 기본값 'U' 설정
-- =============================================

-- 기존 P_Device_M 프로시저 삭제
IF OBJECT_ID('dbo.P_Device_M', 'P') IS NOT NULL
BEGIN
    DROP PROCEDURE dbo.P_Device_M;
    PRINT '✅ 기존 P_Device_M 프로시저 삭제 완료';
END
GO

-- 시뮬레이터 호환 P_Device_M 프로시저 생성 (MODE 기본값 = 'U')
CREATE PROCEDURE dbo.P_Device_M
    @MODE VARCHAR(1) = 'U',  -- 기본값을 'U'로 설정 (시뮬레이터 호환)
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
        PRINT '=== P_Device_M 호출 ===';
        PRINT 'MODE: ' + ISNULL(@MODE, 'NULL');
        PRINT 'deviceId: ' + ISNULL(@deviceId, 'NULL');
        PRINT 'curVal: ' + ISNULL(@curVal, 'NULL');
        
        -- SelectData 모드
        IF @MODE = 'S'
        BEGIN
            PRINT 'SelectData 모드 실행';
            SELECT deviceId, deviceNm, unitNm, plcAddr, curVal, remark, useYN, editdate
            FROM dbo.Device
            WHERE deviceId = @deviceId;
        END
        
        -- UpdateData 모드 (기본값)
        ELSE IF @MODE = 'U'
        BEGIN
            PRINT 'UpdateData 모드 실행';
            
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
            -- 생산 이벤트 자동 처리 로직
            -- =============================================
            
            PRINT '생산 이벤트 처리 시작...';
            
            -- curVal이 숫자인지 확인하고 변환
            IF ISNUMERIC(@curVal) = 1
            BEGIN
                SET @numericCurVal = CAST(@curVal AS DECIMAL(10,3));
                PRINT '숫자 변환 성공: ' + CAST(@numericCurVal AS VARCHAR(20));
                
                -- D0013 (1번 작업대) 중량 데이터 처리
                IF @deviceId = 'D0013' AND @numericCurVal > 0
                BEGIN
                    PRINT 'D0013 생산 이벤트 처리 시작...';
                    EXEC dbo.sp_UpsertProductionEvent @deviceId = 'D0013', @weight_kg = @numericCurVal;
                    PRINT '✅ D0013 생산 이벤트 처리 완료: ' + CAST(@numericCurVal AS VARCHAR(20)) + 'kg';
                END
                
                -- D0027 (2번 작업대) 중량 데이터 처리
                ELSE IF @deviceId = 'D0027' AND @numericCurVal > 0
                BEGIN
                    PRINT 'D0027 생산 이벤트 처리 시작...';
                    EXEC dbo.sp_UpsertProductionEvent @deviceId = 'D0027', @weight_kg = @numericCurVal;
                    PRINT '✅ D0027 생산 이벤트 처리 완료: ' + CAST(@numericCurVal AS VARCHAR(20)) + 'kg';
                END
                ELSE
                BEGIN
                    PRINT '생산 이벤트 처리 조건 불충족: deviceId=' + @deviceId + ', weight=' + CAST(@numericCurVal AS VARCHAR(20));
                END
            END
            ELSE
            BEGIN
                PRINT '❌ 중량 데이터가 숫자가 아닙니다: ' + @deviceId + ' = ' + ISNULL(@curVal, 'NULL');
            END
        END
        
        -- InsertData 모드
        ELSE IF @MODE = 'I'
        BEGIN
            PRINT 'InsertData 모드 실행';
            INSERT INTO dbo.Device (deviceId, deviceNm, unitNm, plcAddr, curVal, remark, useYN, editdate)
            VALUES (@deviceId, @deviceNm, @unitNm, @plcAddr, @curVal, @remark, @useYN, GETDATE());
            
            PRINT '새 장치가 추가되었습니다: ' + @deviceId;
        END
        
        -- DeleteData 모드
        ELSE IF @MODE = 'D'
        BEGIN
            PRINT 'DeleteData 모드 실행';
            DELETE FROM dbo.Device WHERE deviceId = @deviceId;
            PRINT '장치가 삭제되었습니다: ' + @deviceId;
        END
        
        ELSE
        BEGIN
            PRINT '❌ 지원하지 않는 MODE: ' + ISNULL(@MODE, 'NULL');
            RAISERROR('지원하지 않는 MODE입니다: %s', 16, 1, @MODE);
        END
        
    END TRY
    BEGIN CATCH
        DECLARE @ErrorMessage NVARCHAR(4000) = ERROR_MESSAGE();
        DECLARE @ErrorSeverity INT = ERROR_SEVERITY();
        DECLARE @ErrorState INT = ERROR_STATE();
        
        PRINT '❌ P_Device_M 에러 발생:';
        PRINT 'MODE: ' + ISNULL(@MODE, 'NULL');
        PRINT '디바이스: ' + ISNULL(@deviceId, 'NULL');
        PRINT '값: ' + ISNULL(@curVal, 'NULL');
        PRINT '에러: ' + @ErrorMessage;
        
        -- 에러를 다시 발생시켜 호출자에게 전달
        RAISERROR(@ErrorMessage, @ErrorSeverity, @ErrorState);
    END CATCH
END
GO

PRINT '✅ P_Device_M 프로시저 시뮬레이터 호환 수정 완료!';

-- =============================================
-- 테스트 실행
-- =============================================

PRINT '';
PRINT '=== 시뮬레이터 호출 방식 테스트 ===';

-- 테스트 1: MODE 없이 호출 (시뮬레이터 방식)
PRINT '';
PRINT '테스트 1: MODE 없이 호출 (시뮬레이터가 사용하는 방식)';
EXEC dbo.P_Device_M @deviceId = 'D0013', @curVal = '123.45';

-- 테스트 2: MODE 포함 호출 (정상 방식)
PRINT '';
PRINT '테스트 2: MODE 포함 호출';
EXEC dbo.P_Device_M @MODE = 'U', @deviceId = 'D0027', @curVal = '67.89';

-- 테스트 3: 위치 매개변수 방식 (구 버전 호환)
PRINT '';
PRINT '테스트 3: 위치 매개변수 방식';
EXEC dbo.P_Device_M 'U', 'D0013', 'Weight Scale 1', 'kg', 'D0013', '999.99', 'Test', 'Y';

-- 결과 확인
PRINT '';
PRINT '=== 처리 결과 확인 ===';
PRINT 'Device 테이블:';
SELECT deviceId, deviceNm, curVal, editdate 
FROM Device 
WHERE deviceId IN ('D0013', 'D0027')
ORDER BY deviceId;

PRINT '';
PRINT 'ProductionEvent 테이블 (최근 10건):';
SELECT TOP 10 event_id, lot_no, weight_kg, event_date, rework_yn
FROM dbo.ProductionEvent 
ORDER BY event_date DESC;