@echo off
REM CT 扫描模拟与算法验证系统 - Windows 启动脚本
REM ============================================

echo ========================================
echo CT 扫描模拟与算法验证系统
echo ========================================
echo.

REM 检查 Python
python --version >nul 2>&1
if errorlevel 1 (
    echo 错误：未找到 Python，请先安装 Python 3.8+
    pause
    exit /b 1
)

echo 正在检查 Python 依赖...
pip install numpy scipy scikit-image -q

REM 检查是否安装 FastAPI
pip show fastapi >nul 2>&1
if errorlevel 1 (
    echo FastAPI 未安装，将启动简易服务
    set SIMPLE=--simple
) else (
    echo FastAPI 已安装，将启动完整 API 服务
    set SIMPLE=
)

echo.
echo 正在启动 Python 算法服务...
echo 服务地址：http://localhost:8000
echo 按 Ctrl+C 停止服务
echo.

cd python_algorithms
python algorithm_service.py --host 0.0.0.0 --port 8000 %SIMPLE%

pause
