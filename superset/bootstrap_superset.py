"""Superset 初始化脚本：注册 Doris 数据源 -> 创建 7 个 ADS 数据集（含指标）-> 创建图表 -> 组装看板。

在 superset 容器内执行：
    docker compose exec superset python /app/project/superset/bootstrap_superset.py

原理：调用 Superset REST API（/api/v1/security/login 获取 JWT，再调用 /api/v1/database、/dataset、/chart、/dashboard）。
说明：Superset 大版本间 API 字段偶有差异，脚本对"已存在"做幂等处理；若某图表因版本差异创建失败会打印响应并继续，
      其余资产不受影响，可按 docs/dashboard_design.md 在 UI 中补齐。
"""
from __future__ import annotations

import json
import os
import sys
import urllib.error
import urllib.request
import uuid
from typing import Any

BASE_URL = os.getenv("SUPERSET_URL", "http://localhost:8088").rstrip("/")
USERNAME = os.getenv("SUPERSET_ADMIN_USER", "admin")
PASSWORD = os.getenv("SUPERSET_ADMIN_PASSWORD", "admin")

DATABASE_NAME = "Doris - olist_dw"
SCHEMA = os.getenv("DORIS_DB", "olist_dw")
DORIS_HOST = os.getenv("DORIS_FE_HOST", "doris-fe")
DORIS_PORT = os.getenv("DORIS_QUERY_PORT", "9030")
DORIS_USER = os.getenv("DORIS_USER", "root")
DORIS_PASSWORD = os.getenv("DORIS_PASSWORD", "")

SQLALCHEMY_URI = f"mysql+pymysql://{DORIS_USER}:{DORIS_PASSWORD}@{DORIS_HOST}:{DORIS_PORT}/{SCHEMA}?charset=utf8mb4"


def metric(name: str, expression: str) -> dict:
    return {
        "metric_name": name,
        "expression": expression,
        "metric_type": "expression",
        "verbose_name": name,
        "description": None,
        "d3format": None,
        "warning_text": None,
    }


# 每个 ADS 表的指标定义（表达式基于该表字段，Superset 在查询时按维度分组计算）
DATASETS: dict[str, list[dict]] = {
    "ads_ops_overview": [
        metric("GMV", "MAX(gmv)"),
        metric("有效订单数", "MAX(delivered_orders)"),
        metric("客单价", "MAX(aov)"),
        metric("取消率", "MAX(cancel_rate)"),
        metric("复购率", "MAX(repeat_rate)"),
        metric("超时率", "MAX(late_rate)"),
        metric("差评率", "MAX(bad_review_rate)"),
        metric("平均评分", "MAX(avg_review_score)"),
        metric("平均履约天数", "MAX(avg_delivery_days)"),
    ],
    "ads_kpi_monthly": [
        metric("GMV", "SUM(gmv)"),
        metric("有效订单数", "SUM(delivered_orders)"),
        metric("下单量", "SUM(placed_orders)"),
        metric("客单价", "SUM(gmv) / NULLIF(SUM(delivered_orders), 0)"),
        metric("取消率", "AVG(cancel_rate)"),
        metric("超时率", "AVG(late_rate)"),
        metric("差评率", "AVG(bad_review_rate)"),
        metric("平均评分", "AVG(avg_review_score)"),
        metric("平均履约天数", "AVG(avg_delivery_days)"),
    ],
    "ads_category_perf": [
        metric("GMV", "SUM(gmv)"),
        metric("订单数", "SUM(order_count)"),
        metric("客单价", "SUM(gmv) / NULLIF(SUM(order_count), 0)"),
        metric("差评率", "AVG(bad_review_rate)"),
        metric("超时率", "AVG(late_rate)"),
        metric("平均评分", "AVG(avg_review_score)"),
    ],
    "ads_seller_abc": [
        metric("GMV", "SUM(gmv)"),
        metric("卖家数", "COUNT(DISTINCT seller_id)"),
        metric("订单数", "SUM(order_count)"),
    ],
    "ads_delivery_sla_state": [
        metric("GMV", "SUM(gmv)"),
        metric("订单数", "SUM(order_count)"),
        metric("超时率", "AVG(late_rate)"),
        metric("差评率", "AVG(bad_review_rate)"),
        metric("平均履约天数", "AVG(avg_delivery_days)"),
    ],
    "ads_customer_rfm_segment": [
        metric("客户数", "SUM(customer_count)"),
        metric("GMV", "SUM(gmv)"),
    ],
    "ads_payment_mix": [
        metric("订单数", "SUM(order_count)"),
        metric("支付金额", "SUM(payment_amount)"),
    ],
}

