-- 유성케미칼 톤백계량 모니터링시스템 데이터베이스 초기 설정
-- 이 스크립트를 실행하기 전에 데이터베이스를 먼저 생성해주세요.

USE [YourDatabaseName]; -- 실제 데이터베이스 이름으로 변경하세요

-- ProductionEvent 테이블이 존재하지 않으면 생성
IF NOT EXISTS (SELECT * FROM sysobjects WHERE name='ProductionEvent' AND xtype='U')
BEGIN
    CREATE TABLE ProductionEvent (
        event_id INT IDENTITY(1,1) PRIMARY KEY,
        event_date DATETIME NOT NULL,
        lot_no NVARCHAR(50) NOT NULL,
        weight_kg DECIMAL(10,2) NOT NULL,
        rework_yn CHAR(1) NOT NULL DEFAULT 'N',
        device_id NVARCHAR(20),
        created_at DATETIME DEFAULT GETDATE(),
        updated_at DATETIME DEFAULT GETDATE()
    );
    
    PRINT 'ProductionEvent 테이블이 생성되었습니다.';
END
ELSE
BEGIN
    PRINT 'ProductionEvent 테이블이 이미 존재합니다.';
END

-- Device 테이블이 존재하지 않으면 생성
IF NOT EXISTS (SELECT * FROM sysobjects WHERE name='Device' AND xtype='U')
BEGIN
    CREATE TABLE Device (
        device_id NVARCHAR(20) PRIMARY KEY,
        device_name NVARCHAR(100) NOT NULL,
        location NVARCHAR(100),
        status NVARCHAR(20) DEFAULT 'ACTIVE',
        created_at DATETIME DEFAULT GETDATE(),
        updated_at DATETIME DEFAULT GETDATE()
    );
    
    PRINT 'Device 테이블이 생성되었습니다.';
END
ELSE
BEGIN
    PRINT 'Device 테이블이 이미 존재합니다.';
END

-- 기본 디바이스 데이터 삽입
IF NOT EXISTS (SELECT * FROM Device WHERE device_id = 'D0001')
BEGIN
    INSERT INTO Device (device_id, device_name, location) VALUES 
    ('D0001', '톤백계량기 #1', '생산라인 A'),
    ('D0002', '톤백계량기 #2', '생산라인 B'),
    ('D0003', '톤백계량기 #3', '생산라인 C');
    
    PRINT '기본 디바이스 데이터가 삽입되었습니다.';
END
ELSE
BEGIN
    PRINT '디바이스 데이터가 이미 존재합니다.';
END

-- 인덱스 생성 (성능 최적화)
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE name = 'IX_ProductionEvent_EventDate')
BEGIN
    CREATE INDEX IX_ProductionEvent_EventDate ON ProductionEvent(event_date);
    PRINT '날짜 인덱스가 생성되었습니다.';
END

IF NOT EXISTS (SELECT * FROM sys.indexes WHERE name = 'IX_ProductionEvent_LotNo')
BEGIN
    CREATE INDEX IX_ProductionEvent_LotNo ON ProductionEvent(lot_no);
    PRINT '로트번호 인덱스가 생성되었습니다.';
END

PRINT '데이터베이스 초기 설정이 완료되었습니다.';