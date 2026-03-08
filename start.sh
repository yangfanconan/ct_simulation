#!/bin/bash
# CT 扫描模拟与算法验证系统 - 启动脚本
# =====================================

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

echo "========================================"
echo "CT 扫描模拟与算法验证系统"
echo "========================================"
echo ""

# 检查 Python
if ! command -v python3 &> /dev/null; then
    echo "错误：未找到 Python3，请先安装 Python 3.8+"
    exit 1
fi

echo "Python 版本：$(python3 --version)"
echo ""

# 检查并安装依赖
if [ ! -f "python_algorithms/venv/bin/activate" ]; then
    echo "正在创建 Python 虚拟环境..."
    python3 -m venv python_algorithms/venv
fi

source python_algorithms/venv/bin/activate

echo "正在检查 Python 依赖..."
pip install -q numpy scipy scikit-image

# 检查是否安装 FastAPI
if pip show fastapi &> /dev/null; then
    echo "FastAPI 已安装，将启动完整 API 服务"
    HAS_FASTAPI=true
else
    echo "FastAPI 未安装，将启动简易服务"
    HAS_FASTAPI=false
fi

echo ""
echo "正在启动 Python 算法服务..."
echo "服务地址：http://localhost:8000"
echo "按 Ctrl+C 停止服务"
echo ""

cd python_algorithms

if [ "$HAS_FASTAPI" = true ]; then
    python algorithm_service.py --host 0.0.0.0 --port 8000
else
    python algorithm_service.py --host 0.0.0.0 --port 8000 --simple
fi
