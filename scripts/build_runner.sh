#!/bin/bash

# エラー発生時にスクリプトを停止
set -e

echo "🏗️ Running build_runner..."

dart run build_runner build

echo "✅ build_runner build completed."
