# Superset 看板设计

`superset/bootstrap_superset.py` 通过 Superset REST API 自动创建数据源、数据集、图表与看板；若你更愿意手动搭建，可按本文在 Superset UI 中复现（约 15 分钟）。

## 1. 数据源

| 项 | 值 |
|---|---|
| 名称 | `Doris - olist_dw` |
| SQLAlchemy URI | `mysql+pymysql://root:@doris-fe:9030/olist_dw?charset=utf8mb4` |
| 驱动 | pymysql（已在 `docker/superset/Dockerfile` 安装） |
| 说明 | Doris FE 兼容 MySQL 协议；容器网络内主机名为 `doris-fe` |

## 2. 数据集与指标（7 个数据集）

| 数据集（ADS 表） | 指标定义（Superset Metric 表达式） |
|---|---|
| `ads_ops_overview` | `GMV = MAX(gmv)`、`有效订单数 = MAX(delivered_orders)`、`客单价 = MAX(aov)`、`取消率 = MAX(cancel_rate)`、`复购率 = MAX(repeat_rate)`、`超时率 = MAX(late_rate)`、`差评率 = MAX(bad_review_rate)`、`平均评分 = MAX(avg_review_score)`、`平均履约天数 = MAX(avg_delivery_days)` |
| `ads_kpi_monthly` | `GMV = SUM(gmv)`、`有效订单数 = SUM(delivered_orders)`、`下单量 = SUM(placed_orders)`、`客单价 = SUM(gmv) / NULLIF(SUM(delivered_orders), 0)`、`取消率 = AVG(cancel_rate)`、`超时率 = AVG(late_rate)`、`差评率 = AVG(bad_review_rate)`、`平均评分 = AVG(avg_review_score)`、`平均履约天数 = AVG(avg_delivery_days)` |
| `ads_category_perf` | `GMV = SUM(gmv)`、`订单数 = SUM(order_count)`、`客单价 = SUM(gmv) / NULLIF(SUM(order_count), 0)`、`差评率 = AVG(bad_review_rate)`、`超时率 = AVG(late_rate)`、`平均评分 = AVG(avg_review_score)` |
| `ads_seller_abc` | `GMV = SUM(gmv)`、`卖家数 = COUNT(DISTINCT seller_id)`、`订单数 = SUM(order_count)` |
| `ads_delivery_sla_state` | `GMV = SUM(gmv)`、`订单数 = SUM(order_count)`、`超时率 = AVG(late_rate)`、`差评率 = AVG(bad_review_rate)`、`平均履约天数 = AVG(avg_delivery_days)` |
| `ads_customer_rfm_segment` | `客户数 = SUM(customer_count)`、`GMV = SUM(gmv)` |
| `ads_payment_mix` | `订单数 = SUM(order_count)`、`支付金额 = SUM(payment_amount)` |

> 月度表的比率字段每月一行，`AVG(late_rate)` 在按 `stat_month` 分组时即取当月的超时率。

## 3. 看板「Olist 电商经营分析看板」布局

```
┌──────────────────────── Row 1：KPI 卡片（big_number_total）────────────────────────┐
│  KPI · GMV 总额   │  KPI · 有效订单数  │  KPI · 客单价      │  KPI · 差评率          │
├──────────────────────── Row 2：趋势（echarts_timeseries_line）─────────────────────┤
│  月度 GMV 趋势（x=stat_month, metric=GMV）                                          │
│  月度履约超时率与差评率（x=stat_month, metrics=超时率, 差评率）                      │
├──────────────────────── Row 3：结构（bar + pie）────────────────────────────────────┤
│  品类 GMV Top 15（横向柱状，x=category_en, metric=GMV, limit=15）                    │
│  卖家 ABC 分层 GMV 占比（饼图，groupby=abc_class, metric=GMV）                        │
├──────────────────────── Row 4：明细表（table）─────────────────────────────────────┤
│  客户 RFM 分层 · 客户数与 GMV（groupby=rfm_segment, metrics=客户数, GMV）             │
│  各州超时率 Top 10（groupby=customer_state, metrics=订单数, 超时率, 差评率, 平均履约天数）│
│  支付方式订单占比（饼图，groupby=primary_payment_type, metric=订单数）                │
└───────────────────────────────────────────────────────────────────────────────────┘
```

## 4. 手工建图与看板配置建议

1. **KPI 卡片**：选择数据集 `ads_ops_overview`，图表类型 Big Number，Metric 选对应指标（该表只有 1 行，`MAX` 即原值），格式设为 `SMART_NUMBER`；差评率可在指标设置中显示为百分比。
2. **月度趋势**：数据集 `ads_kpi_monthly`，折线图，X 轴 `stat_month`，Time Grain 选 `month`，Metrics 选 `GMV`（或 `超时率` + `差评率` 双折线），关闭堆积。
3. **品类 Top15**：数据集 `ads_category_perf`，柱状图，X 轴 `category_en`，Metric `GMV`，排序 `GMV` 降序，Row Limit 15，方向选横向（Horizontal）便于显示长英文品类名。
4. **ABC 饼图**：数据集 `ads_seller_abc`，饼图，Dimension `abc_class`，Metric `GMV`。
5. **RFM 表**：数据集 `ads_customer_rfm_segment`，表格，Dimensions `rfm_segment`，Metrics `客户数`、`GMV`。
6. **各州超时率**：数据集 `ads_delivery_sla_state`，表格，Dimensions `customer_state`，Metrics `订单数`、`超时率`、`差评率`、`平均履约天数`，排序 `超时率` 降序，Row Limit 10。
7. **支付方式饼图**：数据集 `ads_payment_mix`，饼图，Dimension `primary_payment_type`，Metric `订单数`。
8. **看板组装**：Charts 创建完成后进入 Dashboards → `+ DASHBOARD` → 设置标题「Olist 电商经营分析看板」→ 将上述图表拖入 → 保存并 Publish；可加时间范围/州/品类筛选器（Filters 组件，作用于对应数据集列）。

## 5. 推荐的分析路径（看板阅读顺序）

1. 先看 Row 1 的 GMV、订单数、客单价、差评率，建立整体认知；
2. 看 Row 2 月度趋势：GMV 增长与超时率/差评率同步波动，定位异常月份（2017-11、2018-02、2018-03）；
3. 看 Row 3 结构：品类集中度与风险品类（office_furniture、bed_bath_table）、卖家 ABC 长尾结构；
4. 看 Row 4 明细：RFM 高价值流失人群（757 人多次购买且流失预警）、高时效风险州（RJ、AL 等）、支付方式结构，形成行动清单。
