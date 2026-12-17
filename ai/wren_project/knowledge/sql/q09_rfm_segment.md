---
nl: RFM 各客户分层的人数、GMV 和 GMV 占比
sql: |
  SELECT rfm_segment, customer_count, customer_share, gmv, gmv_share, avg_recency_days
  FROM "ads_customer_rfm_segment"
  ORDER BY gmv DESC
---
