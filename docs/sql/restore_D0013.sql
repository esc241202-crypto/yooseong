-- =============================================
-- D0013 디바이스 원래 상태로 복구
-- =============================================

PRINT '=== D0013 복구 전 상태 확인 ===';
SELECT deviceId, deviceNm, unitNm, plcAddr, curVal, remark, useYN, editdate 
FROM Device 
WHERE deviceId = 'D0013';

PRINT '';
PRINT '=== 주변 디바이스들의 패턴 확인 ===';
SELECT deviceId, deviceNm, unitNm, plcAddr, curVal, remark, useYN 
FROM Device 
WHERE deviceId IN ('D0012', 'D0013', 'D0014')
ORDER BY deviceId;

-- D0013을 원래 패턴에 맞게 복구
PRINT '';
PRINT '=== D0013 복구 실행 ===';

UPDATE Device 
SET 
    deviceNm = '중량 측정 (KG)',  -- 또는 다른 적절한 한글 이름
    unitNm = '',                  -- 빈 값으로 복구
    plcAddr = '40014',           -- D0012가 40013이므로 40014가 맞을 것
    curVal = '0',                -- 기본값 0으로 복구
    remark = '',                 -- 빈 값으로 복구
    useYN = 'Y',                 -- 유지
    editdate = GETDATE()         -- 현재 시간으로 업데이트
WHERE deviceId = 'D0013';

PRINT '✅ D0013 복구 완료';

PRINT '';
PRINT '=== D0013 복구 후 상태 확인 ===';
SELECT deviceId, deviceNm, unitNm, plcAddr, curVal, remark, useYN, editdate 
FROM Device 
WHERE deviceId = 'D0013';

PRINT '';
PRINT '=== 주변 디바이스들과 비교 ===';
SELECT deviceId, deviceNm, unitNm, plcAddr, curVal, remark, useYN 
FROM Device 
WHERE deviceId IN ('D0012', 'D0013', 'D0014')
ORDER BY deviceId;

-- 만약 다른 이름을 원한다면 아래 쿼리들 중 하나를 사용하세요:

PRINT '';
PRINT '=== 대안 복구 옵션들 ===';
PRINT '만약 다른 이름을 원한다면 아래 쿼리 중 하나를 실행하세요:';
PRINT '';
PRINT '옵션 1: 중량 센서로 설정';
PRINT 'UPDATE Device SET deviceNm = ''중량 센서'' WHERE deviceId = ''D0013'';';
PRINT '';
PRINT '옵션 2: 무게 측정기로 설정';
PRINT 'UPDATE Device SET deviceNm = ''무게 측정기'' WHERE deviceId = ''D0013'';';
PRINT '';
PRINT '옵션 3: 스케일로 설정';
PRINT 'UPDATE Device SET deviceNm = ''스케일'' WHERE deviceId = ''D0013'';';

/*
-- 대안 복구 쿼리들 (필요시 주석 해제하여 사용)

-- 옵션 1: 중량 센서
UPDATE Device 
SET deviceNm = '중량 센서', unitNm = '', plcAddr = '40014', curVal = '0', remark = '', editdate = GETDATE()
WHERE deviceId = 'D0013';

-- 옵션 2: 무게 측정기  
UPDATE Device 
SET deviceNm = '무게 측정기', unitNm = '', plcAddr = '40014', curVal = '0', remark = '', editdate = GETDATE()
WHERE deviceId = 'D0013';

-- 옵션 3: 스케일
UPDATE Device 
SET deviceNm = '스케일', unitNm = '', plcAddr = '40014', curVal = '0', remark = '', editdate = GETDATE()
WHERE deviceId = 'D0013';
*/