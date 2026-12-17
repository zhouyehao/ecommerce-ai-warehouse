---
nl: 2017-01 到 2018-08 每月 GMV 和有效订单数
sql: |
  SELECT stat_month, stat_year, stat_quarter, gmv, delivered_orders, aov
  FROM "ads_kpi_monthly"
  ORDER BY stat_month
---
