---
nl: 卖家 ABC 各分层的卖家数和 GMV 占比
sql: |
  SELECT abc_class, COUNT(*) AS sellers, SUM(gmv) AS gmv
  FROM "ads_seller_abc"
  GROUP BY abc_class
  ORDER BY abc_class
---
