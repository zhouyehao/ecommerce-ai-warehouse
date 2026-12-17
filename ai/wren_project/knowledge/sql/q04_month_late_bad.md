---
nl: 每月超时率和差评率趋势
sql: |
  SELECT stat_month, late_rate, bad_review_rate, avg_delivery_days
  FROM "ads_kpi_monthly"
  ORDER BY stat_month
---
