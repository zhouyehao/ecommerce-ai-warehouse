---
nl: GMV 最高的月份是哪个月
sql: |
  SELECT stat_month, gmv, delivered_orders
  FROM "ads_kpi_monthly"
  ORDER BY gmv DESC
  LIMIT 1
---
