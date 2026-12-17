---
nl: 整体经营 KPI：GMV、有效订单数、客单价、复购率、超时率、差评率
sql: |
  SELECT gmv, delivered_orders, aov, repeat_rate, late_rate, bad_review_rate, avg_review_score
  FROM "ads_ops_overview"
---
