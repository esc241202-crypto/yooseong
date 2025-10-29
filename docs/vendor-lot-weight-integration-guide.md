# 벤더 전용 통합 가이드 (Lot/중량/작업시간/재작업)

이 문서 하나만 따라 하면, PLC → DB → API → 화면까지 “날짜, 로트번호(Lot-YYYYMMDD-###), 중량(kg), 작업시간(분), 재작업여부(Y/N)”를 이벤트 기반으로 수집/표시할 수 있습니다.

## 개요
- 목적: 생산 이벤트를 로트 단위로 기록하고, 각 이벤트에 중량(PLC `D0013`), 작업시간(분), 재작업 여부를 저장합니다.
- 결과: `dbo.ProductionEvent` 테이블에 누적되며, API에서 로트별 집계/조회가 가능합니다.
- 통합 포인트: 기존 `Device` 테이블과 프로시저(`P_Device_M`/`P_Device_V`) 혹은 트리거로 연결합니다.

## 0) 다른 프로젝트 MSSQL 연결 설정
- 이 가이드는 “다른 프로젝트”의 데이터베이스에 테이블/프로시저를 설치하고, 이 대시보드(Next.js)가 그 DB에 직접 연결하여 표시하는 시나리오를 지원합니다.
- 환경 변수(`.env.local`) 설정:
  - `MSSQL_USER=your_user`
  - `MSSQL_PASSWORD=your_password`
  - `MSSQL_SERVER=your_server_hostname_or_ip`
  - `MSSQL_DATABASE=other_project_db_name`
  - `MSSQL_PORT=1433`
  - `MSSQL_ENCRYPT=false`
  - `MSSQL_TRUST_CERT=true`
- 커넥터: `lib/mssql.ts`의 `getMssqlPool()`가 위 환경 변수로 커넥션 풀을 생성합니다.
- 주의: 운영/개발 DB를 분리하는 경우 `.env.local`을 프로파일별로 관리하세요.

## 1) SQL 셋업
- 파일 위치: `docs/sql/production_events_vendor_lot_weight.sql`
- 포함 내용:
  - `dbo.ProductionEvent` 테이블 (벤더 요구 필드 반영)
  - `dbo.sp_AppendProductionEvent_FromDevice_D0013` 데이터 생성 프로시저

### 1-1. 테이블 스키마
필드 정의(요약):
- `event_id`: BIGINT IDENTITY, PK
- `event_date`: DATE, NOT NULL
- `lot_no`: NVARCHAR(64), NOT NULL, (예: `Lot-20251027-001`), 날짜+로트 유니크 제약
- `weight_kg`: DECIMAL(12,3), NOT NULL, PLC `D0013` 중량
- `work_time_min`: DECIMAL(10,2), NOT NULL, 작업시간(분)
- `rework_yn`: CHAR(1), NOT NULL, `Y` 또는 `N`
- `device_id`: NVARCHAR(64), NULL, 이벤트 발생 장비 구분
- `source_d_code`: NVARCHAR(16), NULL, 기본 `D0013`
- `created_at`: DATETIME2(0), DEFAULT `SYSDATETIME()`
- 제약: `CK_ProductionEvent_rework_yn`, `UQ_ProductionEvent_date_lot(event_date, lot_no)`
- 인덱스: `IX_ProductionEvent_event_date_lot(event_date, lot_no)`

### 1-2. 데이터 생성 프로시저
프로시저: `dbo.sp_AppendProductionEvent_FromDevice_D0013`
- 입력 파라미터:
  - `@lot_no NVARCHAR(64) = NULL` (NULL이면 자동 `Lot-YYYYMMDD-###` 생성)
  - `@work_time_min DECIMAL(10,2) = 0.0`
  - `@rework_yn CHAR(1) = 'N'`
  - `@device_id NVARCHAR(64) = NULL` (지정 시 `Device`에서 `D0013`을 읽음)
  - `@source_d_code NVARCHAR(16) = N'D0013'`
  - `@weight_kg DECIMAL(12,3) = NULL` (지정 시 `D0013` 조회 생략)
- 동작 개요:
  - `@lot_no`가 없으면 당일 건수+1로 `Lot-YYYYMMDD-###` 생성
  - `@weight_kg`가 없고 `@device_id`가 있으면 `Device` 테이블에서 최신 `D0013` 조회
  - 둘 다 없으면 `devicelog`에서 최신 `D0013` 조회
  - 조회 실패 시 중량 0.0으로 삽입
- 주의: `Device/devicelog` 컬럼명(`DeviceID`, `D0013`, `UpdatedAt`, `log_dt`)은 프로젝트 스키마에 맞게 수정 필요

### 1-3. 설치 방법
1. 운영 DB(예: `smartgreen_total`) 선택
2. `docs/sql/production_events_vendor_lot_weight.sql` 전체 실행
3. 필요 시 권한 부여: `GRANT EXECUTE ON dbo.sp_AppendProductionEvent_FromDevice_D0013 TO [app_or_plc_login];`

## 2) 기존 Device/프로시저와의 통합
벤더의 요구대로, 기존 절차 내에서 이벤트 생성이 일어나도록 설정합니다.

### 2-1. 통합 전략 A: `P_Device_M`/`P_Device_V` 내 호출 (권장)
실행 위치: 해당 프로시저의 `INSERT`/`UPDATE` 성공 시점(에러 처리/트랜잭션 커밋 이후).

예시(개념적 패턴):
```sql
-- INSERT/UPDATE 성공 후 (트랜잭션 결과 확인 완료)
EXEC dbo.sp_AppendProductionEvent_FromDevice_D0013
    @lot_no        = @LotNoInputOrNULL, -- NULL이면 자동 생성됨
    @work_time_min = @WorkTimeMinInputOrDefault, -- 예: 12.5
    @rework_yn     = @ReworkYNInputOrDefault,    -- 'Y' 또는 'N'
    @device_id     = @DeviceKeyOrId,             -- 장비 식별자
    @source_d_code = N'D0013';
```

파라미터 소스:
- `@LotNoInputOrNULL`: 애플리케이션/PLC에서 로트번호 전달 가능하면 그대로 사용, 없으면 NULL
- `@WorkTimeMinInputOrDefault`: 현장 로직(타이머, 사이클타임)에서 전달 또는 0.0
- `@ReworkYNInputOrDefault`: 재작업 플래그(플랫폼/PLC 입력) 또는 'N'
- `@DeviceKeyOrId`: 기존 `Device` 키/코드

주의:
- 기존 `P_Device_M` 정의에 신규 파라미터가 없다면, 우선 기본값으로 호출하거나, 프로시저에 선택 파라미터를 추가하세요.
- 실 운용은 “성공 처리 이후에 1회 호출”로 이벤트 1건을 추가하는 것을 권장합니다.

### 2-2. 통합 전략 B: Device 트리거 사용 (직접 절차 수정이 어려울 때)
업데이트 시 `D0013` 변경을 감지하여 이벤트를 생성합니다. 트리거 내에서는 `inserted`를 통해 최신 값을 직접 사용할 수 있습니다.

예시(스키마 맞게 조정 필요):
```sql
CREATE OR ALTER TRIGGER dbo.tr_Device_AppendEventOnD0013
ON dbo.Device
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF UPDATE(D0013)
    BEGIN
        DECLARE @today DATE = CAST(SYSDATETIME() AS DATE);
        DECLARE @seq INT;
        SELECT @seq = COUNT(*) + 1 FROM dbo.ProductionEvent WHERE event_date = @today;

        DECLARE @lot_no NVARCHAR(64) = N'Lot-' + CONVERT(NVARCHAR(8), @today, 112) + N'-' + RIGHT(N'000' + CAST(@seq AS NVARCHAR(10)), 3);

        INSERT INTO dbo.ProductionEvent(event_date, lot_no, weight_kg, work_time_min, rework_yn, device_id, source_d_code)
        SELECT TOP (1)
            @today,
            @lot_no,
            TRY_CONVERT(DECIMAL(12,3), i.D0013),
            0.0, -- 필요 시 다른 컬럼/로직으로 대체
            'N', -- 필요 시 입력/컬럼으로 대체
            i.DeviceID, -- 실제 스키마 컬럼명 사용
            N'D0013'
        FROM inserted AS i;
    END
END;
```

주의:
- 트리거는 중복/성능 관리가 필요합니다. 장비가 빠르게 갱신되면 이벤트가 급증할 수 있습니다.
- 가능하면 절차 내 호출(전략 A)을 먼저 고려하세요.

## 3) API/화면 연계 예시
다음은 Next.js API에서 벤더 이벤트를 그대로/집계하여 응답하는 예시입니다.

### 3-1. 로트별 집계 예시 (7일)
쿼리 예시:
```sql
SELECT
  event_date AS [date],
  lot_no,
  SUM(weight_kg)    AS weight_kg,
  SUM(work_time_min) AS work_time_min,
  SUM(CASE WHEN rework_yn = 'Y' THEN 1 ELSE 0 END) AS rework_count
FROM dbo.ProductionEvent
WHERE event_date >= DATEADD(DAY, -7, CAST(SYSDATETIME() AS DATE))
GROUP BY event_date, lot_no
ORDER BY [date] DESC, lot_no ASC;
```

Next.js 라우트 예시(`app/api/production/vendor-lot/route.ts`):
```ts
import { NextResponse } from 'next/server';
import { getMssqlPool } from '@/lib/mssql';

export async function GET() {
  const pool = await getMssqlPool();
  const query = `
    SELECT
      event_date AS [date],
      lot_no,
      SUM(weight_kg)    AS weight_kg,
      SUM(work_time_min) AS work_time_min,
      SUM(CASE WHEN rework_yn = 'Y' THEN 1 ELSE 0 END) AS rework_count
    FROM dbo.ProductionEvent
    WHERE event_date >= DATEADD(DAY, -7, CAST(SYSDATETIME() AS DATE))
    GROUP BY event_date, lot_no
    ORDER BY [date] DESC, lot_no ASC;
  `;
  const result = await pool.request().query(query);
  return NextResponse.json(result.recordset ?? []);
}
```

### 3-2. 그대로 내보내기(원시 이벤트)
```sql
SELECT event_date AS [date], lot_no, weight_kg, work_time_min, rework_yn, device_id
FROM dbo.ProductionEvent
ORDER BY created_at DESC;
```

## 4) 검증/운영 체크리스트
- 수동 검증:
  - `EXEC dbo.sp_AppendProductionEvent_FromDevice_D0013 @lot_no = N'Lot-20251027-001', @work_time_min = 12.5, @rework_yn = 'N', @device_id = N'Machine01';`
  - `SELECT TOP (50) * FROM dbo.ProductionEvent ORDER BY event_id DESC;`
- PLC/시뮬레이터:
  - `Device`의 `D0013` 값을 갱신하고, 절차/트리거가 이벤트를 생성하는지 확인
- API:
  - 벤더 라우트 호출 후 응답 필드 확인
- 중복 방지:
  - 동일 로트/날짜 중복 삽입 시 `UQ_ProductionEvent_date_lot`로 에러 발생 → 필요 시 로트 생성/관리 로직 조정

## 5) 기존 Device/프로시저 정보(요약)
- `Device` 테이블(예상):
  - 키/식별자: `DeviceID` 또는 `DeviceKey` 등
  - 측정값: `D0013` (중량), 기타 상태/시간 컬럼
  - 타임스탬프: `UpdatedAt`(최근 갱신 시각)
  - 로깅 테이블: `devicelog` (`D0013` 기록, `log_dt` 타임스탬프)
- `P_Device_M` 프로시저(요약):
  - `@MODE` 파라미터로 `INSERT/UPDATE/DELETE/SAVE` 분기
  - 권장 통합: `InsertData:`와 `UpdateData:` 분기 내 성공 처리 이후에 이벤트 프로시저 1회 호출
  - 샘플 콜:
    ```sql
    EXEC dbo.sp_AppendProductionEvent_FromDevice_D0013
      @lot_no = @LotNoOrNULL,
      @work_time_min = @WorkTimeMinOrDefault,
      @rework_yn = @ReworkYNOrDefault,
      @device_id = @DeviceIdOrKey;
    ```
- `P_Device_V` 존재 시:
  - `UPDATE`/검증 로직 완료 지점에 동일하게 1회 호출

## 6) 커스터마이징 포인트
- 로트번호 생성 규칙:
  - 기본: 당일 건수+1 → `Lot-YYYYMMDD-###`
  - 필요 시 별도 시퀀스 테이블/규칙 적용
- 작업시간 산정:
  - 기본: 입력값(분)을 그대로 저장
  - 선택: 사이클 타임/공정 타이머로 계산하여 전달
- 재작업(Y/N) 판정:
  - 기본: 입력값 사용
  - 선택: 특정 장비/라인 플래그, 오류 코드 등으로 판정
- 스키마 명/권한:
  - 다른 DB/스키마를 사용하는 경우 `dbo`/DB 명을 상황에 맞게 조정

## 부록: 빠른 시작 명령 모음
1) 테이블/프로시저 설치:
```
-- SSMS에서 운영 DB 선택 후 아래 파일 실행
docs/sql/production_events_vendor_lot_weight.sql
```
2) 권한 부여:
```
GRANT EXECUTE ON dbo.sp_AppendProductionEvent_FromDevice_D0013 TO [app_or_plc_login];
```
3) 수동 이벤트 생성:
```
EXEC dbo.sp_AppendProductionEvent_FromDevice_D0013 @lot_no = N'Lot-20251027-001', @work_time_min = 10.0, @rework_yn = 'Y', @device_id = N'Machine01';
```
4) 집계 조회:
```
SELECT event_date, lot_no, SUM(weight_kg) weight_kg, SUM(work_time_min) work_time_min,
       SUM(CASE WHEN rework_yn='Y' THEN 1 ELSE 0 END) AS rework_count
FROM dbo.ProductionEvent
GROUP BY event_date, lot_no
ORDER BY event_date DESC, lot_no;
```

---
문의/확장: 필요 시 테이블 기반 로트 규칙, 별도 시퀀스, 작업시간 자동 산정, 재작업 판정 로직, 멀티 벤더 분리 스키마까지 확장 가능합니다.