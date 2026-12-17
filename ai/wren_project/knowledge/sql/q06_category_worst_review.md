---
nl: 订单数至少 500 的品类里，差评率最高的 5 个品类
sql: |
  SELECT category_en, order_count, avg_review_score, bad_review_rate
  FROM "ads_category_perf"
  WHERE order_count >= 500
  ORDER BY bad_review_rate DESC
  LIMIT 5
---
