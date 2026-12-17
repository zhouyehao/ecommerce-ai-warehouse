---
nl: GMV 最高的前 5 个品类
sql: |
  SELECT category_en, gmv, order_count, gmv_rank
  FROM "ads_category_perf"
  ORDER BY gmv_rank
  LIMIT 5
---