# 图表定义：(名称, 数据集, viz_type, 维度列, 指标列表, 额外参数, 行数限制)
CHARTS: list[dict] = [
    {"name": "KPI · GMV 总额", "dataset": "ads_ops_overview", "viz_type": "big_number_total", "metric": "GMV"},
    {"name": "KPI · 有效订单数", "dataset": "ads_ops_overview", "viz_type": "big_number_total", "metric": "有效订单数"},
    {"name": "KPI · 客单价", "dataset": "ads_ops_overview", "viz_type": "big_number_total", "metric": "客单价"},
    {"name": "KPI · 差评率", "dataset": "ads_ops_overview", "viz_type": "big_number_total", "metric": "差评率"},
    {
        "name": "月度 GMV 趋势",
        "dataset": "ads_kpi_monthly",
        "viz_type": "echarts_timeseries_line",
        "x_axis": "stat_month",
        "metrics": ["GMV"],
        "row_limit": 100,
    },
    {
        "name": "月度履约超时率与差评率",
        "dataset": "ads_kpi_monthly",
        "viz_type": "echarts_timeseries_line",
        "x_axis": "stat_month",
        "metrics": ["超时率", "差评率"],
        "row_limit": 100,
    },
    {
        "name": "品类 GMV Top 15",
        "dataset": "ads_category_perf",
        "viz_type": "echarts_timeseries_bar",
        "x_axis": "category_en",
        "metrics": ["GMV"],
        "row_limit": 15,
        "order_desc": True,
        "extra": {"orientation": "horizontal"},
    },
    {
        "name": "卖家 ABC 分层 GMV 占比",
        "dataset": "ads_seller_abc",
        "viz_type": "pie",
        "groupby": ["abc_class"],
        "metric": "GMV",
        "row_limit": 10,
    },
    {
        "name": "客户 RFM 分层 · 客户数与 GMV",
        "dataset": "ads_customer_rfm_segment",
        "viz_type": "table",
        "groupby": ["rfm_segment"],
        "metrics": ["客户数", "GMV"],
        "row_limit": 20,
    },
    {
        "name": "各州超时率 Top 10",
        "dataset": "ads_delivery_sla_state",
        "viz_type": "table",
        "groupby": ["customer_state"],
        "metrics": ["订单数", "超时率", "差评率", "平均履约天数"],
        "row_limit": 10,
        "order_desc": True,
        "extra": {"order_by": [["超时率", False]]},
    },
    {
        "name": "支付方式订单占比",
        "dataset": "ads_payment_mix",
        "viz_type": "pie",
        "groupby": ["primary_payment_type"],
        "metric": "订单数",
        "row_limit": 10,
    },
]


class SupersetClient:
    def __init__(self) -> None:
        self.token = ""
        self.csrf = ""

    def login(self) -> None:
        data = self._raw("POST", "/api/v1/security/login", {"username": USERNAME, "password": PASSWORD, "provider": "db"}, auth=False)
        self.token = data["access_token"]
        csrf_resp = self._raw("GET", "/api/v1/security/csrf_token/")
        self.csrf = csrf_resp["result"]

    def _raw(self, method: str, path: str, payload: Any = None, auth: bool = True) -> Any:
        url = BASE_URL + path
        headers = {"Content-Type": "application/json", "Accept": "application/json"}
        if auth and self.token:
            headers["Authorization"] = f"Bearer {self.token}"
        if auth and self.csrf and method in ("POST", "PUT", "DELETE"):
            headers["X-CSRFToken"] = self.csrf
        body = json.dumps(payload).encode("utf-8") if payload is not None else None
        req = urllib.request.Request(url, data=body, headers=headers, method=method)
        try:
            with urllib.request.urlopen(req, timeout=120) as resp:
                text = resp.read().decode("utf-8")
                return json.loads(text) if text else {}
        except urllib.error.HTTPError as exc:
            detail = exc.read().decode("utf-8", errors="replace")
            raise RuntimeError(f"{method} {path} -> HTTP {exc.code}: {detail[:600]}") from exc

    def get(self, path: str) -> Any:
        return self._raw("GET", path)

    def post(self, path: str, payload: Any) -> Any:
        return self._raw("POST", path, payload)

    def put(self, path: str, payload: Any) -> Any:
        return self._raw("PUT", path, payload)


