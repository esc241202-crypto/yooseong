# 유성케미칼 톤백계량 모니터링시스템

Next.js 기반의 생산 모니터링 대시보드입니다.

## 🚀 운영환경 배포 가이드

### 1. 시스템 요구사항

- **Node.js**: 18.0.0 이상
- **npm**: 9.0.0 이상 (또는 pnpm)
- **SQL Server Express**: 2019 이상
- **운영체제**: Windows Server 2019 이상 또는 Windows 10/11

### 2. SQL Server Express 설치

#### 2.1 다운로드 및 설치
1. [Microsoft SQL Server Express 다운로드](https://www.microsoft.com/ko-kr/sql-server/sql-server-downloads)
2. "Express" 버전 선택 후 다운로드
3. 설치 시 다음 옵션 선택:
   - **인스턴스 이름**: `SQLEXPRESS` (기본값)
   - **인증 모드**: "혼합 모드" 선택
   - **sa 계정 비밀번호**: 강력한 비밀번호 설정

#### 2.2 SQL Server 구성 관리자 설정
1. "SQL Server 구성 관리자" 실행
2. "SQL Server 네트워크 구성" → "SQLEXPRESS용 프로토콜"
3. "TCP/IP" 프로토콜 사용 설정
4. SQL Server 서비스 재시작

### 3. 애플리케이션 배포

#### 3.1 코드 다운로드
```bash
# GitHub에서 클론
git clone [YOUR_GITHUB_REPOSITORY_URL]
cd educational-dashboard-yooseong
```

#### 3.2 의존성 설치
```bash
# npm 사용시
npm install

# 또는 pnpm 사용시
pnpm install
```

#### 3.3 환경변수 설정
1. `.env.example` 파일을 `.env.local`로 복사
```bash
copy .env.example .env.local
```

2. `.env.local` 파일 편집:
```env
# 데이터베이스 연결 설정
SQLSERVER_SERVER=localhost\SQLEXPRESS
SQLSERVER_DATABASE=YourDatabaseName
SQLSERVER_USER=sa
SQLSERVER_PASSWORD=YourStrongPassword
SQLSERVER_ENCRYPT=false

# 애플리케이션 설정
NODE_ENV=production
PORT=3002
```

#### 3.4 데이터베이스 설정
1. SQL Server Management Studio (SSMS) 설치 및 실행
2. 새 데이터베이스 생성:
```sql
CREATE DATABASE YourDatabaseName;
```

3. 테이블 생성 및 초기 데이터 삽입:
```bash
# SQL 스크립트 실행 (프로젝트 루트에서)
sqlcmd -S localhost\SQLEXPRESS -d YourDatabaseName -i "insert-data-oct-28-30-2025.sql"
```

#### 3.5 애플리케이션 빌드 및 실행
```bash
# 프로덕션 빌드
npm run build

# 프로덕션 서버 시작
npm start
```

### 4. Windows 서비스로 등록 (선택사항)

애플리케이션을 Windows 서비스로 등록하여 자동 시작되도록 설정할 수 있습니다.

#### 4.1 PM2 설치 및 설정
```bash
# PM2 전역 설치
npm install -g pm2
npm install -g pm2-windows-service

# PM2를 Windows 서비스로 설치
pm2-service-install

# 애플리케이션 등록
pm2 start npm --name "yooseong-dashboard" -- start
pm2 save
```

### 5. 방화벽 설정

Windows 방화벽에서 포트 3002를 허용해야 합니다:

1. "Windows Defender 방화벽" 열기
2. "고급 설정" 클릭
3. "인바운드 규칙" → "새 규칙"
4. "포트" 선택 → "TCP" → "특정 로컬 포트" → "3002" 입력
5. "연결 허용" 선택
6. 규칙 이름: "Yooseong Dashboard"

### 6. 접속 확인

브라우저에서 `http://[서버IP]:3002`로 접속하여 대시보드가 정상적으로 표시되는지 확인합니다.

## 🔧 문제 해결

### 데이터베이스 연결 오류
- SQL Server 서비스가 실행 중인지 확인
- TCP/IP 프로토콜이 활성화되어 있는지 확인
- 방화벽에서 SQL Server 포트(1433)가 허용되어 있는지 확인

### 애플리케이션 시작 오류
- Node.js 버전 확인 (18.0.0 이상)
- `.env.local` 파일의 환경변수 설정 확인
- 포트 3002가 다른 프로세스에서 사용 중이지 않은지 확인

### 성능 최적화
- 프로덕션 환경에서는 `NODE_ENV=production` 설정 필수
- 정기적인 데이터베이스 백업 및 로그 정리 권장

## 📝 추가 정보

- **개발 환경 실행**: `npm run dev`
- **로그 확인**: PM2 사용시 `pm2 logs yooseong-dashboard`
- **서비스 재시작**: PM2 사용시 `pm2 restart yooseong-dashboard`

## 🆘 지원

문제가 발생하면 다음을 확인해주세요:
1. 시스템 요구사항 충족 여부
2. 환경변수 설정 정확성
3. 데이터베이스 연결 상태
4. 방화벽 및 네트워크 설정