"""Superset 配置（通过 SUPERSET_CONFIG_PATH=/app/pythonpath/superset_config.py 生效）。"""
import os

SECRET_KEY = os.environ.get("SUPERSET_SECRET_KEY", "please_change_me_to_a_long_random_string")

# 元数据库使用容器内 SQLite（本地演示环境；生产建议换成 PostgreSQL）
SQLALCHEMY_DATABASE_URI = os.environ.get("SUPERSET_DATABASE_URI", "sqlite:////app/superset_home/superset.db")

SQLALCHEMY_TRACK_MODIFICATIONS = False

# 允许跨域嵌入看板（iframe），便于放进自己的页面
HTTP_HEADERS = {"X-Frame-Options": "SAMEORIGIN"}
TALISMAN_ENABLED = False

# 查询与导入导出限制
ROW_LIMIT = 50000
SUPERSET_WEBSERVER_TIMEOUT = 300
FEATURE_FLAGS = {
    "DASHBOARD_NATIVE_FILTERS": True,
    "DRILL_TO_DETAIL": True,
    "HORIZONTAL_BAR_LABELS": True,
}
