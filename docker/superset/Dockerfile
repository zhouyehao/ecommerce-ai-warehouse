ARG SUPERSET_VERSION=4.1.1
FROM apache/superset:${SUPERSET_VERSION}

USER root
# Doris FE 兼容 MySQL 协议，使用 pymysql 作为 SQLAlchemy 驱动
RUN pip install --no-cache-dir pymysql==1.1.1 cryptography==43.0.1
