ARG AIRFLOW_VERSION=2.10.5
FROM apache/airflow:${AIRFLOW_VERSION}-python3.11

ARG SEATUNNEL_VERSION=2.3.8
USER root

# JRE（SeaTunnel 运行依赖）与 curl
RUN apt-get update \
    && apt-get install -y --no-install-recommends default-jre-headless curl \
    && rm -rf /var/lib/apt/lists/*

# SeaTunnel 二进制 + MySQL JDBC 驱动
RUN curl -fL --retry 3 -o /tmp/seatunnel.tgz \
      "https://archive.apache.org/dist/seatunnel/${SEATUNNEL_VERSION}/apache-seatunnel-${SEATUNNEL_VERSION}-bin.tar.gz" \
    && tar -xzf /tmp/seatunnel.tgz -C /opt \
    && mv "/opt/apache-seatunnel-${SEATUNNEL_VERSION}" /opt/seatunnel \
    && rm -f /tmp/seatunnel.tgz \
    && curl -fL --retry 3 -o /opt/seatunnel/lib/mysql-connector-j-8.0.33.jar \
      "https://repo1.maven.org/maven2/com/mysql/mysql-connector-j/8.0.33/mysql-connector-j-8.0.33.jar"

USER airflow
RUN pip install --no-cache-dir pymysql==1.1.1