def find_by_name(client: SupersetClient, endpoint: str, name: str, col: str = "slice_name") -> int | None:
    """列出现有对象按名称匹配（Superset 不同版本过滤器写法有差异，直接拉列表过滤更稳）。"""
    try:
        resp = client.get(f"/api/v1/{endpoint}/?q=(page_size:200)")
        for item in resp.get("result", []):
            if item.get(col) == name:
                return item["id"]
    except Exception as exc:
        print(f"[warn] 查询 {endpoint} 列表失败: {exc}")
    return None


def ensure_database(client: SupersetClient) -> int:
    existing = find_by_name(client, "database", DATABASE_NAME, col="database_name")
    if existing:
        print(f"[skip] 数据源已存在: {DATABASE_NAME} (id={existing})")
        return existing
    resp = client.post(
        "/api/v1/database/",
        {
            "database_name": DATABASE_NAME,
            "sqlalchemy_uri": SQLALCHEMY_URI,
            "expose_in_sqllab": True,
            "allow_run_async": False,
            "allow_dml": False,
            "allow_ctas": False,
            "allow_cvas": False,
            "extra": json.dumps({"allows_virtual_table_explore": True}),
        },
    )
    db_id = resp["id"]
    print(f"[ok  ] 创建数据源: {DATABASE_NAME} (id={db_id})")
    return db_id


def ensure_dataset(client: SupersetClient, db_id: int, table: str, metrics: list[dict]) -> int:
    existing = find_by_name(client, "dataset", table, col="table_name")
    if existing:
        # 幂等更新指标
        try:
            client.put(f"/api/v1/dataset/{existing}", {"metrics": metrics})
        except Exception as exc:
            print(f"[warn] 更新数据集 {table} 指标失败（保留原指标）: {exc}")
        print(f"[skip] 数据集已存在: {table} (id={existing})")
        return existing
    resp = client.post(
        "/api/v1/dataset/",
        {
            "database": db_id,
            "schema": SCHEMA,
            "table_name": table,
            "metrics": metrics,
            "sql": None,
            "owners": [],
        },
    )
    ds_id = resp["id"]
    print(f"[ok  ] 创建数据集: {table} (id={ds_id}, metrics={len(metrics)})")
    return ds_id


def chart_params(chart: dict, dataset_name: str, ds_id: int) -> dict:
    params: dict[str, Any] = {
        "datasource": f"{ds_id}__table",
        "viz_type": chart["viz_type"],
        "adhoc_filters": [],
        "time_range": "No filter",
        "row_limit": chart.get("row_limit", 1000),
    }
    if chart["viz_type"] == "big_number_total":
        params.update({"metric": chart["metric"], "y_axis_format": "SMART_NUMBER", "subheader_font_size": 0.15})
    elif chart["viz_type"] in ("echarts_timeseries_line", "echarts_timeseries_bar"):
        params.update(
            {
                "x_axis": chart["x_axis"],
                "metrics": chart["metrics"],
                "groupby": [],
                "seriesType": "line" if chart["viz_type"].endswith("line") else "bar",
                "show_legend": True,
                "legendOrientation": "top",
                "order_desc": chart.get("order_desc", False),
            }
        )
        params.update(chart.get("extra", {}))
    elif chart["viz_type"] == "pie":
        params.update({"groupby": chart["groupby"], "metric": chart["metric"], "show_legend": True})
    elif chart["viz_type"] == "table":
        params.update({"groupby": chart["groupby"], "metrics": chart["metrics"], "order_desc": chart.get("order_desc", True)})
        params.update(chart.get("extra", {}))
    return params


