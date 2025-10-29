@echo off
echo ========================================
echo 유성케미칼 톤백계량 모니터링시스템 배포
echo ========================================
echo.

:: Node.js 버전 확인
echo [1/6] Node.js 버전 확인 중...
node --version >nul 2>&1
if errorlevel 1 (
    echo ERROR: Node.js가 설치되지 않았습니다. Node.js 18.0.0 이상을 설치해주세요.
    pause
    exit /b 1
)
echo Node.js 설치 확인됨

:: 의존성 설치
echo.
echo [2/6] 의존성 설치 중...
call npm install
if errorlevel 1 (
    echo ERROR: 의존성 설치에 실패했습니다.
    pause
    exit /b 1
)
echo 의존성 설치 완료

:: 환경변수 파일 확인
echo.
echo [3/6] 환경변수 파일 확인 중...
if not exist ".env.local" (
    echo WARNING: .env.local 파일이 없습니다.
    echo .env.example을 복사하여 .env.local을 생성하고 설정을 수정해주세요.
    copy .env.example .env.local >nul 2>&1
    echo .env.local 파일이 생성되었습니다. 설정을 수정한 후 다시 실행해주세요.
    pause
    exit /b 1
)
echo 환경변수 파일 확인됨

:: 애플리케이션 빌드
echo.
echo [4/6] 애플리케이션 빌드 중...
call npm run build
if errorlevel 1 (
    echo ERROR: 빌드에 실패했습니다.
    pause
    exit /b 1
)
echo 빌드 완료

:: PM2 설치 확인
echo.
echo [5/6] PM2 설치 확인 중...
pm2 --version >nul 2>&1
if errorlevel 1 (
    echo PM2가 설치되지 않았습니다. 전역 설치 중...
    call npm install -g pm2
    if errorlevel 1 (
        echo ERROR: PM2 설치에 실패했습니다.
        pause
        exit /b 1
    )
)
echo PM2 설치 확인됨

:: 애플리케이션 시작
echo.
echo [6/6] 애플리케이션 시작 중...
pm2 stop yooseong-dashboard >nul 2>&1
pm2 delete yooseong-dashboard >nul 2>&1
pm2 start npm --name "yooseong-dashboard" -- start
if errorlevel 1 (
    echo ERROR: 애플리케이션 시작에 실패했습니다.
    pause
    exit /b 1
)

pm2 save >nul 2>&1
echo.
echo ========================================
echo 배포가 완료되었습니다!
echo ========================================
echo.
echo 애플리케이션 상태 확인: pm2 status
echo 로그 확인: pm2 logs yooseong-dashboard
echo 애플리케이션 중지: pm2 stop yooseong-dashboard
echo 애플리케이션 재시작: pm2 restart yooseong-dashboard
echo.
echo 브라우저에서 http://localhost:3002 로 접속하세요.
echo.
pause