def ensure_chart(client: SupersetClient, chart: dict, ds_map: dict[str, int]) -> int | None:
    existing = find_by_name(client, "chart", chart["name"], col="slice_name")
    if existing:
        print(f"[skip] 图表已存在: {chart['name']} (id={existing})")
        return existing
    ds_id = ds_map[chart["dataset"]]
    payload = {
        "slice_name": chart["name"],
        "viz_type": chart["viz_type"],
        "datasource_id": ds_id,
        "datasource_type": "table",
        "params": json.dumps(chart_params(chart, chart["dataset"], ds_id), ensure_ascii=False),
    }
    try:
        resp = client.post("/api/v1/chart/", payload)
        chart_id = resp["id"]
        print(f"[ok  ] 创建图表: {chart['name']} (id={chart_id})")
        return chart_id
    except Exception as exc:
        print(f"[warn] 创建图表失败「{chart['name']}」: {exc}")
        return None


def ensure_dashboard(client: SupersetClient, chart_ids: list[int]) -> int | None:
    title = "Olist 电商经营分析看板"
    existing = find_by_name(client, "dashboard", title, col="dashboard_title")
    if existing:
        print(f"[skip] 看板已存在: {title} (id={existing})")
        return existing
    try:
        resp = client.post("/api/v1/dashboard/", {"dashboard_title": title, "published": True})
        dash_id = resp["id"]
    except Exception as exc:
        print(f"[warn] 创建看板失败: {exc}")
        return None

    position: dict[str, Any] = {
        "DASHBOARD_VERSION_KEY": "v2",
        "ROOT_ID": {"type": "ROOT", "id": "ROOT_ID", "children": ["GRID_ID"]},
        "GRID_ID": {"type": "GRID", "id": "GRID_ID", "children": [], "parents": ["ROOT_ID"]},
        "HEADER_ID": {"type": "HEADER", "id": "HEADER_ID", "meta": {"text": title}},
    }
    row_index = 0
    for start in range(0, len(chart_ids), 4):  # 每行 4 个图表
        row_index += 1
        row_id = f"ROW-{row_index}"
        row = {"type": "ROW", "id": row_id, "children": [], "parents": ["GRID_ID"]}
        for chart_id in chart_ids[start : start + 4]:
            comp_id = f"CHART-{chart_id}"
            row["children"].append(comp_id)
            position[comp_id] = {
                "type": "CHART",
                "id": comp_id,
                "meta": {"chartId": chart_id, "width": 3, "height": 50, "sliceName": f"Chart {chart_id}"},
                "parents": ["ROOT_ID", "GRID_ID", row_id],
            }
        position["GRID_ID"]["children"].append(row_id)
        position[row_id] = row
    try:
        client.put(f"/api/v1/dashboard/{dash_id}", {"position_json": json.dumps(position, ensure_ascii=False), "published": True})
        print(f"[ok  ] 创建看板: {title} (id={dash_id}, charts={len(chart_ids)})")
    except Exception as exc:
        print(f"[warn] 看板已创建(id={dash_id})，但自动排版失败（可在 UI 拖拽图表）: {exc}")
    return dash_id


def main() -> int:
    client = SupersetClient()
    client.login()
    db_id = ensure_database(client)
    ds_map = {table: ensure_dataset(client, db_id, table, metrics) for table, metrics in DATASETS.items()}
    chart_ids = [cid for c in CHARTS if (cid := ensure_chart(client, c, ds_map)) is not None]
    ensure_dashboard(client, chart_ids)
    print(f"\n[done] Superset 初始化完成：数据源 1 个、数据集 {len(ds_map)} 个、图表 {len(chart_ids)}/{len(CHARTS)} 个")
    print(f"        打开 {BASE_URL}，账号 {USERNAME} / {PASSWORD}")
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except Exception as exc:
        print(f"[fail] {exc}", file=sys.stderr)
        raise
